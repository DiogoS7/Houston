<#
.SYNOPSIS
  One-off: switches the demo clients in Dataverse to Meridian Bank and Solenne Biosciences.

.DESCRIPTION
  Brings an environment built before November 2026 in line with the CSVs in /data:
    1. adds 'Life Sciences' to Client > Industry (value 741000005), if it's missing
    2. renames Banco Atlantico -> Meridian Bank and Mercado Norte -> Solenne Biosciences
       (creates them instead if the old clients are gone)
    3. renames the engagements and points each one at its new client
    4. deletes the four clients no engagement uses any more
  Safe to run again: anything already done is skipped.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\Update-MockClients.ps1 -OrgUrl https://orgxxxx.crm4.dynamics.com
#>
param(
  [Parameter(Mandatory = $true)][string]$OrgUrl,
  [switch]$DeviceCode
)

$ErrorActionPreference = 'Stop'
$OrgUrl = $OrgUrl.TrimEnd('/')
$Api = "$OrgUrl/api/data/v9.2"
$Solution = 'Houston'

# ---------------------------------------------------------------- sign in
function Get-Token {
  if ($DeviceCode) { return Get-DeviceCodeToken }
  # Interactive browser sign-in through Azure PowerShell (no app registration needed).
  if (-not (Get-Module -ListAvailable -Name Az.Accounts)) {
    Write-Host 'Installing the Az.Accounts module for your user (one-off)...' -ForegroundColor Yellow
    if (-not (Get-PackageProvider -ListAvailable -Name NuGet -ErrorAction SilentlyContinue)) {
      Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
    }
    Install-Module Az.Accounts -Scope CurrentUser -Force -AllowClobber
  }
  Import-Module Az.Accounts
  Write-Host 'A sign-in window opens: use your diogo@...onmicrosoft.com account.' -ForegroundColor Yellow
  Connect-AzAccount -WarningAction SilentlyContinue | Out-Null
  $t = (Get-AzAccessToken -ResourceUrl $OrgUrl -WarningAction SilentlyContinue).Token
  if ($t -is [securestring]) { $t = [Net.NetworkCredential]::new('', $t).Password }
  return $t
}

function Get-DeviceCodeToken {
  # Device-code sign-in with Microsoft's public Azure CLI client (blocked in many tenants).
  $clientId = '04b07795-8ddb-461a-bbee-02f9e1bf7b46'
  $scope = "$OrgUrl/.default offline_access"
  $dc = Invoke-RestMethod -Method Post -Uri 'https://login.microsoftonline.com/organizations/oauth2/v2.0/devicecode' `
    -Body @{ client_id = $clientId; scope = $scope }
  Write-Host ''
  Write-Host $dc.message -ForegroundColor Yellow
  Write-Host '(Sign in with your diogo@...onmicrosoft.com account.)' -ForegroundColor Yellow
  while ($true) {
    Start-Sleep -Seconds $dc.interval
    try {
      $t = Invoke-RestMethod -Method Post -Uri 'https://login.microsoftonline.com/organizations/oauth2/v2.0/token' -Body @{
        grant_type = 'urn:ietf:params:oauth:grant-type:device_code'; client_id = $clientId; device_code = $dc.device_code }
      return $t.access_token
    } catch {
      $err = ($_.ErrorDetails.Message | ConvertFrom-Json -ErrorAction SilentlyContinue).error
      if ($err -ne 'authorization_pending' -and $err -ne 'slow_down') { throw "Sign-in failed: $err" }
    }
  }
}

$script:Token = Get-Token
Write-Host 'Signed in.' -ForegroundColor Green

function Invoke-Dv {
  param([string]$Method, [string]$Path, $Body, [switch]$Return, [switch]$InSolution)
  $headers = @{
    Authorization      = "Bearer $script:Token"
    'OData-MaxVersion' = '4.0'
    'OData-Version'    = '4.0'
    Accept             = 'application/json'
  }
  if ($Return) { $headers['Prefer'] = 'return=representation' }
  if ($InSolution) { $headers['MSCRM.SolutionUniqueName'] = $Solution }
  $uri = if ($Path -like 'http*') { $Path } else { "$Api/$Path" }
  $params = @{ Method = $Method; Uri = $uri; Headers = $headers }
  if ($null -ne $Body) {
    $json = $Body | ConvertTo-Json -Depth 30 -Compress
    $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
    $params.ContentType = 'application/json; charset=utf-8'
  }
  try { Invoke-RestMethod @params }
  catch {
    $msg = $_.ErrorDetails.Message
    throw "Dataverse $Method $Path failed: $msg"
  }
}

# ---------------------------------------------------------------- changes
$Lang = (Invoke-Dv GET 'organizations?$select=languagecode').value[0].languagecode
function Esc([string]$s) { $s.Replace("'", "''") }

$clientSet = (Invoke-Dv GET "EntityDefinitions(LogicalName='hou_client')?`$select=EntitySetName").EntitySetName
$engSet    = (Invoke-Dv GET "EntityDefinitions(LogicalName='hou_engagement')?`$select=EntitySetName").EntitySetName
$navClient = ((Invoke-Dv GET "EntityDefinitions(LogicalName='hou_engagement')/ManyToOneRelationships?`$select=ReferencingAttribute,ReferencingEntityNavigationPropertyName").value |
  Where-Object { $_.ReferencingAttribute -eq 'hou_client' }).ReferencingEntityNavigationPropertyName

# 1. Industry option
Write-Host "`nIndustry choice" -ForegroundColor Cyan
$Banking = 741000000; $LifeSciences = 741000005
$attr = Invoke-Dv GET "EntityDefinitions(LogicalName='hou_client')/Attributes(LogicalName='hou_industry')/Microsoft.Dynamics.CRM.PicklistAttributeMetadata?`$select=LogicalName&`$expand=OptionSet(`$select=Options)"
if ($attr.OptionSet.Options.Value -contains $LifeSciences) {
  Write-Host '  = Life Sciences already there'
} else {
  Invoke-Dv POST 'InsertOptionValue' @{
    EntityLogicalName = 'hou_client'; AttributeLogicalName = 'hou_industry'; Value = $LifeSciences
    Label = @{ LocalizedLabels = @(@{ Label = 'Life Sciences'; LanguageCode = $Lang }) }
    SolutionUniqueName = $Solution
  } | Out-Null
  Invoke-Dv POST 'PublishXml' @{ ParameterXml = '<importexportxml><entities><entity>hou_client</entity></entities></importexportxml>' } | Out-Null
  Write-Host '  + Life Sciences (published)' -ForegroundColor Green
}

# 2. Clients
Write-Host "`nClients" -ForegroundColor Cyan
function Get-ClientId([string]$name) {
  $r = (Invoke-Dv GET "$clientSet`?`$select=hou_clientid&`$filter=hou_name eq '$(Esc $name)'").value
  if ($r.Count -gt 0) { return $r[0].hou_clientid } else { return $null }
}
$NewClients = @(
  @{ Name = 'Meridian Bank';       Old = 'Banco Atlântico'; Industry = $Banking }
  @{ Name = 'Solenne Biosciences'; Old = 'Mercado Norte';   Industry = $LifeSciences }
)
$ClientIds = @{}
foreach ($c in $NewClients) {
  $id = Get-ClientId $c.Name
  if ($id) { Write-Host "  = $($c.Name)" }
  else {
    $old = Get-ClientId $c.Old
    $fields = @{ hou_name = $c.Name; hou_industry = $c.Industry; hou_country = 'Portugal' }
    if ($old) {
      Invoke-Dv PATCH "$clientSet($old)" $fields | Out-Null; $id = $old
      Write-Host "  ~ $($c.Old) -> $($c.Name)" -ForegroundColor Green
    } else {
      $id = (Invoke-Dv POST $clientSet $fields -Return).hou_clientid
      Write-Host "  + $($c.Name)" -ForegroundColor Green
    }
  }
  $ClientIds[$c.Name] = $id
}

# 3. Engagements
Write-Host "`nEngagements" -ForegroundColor Cyan
$Renames = @{
  'Store Ops Analytics'          = 'Lab Operations Analytics'
  'Citizen Services Portal'      = 'Customer Self-Service Portal'
  'Field Service Modernisation'  = 'Medical Field Force CRM'
  'Warehouse KPI Dashboards'     = 'Manufacturing KPI Dashboards'
}
$OldNames = @{}; foreach ($k in $Renames.Keys) { $OldNames[$Renames[$k]] = $k }
foreach ($row in (Import-Csv (Join-Path $PSScriptRoot '..\data\engagements.csv') -Encoding UTF8)) {
  if (-not $row.hou_client) { continue }
  $e = (Invoke-Dv GET "$engSet`?`$select=hou_engagementid,_hou_client_value&`$filter=hou_name eq '$(Esc $row.hou_name)'").value
  $renamed = $false
  if ($e.Count -eq 0 -and $OldNames[$row.hou_name]) {
    $e = (Invoke-Dv GET "$engSet`?`$select=hou_engagementid,_hou_client_value&`$filter=hou_name eq '$(Esc $OldNames[$row.hou_name])'").value
    $renamed = $true
  }
  if ($e.Count -eq 0) { Write-Host "  ! $($row.hou_name) not found, skipped" -ForegroundColor Yellow; continue }
  $e = $e[0]; $target = $ClientIds[$row.hou_client]
  if (-not $renamed -and $e._hou_client_value -eq $target) { Write-Host "  = $($row.hou_name)"; continue }
  Invoke-Dv PATCH "$engSet($($e.hou_engagementid))" @{ hou_name = $row.hou_name; "$navClient@odata.bind" = "/$clientSet($target)" } | Out-Null
  $label = if ($renamed) { "$($OldNames[$row.hou_name]) -> $($row.hou_name)" } else { $row.hou_name }
  Write-Host "  ~ $label ($($row.hou_client))" -ForegroundColor Green
}

# 4. Old clients
Write-Host "`nOld clients" -ForegroundColor Cyan
foreach ($name in @('Seguros Tejo', 'Câmara Digital', 'Energia Sul', 'Iberia Logistics')) {
  $id = Get-ClientId $name
  if (-not $id) { Write-Host "  = $name already gone"; continue }
  $used = (Invoke-Dv GET "$engSet`?`$select=hou_name&`$filter=_hou_client_value eq $id").value
  if ($used.Count -gt 0) { Write-Host "  ! $name still used by $($used.hou_name -join ', '), kept" -ForegroundColor Yellow; continue }
  Invoke-Dv DELETE "$clientSet($id)" | Out-Null
  Write-Host "  - $name" -ForegroundColor Green
}

Write-Host "`nDemo clients are now Meridian Bank and Solenne Biosciences." -ForegroundColor Green

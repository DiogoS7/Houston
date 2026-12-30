![Houston banner](assets/houston-banner.png)

# Houston

[![CI](https://github.com/DiogoS7/Houston/actions/workflows/ci.yml/badge.svg)](https://github.com/DiogoS7/Houston/actions/workflows/ci.yml)

*Houston, we have a solution.*

A consulting delivery platform built on Microsoft Power Platform. Houston follows an engagement through its whole lifecycle: staffing the team, scoping the work, delivering it and stabilising it after go-live.

## Modules

| Module | What it does | Release | Status |
|---|---|---|---|
| **Bench** | Consultant staffing, timesheets and utilisation | v1.0 | Released |
| **SkillPath** | Skills matrix and certification tracking | v1.1 | Partly built, not released |
| **ScopeGuard** | Requirements and change request management | v1.2 | Roadmap |
| **Hypercare** | Post go-live incident tracking with SLAs | v1.3 | Roadmap |
| **Cross-module** | Skill-gap alerts, effort per requirement | v2.0 | Roadmap |

SkillPath has its data model, demo data and a Power BI page in this repo. Its screens and flows are not in a released solution.

All modules share one Dataverse data model: Consultants, Clients, Engagements and Skills.

## v1.0 – Bench

| | |
|---|---|
| ![Home](screenshots/v1.0/01-home.png) | ![Bench Board](screenshots/v1.0/03-bench-board.png) |
| **Home** – the week at a glance, live Power BI tile and in-app alerts | **Bench Board** – allocation per consultant for the next 6 weeks |
| ![My Timesheet](screenshots/v1.0/02-my-timesheet.png) | ![Bench forecast](screenshots/v1.0/05-bi-bench-forecast.png) |
| **My Timesheet** – log hours and submit for approval | **Power BI** – bench forecast against target |
| ![Approval flow](screenshots/v1.0/07-flow-approval.png) | ![Approval request](screenshots/v1.0/09-approval-request.png) |
| **Power Automate** – timesheet approval flow | **Approvals** – the manager's approval request |

More in [`screenshots/v1.0`](screenshots/v1.0) and the [v1.0 release notes](docs/releases/v1.0.md).

## Tech stack

- **Power Apps** (canvas app) – the user interface
- **Microsoft Dataverse** – data model and security
- **Power Automate** – approvals, reminders and alerts
- **Power BI** – utilisation, bench forecast, skills and certification analytics, embedded in the app
- **Power Platform CLI** + **GitHub Actions** – solution source control and CI

## Repository structure

```
├── assets/          README and portfolio images
├── data/            Demo data (fictional): seeds Dataverse and feeds the Power BI report
├── docs/            Business analysis: problem statement, user stories, data model, process flows
│   └── releases/    Release notes per version
├── powerbi/         Power BI report as a Power BI Project (.pbip)
├── screenshots/     Screenshots per release
├── scripts/         Setup-Houston.ps1 builds the Dataverse data model and loads the demo data
└── solution/        Unpacked Dataverse solution (source)
```

## About the live demo

Houston was built in a Microsoft Power Platform developer environment. Microsoft is retiring those environments (suspended on 15 Dec 2026), so this repository is Houston's permanent home: everything needed to explore or rebuild it lives here. The demo data is fictional, uses two clients (Meridian Bank and Solenne Biosciences) and is frozen on 12 Oct 2026, so the reports always read the same.

## Run it yourself

**Explore the analytics, no Power Platform needed.** The Power BI report reads the CSVs in [`data/`](data) straight from GitHub.

1. Install [Power BI Desktop](https://www.microsoft.com/power-platform/products/power-bi/desktop) and open `powerbi/Houston.pbip`.
2. Click **Refresh**. If asked how to connect to `raw.githubusercontent.com`, choose **Anonymous**.

**Rebuild the full app** (Power Apps, Power Automate and Dataverse) in any Power Platform environment, such as a 30-day trial:

1. Build the tables and load the demo data:
   ```
   powershell -ExecutionPolicy Bypass -File scripts\Setup-Houston.ps1 -OrgUrl https://<your-org>.crm4.dynamics.com
   ```
2. Download the solution zip from the latest [release](https://github.com/DiogoS7/Houston/releases) and import it in **Solutions → Import solution**. It brings the v1.0 app and its three flows.
3. Turn on the flows and set the approver in *Houston - Timesheet approval* to a user in your tenant.

To work on the solution source instead, use the [Power Platform CLI](https://learn.microsoft.com/power-platform/developer/cli/introduction):
```
pac auth create --environment https://<your-org>.crm4.dynamics.com
pac solution pack --zipfile out/Houston.zip --folder solution
pac solution import --path out/Houston.zip
```

## Documentation

- [Problem statement](docs/problem-statement.md)
- [User stories – v1.0 Bench](docs/user-stories.md) · [v1.1 SkillPath](docs/user-stories-v1.1.md)
- [Data model](docs/data-model.md)
- [Process flows](docs/process-flows.md)
- [Release notes](docs/releases/)

## Author

**Diogo Santos** · [LinkedIn](https://www.linkedin.com/in/diogo-santos-b22801243) · [GitHub](https://github.com/DiogoS7)

## License

© 2026 Diogo Santos, all rights reserved. You can look at the code and try it, but not reuse it: see [LICENSE](LICENSE).

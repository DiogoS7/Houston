# Power BI report

The Houston report, saved as a **Power BI Project** (`.pbip`) so the report and the semantic model are stored as text and versioned in Git.

Pages: Utilisation · Bench forecast · Skills · Certifications.

The model loads the CSVs in [`/data`](../data) from GitHub (`raw.githubusercontent.com`, anonymous access), so it needs no Dataverse environment. The demo data is frozen on **12 Oct 2026** (the `As Of Date` measure and the `Weeks` table), so the bench forecast and certification expiry always read the same.

Open `Houston.pbip` in Power BI Desktop and click **Refresh**.

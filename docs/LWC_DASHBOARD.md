# StreamPulse — LWC Analytics & Royalty Dashboard (Task 2.2)

## Overview
Responsive native Salesforce Lightning Web Component (`streamPulseRoyaltyDashboard`) built strictly with SLDS and backed by secure Apex (`StreamPulseDashboardController` — `with sharing`, `WITH USER_MODE`). Zero hardcoded dashboard results and zero external libraries.

---

## Features
- **8 KPI Summary Cards:** Total Studios, Content Titles, Active Licences, Expiring (≤30 Days), Total Views, Total Revenue, Verified Royalties *(displays `Pending Config` rather than zero when Task 1.3 `Royalty_Tier__mdt` is missing)*, and Pending Statements.
- **Missing Configuration Guard:** Amber banner & status pill clearly indicate when Task 1.3 `Royalty_Tier__mdt` is absent so unconfigured statements are never represented as zero payable royalty.
- **8-Control Responsive Filter Bar:** Studio, Content Title, Territory, Search Statements, Year, Month, Licence Status, Statement Status + Reset Filters + Refresh.
- **Royalty Statements Tab (`lightning-datatable`):** Sortable columns, currency formatting, clickable record navigation, calculated Totals bar (Statements, Views, Revenue, Royalties), loading spinner, empty state, and error state.
- **Royalty Lines Tab (`lightning-datatable`):** Content Title, Territory, Licence Ref, Views, Revenue, Applied Tier, Rate (%), Royalty, Status, sortable columns.
- **Licence Monitoring Tab:** Mini status cards (Active/Approved, Pending Approvals, Expiring ≤30 Days, Expired), Expiring Licences table, Pending Approvals table, and Recent Expiry & Lifecycle Alerts table.

---

## Lightning App, Navigation & Role Security
- **Lightning App:** `StreamPulse` (`applications/StreamPulse.app-meta.xml`)
- **App Page & Tab:** `StreamPulse_Dashboard` FlexiPage exposed via `Dashboard` tab (`StreamPulse_Dashboard.tab-meta.xml`)
- **Navigation Tabs:** Dashboard, OTT Content, Studios, Territories, Licence Agreements, View Logs, Royalty Statements, Royalty Lines, Licence Alert Logs, Reports, Dashboards
- **Permission Sets:**
  - `StreamPulse_Data_Model_Access` (full Task 1.1 schema FLS & CRUD)
  - `StreamPulse_Licensing_Manager` (licensing CRUD + read-only royalty visibility + app/dashboard access)
  - `StreamPulse_Finance_Analyst` (royalty/view-log analytics + read-only licensing visibility + app/dashboard access)

---

## Standard Salesforce Reports & Executive Dashboard
- Folder: `StreamPulse Reports` (`StreamPulse_Reports`)
  - `Royalty by Studio` (`Royalty_by_Studio`)
  - `Royalty by Content Title` (`Royalty_by_Content_Title`)
  - `Royalty by Territory` (`Royalty_by_Territory`)
  - `Licence Expiry Monitoring` (`Licence_Expiry_Monitoring`)
- Folder: `StreamPulse Dashboards` (`StreamPulse_Dashboards`)
  - `StreamPulse Executive Dashboard` (`StreamPulse_Executive_Dashboard`, `LoggedInUser` mode — zero hardcoded usernames!)

---

## Dashboard Navigation Instructions
1. Open **StreamPulseDev2** (`00DgK00000fTkuHUAS`) in Lightning Experience.
2. Click the **App Launcher** (9-dot grid) → select **StreamPulse**.
3. The **Dashboard** tab opens `streamPulseRoyaltyDashboard`.
4. Use **Reports** / **Dashboards** tabs in the same app to inspect the 4 standard Salesforce reports and `StreamPulse Executive Dashboard`.

# StreamPulse — OTT Content Licensing & Royalty Engine

A Salesforce Platform solution (API v68.0) that automates OTT content licensing workflows, 30-day expiry monitoring, configurable tiered royalty calculations, and executive analytics using native Lightning Web Components, Batch/Scheduled Apex, Custom Metadata Types, Reports, and Dashboards.

---

## Architecture Highlights

- **Core Data Model (9 custom objects + 1 Custom Metadata Type):** `Studio__c`, `Territory__c`, `OTT_Content__c`, `Licence_Agreement__c`, `Licence_Territory__c` (M:N junction), `View_Log__c`, `Royalty_Statement__c` (with Roll-Up Summaries), `Royalty_Line__c`, `Licence_Alert_Log__c`, and `Royalty_Tier__mdt`.
- **Licence Workflow & Expiry Monitoring:** Active Approval Process (`Licence_Approval_Process`), 7 Workflow Field Updates, 3 bulkified triggers/handlers, `LicenceRenewalService`, `LicenceExpiryMonitorBatch`, `LicenceExpiryMonitorScheduler`, and `Licence_Expiry_Alert` Lightning notifications.
- **Metadata-Driven Tiered Royalty Engine:** `StreamPulseRoyaltyRateProvider` dynamically validates `Royalty_Tier__mdt` (`Progressive` or `Flat Tier`; `PER_VIEW` or `PERCENT_REVENUE`; overlap, inverted-bound, negative-rate, and mixed-method guards). `StreamPulseRoyaltyBatch` (`Database.Stateful`) accumulates **complete monthly group totals** across chunks before computing tier royalties in `finish()`.
- **Analytics & Lightning App:** `StreamPulse` Lightning App featuring the responsive SLDS `streamPulseRoyaltyDashboard` LWC (8 KPI cards, 8-control filter bar, sortable `lightning-datatable` tabs, calculated totals, `Effective Rate` display, missing-config banner), 4 native Salesforce Reports, and `StreamPulse Executive Dashboard`.
- **Role-Based Security:** `StreamPulse_Data_Model_Access`, `StreamPulse_Licensing_Manager`, and `StreamPulse_Finance_Analyst` permission sets enforcing `with sharing`, `WITH USER_MODE`, and explicit CRUD/FLS checks.

---

## Project Structure

```text
force-app/main/default/
  applications/         StreamPulse.app-meta.xml
  approvalProcesses/    Licence_Agreement__c.Licence_Approval_Process
  classes/              12 production/controller classes + 6 Apex test classes
  customMetadata/       4 Royalty_Tier__mdt records (3 active DEMO + 1 inactive example)
  dashboards/           StreamPulse_Executive_Dashboard
  flexipages/           StreamPulse_Dashboard
  layouts/              9 object page layouts
  lwc/                  streamPulseRoyaltyDashboard
  notificationtypes/    Licence_Expiry_Alert
  objects/              9 custom objects + Royalty_Tier__mdt (128 custom fields, 14 VRs)
  permissionsets/       Data Model Access, Licensing Manager, Finance Analyst
  reports/              4 native reports under StreamPulse_Reports
  tabs/                 Dashboard tab + 8 custom object tabs
  triggers/             3 bulkified triggers
  workflows/            7 Workflow Field Updates
scripts/apex/           Sample data generator & demo seed scripts
docs/                   Architecture, data dictionary, audit & test reports
submission/             SkillWallet deliverable summaries & PDFs
```

---

## Installation & Deployment (Salesforce CLI)

Prerequisites: Salesforce CLI (`sf`), Node.js LTS (optional for LWC linting/formatting), and an authenticated Salesforce org.

```bash
# 1. Verify target org
sf org display --target-org <OrgAlias>

# 2. Deploy data model, custom metadata, tabs, layouts, workflow & data model permission set
sf project deploy start --target-org <OrgAlias> \
  --source-dir force-app/main/default/objects/Studio__c \
  --source-dir force-app/main/default/objects/Territory__c \
  --source-dir force-app/main/default/objects/OTT_Content__c \
  --source-dir force-app/main/default/objects/Licence_Agreement__c \
  --source-dir force-app/main/default/objects/Licence_Territory__c \
  --source-dir force-app/main/default/objects/View_Log__c \
  --source-dir force-app/main/default/objects/Royalty_Statement__c \
  --source-dir force-app/main/default/objects/Royalty_Line__c \
  --source-dir force-app/main/default/objects/Licence_Alert_Log__c \
  --source-dir force-app/main/default/objects/Royalty_Tier__mdt \
  --source-dir force-app/main/default/customMetadata \
  --source-dir force-app/main/default/tabs/Studio__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/Territory__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/OTT_Content__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/Licence_Agreement__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/View_Log__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/Royalty_Statement__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/Royalty_Line__c.tab-meta.xml \
  --source-dir force-app/main/default/tabs/Licence_Alert_Log__c.tab-meta.xml \
  --source-dir force-app/main/default/layouts \
  --source-dir force-app/main/default/notificationtypes \
  --source-dir force-app/main/default/workflows \
  --source-dir force-app/main/default/approvalProcesses \
  --source-dir force-app/main/default/permissionsets/StreamPulse_Data_Model_Access.permissionset-meta.xml

# 3. Deploy Apex, triggers, LWC, app, flexipage, reports, dashboard & role permission sets
sf project deploy start --target-org <OrgAlias> \
  --source-dir force-app/main/default/classes \
  --source-dir force-app/main/default/triggers \
  --source-dir force-app/main/default/lwc/streamPulseRoyaltyDashboard \
  --source-dir force-app/main/default/flexipages/StreamPulse_Dashboard.flexipage-meta.xml \
  --source-dir force-app/main/default/tabs/StreamPulse_Dashboard.tab-meta.xml \
  --source-dir force-app/main/default/applications/StreamPulse.app-meta.xml \
  --source-dir force-app/main/default/permissionsets/StreamPulse_Licensing_Manager.permissionset-meta.xml \
  --source-dir force-app/main/default/permissionsets/StreamPulse_Finance_Analyst.permissionset-meta.xml \
  --source-dir force-app/main/default/reports \
  --source-dir force-app/main/default/dashboards \
  --test-level RunSpecifiedTests \
  --tests StreamPulseRoyaltyServiceTest \
  --tests StreamPulseRoyaltyBatchTest \
  --tests StreamPulseRoyaltySchedulerTest \
  --tests StreamPulseRoyaltyConfigAndBulkTest \
  --tests LicenceWorkflowTest \
  --tests StreamPulseDashboardControllerTest

# 4. Assign permission sets to authorized users
sf org assign permset --name StreamPulse_Data_Model_Access --name StreamPulse_Licensing_Manager --name StreamPulse_Finance_Analyst --target-org <OrgAlias>
```

---

## Testing & Verification

```bash
sf apex run test --target-org <OrgAlias> \
  --tests StreamPulseRoyaltyServiceTest \
  --tests StreamPulseRoyaltyBatchTest \
  --tests StreamPulseRoyaltySchedulerTest \
  --tests StreamPulseRoyaltyConfigAndBulkTest \
  --tests LicenceWorkflowTest \
  --tests StreamPulseDashboardControllerTest \
  --code-coverage --result-format human --wait 10
```

Latest verified run on `StreamPulseDev3` (`707ak00002Mp95s`): **22 / 22 PASS (100%)**, **92% StreamPulse coverage** (`1,167 / 1,267`), **88% org-wide coverage**.

### Sample Data & Demo Scripts
- [scripts/apex/seed_demo_data_dev2.apex](scripts/apex/seed_demo_data_dev2.apex) — seeds clearly labelled `[DEMO]` records producing ₹48,600.00 INR in verified demo royalties (reconciled identically across Studio, Content Title, and Territory groupings).
- [scripts/apex/generate_sample_view_logs.apex](scripts/apex/generate_sample_view_logs.apex) — parameterized chunked generator for Sandbox/Enterprise 10,000+ persistent DB load testing.

---

## Important Disclosures
1. **Demo Royalty Rates:** Active `Royalty_Tier__mdt` records (`0.10`, `0.08`, `0.05` INR/view, Progressive) are **synthetic demonstration rates** — replace with approved commercial rates in **Setup → Custom Metadata Types → Royalty Tier** before live payouts.
2. **Developer Edition Storage Limit:** Dev Edition orgs provide `5 MB` Data Storage (~2,500 records). A persistent 10,000-row DB load test requires a Sandbox/Enterprise org (>20 MB). The 10,000-row benchmark reported in `docs/` is a separate **in-memory chunked accumulation benchmark**.
3. **Scheduled Jobs:** On `StreamPulseDev3`, both `StreamPulse Daily Licence Expiry Monitor` (`08eak00001OuKdmAAF`, daily 06:00 AM IST) and `StreamPulse Monthly Royalty` (`08eak00001Ou3QDAAZ`, 1st of month 02:00 AM IST) are **activated in `WAITING` state (`TimesTriggered = 0`)**. For fresh deployments, neither job is auto-scheduled — activate explicitly after replacing `[DEMO]` rates and obtaining owner approval.

---

## Documentation
- [docs/DATA_MODEL.md](docs/DATA_MODEL.md) | [docs/DATA_DICTIONARY.md](docs/DATA_DICTIONARY.md)
- [docs/LICENCE_WORKFLOW.md](docs/LICENCE_WORKFLOW.md)
- [docs/CUSTOM_METADATA_CONFIGURATION.md](docs/CUSTOM_METADATA_CONFIGURATION.md)
- [docs/ROYALTY_PROCESSOR.md](docs/ROYALTY_PROCESSOR.md)
- [docs/BULKIFICATION_AUDIT.md](docs/BULKIFICATION_AUDIT.md)
- [docs/LWC_DASHBOARD.md](docs/LWC_DASHBOARD.md)
- [docs/INTEGRATION_STATUS.md](docs/INTEGRATION_STATUS.md)
- [submission/README.md](submission/README.md)

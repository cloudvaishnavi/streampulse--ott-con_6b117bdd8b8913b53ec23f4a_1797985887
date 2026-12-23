# StreamPulse — Core Data Model (Task 1.1)

## Overview

StreamPulse is a Salesforce-based OTT Content Licensing & Royalty Engine. This document describes the core Task 1.1 data model designed from `requirements/Data Model & Licence Workflow Foundation1.docx` and extended cleanly from the pre-existing `OTT_Content__c` custom object.

**Target Org (Task 1.1):** `MyProjectDev` (`00DgK00000fWunRUAS`, API v68.0)  
**Protected Unrelated Objects (Untouched):** `Train__c`, `Booking__c`, `Passenger__c`

---

## Entity-Relationship Diagram

```mermaid
erDiagram
    STUDIO ||--o{ OTT_CONTENT : "owns (Lookup)"
    STUDIO ||--o{ LICENCE_AGREEMENT : "grants (Lookup Restrict)"
    STUDIO ||--o{ VIEW_LOG : "attributed (Lookup)"
    STUDIO ||--o{ ROYALTY_STATEMENT : "receives (Lookup Restrict)"
    STUDIO ||--o{ ROYALTY_LINE : "grouped by (Lookup Restrict)"

    OTT_CONTENT ||--o{ LICENCE_AGREEMENT : "licensed under (Lookup Restrict)"
    OTT_CONTENT ||--o{ VIEW_LOG : "viewed in (Lookup Restrict)"
    OTT_CONTENT ||--o{ ROYALTY_LINE : "accounted in (Lookup Restrict)"

    TERRITORY ||--o{ LICENCE_TERRITORY : "scoped in (Lookup Restrict)"
    TERRITORY ||--o{ LICENCE_AGREEMENT : "primary territory (Lookup)"
    TERRITORY ||--o{ VIEW_LOG : "occurred in (Lookup Restrict)"
    TERRITORY ||--o{ ROYALTY_LINE : "grouped by (Lookup Restrict)"

    LICENCE_AGREEMENT ||--|{ LICENCE_TERRITORY : "covers (Master-Detail)"
    LICENCE_AGREEMENT ||--o{ LICENCE_ALERT_LOG : "tracks alerts (Master-Detail)"
    LICENCE_AGREEMENT ||--o{ LICENCE_AGREEMENT : "renewed from (Self-Lookup)"
    LICENCE_AGREEMENT ||--o{ VIEW_LOG : "matched to (Lookup)"
    LICENCE_AGREEMENT ||--o{ ROYALTY_LINE : "applied to (Lookup)"

    ROYALTY_STATEMENT ||--|{ ROYALTY_LINE : "contains (Master-Detail)"
```

---

## Object Inventory

| Label | API Name | Status | Name Field | Sharing Model | Purpose |
|---|---|---|---|---|---|
| Studio | `Studio__c` | New (Task 1.1) | `Studio Name` (Text) | ReadWrite | Content owners / studio partners |
| Territory | `Territory__c` | New (Task 1.1) | `Territory Name` (Text) | ReadWrite | Geographical licensing regions |
| OTT Content | `OTT_Content__c` | **Existing — Preserved & Extended** | `Content Name` (Text) | ReadWrite | Movies and web series catalogue |
| Licence Agreement | `Licence_Agreement__c` | New (Task 1.1) | `Licence Number` (`LIC-{00000}`) | ReadWrite | Commercial content licence terms & lifecycle |
| Licence Territory | `Licence_Territory__c` | New (Task 1.1) | `Licence Territory ID` (`LT-{00000}`) | ControlledByParent | Junction object (M:N `Licence_Agreement__c` ↔ `Territory__c`) |
| View Log | `View_Log__c` | New (Task 1.1) | `View Log ID` (`VL-{0000000}`) | ReadWrite | Daily OTT viewership and usage records |
| Royalty Statement | `Royalty_Statement__c` | New (Task 1.1) | `Statement Number` (`RS-{00000}`) | ReadWrite | Monthly studio royalty statement header (with Roll-Up Summaries) |
| Royalty Line | `Royalty_Line__c` | New (Task 1.1) | `Line Number` (`RL-{000000}`) | ControlledByParent | Monthly breakdown by Studio, Content, Territory, and Licence |
| Licence Alert Log | `Licence_Alert_Log__c` | New (Task 1.1) | `Alert ID` (`LA-{00000}`) | ControlledByParent | Deduplicated alert trail supporting future 30-day expiry workflow |

---

## Preserved Existing `OTT_Content__c` Components

None of the pre-existing `OTT_Content__c` components were deleted, renamed, or overwritten:

- Standard `Name` field (`Content Name`, Text)
- `All` list view (`filterScope = Everything`)
- `Content_ID__c` (AutoNumber, `OTT-{0000}`)
- `Content_Type__c` (Picklist: Movie, Web Series — Required)
- `Genre__c` (Picklist: Action, Comedy, Drama, Thriller, Horror, Romance, Science Fiction, Documentary, Animation — Required)
- `Language__c` (Picklist: English, Hindi, Kannada, Telugu, Tamil, Malayalam, Marathi, Bengali, Other — Required)
- `Release_Date__c` (Date — Required)

Only missing Task 1.1 fields, 1 validation rule, 1 tab, and 1 page layout were added:

- `Studio__c` (Lookup → `Studio__c`)
- `Duration_Minutes__c` (Number 5,0)
- `Maturity_Rating__c` (Picklist: U, U/A 7+, U/A 13+, U/A 16+, A, PG, PG-13, R)
- `Active__c` (Checkbox, default `true`)
- `Synopsis__c` (LongTextArea 10,000)
- Validation rule: `Duration_Must_Be_Positive`
- Custom tab: `OTT_Content__c`
- Page layout: `OTT_Content__c-OTT Content Layout`

---

## Key Relationship Design Decisions

1. **Many-to-Many Licensing Scope (`Licence_Territory__c`):** Connects `Licence_Agreement__c` (Master-Detail, enables native Roll-Up Summary `Territory_Count__c`) to `Territory__c` (Lookup, Restrict delete). `Composite_Key__c` (Unique External ID) enforces deduplication.
2. **Primary Territory Shortcut (`Licence_Agreement__c.Primary_Territory__c`):** Optional Lookup for simple reporting/filtering while full multi-territory scope uses `Licence_Territory__c`.
3. **Renewal Lineage (`Licence_Agreement__c.Previous_Licence__c`):** Self-lookup preserving audit trail across renewed licences.
4. **Royalty Header-Detail (`Royalty_Statement__c` → `Royalty_Line__c`):** Master-Detail enables native Roll-Up Summaries (`Total_Views__c`, `Total_Revenue__c`, `Total_Royalty_Amount__c`, `Line_Count__c`).
5. **Alert Deduplication Foundation (`Licence_Alert_Log__c`):** Master-Detail to `Licence_Agreement__c` with unique External ID `Alert_Key__c` so the upcoming Task 1.2 workflow can guarantee duplicate-free 30-day expiry alerts.
6. **Idempotent External IDs:** `Studio_Code__c`, `Territory_Code__c`, `Agreement_Reference__c`, `Composite_Key__c`, `External_Log_ID__c`, `Statement_Key__c`, `Line_Key__c`, `Alert_Key__c` — supports clean multi-org portability with zero hardcoded record IDs.

---

## Validation Rules (Data Model Integrity)

| Object | Rule API Name | Condition | Error Message |
|---|---|---|---|
| `OTT_Content__c` | `Duration_Must_Be_Positive` | `NOT(ISBLANK(Duration_Minutes__c)) && Duration_Minutes__c <= 0` | Duration must be greater than zero minutes. |
| `Licence_Agreement__c` | `End_Date_After_Start_Date` | `Licence_End_Date__c < Licence_Start_Date__c` | Licence End Date cannot be earlier than Licence Start Date. |
| `Licence_Agreement__c` | `Licence_Fee_Non_Negative` | `NOT(ISBLANK(Licence_Fee__c)) && Licence_Fee__c < 0` | Licence Fee cannot be negative. |
| `Licence_Agreement__c` | `Min_Guarantee_Non_Negative` | `NOT(ISBLANK(Minimum_Guarantee__c)) && Minimum_Guarantee__c < 0` | Minimum Guarantee cannot be negative. |
| `Licence_Agreement__c` | `Royalty_Rate_Range` | `NOT(ISBLANK(Royalty_Rate__c)) && (Royalty_Rate__c < 0 \|\| Royalty_Rate__c > 100)` | Contract Royalty Rate must be between 0% and 100%. |
| `Licence_Agreement__c` | `Prevent_Active_Without_Approval` | `AND(ISCHANGED(Licence_Status__c), ISPICKVAL(Licence_Status__c, "Active"), NOT(ISPICKVAL(Approval_Status__c, "Approved")))` | A licence agreement must be Approved before moving to Active status. |
| `Licence_Territory__c` | `Effective_Dates_Valid` | `AND(NOT(ISBLANK(Effective_From__c)), NOT(ISBLANK(Effective_To__c)), Effective_To__c < Effective_From__c)` | Effective To cannot be earlier than Effective From. |
| `View_Log__c` | `View_Count_Non_Negative` | `View_Count__c < 0` | View Count cannot be negative. |
| `View_Log__c` | `Revenue_Non_Negative` | `NOT(ISBLANK(Revenue_Amount__c)) && Revenue_Amount__c < 0` | Revenue Amount cannot be negative. |
| `Royalty_Statement__c` | `Period_Month_Range` | `OR(Period_Month__c < 1, Period_Month__c > 12)` | Period Month must be between 1 and 12. |
| `Royalty_Statement__c` | `Period_Dates_Valid` | `Period_End_Date__c < Period_Start_Date__c` | Period End Date cannot be earlier than Period Start Date. |
| `Royalty_Line__c` | `Line_View_Count_Non_Negative` | `View_Count__c < 0` | View Count cannot be negative. |
| `Royalty_Line__c` | `Line_Royalty_Non_Negative` | `Royalty_Amount__c < 0` | Royalty Amount cannot be negative. |

---

## Multi-Org Portability Notes

All Task 1.1 metadata is pure Salesforce DX source XML with **zero hardcoded org-specific record IDs**. To deploy Task 1.1 to a second authorized Salesforce org (e.g., for Task 1.2), deploy only:

- `force-app/main/default/objects/{Studio__c,Territory__c,OTT_Content__c,Licence_Agreement__c,Licence_Territory__c,View_Log__c,Royalty_Statement__c,Royalty_Line__c,Licence_Alert_Log__c}`
- `force-app/main/default/tabs/`
- `force-app/main/default/layouts/`

> **Note:** `OTT_Content__c` includes its base object metadata and original 5 fields in this repo, so deploying it to a fresh org recreates the complete object cleanly; on an org where `OTT_Content__c` already exists, verify existing fields before deploying.

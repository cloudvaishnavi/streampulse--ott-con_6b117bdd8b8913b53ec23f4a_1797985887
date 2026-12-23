# StreamPulse — Batch Apex Royalty Processor (Task 2.1)

## Architecture & Execution Flow

```mermaid
flowchart TD
    S["StreamPulseRoyaltyScheduler<br/>(Schedulable, concurrency guard)"] -->|"previous month or explicit YYYY-MM"| B["StreamPulseRoyaltyBatch<br/>(Database.Batchable + Stateful)"]
    B -->|"start(): selective QueryLocator<br/>View_Date__c in [start, end]"| E["execute(scope)<br/>Accumulate complete monthly totals<br/>Update per-log Processing_Status__c"]
    E -->|"after ALL chunks finish"| F["finish()<br/>Single call on COMPLETE group totals"]
    F --> SVC["StreamPulseRoyaltyService<br/>(Licence eligibility, currency guard,<br/>Progressive / Flat calculation)"]
    SVC --> RP["StreamPulseRoyaltyRateProvider<br/>(Dynamic Royalty_Tier__mdt lookup)"]
    SVC --> RS["Upsert Royalty_Statement__c<br/>by Statement_Key__c"]
    RS --> RL["Upsert Royalty_Line__c<br/>by Line_Key__c"]
```

### Why `Database.Stateful` Accumulation + `finish()` Calculation?
A single `(Studio, Content, Territory)` group can span dozens of batch chunks (e.g., 10,000+ daily `View_Log__c` rows split into 50 chunks of 200). Calculating tiered royalties inside `execute()` would wrongly reset every chunk to Tier 1!  
Instead, `StreamPulseRoyaltyBatch`:
1. Accumulates only lightweight `(totalViews, totalRevenue, logCount)` counters per group inside `Stateful` memory during `execute()`.
2. Calculates tiered royalties **exactly once in `finish()`** against the **complete monthly group total**.
3. Upserts `Royalty_Statement__c` (key: `<StudioId>_<YYYY-MM>`) and `Royalty_Line__c` (key: `<StudioId>_<ContentId>_<TerritoryId>_<LicenceId|UNLICENSED>_<YYYY-MM>`) idempotently — reruns never create duplicates.

---

## Apex Class Responsibilities

| Class | Role |
|---|---|
| `StreamPulseRoyaltyRateProvider.cls` | Integration contract DTOs, `IRateProvider` interface, dynamic `Royalty_Tier__mdt` lookup (no hardcoded rates, no Task 1.3 collision), `@TestVisible` test seam. |
| `StreamPulseRoyaltyService.cls` | Pure calculation engine: period date windows, `Progressive` & `Flat Tier` strategies, `PER_VIEW` & `PERCENT_REVENUE` bases, `HALF_UP` 2-decimal currency rounding, licence eligibility rules, currency-mismatch guard, bulk idempotent Statement/Line upsert. |
| `StreamPulseRoyaltyBatch.cls` | `Database.Batchable<SObject>` + `Database.Stateful` processor for 10,000+ `View_Log__c` records; tracks execution metrics and peak SOQL/DML/heap per chunk. |
| `StreamPulseRoyaltyScheduler.cls` | `Schedulable` entry point supporting previous-month default, explicit `(year, month)`, safe batch-size clamping (`1..2000`), and duplicate concurrent job protection via `AsyncApexJob`. |
| `StreamPulseRoyaltyServiceTest.cls` | Unit tests for tier boundaries, rounding, strategies, missing config, period dates, licence eligibility, and currency mismatch. |
| `StreamPulseRoyaltyBatchTest.cls` | Integration tests for multi-studio/title/territory, multi-chunk group totals, idempotent rerun, missing metadata, invalid/unlicensed logs, empty datasets, and 10,000-row chunked accumulation. |
| `StreamPulseRoyaltySchedulerTest.cls` | Tests cron scheduling, explicit launch, batch-size clamping, and concurrent execution guard. |

---

## Licence Eligibility Rules (Task 1.2 Dependency)

A `Licence_Agreement__c` is eligible for period `[periodStart, periodEnd]` when:
- `Approval_Status__c == 'Approved'`
- `Licence_Status__c` is `Approved`, `Active`, or `Expiring Soon` — **OR** `Expired` with `Licence_End_Date__c >= periodStart` (overlapping the historical month).
- Date overlap: `Licence_Start_Date__c <= periodEnd` AND `Licence_End_Date__c >= periodStart`.
- Territory match: active `Licence_Territory__c` junction record (whose optional `Effective_From__c`/`Effective_To__c` overlap the period) **or** `Primary_Territory__c` fallback.

`Draft`, `Pending Approval`, `Rejected`, `Suspended`, `Terminated`, and licences expired *before* `periodStart` are strictly excluded; matching logs and lines are flagged `Unlicensed`.

---

## Manual Execution & Scheduling

> **Important:** Do **NOT** activate a recurring live schedule until Task 1.3 `Royalty_Tier__mdt` records are deployed and approved by the project owner.

```apex
// On-demand previous month
Database.executeBatch(new StreamPulseRoyaltyBatch(), 200);

// On-demand explicit period (e.g., November 2026)
Database.executeBatch(new StreamPulseRoyaltyBatch(2026, 11), 200);

// Activate monthly schedule (1st of month, 02:00 AM org time) — ONLY after Task 1.3 approval!
// StreamPulseRoyaltyScheduler.scheduleMonthly();
```

---

## Synthetic Sample Data Generation

Use [generate_sample_view_logs.apex](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/scripts/apex/generate_sample_view_logs.apex) (parameterized by `startOffset` and `chunkSize`).

- **Developer Edition Org Warning:** `MyProjectDev` has **5 MB total Data Storage** (~2,500 standard 2 KB records). Keep `chunkSize = 200` for quick smoke checks there, and execute `10,000+` persistent record tests in a Sandbox/Enterprise org using `startOffset = 0, 1000, 2000, ..., 9000`.
- Cleanup: `DELETE [SELECT Id FROM View_Log__c WHERE External_Log_ID__c LIKE 'LOADTEST-%'];`

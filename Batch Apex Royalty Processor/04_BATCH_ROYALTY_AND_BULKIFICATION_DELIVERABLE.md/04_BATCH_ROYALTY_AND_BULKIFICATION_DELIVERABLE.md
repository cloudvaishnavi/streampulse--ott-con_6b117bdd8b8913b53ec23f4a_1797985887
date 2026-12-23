# Deliverable 4 — Batch Apex Royalty Processor & Bulkification (Tasks 2.1 & 2.3)

**Status:** **PASS** *(persistent 10k DB test constrained by 5 MB Dev Edition storage)*  
**Org:** `StreamPulseDev3` (`00Dak00001Qt9U8EAJ`)  
**Test Run (`707ak00002Mp95s`):** **22 / 22 PASS (100%)**, **`92%` StreamPulse coverage** (`1,167/1,267`)

## Components & Coverage
- `StreamPulseRoyaltyBatch` — **`93%`** (`114/123`): `Database.Batchable<SObject>` + `Database.Stateful`, accumulates complete monthly group totals across chunks before computing tier royalties in `finish()`.
- `StreamPulseRoyaltyService` — **`92%`** (`330/359`): idempotent upserts by `Statement_Key__c`/`Line_Key__c`, currency-mismatch error guard, **`Unlicensed`/`Error` statement header fix** (`Pending Review`, never `Calculated`).
- `StreamPulseRoyaltyRateProvider` — **`95%`** (`160/169`): dynamic `Royalty_Tier__mdt` reader & validator.
- `StreamPulseRoyaltyScheduler` — **`87%`** (`26/30`): previous-month & explicit period support, duplicate concurrent execution guard. **Live schedule ACTIVE (`WAITING`, `TimesTriggered = 0`):** `StreamPulse Monthly Royalty` (`08eak00001Ou3QDAAZ`, `0 0 2 1 * ?`, next fire `2027-01-01 02:00 AM IST`). *Scheduled only — no automatic execution has occurred yet.*

## Database-Backed Tests vs Simulated In-Memory Benchmark
- **Persistent DB Bulk Tests (real Salesforce DML & Batch Apex):**
  - `testUnlicensedStatementMovesToPendingReviewAndBulk200Persistent` (`4,119 ms`): 200 real `View_Log__c` rows → licensed studio `14,000.00 INR` (`Calculated`), unlicensed studio `0.00 INR` (`Pending Review`).
  - `testMultiChunkGroupTotalCorrectnessAndIdempotency`: 200 real `View_Log__c` rows across 4 chunks of 50 + full rerun → 1 Statement, 1 Line, `92,000.00` (complete-group total).
  - `testBulkLicenceCreation`: 200 real `Licence_Agreement__c` rows + 200 synced junctions.
- **Simulated 10,000-Row In-Memory Benchmark (NOT persistent DB):**
  - 10,000 synthetic rows across 50 chunks × 200 in `Database.setSavepoint()` rollback against real `Royalty_Tier__mdt` → `Calculated`, `1,200,000` views, CPU **`304 ms`**, Heap **`4,077 B`**, SOQL **`4`**, DML **`2`**.
  - **Storage Disclosure:** `StreamPulseDev3` has `DataStorageMB = 5 MB`; persistent 10,000-row DB load test requires Sandbox/Enterprise org (>20 MB) using [generate_sample_view_logs.apex](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/scripts/apex/generate_sample_view_logs.apex).

## Live Demo Reconciliation (`2026-11`, `₹48,600.00 INR`)
- `RS-00001` `[DEMO] Horizon Pictures`: `227,000` views, **`₹21,800.00`**, `Calculated`
- `RS-00002` `[DEMO] Zenith Originals`: `310,000` views, **`₹26,800.00`**, `Calculated`
- `RS-00003` `[DEMO] Aurora Studios`: `54,000` views, **`₹0.00`**, `Pending Review` (unlicensed)
- **Grand Total:** **`₹48,600.00 INR`**

## Recommended Screenshots
1. Setup → Apex Test Execution showing Run ID `707ak00002Mp95s` (22/22 PASS, 92% coverage).
2. Royalty Statements list view showing `RS-00001`, `RS-00002`, `RS-00003`.
3. Setup → Apex Jobs showing completed batch executions.

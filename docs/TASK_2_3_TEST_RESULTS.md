# StreamPulse — Task 2.3 Test Results & Governor Benchmarks

**Target Org:** `StreamPulseDev3` (`00Dak00001Qt9U8EAJ`)  
**Deploy & Test ID:** `0Afak00000xnkz1CAA`  
**Overall Tests:** **22 / 22 PASSED**, **0 Failures**, `20,610 ms`  
**Overall StreamPulse Coverage:** **`1,159 / 1,254 (92.4%)`**

---

## Per-Class & Trigger Coverage (Actual Measured)
| Component | Covered / Total | Coverage % |
|---|---:|---:|
| `LicenceAgreementTrigger` | 8 / 8 | **100.0%** |
| `LicenceExpiryMonitorScheduler` | 4 / 4 | **100.0%** |
| `LicenceTerritoryTrigger` | 1 / 1 | **100.0%** |
| `ViewLogTrigger` | 1 / 1 | **100.0%** |
| `StreamPulseDashboardController` | 234 / 241 | **97.1%** |
| `LicenceRenewalService` | 49 / 51 | **96.1%** |
| `ViewLogTriggerHandler` | 19 / 20 | **95.0%** |
| `StreamPulseRoyaltyRateProvider` | 160 / 169 | **94.7%** |
| `StreamPulseRoyaltyBatch` | 114 / 123 | **92.7%** |
| `StreamPulseRoyaltyService` | 330 / 359 | **91.9%** |
| `LicenceExpiryMonitorBatch` | 54 / 60 | **90.0%** |
| `StreamPulseRoyaltyScheduler` | 26 / 30 | **86.7%** |
| `LicenceAgreementTriggerHandler` | 154 / 181 | **85.1%** |
| `LicenceTerritoryTriggerHandler` | 5 / 6 | **83.3%** |
| **Total** | **1,159 / 1,254** | **92.4%** |

---

## Persistent Database Tests vs Simulated In-Memory Benchmark (Strictly Separated)

### 1. Persistent Database Bulk Tests (Real Salesforce DML & Batch Apex)
- `StreamPulseRoyaltyConfigAndBulkTest.testUnlicensedStatementMovesToPendingReviewAndBulk200Persistent` — **PASS (`3,212 ms`)**:
  - Inserted **200 real `View_Log__c` records** (150 licensed + 50 unlicensed).
  - Executed `StreamPulseRoyaltyBatch(2026, 11)` against real deployed `Royalty_Tier__mdt`.
  - Licensed studio statement: `150,000` views, **`14,000.00` INR**, `Statement_Status__c = 'Calculated'`.
  - Unlicensed studio statement: `25,000` views, `0.00`, **`Statement_Status__c = 'Pending Review'`** (bug fixed!).
- `StreamPulseRoyaltyBatchTest.testMultiChunkGroupTotalCorrectnessAndIdempotency` — **PASS (`4,094 ms`)**:
  - 200 real `View_Log__c` rows across 4 chunks of 50 + full rerun → 1 Statement, 1 Line, `92,000.00` exact complete-group total.
- `LicenceWorkflowTest.testBulkLicenceCreation` — **PASS (`2,749 ms`)**:
  - 200 real `Licence_Agreement__c` rows + 200 synced `Licence_Territory__c` junctions inserted in bulk.
- **Storage Limitation:** `DataStorageMB: max = 5 MB, remaining = 5 MB` in `StreamPulseDev3`. A persistent 10,000-row DB test (~20 MB) **was NOT executed** in this Developer Edition org; use [generate_sample_view_logs.apex](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/scripts/apex/generate_sample_view_logs.apex) in a Sandbox/Enterprise org.

### 2. Simulated 10,000-Row In-Memory Chunked Benchmark (NOT equivalent to persistent DB)
Executed on `StreamPulseDev3` inside `Database.setSavepoint()` rollback (`bench_10k.apex`) against **real deployed `Royalty_Tier__mdt`**:
- `BENCH_10K_LOGS = 10,000` (50 chunks × 200)
- `BENCH_10K_VIEWS = 1,200,000` | `BENCH_10K_REVENUE = 10,000.00`
- `BENCH_10K_STATUS = Calculated`
- `BENCH_10K_CPU_DELTA_MS = 304 ms` (limit: 10,000 ms sync / 60,000 ms async)
- `BENCH_10K_HEAP_BYTES = 4,077 B` (4.0 KB; limit: 6 MB sync / 12 MB async)
- `BENCH_10K_SOQL_DELTA = 4` (limit: 100 sync / 200 async)
- `BENCH_10K_DML_DELTA = 2` (limit: 150)

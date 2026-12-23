# StreamPulse — Task 2.1 Test Results & Governor Benchmarks

**Org:** `MyProjectDev` (`00DgK00000fWunRUAS`, API v68.0)  
**Deploy & Test ID:** `0AfgK00000fUGnhSAG`  
**Result:** **Succeeded — 14 / 14 Tests Passed, 0 Failures, 0 Coverage Warnings**  
**Total Test Execution Time:** `8,784 ms`

---

## Code Coverage (Actual Measured)

| Apex Class | Lines Covered / Total | Coverage % | Minimum Required |
|---|---:|---:|---:|
| `StreamPulseRoyaltyBatch` | `114 / 123` | **92.7%** | 75% |
| `StreamPulseRoyaltyRateProvider` | `141 / 153` | **92.2%** | 75% |
| `StreamPulseRoyaltyService` | `315 / 342` | **92.1%** | 75% |
| `StreamPulseRoyaltyScheduler` | `26 / 30` | **86.7%** | 75% |
| **Overall Task 2.1** | **`596 / 648`** | **92.0%** | **75%** |

*(All assertions use the modern `Assert` class. Zero `SeeAllData=true` tests.)*

---

## Test Method Results (14 / 14 PASS)

| Test Class | Test Method | Result | Duration |
|---|---|---|---:|
| `StreamPulseRoyaltyBatchTest` | `testEmptyDatasetNoStatementsCreated` | PASS | 241 ms |
| `StreamPulseRoyaltyBatchTest` | `testMissingCustomMetadataHandledGracefully` | PASS | 1,185 ms |
| `StreamPulseRoyaltyBatchTest` | `testMultiChunkGroupTotalCorrectnessAndIdempotency` | PASS | 3,376 ms |
| `StreamPulseRoyaltyBatchTest` | `testMultiStudioTitleTerritoryAndPeriodBoundaries` | PASS | 925 ms |
| `StreamPulseRoyaltyBatchTest` | `testTenThousandRecordChunkedAggregationInMemory` | PASS | 1,320 ms |
| `StreamPulseRoyaltySchedulerTest` | `testDuplicateConcurrentExecutionGuard` | PASS | 93 ms |
| `StreamPulseRoyaltySchedulerTest` | `testScheduleDefaultAndExplicitPeriod` | PASS | 474 ms |
| `StreamPulseRoyaltyServiceTest` | `testCurrencyMismatchFlaggedAsError` | PASS | 423 ms |
| `StreamPulseRoyaltyServiceTest` | `testCustomMetadataRowMappingAndTerritoryFallback` | PASS | 95 ms |
| `StreamPulseRoyaltyServiceTest` | `testFlatTierPerViewAndPercentRevenue` | PASS | 93 ms |
| `StreamPulseRoyaltyServiceTest` | `testLicenceEligibilityRules` | PASS | 91 ms |
| `StreamPulseRoyaltyServiceTest` | `testMissingInvalidAndEdgeConfigurations` | PASS | 119 ms |
| `StreamPulseRoyaltyServiceTest` | `testPeriodWindowAndValidation` | PASS | 97 ms |
| `StreamPulseRoyaltyServiceTest` | `testProgressivePerViewTierBoundaries` | PASS | 89 ms |

---

## 10,000-Record Load & Governor-Limit Verification

### Storage Constraint Disclosure
`sf org list limits --target-org MyProjectDev` reported:
- `DataStorageMB`: **`max = 5 MB, remaining = 5 MB`** (~2,500 standard 2 KB records max).

Therefore, inserting **10,000 persistent `View_Log__c` records** (~20 MB) into this Developer Edition org was **NOT** executed to avoid `STORAGE_LIMIT_EXCEEDED`. A parameterized chunked loader ([generate_sample_view_logs.apex](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/scripts/apex/generate_sample_view_logs.apex)) is provided for Sandbox/Enterprise orgs.

### Executed 10,000-Row Chunked In-Memory Accumulation Benchmark (`bench_10k.apex`)
Executed live on `MyProjectDev` inside a `Database.setSavepoint()` rollback transaction (0 persistent records left):
- **Accumulated logs:** `10,000` (50 chunks × 200 rows)
- **Aggregated views:** `1,200,000` | **Revenue:** `10,000.00`
- **Statements / Lines upserted:** `1` / `1`
- **Statement Status:** `Missing Config` (production `CustomMetadataRateProvider` correctly refused to fabricate rates)
- **CPU delta:** **`475 ms`** (limit: 10,000 ms sync / 60,000 ms async)
- **Heap size:** **`3,707 bytes`** (3.6 KB; limit: 6 MB sync / 12 MB async)
- **SOQL delta:** **`4`** (limit: 100 sync / 200 async)
- **DML delta:** **`2`** (limit: 150)

### Multi-Chunk Persistent DB Batch Verification
`StreamPulseRoyaltyBatchTest.testMultiChunkGroupTotalCorrectnessAndIdempotency` inserted **200 real `View_Log__c` records** (1,200,000 total views for one group), processed them across **4 chunks of 50**, reran all 4 chunks for idempotency, and verified:
- Single `Royalty_Statement__c` & single `Royalty_Line__c` (0 duplicates)
- Royalty calculated on complete monthly total (`92,000.00` synthetic progressive fixture), **not** per-chunk partials (`4 × 26,000 = 104,000.00`).

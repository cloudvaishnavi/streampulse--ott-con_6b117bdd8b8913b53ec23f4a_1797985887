# StreamPulse — Task 1.2 Test Results

**Target Org:** `StreamPulseDev2` (`00DgK00000fTkuHUAS`)  
**Deploy & Test ID:** `0AfgK00000fU4hjSAC`  
**Result:** **Succeeded — 4 / 4 Tests Passed, 0 Failures, 0 Coverage Warnings**  
**Runtime:** `5,181 ms`

---

## Code Coverage (Actual Measured)

| Component | Covered / Total | Coverage % |
|---|---:|---:|
| `LicenceAgreementTrigger` | 8 / 8 | **100.0%** |
| `LicenceTerritoryTrigger` | 1 / 1 | **100.0%** |
| `ViewLogTrigger` | 1 / 1 | **100.0%** |
| `LicenceExpiryMonitorScheduler` | 4 / 4 | **100.0%** |
| `LicenceRenewalService` | 49 / 51 | **96.1%** |
| `ViewLogTriggerHandler` | 19 / 20 | **95.0%** |
| `LicenceExpiryMonitorBatch` | 54 / 60 | **90.0%** |
| `LicenceAgreementTriggerHandler` | 151 / 181 | **83.4%** |
| `LicenceTerritoryTriggerHandler` | 5 / 6 | **83.3%** |
| **Overall Task 1.2** | **292 / 332** | **88.0%** |

## Verified Scenarios (`LicenceWorkflowTest`)
1. `testLicenceCreationApprovalRejectionAndLifecycle` — PASS (auto-derived Studio, Draft default, primary territory sync, blocks Active without approval, blocks `End < Start`, Pending → Rejected → Approved → Active lifecycle, deduplicated alert logs without dispatching external notifications, `Licence_Territory__c` composite key, `View_Log__c` period key).
2. `testExpiryMonitorBatchBoundariesAndDeduplication` — PASS (30-day boundary moves to `Expiring Soon`, 31-day remains `Active`, past end date moves to `Expired`, rerun skips already-alerted records with exactly 2 unique alerts).
3. `testRenewalServiceReactivationGuardAndScheduler` — PASS (blocks Expired → Active resurrection without extension, extending resets alert flags, renewal clones territory junction & links `Previous_Licence__c`, rejects Draft/null renewals, verifies `WAITING` scheduled job in test context).
4. `testBulkLicenceCreation` — PASS (200 licences + 200 synced `Licence_Territory__c` records inserted in a single bulk DML without hitting limits).

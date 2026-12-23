# StreamPulse — Licence Agreement Workflow (Task 1.2)

**Target Org:** `StreamPulseDev2` (`00DgK00000fTkuHUAS`, API v68.0)

---

## Lifecycle & Approval Architecture

```mermaid
stateDiagram-v2
    [*] --> Draft: Create Licence (Studio auto-derived)
    Draft --> PendingApproval: Submit via Approval Process
    PendingApproval --> Draft: Reject / Recall
    PendingApproval --> Approved: Approve (triggers auto-eval)
    Approved --> Active: Start <= Today and DaysLeft > 30
    Approved --> ExpiringSoon: Start <= Today and 0 <= DaysLeft <= 30
    Active --> ExpiringSoon: LicenceExpiryMonitorBatch (<=30 days)
    ExpiringSoon --> Expired: LicenceExpiryMonitorBatch (End < Today)
    Expired --> Draft: LicenceRenewalService.requestRenewal()
```

### Key Safeguards
- **Approval enforcement:** `Prevent_Active_Without_Approval` validation rule + `LicenceAgreementTriggerHandler` prevent moving a licence to `Active` or `Expiring Soon` unless `Approval_Status__c = 'Approved'`.
- **No direct resurrection:** Expired or Terminated licences cannot transition directly back to `Active` without extending `Licence_End_Date__c` or creating a linked renewal via `LicenceRenewalService`.
- **No hardcoded user/record IDs:** Approval Process uses `<type>adhoc</type>` approver routing; triggers and batch classes work cleanly in any authorized org.
- **Territory synchronization:** Setting `Primary_Territory__c` automatically upserts the matching `Licence_Territory__c` junction record keyed by `Composite_Key__c`.
- **Duplicate alert prevention:** Every alert in `Licence_Alert_Log__c` uses a unique External ID `Alert_Key__c` (`<LicenceId>_EXPIRING_30D_<EndDate>`, `<LicenceId>_EXPIRED_<EndDate>`, etc.), paired with `Expiry_Alert_Sent__c` and `Expired_Alert_Sent__c` flags. Extending `Licence_End_Date__c` beyond 30 days resets alert flags cleanly.
- **Time-based expiry monitoring:** `LicenceExpiryMonitorBatch` + `LicenceExpiryMonitorScheduler` detect approaching expiries (≤30 days) and passed expiries even when records are never edited. Includes `(Licence_Status__c = 'Expired' AND Expired_Alert_Sent__c = false)` so unalerted expired records are never skipped.
- **Notification safety:** In-app `Messaging.CustomNotification` (`Licence_Expiry_Alert`) is skipped automatically during `Test.isRunningTest()` or when `suppressNotifications = true`.

---

## Components Deployed (Task 1.2)

| Type | API Name | Purpose |
|---|---|---|
| Apex Class | `LicenceAgreementTriggerHandler` | Lifecycle transitions, approval tracking, primary territory sync, deduplicated alert logging |
| Apex Class | `LicenceTerritoryTriggerHandler` | Junction `Composite_Key__c` population |
| Apex Class | `ViewLogTriggerHandler` | Auto-populates `Period_Key__c` (`YYYY-MM`) and derives `Studio__c` |
| Apex Class | `LicenceExpiryMonitorBatch` | Bulk-safe scheduled batch detecting ≤30-day expiring & expired licences |
| Apex Class | `LicenceExpiryMonitorScheduler` | `Schedulable` launcher (daily 06:00 AM cron; **NOT auto-activated**) |
| Apex Class | `LicenceRenewalService` | `@AuraEnabled` renewal creator cloning active `Licence_Territory__c` links |
| Apex Class | `LicenceWorkflowTest` | Modern `Assert` test suite covering approval, rejection, expiry boundaries, deduplication, renewal, scheduler, and 200-record bulk insert |
| Apex Trigger | `LicenceAgreementTrigger` | `before/after insert, update` on `Licence_Agreement__c` |
| Apex Trigger | `LicenceTerritoryTrigger` | `before insert, update` on `Licence_Territory__c` |
| Apex Trigger | `ViewLogTrigger` | `before insert, update` on `View_Log__c` |
| Approval Process | `Licence_Agreement__c.Licence_Approval_Process` | Active approval process (`Draft` → `Pending Approval` → `Approved`/`Draft`) |
| Workflow Field Updates | `Licence_Agreement__c` (7 updates) | Updates `Approval_Status__c` and `Licence_Status__c` across submit/approve/reject/recall |
| Custom Notification | `Licence_Expiry_Alert` | Desktop & mobile Lightning bell notification type |

---

## Activating the Daily Expiry Monitor (After Owner Approval)

Do **not** activate in production until approved:
```apex
LicenceExpiryMonitorScheduler.scheduleDaily(); // '0 0 6 * * ?'
```

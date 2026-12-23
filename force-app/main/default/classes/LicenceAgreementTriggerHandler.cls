public with sharing class LicenceAgreementTriggerHandler {
    private static Boolean isRunning = false;
    @TestVisible
    private static Boolean suppressNotifications = false;

    public static void handleBeforeInsert(List<Licence_Agreement__c> newList) {
        if (newList == null || newList.isEmpty()) {
            return;
        }
        Set<Id> contentIds = new Set<Id>();
        for (Licence_Agreement__c lic : newList) {
            if (lic.Studio__c == null && lic.OTT_Content__c != null) {
                contentIds.add(lic.OTT_Content__c);
            }
        }
        Map<Id, OTT_Content__c> contentMap = new Map<Id, OTT_Content__c>();
        if (!contentIds.isEmpty()) {
            contentMap = new Map<Id, OTT_Content__c>([
                SELECT Id, Studio__c
                FROM OTT_Content__c
                WHERE Id IN :contentIds
            ]);
        }

        Date today = Date.today();
        for (Licence_Agreement__c lic : newList) {
            if (lic.Studio__c == null && lic.OTT_Content__c != null && contentMap.containsKey(lic.OTT_Content__c)) {
                lic.Studio__c = contentMap.get(lic.OTT_Content__c).Studio__c;
            }
            if (String.isBlank(lic.Licence_Status__c)) {
                lic.Licence_Status__c = 'Draft';
            }
            if (String.isBlank(lic.Approval_Status__c)) {
                lic.Approval_Status__c = 'Not Submitted';
            }
            if (
                (lic.Licence_Status__c == 'Active' || lic.Licence_Status__c == 'Expiring Soon') &&
                lic.Approval_Status__c != 'Approved'
            ) {
                lic.addError('A licence agreement must be Approved before entering Active or Expiring Soon status.');
            }
            if (lic.Licence_End_Date__c != null && lic.Licence_Start_Date__c != null && lic.Licence_End_Date__c < lic.Licence_Start_Date__c) {
                lic.addError('Licence End Date cannot be earlier than Licence Start Date.');
            }
            if (
                lic.Approval_Status__c == 'Approved' &&
                lic.Licence_Status__c == 'Approved' &&
                lic.Licence_Start_Date__c != null &&
                lic.Licence_End_Date__c != null
            ) {
                applyDateBasedStatus(lic, today);
            }
        }
    }

    public static void handleBeforeUpdate(List<Licence_Agreement__c> newList, Map<Id, Licence_Agreement__c> oldMap) {
        if (newList == null || newList.isEmpty()) {
            return;
        }
        Date today = Date.today();
        Datetime nowDt = System.now();
        Id currentUserId = UserInfo.getUserId();

        for (Licence_Agreement__c lic : newList) {
            Licence_Agreement__c oldLic = oldMap.get(lic.Id);

            // Track approval timestamps
            if (lic.Approval_Status__c == 'Pending' && oldLic.Approval_Status__c != 'Pending') {
                lic.Submitted_For_Approval_Date__c = nowDt;
                if (lic.Licence_Status__c == 'Draft' || lic.Licence_Status__c == 'Rejected') {
                    lic.Licence_Status__c = 'Pending Approval';
                }
            }
            if (lic.Approval_Status__c == 'Approved' && oldLic.Approval_Status__c != 'Approved') {
                lic.Approved_Date__c = nowDt;
                if (lic.Approved_By__c == null) {
                    lic.Approved_By__c = currentUserId;
                }
                if (
                    lic.Licence_Status__c == 'Draft' ||
                    lic.Licence_Status__c == 'Pending Approval' ||
                    lic.Licence_Status__c == 'Approved'
                ) {
                    lic.Licence_Status__c = 'Approved';
                    applyDateBasedStatus(lic, today);
                }
            }
            if (
                (lic.Approval_Status__c == 'Rejected' || lic.Approval_Status__c == 'Recalled') &&
                oldLic.Approval_Status__c != lic.Approval_Status__c
            ) {
                if (lic.Licence_Status__c == 'Pending Approval') {
                    lic.Licence_Status__c = 'Draft';
                }
            }

            // Prevent resurrecting Expired / Terminated licences directly to Active without renewal
            if (
                (oldLic.Licence_Status__c == 'Expired' || oldLic.Licence_Status__c == 'Terminated') &&
                (lic.Licence_Status__c == 'Active' || lic.Licence_Status__c == 'Expiring Soon') &&
                lic.Licence_End_Date__c == oldLic.Licence_End_Date__c
            ) {
                lic.addError('Expired or Terminated licences cannot be reactivated without extending the end date or creating a renewal.');
            }

            // Reset alert flags if end date is extended into a new window
            if (lic.Licence_End_Date__c != oldLic.Licence_End_Date__c && lic.Licence_End_Date__c != null) {
                Integer daysLeft = today.daysBetween(lic.Licence_End_Date__c);
                if (daysLeft > 30) {
                    lic.Expiry_Alert_Sent__c = false;
                    lic.Expiry_Alert_Sent_Date__c = null;
                    lic.Expired_Alert_Sent__c = false;
                } else if (daysLeft >= 0) {
                    lic.Expired_Alert_Sent__c = false;
                }
            }

            // Evaluate expiry / expiring-soon status on date or status change for approved/active licences
            Boolean isLifecycleManaged = (
                lic.Licence_Status__c == 'Approved' ||
                lic.Licence_Status__c == 'Active' ||
                lic.Licence_Status__c == 'Expiring Soon'
            );
            if (
                isLifecycleManaged &&
                (lic.Licence_End_Date__c != oldLic.Licence_End_Date__c ||
                lic.Licence_Start_Date__c != oldLic.Licence_Start_Date__c ||
                lic.Licence_Status__c != oldLic.Licence_Status__c)
            ) {
                applyDateBasedStatus(lic, today);
            }
        }
    }

    public static void handleAfterInsert(List<Licence_Agreement__c> newList) {
        if (isRunning || newList == null || newList.isEmpty()) {
            return;
        }
        isRunning = true;
        try {
            syncPrimaryTerritories(newList, null);
            List<Licence_Alert_Log__c> alerts = new List<Licence_Alert_Log__c>();
            for (Licence_Agreement__c lic : newList) {
                if (lic.Approval_Status__c == 'Pending') {
                    alerts.add(buildAlert(lic, 'Approval Required', 'Licence ' + lic.Agreement_Reference__c + ' submitted for approval.', lic.Id + '_APPROVAL_PENDING_' + String.valueOf(Date.today())));
                }
            }
            if (!alerts.isEmpty()) {
                upsert alerts Alert_Key__c;
                dispatchInAppNotifications(alerts);
            }
        } finally {
            isRunning = false;
        }
    }

    public static void handleAfterUpdate(List<Licence_Agreement__c> newList, Map<Id, Licence_Agreement__c> oldMap) {
        if (isRunning || newList == null || newList.isEmpty()) {
            return;
        }
        isRunning = true;
        try {
            syncPrimaryTerritories(newList, oldMap);
            List<Licence_Alert_Log__c> alerts = new List<Licence_Alert_Log__c>();
            Date today = Date.today();

            for (Licence_Agreement__c lic : newList) {
                Licence_Agreement__c oldLic = oldMap.get(lic.Id);
                String endKey = lic.Licence_End_Date__c != null ? String.valueOf(lic.Licence_End_Date__c) : 'NONE';

                if (lic.Approval_Status__c == 'Pending' && oldLic.Approval_Status__c != 'Pending') {
                    alerts.add(buildAlert(lic, 'Approval Required', 'Licence ' + lic.Agreement_Reference__c + ' requires approval.', lic.Id + '_APPROVAL_PENDING_' + String.valueOf(today)));
                } else if (lic.Approval_Status__c == 'Approved' && oldLic.Approval_Status__c != 'Approved') {
                    alerts.add(buildAlert(lic, 'Approved', 'Licence ' + lic.Agreement_Reference__c + ' has been approved.', lic.Id + '_APPROVED_' + endKey));
                } else if (lic.Approval_Status__c == 'Rejected' && oldLic.Approval_Status__c != 'Rejected') {
                    alerts.add(buildAlert(lic, 'Rejected', 'Licence ' + lic.Agreement_Reference__c + ' was rejected.', lic.Id + '_REJECTED_' + String.valueOf(today)));
                }

                if (lic.Renewal_Requested__c == true && oldLic.Renewal_Requested__c == false) {
                    alerts.add(buildAlert(lic, 'Renewal Requested', 'Renewal requested for licence ' + lic.Agreement_Reference__c + '.', lic.Id + '_RENEWAL_' + endKey));
                }

                if (lic.Licence_Status__c == 'Expiring Soon' && oldLic.Licence_Status__c != 'Expiring Soon' && !lic.Expiry_Alert_Sent__c) {
                    alerts.add(buildAlert(lic, 'Expiring in 30 Days', 'Licence ' + lic.Agreement_Reference__c + ' expires on ' + endKey + '.', lic.Id + '_EXPIRING_30D_' + endKey));
                } else if (lic.Licence_Status__c == 'Expired' && oldLic.Licence_Status__c != 'Expired' && !lic.Expired_Alert_Sent__c) {
                    alerts.add(buildAlert(lic, 'Expired', 'Licence ' + lic.Agreement_Reference__c + ' expired on ' + endKey + '.', lic.Id + '_EXPIRED_' + endKey));
                }
            }

            if (!alerts.isEmpty()) {
                upsert alerts Alert_Key__c;
                dispatchInAppNotifications(alerts);
            }
        } finally {
            isRunning = false;
        }
    }

    private static void applyDateBasedStatus(Licence_Agreement__c lic, Date today) {
        if (lic.Licence_Start_Date__c == null || lic.Licence_End_Date__c == null) {
            return;
        }
        Integer daysLeft = today.daysBetween(lic.Licence_End_Date__c);
        if (daysLeft < 0) {
            lic.Licence_Status__c = 'Expired';
        } else if (daysLeft <= 30 && lic.Licence_Start_Date__c <= today) {
            lic.Licence_Status__c = 'Expiring Soon';
        } else if (lic.Licence_Start_Date__c <= today && lic.Licence_End_Date__c >= today) {
            lic.Licence_Status__c = 'Active';
        }
    }

    private static void syncPrimaryTerritories(List<Licence_Agreement__c> newList, Map<Id, Licence_Agreement__c> oldMap) {
        List<Licence_Territory__c> toUpsert = new List<Licence_Territory__c>();
        for (Licence_Agreement__c lic : newList) {
            if (lic.Primary_Territory__c == null) {
                continue;
            }
            Boolean changed = (oldMap == null || oldMap.get(lic.Id).Primary_Territory__c != lic.Primary_Territory__c);
            if (!changed) {
                continue;
            }
            toUpsert.add(new Licence_Territory__c(
                Licence_Agreement__c = lic.Id,
                Territory__c = lic.Primary_Territory__c,
                Composite_Key__c = String.valueOf(lic.Id) + '_' + String.valueOf(lic.Primary_Territory__c),
                Effective_From__c = lic.Licence_Start_Date__c,
                Effective_To__c = lic.Licence_End_Date__c,
                Active__c = true
            ));
        }
        if (!toUpsert.isEmpty()) {
            upsert toUpsert Composite_Key__c;
        }
    }

    public static Licence_Alert_Log__c buildAlert(Licence_Agreement__c lic, String alertType, String message, String alertKey) {
        Integer daysToExpiry = lic.Licence_End_Date__c != null ? Date.today().daysBetween(lic.Licence_End_Date__c) : null;
        return new Licence_Alert_Log__c(
            Alert_Key__c = alertKey.left(120),
            Licence_Agreement__c = lic.Id,
            Alert_Type__c = alertType,
            Alert_Date__c = System.now(),
            Days_To_Expiry_At_Alert__c = daysToExpiry,
            Recipient_User__c = lic.OwnerId != null ? lic.OwnerId : UserInfo.getUserId(),
            Message__c = message,
            Status__c = 'Open',
            Notification_Dispatched__c = (!Test.isRunningTest() && !suppressNotifications)
        );
    }

    public static void dispatchInAppNotifications(List<Licence_Alert_Log__c> alerts) {
        if (Test.isRunningTest() || suppressNotifications || alerts == null || alerts.isEmpty()) {
            return;
        }
        List<CustomNotificationType> notifTypes = [
            SELECT Id
            FROM CustomNotificationType
            WHERE DeveloperName = 'Licence_Expiry_Alert'
            LIMIT 1
        ];
        if (notifTypes.isEmpty()) {
            return;
        }
        Id notifTypeId = notifTypes[0].Id;
        for (Licence_Alert_Log__c alert : alerts) {
            if (alert.Recipient_User__c == null) {
                continue;
            }
            try {
                Messaging.CustomNotification notif = new Messaging.CustomNotification();
                notif.setNotificationTypeId(notifTypeId);
                notif.setTitle('StreamPulse: ' + alert.Alert_Type__c);
                notif.setBody(String.isNotBlank(alert.Message__c) ? alert.Message__c.left(250) : alert.Alert_Type__c);
                notif.setTargetId(alert.Licence_Agreement__c);
                notif.send(new Set<String>{ String.valueOf(alert.Recipient_User__c) });
            } catch (Exception ex) {
                // Non-fatal: alert log record remains visible in Lightning Experience
            }
        }
    }
}

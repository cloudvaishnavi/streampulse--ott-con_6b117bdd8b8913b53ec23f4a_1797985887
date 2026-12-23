public with sharing class LicenceExpiryMonitorBatch implements Database.Batchable<SObject>, Database.Stateful {
    @TestVisible
    private static Boolean suppressNotifications = false;
    public Integer expiringAlertCount = 0;
    public Integer expiredAlertCount = 0;
    public Integer updatedLicenceCount = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date alertCutoff = Date.today().addDays(30);
        return Database.getQueryLocator([
            SELECT Id, Agreement_Reference__c, OwnerId, Licence_Start_Date__c, Licence_End_Date__c,
                   Licence_Status__c, Approval_Status__c, Expiry_Alert_Sent__c, Expiry_Alert_Sent_Date__c,
                   Expired_Alert_Sent__c, Last_Alert_Message__c
            FROM Licence_Agreement__c
            WHERE (
                    Licence_Status__c IN ('Approved', 'Active', 'Expiring Soon')
                    OR (Licence_Status__c = 'Expired' AND Expired_Alert_Sent__c = false)
                  )
              AND Licence_End_Date__c != null
              AND Licence_End_Date__c <= :alertCutoff
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Licence_Agreement__c> scope) {
        if (scope == null || scope.isEmpty()) {
            return;
        }
        Date today = Date.today();
        Datetime nowDt = System.now();
        List<Licence_Agreement__c> toUpdate = new List<Licence_Agreement__c>();
        List<Licence_Alert_Log__c> alertsToUpsert = new List<Licence_Alert_Log__c>();

        for (Licence_Agreement__c lic : scope) {
            Integer daysLeft = today.daysBetween(lic.Licence_End_Date__c);
            String endKey = String.valueOf(lic.Licence_End_Date__c);
            Boolean changed = false;

            if (daysLeft < 0) {
                if (lic.Licence_Status__c != 'Expired') {
                    lic.Licence_Status__c = 'Expired';
                    changed = true;
                }
                if (lic.Expired_Alert_Sent__c != true) {
                    String msg = 'Licence ' + lic.Agreement_Reference__c + ' expired on ' + endKey + '.';
                    lic.Expired_Alert_Sent__c = true;
                    lic.Last_Alert_Message__c = msg.left(255);
                    alertsToUpsert.add(LicenceAgreementTriggerHandler.buildAlert(
                        lic,
                        'Expired',
                        msg,
                        lic.Id + '_EXPIRED_' + endKey
                    ));
                    expiredAlertCount++;
                    changed = true;
                }
            } else if (daysLeft <= 30) {
                if (lic.Licence_Status__c != 'Expiring Soon' && lic.Licence_Start_Date__c <= today) {
                    lic.Licence_Status__c = 'Expiring Soon';
                    changed = true;
                }
                if (lic.Expiry_Alert_Sent__c != true) {
                    String msg = 'Licence ' + lic.Agreement_Reference__c + ' expires in ' + String.valueOf(daysLeft) + ' day(s) on ' + endKey + '.';
                    lic.Expiry_Alert_Sent__c = true;
                    lic.Expiry_Alert_Sent_Date__c = nowDt;
                    lic.Last_Alert_Message__c = msg.left(255);
                    alertsToUpsert.add(LicenceAgreementTriggerHandler.buildAlert(
                        lic,
                        'Expiring in 30 Days',
                        msg,
                        lic.Id + '_EXPIRING_30D_' + endKey
                    ));
                    expiringAlertCount++;
                    changed = true;
                }
            }

            if (changed) {
                toUpdate.add(lic);
            }
        }

        if (!toUpdate.isEmpty()) {
            update toUpdate;
            updatedLicenceCount += toUpdate.size();
        }
        if (!alertsToUpsert.isEmpty()) {
            upsert alertsToUpsert Alert_Key__c;
            if (!suppressNotifications) {
                LicenceAgreementTriggerHandler.dispatchInAppNotifications(alertsToUpsert);
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        // Summary counters retained on Stateful instance for monitoring and test verification
    }
}

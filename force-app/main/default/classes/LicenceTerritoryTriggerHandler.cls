public with sharing class LicenceTerritoryTriggerHandler {
    public static void handleBeforeUpsert(List<Licence_Territory__c> newList) {
        if (newList == null || newList.isEmpty()) {
            return;
        }
        for (Licence_Territory__c lt : newList) {
            if (lt.Licence_Agreement__c != null && lt.Territory__c != null) {
                lt.Composite_Key__c = String.valueOf(lt.Licence_Agreement__c) + '_' + String.valueOf(lt.Territory__c);
            }
        }
    }
}

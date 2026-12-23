public with sharing class ViewLogTriggerHandler {
    public static void handleBeforeUpsert(List<View_Log__c> newList) {
        if (newList == null || newList.isEmpty()) {
            return;
        }
        Set<Id> contentIds = new Set<Id>();
        for (View_Log__c vl : newList) {
            if (vl.View_Date__c != null) {
                vl.Period_Key__c = formatPeriodKey(vl.View_Date__c);
            }
            if (vl.Studio__c == null && vl.OTT_Content__c != null) {
                contentIds.add(vl.OTT_Content__c);
            }
        }
        if (!contentIds.isEmpty()) {
            Map<Id, OTT_Content__c> contentMap = new Map<Id, OTT_Content__c>([
                SELECT Id, Studio__c
                FROM OTT_Content__c
                WHERE Id IN :contentIds
            ]);
            for (View_Log__c vl : newList) {
                if (vl.Studio__c == null && vl.OTT_Content__c != null && contentMap.containsKey(vl.OTT_Content__c)) {
                    vl.Studio__c = contentMap.get(vl.OTT_Content__c).Studio__c;
                }
            }
        }
    }

    public static String formatPeriodKey(Date dt) {
        if (dt == null) {
            return null;
        }
        String monthStr = dt.month() < 10 ? '0' + String.valueOf(dt.month()) : String.valueOf(dt.month());
        return String.valueOf(dt.year()) + '-' + monthStr;
    }
}

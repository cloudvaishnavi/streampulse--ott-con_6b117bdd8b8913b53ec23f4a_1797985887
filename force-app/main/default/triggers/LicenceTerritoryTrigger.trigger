trigger LicenceTerritoryTrigger on Licence_Territory__c (before insert, before update) {
    LicenceTerritoryTriggerHandler.handleBeforeUpsert(Trigger.new);
}

trigger ViewLogTrigger on View_Log__c (before insert, before update) {
    ViewLogTriggerHandler.handleBeforeUpsert(Trigger.new);
}

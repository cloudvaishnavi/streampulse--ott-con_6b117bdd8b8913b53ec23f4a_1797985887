trigger LicenceAgreementTrigger on Licence_Agreement__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore && Trigger.isInsert) {
        LicenceAgreementTriggerHandler.handleBeforeInsert(Trigger.new);
    } else if (Trigger.isBefore && Trigger.isUpdate) {
        LicenceAgreementTriggerHandler.handleBeforeUpdate(Trigger.new, Trigger.oldMap);
    } else if (Trigger.isAfter && Trigger.isInsert) {
        LicenceAgreementTriggerHandler.handleAfterInsert(Trigger.new);
    } else if (Trigger.isAfter && Trigger.isUpdate) {
        LicenceAgreementTriggerHandler.handleAfterUpdate(Trigger.new, Trigger.oldMap);
    }
}

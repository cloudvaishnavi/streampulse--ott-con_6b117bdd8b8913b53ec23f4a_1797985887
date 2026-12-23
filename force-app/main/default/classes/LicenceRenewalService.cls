public with sharing class LicenceRenewalService {
    @AuraEnabled
    public static Id requestRenewal(Id licenceId, Integer renewalMonths) {
        if (licenceId == null) {
            throw new AuraHandledException('Licence Id is required to request a renewal.');
        }
        List<Licence_Agreement__c> existing = [
            SELECT Id, Agreement_Reference__c, Studio__c, OTT_Content__c, Primary_Territory__c,
                   Licence_Start_Date__c, Licence_End_Date__c, Licence_Status__c, Exclusivity__c,
                   Licence_Fee__c, Minimum_Guarantee__c, Royalty_Rate__c, Currency_Code__c,
                   Renewal_Term_Months__c, Auto_Renew__c, OwnerId
            FROM Licence_Agreement__c
            WHERE Id = :licenceId
            WITH USER_MODE
            LIMIT 1
        ];
        if (existing.isEmpty()) {
            throw new AuraHandledException('Licence agreement not found.');
        }
        Licence_Agreement__c src = existing[0];
        if (src.Licence_Status__c == 'Draft' || src.Licence_Status__c == 'Pending Approval') {
            throw new AuraHandledException('Only Approved, Active, Expiring Soon, or Expired licences can be renewed.');
        }

        Integer termMonths = (renewalMonths != null && renewalMonths > 0)
            ? renewalMonths
            : (src.Renewal_Term_Months__c != null && src.Renewal_Term_Months__c > 0 ? Integer.valueOf(src.Renewal_Term_Months__c) : 12);

        Date newStart = src.Licence_End_Date__c != null ? src.Licence_End_Date__c.addDays(1) : Date.today();
        Date newEnd = newStart.addMonths(termMonths).addDays(-1);
        String refSuffix = '-RNW-' + String.valueOf(newStart.year()) + (newStart.month() < 10 ? '0' : '') + String.valueOf(newStart.month());
        String newRef = (src.Agreement_Reference__c + refSuffix).left(80);

        Licence_Agreement__c renewal = new Licence_Agreement__c(
            Agreement_Reference__c = newRef,
            Studio__c = src.Studio__c,
            OTT_Content__c = src.OTT_Content__c,
            Primary_Territory__c = src.Primary_Territory__c,
            Licence_Start_Date__c = newStart,
            Licence_End_Date__c = newEnd,
            Licence_Status__c = 'Draft',
            Approval_Status__c = 'Not Submitted',
            Exclusivity__c = src.Exclusivity__c,
            Licence_Fee__c = src.Licence_Fee__c,
            Minimum_Guarantee__c = src.Minimum_Guarantee__c,
            Royalty_Rate__c = src.Royalty_Rate__c,
            Currency_Code__c = src.Currency_Code__c,
            Renewal_Term_Months__c = termMonths,
            Auto_Renew__c = src.Auto_Renew__c,
            Previous_Licence__c = src.Id
        );
        insert renewal;

        List<Licence_Territory__c> srcTerrs = [
            SELECT Territory__c, Active__c
            FROM Licence_Territory__c
            WHERE Licence_Agreement__c = :src.Id AND Active__c = true
            WITH USER_MODE
        ];
        List<Licence_Territory__c> clonedTerrs = new List<Licence_Territory__c>();
        for (Licence_Territory__c st : srcTerrs) {
            clonedTerrs.add(new Licence_Territory__c(
                Licence_Agreement__c = renewal.Id,
                Territory__c = st.Territory__c,
                Composite_Key__c = String.valueOf(renewal.Id) + '_' + String.valueOf(st.Territory__c),
                Effective_From__c = newStart,
                Effective_To__c = newEnd,
                Active__c = true
            ));
        }
        if (!clonedTerrs.isEmpty()) {
            upsert clonedTerrs Composite_Key__c;
        }

        src.Renewal_Requested__c = true;
        update src;

        return renewal.Id;
    }
}

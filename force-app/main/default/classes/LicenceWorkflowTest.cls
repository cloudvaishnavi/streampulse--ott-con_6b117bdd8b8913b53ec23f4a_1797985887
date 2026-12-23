@IsTest
private class LicenceWorkflowTest {
    private static Map<String, SObject> createBaseRecords() {
        Studio__c studio = new Studio__c(
            Name = 'Workflow Studio',
            Studio_Code__c = 'WF-STD-01',
            Status__c = 'Active',
            Payout_Currency__c = 'INR'
        );
        insert studio;

        OTT_Content__c content = new OTT_Content__c(
            Name = 'Workflow Movie',
            Studio__c = studio.Id,
            Content_Type__c = 'Movie',
            Genre__c = 'Thriller',
            Language__c = 'Hindi',
            Release_Date__c = Date.today().addDays(-60),
            Duration_Minutes__c = 135,
            Active__c = true
        );
        insert content;

        Territory__c terrIn = new Territory__c(
            Name = 'India',
            Territory_Code__c = 'WFIN',
            Region__c = 'South Asia',
            Currency_Code__c = 'INR',
            Active__c = true
        );
        Territory__c terrUs = new Territory__c(
            Name = 'United States',
            Territory_Code__c = 'WFUS',
            Region__c = 'North America',
            Currency_Code__c = 'INR',
            Active__c = true
        );
        insert new List<Territory__c>{ terrIn, terrUs };

        return new Map<String, SObject>{
            'studio' => studio,
            'content' => content,
            'terrIn' => terrIn,
            'terrUs' => terrUs
        };
    }

    @IsTest
    static void testLicenceCreationApprovalRejectionAndLifecycle() {
        Map<String, SObject> d = createBaseRecords();
        Id contentId = d.get('content').Id;
        Id terrInId = d.get('terrIn').Id;

        // Studio__c left blank intentionally -> auto-derived from OTT_Content__c.Studio__c
        Licence_Agreement__c lic = new Licence_Agreement__c(
            Agreement_Reference__c = 'WF-LIC-001',
            OTT_Content__c = contentId,
            Primary_Territory__c = terrInId,
            Licence_Start_Date__c = Date.today().addDays(-5),
            Licence_End_Date__c = Date.today().addDays(90)
        );
        insert lic;

        lic = [
            SELECT Id, Studio__c, Licence_Status__c, Approval_Status__c, Territory_Count__c
            FROM Licence_Agreement__c WHERE Id = :lic.Id
        ];
        Assert.areEqual(d.get('studio').Id, lic.Studio__c, 'Studio should auto-populate from OTT Content');
        Assert.areEqual('Draft', lic.Licence_Status__c);
        Assert.areEqual('Not Submitted', lic.Approval_Status__c);
        Assert.areEqual(1, lic.Territory_Count__c, 'Primary territory should sync to Licence_Territory__c junction');

        // Block creating Active licence without approval
        Boolean activeBlocked = false;
        try {
            insert new Licence_Agreement__c(
                Agreement_Reference__c = 'WF-LIC-BAD-ACTIVE',
                Studio__c = d.get('studio').Id,
                OTT_Content__c = contentId,
                Licence_Start_Date__c = Date.today(),
                Licence_End_Date__c = Date.today().addDays(60),
                Licence_Status__c = 'Active',
                Approval_Status__c = 'Not Submitted'
            );
        } catch (DmlException ex) {
            activeBlocked = true;
        }
        Assert.isTrue(activeBlocked, 'Active without approval must be blocked');

        // Block invalid end date < start date
        Boolean dateBlocked = false;
        try {
            insert new Licence_Agreement__c(
                Agreement_Reference__c = 'WF-LIC-BAD-DATE',
                Studio__c = d.get('studio').Id,
                OTT_Content__c = contentId,
                Licence_Start_Date__c = Date.today(),
                Licence_End_Date__c = Date.today().addDays(-1)
            );
        } catch (DmlException ex) {
            dateBlocked = true;
        }
        Assert.isTrue(dateBlocked, 'End date earlier than start date must be blocked');

        // Submit -> Pending Approval
        lic.Approval_Status__c = 'Pending';
        update lic;
        lic = [SELECT Licence_Status__c, Approval_Status__c, Submitted_For_Approval_Date__c FROM Licence_Agreement__c WHERE Id = :lic.Id];
        Assert.areEqual('Pending Approval', lic.Licence_Status__c);
        Assert.isNotNull(lic.Submitted_For_Approval_Date__c);

        // Reject -> back to Draft
        lic.Approval_Status__c = 'Rejected';
        update lic;
        lic = [SELECT Licence_Status__c FROM Licence_Agreement__c WHERE Id = :lic.Id];
        Assert.areEqual('Draft', lic.Licence_Status__c);

        // Approve -> auto-promotes to Active (since today is within start..end and >30 days left)
        lic.Approval_Status__c = 'Approved';
        update lic;
        lic = [SELECT Licence_Status__c, Approved_Date__c, Approved_By__c FROM Licence_Agreement__c WHERE Id = :lic.Id];
        Assert.areEqual('Active', lic.Licence_Status__c);
        Assert.isNotNull(lic.Approved_Date__c);
        Assert.isNotNull(lic.Approved_By__c);

        // Alert log records created for Pending, Rejected, Approved (no external notifications in tests!)
        List<Licence_Alert_Log__c> logs = [
            SELECT Alert_Type__c, Notification_Dispatched__c
            FROM Licence_Alert_Log__c WHERE Licence_Agreement__c = :lic.Id
        ];
        Assert.isTrue(logs.size() >= 3, 'Should log Pending, Rejected, and Approved alerts');
        for (Licence_Alert_Log__c logRec : logs) {
            Assert.isFalse(logRec.Notification_Dispatched__c, 'Tests must not dispatch external notifications');
        }

        // Test Licence_Territory__c trigger composite key deduplication + View_Log__c trigger
        insert new Licence_Territory__c(
            Licence_Agreement__c = lic.Id,
            Territory__c = d.get('terrUs').Id,
            Active__c = true
        );
        Licence_Territory__c ltUs = [
            SELECT Composite_Key__c FROM Licence_Territory__c
            WHERE Licence_Agreement__c = :lic.Id AND Territory__c = :d.get('terrUs').Id
        ];
        Assert.areEqual(String.valueOf(lic.Id) + '_' + String.valueOf(d.get('terrUs').Id), ltUs.Composite_Key__c);

        View_Log__c vl = new View_Log__c(
            OTT_Content__c = contentId,
            Territory__c = terrInId,
            View_Date__c = Date.newInstance(2026, 11, 5),
            View_Count__c = 100
        );
        insert vl;
        vl = [SELECT Period_Key__c, Studio__c FROM View_Log__c WHERE Id = :vl.Id];
        Assert.areEqual('2026-11', vl.Period_Key__c);
        Assert.areEqual(d.get('studio').Id, vl.Studio__c);
        Assert.isNull(ViewLogTriggerHandler.formatPeriodKey(null));
    }

    @IsTest
    static void testExpiryMonitorBatchBoundariesAndDeduplication() {
        Map<String, SObject> d = createBaseRecords();
        Id studioId = d.get('studio').Id;
        Id contentId = d.get('content').Id;
        Id terrInId = d.get('terrIn').Id;

        Licence_Agreement__c expiringToday30 = new Licence_Agreement__c(
            Agreement_Reference__c = 'WF-EXP-30', Studio__c = studioId, OTT_Content__c = contentId,
            Primary_Territory__c = terrInId, Licence_Start_Date__c = Date.today().addDays(-60),
            Licence_End_Date__c = Date.today().addDays(30), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved'
        );
        Licence_Agreement__c healthy31 = new Licence_Agreement__c(
            Agreement_Reference__c = 'WF-EXP-31', Studio__c = studioId, OTT_Content__c = contentId,
            Licence_Start_Date__c = Date.today().addDays(-60),
            Licence_End_Date__c = Date.today().addDays(31), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved'
        );
        Licence_Agreement__c expiredPast = new Licence_Agreement__c(
            Agreement_Reference__c = 'WF-EXPIRED', Studio__c = studioId, OTT_Content__c = contentId,
            Licence_Start_Date__c = Date.today().addDays(-90),
            Licence_End_Date__c = Date.today().addDays(-1), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved'
        );
        insert new List<Licence_Agreement__c>{ expiringToday30, healthy31, expiredPast };

        // Reset alert flags to simulate passage of time before scheduled batch runs
        expiringToday30.Expiry_Alert_Sent__c = false;
        expiredPast.Expired_Alert_Sent__c = false;
        update new List<Licence_Agreement__c>{ expiringToday30, expiredPast };
        delete [SELECT Id FROM Licence_Alert_Log__c];

        Test.startTest();
        LicenceExpiryMonitorBatch.suppressNotifications = true;
        LicenceExpiryMonitorBatch batch1 = new LicenceExpiryMonitorBatch();
        Database.executeBatch(batch1, 200);
        Test.stopTest();

        // Rerun synchronously to prove duplicate alerts are NEVER created
        LicenceExpiryMonitorBatch batch2 = new LicenceExpiryMonitorBatch();
        List<Licence_Agreement__c> scope = [
            SELECT Id, Agreement_Reference__c, OwnerId, Licence_Start_Date__c, Licence_End_Date__c,
                   Licence_Status__c, Approval_Status__c, Expiry_Alert_Sent__c, Expiry_Alert_Sent_Date__c,
                   Expired_Alert_Sent__c, Last_Alert_Message__c
            FROM Licence_Agreement__c
        ];
        batch2.execute(null, scope);

        Map<String, Licence_Agreement__c> byRef = new Map<String, Licence_Agreement__c>();
        for (Licence_Agreement__c l : [
            SELECT Agreement_Reference__c, Licence_Status__c, Expiry_Alert_Sent__c, Expired_Alert_Sent__c
            FROM Licence_Agreement__c
        ]) {
            byRef.put(l.Agreement_Reference__c, l);
        }

        Assert.areEqual('Expiring Soon', byRef.get('WF-EXP-30').Licence_Status__c);
        Assert.isTrue(byRef.get('WF-EXP-30').Expiry_Alert_Sent__c);
        Assert.areEqual('Active', byRef.get('WF-EXP-31').Licence_Status__c);
        Assert.isFalse(byRef.get('WF-EXP-31').Expiry_Alert_Sent__c);
        Assert.areEqual('Expired', byRef.get('WF-EXPIRED').Licence_Status__c);
        Assert.isTrue(byRef.get('WF-EXPIRED').Expired_Alert_Sent__c);

        // Exactly 2 unique alerts (1 expiring 30d + 1 expired), zero duplicates after rerun!
        Assert.areEqual(2, [SELECT COUNT() FROM Licence_Alert_Log__c], 'Rerun must NOT create duplicate alert logs');
        Assert.areEqual(0, batch2.expiringAlertCount, 'Second run should skip already alerted licences');
        Assert.areEqual(0, batch2.expiredAlertCount, 'Second run should skip already alerted expired licences');
    }

    @IsTest
    static void testRenewalServiceReactivationGuardAndScheduler() {
        Map<String, SObject> d = createBaseRecords();
        Id studioId = d.get('studio').Id;
        Id contentId = d.get('content').Id;
        Id terrInId = d.get('terrIn').Id;

        Licence_Agreement__c expiredLic = new Licence_Agreement__c(
            Agreement_Reference__c = 'WF-RNW-SRC', Studio__c = studioId, OTT_Content__c = contentId,
            Primary_Territory__c = terrInId, Licence_Start_Date__c = Date.today().addDays(-120),
            Licence_End_Date__c = Date.today().addDays(-1), Licence_Status__c = 'Approved',
            Approval_Status__c = 'Approved', Renewal_Term_Months__c = 12
        );
        insert expiredLic;

        // Direct reactivation of Expired -> Active without extending end date must be blocked
        Boolean reactivateBlocked = false;
        try {
            expiredLic.Licence_Status__c = 'Active';
            update expiredLic;
        } catch (DmlException ex) {
            reactivateBlocked = true;
        }
        Assert.isTrue(reactivateBlocked, 'Expired licence cannot be directly reactivated');

        // Extend end date beyond 30 days -> resets Expiry_Alert_Sent__c & moves back to Active
        expiredLic.Licence_End_Date__c = Date.today().addDays(90);
        update expiredLic;
        expiredLic = [SELECT Licence_Status__c, Expiry_Alert_Sent__c, Expired_Alert_Sent__c FROM Licence_Agreement__c WHERE Id = :expiredLic.Id];
        Assert.areEqual('Active', expiredLic.Licence_Status__c);
        Assert.isFalse(expiredLic.Expiry_Alert_Sent__c);
        Assert.isFalse(expiredLic.Expired_Alert_Sent__c);

        // Request renewal creates linked Draft licence with cloned territory junction
        Id renewalId = LicenceRenewalService.requestRenewal(expiredLic.Id, 6);
        Licence_Agreement__c renewal = [
            SELECT Previous_Licence__c, Licence_Status__c, Renewal_Term_Months__c, Territory_Count__c
            FROM Licence_Agreement__c WHERE Id = :renewalId
        ];
        Assert.areEqual(expiredLic.Id, renewal.Previous_Licence__c);
        Assert.areEqual('Draft', renewal.Licence_Status__c);
        Assert.areEqual(6, renewal.Renewal_Term_Months__c);
        Assert.areEqual(1, renewal.Territory_Count__c);

        // Cannot renew a Draft licence
        Boolean draftRenewBlocked = false;
        try {
            LicenceRenewalService.requestRenewal(renewalId, 6);
        } catch (AuraHandledException ex) {
            draftRenewBlocked = true;
        }
        Assert.isTrue(draftRenewBlocked);

        // Null Id blocked
        Boolean nullRenewBlocked = false;
        try {
            LicenceRenewalService.requestRenewal(null, 6);
        } catch (AuraHandledException ex) {
            nullRenewBlocked = true;
        }
        Assert.isTrue(nullRenewBlocked);

        // Test Scheduler (inside test context — no persistent live schedule)
        Test.startTest();
        Id schedJobId = LicenceExpiryMonitorScheduler.scheduleDaily();
        CronTrigger ct = [SELECT CronExpression, State FROM CronTrigger WHERE Id = :schedJobId];
        Assert.areEqual(LicenceExpiryMonitorScheduler.DEFAULT_CRON, ct.CronExpression);
        Assert.areEqual('WAITING', ct.State);
        Test.stopTest();
    }

    @IsTest
    static void testBulkLicenceCreation() {
        Map<String, SObject> d = createBaseRecords();
        Id studioId = d.get('studio').Id;
        Id contentId = d.get('content').Id;
        Id terrInId = d.get('terrIn').Id;

        List<Licence_Agreement__c> bulkList = new List<Licence_Agreement__c>();
        for (Integer i = 0; i < 200; i++) {
            bulkList.add(new Licence_Agreement__c(
                Agreement_Reference__c = 'WF-BLK-' + i,
                Studio__c = studioId,
                OTT_Content__c = contentId,
                Primary_Territory__c = terrInId,
                Licence_Start_Date__c = Date.today(),
                Licence_End_Date__c = Date.today().addDays(60)
            ));
        }
        Test.startTest();
        insert bulkList;
        Test.stopTest();

        Assert.areEqual(200, [SELECT COUNT() FROM Licence_Agreement__c WHERE Agreement_Reference__c LIKE 'WF-BLK-%']);
        Assert.areEqual(200, [SELECT COUNT() FROM Licence_Territory__c]);
    }
}

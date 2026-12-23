@IsTest
private class StreamPulseRoyaltyConfigAndBulkTest {
    @IsTest
    static void testDeployedCustomMetadataTiersAndInactiveFilter() {
        // Uses REAL deployed Royalty_Tier__mdt records (no override provider!)
        StreamPulseRoyaltyRateProvider.testOverrideProvider = null;
        StreamPulseRoyaltyRateProvider.RateConfiguration inrCfg =
            StreamPulseRoyaltyRateProvider.resolveConfiguration('INR', 'IN', Date.newInstance(2026, 11, 30));

        Assert.isTrue(inrCfg.isConfigured, 'Active INR demo Royalty_Tier__mdt records should be loaded');
        Assert.areEqual('Progressive', inrCfg.calculationMethod);
        Assert.areEqual('PER_VIEW', inrCfg.rateBasis);
        Assert.areEqual(3, inrCfg.tiers.size(), 'Exactly 3 active INR demo tiers expected');

        // Inactive USD Flat Tier record must NOT be loaded
        StreamPulseRoyaltyRateProvider.RateConfiguration usdCfg =
            StreamPulseRoyaltyRateProvider.resolveConfiguration('USD', 'US', Date.newInstance(2026, 11, 30));
        Assert.isFalse(usdCfg.isConfigured, 'Inactive USD example tier must be ignored');

        // Verify exact tier math using deployed metadata
        Assert.areEqual(0.00, StreamPulseRoyaltyService.calculateRoyalty(0, 0, inrCfg).royaltyAmount);
        Assert.areEqual(10000.00, StreamPulseRoyaltyService.calculateRoyalty(100000, 0, inrCfg).royaltyAmount);
        Assert.areEqual(10000.08, StreamPulseRoyaltyService.calculateRoyalty(100001, 0, inrCfg).royaltyAmount);
        Assert.areEqual(82000.00, StreamPulseRoyaltyService.calculateRoyalty(1000000, 0, inrCfg).royaltyAmount);
        Assert.areEqual(94500.00, StreamPulseRoyaltyService.calculateRoyalty(1250000, 0, inrCfg).royaltyAmount);
    }

    @IsTest
    static void testOverlapInvertedNegativeAndMixedTierRejection() {
        StreamPulseRoyaltyRateProvider.CustomMetadataRateProvider provider =
            new StreamPulseRoyaltyRateProvider.CustomMetadataRateProvider();
        Date pDate = Date.newInstance(2026, 11, 30);

        // Overlapping brackets: 0-100000 and 100000-1000000
        List<Map<String, Object>> overlap = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'T1', 'Min_Views__c' => 0, 'Max_Views__c' => 100000, 'Rate_Per_View__c' => 0.10, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 1 },
            new Map<String, Object>{ 'MasterLabel' => 'T2', 'Min_Views__c' => 100000, 'Max_Views__c' => 1000000, 'Rate_Per_View__c' => 0.08, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 2 }
        };
        StreamPulseRoyaltyRateProvider.RateConfiguration rOverlap = provider.buildConfigFromRows(overlap, 'INR', 'ALL', pDate);
        Assert.isFalse(rOverlap.isConfigured, 'Overlapping tiers must be rejected');
        Assert.isTrue(rOverlap.missingReason.contains('Overlapping'));

        // Inverted bounds: Min > Max
        List<Map<String, Object>> inverted = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'Bad', 'Min_Views__c' => 500, 'Max_Views__c' => 100, 'Rate_Per_View__c' => 0.10, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 1 }
        };
        Assert.isFalse(provider.buildConfigFromRows(inverted, 'INR', 'ALL', pDate).isConfigured);

        // Negative rate per view
        List<Map<String, Object>> negRate = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'Neg', 'Min_Views__c' => 0, 'Max_Views__c' => null, 'Rate_Per_View__c' => -0.05, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 1 }
        };
        Assert.isFalse(provider.buildConfigFromRows(negRate, 'INR', 'ALL', pDate).isConfigured);

        // Mixed Progressive + Flat Tier
        List<Map<String, Object>> mixed = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'M1', 'Min_Views__c' => 0, 'Max_Views__c' => 100000, 'Rate_Per_View__c' => 0.10, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 1 },
            new Map<String, Object>{ 'MasterLabel' => 'M2', 'Min_Views__c' => 100001, 'Max_Views__c' => null, 'Rate_Per_View__c' => 0.05, 'Calculation_Method__c' => 'Flat Tier', 'Sequence_Order__c' => 2 }
        };
        Assert.isFalse(provider.buildConfigFromRows(mixed, 'INR', 'ALL', pDate).isConfigured);

        // Tier after unbounded tier
        List<Map<String, Object>> afterUnbounded = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'U1', 'Min_Views__c' => 0, 'Max_Views__c' => null, 'Rate_Per_View__c' => 0.10, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 1 },
            new Map<String, Object>{ 'MasterLabel' => 'U2', 'Min_Views__c' => 100001, 'Max_Views__c' => 200000, 'Rate_Per_View__c' => 0.05, 'Calculation_Method__c' => 'Progressive', 'Sequence_Order__c' => 2 }
        };
        Assert.isFalse(provider.buildConfigFromRows(afterUnbounded, 'INR', 'ALL', pDate).isConfigured);

        // Negative percent rate
        List<Map<String, Object>> negPct = new List<Map<String, Object>>{
            new Map<String, Object>{ 'MasterLabel' => 'NP', 'Min_Views__c' => 0, 'Max_Views__c' => null, 'Rate_Percent__c' => -2.0, 'Rate_Basis__c' => 'PERCENT_REVENUE', 'Calculation_Method__c' => 'Flat Tier', 'Sequence_Order__c' => 1 }
        };
        Assert.isFalse(provider.buildConfigFromRows(negPct, 'INR', 'ALL', pDate).isConfigured);
    }

    @IsTest
    static void testUnlicensedStatementMovesToPendingReviewAndBulk200Persistent() {
        Studio__c licensedStudio = new Studio__c(Name = 'Bulk Licensed Studio', Studio_Code__c = 'BLK-LIC', Status__c = 'Active', Payout_Currency__c = 'INR');
        Studio__c unlicensedStudio = new Studio__c(Name = 'Bulk Unlicensed Studio', Studio_Code__c = 'BLK-UNL', Status__c = 'Active', Payout_Currency__c = 'INR');
        insert new List<Studio__c>{ licensedStudio, unlicensedStudio };

        OTT_Content__c c1 = new OTT_Content__c(Name = 'Bulk Movie 1', Studio__c = licensedStudio.Id, Content_Type__c = 'Movie', Genre__c = 'Action', Language__c = 'Hindi', Release_Date__c = Date.newInstance(2026, 1, 1));
        OTT_Content__c c2 = new OTT_Content__c(Name = 'Bulk Movie 2', Studio__c = unlicensedStudio.Id, Content_Type__c = 'Movie', Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 1, 1));
        insert new List<OTT_Content__c>{ c1, c2 };

        Territory__c terr = new Territory__c(Name = 'India', Territory_Code__c = 'IN', Region__c = 'South Asia', Currency_Code__c = 'INR');
        insert terr;

        insert new Licence_Agreement__c(
            Agreement_Reference__c = 'BLK-LIC-001', Studio__c = licensedStudio.Id, OTT_Content__c = c1.Id,
            Primary_Territory__c = terr.Id, Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1), Licence_Status__c = 'Active',
            Approval_Status__c = 'Approved', Currency_Code__c = 'INR'
        );
        // No approved licence for c2!

        List<View_Log__c> logs = new List<View_Log__c>();
        for (Integer i = 0; i < 150; i++) {
            logs.add(new View_Log__c(
                External_Log_ID__c = 'BLK-VL-L-' + i, OTT_Content__c = c1.Id, Studio__c = licensedStudio.Id,
                Territory__c = terr.Id, View_Date__c = Date.newInstance(2026, 11, Math.mod(i, 28) + 1),
                View_Count__c = 1000, Revenue_Amount__c = 50
            ));
        }
        for (Integer i = 0; i < 50; i++) {
            logs.add(new View_Log__c(
                External_Log_ID__c = 'BLK-VL-U-' + i, OTT_Content__c = c2.Id, Studio__c = unlicensedStudio.Id,
                Territory__c = terr.Id, View_Date__c = Date.newInstance(2026, 11, Math.mod(i, 28) + 1),
                View_Count__c = 500, Revenue_Amount__c = 25
            ));
        }
        insert logs;

        StreamPulseRoyaltyRateProvider.testOverrideProvider = null;

        Test.startTest();
        Database.executeBatch(new StreamPulseRoyaltyBatch(2026, 11), 200);
        Test.stopTest();

        Map<String, Royalty_Statement__c> stmtByCode = new Map<String, Royalty_Statement__c>();
        for (Royalty_Statement__c rs : [
            SELECT Studio__r.Studio_Code__c, Total_Views__c, Total_Royalty_Amount__c, Statement_Status__c, Notes__c
            FROM Royalty_Statement__c
        ]) {
            stmtByCode.put(rs.Studio__r.Studio_Code__c, rs);
        }

        // Licensed studio: 150,000 views -> 100,000 * 0.10 + 50,000 * 0.08 = 14,000.00 (Calculated!)
        Royalty_Statement__c licStmt = stmtByCode.get('BLK-LIC');
        Assert.areEqual(150000, licStmt.Total_Views__c);
        Assert.areEqual(14000.00, licStmt.Total_Royalty_Amount__c);
        Assert.areEqual('Calculated', licStmt.Statement_Status__c);

        // Unlicensed studio: MUST be Pending Review (NOT Calculated!)
        Royalty_Statement__c unlStmt = stmtByCode.get('BLK-UNL');
        Assert.areEqual(25000, unlStmt.Total_Views__c);
        Assert.areEqual(0.00, unlStmt.Total_Royalty_Amount__c);
        Assert.areEqual('Pending Review', unlStmt.Statement_Status__c, 'Unlicensed line must NOT leave statement as Calculated');
        Assert.isTrue(unlStmt.Notes__c.contains('unlicensed'));
    }
}

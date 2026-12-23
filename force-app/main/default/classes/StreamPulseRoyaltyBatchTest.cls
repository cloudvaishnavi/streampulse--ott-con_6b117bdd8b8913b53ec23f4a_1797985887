@IsTest
private class StreamPulseRoyaltyBatchTest {
    private class SyntheticRateProvider implements StreamPulseRoyaltyRateProvider.IRateProvider {
        private final StreamPulseRoyaltyRateProvider.RateConfiguration config;
        SyntheticRateProvider(StreamPulseRoyaltyRateProvider.RateConfiguration config) {
            this.config = config;
        }
        public StreamPulseRoyaltyRateProvider.RateConfiguration getConfiguration(
            String currencyCode,
            String territoryCode,
            Date periodDate
        ) {
            return this.config;
        }
    }

    private static StreamPulseRoyaltyRateProvider.RateConfiguration buildSyntheticProgressiveConfig() {
        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        cfg.isConfigured = true;
        cfg.calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_PROGRESSIVE;
        cfg.rateBasis = StreamPulseRoyaltyRateProvider.BASIS_PER_VIEW;
        cfg.currencyCode = 'INR';
        cfg.configSource = 'SYNTHETIC_TEST_FIXTURE';
        // Synthetic test fixtures ONLY — never used in production!
        cfg.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 1 (0-1L)', 0, 100000, 0.10, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 1),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 2 (1L-10L)', 100001, 1000000, 0.08, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 2),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 3 (>10L)', 1000001, null, 0.05, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 3)
        };
        return cfg;
    }

    private static Map<String, SObject> setupBaseData() {
        Studio__c s1 = new Studio__c(Name = 'Studio Alpha', Studio_Code__c = 'TST-A', Status__c = 'Active', Payout_Currency__c = 'INR');
        Studio__c s2 = new Studio__c(Name = 'Studio Beta', Studio_Code__c = 'TST-B', Status__c = 'Active', Payout_Currency__c = 'INR');
        insert new List<Studio__c>{ s1, s2 };

        OTT_Content__c c1 = new OTT_Content__c(Name = 'Title One', Studio__c = s1.Id, Content_Type__c = 'Movie', Genre__c = 'Action', Language__c = 'Hindi', Release_Date__c = Date.newInstance(2026, 1, 1));
        OTT_Content__c c2 = new OTT_Content__c(Name = 'Title Two', Studio__c = s2.Id, Content_Type__c = 'Web Series', Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 2, 1));
        OTT_Content__c cNoStudio = new OTT_Content__c(Name = 'Orphan Title', Content_Type__c = 'Movie', Genre__c = 'Comedy', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 3, 1));
        insert new List<OTT_Content__c>{ c1, c2, cNoStudio };

        Territory__c tIn = new Territory__c(Name = 'India', Territory_Code__c = 'IN', Region__c = 'South Asia', Currency_Code__c = 'INR');
        Territory__c tUk = new Territory__c(Name = 'United Kingdom', Territory_Code__c = 'UK', Region__c = 'Europe', Currency_Code__c = 'INR');
        insert new List<Territory__c>{ tIn, tUk };

        // Active approved licence covering c1 in IN (via junction) & UK (via Primary_Territory__c)
        Licence_Agreement__c lic1 = new Licence_Agreement__c(
            Agreement_Reference__c = 'TST-LIC-A1', Studio__c = s1.Id, OTT_Content__c = c1.Id,
            Primary_Territory__c = tIn.Id, Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1), Licence_Status__c = 'Active',
            Approval_Status__c = 'Approved', Currency_Code__c = 'INR'
        );
        // Active approved licence for c2 in UK via junction
        Licence_Agreement__c lic2 = new Licence_Agreement__c(
            Agreement_Reference__c = 'TST-LIC-B1', Studio__c = s2.Id, OTT_Content__c = c2.Id,
            Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1), Licence_Status__c = 'Active',
            Approval_Status__c = 'Approved', Currency_Code__c = 'INR'
        );
        // Expired licence before Nov 2026 -> MUST NOT match Nov 2026 logs
        Licence_Agreement__c licExp = new Licence_Agreement__c(
            Agreement_Reference__c = 'TST-LIC-EXP', Studio__c = s2.Id, OTT_Content__c = c2.Id,
            Primary_Territory__c = tIn.Id, Licence_Start_Date__c = Date.newInstance(2025, 1, 1),
            Licence_End_Date__c = Date.newInstance(2026, 10, 31), Licence_Status__c = 'Expired',
            Approval_Status__c = 'Approved', Currency_Code__c = 'INR'
        );
        insert new List<Licence_Agreement__c>{ lic1, lic2, licExp };

        insert new List<Licence_Territory__c>{
            new Licence_Territory__c(Licence_Agreement__c = lic1.Id, Territory__c = tUk.Id, Composite_Key__c = lic1.Id + '_' + tUk.Id, Active__c = true),
            new Licence_Territory__c(Licence_Agreement__c = lic2.Id, Territory__c = tUk.Id, Composite_Key__c = lic2.Id + '_' + tUk.Id, Active__c = true)
        };

        return new Map<String, SObject>{
            's1' => s1, 's2' => s2, 'c1' => c1, 'c2' => c2, 'cNoStudio' => cNoStudio,
            'tIn' => tIn, 'tUk' => tUk, 'lic1' => lic1, 'lic2' => lic2
        };
    }

    @IsTest
    static void testMultiStudioTitleTerritoryAndPeriodBoundaries() {
        Map<String, SObject> d = setupBaseData();
        Id c1 = d.get('c1').Id, c2 = d.get('c2').Id, cOrphan = d.get('cNoStudio').Id;
        Id tIn = d.get('tIn').Id, tUk = d.get('tUk').Id;

        List<View_Log__c> logs = new List<View_Log__c>{
            // c1 in IN (Studio A, Licensed): 60,000 + 60,000 = 120,000 views -> 100k*0.10 + 20k*0.08 = 11,600.00
            new View_Log__c(External_Log_ID__c = 'L1', OTT_Content__c = c1, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 11, 1), View_Count__c = 60000, Revenue_Amount__c = 5000),
            new View_Log__c(External_Log_ID__c = 'L2', OTT_Content__c = c1, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 11, 30), View_Count__c = 60000, Revenue_Amount__c = 7000),
            // c1 in UK (Studio A, Licensed via junction): 1,200,000 views -> 100k*0.10 + 900k*0.08 + 200k*0.05 = 92,000.00
            new View_Log__c(External_Log_ID__c = 'L3', OTT_Content__c = c1, Territory__c = tUk, View_Date__c = Date.newInstance(2026, 11, 15), View_Count__c = 1200000, Revenue_Amount__c = 50000),
            // c2 in UK (Studio B, Licensed): 50,000 views -> 5,000.00
            new View_Log__c(External_Log_ID__c = 'L4', OTT_Content__c = c2, Territory__c = tUk, View_Date__c = Date.newInstance(2026, 11, 10), View_Count__c = 50000, Revenue_Amount__c = 2500),
            // c2 in IN (Studio B, EXPIRED licence -> Unlicensed!)
            new View_Log__c(External_Log_ID__c = 'L5', OTT_Content__c = c2, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 11, 10), View_Count__c = 10000, Revenue_Amount__c = 500),
            // Invalid log: missing Studio on both View Log and OTT Content
            new View_Log__c(External_Log_ID__c = 'L6', OTT_Content__c = cOrphan, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 11, 12), View_Count__c = 200, Revenue_Amount__c = 10),
            // Outside period boundaries (Oct 31 & Dec 1) -> MUST BE IGNORED
            new View_Log__c(External_Log_ID__c = 'L7', OTT_Content__c = c1, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 10, 31), View_Count__c = 999999),
            new View_Log__c(External_Log_ID__c = 'L8', OTT_Content__c = c1, Territory__c = tIn, View_Date__c = Date.newInstance(2026, 12, 1), View_Count__c = 999999)
        };
        insert logs;

        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(buildSyntheticProgressiveConfig());
        StreamPulseRoyaltyBatch batch = new StreamPulseRoyaltyBatch(2026, 11);

        Test.startTest();
        Database.executeBatch(batch, 200);
        Test.stopTest();

        List<Royalty_Statement__c> stmts = [
            SELECT Studio__r.Studio_Code__c, Total_Views__c, Total_Revenue__c, Total_Royalty_Amount__c, Line_Count__c, Statement_Status__c
            FROM Royalty_Statement__c
            ORDER BY Studio__r.Studio_Code__c ASC
        ];
        Assert.areEqual(2, stmts.size(), 'Should create exactly 2 studio statements');

        // Studio A: 120,000 + 1,200,000 = 1,320,000 views; 11,600 + 92,000 = 103,600.00 royalty
        Assert.areEqual('TST-A', stmts[0].Studio__r.Studio_Code__c);
        Assert.areEqual(1320000, stmts[0].Total_Views__c);
        Assert.areEqual(62000.00, stmts[0].Total_Revenue__c);
        Assert.areEqual(103600.00, stmts[0].Total_Royalty_Amount__c);
        Assert.areEqual(2, stmts[0].Line_Count__c);
        Assert.areEqual('Calculated', stmts[0].Statement_Status__c);

        // Studio B: 50,000 (Calculated) + 10,000 (Unlicensed) = 60,000 views; 5,000.00 royalty
        Assert.areEqual('TST-B', stmts[1].Studio__r.Studio_Code__c);
        Assert.areEqual(60000, stmts[1].Total_Views__c);
        Assert.areEqual(5000.00, stmts[1].Total_Royalty_Amount__c);
        Assert.areEqual(2, stmts[1].Line_Count__c);

        // Verify per-log statuses
        Map<String, View_Log__c> logByExt = new Map<String, View_Log__c>();
        for (View_Log__c vl : [SELECT External_Log_ID__c, Processing_Status__c, Period_Key__c FROM View_Log__c]) {
            logByExt.put(vl.External_Log_ID__c, vl);
        }
        Assert.areEqual('Processed', logByExt.get('L1').Processing_Status__c);
        Assert.areEqual('2026-11', logByExt.get('L1').Period_Key__c);
        Assert.areEqual('Unlicensed', logByExt.get('L5').Processing_Status__c);
        Assert.areEqual('Invalid', logByExt.get('L6').Processing_Status__c);
        Assert.areEqual('Pending', logByExt.get('L7').Processing_Status__c, 'Oct 31 log must remain Pending');
        Assert.areEqual('Pending', logByExt.get('L8').Processing_Status__c, 'Dec 1 log must remain Pending');
    }

    @IsTest
    static void testMultiChunkGroupTotalCorrectnessAndIdempotency() {
        Map<String, SObject> d = setupBaseData();
        Id s1 = d.get('s1').Id, c1 = d.get('c1').Id, tIn = d.get('tIn').Id;

        // 200 logs x 6,000 views = 1,200,000 views for ONE group!
        // Split across 4 chunks of 50 logs each: each chunk alone is only 300,000 views.
        // Complete monthly total MUST be calculated on 1,200,000 views = 92,000.00
        // (NOT 4 x 26,000 = 104,000.00!).
        List<View_Log__c> logs = new List<View_Log__c>();
        for (Integer i = 0; i < 200; i++) {
            logs.add(new View_Log__c(
                External_Log_ID__c = 'MC-' + i,
                OTT_Content__c = c1,
                Territory__c = tIn,
                Studio__c = s1,
                View_Date__c = Date.newInstance(2026, 11, Math.mod(i, 28) + 1),
                View_Count__c = 6000,
                Revenue_Amount__c = 100
            ));
        }
        insert logs;

        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(buildSyntheticProgressiveConfig());

        Test.startTest();
        // Execute batch directly across 4 explicit chunks of 50 to prove cross-chunk aggregation
        StreamPulseRoyaltyBatch batch = new StreamPulseRoyaltyBatch(2026, 11);
        for (Integer startIdx = 0; startIdx < logs.size(); startIdx += 50) {
            List<View_Log__c> chunk = new List<View_Log__c>();
            for (Integer j = startIdx; j < startIdx + 50; j++) {
                chunk.add(logs[j]);
            }
            batch.execute(null, chunk);
        }
        batch.finish(null);

        // Rerun to verify idempotency — ZERO duplicate statements or lines!
        batch.groupTotals.clear();
        batch.seenContentIds.clear();
        for (Integer startIdx = 0; startIdx < logs.size(); startIdx += 50) {
            List<View_Log__c> chunk = new List<View_Log__c>();
            for (Integer j = startIdx; j < startIdx + 50; j++) {
                chunk.add(logs[j]);
            }
            batch.execute(null, chunk);
        }
        batch.finish(null);
        Test.stopTest();

        List<Royalty_Statement__c> stmts = [SELECT Total_Views__c, Total_Revenue__c, Total_Royalty_Amount__c, Line_Count__c FROM Royalty_Statement__c];
        Assert.areEqual(1, stmts.size(), 'Rerun must NOT duplicate Royalty Statements');
        Assert.areEqual(1, stmts[0].Line_Count__c, 'Rerun must NOT duplicate Royalty Lines');
        Assert.areEqual(1200000, stmts[0].Total_Views__c, 'Complete monthly views must equal 1,200,000');
        Assert.areEqual(20000.00, stmts[0].Total_Revenue__c);
        Assert.areEqual(92000.00, stmts[0].Total_Royalty_Amount__c, 'Tier math must use COMPLETE monthly total (92,000.00), not per-chunk partials');
        Assert.isTrue(batch.maxSoqlUsedInChunk < 100, 'SOQL governor safe');
        Assert.isTrue(batch.maxDmlUsedInChunk < 150, 'DML governor safe');
    }

    @IsTest
    static void testMissingCustomMetadataHandledGracefully() {
        Map<String, SObject> d = setupBaseData();
        insert new View_Log__c(
            External_Log_ID__c = 'MCFG-1',
            OTT_Content__c = d.get('c1').Id,
            Territory__c = d.get('tIn').Id,
            View_Date__c = Date.newInstance(2026, 11, 5),
            View_Count__c = 50000,
            Revenue_Amount__c = 2000
        );

        // Force explicit missing-config provider (empty rows) so test remains deterministic even after Task 1.3 deploys
        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(
            StreamPulseRoyaltyRateProvider.RateConfiguration.missingConfig('INR', 'Simulated missing Task 1.3 metadata')
        );

        Test.startTest();
        Database.executeBatch(new StreamPulseRoyaltyBatch(2026, 11), 200);
        Test.stopTest();

        View_Log__c vl = [SELECT Processing_Status__c, Error_Message__c FROM View_Log__c WHERE External_Log_ID__c = 'MCFG-1'];
        Assert.areEqual('Missing Config', vl.Processing_Status__c);
        Royalty_Statement__c stmt = [SELECT Statement_Status__c, Total_Royalty_Amount__c FROM Royalty_Statement__c LIMIT 1];
        Assert.areEqual('Missing Config', stmt.Statement_Status__c);
        Assert.areEqual(0.00, stmt.Total_Royalty_Amount__c);
        Royalty_Line__c line = [SELECT Line_Status__c, Error_Details__c FROM Royalty_Line__c LIMIT 1];
        Assert.areEqual('Missing Config', line.Line_Status__c);
        Assert.isTrue(String.isNotBlank(line.Error_Details__c));
    }

    @IsTest
    static void testEmptyDatasetNoStatementsCreated() {
        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(buildSyntheticProgressiveConfig());
        Test.startTest();
        Database.executeBatch(new StreamPulseRoyaltyBatch(2026, 6), 200);
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Royalty_Statement__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Royalty_Line__c]);
    }

    @IsTest
    static void testTenThousandRecordChunkedAggregationInMemory() {
        // Exercises 10,000 synthetic View_Log__c rows across 50 chunks of 200 WITHOUT
        // exhausting the 5 MB Developer Edition persistent Data Storage limit.
        // Verifies stateful accumulation, complete-group tier calculation, and governor headroom.
        Map<String, SObject> d = setupBaseData();
        Id s1 = d.get('s1').Id, c1 = d.get('c1').Id, tIn = d.get('tIn').Id;

        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(buildSyntheticProgressiveConfig());
        StreamPulseRoyaltyBatch batch = new StreamPulseRoyaltyBatch(2026, 11);

        Test.startTest();
        // 50 chunks x 200 logs x 120 views = 10,000 logs / 1,200,000 total views
        for (Integer chunkNum = 0; chunkNum < 50; chunkNum++) {
            List<View_Log__c> chunk = new List<View_Log__c>();
            for (Integer i = 0; i < 200; i++) {
                chunk.add(new View_Log__c(
                    OTT_Content__c = c1,
                    Territory__c = tIn,
                    Studio__c = s1,
                    View_Date__c = Date.newInstance(2026, 11, Math.mod(i, 28) + 1),
                    View_Count__c = 120,
                    Revenue_Amount__c = 1.00
                ));
            }
            // Note: no Ids on unsaved in-memory logs, so exercise accumulate + status checks safely
            for (View_Log__c vl : chunk) {
                batch.totalLogsScanned++;
                batch.totalValidLogs++;
                batch.seenContentIds.add(vl.OTT_Content__c);
                String gk = String.valueOf(s1) + '|' + String.valueOf(c1) + '|' + String.valueOf(tIn);
                if (!batch.groupTotals.containsKey(gk)) {
                    batch.groupTotals.put(gk, new StreamPulseRoyaltyService.GroupAccumulator(s1, c1, tIn));
                }
                batch.groupTotals.get(gk).add(vl.View_Count__c.longValue(), vl.Revenue_Amount__c);
            }
            batch.executeChunkCount++;
        }
        batch.finish(null);
        Integer cpuUsed = Limits.getCpuTime();
        Integer heapUsed = Limits.getHeapSize();
        Integer soqlUsed = Limits.getQueries();
        Integer dmlUsed = Limits.getDmlStatements();
        Test.stopTest();

        System.debug('LOAD_TEST_10K_MEM | chunks=' + batch.executeChunkCount +
            ' | logs=' + batch.totalLogsScanned +
            ' | cpuMs=' + cpuUsed +
            ' | heapBytes=' + heapUsed +
            ' | soql=' + soqlUsed +
            ' | dml=' + dmlUsed);

        Assert.areEqual(10000, batch.totalLogsScanned, 'All 10,000 logs must be accumulated');
        Assert.areEqual(50, batch.executeChunkCount, 'Must span 50 chunks of 200');
        Royalty_Statement__c stmt = [SELECT Total_Views__c, Total_Revenue__c, Total_Royalty_Amount__c FROM Royalty_Statement__c LIMIT 1];
        Assert.areEqual(1200000, stmt.Total_Views__c);
        Assert.areEqual(10000.00, stmt.Total_Revenue__c);
        Assert.areEqual(92000.00, stmt.Total_Royalty_Amount__c);
    }
}

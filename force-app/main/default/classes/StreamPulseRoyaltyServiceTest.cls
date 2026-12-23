@IsTest
private class StreamPulseRoyaltyServiceTest {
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

    private static StreamPulseRoyaltyRateProvider.RateConfiguration buildPerViewConfig(String method) {
        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        cfg.isConfigured = true;
        cfg.calculationMethod = method;
        cfg.rateBasis = StreamPulseRoyaltyRateProvider.BASIS_PER_VIEW;
        cfg.currencyCode = 'INR';
        cfg.configSource = 'SYNTHETIC_TEST_FIXTURE';
        // Synthetic test rates ONLY — not production rates!
        cfg.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 1 (0-1L)', 0, 100000, 0.10, null, 'INR', 'ALL', method, 'PER_VIEW', 1),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 2 (1L-10L)', 100001, 1000000, 0.08, null, 'INR', 'ALL', method, 'PER_VIEW', 2),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 3 (>10L)', 1000001, null, 0.05, null, 'INR', 'ALL', method, 'PER_VIEW', 3)
        };
        return cfg;
    }

    private static StreamPulseRoyaltyRateProvider.RateConfiguration buildPercentRevConfig(String method) {
        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        cfg.isConfigured = true;
        cfg.calculationMethod = method;
        cfg.rateBasis = StreamPulseRoyaltyRateProvider.BASIS_PERCENT_REVENUE;
        cfg.currencyCode = 'INR';
        cfg.configSource = 'SYNTHETIC_TEST_FIXTURE';
        // Synthetic test percentages ONLY — not production rates!
        cfg.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 1 (0-1L)', 0, 100000, null, 10.0, 'INR', 'ALL', method, 'PERCENT_REVENUE', 1),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 2 (1L-10L)', 100001, 1000000, null, 12.5, 'INR', 'ALL', method, 'PERCENT_REVENUE', 2),
            new StreamPulseRoyaltyRateProvider.TierConfig('Tier 3 (>10L)', 1000001, null, null, 15.0, 'INR', 'ALL', method, 'PERCENT_REVENUE', 3)
        };
        return cfg;
    }

    @IsTest
    static void testProgressivePerViewTierBoundaries() {
        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = buildPerViewConfig(StreamPulseRoyaltyRateProvider.METHOD_PROGRESSIVE);

        // Zero views
        StreamPulseRoyaltyService.CalculationResult r0 = StreamPulseRoyaltyService.calculateRoyalty(0, 0, cfg);
        Assert.areEqual('Zero Views', r0.lineStatus, 'Zero views should have Zero Views status');
        Assert.areEqual(0.00, r0.royaltyAmount, 'Zero views should yield 0.00 royalty');

        // Exact 1 lakh boundary: 100,000 * 0.10 = 10,000.00
        StreamPulseRoyaltyService.CalculationResult r1L = StreamPulseRoyaltyService.calculateRoyalty(100000, 0, cfg);
        Assert.areEqual('Calculated', r1L.lineStatus);
        Assert.areEqual(10000.00, r1L.royaltyAmount, '100,000 views exact boundary mismatch');
        Assert.areEqual('Progressive', r1L.calculationMethod);

        // 1 lakh + 1: 100,000 * 0.10 + 1 * 0.08 = 10,000.08
        StreamPulseRoyaltyService.CalculationResult r1L1 = StreamPulseRoyaltyService.calculateRoyalty(100001, 0, cfg);
        Assert.areEqual(10000.08, r1L1.royaltyAmount, '100,001 views boundary mismatch');

        // Exact 10 lakh boundary: 100,000 * 0.10 + 900,000 * 0.08 = 82,000.00
        StreamPulseRoyaltyService.CalculationResult r10L = StreamPulseRoyaltyService.calculateRoyalty(1000000, 0, cfg);
        Assert.areEqual(82000.00, r10L.royaltyAmount, '1,000,000 views exact boundary mismatch');

        // Above 10 lakh: 100,000 * 0.10 + 900,000 * 0.08 + 250,000 * 0.05 = 94,500.00
        StreamPulseRoyaltyService.CalculationResult r125L = StreamPulseRoyaltyService.calculateRoyalty(1250000, 0, cfg);
        Assert.areEqual(94500.00, r125L.royaltyAmount, '1,250,000 views progressive mismatch');
        Assert.isTrue(r125L.breakdown.contains('Tier 3'), 'Breakdown should include Tier 3');
    }

    @IsTest
    static void testFlatTierPerViewAndPercentRevenue() {
        StreamPulseRoyaltyRateProvider.RateConfiguration flatView = buildPerViewConfig(StreamPulseRoyaltyRateProvider.METHOD_FLAT_TIER);

        // 100,000 views falls in Tier 1 -> 100,000 * 0.10 = 10,000.00
        Assert.areEqual(10000.00, StreamPulseRoyaltyService.calculateRoyalty(100000, 0, flatView).royaltyAmount);
        // 100,001 views falls in Tier 2 -> 100,001 * 0.08 = 8,000.08
        Assert.areEqual(8000.08, StreamPulseRoyaltyService.calculateRoyalty(100001, 0, flatView).royaltyAmount);
        // 1,250,000 views falls in Tier 3 -> 1,250,000 * 0.05 = 62,500.00
        Assert.areEqual(62500.00, StreamPulseRoyaltyService.calculateRoyalty(1250000, 0, flatView).royaltyAmount);

        // Percent of Revenue (Flat)
        StreamPulseRoyaltyRateProvider.RateConfiguration flatRev = buildPercentRevConfig(StreamPulseRoyaltyRateProvider.METHOD_FLAT_TIER);
        StreamPulseRoyaltyService.CalculationResult revFlatRes = StreamPulseRoyaltyService.calculateRoyalty(500000, 100000.555, flatRev);
        // 100000.56 * 12.5% = 12500.07
        Assert.areEqual(12500.07, revFlatRes.royaltyAmount, 'Percent revenue flat tier rounding mismatch');

        // Percent of Revenue (Progressive): 200,000 views across Tier 1 (50%) and Tier 2 (50%) on 100,000 revenue
        // 50,000 * 10% + 50,000 * 12.5% = 5,000 + 6,250 = 11,250.00
        StreamPulseRoyaltyRateProvider.RateConfiguration progRev = buildPercentRevConfig(StreamPulseRoyaltyRateProvider.METHOD_PROGRESSIVE);
        StreamPulseRoyaltyService.CalculationResult revProgRes = StreamPulseRoyaltyService.calculateRoyalty(200000, 100000.00, progRev);
        Assert.areEqual(11250.00, revProgRes.royaltyAmount, 'Percent revenue progressive mismatch');
    }

    @IsTest
    static void testMissingInvalidAndEdgeConfigurations() {
        // Missing configuration
        StreamPulseRoyaltyService.CalculationResult missingRes = StreamPulseRoyaltyService.calculateRoyalty(
            5000,
            1000,
            StreamPulseRoyaltyRateProvider.missingConfig('INR', 'No metadata')
        );
        Assert.areEqual('Missing Config', missingRes.lineStatus, 'Missing config must NOT silently calculate as 0');
        Assert.areEqual(0.00, missingRes.royaltyAmount);

        // Negative views error
        StreamPulseRoyaltyService.CalculationResult negRes = StreamPulseRoyaltyService.calculateRoyalty(-10, 0, buildPerViewConfig('Progressive'));
        Assert.areEqual('Error', negRes.lineStatus);

        // Unsupported calculation method
        StreamPulseRoyaltyRateProvider.RateConfiguration badMethod = buildPerViewConfig('UnknownMethod');
        Assert.areEqual('Missing Config', StreamPulseRoyaltyService.calculateRoyalty(100, 0, badMethod).lineStatus);

        // Missing Rate_Per_View__c field on progressive tier
        StreamPulseRoyaltyRateProvider.RateConfiguration noRate = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        noRate.isConfigured = true;
        noRate.calculationMethod = 'Progressive';
        noRate.rateBasis = 'PER_VIEW';
        noRate.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Bad Tier', 0, null, null, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 1)
        };
        Assert.areEqual('Missing Config', StreamPulseRoyaltyService.calculateRoyalty(100, 0, noRate).lineStatus);

        // Incomplete tier ceiling (does not cover total views)
        StreamPulseRoyaltyRateProvider.RateConfiguration capped = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        capped.isConfigured = true;
        capped.calculationMethod = 'Progressive';
        capped.rateBasis = 'PER_VIEW';
        capped.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Only Tier 1', 0, 1000, 0.10, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 1)
        };
        Assert.areEqual('Missing Config', StreamPulseRoyaltyService.calculateRoyalty(2000, 0, capped).lineStatus);

        // Flat tier missing match
        capped.calculationMethod = 'Flat Tier';
        Assert.areEqual('Missing Config', StreamPulseRoyaltyService.calculateRoyalty(2000, 0, capped).lineStatus);

        // Currency precision HALF_UP check: 3 views * 0.005 = 0.015 -> 0.02
        StreamPulseRoyaltyRateProvider.RateConfiguration prec = new StreamPulseRoyaltyRateProvider.RateConfiguration();
        prec.isConfigured = true;
        prec.calculationMethod = 'Progressive';
        prec.rateBasis = 'PER_VIEW';
        prec.tiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>{
            new StreamPulseRoyaltyRateProvider.TierConfig('Tiny', 0, null, 0.005, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 1)
        };
        Assert.areEqual(0.02, StreamPulseRoyaltyService.calculateRoyalty(3, 0, prec).royaltyAmount, 'Rounding HALF_UP expected');

        // Default CustomMetadataRateProvider path reads deployed Royalty_Tier__mdt if present
        StreamPulseRoyaltyRateProvider.testOverrideProvider = null;
        StreamPulseRoyaltyRateProvider.RateConfiguration prodCfg = StreamPulseRoyaltyRateProvider.resolveConfiguration('INR', 'IN', Date.today());
        if (Schema.getGlobalDescribe().get('Royalty_Tier__mdt') != null) {
            Assert.isTrue(prodCfg.isConfigured, 'With Royalty_Tier__mdt deployed, INR config should load');
            Assert.areEqual(3, prodCfg.tiers.size(), 'Should load the 3 active demo INR tiers');
        } else {
            Assert.isFalse(prodCfg.isConfigured, 'Without Royalty_Tier__mdt deployed, config should report not configured');
            Assert.isTrue(String.isNotBlank(prodCfg.missingReason));
        }
    }

    @IsTest
    static void testPeriodWindowAndValidation() {
        StreamPulseRoyaltyService.PeriodWindow feb2026 = new StreamPulseRoyaltyService.PeriodWindow(2026, 2);
        Assert.areEqual(Date.newInstance(2026, 2, 1), feb2026.startDate);
        Assert.areEqual(Date.newInstance(2026, 2, 28), feb2026.endDate);
        Assert.areEqual('2026-02', feb2026.periodKey);

        StreamPulseRoyaltyService.PeriodWindow feb2024 = new StreamPulseRoyaltyService.PeriodWindow(2024, 2);
        Assert.areEqual(Date.newInstance(2024, 2, 29), feb2024.endDate, 'Leap year Feb end date');

        StreamPulseRoyaltyService.PeriodWindow prev = StreamPulseRoyaltyService.getPreviousMonthWindow();
        Assert.isTrue(prev.endDate < Date.today().toStartOfMonth());
        Assert.areEqual(prev.periodKey, StreamPulseRoyaltyService.formatPeriodKey(prev.startDate));
        Assert.isNull(StreamPulseRoyaltyService.formatPeriodKey(null));

        Boolean badMonthThrown = false;
        try {
            new StreamPulseRoyaltyService.PeriodWindow(2026, 13);
        } catch (StreamPulseRoyaltyService.RoyaltyException ex) {
            badMonthThrown = true;
        }
        Assert.isTrue(badMonthThrown, 'Month 13 must throw RoyaltyException');

        Boolean badYearThrown = false;
        try {
            new StreamPulseRoyaltyService.PeriodWindow(1999, 5);
        } catch (StreamPulseRoyaltyService.RoyaltyException ex) {
            badYearThrown = true;
        }
        Assert.isTrue(badYearThrown, 'Year 1999 must throw RoyaltyException');
    }

    @IsTest
    static void testLicenceEligibilityRules() {
        Date pStart = Date.newInstance(2026, 11, 1);
        Date pEnd = Date.newInstance(2026, 11, 30);

        // Eligible Active licence
        Licence_Agreement__c active = new Licence_Agreement__c(
            Licence_Status__c = 'Active',
            Approval_Status__c = 'Approved',
            Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1)
        );
        Assert.isTrue(StreamPulseRoyaltyService.isLicenceEligibleForPeriod(active, pStart, pEnd));

        // Expired BEFORE period start -> ineligible
        Licence_Agreement__c expiredBefore = new Licence_Agreement__c(
            Licence_Status__c = 'Expired',
            Approval_Status__c = 'Approved',
            Licence_Start_Date__c = Date.newInstance(2025, 1, 1),
            Licence_End_Date__c = Date.newInstance(2026, 10, 31)
        );
        Assert.isFalse(StreamPulseRoyaltyService.isLicenceEligibleForPeriod(expiredBefore, pStart, pEnd));

        // Expired AFTER period started (overlaps Nov) -> eligible for Nov
        Licence_Agreement__c expiredMid = new Licence_Agreement__c(
            Licence_Status__c = 'Expired',
            Approval_Status__c = 'Approved',
            Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2026, 11, 15)
        );
        Assert.isTrue(StreamPulseRoyaltyService.isLicenceEligibleForPeriod(expiredMid, pStart, pEnd));

        // Draft / unapproved -> ineligible
        Licence_Agreement__c draft = new Licence_Agreement__c(
            Licence_Status__c = 'Draft',
            Approval_Status__c = 'Not Submitted',
            Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1)
        );
        Assert.isFalse(StreamPulseRoyaltyService.isLicenceEligibleForPeriod(draft, pStart, pEnd));

        // Suspended even if approved -> ineligible
        Licence_Agreement__c suspended = new Licence_Agreement__c(
            Licence_Status__c = 'Suspended',
            Approval_Status__c = 'Approved',
            Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1)
        );
        Assert.isFalse(StreamPulseRoyaltyService.isLicenceEligibleForPeriod(suspended, pStart, pEnd));
    }

    @IsTest
    static void testCurrencyMismatchFlaggedAsError() {
        Studio__c studioUsd = new Studio__c(Name = 'USD Studio', Studio_Code__c = 'TST-USD', Status__c = 'Active', Payout_Currency__c = 'USD');
        insert studioUsd;
        OTT_Content__c title = new OTT_Content__c(
            Name = 'Cross Currency Movie', Studio__c = studioUsd.Id, Content_Type__c = 'Movie',
            Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 1, 1)
        );
        insert title;
        Territory__c terr = new Territory__c(Name = 'India', Territory_Code__c = 'TIN', Region__c = 'South Asia', Currency_Code__c = 'INR');
        insert terr;
        Licence_Agreement__c licInr = new Licence_Agreement__c(
            Agreement_Reference__c = 'TST-CURR-001', Studio__c = studioUsd.Id, OTT_Content__c = title.Id,
            Primary_Territory__c = terr.Id, Licence_Start_Date__c = Date.newInstance(2026, 1, 1),
            Licence_End_Date__c = Date.newInstance(2027, 1, 1), Licence_Status__c = 'Active',
            Approval_Status__c = 'Approved', Currency_Code__c = 'INR'
        );
        insert licInr;

        StreamPulseRoyaltyRateProvider.testOverrideProvider = new SyntheticRateProvider(buildPerViewConfig('Progressive'));
        StreamPulseRoyaltyService.PeriodWindow period = new StreamPulseRoyaltyService.PeriodWindow(2026, 11);
        StreamPulseRoyaltyService.GroupAccumulator ga = new StreamPulseRoyaltyService.GroupAccumulator(studioUsd.Id, title.Id, terr.Id);
        ga.add(1000, 500);

        Map<String, StreamPulseRoyaltyService.GroupAccumulator> groups = new Map<String, StreamPulseRoyaltyService.GroupAccumulator>{
            ga.groupKey() => ga
        };
        Map<String, Licence_Agreement__c> licIdx = StreamPulseRoyaltyService.loadEligibleLicenceIndex(
            new Set<Id>{ title.Id }, period.startDate, period.endDate
        );

        StreamPulseRoyaltyService.GenerationSummary sum = StreamPulseRoyaltyService.generateStatementsAndLines(
            period, groups, licIdx, null
        );
        Assert.areEqual(1, sum.errorLines, 'Mismatched currencies must be flagged as Error');
        Royalty_Line__c line = [SELECT Line_Status__c, Error_Details__c FROM Royalty_Line__c LIMIT 1];
        Assert.areEqual('Error', line.Line_Status__c);
        Assert.isTrue(line.Error_Details__c.contains('Currency mismatch'));
    }

    @IsTest
    static void testCustomMetadataRowMappingAndTerritoryFallback() {
        StreamPulseRoyaltyRateProvider.CustomMetadataRateProvider provider =
            new StreamPulseRoyaltyRateProvider.CustomMetadataRateProvider();
        Date pDate = Date.newInstance(2026, 11, 30);

        // Empty rows
        Assert.isFalse(provider.buildConfigFromRows(new List<Map<String, Object>>(), 'INR', 'IN', pDate).isConfigured);

        List<Map<String, Object>> rows = new List<Map<String, Object>>{
            new Map<String, Object>{
                'MasterLabel' => 'Global Tier 2', 'Min_Views__c' => 100001, 'Max_Views__c' => 1000000,
                'Rate_Per_View__c' => 0.08, 'Currency_Code__c' => 'INR', 'Territory_Code__c' => 'ALL',
                'Calculation_Method__c' => 'Progressive', 'Rate_Basis__c' => 'PER_VIEW', 'Sequence_Order__c' => 2,
                'Effective_From__c' => Date.newInstance(2026, 1, 1), 'Effective_To__c' => Date.newInstance(2027, 1, 1)
            },
            new Map<String, Object>{
                'MasterLabel' => 'Global Tier 1', 'Min_Views__c' => 0, 'Max_Views__c' => 100000,
                'Rate_Per_View__c' => 0.10, 'Currency_Code__c' => 'INR', 'Territory_Code__c' => 'ALL',
                'Calculation_Method__c' => 'Progressive', 'Rate_Basis__c' => 'PER_VIEW', 'Sequence_Order__c' => 1
            },
            new Map<String, Object>{
                'MasterLabel' => 'IN Override', 'Min_Views__c' => 0, 'Max_Views__c' => null,
                'Rate_Per_View__c' => 0.12, 'Currency_Code__c' => 'INR', 'Territory_Code__c' => 'IN',
                'Calculation_Method__c' => 'Flat Tier', 'Rate_Basis__c' => 'PER_VIEW', 'Sequence_Order__c' => 1
            },
            new Map<String, Object>{
                'MasterLabel' => 'Expired Tier', 'Min_Views__c' => 0, 'Max_Views__c' => null,
                'Rate_Per_View__c' => 0.99, 'Currency_Code__c' => 'INR', 'Territory_Code__c' => 'UK',
                'Calculation_Method__c' => 'Flat Tier', 'Effective_To__c' => Date.newInstance(2026, 1, 1)
            },
            new Map<String, Object>{
                'MasterLabel' => 'USD Only', 'Min_Views__c' => 0, 'Max_Views__c' => null,
                'Rate_Per_View__c' => 0.01, 'Currency_Code__c' => 'USD', 'Territory_Code__c' => 'US',
                'Calculation_Method__c' => 'Flat Tier'
            },
            new Map<String, Object>{
                'MasterLabel' => 'Bad Method', 'Min_Views__c' => 0, 'Max_Views__c' => null,
                'Rate_Per_View__c' => 0.01, 'Currency_Code__c' => 'GBP', 'Territory_Code__c' => 'GB',
                'Calculation_Method__c' => 'Bogus'
            }
        };

        // Exact territory override wins
        StreamPulseRoyaltyRateProvider.RateConfiguration inCfg = provider.buildConfigFromRows(rows, 'INR', 'IN', pDate);
        Assert.isTrue(inCfg.isConfigured);
        Assert.areEqual('Flat Tier', inCfg.calculationMethod);
        Assert.areEqual(1, inCfg.tiers.size());

        // Fallback to global ALL (sorted ascending by Sequence_Order__c)
        StreamPulseRoyaltyRateProvider.RateConfiguration ukCfg = provider.buildConfigFromRows(rows, 'INR', 'UK', pDate);
        Assert.isTrue(ukCfg.isConfigured);
        Assert.areEqual('Progressive', ukCfg.calculationMethod);
        Assert.areEqual(2, ukCfg.tiers.size());
        Assert.areEqual('Global Tier 1', ukCfg.tiers[0].tierName);

        // No matching currency/territory
        Assert.isFalse(provider.buildConfigFromRows(rows, 'EUR', 'FR', pDate).isConfigured);

        // Invalid calculation method rejected
        Assert.isFalse(provider.buildConfigFromRows(rows, 'GBP', 'GB', pDate).isConfigured);

        // TierConfig comparator edge branches (equal sequence, null maxViews)
        StreamPulseRoyaltyRateProvider.TierConfig a = new StreamPulseRoyaltyRateProvider.TierConfig('A', 0, null, 0.1, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 0);
        StreamPulseRoyaltyRateProvider.TierConfig b = new StreamPulseRoyaltyRateProvider.TierConfig('B', 0, 100, 0.1, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 0);
        StreamPulseRoyaltyRateProvider.TierConfig c = new StreamPulseRoyaltyRateProvider.TierConfig('C', 50, 200, 0.1, null, 'INR', 'ALL', 'Progressive', 'PER_VIEW', 0);
        Assert.areEqual(1, a.compareTo(b));
        Assert.areEqual(-1, b.compareTo(a));
        Assert.areEqual(-1, b.compareTo(c));
        Assert.areEqual(0, a.compareTo(a));

        // Schema contract field validation helper
        Assert.isNull(provider.validateAndBuildSelectFields(null));
        Assert.isNull(provider.validateAndBuildSelectFields(new Set<String>{ 'active__c' }));
        List<String> validFields = provider.validateAndBuildSelectFields(new Set<String>{
            'min_views__c', 'max_views__c', 'calculation_method__c', 'active__c',
            'rate_per_view__c', 'currency_code__c', 'territory_code__c'
        });
        Assert.isTrue(validFields.contains('Rate_Per_View__c'));
        Assert.isFalse(validFields.contains('Rate_Percent__c'));
        Assert.areEqual(0, provider.toRowMaps(null, validFields).size());
        // Reuse Studio__c sObject row to verify generic toRowMaps conversion
        Studio__c st = new Studio__c(Name = 'RowMap Studio');
        List<Map<String, Object>> mapped = provider.toRowMaps(new List<SObject>{ st }, new List<String>{ 'Name' });
        Assert.areEqual('RowMap Studio', mapped[0].get('Name'));
    }
}

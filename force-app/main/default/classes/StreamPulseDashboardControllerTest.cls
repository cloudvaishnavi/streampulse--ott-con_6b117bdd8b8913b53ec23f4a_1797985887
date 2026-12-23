@IsTest
private class StreamPulseDashboardControllerTest {
    @IsTest
    static void testFilterOptionsAndDashboardData() {
        Studio__c studio = new Studio__c(Name = 'Dash Studio', Studio_Code__c = 'DSH-01', Status__c = 'Active', Payout_Currency__c = 'INR');
        insert studio;
        OTT_Content__c content = new OTT_Content__c(
            Name = 'Dash Title', Studio__c = studio.Id, Content_Type__c = 'Movie',
            Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.today().addDays(-40)
        );
        insert content;
        Territory__c terr = new Territory__c(Name = 'Dash India', Territory_Code__c = 'DIN', Region__c = 'South Asia', Currency_Code__c = 'INR');
        insert terr;
        Licence_Agreement__c licActive = new Licence_Agreement__c(
            Agreement_Reference__c = 'DSH-LIC-1', Studio__c = studio.Id, OTT_Content__c = content.Id,
            Primary_Territory__c = terr.Id, Licence_Start_Date__c = Date.today().addDays(-20),
            Licence_End_Date__c = Date.today().addDays(15), Licence_Status__c = 'Active', Approval_Status__c = 'Approved'
        );
        Licence_Agreement__c licPending = new Licence_Agreement__c(
            Agreement_Reference__c = 'DSH-LIC-2', Studio__c = studio.Id, OTT_Content__c = content.Id,
            Licence_Start_Date__c = Date.today(), Licence_End_Date__c = Date.today().addDays(90),
            Licence_Status__c = 'Pending Approval', Approval_Status__c = 'Pending'
        );
        Licence_Agreement__c licExpired = new Licence_Agreement__c(
            Agreement_Reference__c = 'DSH-LIC-3', Studio__c = studio.Id, OTT_Content__c = content.Id,
            Licence_Start_Date__c = Date.today().addDays(-120), Licence_End_Date__c = Date.today().addDays(-5),
            Licence_Status__c = 'Expired', Approval_Status__c = 'Approved'
        );
        insert new List<Licence_Agreement__c>{ licActive, licPending, licExpired };

        insert new Licence_Alert_Log__c(
            Alert_Key__c = 'DSH-ALERT-1', Licence_Agreement__c = licActive.Id,
            Alert_Type__c = 'Expiring in 30 Days', Alert_Date__c = System.now(),
            Days_To_Expiry_At_Alert__c = 15, Status__c = 'Open', Message__c = 'Expiring soon test alert'
        );

        Royalty_Statement__c stmt = new Royalty_Statement__c(
            Statement_Key__c = studio.Id + '_2026-11', Studio__c = studio.Id,
            Period_Year__c = 2026, Period_Month__c = 11, Period_Label__c = '2026-11',
            Period_Start_Date__c = Date.newInstance(2026, 11, 1),
            Period_End_Date__c = Date.newInstance(2026, 11, 30),
            Currency_Code__c = 'INR', Statement_Status__c = 'Missing Config', Payout_Status__c = 'Unpaid'
        );
        insert stmt;

        insert new Royalty_Line__c(
            Line_Key__c = studio.Id + '_' + content.Id + '_' + terr.Id + '_' + licActive.Id + '_2026-11',
            Royalty_Statement__c = stmt.Id, Studio__c = studio.Id, OTT_Content__c = content.Id,
            Territory__c = terr.Id, Licence_Agreement__c = licActive.Id,
            Period_Year__c = 2026, Period_Month__c = 11, View_Count__c = 50000,
            Revenue_Amount__c = 2500.00, Royalty_Amount__c = 0.00, Line_Status__c = 'Missing Config'
        );

        Test.startTest();
        StreamPulseDashboardController.FilterOptions opts = StreamPulseDashboardController.getFilterOptions();
        StreamPulseDashboardController.DashboardData allData = StreamPulseDashboardController.getDashboardData(
            null, null, null, null, null, null, null, null
        );
        StreamPulseDashboardController.DashboardData filtered = StreamPulseDashboardController.getDashboardData(
            studio.Id, content.Id, terr.Id, 2026, 11, 'Active', 'Missing Config', 'Dash'
        );
        StreamPulseDashboardController.DashboardData noMatch = StreamPulseDashboardController.getDashboardData(
            null, null, null, null, null, null, null, 'ZZZZ_NO_MATCH'
        );
        Test.stopTest();

        Assert.areEqual(1, opts.studios.size());
        Assert.areEqual(1, opts.contents.size());
        Assert.areEqual(1, opts.territories.size());
        Boolean expectedCfg = Schema.getGlobalDescribe().get('Royalty_Tier__mdt') != null;
        Assert.areEqual(expectedCfg, opts.royaltyConfigAvailable, 'royaltyConfigAvailable should match Royalty_Tier__mdt deployment state');

        Assert.areEqual(1, allData.kpis.totalStudios);
        Assert.areEqual(1, allData.kpis.totalContents);
        Assert.areEqual(1, allData.kpis.activeLicences);
        Assert.areEqual(1, allData.kpis.expiringSoonLicences);
        Assert.areEqual(1, allData.kpis.missingConfigStatements);
        Assert.areEqual(0, allData.kpis.verifiedTotalRoyalties, 'Missing config must not count as verified royalty');
        Assert.areEqual(1, allData.licenceMonitoring.pendingApprovalCount);
        Assert.areEqual(1, allData.licenceMonitoring.expiredCount);
        Assert.areEqual(2, allData.licenceMonitoring.recentAlerts.size(), 'Expect manual expiring alert + auto Pending Approval alert');

        Assert.areEqual(1, filtered.statements.size());
        Assert.areEqual(1, filtered.lines.size());
        Assert.areEqual('—', filtered.lines[0].rateDisplay, 'Unconfigured line must show dash rather than misleading percentage');
        Assert.areEqual(50000, filtered.totals.totalViews);
        Assert.areEqual(0, noMatch.statements.size());

        // Verify per-view rateDisplay formatting (never mislabelled as %)
        Royalty_Line__c pvLine = new Royalty_Line__c(
            Line_Key__c = studio.Id + '_' + content.Id + '_' + terr.Id + '_PV_' + licActive.Id + '_2026-10',
            Royalty_Statement__c = stmt.Id, Studio__c = studio.Id, OTT_Content__c = content.Id,
            Territory__c = terr.Id, Licence_Agreement__c = licActive.Id,
            Period_Year__c = 2026, Period_Month__c = 10, View_Count__c = 145000,
            Revenue_Amount__c = 38500.00, Royalty_Amount__c = 13600.00, Applied_Rate__c = 9.3793,
            Calculation_Breakdown__c = 'Progressive (PER_VIEW) | Total Views: 145000',
            Line_Status__c = 'Calculated'
        );
        insert pvLine;
        StreamPulseDashboardController.DashboardData pvData = StreamPulseDashboardController.getDashboardData(
            studio.Id, null, null, null, null, null, null, null
        );
        Boolean foundPerView = false;
        for (StreamPulseDashboardController.LineRow lr : pvData.lines) {
            if (lr.id == pvLine.Id) {
                Assert.isTrue(lr.rateDisplay.contains('/ view'), 'PER_VIEW rate must be labelled / view, got: ' + lr.rateDisplay);
                Assert.isFalse(lr.rateDisplay.contains('%'), 'PER_VIEW rate must not display %');
                foundPerView = true;
            }
        }
        Assert.isTrue(foundPerView);
    }
}

/**
 * Secure, cacheable Apex controller powering the StreamPulse LWC Dashboard (Task 2.2).
 *
 * Enforces sharing (`with sharing`), CRUD/FLS (`WITH USER_MODE`), zero hardcoded
 * dashboard results, and explicit detection of missing Task 1.3 `Royalty_Tier__mdt`
 * configuration so missing rates are never misrepresented as zero payable royalties.
 */
public with sharing class StreamPulseDashboardController {
    public class FilterOptions {
        @AuraEnabled public List<OptionItem> studios;
        @AuraEnabled public List<OptionItem> contents;
        @AuraEnabled public List<OptionItem> territories;
        @AuraEnabled public List<OptionItem> years;
        @AuraEnabled public Boolean royaltyConfigAvailable;
        @AuraEnabled public String royaltyConfigMessage;
    }

    public class OptionItem {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public OptionItem(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }

    public class DashboardData {
        @AuraEnabled public KpiSummary kpis;
        @AuraEnabled public List<StatementRow> statements;
        @AuraEnabled public List<LineRow> lines;
        @AuraEnabled public LicenceMonitoring licenceMonitoring;
        @AuraEnabled public Boolean royaltyConfigAvailable;
        @AuraEnabled public String royaltyConfigMessage;
        @AuraEnabled public TotalsSummary totals;
    }

    public class KpiSummary {
        @AuraEnabled public Integer totalStudios = 0;
        @AuraEnabled public Integer totalContents = 0;
        @AuraEnabled public Integer activeLicences = 0;
        @AuraEnabled public Integer expiringSoonLicences = 0;
        @AuraEnabled public Decimal totalViews = 0;
        @AuraEnabled public Decimal totalRevenue = 0;
        @AuraEnabled public Decimal verifiedTotalRoyalties = 0;
        @AuraEnabled public Integer pendingStatements = 0;
        @AuraEnabled public Integer missingConfigStatements = 0;
    }

    public class TotalsSummary {
        @AuraEnabled public Decimal totalViews = 0;
        @AuraEnabled public Decimal totalRevenue = 0;
        @AuraEnabled public Decimal totalRoyalties = 0;
        @AuraEnabled public Integer statementCount = 0;
    }

    public class StatementRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String statementNumber;
        @AuraEnabled public Id studioId;
        @AuraEnabled public String studioName;
        @AuraEnabled public String periodLabel;
        @AuraEnabled public Integer periodYear;
        @AuraEnabled public Integer periodMonth;
        @AuraEnabled public Decimal totalViews;
        @AuraEnabled public Decimal totalRevenue;
        @AuraEnabled public Decimal totalRoyaltyAmount;
        @AuraEnabled public String currencyCode;
        @AuraEnabled public String statementStatus;
        @AuraEnabled public String payoutStatus;
        @AuraEnabled public String calculationMethod;
        @AuraEnabled public Integer lineCount;
        @AuraEnabled public String recordUrl;
        @AuraEnabled public String statusBadgeClass;
    }

    public class LineRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String lineNumber;
        @AuraEnabled public Id statementId;
        @AuraEnabled public String statementNumber;
        @AuraEnabled public String studioName;
        @AuraEnabled public String contentTitle;
        @AuraEnabled public String territoryName;
        @AuraEnabled public String licenceNumber;
        @AuraEnabled public String licenceRef;
        @AuraEnabled public Decimal viewCount;
        @AuraEnabled public Decimal revenueAmount;
        @AuraEnabled public String appliedTier;
        @AuraEnabled public Decimal appliedRate;
        @AuraEnabled public String rateDisplay;
        @AuraEnabled public Decimal royaltyAmount;
        @AuraEnabled public String lineStatus;
        @AuraEnabled public String errorDetails;
        @AuraEnabled public String recordUrl;
    }

    public class LicenceRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String licenceNumber;
        @AuraEnabled public String agreementRef;
        @AuraEnabled public String studioName;
        @AuraEnabled public String contentTitle;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
        @AuraEnabled public Integer daysUntilExpiry;
        @AuraEnabled public String licenceStatus;
        @AuraEnabled public String approvalStatus;
        @AuraEnabled public String recordUrl;
    }

    public class AlertRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String alertName;
        @AuraEnabled public Id licenceId;
        @AuraEnabled public String licenceNumber;
        @AuraEnabled public String alertType;
        @AuraEnabled public Datetime alertDate;
        @AuraEnabled public Integer daysToExpiry;
        @AuraEnabled public String status;
        @AuraEnabled public String message;
    }

    public class LicenceMonitoring {
        @AuraEnabled public Integer activeCount = 0;
        @AuraEnabled public Integer pendingApprovalCount = 0;
        @AuraEnabled public Integer expiringSoonCount = 0;
        @AuraEnabled public Integer expiredCount = 0;
        @AuraEnabled public List<LicenceRow> expiringLicences = new List<LicenceRow>();
        @AuraEnabled public List<LicenceRow> pendingLicences = new List<LicenceRow>();
        @AuraEnabled public List<AlertRow> recentAlerts = new List<AlertRow>();
    }

    @AuraEnabled(cacheable=true)
    public static FilterOptions getFilterOptions() {
        FilterOptions opts = new FilterOptions();
        opts.studios = new List<OptionItem>();
        opts.contents = new List<OptionItem>();
        opts.territories = new List<OptionItem>();
        opts.years = new List<OptionItem>();

        for (Studio__c s : [SELECT Id, Name FROM Studio__c WITH USER_MODE ORDER BY Name ASC LIMIT 500]) {
            opts.studios.add(new OptionItem(s.Name, s.Id));
        }
        for (OTT_Content__c c : [SELECT Id, Name FROM OTT_Content__c WITH USER_MODE ORDER BY Name ASC LIMIT 500]) {
            opts.contents.add(new OptionItem(c.Name, c.Id));
        }
        for (Territory__c t : [SELECT Id, Name FROM Territory__c WITH USER_MODE ORDER BY Name ASC LIMIT 500]) {
            opts.territories.add(new OptionItem(t.Name, t.Id));
        }

        Set<Integer> yearSet = new Set<Integer>{ Date.today().year() };
        if (Schema.sObjectType.Royalty_Statement__c.isAccessible() &&
            Schema.sObjectType.Royalty_Statement__c.fields.Period_Year__c.isAccessible()) {
            for (Royalty_Statement__c rsYr : [
                SELECT Period_Year__c
                FROM Royalty_Statement__c
                WHERE Period_Year__c != null
                ORDER BY Period_Year__c DESC
                LIMIT 200
            ]) {
                if (rsYr.Period_Year__c != null) {
                    yearSet.add(rsYr.Period_Year__c.intValue());
                }
            }
        }
        List<Integer> yearList = new List<Integer>(yearSet);
        yearList.sort();
        for (Integer i = yearList.size() - 1; i >= 0; i--) {
            String ys = String.valueOf(yearList[i]);
            opts.years.add(new OptionItem(ys, ys));
        }

        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = StreamPulseRoyaltyRateProvider.resolveConfiguration(
            'INR',
            null,
            Date.today()
        );
        opts.royaltyConfigAvailable = cfg.isConfigured;
        opts.royaltyConfigMessage = cfg.isConfigured ? 'Active metadata configuration loaded.' : cfg.missingReason;
        return opts;
    }

    @AuraEnabled(cacheable=true)
    public static DashboardData getDashboardData(
        Id studioId,
        Id contentId,
        Id territoryId,
        Integer periodYear,
        Integer periodMonth,
        String licenceStatus,
        String statementStatus,
        String searchTerm
    ) {
        DashboardData data = new DashboardData();
        data.kpis = new KpiSummary();
        data.totals = new TotalsSummary();
        data.statements = new List<StatementRow>();
        data.lines = new List<LineRow>();
        data.licenceMonitoring = new LicenceMonitoring();

        StreamPulseRoyaltyRateProvider.RateConfiguration cfg = StreamPulseRoyaltyRateProvider.resolveConfiguration(
            'INR',
            null,
            Date.today()
        );
        data.royaltyConfigAvailable = cfg.isConfigured;
        data.royaltyConfigMessage = cfg.isConfigured ? 'Configured via ' + cfg.configSource : cfg.missingReason;

        // Global entity counts (filtered safely in USER_MODE)
        data.kpis.totalStudios = [SELECT COUNT() FROM Studio__c WITH USER_MODE];
        data.kpis.totalContents = [SELECT COUNT() FROM OTT_Content__c WITH USER_MODE];

        // Query Royalty Statements with dynamic safe bind filters
        List<String> stmtWhere = new List<String>();
        if (studioId != null) {
            stmtWhere.add('Studio__c = :studioId');
        }
        if (periodYear != null) {
            stmtWhere.add('Period_Year__c = :periodYear');
        }
        if (periodMonth != null) {
            stmtWhere.add('Period_Month__c = :periodMonth');
        }
        if (String.isNotBlank(statementStatus)) {
            stmtWhere.add('Statement_Status__c = :statementStatus');
        }
        String stmtSoql =
            'SELECT Id, Name, Studio__c, Studio__r.Name, Period_Label__c, Period_Year__c, Period_Month__c, ' +
            'Total_Views__c, Total_Revenue__c, Total_Royalty_Amount__c, Currency_Code__c, ' +
            'Statement_Status__c, Payout_Status__c, Calculation_Method__c, Line_Count__c ' +
            'FROM Royalty_Statement__c ';
        if (!stmtWhere.isEmpty()) {
            stmtSoql += 'WHERE ' + String.join(stmtWhere, ' AND ') + ' ';
        }
        stmtSoql += 'WITH USER_MODE ORDER BY Period_Year__c DESC, Period_Month__c DESC, Name DESC LIMIT 500';

        // If contentId or territoryId filter is active, restrict statements to those containing matching lines
        Set<Id> lineMatchedStmtIds;
        if (contentId != null || territoryId != null) {
            lineMatchedStmtIds = new Set<Id>();
            List<String> subWhere = new List<String>();
            if (studioId != null) {
                subWhere.add('Studio__c = :studioId');
            }
            if (contentId != null) {
                subWhere.add('OTT_Content__c = :contentId');
            }
            if (territoryId != null) {
                subWhere.add('Territory__c = :territoryId');
            }
            if (periodYear != null) {
                subWhere.add('Period_Year__c = :periodYear');
            }
            if (periodMonth != null) {
                subWhere.add('Period_Month__c = :periodMonth');
            }
            String subSoql = 'SELECT Royalty_Statement__c FROM Royalty_Line__c WHERE ' +
                String.join(subWhere, ' AND ') + ' WITH USER_MODE LIMIT 2000';
            for (Royalty_Line__c rl : Database.query(subSoql)) {
                lineMatchedStmtIds.add(rl.Royalty_Statement__c);
            }
        }

        String searchLower = String.isNotBlank(searchTerm) ? searchTerm.trim().toLowerCase() : null;
        Set<Id> includedStmtIds = new Set<Id>();

        for (Royalty_Statement__c rs : Database.query(stmtSoql)) {
            if (lineMatchedStmtIds != null && !lineMatchedStmtIds.contains(rs.Id)) {
                continue;
            }
            String sName = rs.Studio__r != null ? rs.Studio__r.Name : '';
            if (searchLower != null) {
                Boolean matched = (rs.Name != null && rs.Name.toLowerCase().contains(searchLower)) ||
                    sName.toLowerCase().contains(searchLower) ||
                    (rs.Period_Label__c != null && rs.Period_Label__c.toLowerCase().contains(searchLower)) ||
                    (rs.Statement_Status__c != null && rs.Statement_Status__c.toLowerCase().contains(searchLower));
                if (!matched) {
                    continue;
                }
            }

            StatementRow row = new StatementRow();
            row.id = rs.Id;
            row.statementNumber = rs.Name;
            row.studioId = rs.Studio__c;
            row.studioName = sName;
            row.periodLabel = rs.Period_Label__c;
            row.periodYear = rs.Period_Year__c != null ? rs.Period_Year__c.intValue() : null;
            row.periodMonth = rs.Period_Month__c != null ? rs.Period_Month__c.intValue() : null;
            row.totalViews = rs.Total_Views__c != null ? rs.Total_Views__c : 0;
            row.totalRevenue = rs.Total_Revenue__c != null ? rs.Total_Revenue__c : 0;
            row.totalRoyaltyAmount = rs.Total_Royalty_Amount__c != null ? rs.Total_Royalty_Amount__c : 0;
            row.currencyCode = String.isNotBlank(rs.Currency_Code__c) ? rs.Currency_Code__c : 'INR';
            row.statementStatus = rs.Statement_Status__c;
            row.payoutStatus = rs.Payout_Status__c;
            row.calculationMethod = rs.Calculation_Method__c;
            row.lineCount = rs.Line_Count__c != null ? rs.Line_Count__c.intValue() : 0;
            row.recordUrl = '/' + rs.Id;
            row.statusBadgeClass = statusClass(rs.Statement_Status__c);
            data.statements.add(row);
            includedStmtIds.add(rs.Id);

            data.totals.totalViews += row.totalViews;
            data.totals.totalRevenue += row.totalRevenue;
            data.totals.totalRoyalties += row.totalRoyaltyAmount;
            data.kpis.totalViews += row.totalViews;
            data.kpis.totalRevenue += row.totalRevenue;

            if (rs.Statement_Status__c == 'Missing Config') {
                data.kpis.missingConfigStatements++;
            } else if (rs.Statement_Status__c == 'Calculated' || rs.Statement_Status__c == 'Approved' || rs.Statement_Status__c == 'Paid') {
                data.kpis.verifiedTotalRoyalties += row.totalRoyaltyAmount;
            }
            if (rs.Statement_Status__c == 'Draft' || rs.Statement_Status__c == 'Pending Review' || rs.Statement_Status__c == 'Missing Config') {
                data.kpis.pendingStatements++;
            }
        }
        data.totals.statementCount = data.statements.size();

        // Query Royalty Line details for matched statements
        if (!includedStmtIds.isEmpty()) {
            List<String> lineWhere = new List<String>{ 'Royalty_Statement__c IN :includedStmtIds' };
            if (contentId != null) {
                lineWhere.add('OTT_Content__c = :contentId');
            }
            if (territoryId != null) {
                lineWhere.add('Territory__c = :territoryId');
            }
            String lineSoql =
                'SELECT Id, Name, Royalty_Statement__c, Royalty_Statement__r.Name, Studio__r.Name, ' +
                'OTT_Content__r.Name, Territory__r.Name, Licence_Agreement__r.Name, ' +
                'Licence_Agreement__r.Agreement_Reference__c, View_Count__c, Revenue_Amount__c, ' +
                'Applied_Tier__c, Applied_Rate__c, Royalty_Amount__c, Calculation_Breakdown__c, Line_Status__c, Error_Details__c ' +
                'FROM Royalty_Line__c WHERE ' + String.join(lineWhere, ' AND ') + ' ' +
                'WITH USER_MODE ORDER BY Royalty_Statement__r.Name DESC, Name ASC LIMIT 500';
            for (Royalty_Line__c rl : Database.query(lineSoql)) {
                LineRow lr = new LineRow();
                lr.id = rl.Id;
                lr.lineNumber = rl.Name;
                lr.statementId = rl.Royalty_Statement__c;
                lr.statementNumber = rl.Royalty_Statement__r != null ? rl.Royalty_Statement__r.Name : '';
                lr.studioName = rl.Studio__r != null ? rl.Studio__r.Name : '';
                lr.contentTitle = rl.OTT_Content__r != null ? rl.OTT_Content__r.Name : '';
                lr.territoryName = rl.Territory__r != null ? rl.Territory__r.Name : '';
                lr.licenceNumber = rl.Licence_Agreement__r != null ? rl.Licence_Agreement__r.Name : '—';
                lr.licenceRef = rl.Licence_Agreement__r != null ? rl.Licence_Agreement__r.Agreement_Reference__c : 'Unlicensed';
                lr.viewCount = rl.View_Count__c != null ? rl.View_Count__c : 0;
                lr.revenueAmount = rl.Revenue_Amount__c != null ? rl.Revenue_Amount__c : 0;
                lr.appliedTier = rl.Applied_Tier__c;
                lr.appliedRate = rl.Applied_Rate__c;
                lr.rateDisplay = formatRateDisplay(rl);
                lr.royaltyAmount = rl.Royalty_Amount__c != null ? rl.Royalty_Amount__c : 0;
                lr.lineStatus = rl.Line_Status__c;
                lr.errorDetails = rl.Error_Details__c;
                lr.recordUrl = '/' + rl.Id;
                data.lines.add(lr);
            }
        }

        // Licence Monitoring summary
        List<String> licWhere = new List<String>();
        if (studioId != null) {
            licWhere.add('Studio__c = :studioId');
        }
        if (contentId != null) {
            licWhere.add('OTT_Content__c = :contentId');
        }
        if (String.isNotBlank(licenceStatus)) {
            licWhere.add('Licence_Status__c = :licenceStatus');
        }
        String licSoql =
            'SELECT Id, Name, Agreement_Reference__c, Studio__r.Name, OTT_Content__r.Name, ' +
            'Licence_Start_Date__c, Licence_End_Date__c, Days_Until_Expiry__c, ' +
            'Licence_Status__c, Approval_Status__c FROM Licence_Agreement__c ';
        if (!licWhere.isEmpty()) {
            licSoql += 'WHERE ' + String.join(licWhere, ' AND ') + ' ';
        }
        licSoql += 'WITH USER_MODE ORDER BY Licence_End_Date__c ASC LIMIT 200';

        for (Licence_Agreement__c lic : Database.query(licSoql)) {
            Integer daysLeft = lic.Days_Until_Expiry__c != null ? lic.Days_Until_Expiry__c.intValue() : null;
            if (lic.Licence_Status__c == 'Active' || lic.Licence_Status__c == 'Approved') {
                data.kpis.activeLicences++;
                data.licenceMonitoring.activeCount++;
            }
            if (lic.Approval_Status__c == 'Pending' || lic.Licence_Status__c == 'Pending Approval') {
                data.licenceMonitoring.pendingApprovalCount++;
                if (data.licenceMonitoring.pendingLicences.size() < 20) {
                    data.licenceMonitoring.pendingLicences.add(toLicenceRow(lic));
                }
            }
            if (
                lic.Licence_Status__c == 'Expiring Soon' ||
                (daysLeft != null && daysLeft >= 0 && daysLeft <= 30 && (lic.Licence_Status__c == 'Active' || lic.Licence_Status__c == 'Approved'))
            ) {
                data.kpis.expiringSoonLicences++;
                data.licenceMonitoring.expiringSoonCount++;
                if (data.licenceMonitoring.expiringLicences.size() < 20) {
                    data.licenceMonitoring.expiringLicences.add(toLicenceRow(lic));
                }
            }
            if (lic.Licence_Status__c == 'Expired') {
                data.licenceMonitoring.expiredCount++;
            }
        }

        for (Licence_Alert_Log__c al : [
            SELECT Id, Name, Licence_Agreement__c, Licence_Agreement__r.Name, Alert_Type__c,
                   Alert_Date__c, Days_To_Expiry_At_Alert__c, Status__c, Message__c
            FROM Licence_Alert_Log__c
            WITH USER_MODE
            ORDER BY Alert_Date__c DESC
            LIMIT 15
        ]) {
            AlertRow ar = new AlertRow();
            ar.id = al.Id;
            ar.alertName = al.Name;
            ar.licenceId = al.Licence_Agreement__c;
            ar.licenceNumber = al.Licence_Agreement__r != null ? al.Licence_Agreement__r.Name : '';
            ar.alertType = al.Alert_Type__c;
            ar.alertDate = al.Alert_Date__c;
            ar.daysToExpiry = al.Days_To_Expiry_At_Alert__c != null ? al.Days_To_Expiry_At_Alert__c.intValue() : null;
            ar.status = al.Status__c;
            ar.message = al.Message__c;
            data.licenceMonitoring.recentAlerts.add(ar);
        }

        return data;
    }

    private static LicenceRow toLicenceRow(Licence_Agreement__c lic) {
        LicenceRow r = new LicenceRow();
        r.id = lic.Id;
        r.licenceNumber = lic.Name;
        r.agreementRef = lic.Agreement_Reference__c;
        r.studioName = lic.Studio__r != null ? lic.Studio__r.Name : '';
        r.contentTitle = lic.OTT_Content__r != null ? lic.OTT_Content__r.Name : '';
        r.startDate = lic.Licence_Start_Date__c;
        r.endDate = lic.Licence_End_Date__c;
        r.daysUntilExpiry = lic.Days_Until_Expiry__c != null ? lic.Days_Until_Expiry__c.intValue() : null;
        r.licenceStatus = lic.Licence_Status__c;
        r.approvalStatus = lic.Approval_Status__c;
        r.recordUrl = '/' + lic.Id;
        return r;
    }

    private static String formatRateDisplay(Royalty_Line__c rl) {
        if (rl.Line_Status__c != 'Calculated') {
            return '—';
        }
        String breakdown = rl.Calculation_Breakdown__c != null ? rl.Calculation_Breakdown__c : '';
        if (breakdown.contains('(PER_VIEW)') && rl.View_Count__c != null && rl.View_Count__c > 0 && rl.Royalty_Amount__c != null) {
            Decimal perView = rl.Royalty_Amount__c.divide(rl.View_Count__c, 4, RoundingMode.HALF_UP);
            return '₹' + String.valueOf(perView) + ' / view';
        }
        if (breakdown.contains('(PERCENT_REVENUE)') && rl.Applied_Rate__c != null) {
            return String.valueOf(rl.Applied_Rate__c.setScale(2, RoundingMode.HALF_UP)) + '% of rev';
        }
        if (rl.Applied_Rate__c != null) {
            return String.valueOf(rl.Applied_Rate__c.setScale(4, RoundingMode.HALF_UP));
        }
        return '—';
    }

    private static String statusClass(String status) {
        if (status == 'Approved' || status == 'Paid' || status == 'Calculated') {
            return 'slds-theme_success';
        }
        if (status == 'Missing Config' || status == 'Pending Review') {
            return 'slds-theme_warning';
        }
        if (status == 'Disputed') {
            return 'slds-theme_error';
        }
        return 'slds-theme_info';
    }
}

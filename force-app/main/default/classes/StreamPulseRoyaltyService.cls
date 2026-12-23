/**
 * Domain service for StreamPulse monthly royalty calculations (Task 2.1).
 *
 * Isolates period calculation, licence eligibility matching, tiered royalty math
 * (supporting both Progressive and Flat Tier strategies once configured via
 * Custom Metadata), currency validation, and idempotent Statement/Line upsert.
 */
public with sharing class StreamPulseRoyaltyService {
    public static final String STATUS_CALCULATED = 'Calculated';
    public static final String STATUS_UNLICENSED = 'Unlicensed';
    public static final String STATUS_MISSING_CONFIG = 'Missing Config';
    public static final String STATUS_ZERO_VIEWS = 'Zero Views';
    public static final String STATUS_ERROR = 'Error';

    public class PeriodWindow {
        public Integer year;
        public Integer month;
        public Date startDate;
        public Date endDate;
        public String periodKey; // YYYY-MM

        public PeriodWindow(Integer year, Integer month) {
            if (year == null || year < 2000 || year > 2100) {
                throw new RoyaltyException('Invalid period year: ' + String.valueOf(year));
            }
            if (month == null || month < 1 || month > 12) {
                throw new RoyaltyException('Invalid period month: ' + String.valueOf(month));
            }
            this.year = year;
            this.month = month;
            this.startDate = Date.newInstance(year, month, 1);
            this.endDate = this.startDate.addMonths(1).addDays(-1);
            String mStr = month < 10 ? '0' + String.valueOf(month) : String.valueOf(month);
            this.periodKey = String.valueOf(year) + '-' + mStr;
        }
    }

    public class RoyaltyException extends Exception {}

    public class GroupAccumulator {
        public Id studioId;
        public Id contentId;
        public Id territoryId;
        public Long totalViews = 0L;
        public Decimal totalRevenue = 0;
        public Integer logCount = 0;

        public GroupAccumulator(Id studioId, Id contentId, Id territoryId) {
            this.studioId = studioId;
            this.contentId = contentId;
            this.territoryId = territoryId;
        }

        public void add(Long views, Decimal revenue) {
            this.totalViews += (views != null ? views : 0L);
            this.totalRevenue += (revenue != null ? revenue : 0);
            this.logCount++;
        }

        public String groupKey() {
            return String.valueOf(studioId) + '|' + String.valueOf(contentId) + '|' + String.valueOf(territoryId);
        }
    }

    public class CalculationResult {
        public Decimal royaltyAmount = 0.00;
        public Decimal effectiveRate;
        public String appliedTier;
        public String calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
        public String breakdown;
        public String lineStatus = STATUS_MISSING_CONFIG;
        public String errorDetails;
    }

    public class GenerationSummary {
        public Integer statementsUpserted = 0;
        public Integer linesUpserted = 0;
        public Integer calculatedLines = 0;
        public Integer unlicensedLines = 0;
        public Integer missingConfigLines = 0;
        public Integer zeroViewLines = 0;
        public Integer errorLines = 0;
        public List<String> diagnostics = new List<String>();
    }

    public static PeriodWindow getPreviousMonthWindow() {
        Date prev = Date.today().toStartOfMonth().addDays(-1);
        return new PeriodWindow(prev.year(), prev.month());
    }

    public static String formatPeriodKey(Date dt) {
        if (dt == null) {
            return null;
        }
        String mStr = dt.month() < 10 ? '0' + String.valueOf(dt.month()) : String.valueOf(dt.month());
        return String.valueOf(dt.year()) + '-' + mStr;
    }

    /**
     * Pure royalty tier calculator operating on COMPLETE monthly group totals.
     * Supports both Progressive and Flat Tier strategies explicitly defined in metadata.
     * Never silently substitutes 0% for missing configuration.
     */
    public static CalculationResult calculateRoyalty(
        Long totalViews,
        Decimal totalRevenue,
        StreamPulseRoyaltyRateProvider.RateConfiguration config
    ) {
        CalculationResult res = new CalculationResult();
        Long safeViews = totalViews != null ? totalViews : 0L;
        Decimal safeRevenue = (totalRevenue != null ? totalRevenue : 0).setScale(2, RoundingMode.HALF_UP);

        if (safeViews < 0) {
            res.lineStatus = STATUS_ERROR;
            res.errorDetails = 'Negative total views cannot be processed: ' + String.valueOf(safeViews);
            res.royaltyAmount = 0.00;
            return res;
        }

        if (config == null || !config.isConfigured || config.tiers == null || config.tiers.isEmpty()) {
            res.lineStatus = STATUS_MISSING_CONFIG;
            res.calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
            res.royaltyAmount = 0.00;
            res.appliedTier = 'Unconfigured';
            res.errorDetails = (config != null && String.isNotBlank(config.missingReason))
                ? config.missingReason.left(255)
                : 'No active royalty tier configuration available.';
            res.breakdown = 'Skipped calculation: ' + res.errorDetails;
            return res;
        }

        if (safeViews == 0) {
            res.lineStatus = STATUS_ZERO_VIEWS;
            res.calculationMethod = config.calculationMethod;
            res.royaltyAmount = 0.00;
            res.effectiveRate = 0;
            res.appliedTier = 'Zero Views';
            res.breakdown = '0 views in period; royalty amount = 0.00.';
            return res;
        }

        List<StreamPulseRoyaltyRateProvider.TierConfig> sortedTiers = new List<StreamPulseRoyaltyRateProvider.TierConfig>(config.tiers);
        sortedTiers.sort();
        String basis = String.isNotBlank(config.rateBasis) ? config.rateBasis : StreamPulseRoyaltyRateProvider.BASIS_PER_VIEW;

        if (config.calculationMethod == StreamPulseRoyaltyRateProvider.METHOD_PROGRESSIVE) {
            return calculateProgressive(safeViews, safeRevenue, sortedTiers, basis);
        } else if (config.calculationMethod == StreamPulseRoyaltyRateProvider.METHOD_FLAT_TIER) {
            return calculateFlatTier(safeViews, safeRevenue, sortedTiers, basis);
        }

        res.lineStatus = STATUS_MISSING_CONFIG;
        res.calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
        res.errorDetails = ('Unsupported calculation method: ' + String.valueOf(config.calculationMethod)).left(255);
        res.royaltyAmount = 0.00;
        return res;
    }

    private static CalculationResult calculateProgressive(
        Long totalViews,
        Decimal totalRevenue,
        List<StreamPulseRoyaltyRateProvider.TierConfig> tiers,
        String basis
    ) {
        CalculationResult res = new CalculationResult();
        res.calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_PROGRESSIVE;
        res.lineStatus = STATUS_CALCULATED;

        Decimal runningTotal = 0;
        Long cursor = 0L;
        List<String> tierLabels = new List<String>();
        List<String> breakdownLines = new List<String>();

        for (StreamPulseRoyaltyRateProvider.TierConfig tier : tiers) {
            if (cursor >= totalViews) {
                break;
            }
            Long sliceUpper = (tier.maxViews == null) ? totalViews : Math.min(totalViews, tier.maxViews);
            Long sliceViews = Math.max(0L, sliceUpper - cursor);
            if (sliceViews <= 0) {
                continue;
            }

            Decimal sliceRoyalty = 0;
            if (basis == StreamPulseRoyaltyRateProvider.BASIS_PERCENT_REVENUE) {
                if (tier.ratePercentOfRevenue == null) {
                    res.lineStatus = STATUS_MISSING_CONFIG;
                    res.royaltyAmount = 0.00;
                    res.errorDetails = ('Missing Rate_Percent__c on tier: ' + tier.tierName).left(255);
                    res.breakdown = res.errorDetails;
                    return res;
                }
                Decimal share = Decimal.valueOf(sliceViews).divide(Decimal.valueOf(totalViews), 10, RoundingMode.HALF_UP);
                Decimal sliceRevenue = totalRevenue * share;
                sliceRoyalty = (sliceRevenue * tier.ratePercentOfRevenue).divide(100, 6, RoundingMode.HALF_UP);
                breakdownLines.add(
                    tier.tierName + ': ' + sliceViews + ' views (' +
                    (share * 100).setScale(2, RoundingMode.HALF_UP) + '% rev) x ' +
                    tier.ratePercentOfRevenue + '% = ' + sliceRoyalty.setScale(4, RoundingMode.HALF_UP)
                );
            } else {
                if (tier.ratePerView == null) {
                    res.lineStatus = STATUS_MISSING_CONFIG;
                    res.royaltyAmount = 0.00;
                    res.errorDetails = ('Missing Rate_Per_View__c on tier: ' + tier.tierName).left(255);
                    res.breakdown = res.errorDetails;
                    return res;
                }
                sliceRoyalty = (Decimal.valueOf(sliceViews) * tier.ratePerView).setScale(6, RoundingMode.HALF_UP);
                breakdownLines.add(
                    tier.tierName + ': ' + sliceViews + ' views x ' +
                    tier.ratePerView + ' = ' + sliceRoyalty.setScale(4, RoundingMode.HALF_UP)
                );
            }

            runningTotal += sliceRoyalty;
            tierLabels.add(tier.tierName);
            cursor = sliceUpper;
        }

        if (cursor < totalViews) {
            res.lineStatus = STATUS_MISSING_CONFIG;
            res.royaltyAmount = 0.00;
            res.errorDetails = 'Tier brackets do not cover total views (' + totalViews + '; max covered=' + cursor + ').';
            res.breakdown = res.errorDetails;
            return res;
        }

        res.royaltyAmount = runningTotal.setScale(2, RoundingMode.HALF_UP);
        res.appliedTier = String.join(tierLabels, ' + ').left(80);
        if (basis == StreamPulseRoyaltyRateProvider.BASIS_PERCENT_REVENUE && totalRevenue > 0) {
            res.effectiveRate = (res.royaltyAmount.divide(totalRevenue, 6, RoundingMode.HALF_UP) * 100).setScale(4, RoundingMode.HALF_UP);
        } else if (totalViews > 0) {
            res.effectiveRate = (res.royaltyAmount.divide(Decimal.valueOf(totalViews), 6, RoundingMode.HALF_UP) * 100).setScale(4, RoundingMode.HALF_UP);
        }
        res.breakdown = 'Progressive (' + basis + ') | Total Views: ' + totalViews + '\n' +
            String.join(breakdownLines, '\n') + '\nRounded Total: ' + res.royaltyAmount;
        return res;
    }

    private static CalculationResult calculateFlatTier(
        Long totalViews,
        Decimal totalRevenue,
        List<StreamPulseRoyaltyRateProvider.TierConfig> tiers,
        String basis
    ) {
        CalculationResult res = new CalculationResult();
        res.calculationMethod = StreamPulseRoyaltyRateProvider.METHOD_FLAT_TIER;

        StreamPulseRoyaltyRateProvider.TierConfig matched;
        for (StreamPulseRoyaltyRateProvider.TierConfig tier : tiers) {
            Boolean aboveMin = totalViews >= tier.minViews;
            Boolean belowMax = (tier.maxViews == null || totalViews <= tier.maxViews);
            if (aboveMin && belowMax) {
                matched = tier;
                break;
            }
        }
        if (matched == null) {
            res.lineStatus = STATUS_MISSING_CONFIG;
            res.royaltyAmount = 0.00;
            res.errorDetails = 'No flat tier bracket covers total views: ' + totalViews;
            res.breakdown = res.errorDetails;
            return res;
        }

        res.lineStatus = STATUS_CALCULATED;
        res.appliedTier = matched.tierName.left(80);
        if (basis == StreamPulseRoyaltyRateProvider.BASIS_PERCENT_REVENUE) {
            if (matched.ratePercentOfRevenue == null) {
                res.lineStatus = STATUS_MISSING_CONFIG;
                res.royaltyAmount = 0.00;
                res.errorDetails = ('Missing Rate_Percent__c on flat tier: ' + matched.tierName).left(255);
                return res;
            }
            res.royaltyAmount = (totalRevenue * matched.ratePercentOfRevenue).divide(100, 2, RoundingMode.HALF_UP);
            res.effectiveRate = matched.ratePercentOfRevenue.setScale(4, RoundingMode.HALF_UP);
            res.breakdown = 'Flat Tier (' + basis + ') | ' + matched.tierName + ': ' + totalRevenue + ' x ' +
                matched.ratePercentOfRevenue + '% = ' + res.royaltyAmount;
        } else {
            if (matched.ratePerView == null) {
                res.lineStatus = STATUS_MISSING_CONFIG;
                res.royaltyAmount = 0.00;
                res.errorDetails = ('Missing Rate_Per_View__c on flat tier: ' + matched.tierName).left(255);
                return res;
            }
            res.royaltyAmount = (Decimal.valueOf(totalViews) * matched.ratePerView).setScale(2, RoundingMode.HALF_UP);
            res.effectiveRate = (matched.ratePerView * 100).setScale(4, RoundingMode.HALF_UP);
            res.breakdown = 'Flat Tier (' + basis + ') | ' + matched.tierName + ': ' + totalViews + ' views x ' +
                matched.ratePerView + ' = ' + res.royaltyAmount;
        }
        return res;
    }

    /**
     * Determines whether a Licence Agreement is eligible for a given royalty period.
     * Excludes Draft, Pending Approval, Rejected, Suspended, Terminated, unapproved records,
     * and Expired licences whose Licence_End_Date__c ended before periodStart.
     */
    public static Boolean isLicenceEligibleForPeriod(Licence_Agreement__c lic, Date periodStart, Date periodEnd) {
        if (lic == null || lic.Licence_Start_Date__c == null || lic.Licence_End_Date__c == null) {
            return false;
        }
        if (lic.Approval_Status__c != 'Approved') {
            return false;
        }
        Boolean statusEligible = (
            lic.Licence_Status__c == 'Approved' ||
            lic.Licence_Status__c == 'Active' ||
            lic.Licence_Status__c == 'Expiring Soon' ||
            (lic.Licence_Status__c == 'Expired' && lic.Licence_End_Date__c >= periodStart)
        );
        if (!statusEligible) {
            return false;
        }
        return (lic.Licence_Start_Date__c <= periodEnd && lic.Licence_End_Date__c >= periodStart);
    }

    /**
     * Bulk-loads eligible licences (with active Licence_Territory__c children) mapped by
     * `studioId|contentId|territoryId` for O(1) lookup without SOQL in loops.
     */
    public static Map<String, Licence_Agreement__c> loadEligibleLicenceIndex(
        Set<Id> contentIds,
        Date periodStart,
        Date periodEnd
    ) {
        Map<String, Licence_Agreement__c> index = new Map<String, Licence_Agreement__c>();
        if (contentIds == null || contentIds.isEmpty()) {
            return index;
        }
        List<Licence_Agreement__c> licences = [
            SELECT Id, Studio__c, OTT_Content__c, Primary_Territory__c, Licence_Start_Date__c,
                   Licence_End_Date__c, Licence_Status__c, Approval_Status__c, Currency_Code__c,
                   (SELECT Territory__c, Effective_From__c, Effective_To__c, Active__c
                    FROM Licence_Territories__r
                    WHERE Active__c = true)
            FROM Licence_Agreement__c
            WHERE OTT_Content__c IN :contentIds
              AND Approval_Status__c = 'Approved'
              AND Licence_Start_Date__c <= :periodEnd
              AND Licence_End_Date__c >= :periodStart
            ORDER BY Licence_End_Date__c DESC, CreatedDate DESC
        ];

        for (Licence_Agreement__c lic : licences) {
            if (!isLicenceEligibleForPeriod(lic, periodStart, periodEnd)) {
                continue;
            }
            if (lic.Primary_Territory__c != null) {
                String pKey = String.valueOf(lic.Studio__c) + '|' + String.valueOf(lic.OTT_Content__c) + '|' + String.valueOf(lic.Primary_Territory__c);
                if (!index.containsKey(pKey)) {
                    index.put(pKey, lic);
                }
            }
            if (lic.Licence_Territories__r != null) {
                for (Licence_Territory__c lt : lic.Licence_Territories__r) {
                    if (lt.Effective_From__c != null && lt.Effective_From__c > periodEnd) {
                        continue;
                    }
                    if (lt.Effective_To__c != null && lt.Effective_To__c < periodStart) {
                        continue;
                    }
                    String tKey = String.valueOf(lic.Studio__c) + '|' + String.valueOf(lic.OTT_Content__c) + '|' + String.valueOf(lt.Territory__c);
                    if (!index.containsKey(tKey)) {
                        index.put(tKey, lic);
                    }
                }
            }
        }
        return index;
    }

    /**
     * Generates/updates Royalty Statement headers and Royalty Line items idempotently
     * using complete monthly group totals (never per-chunk partials).
     */
    public static GenerationSummary generateStatementsAndLines(
        PeriodWindow period,
        Map<String, GroupAccumulator> groupTotals,
        Map<String, Licence_Agreement__c> licenceIndex,
        Id batchJobId
    ) {
        GenerationSummary summary = new GenerationSummary();
        if (groupTotals == null || groupTotals.isEmpty()) {
            summary.diagnostics.add('No valid view-log groups found for period ' + period.periodKey + '.');
            return summary;
        }

        Set<Id> studioIds = new Set<Id>();
        Set<Id> territoryIds = new Set<Id>();
        for (GroupAccumulator ga : groupTotals.values()) {
            if (ga.studioId != null) {
                studioIds.add(ga.studioId);
            }
            if (ga.territoryId != null) {
                territoryIds.add(ga.territoryId);
            }
        }

        Map<Id, Studio__c> studioMap = new Map<Id, Studio__c>([
            SELECT Id, Payout_Currency__c
            FROM Studio__c
            WHERE Id IN :studioIds
        ]);
        Map<Id, Territory__c> territoryMap = new Map<Id, Territory__c>([
            SELECT Id, Territory_Code__c, Currency_Code__c
            FROM Territory__c
            WHERE Id IN :territoryIds
        ]);

        // Pre-compute line results per studio so Statement status reflects line outcomes accurately
        Map<String, Royalty_Statement__c> statementsByKey = new Map<String, Royalty_Statement__c>();
        Map<String, Set<String>> methodsByStmtKey = new Map<String, Set<String>>();
        Map<String, Boolean> stmtHasMissingConfig = new Map<String, Boolean>();
        Map<String, Boolean> stmtHasUnlicensed = new Map<String, Boolean>();
        Map<String, Boolean> stmtHasError = new Map<String, Boolean>();
        List<Royalty_Line__c> linesToUpsert = new List<Royalty_Line__c>();
        Map<String, String> lineToStmtKey = new Map<String, String>();
        Map<String, StreamPulseRoyaltyRateProvider.RateConfiguration> configCache = new Map<String, StreamPulseRoyaltyRateProvider.RateConfiguration>();

        Datetime nowDt = System.now();
        String batchIdStr = batchJobId != null ? String.valueOf(batchJobId) : null;

        for (GroupAccumulator ga : groupTotals.values()) {
            Studio__c studio = studioMap.get(ga.studioId);
            Territory__c terr = territoryMap.get(ga.territoryId);
            Licence_Agreement__c lic = licenceIndex != null ? licenceIndex.get(ga.groupKey()) : null;

            String studioCurr = (studio != null && String.isNotBlank(studio.Payout_Currency__c)) ? studio.Payout_Currency__c : null;
            String licCurr = (lic != null && String.isNotBlank(lic.Currency_Code__c)) ? lic.Currency_Code__c : null;
            String effectiveCurr = String.isNotBlank(licCurr) ? licCurr : (String.isNotBlank(studioCurr) ? studioCurr : 'INR');
            String terrCode = terr != null ? terr.Territory_Code__c : null;

            String stmtKey = String.valueOf(ga.studioId) + '_' + period.periodKey;
            if (!statementsByKey.containsKey(stmtKey)) {
                statementsByKey.put(stmtKey, new Royalty_Statement__c(
                    Statement_Key__c = stmtKey,
                    Studio__c = ga.studioId,
                    Period_Year__c = period.year,
                    Period_Month__c = period.month,
                    Period_Label__c = period.periodKey,
                    Period_Start_Date__c = period.startDate,
                    Period_End_Date__c = period.endDate,
                    Currency_Code__c = effectiveCurr,
                    Statement_Status__c = 'Calculated',
                    Payout_Status__c = 'Unpaid',
                    Calculation_Method__c = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED,
                    Generated_Date__c = nowDt,
                    Last_Calculated_Batch_Id__c = batchIdStr
                ));
                methodsByStmtKey.put(stmtKey, new Set<String>());
                stmtHasMissingConfig.put(stmtKey, false);
                stmtHasUnlicensed.put(stmtKey, false);
                stmtHasError.put(stmtKey, false);
            }

            String licKeyPart = lic != null ? String.valueOf(lic.Id) : 'UNLICENSED';
            String lineKey = (String.valueOf(ga.studioId) + '_' + String.valueOf(ga.contentId) + '_' +
                              String.valueOf(ga.territoryId) + '_' + licKeyPart + '_' + period.periodKey).left(150);

            Royalty_Line__c line = new Royalty_Line__c(
                Line_Key__c = lineKey,
                Studio__c = ga.studioId,
                OTT_Content__c = ga.contentId,
                Territory__c = ga.territoryId,
                Licence_Agreement__c = lic != null ? lic.Id : null,
                Period_Year__c = period.year,
                Period_Month__c = period.month,
                View_Count__c = ga.totalViews,
                Revenue_Amount__c = ga.totalRevenue.setScale(2, RoundingMode.HALF_UP)
            );

            // Guard against mixing currencies without a conversion rule
            if (String.isNotBlank(studioCurr) && String.isNotBlank(licCurr) && !studioCurr.equalsIgnoreCase(licCurr)) {
                line.Royalty_Amount__c = 0.00;
                line.Line_Status__c = STATUS_ERROR;
                line.Calculation_Method__c = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
                line.Error_Details__c = ('Currency mismatch: Studio=' + studioCurr + ', Licence=' + licCurr + '. No conversion rule defined.').left(255);
                line.Calculation_Breakdown__c = line.Error_Details__c;
                summary.errorLines++;
                stmtHasError.put(stmtKey, true);
            } else if (lic == null) {
                line.Royalty_Amount__c = 0.00;
                line.Line_Status__c = STATUS_UNLICENSED;
                line.Calculation_Method__c = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
                line.Applied_Tier__c = 'Unlicensed';
                line.Error_Details__c = 'No approved active licence found covering this title, territory, and period.';
                line.Calculation_Breakdown__c = line.Error_Details__c;
                summary.unlicensedLines++;
                stmtHasUnlicensed.put(stmtKey, true);
            } else {
                String cacheKey = effectiveCurr + '|' + (terrCode != null ? terrCode : '');
                if (!configCache.containsKey(cacheKey)) {
                    configCache.put(cacheKey, StreamPulseRoyaltyRateProvider.resolveConfiguration(effectiveCurr, terrCode, period.endDate));
                }
                StreamPulseRoyaltyRateProvider.RateConfiguration cfg = configCache.get(cacheKey);
                if (cfg.isConfigured && String.isNotBlank(cfg.currencyCode) && !cfg.currencyCode.equalsIgnoreCase(effectiveCurr)) {
                    line.Royalty_Amount__c = 0.00;
                    line.Line_Status__c = STATUS_ERROR;
                    line.Calculation_Method__c = StreamPulseRoyaltyRateProvider.METHOD_UNCONFIGURED;
                    line.Error_Details__c = ('Currency mismatch: Period=' + effectiveCurr + ', RateConfig=' + cfg.currencyCode + '.').left(255);
                    summary.errorLines++;
                    stmtHasError.put(stmtKey, true);
                } else {
                    CalculationResult calc = calculateRoyalty(ga.totalViews, ga.totalRevenue, cfg);
                    line.Royalty_Amount__c = calc.royaltyAmount;
                    line.Applied_Rate__c = calc.effectiveRate;
                    line.Applied_Tier__c = calc.appliedTier;
                    line.Calculation_Method__c = calc.calculationMethod;
                    line.Calculation_Breakdown__c = calc.breakdown;
                    line.Line_Status__c = calc.lineStatus;
                    line.Error_Details__c = calc.errorDetails;
                    methodsByStmtKey.get(stmtKey).add(calc.calculationMethod);

                    if (calc.lineStatus == STATUS_CALCULATED) {
                        summary.calculatedLines++;
                    } else if (calc.lineStatus == STATUS_MISSING_CONFIG) {
                        summary.missingConfigLines++;
                        stmtHasMissingConfig.put(stmtKey, true);
                    } else if (calc.lineStatus == STATUS_ZERO_VIEWS) {
                        summary.zeroViewLines++;
                    } else {
                        summary.errorLines++;
                        stmtHasError.put(stmtKey, true);
                    }
                }
            }

            linesToUpsert.add(line);
            lineToStmtKey.put(lineKey, stmtKey);
        }

        // Finalize statement status & method before bulk upsert
        for (String stmtKey : statementsByKey.keySet()) {
            Royalty_Statement__c stmt = statementsByKey.get(stmtKey);
            Set<String> methods = methodsByStmtKey.get(stmtKey);
            if (methods.size() == 1) {
                stmt.Calculation_Method__c = new List<String>(methods)[0];
            }
            if (stmtHasMissingConfig.get(stmtKey) == true) {
                stmt.Statement_Status__c = 'Missing Config';
                stmt.Notes__c = 'One or more royalty lines are missing Royalty_Tier__mdt configuration.';
            } else if (stmtHasError.get(stmtKey) == true || stmtHasUnlicensed.get(stmtKey) == true) {
                stmt.Statement_Status__c = 'Pending Review';
                List<String> reasons = new List<String>();
                if (stmtHasUnlicensed.get(stmtKey) == true) {
                    reasons.add('unlicensed line(s)');
                }
                if (stmtHasError.get(stmtKey) == true) {
                    reasons.add('error line(s)');
                }
                stmt.Notes__c = 'Statement requires review before approval due to ' + String.join(reasons, ' and ') + '.';
            } else {
                stmt.Notes__c = 'All royalty lines calculated cleanly.';
            }
        }

        List<Royalty_Statement__c> stmtList = statementsByKey.values();
        upsert stmtList Statement_Key__c;
        summary.statementsUpserted = stmtList.size();

        Map<String, Id> stmtIdByKey = new Map<String, Id>();
        for (Royalty_Statement__c stmt : stmtList) {
            stmtIdByKey.put(stmt.Statement_Key__c, stmt.Id);
        }

        for (Royalty_Line__c line : linesToUpsert) {
            line.Royalty_Statement__c = stmtIdByKey.get(lineToStmtKey.get(line.Line_Key__c));
        }

        upsert linesToUpsert Line_Key__c;
        summary.linesUpserted = linesToUpsert.size();
        return summary;
    }
}

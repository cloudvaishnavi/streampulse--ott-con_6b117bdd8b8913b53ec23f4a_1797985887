/**
 * Metadata-driven royalty tier rate provider contract for StreamPulse (Task 2.1).
 *
 * Dynamically checks for Task 1.3 Custom Metadata Type `Royalty_Tier__mdt` so this
 * class compiles cleanly without colliding with separately assigned Task 1.3 work.
 * NEVER hardcodes financial rates or assumes Progressive vs Flat Tier methodology.
 */
public with sharing class StreamPulseRoyaltyRateProvider {
    public static final String DEFAULT_MDT_TYPE = 'Royalty_Tier__mdt';
    public static final String METHOD_PROGRESSIVE = 'Progressive';
    public static final String METHOD_FLAT_TIER = 'Flat Tier';
    public static final String METHOD_UNCONFIGURED = 'Unconfigured';
    public static final String BASIS_PER_VIEW = 'PER_VIEW';
    public static final String BASIS_PERCENT_REVENUE = 'PERCENT_REVENUE';

    /**
     * Injectable provider seam for isolated unit testing with synthetic fixtures.
     * Production execution always uses CustomMetadataRateProvider.
     */
    @TestVisible
    private static IRateProvider testOverrideProvider;

    public interface IRateProvider {
        RateConfiguration getConfiguration(String currencyCode, String territoryCode, Date periodDate);
    }

    public class TierConfig implements Comparable {
        public String tierName;
        public Long minViews;
        public Long maxViews; // null means unbounded upper bracket
        public Decimal ratePerView;
        public Decimal ratePercentOfRevenue;
        public String currencyCode;
        public String territoryCode;
        public String calculationMethod;
        public String rateBasis;
        public Integer sequenceOrder;

        public TierConfig(
            String tierName,
            Long minViews,
            Long maxViews,
            Decimal ratePerView,
            Decimal ratePercentOfRevenue,
            String currencyCode,
            String territoryCode,
            String calculationMethod,
            String rateBasis,
            Integer sequenceOrder
        ) {
            this.tierName = tierName;
            this.minViews = minViews != null ? minViews : 0;
            this.maxViews = maxViews;
            this.ratePerView = ratePerView;
            this.ratePercentOfRevenue = ratePercentOfRevenue;
            this.currencyCode = currencyCode;
            this.territoryCode = territoryCode;
            this.calculationMethod = calculationMethod;
            this.rateBasis = rateBasis;
            this.sequenceOrder = sequenceOrder != null ? sequenceOrder : 0;
        }

        public Integer compareTo(Object otherObj) {
            TierConfig other = (TierConfig) otherObj;
            if (this.sequenceOrder != other.sequenceOrder) {
                return this.sequenceOrder < other.sequenceOrder ? -1 : 1;
            }
            if (this.minViews != other.minViews) {
                return this.minViews < other.minViews ? -1 : 1;
            }
            if (this.maxViews == null && other.maxViews != null) {
                return 1;
            }
            if (this.maxViews != null && other.maxViews == null) {
                return -1;
            }
            if (this.maxViews != other.maxViews) {
                return this.maxViews < other.maxViews ? -1 : 1;
            }
            return 0;
        }
    }

    public class RateConfiguration {
        public List<TierConfig> tiers;
        public String calculationMethod;
        public String rateBasis;
        public String currencyCode;
        public Boolean isConfigured;
        public String configSource;
        public String missingReason;

        public RateConfiguration() {
            this.tiers = new List<TierConfig>();
            this.calculationMethod = METHOD_UNCONFIGURED;
            this.rateBasis = BASIS_PER_VIEW;
            this.isConfigured = false;
        }
    }

    public static RateConfiguration missingConfig(String currencyCode, String reason) {
        RateConfiguration cfg = new RateConfiguration();
        cfg.currencyCode = currencyCode;
        cfg.isConfigured = false;
        cfg.calculationMethod = METHOD_UNCONFIGURED;
        cfg.configSource = DEFAULT_MDT_TYPE;
        cfg.missingReason = reason;
        return cfg;
    }

    public static RateConfiguration resolveConfiguration(String currencyCode, String territoryCode, Date periodDate) {
        IRateProvider provider = (Test.isRunningTest() && testOverrideProvider != null)
            ? testOverrideProvider
            : new CustomMetadataRateProvider();
        return provider.getConfiguration(currencyCode, territoryCode, periodDate);
    }

    /**
     * Production provider that reads Task 1.3 `Royalty_Tier__mdt` dynamically if deployed.
     * Gracefully reports Missing Config if the Custom Metadata Type or active tier records
     * are not yet present.
     */
    public class CustomMetadataRateProvider implements IRateProvider {
        public RateConfiguration getConfiguration(String currencyCode, String territoryCode, Date periodDate) {
            Schema.SObjectType mdtType = Schema.getGlobalDescribe().get(DEFAULT_MDT_TYPE);
            if (mdtType == null) {
                return missingConfig(
                    currencyCode,
                    'Task 1.3 Custom Metadata Type ' + DEFAULT_MDT_TYPE + ' is not deployed in this org.'
                );
            }

            Map<String, Schema.SObjectField> fieldMap = mdtType.getDescribe().fields.getMap();
            List<String> selectFields = validateAndBuildSelectFields(fieldMap.keySet());
            if (selectFields == null) {
                return missingConfig(
                    currencyCode,
                    DEFAULT_MDT_TYPE + ' is missing one or more required contract fields (Min_Views__c, Max_Views__c, Calculation_Method__c, Active__c).'
                );
            }
            List<SObject> rows = Database.query(
                'SELECT ' + String.join(selectFields, ', ') + ' FROM ' + DEFAULT_MDT_TYPE + ' WHERE Active__c = true'
            );
            return buildConfigFromRows(toRowMaps(rows, selectFields), currencyCode, territoryCode, periodDate);
        }

        @TestVisible
        private List<String> validateAndBuildSelectFields(Set<String> fieldNamesLower) {
            if (fieldNamesLower == null) {
                return null;
            }
            for (String req : new List<String>{ 'Min_Views__c', 'Max_Views__c', 'Calculation_Method__c', 'Active__c' }) {
                if (!fieldNamesLower.contains(req.toLowerCase())) {
                    return null;
                }
            }
            List<String> selectFields = new List<String>{
                'MasterLabel', 'Min_Views__c', 'Max_Views__c', 'Calculation_Method__c', 'Active__c'
            };
            for (String opt : new List<String>{
                'Rate_Per_View__c', 'Rate_Percent__c', 'Rate_Basis__c', 'Currency_Code__c',
                'Territory_Code__c', 'Sequence_Order__c', 'Effective_From__c', 'Effective_To__c'
            }) {
                if (fieldNamesLower.contains(opt.toLowerCase())) {
                    selectFields.add(opt);
                }
            }
            return selectFields;
        }

        @TestVisible
        private List<Map<String, Object>> toRowMaps(List<SObject> rows, List<String> selectFields) {
            List<Map<String, Object>> normalizedRows = new List<Map<String, Object>>();
            if (rows == null) {
                return normalizedRows;
            }
            for (SObject row : rows) {
                Map<String, Object> rowMap = new Map<String, Object>();
                for (String sf : selectFields) {
                    rowMap.put(sf, row.get(sf));
                }
                normalizedRows.add(rowMap);
            }
            return normalizedRows;
        }

        @TestVisible
        private RateConfiguration buildConfigFromRows(
            List<Map<String, Object>> rows,
            String currencyCode,
            String territoryCode,
            Date periodDate
        ) {
            if (rows == null || rows.isEmpty()) {
                return missingConfig(
                    currencyCode,
                    'No active records found in ' + DEFAULT_MDT_TYPE + '.'
                );
            }

            List<TierConfig> exactTerritory = new List<TierConfig>();
            List<TierConfig> globalFallback = new List<TierConfig>();

            for (Map<String, Object> row : rows) {
                if (!isEffective(row, periodDate)) {
                    continue;
                }
                String rowCurr = getStringVal(row, 'Currency_Code__c');
                if (String.isNotBlank(currencyCode) && String.isNotBlank(rowCurr) && !rowCurr.equalsIgnoreCase(currencyCode)) {
                    continue;
                }

                Decimal minDec = getDecimalVal(row, 'Min_Views__c');
                Decimal maxDec = getDecimalVal(row, 'Max_Views__c');
                Decimal seqDec = getDecimalVal(row, 'Sequence_Order__c');
                String rowTerr = getStringVal(row, 'Territory_Code__c');
                String basis = getStringVal(row, 'Rate_Basis__c');

                TierConfig tc = new TierConfig(
                    getStringVal(row, 'MasterLabel'),
                    minDec != null ? minDec.longValue() : 0L,
                    maxDec != null ? maxDec.longValue() : null,
                    getDecimalVal(row, 'Rate_Per_View__c'),
                    getDecimalVal(row, 'Rate_Percent__c'),
                    String.isNotBlank(rowCurr) ? rowCurr : currencyCode,
                    rowTerr,
                    getStringVal(row, 'Calculation_Method__c'),
                    String.isNotBlank(basis) ? basis : BASIS_PER_VIEW,
                    seqDec != null ? seqDec.intValue() : 0
                );

                if (String.isNotBlank(territoryCode) && String.isNotBlank(rowTerr) && rowTerr.equalsIgnoreCase(territoryCode)) {
                    exactTerritory.add(tc);
                } else if (String.isBlank(rowTerr) || rowTerr.equalsIgnoreCase('ALL') || rowTerr.equalsIgnoreCase('GLOBAL')) {
                    globalFallback.add(tc);
                }
            }

            List<TierConfig> selected = !exactTerritory.isEmpty() ? exactTerritory : globalFallback;
            if (selected.isEmpty()) {
                return missingConfig(
                    currencyCode,
                    'No active ' + DEFAULT_MDT_TYPE + ' tiers match currency=' + currencyCode + ', territory=' + territoryCode + '.'
                );
            }

            selected.sort();
            String method = selected[0].calculationMethod;
            if (method != METHOD_PROGRESSIVE && method != METHOD_FLAT_TIER) {
                return missingConfig(
                    currencyCode,
                    'Invalid or unconfigured Calculation_Method__c in ' + DEFAULT_MDT_TYPE + ': ' + String.valueOf(method)
                );
            }

            // Validate tier integrity: no negative rates, no inverted bounds, no overlaps, no mixed methods
            for (Integer i = 0; i < selected.size(); i++) {
                TierConfig cur = selected[i];
                if (cur.calculationMethod != method) {
                    return missingConfig(currencyCode, 'Mixed Calculation_Method__c values detected in ' + DEFAULT_MDT_TYPE + '.');
                }
                if (cur.maxViews != null && cur.maxViews < cur.minViews) {
                    return missingConfig(currencyCode, 'Inverted tier bounds on ' + cur.tierName + ' (Max < Min).');
                }
                if (cur.ratePerView != null && cur.ratePerView < 0) {
                    return missingConfig(currencyCode, 'Negative Rate_Per_View__c on tier ' + cur.tierName + '.');
                }
                if (cur.ratePercentOfRevenue != null && cur.ratePercentOfRevenue < 0) {
                    return missingConfig(currencyCode, 'Negative Rate_Percent__c on tier ' + cur.tierName + '.');
                }
                if (i > 0) {
                    TierConfig prev = selected[i - 1];
                    if (prev.maxViews == null) {
                        return missingConfig(currencyCode, 'Overlapping tier after unbounded bracket: ' + prev.tierName + ' / ' + cur.tierName);
                    }
                    if (cur.minViews <= prev.maxViews) {
                        return missingConfig(currencyCode, 'Overlapping tier brackets detected: ' + prev.tierName + ' / ' + cur.tierName);
                    }
                }
            }

            RateConfiguration cfg = new RateConfiguration();
            cfg.tiers = selected;
            cfg.calculationMethod = method;
            cfg.rateBasis = String.isNotBlank(selected[0].rateBasis) ? selected[0].rateBasis : BASIS_PER_VIEW;
            cfg.currencyCode = String.isNotBlank(selected[0].currencyCode) ? selected[0].currencyCode : currencyCode;
            cfg.isConfigured = true;
            cfg.configSource = DEFAULT_MDT_TYPE;
            return cfg;
        }

        private Boolean isEffective(Map<String, Object> row, Date periodDate) {
            if (periodDate == null) {
                return true;
            }
            Date effFrom = getDateVal(row, 'Effective_From__c');
            Date effTo = getDateVal(row, 'Effective_To__c');
            if (effFrom != null && periodDate < effFrom) {
                return false;
            }
            if (effTo != null && periodDate > effTo) {
                return false;
            }
            return true;
        }

        private String getStringVal(Map<String, Object> row, String name) {
            Object v = row.get(name);
            return v != null ? String.valueOf(v) : null;
        }

        private Decimal getDecimalVal(Map<String, Object> row, String name) {
            Object v = row.get(name);
            return v != null ? (Decimal) v : null;
        }

        private Date getDateVal(Map<String, Object> row, String name) {
            Object v = row.get(name);
            return v != null ? (Date) v : null;
        }
    }
}

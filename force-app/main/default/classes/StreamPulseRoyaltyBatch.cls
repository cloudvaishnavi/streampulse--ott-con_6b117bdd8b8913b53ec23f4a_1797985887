/**
 * Governor-safe monthly Batch Apex royalty processor for StreamPulse (Task 2.1).
 *
 * Designed to process 10,000+ daily View_Log__c records accurately:
 *  - start(): selective QueryLocator scoped to the target monthly date range.
 *  - execute(): accumulates complete monthly totals per (Studio, Content, Territory)
 *    group inside Stateful memory and updates per-log status in bulk. NEVER calculates
 *    partial tier royalties per arbitrary batch chunk.
 *  - finish(): executes tier calculation ONCE against complete monthly group totals
 *    and idempotently upserts Royalty_Statement__c and Royalty_Line__c records.
 */
public with sharing class StreamPulseRoyaltyBatch implements Database.Batchable<SObject>, Database.Stateful {
    public final StreamPulseRoyaltyService.PeriodWindow period;
    public Map<String, StreamPulseRoyaltyService.GroupAccumulator> groupTotals = new Map<String, StreamPulseRoyaltyService.GroupAccumulator>();
    public Set<Id> seenContentIds = new Set<Id>();

    // Execution metrics & governor tracking
    public Id batchJobId;
    public Integer totalLogsScanned = 0;
    public Integer totalValidLogs = 0;
    public Integer totalInvalidLogs = 0;
    public Integer totalUnlicensedLogs = 0;
    public Integer totalMissingConfigLogs = 0;
    public Integer executeChunkCount = 0;
    public Integer maxSoqlUsedInChunk = 0;
    public Integer maxDmlUsedInChunk = 0;
    public Integer maxHeapUsedInChunk = 0;
    public StreamPulseRoyaltyService.GenerationSummary generationSummary;
    public List<String> runtimeErrors = new List<String>();

    public StreamPulseRoyaltyBatch() {
        this.period = StreamPulseRoyaltyService.getPreviousMonthWindow();
    }

    public StreamPulseRoyaltyBatch(Integer year, Integer month) {
        this.period = new StreamPulseRoyaltyService.PeriodWindow(year, month);
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        this.batchJobId = bc != null ? bc.getJobId() : null;
        Date startDt = this.period.startDate;
        Date endDt = this.period.endDate;
        return Database.getQueryLocator([
            SELECT Id, OTT_Content__c, OTT_Content__r.Studio__c, Territory__c, Territory__r.Territory_Code__c,
                   Studio__c, Licence_Agreement__c, View_Date__c, View_Count__c, Revenue_Amount__c,
                   Processing_Status__c, Period_Key__c
            FROM View_Log__c
            WHERE View_Date__c >= :startDt
              AND View_Date__c <= :endDt
            ORDER BY View_Date__c ASC
        ]);
    }

    public void execute(Database.BatchableContext bc, List<View_Log__c> scope) {
        if (scope == null || scope.isEmpty()) {
            return;
        }
        this.executeChunkCount++;
        String jobIdStr = bc != null && bc.getJobId() != null ? String.valueOf(bc.getJobId()) : String.valueOf(this.batchJobId);

        // Preload content IDs present in this chunk for a single bulk licence lookup
        Set<Id> chunkContentIds = new Set<Id>();
        for (View_Log__c vl : scope) {
            if (vl.OTT_Content__c != null) {
                chunkContentIds.add(vl.OTT_Content__c);
            }
        }
        Map<String, Licence_Agreement__c> chunkLicences = StreamPulseRoyaltyService.loadEligibleLicenceIndex(
            chunkContentIds,
            this.period.startDate,
            this.period.endDate
        );

        // Check rate config existence once per chunk currency/territory pair to tag log status accurately
        Map<String, Boolean> configAvailableCache = new Map<String, Boolean>();
        List<View_Log__c> logsToUpdate = new List<View_Log__c>();

        for (View_Log__c vl : scope) {
            this.totalLogsScanned++;
            Id resolvedStudioId = vl.Studio__c != null
                ? vl.Studio__c
                : (vl.OTT_Content__r != null ? vl.OTT_Content__r.Studio__c : null);

            String validationError = validateViewLog(vl, resolvedStudioId);
            if (validationError != null) {
                this.totalInvalidLogs++;
                logsToUpdate.add(new View_Log__c(
                    Id = vl.Id,
                    Processing_Status__c = 'Invalid',
                    Period_Key__c = this.period.periodKey,
                    Processed_Batch_Id__c = jobIdStr,
                    Error_Message__c = validationError.left(255)
                ));
                continue;
            }

            this.totalValidLogs++;
            this.seenContentIds.add(vl.OTT_Content__c);

            String groupKey = String.valueOf(resolvedStudioId) + '|' + String.valueOf(vl.OTT_Content__c) + '|' + String.valueOf(vl.Territory__c);
            if (!this.groupTotals.containsKey(groupKey)) {
                this.groupTotals.put(groupKey, new StreamPulseRoyaltyService.GroupAccumulator(resolvedStudioId, vl.OTT_Content__c, vl.Territory__c));
            }
            Long views = vl.View_Count__c != null ? vl.View_Count__c.longValue() : 0L;
            Decimal rev = vl.Revenue_Amount__c != null ? vl.Revenue_Amount__c : 0;
            this.groupTotals.get(groupKey).add(views, rev);

            Licence_Agreement__c lic = chunkLicences.get(groupKey);
            View_Log__c upd = new View_Log__c(
                Id = vl.Id,
                Studio__c = resolvedStudioId,
                Period_Key__c = this.period.periodKey,
                Processed_Batch_Id__c = jobIdStr,
                Licence_Agreement__c = lic != null ? lic.Id : null
            );

            if (lic == null) {
                upd.Processing_Status__c = 'Unlicensed';
                upd.Error_Message__c = 'No approved active licence found for title, territory, and period.';
                this.totalUnlicensedLogs++;
            } else {
                String curr = String.isNotBlank(lic.Currency_Code__c) ? lic.Currency_Code__c : 'INR';
                String terrCode = vl.Territory__r != null ? vl.Territory__r.Territory_Code__c : null;
                String cacheKey = curr + '|' + (terrCode != null ? terrCode : '');
                if (!configAvailableCache.containsKey(cacheKey)) {
                    StreamPulseRoyaltyRateProvider.RateConfiguration cfg = StreamPulseRoyaltyRateProvider.resolveConfiguration(
                        curr,
                        terrCode,
                        this.period.endDate
                    );
                    configAvailableCache.put(cacheKey, cfg != null && cfg.isConfigured);
                }
                if (configAvailableCache.get(cacheKey)) {
                    upd.Processing_Status__c = 'Processed';
                    upd.Error_Message__c = null;
                } else {
                    upd.Processing_Status__c = 'Missing Config';
                    upd.Error_Message__c = 'Royalty tier Custom Metadata configuration is missing.';
                    this.totalMissingConfigLogs++;
                }
            }
            logsToUpdate.add(upd);
        }

        if (!logsToUpdate.isEmpty()) {
            Database.SaveResult[] results = Database.update(logsToUpdate, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Database.Error err : results[i].getErrors()) {
                        if (this.runtimeErrors.size() < 50) {
                            this.runtimeErrors.add('ViewLog ' + logsToUpdate[i].Id + ': ' + err.getMessage());
                        }
                    }
                }
            }
        }

        this.maxSoqlUsedInChunk = Math.max(this.maxSoqlUsedInChunk, Limits.getQueries());
        this.maxDmlUsedInChunk = Math.max(this.maxDmlUsedInChunk, Limits.getDmlStatements());
        this.maxHeapUsedInChunk = Math.max(this.maxHeapUsedInChunk, Limits.getHeapSize());
    }

    public void finish(Database.BatchableContext bc) {
        Id effectiveJobId = (bc != null && bc.getJobId() != null) ? bc.getJobId() : this.batchJobId;
        Map<String, Licence_Agreement__c> fullLicences = StreamPulseRoyaltyService.loadEligibleLicenceIndex(
            this.seenContentIds,
            this.period.startDate,
            this.period.endDate
        );

        this.generationSummary = StreamPulseRoyaltyService.generateStatementsAndLines(
            this.period,
            this.groupTotals,
            fullLicences,
            effectiveJobId
        );

        System.debug(LoggingLevel.INFO,
            'StreamPulseRoyaltyBatch finished | period=' + this.period.periodKey +
            ' | jobId=' + effectiveJobId +
            ' | chunks=' + this.executeChunkCount +
            ' | scanned=' + this.totalLogsScanned +
            ' | valid=' + this.totalValidLogs +
            ' | invalid=' + this.totalInvalidLogs +
            ' | unlicensedLogs=' + this.totalUnlicensedLogs +
            ' | missingCfgLogs=' + this.totalMissingConfigLogs +
            ' | statements=' + this.generationSummary.statementsUpserted +
            ' | lines=' + this.generationSummary.linesUpserted +
            ' | maxSoql=' + this.maxSoqlUsedInChunk +
            ' | maxDml=' + this.maxDmlUsedInChunk +
            ' | maxHeap=' + this.maxHeapUsedInChunk
        );
    }

    private String validateViewLog(View_Log__c vl, Id resolvedStudioId) {
        if (vl.OTT_Content__c == null) {
            return 'Missing OTT Content reference.';
        }
        if (vl.Territory__c == null) {
            return 'Missing Territory reference.';
        }
        if (resolvedStudioId == null) {
            return 'Missing Studio reference on both View Log and OTT Content.';
        }
        if (vl.View_Date__c == null) {
            return 'Missing View Date.';
        }
        if (vl.View_Count__c == null || vl.View_Count__c < 0) {
            return 'Invalid negative or null View Count.';
        }
        if (vl.Revenue_Amount__c != null && vl.Revenue_Amount__c < 0) {
            return 'Invalid negative Revenue Amount.';
        }
        return null;
    }
}

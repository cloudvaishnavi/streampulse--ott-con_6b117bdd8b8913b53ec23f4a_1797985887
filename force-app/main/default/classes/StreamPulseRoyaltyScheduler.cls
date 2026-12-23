/**
 * Scheduled Apex entry point for StreamPulse monthly royalty processing (Task 2.1).
 *
 * Supports previous-month (default) and explicit (year, month) periods, configurable
 * batch scope size, and duplicate concurrent execution protection.
 * NOTE: Do NOT activate a recurring live schedule until Task 1.3 royalty metadata
 *       is configured and owner approval is granted.
 */
public with sharing class StreamPulseRoyaltyScheduler implements Schedulable {
    public static final String DEFAULT_JOB_NAME = 'StreamPulse Monthly Royalty Processor';
    // Default cron: 1st of every month at 02:00 AM org time
    public static final String DEFAULT_CRON = '0 0 2 1 * ?';
    public static final Integer DEFAULT_BATCH_SIZE = 200;
    public static final Integer MAX_SAFE_BATCH_SIZE = 2000;

    private final Integer explicitYear;
    private final Integer explicitMonth;
    private final Integer batchSize;

    @TestVisible
    private static Boolean simulateRunningJob = false;
    public Id lastLaunchedBatchId;
    public String lastSkipReason;

    public StreamPulseRoyaltyScheduler() {
        this(null, null, DEFAULT_BATCH_SIZE);
    }

    public StreamPulseRoyaltyScheduler(Integer year, Integer month) {
        this(year, month, DEFAULT_BATCH_SIZE);
    }

    public StreamPulseRoyaltyScheduler(Integer year, Integer month, Integer batchSize) {
        this.explicitYear = year;
        this.explicitMonth = month;
        if (batchSize == null || batchSize < 1) {
            this.batchSize = DEFAULT_BATCH_SIZE;
        } else {
            this.batchSize = Math.min(batchSize, MAX_SAFE_BATCH_SIZE);
        }
    }

    public void execute(SchedulableContext sc) {
        if (isBatchAlreadyRunning()) {
            this.lastSkipReason = 'Skipped launch because another StreamPulseRoyaltyBatch job is currently queued or running.';
            System.debug(LoggingLevel.WARN, 'StreamPulseRoyaltyScheduler: ' + this.lastSkipReason);
            return;
        }

        StreamPulseRoyaltyBatch batch = (this.explicitYear != null && this.explicitMonth != null)
            ? new StreamPulseRoyaltyBatch(this.explicitYear, this.explicitMonth)
            : new StreamPulseRoyaltyBatch();

        this.lastLaunchedBatchId = Database.executeBatch(batch, this.batchSize);
        System.debug(LoggingLevel.INFO,
            'StreamPulseRoyaltyScheduler launched StreamPulseRoyaltyBatch | jobId=' + this.lastLaunchedBatchId +
            ' | period=' + batch.period.periodKey +
            ' | batchSize=' + this.batchSize
        );
    }

    public static Boolean isBatchAlreadyRunning() {
        if (Test.isRunningTest() && simulateRunningJob) {
            return true;
        }
        Integer activeCount = [
            SELECT COUNT()
            FROM AsyncApexJob
            WHERE ApexClass.Name = 'StreamPulseRoyaltyBatch'
              AND JobType = 'BatchApex'
              AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
        ];
        return activeCount > 0;
    }

    public static Id scheduleMonthly() {
        return scheduleMonthly(DEFAULT_CRON, DEFAULT_JOB_NAME);
    }

    public static Id scheduleMonthly(String cronExpression, String jobName) {
        return System.schedule(jobName, cronExpression, new StreamPulseRoyaltyScheduler());
    }
}

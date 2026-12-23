public with sharing class LicenceExpiryMonitorScheduler implements Schedulable {
    public static final String DEFAULT_JOB_NAME = 'StreamPulse Daily Licence Expiry Monitor';
    // Daily at 06:00 AM org time
    public static final String DEFAULT_CRON = '0 0 6 * * ?';

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new LicenceExpiryMonitorBatch(), 200);
    }

    public static Id scheduleDaily() {
        return System.schedule(DEFAULT_JOB_NAME, DEFAULT_CRON, new LicenceExpiryMonitorScheduler());
    }
}

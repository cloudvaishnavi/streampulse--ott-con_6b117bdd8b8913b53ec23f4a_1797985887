@IsTest
private class StreamPulseRoyaltySchedulerTest {
    @IsTest
    static void testScheduleDefaultAndExplicitPeriod() {
        Test.startTest();
        String jobId = StreamPulseRoyaltyScheduler.scheduleMonthly('0 0 2 1 * ?', 'Test StreamPulse Monthly Royalty');
        CronTrigger ct = [SELECT Id, CronExpression, State, TimesTriggered FROM CronTrigger WHERE Id = :jobId];
        Assert.areEqual('0 0 2 1 * ?', ct.CronExpression);
        Assert.areEqual('WAITING', ct.State);
        Assert.areEqual(0, ct.TimesTriggered);

        // Execute scheduler with explicit period and oversized batch size (clamped to 2000)
        StreamPulseRoyaltyScheduler explicitSched = new StreamPulseRoyaltyScheduler(2026, 11, 5000);
        explicitSched.execute(null);
        Assert.isNotNull(explicitSched.lastLaunchedBatchId, 'Explicit scheduler should launch batch');

        // Default previous-month constructor with invalid batch size (clamped to 200)
        StreamPulseRoyaltyScheduler defaultSched = new StreamPulseRoyaltyScheduler(null, null, 0);
        Assert.isNotNull(defaultSched);
        Test.stopTest();
    }

    @IsTest
    static void testDuplicateConcurrentExecutionGuard() {
        StreamPulseRoyaltyScheduler.simulateRunningJob = true;
        Test.startTest();
        StreamPulseRoyaltyScheduler sched = new StreamPulseRoyaltyScheduler(2026, 11, 200);
        sched.execute(null);
        Test.stopTest();

        Assert.isNull(sched.lastLaunchedBatchId, 'Must NOT launch duplicate batch while another is running');
        Assert.isTrue(String.isNotBlank(sched.lastSkipReason), 'Skip reason should be populated');
        StreamPulseRoyaltyScheduler.simulateRunningJob = false;
    }
}

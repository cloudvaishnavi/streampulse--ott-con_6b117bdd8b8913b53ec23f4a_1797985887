/**
 * Safe, chunked synthetic View_Log__c generator for StreamPulse Task 2.1 testing.
 *
 * STORAGE WARNING:
 *   Developer Edition orgs provide 5 MB Data Storage (~2,500 records total).
 *   For 10,000+ persistent records, run this script in a Sandbox / Enterprise org
 *   in repeated batches of `chunkSize` (e.g., 1,000 rows per run using distinct
 *   `startOffset` values: 0, 1000, 2000, ..., 9000).
 *
 * Records are tagged with External_Log_ID__c prefix 'LOADTEST-' for easy cleanup.
 */
Integer startOffset = 0;       // Increment by chunkSize on each execution
Integer chunkSize = 200;       // Safe default for 5 MB Dev org (use 1000 in Sandbox)
Integer targetYear = 2026;
Integer targetMonth = 11;

List<Studio__c> studios = [SELECT Id FROM Studio__c WHERE Studio_Code__c LIKE 'LOAD-%' ORDER BY Studio_Code__c];
if (studios.isEmpty()) {
    studios = new List<Studio__c>{
        new Studio__c(Name = 'LoadTest Studio A', Studio_Code__c = 'LOAD-STD-A', Status__c = 'Active', Payout_Currency__c = 'INR'),
        new Studio__c(Name = 'LoadTest Studio B', Studio_Code__c = 'LOAD-STD-B', Status__c = 'Active', Payout_Currency__c = 'INR')
    };
    upsert studios Studio_Code__c;
}

List<Territory__c> territories = [SELECT Id FROM Territory__c WHERE Territory_Code__c IN ('LDIN','LDUS','LDUK')];
if (territories.isEmpty()) {
    territories = new List<Territory__c>{
        new Territory__c(Name = 'LoadTest India', Territory_Code__c = 'LDIN', Region__c = 'South Asia', Currency_Code__c = 'INR'),
        new Territory__c(Name = 'LoadTest US', Territory_Code__c = 'LDUS', Region__c = 'North America', Currency_Code__c = 'INR'),
        new Territory__c(Name = 'LoadTest UK', Territory_Code__c = 'LDUK', Region__c = 'Europe', Currency_Code__c = 'INR')
    };
    upsert territories Territory_Code__c;
}

List<OTT_Content__c> contents = [SELECT Id, Studio__c FROM OTT_Content__c WHERE Name LIKE 'LoadTest Title %' ORDER BY Name];
if (contents.isEmpty()) {
    contents = new List<OTT_Content__c>{
        new OTT_Content__c(Name = 'LoadTest Title 1', Studio__c = studios[0].Id, Content_Type__c = 'Movie', Genre__c = 'Action', Language__c = 'Hindi', Release_Date__c = Date.newInstance(2026, 1, 1)),
        new OTT_Content__c(Name = 'LoadTest Title 2', Studio__c = studios[1].Id, Content_Type__c = 'Web Series', Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 2, 1))
    };
    insert contents;
}

Date periodStart = Date.newInstance(targetYear, targetMonth, 1);
Integer daysInMonth = periodStart.addMonths(1).addDays(-1).day();
List<View_Log__c> toInsert = new List<View_Log__c>();
String periodKey = String.valueOf(targetYear) + '-' + (targetMonth < 10 ? '0' : '') + String.valueOf(targetMonth);

for (Integer i = 0; i < chunkSize; i++) {
    Integer seq = startOffset + i;
    OTT_Content__c c = contents[Math.mod(seq, contents.size())];
    Territory__c t = territories[Math.mod(seq, territories.size())];
    Date vDate = periodStart.addDays(Math.mod(seq, daysInMonth));
    toInsert.add(new View_Log__c(
        External_Log_ID__c = 'LOADTEST-' + periodKey + '-' + String.valueOf(seq),
        OTT_Content__c = c.Id,
        Studio__c = c.Studio__c,
        Territory__c = t.Id,
        View_Date__c = vDate,
        Period_Key__c = periodKey,
        View_Count__c = 100 + Math.mod(seq * 17, 1500),
        Revenue_Amount__c = (10 + Math.mod(seq * 7, 100)),
        Device_Type__c = Math.mod(seq, 2) == 0 ? 'Mobile' : 'Smart TV',
        Processing_Status__c = 'Pending'
    ));
}

upsert toInsert External_Log_ID__c;
System.debug('Upserted ' + toInsert.size() + ' synthetic View_Log__c records (offset=' + startOffset + ', period=' + periodKey + ').');
System.debug('Cleanup SOQL: DELETE [SELECT Id FROM View_Log__c WHERE External_Log_ID__c LIKE \'LOADTEST-%\'];');

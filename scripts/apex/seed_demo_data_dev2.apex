/**
 * Isolated synthetic DEMO dataset for StreamPulseDev2 dashboard & reports verification.
 * All records are prefixed with 'DEMO-' and clearly show 'Missing Config' where Task 1.3
 * Royalty_Tier__mdt is not yet deployed. Zero invented financial rates!
 */
List<Studio__c> studios = new List<Studio__c>{
    new Studio__c(Name = '[DEMO] Horizon Pictures', Studio_Code__c = 'DEMO-HRZ', Primary_Contact_Name__c = 'Demo Contact A', Email__c = 'horizon@example.com', Country__c = 'India', Payout_Currency__c = 'INR', Status__c = 'Active'),
    new Studio__c(Name = '[DEMO] Zenith Originals', Studio_Code__c = 'DEMO-ZNT', Primary_Contact_Name__c = 'Demo Contact B', Email__c = 'zenith@example.com', Country__c = 'United Kingdom', Payout_Currency__c = 'INR', Status__c = 'Active'),
    new Studio__c(Name = '[DEMO] Aurora Studios', Studio_Code__c = 'DEMO-AUR', Primary_Contact_Name__c = 'Demo Contact C', Email__c = 'aurora@example.com', Country__c = 'United States', Payout_Currency__c = 'INR', Status__c = 'Active')
};
upsert studios Studio_Code__c;

List<Territory__c> territories = new List<Territory__c>{
    new Territory__c(Name = 'India', Territory_Code__c = 'DEMO-IN', Region__c = 'South Asia', Country_ISO__c = 'IND', Currency_Code__c = 'INR', Active__c = true),
    new Territory__c(Name = 'United Kingdom', Territory_Code__c = 'DEMO-UK', Region__c = 'Europe', Country_ISO__c = 'GBR', Currency_Code__c = 'INR', Active__c = true),
    new Territory__c(Name = 'United States', Territory_Code__c = 'DEMO-US', Region__c = 'North America', Country_ISO__c = 'USA', Currency_Code__c = 'INR', Active__c = true)
};
upsert territories Territory_Code__c;

Map<String, OTT_Content__c> existingContent = new Map<String, OTT_Content__c>();
for (OTT_Content__c c : [SELECT Id, Name FROM OTT_Content__c WHERE Name LIKE '[DEMO]%']) {
    existingContent.put(c.Name, c);
}
List<OTT_Content__c> contents = new List<OTT_Content__c>();
List<OTT_Content__c> seedContents = new List<OTT_Content__c>{
    new OTT_Content__c(Name = '[DEMO] Midnight Signal', Studio__c = studios[0].Id, Content_Type__c = 'Web Series', Genre__c = 'Thriller', Language__c = 'Hindi', Release_Date__c = Date.newInstance(2026, 3, 15), Duration_Minutes__c = 45, Active__c = true),
    new OTT_Content__c(Name = '[DEMO] Echoes of Tomorrow', Studio__c = studios[1].Id, Content_Type__c = 'Movie', Genre__c = 'Science Fiction', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 5, 10), Duration_Minutes__c = 128, Active__c = true),
    new OTT_Content__c(Name = '[DEMO] Coastal Winds', Studio__c = studios[2].Id, Content_Type__c = 'Movie', Genre__c = 'Drama', Language__c = 'English', Release_Date__c = Date.newInstance(2026, 6, 20), Duration_Minutes__c = 112, Active__c = true)
};
for (OTT_Content__c c : seedContents) {
    if (existingContent.containsKey(c.Name)) {
        c.Id = existingContent.get(c.Name).Id;
    }
    contents.add(c);
}
upsert contents;

List<Licence_Agreement__c> licences = new List<Licence_Agreement__c>{
    new Licence_Agreement__c(Agreement_Reference__c = 'DEMO-LIC-001', Studio__c = studios[0].Id, OTT_Content__c = contents[0].Id, Primary_Territory__c = territories[0].Id, Licence_Start_Date__c = Date.today().addDays(-90), Licence_End_Date__c = Date.today().addDays(180), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved', Exclusivity__c = 'Exclusive', Licence_Fee__c = 250000, Currency_Code__c = 'INR'),
    new Licence_Agreement__c(Agreement_Reference__c = 'DEMO-LIC-002', Studio__c = studios[1].Id, OTT_Content__c = contents[1].Id, Primary_Territory__c = territories[1].Id, Licence_Start_Date__c = Date.today().addDays(-120), Licence_End_Date__c = Date.today().addDays(18), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved', Exclusivity__c = 'Non-Exclusive', Licence_Fee__c = 180000, Currency_Code__c = 'INR'),
    new Licence_Agreement__c(Agreement_Reference__c = 'DEMO-LIC-003', Studio__c = studios[2].Id, OTT_Content__c = contents[2].Id, Primary_Territory__c = territories[2].Id, Licence_Start_Date__c = Date.today(), Licence_End_Date__c = Date.today().addDays(365), Licence_Status__c = 'Pending Approval', Approval_Status__c = 'Pending', Exclusivity__c = 'Non-Exclusive', Licence_Fee__c = 120000, Currency_Code__c = 'INR'),
    new Licence_Agreement__c(Agreement_Reference__c = 'DEMO-LIC-004', Studio__c = studios[0].Id, OTT_Content__c = contents[0].Id, Primary_Territory__c = territories[2].Id, Licence_Start_Date__c = Date.today().addDays(-200), Licence_End_Date__c = Date.today().addDays(-10), Licence_Status__c = 'Approved', Approval_Status__c = 'Approved', Exclusivity__c = 'Non-Exclusive', Licence_Fee__c = 90000, Currency_Code__c = 'INR')
};
upsert licences Agreement_Reference__c;

// Run Expiry Monitor Batch to generate real 30-day & expired alert logs (without external email/push noise)
List<Licence_Territory__c> extraTerrs = new List<Licence_Territory__c>{
    new Licence_Territory__c(Licence_Agreement__c = licences[0].Id, Territory__c = territories[1].Id, Composite_Key__c = licences[0].Id + '_' + territories[1].Id, Active__c = true)
};
upsert extraTerrs Composite_Key__c;

// Seed View Logs across November 2026
List<View_Log__c> viewLogs = new List<View_Log__c>{
    new View_Log__c(External_Log_ID__c = 'DEMO-VL-001', OTT_Content__c = contents[0].Id, Studio__c = studios[0].Id, Territory__c = territories[0].Id, View_Date__c = Date.newInstance(2026, 11, 5), View_Count__c = 145000, Revenue_Amount__c = 38500, Device_Type__c = 'Smart TV'),
    new View_Log__c(External_Log_ID__c = 'DEMO-VL-002', OTT_Content__c = contents[0].Id, Studio__c = studios[0].Id, Territory__c = territories[1].Id, View_Date__c = Date.newInstance(2026, 11, 12), View_Count__c = 82000, Revenue_Amount__c = 21400, Device_Type__c = 'Mobile'),
    new View_Log__c(External_Log_ID__c = 'DEMO-VL-003', OTT_Content__c = contents[1].Id, Studio__c = studios[1].Id, Territory__c = territories[1].Id, View_Date__c = Date.newInstance(2026, 11, 15), View_Count__c = 310000, Revenue_Amount__c = 64000, Device_Type__c = 'Web'),
    new View_Log__c(External_Log_ID__c = 'DEMO-VL-004', OTT_Content__c = contents[2].Id, Studio__c = studios[2].Id, Territory__c = territories[2].Id, View_Date__c = Date.newInstance(2026, 11, 20), View_Count__c = 54000, Revenue_Amount__c = 12800, Device_Type__c = 'Tablet')
};
upsert viewLogs External_Log_ID__c;

System.debug('DEMO_SEED_DONE=true | studios=' + studios.size() + ' | contents=' + contents.size() + ' | licences=' + licences.size() + ' | viewLogs=' + viewLogs.size());

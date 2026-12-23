# Deliverable 1 — Core Data Model (Task 1.1)

**Status:** **PASS**  
**Org:** `StreamPulseDev3` (`00Dak00001Qt9U8EAJ`) | **Initial Org:** `MyProjectDev` (`00DgK00000fWunRUAS`)  
**Deploy IDs:** `0Afak00000xobSECAY` (`StreamPulseDev3`, `196/196`) | `0AfgK00000fU9O2SAK` (`MyProjectDev`, `167/167`)

## Objects Deployed (9 Custom Objects + 1 Custom Metadata Type)
- `Studio__c` (8 custom fields)
- `Territory__c` (5 custom fields)
- `OTT_Content__c` (10 custom fields — preserves original `Name`, `All` list view, `Content_ID__c`, `Content_Type__c`, `Genre__c`, `Language__c`, `Release_Date__c` + 5 added)
- `Licence_Agreement__c` (28 custom fields, 5 validation rules, 3 list views, `Territory_Count__c` Roll-Up Summary, `Days_Until_Expiry__c` & `Is_Active_For_Royalty__c` formulas)
- `Licence_Territory__c` (M:N junction `Licence_Agreement__c` ↔ `Territory__c`, unique `Composite_Key__c`, 1 VR)
- `View_Log__c` (15 custom fields, unique `External_Log_ID__c`, 2 VRs)
- `Royalty_Statement__c` (18 custom fields, 4 Roll-Up Summaries: `Total_Views__c`, `Total_Revenue__c`, `Total_Royalty_Amount__c`, `Line_Count__c`, 2 VRs)
- `Royalty_Line__c` (17 custom fields, Master-Detail to `Royalty_Statement__c`, 2 VRs)
- `Licence_Alert_Log__c` (9 custom fields, unique `Alert_Key__c`, 2 list views)
- `Royalty_Tier__mdt` (12 custom fields, 1 VR — see Deliverable 3)

## Full Schema References
- ER Diagram & Relationships: [docs/DATA_MODEL.md](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/docs/DATA_MODEL.md)
- Complete Field Dictionary: [docs/DATA_DICTIONARY.md](file:///C:/Users/riyak/OneDrive/Desktop/StreamPulse/docs/DATA_DICTIONARY.md)

## Recommended Screenshots
1. Setup → Object Manager showing all 9 StreamPulse objects + `Royalty Tier`.
2. Setup → Schema Builder displaying all StreamPulse objects and Master-Detail / Lookup / junction relationships.
3. Sample `Royalty Statement` record page showing Roll-Up Summaries and related `Royalty Lines`.

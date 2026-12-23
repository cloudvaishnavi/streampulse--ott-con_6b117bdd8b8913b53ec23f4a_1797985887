# StreamPulse — Data Dictionary (Task 1.1)

Complete field-level reference for all 9 custom objects in the StreamPulse core data model. All metadata lives under `force-app/main/default/objects/`.

---

## 1. `Studio__c` (Studio)
*Name Field:* `Name` — **Studio Name** (Text)  
*Sharing:* ReadWrite | *Tab:* `Studio__c` | *Layout:* `Studio__c-Studio Layout`

| API Name | Label | Type | Properties | Description |
|---|---|---|---|---|
| `Studio_Code__c` | Studio Code | Text(20) | Required, External ID, Unique (CI) | Unique code identifying the studio partner |
| `Primary_Contact_Name__c` | Primary Contact Name | Text(100) | Optional | Primary licensing contact at the studio |
| `Email__c` | Email | Email | Optional | Studio contact email |
| `Phone__c` | Phone | Phone | Optional | Studio contact phone number |
| `Country__c` | Country | Text(80) | Optional | Studio headquarters country |
| `Payout_Currency__c` | Payout Currency | Picklist | Restricted (`INR`, `USD`, `EUR`, `GBP`; default `INR`) | Preferred royalty payout currency |
| `Status__c` | Status | Picklist | Required, Restricted (`Active`, `Inactive`, `Pending Verification`; default `Active`) | Partnership status |
| `Notes__c` | Notes | LongTextArea(32768) | Optional | Internal partnership notes |

---

## 2. `Territory__c` (Territory)
*Name Field:* `Name` — **Territory Name** (Text)  
*Sharing:* ReadWrite | *Tab:* `Territory__c` | *Layout:* `Territory__c-Territory Layout`

| API Name | Label | Type | Properties | Description |
|---|---|---|---|---|
| `Territory_Code__c` | Territory Code | Text(10) | Required, External ID, Unique (CI) | Unique territory code (e.g., `IN`, `US`, `UK`) |
| `Region__c` | Region | Picklist | Required, Restricted (`South Asia`, `North America`, `Europe`, `Asia Pacific`, `Middle East`, `Latin America`, `Africa`, `Global`; default `South Asia`) | Geographical region |
| `Country_ISO__c` | Country ISO | Text(3) | Optional | ISO 3166 country code where applicable |
| `Currency_Code__c` | Currency Code | Picklist | Restricted (`INR`, `USD`, `EUR`, `GBP`; default `INR`) | Default reporting currency |
| `Active__c` | Active | Checkbox | Default `true` | Indicates whether territory is active |

---

## 3. `OTT_Content__c` (OTT Content) — *Existing Preserved & Extended*
*Name Field:* `Name` — **Content Name** (Text)  
*Sharing:* ReadWrite | *Tab:* `OTT_Content__c` | *Layout:* `OTT_Content__c-OTT Content Layout`

| API Name | Label | Type | Origin | Properties |
|---|---|---|---|---|
| `Content_ID__c` | Content ID | AutoNumber | **Existing (Preserved)** | Display format `OTT-{0000}` |
| `Content_Type__c` | Content Type | Picklist | **Existing (Preserved)** | Required, Restricted (`Movie`, `Web Series`) |
| `Genre__c` | Genre | Picklist | **Existing (Preserved)** | Required, Restricted (`Action`, `Comedy`, `Drama`, `Thriller`, `Horror`, `Romance`, `Science Fiction`, `Documentary`, `Animation`) |
| `Language__c` | Language | Picklist | **Existing (Preserved)** | Required, Restricted (`English`, `Hindi`, `Kannada`, `Telugu`, `Tamil`, `Malayalam`, `Marathi`, `Bengali`, `Other`) |
| `Release_Date__c` | Release Date | Date | **Existing (Preserved)** | Required |
| `Studio__c` | Studio | Lookup(`Studio__c`) | Added (Task 1.1) | Delete: SetNull; RelName: `OTT_Contents` |
| `Duration_Minutes__c` | Duration (Minutes) | Number(5,0) | Added (Task 1.1) | Optional; VR requires > 0 |
| `Maturity_Rating__c` | Maturity Rating | Picklist | Added (Task 1.1) | Restricted (`U`, `U/A 7+`, `U/A 13+`, `U/A 16+`, `A`, `PG`, `PG-13`, `R`) |
| `Active__c` | Active | Checkbox | Added (Task 1.1) | Default `true` |
| `Synopsis__c` | Synopsis | LongTextArea(10000) | Added (Task 1.1) | Optional |

---

## 4. `Licence_Agreement__c` (Licence Agreement)
*Name Field:* `Name` — **Licence Number** (AutoNumber, `LIC-{00000}`)  
*Sharing:* ReadWrite | *Tab:* `Licence_Agreement__c` | *Layout:* `Licence_Agreement__c-Licence Agreement Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `Agreement_Reference__c` | Agreement Reference | Text(80) | Required, External ID, Unique (CI) |
| `Studio__c` | Studio | Lookup(`Studio__c`) | Required, Delete: Restrict |
| `OTT_Content__c` | OTT Content | Lookup(`OTT_Content__c`) | Required, Delete: Restrict |
| `Primary_Territory__c` | Primary Territory | Lookup(`Territory__c`) | Optional, Delete: SetNull |
| `Licence_Start_Date__c` | Licence Start Date | Date | Required |
| `Licence_End_Date__c` | Licence End Date | Date | Required; VR `>= Start Date` |
| `Licence_Status__c` | Licence Status | Picklist | Required (`Draft`, `Pending Approval`, `Approved`, `Active`, `Expiring Soon`, `Expired`, `Suspended`, `Terminated`, `Renewed`; default `Draft`) |
| `Approval_Status__c` | Approval Status | Picklist | Required (`Not Submitted`, `Pending`, `Approved`, `Rejected`, `Recalled`; default `Not Submitted`) |
| `Submitted_For_Approval_Date__c` | Submitted For Approval Date | DateTime | Optional |
| `Approved_Date__c` | Approved Date | DateTime | Optional |
| `Approved_By__c` | Approved By | Lookup(`User`) | Optional, Delete: SetNull, RelName: `Approved_Licence_Agreements` |
| `Exclusivity__c` | Exclusivity | Picklist | (`Exclusive`, `Non-Exclusive`; default `Non-Exclusive`) |
| `Licence_Fee__c` | Licence Fee | Currency(16,2) | Optional; VR `>= 0` |
| `Minimum_Guarantee__c` | Minimum Guarantee | Currency(16,2) | Optional; VR `>= 0` |
| `Royalty_Rate__c` | Contract Royalty Rate (%) | Percent(5,2) | Optional; VR `0–100` (contractual reference only; batch rates come from Custom Metadata) |
| `Currency_Code__c` | Currency Code | Picklist | (`INR`, `USD`, `EUR`, `GBP`; default `INR`) |
| `Renewal_Term_Months__c` | Renewal Term (Months) | Number(3,0) | Default `12` |
| `Auto_Renew__c` | Auto Renew | Checkbox | Default `false` |
| `Previous_Licence__c` | Previous Licence | Lookup(`Licence_Agreement__c`) | Self-lookup, Delete: SetNull |
| `Renewal_Requested__c` | Renewal Requested | Checkbox | Default `false` |
| `Days_Until_Expiry__c` | Days Until Expiry | Formula(Number) | `Licence_End_Date__c - TODAY()` |
| `Is_Active_For_Royalty__c` | Active For Royalty | Formula(Checkbox) | True when Approved/Active/Expiring Soon and today is within start–end dates |
| `Expiry_Alert_Sent__c` | 30-Day Expiry Alert Sent | Checkbox | Default `false` |
| `Expiry_Alert_Sent_Date__c` | Expiry Alert Sent Date | DateTime | Optional |
| `Expired_Alert_Sent__c` | Expired Alert Sent | Checkbox | Default `false` |
| `Last_Alert_Message__c` | Last Alert Message | Text(255) | Optional |
| `Termination_Reason__c` | Termination Reason | LongTextArea(4000) | Optional |
| `Territory_Count__c` | Territory Count | Roll-Up Summary | `COUNT` of `Licence_Territory__c` |

---

## 5. `Licence_Territory__c` (Licence Territory — Junction Object)
*Name Field:* `Name` — **Licence Territory ID** (AutoNumber, `LT-{00000}`)  
*Sharing:* ControlledByParent | *Layout:* `Licence_Territory__c-Licence Territory Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `Licence_Agreement__c` | Licence Agreement | Master-Detail(`Licence_Agreement__c`) | Order 0, RelName: `Licence_Territories` |
| `Territory__c` | Territory | Lookup(`Territory__c`) | Required, Delete: Restrict, RelName: `Licence_Territories` |
| `Composite_Key__c` | Composite Key | Text(100) | External ID, Unique (CI) |
| `Effective_From__c` | Effective From | Date | Optional |
| `Effective_To__c` | Effective To | Date | Optional; VR `>= Effective_From__c` |
| `Active__c` | Active | Checkbox | Default `true` |

---

## 6. `View_Log__c` (View Log)
*Name Field:* `Name` — **View Log ID** (AutoNumber, `VL-{0000000}`)  
*Sharing:* ReadWrite | *Tab:* `View_Log__c` | *Layout:* `View_Log__c-View Log Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `External_Log_ID__c` | External Log ID | Text(100) | External ID, Unique (CI) |
| `OTT_Content__c` | OTT Content | Lookup(`OTT_Content__c`) | Required, Delete: Restrict |
| `Territory__c` | Territory | Lookup(`Territory__c`) | Required, Delete: Restrict |
| `Studio__c` | Studio | Lookup(`Studio__c`) | Optional, Delete: SetNull |
| `Licence_Agreement__c` | Licence Agreement | Lookup(`Licence_Agreement__c`) | Optional, Delete: SetNull |
| `View_Date__c` | View Date | Date | Required |
| `View_Timestamp__c` | View Timestamp | DateTime | Optional |
| `View_Count__c` | View Count | Number(12,0) | Required, Default `1`; VR `>= 0` |
| `Watch_Duration_Minutes__c` | Watch Duration (Minutes) | Number(10,2) | Optional |
| `Revenue_Amount__c` | Revenue Amount | Currency(16,2) | Optional; VR `>= 0` |
| `Device_Type__c` | Device Type | Picklist | (`Web`, `Mobile`, `Smart TV`, `Tablet`, `Console`, `Other`) |
| `Processing_Status__c` | Processing Status | Picklist | Required (`Pending`, `Processed`, `Unlicensed`, `Invalid`, `Missing Config`; default `Pending`) |
| `Processed_Batch_Id__c` | Processed Batch Id | Text(40) | Optional |
| `Period_Key__c` | Period Key (YYYY-MM) | Text(7) | Optional |
| `Error_Message__c` | Error Message | Text(255) | Optional |

---

## 7. `Royalty_Statement__c` (Royalty Statement)
*Name Field:* `Name` — **Statement Number** (AutoNumber, `RS-{00000}`)  
*Sharing:* ReadWrite | *Tab:* `Royalty_Statement__c` | *Layout:* `Royalty_Statement__c-Royalty Statement Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `Statement_Key__c` | Statement Key | Text(100) | Required, External ID, Unique (CI) |
| `Studio__c` | Studio | Lookup(`Studio__c`) | Required, Delete: Restrict |
| `Period_Year__c` | Period Year | Number(4,0) | Required |
| `Period_Month__c` | Period Month | Number(2,0) | Required; VR `1–12` |
| `Period_Label__c` | Period Label | Text(20) | Optional |
| `Period_Start_Date__c` | Period Start Date | Date | Required |
| `Period_End_Date__c` | Period End Date | Date | Required; VR `>= Start Date` |
| `Total_Views__c` | Total Views | Roll-Up Summary | `SUM(Royalty_Line__c.View_Count__c)` |
| `Total_Revenue__c` | Total Revenue | Roll-Up Summary | `SUM(Royalty_Line__c.Revenue_Amount__c)` |
| `Total_Royalty_Amount__c` | Total Royalty Amount | Roll-Up Summary | `SUM(Royalty_Line__c.Royalty_Amount__c)` |
| `Line_Count__c` | Line Count | Roll-Up Summary | `COUNT(Royalty_Line__c)` |
| `Statement_Status__c` | Statement Status | Picklist | Required (`Draft`, `Calculated`, `Pending Review`, `Approved`, `Paid`, `Disputed`, `Missing Config`; default `Draft`) |
| `Payout_Status__c` | Payout Status | Picklist | Required (`Unpaid`, `Scheduled`, `Processing`, `Paid`, `On Hold`; default `Unpaid`) |
| `Calculation_Method__c` | Calculation Method | Picklist | (`Progressive`, `Flat Tier`, `Unconfigured`; default `Unconfigured`) |
| `Currency_Code__c` | Currency Code | Picklist | (`INR`, `USD`, `EUR`, `GBP`; default `INR`) |
| `Generated_Date__c` | Generated Date | DateTime | Optional |
| `Last_Calculated_Batch_Id__c` | Last Calculated Batch Id | Text(40) | Optional |
| `Notes__c` | Notes | LongTextArea(4000) | Optional |

---

## 8. `Royalty_Line__c` (Royalty Line)
*Name Field:* `Name` — **Line Number** (AutoNumber, `RL-{000000}`)  
*Sharing:* ControlledByParent | *Tab:* `Royalty_Line__c` | *Layout:* `Royalty_Line__c-Royalty Line Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `Line_Key__c` | Line Key | Text(150) | Required, External ID, Unique (CI) |
| `Royalty_Statement__c` | Royalty Statement | Master-Detail(`Royalty_Statement__c`) | Order 0, RelName: `Royalty_Lines` |
| `Studio__c` | Studio | Lookup(`Studio__c`) | Required, Delete: Restrict |
| `OTT_Content__c` | OTT Content | Lookup(`OTT_Content__c`) | Required, Delete: Restrict |
| `Territory__c` | Territory | Lookup(`Territory__c`) | Required, Delete: Restrict |
| `Licence_Agreement__c` | Licence Agreement | Lookup(`Licence_Agreement__c`) | Optional, Delete: SetNull |
| `Period_Year__c` | Period Year | Number(4,0) | Required |
| `Period_Month__c` | Period Month | Number(2,0) | Required |
| `View_Count__c` | View Count | Number(14,0) | Required, Default `0`; VR `>= 0` |
| `Revenue_Amount__c` | Revenue Amount | Currency(16,2) | Default `0` |
| `Applied_Tier__c` | Applied Tier | Text(80) | Optional |
| `Applied_Rate__c` | Effective Rate | Percent(7,4) | Optional |
| `Royalty_Amount__c` | Royalty Amount | Currency(16,2) | Required, Default `0`; VR `>= 0` |
| `Calculation_Method__c` | Calculation Method | Picklist | (`Progressive`, `Flat Tier`, `Unconfigured`; default `Unconfigured`) |
| `Calculation_Breakdown__c` | Calculation Breakdown | LongTextArea(4000) | Optional |
| `Line_Status__c` | Line Status | Picklist | Required (`Calculated`, `Unlicensed`, `Missing Config`, `Zero Views`, `Error`; default `Calculated`) |
| `Error_Details__c` | Error Details | Text(255) | Optional |

---

## 9. `Licence_Alert_Log__c` (Licence Alert Log)
*Name Field:* `Name` — **Alert ID** (AutoNumber, `LA-{00000}`)  
*Sharing:* ControlledByParent | *Tab:* `Licence_Alert_Log__c` | *Layout:* `Licence_Alert_Log__c-Licence Alert Log Layout`

| API Name | Label | Type | Properties |
|---|---|---|---|
| `Alert_Key__c` | Alert Key | Text(120) | Required, External ID, Unique (CI) |
| `Licence_Agreement__c` | Licence Agreement | Master-Detail(`Licence_Agreement__c`) | Order 0, RelName: `Licence_Alerts` |
| `Alert_Type__c` | Alert Type | Picklist | Required (`Expiring in 30 Days`, `Expired`, `Renewal Requested`, `Approval Required`, `Approved`, `Rejected`; default `Expiring in 30 Days`) |
| `Alert_Date__c` | Alert Date | DateTime | Required |
| `Days_To_Expiry_At_Alert__c` | Days To Expiry At Alert | Number(5,0) | Optional |
| `Recipient_User__c` | Recipient User | Lookup(`User`) | Optional, Delete: SetNull, RelName: `StreamPulse_Licence_Alerts` |
| `Message__c` | Message | LongTextArea(2000) | Optional |
| `Status__c` | Status | Picklist | Required (`Open`, `Acknowledged`, `Resolved`; default `Open`) |
| `Notification_Dispatched__c` | Notification Dispatched | Checkbox | Default `false` |

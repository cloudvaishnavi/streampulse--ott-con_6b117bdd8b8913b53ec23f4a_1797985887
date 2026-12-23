# StreamPulse — Custom Metadata Configuration (`Royalty_Tier__mdt`, Task 1.3)

**Target Org:** `StreamPulseDev3` (`00Dak00001Qt9U8EAJ`, API v68.0)

> **Important Disclosure:** The active records deployed below contain **clearly labelled synthetic DEMO rates** because the official requirements DOCX does not specify approved financial rates. Do **NOT** treat them as approved production pricing. Administrators can edit or deactivate them in Setup without modifying a single line of Apex.

---

## Metadata Type Schema (`Royalty_Tier__mdt`)

| Field API Name | Data Type | Purpose |
|---|---|---|
| `Active__c` | Checkbox (default `true`) | Enables/disables a tier rule without code changes |
| `Min_Views__c` | Number(14,0), Required | Inclusive lower bound of monthly view bracket |
| `Max_Views__c` | Number(14,0), Optional | Inclusive upper bound (blank = unbounded top bracket) |
| `Calculation_Method__c` | Picklist (`Progressive`, `Flat Tier`) | Marginal slice per bracket vs single bracket rate |
| `Rate_Basis__c` | Picklist (`PER_VIEW`, `PERCENT_REVENUE`) | Fixed per-view rate vs revenue percentage |
| `Rate_Per_View__c` | Number(12,6) | Rate paid per single view (`PER_VIEW`) |
| `Rate_Percent__c` | Percent(5,2) | Percentage of revenue (`PERCENT_REVENUE`) |
| `Currency_Code__c` | Picklist (`INR`, `USD`, `EUR`, `GBP`) | Rule currency |
| `Territory_Code__c` | Text(10) | Exact territory override or `ALL` / `GLOBAL` / blank fallback |
| `Sequence_Order__c` | Number(3,0) | Explicit ascending bracket order |
| `Effective_From__c` / `Effective_To__c` | Date | Optional date window |

**Validation Rule:** `Max_Views_Gte_Min_Views` blocks inverted bounds (`Max_Views__c < Min_Views__c`).  
**Runtime Integrity Guards (`StreamPulseRoyaltyRateProvider`):** Rejects overlapping tiers, tiers placed after an unbounded bracket, negative `Rate_Per_View__c` / `Rate_Percent__c`, inverted bounds, and mixed `Calculation_Method__c` values across active tiers.

---

## Deployed Custom Metadata Records (`[DEMO]` Synthetic Assumptions)

| DeveloperName | Label | Range (Views) | Method | Basis | Rate (INR) | Territory | Active |
|---|---|---|---|---|---:|---|---|
| `Demo_Tier_1_0_to_1L` | DEMO Tier 1 (0 to 1L) | `0 – 100,000` | Progressive | `PER_VIEW` | `0.100000` | `ALL` | `true` |
| `Demo_Tier_2_1L_to_10L` | DEMO Tier 2 (1L to 10L) | `100,001 – 1,000,000` | Progressive | `PER_VIEW` | `0.080000` | `ALL` | `true` |
| `Demo_Tier_3_Above_10L` | DEMO Tier 3 (Above 10L) | `1,000,001+` | Progressive | `PER_VIEW` | `0.050000` | `ALL` | `true` |
| `Demo_Inactive_Flat_Example` | DEMO Inactive Flat Example | `0+` | Flat Tier | `PERCENT_REVENUE` | `10.00%` (USD) | `US` | **`false`** |

### Administrator Edit Instructions (Zero Code Change)
1. **Setup** → Quick Find → **Custom Metadata Types**.
2. Click **Manage Records** next to **Royalty Tier**.
3. Click **Edit** on any bracket to adjust rates, toggle **Active**, switch `Progressive` ↔ `Flat Tier`, or add a territory-specific override (matching `Territory__c.Territory_Code__c`).

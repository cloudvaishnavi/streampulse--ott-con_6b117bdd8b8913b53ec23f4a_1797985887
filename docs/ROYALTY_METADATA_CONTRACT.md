# StreamPulse — Royalty Custom Metadata Contract (Dependency on Task 1.3)

Task 2.1 (`StreamPulseRoyaltyRateProvider`) reads royalty tier configuration dynamically from **Custom Metadata Type `Royalty_Tier__mdt`**, which is owned separately under **Task 1.3**.

> **Status in `MyProjectDev` (`00DgK00000fWunRUAS`):** `Royalty_Tier__mdt` is **NOT deployed yet** (verified via `EntityDefinition` query returning 0 `__mdt` types).  
> Task 2.1 compiles cleanly without it, **never hardcodes financial rates**, and explicitly flags records with `Missing Config` instead of silently substituting `0%`.

---

## Required Custom Metadata Type

- **API Name:** `Royalty_Tier__mdt`
- **Label:** Royalty Tier
- **Plural Label:** Royalty Tiers
- **Visibility:** Public

---

## Field Contract

| Field API Name | Data Type | Required by Task 2.1 | Description |
|---|---|---|---|
| `MasterLabel` | Standard Label | Yes | Display name of the bracket (e.g., `Tier 1 (0-1L)`, `Tier 2 (1L-10L)`, `Tier 3 (>10L)`) |
| `Active__c` | Checkbox | **Yes** | Only active records (`true`) are evaluated |
| `Min_Views__c` | Number(14,0) | **Yes** | Inclusive lower bound of monthly view bracket |
| `Max_Views__c` | Number(14,0) | **Yes** (blank = unbounded) | Inclusive upper bound; leave blank (`null`) for `Above 10 lakh views` |
| `Calculation_Method__c` | Picklist/Text | **Yes** | Must be exactly `Progressive` or `Flat Tier` |
| `Rate_Basis__c` | Picklist/Text | Recommended | `PER_VIEW` (default if absent) or `PERCENT_REVENUE` |
| `Rate_Per_View__c` | Currency/Number(12,6) | Required when `Rate_Basis__c = PER_VIEW` | Rate paid per single view |
| `Rate_Percent__c` | Percent(5,2) | Required when `Rate_Basis__c = PERCENT_REVENUE` | Percentage of attributable revenue |
| `Currency_Code__c` | Picklist/Text | Recommended | Matches `INR`, `USD`, `EUR`, or `GBP` |
| `Territory_Code__c` | Text(10) | Optional | Exact `Territory__c.Territory_Code__c` override, or blank / `ALL` / `GLOBAL` fallback |
| `Sequence_Order__c` | Number(3,0) | Optional | Explicit ascending sort order |
| `Effective_From__c` | Date | Optional | Start date of rate effectiveness |
| `Effective_To__c` | Date | Optional | End date of rate effectiveness |

---

## Critical Business Decisions Required from Project Owner / Task 1.3

1. **Actual approved financial rates** for the three brackets (`0–1 lakh`, `1 lakh–10 lakh`, `Above 10 lakh`). Task 2.1 contains **zero production rates**.
2. **Calculation methodology:** `Progressive` (marginal slice per bracket) vs `Flat Tier` (single bracket rate applied to entire monthly total). Task 2.1 supports **both**, driven strictly by `Calculation_Method__c`.
3. **Rate basis:** Per-view fixed fee (`PER_VIEW`) vs percentage of revenue (`PERCENT_REVENUE`). Task 2.1 supports **both**.
4. **Currency conversion rule:** If a `Studio__c.Payout_Currency__c` differs from `Licence_Agreement__c.Currency_Code__c` or `Royalty_Tier__mdt.Currency_Code__c`, Task 2.1 currently flags `Line_Status__c = 'Error'` rather than mixing currencies.

---

## Expected Bracket Boundaries (Contiguous)

| Bracket | `Min_Views__c` | `Max_Views__c` | `Sequence_Order__c` |
|---|---:|---:|---:|
| 0–1 lakh views | `0` | `100000` | `1` |
| 1 lakh–10 lakh views | `100001` | `1000000` | `2` |
| Above 10 lakh views | `1000001` | *(blank / null)* | `3` |

*(Task 2.1's progressive cursor algorithm also handles inclusive-boundary definitions such as `0..100000`, `100000..1000000`, `1000000..null` identically without double-counting.)*

# StreamPulse — Task 1.3 Test Results

**Target Org:** `StreamPulseDev3` (`00Dak00001Qt9U8EAJ`)  
**Deploy & Test ID:** `0Afak00000xnkz1CAA` (`22 / 22` total tests PASS, `0` failures)

---

## Coverage for Metadata Provider
| Class | Covered / Total | Coverage % |
|---|---:|---:|
| `StreamPulseRoyaltyRateProvider` | `160 / 169` | **94.7%** |
| `StreamPulseRoyaltyService` | `330 / 359` | **91.9%** |

## Key Verified Test Methods
- `StreamPulseRoyaltyConfigAndBulkTest.testDeployedCustomMetadataTiersAndInactiveFilter` — PASS (`149 ms`): loaded real deployed `Royalty_Tier__mdt` (3 active INR Progressive tiers, ignored inactive USD Flat Tier example) and verified `0 → 0.00`, `100,000 → 10,000.00`, `100,001 → 10,000.08`, `1,000,000 → 82,000.00`, `1,250,000 → 94,500.00`.
- `StreamPulseRoyaltyConfigAndBulkTest.testOverlapInvertedNegativeAndMixedTierRejection` — PASS (`99 ms`): verified rejection of overlapping brackets, inverted `Max < Min`, negative `Rate_Per_View__c`, negative `Rate_Percent__c`, mixed `Progressive`/`Flat Tier`, and brackets after unbounded tiers.
- `StreamPulseRoyaltyServiceTest.testCustomMetadataRowMappingAndTerritoryFallback` — PASS (`107 ms`).
- `StreamPulseRoyaltyServiceTest.testMissingInvalidAndEdgeConfigurations` — PASS (`143 ms`).
- `StreamPulseRoyaltyBatchTest.testMissingCustomMetadataHandledGracefully` — PASS (`1,035 ms`).

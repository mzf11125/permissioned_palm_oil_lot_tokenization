# EUDR 67-Plot Corpus Run (`script/eudr_verifier.py`)

Run against the 67-plot synthetic prototype corpus (`corpus-jrc-rebuilt.geojson`) using `script/eudr_verifier.py` (ruleset `EUDR-2023-1115-ART2-ART9-V3`) with real JRC GFC2020 v4 (10 m COG) and Hansen GFC 2025 v1.13 (`lossyear >= 21`, 30 m) layers plus OpenStreetMap protected areas (`script/layer_protected.geojson`).

**Disclaimer:** The corpus `expected_verdict` labels were derived by construction from the prototype's aggregated Riau forest mask (~0.00075 deg) and earlier thresholds. Agreement below is **not** an independent accuracy measurement.

## Confusion Matrix (67 plots)

Exact agreement: **32 / 67 (47.8%)**

| Construction label \ Verifier V3 | Pass | Review | Fail | Total |
|---|---:|---:|---:|---:|
| **Pass** | 13 | 11 | 1 | 25 |
| **Review** | 2 | 10 | 2 | 14 |
| **Fail** | 1 | 18 | 9 | 28 |
| **Total** | 16 | 39 | 12 | 67 |

## Disagreement Causes

1. **Forest mask resolution**: The prototype corpus labels used an aggregated ~0.00075 deg mask, whereas `script/eudr_verifier.py` reads the 10 m JRC GFC2020 v4 layer directly. Eighteen plots labeled `Fail` had `0 ha` JRC 2020 forest cover alongside post-2020 Hansen loss and routed to `Review` (`hansen_loss_outside_jrc_forest`).
2. **Zero de minimis**: Any post-2020 Hansen loss intersecting the JRC 2020 forest mask now routes to `Fail` rather than `Review`, moving 1 `adjacent_to_loss` and 2 `protected_or_baseline` plots to `Fail`.
3. **Article 9 precision**: One `invalid_geometry` plot (`Pass`) and one `invalid_geometry` plot (`Review`) met the verifier's coordinate precision rule (`check_six_decimals`, allowing trailing-zero floats when at least one coordinate has 6 decimals and none has fewer than 5).

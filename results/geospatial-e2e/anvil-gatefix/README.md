# Geospatial E2E after the merged claim gate fix

Run on a local Anvil node (`--chain-id 31337`, `--port 8545`) using `script/geospatial_e2e.py --network anvil --out-dir results/geospatial-e2e/anvil-gatefix`.

The six test plots in `script/plots.geojson` and their verdicts in `verdicts.json` are produced by the in repo EUDR geospatial verifier (`script/eudr_verifier.py`) against:
- JRC GFC2020 v4 forest mask at 31 Dec 2020 (`doi:10.2905/JRC.3KATEH8`, 10 m)
- Hansen GFC 2025 v1.13 `lossyear >= 21` (30 m)
- OpenStreetMap protected areas (`script/layer_protected.geojson`, ODbL 1.0)
- EUDR Article 9 geometry checks (point allowed <= 4.0 ha, polygon required > 4.0 ha, >= 6 decimal places, valid WGS84 >= 0.01 ha)

No verdict is hand typed. The claim builder reads `geospatialClaimNonces(lotId)` because the gate fix separated the geospatial nonce stream from the generic compliance nonce stream.

## Verdicts and gate outcomes per plot

| plot | category | verdict | reason_codes | claim_status | gate_outcome | retire_status | frozen |
|---|---|---|---|---|---|---|---|
| compliant-000 | compliant | Pass | eudr_clear | success | opened | success | no |
| non_compliant-012 | non_compliant | Pass | eudr_clear | success | opened | success | no |
| boundary_overlap-024 | boundary_overlap | Pass | eudr_clear | success | opened | success | no |
| adjacent_to_loss-040 | adjacent_to_loss | Pass | eudr_clear | success | opened | success | no |
| invalid_geometry-052 | invalid_geometry | Fail | self_intersection | not signed | blocked | reverted | no |
| protected_or_baseline-061 | protected_or_baseline | Review | protected_area_intersection | reverted | blocked | reverted | no |

The three plots `non_compliant-012`, `boundary_overlap-024`, and `adjacent_to_loss-040` returned `Pass` because they have `0.000 ha` JRC 2020 forest cover, so their post 2020 Hansen tree cover loss falls outside the 2020 forest baseline. No plot in this six plot run returned a signed deforestation `Fail`, so Fail freezing (`c_fail_freezes_lot` and `d_fail_blocks_flag_clearing`) is marked `not_triggered` in `findings.csv` and verified in unit tests (`GeospatialGateFixTest`).

## Gate probes (`findings.csv`)

| probe | plot_id | status | revert_reason | gas_used |
|---|---|---|---|---|
| a_non_geospatial_generic_claim | invalid_geometry-052 | reverted | GenericClaimNotAllowed(21) | 31,032 |
| b_retire_flagged_lot | protected_or_baseline-061 | reverted | GeospatialClaimRequired(23) | 47,187 |
| c_fail_freezes_lot | none | not_triggered | n/a | 0 |
| d_fail_blocks_flag_clearing | none | not_triggered | n/a | 0 |

## Gas per step (`gates.csv`)

- `compliant-000` (cold Pass): `transferLot` 155,703, `split` 621,318, `merge` 259,651, `retire` 112,540.
- `non_compliant-012`, `boundary_overlap-024`, `adjacent_to_loss-040` (warm Pass): `transferLot` 111,097, `split` 621,318, `merge` 259,651, `retire` 95,440.
- `invalid_geometry-052` (unsigned Fail) and `protected_or_baseline-061` (Review, claim reverted): `transferLot` 68,073, `split` 43,093, `merge` 43,031, `retire` 47,187 (all reverted with `GeospatialClaimRequired`).

# Geospatial claim gate end to end run

Measured on local anvil on 10 Dec 2026. This is a token layer measurement plus a real data
verdict run, not a new geospatial study. The verifier is the companion Paper B prototype at
`/home/zidan/Documents/Github/thesis-paper/prototype`. That repository was only read. Its README,
REPORT.md, INTEGRATION-REAL-DATA.md and DATA-SOURCES.md were read before the run. Installing its
declared npm dependencies created only gitignored `node_modules` there. No tracked file in the
thesis-paper repo was changed.

## Command

Local anvil (one terminal with `anvil --silent --chain-id 31337 --port 8545`, then):
```
forge build
python3 script/geospatial_e2e.py --network anvil
```
Arbitrum Sepolia, after deploy, also one command:
```
python3 script/geospatial_e2e.py --network arbitrum-sepolia
```
It reads `ARBITRUM_SEPOLIA_RPC_URL`, `PRIVATE_KEY_ADMIN` and the investor addresses from `.env`.
The verifier key is generated on first run and stored only in `.env` and
`~/.config/tawf-secrets/palm-oil-testnet.env`. It is never printed.

Python environment used here: a venv with `web3`, `eth-account`, `pycryptodome`, `eth-abi`,
`eth-utils` and their dependencies. Node >= 20.10 with the companion verifier dependencies
(`npm ci` in the prototype) is needed for `script/geospatial_verdicts.mjs`.

## What the verifier actually evaluated

`script/geospatial_verdicts.mjs` calls `createOracle.evaluate` from the companion prototype with
its committed real layers: Hansen GFC-2025-v1.13 post-2020 loss, JRC GFC2020 v4 forest baseline,
OpenStreetMap protected areas and Natural Earth Indonesia as the supported region. Dataset epoch
1. The age tiles are not configured and the concession layer is not committed (its licence is
UNVERIFIED in DATA-SOURCES.md), so the age limb and the legality limb are not part of these
verdicts. No deliveries were submitted, so the production limb is vacuous.

Signed ruleset id (the keccak of this string is the claim `rulesetEpoch`):
```
EUDR-ID-HONESTY-1.0.0+YIELD:0xa57f5d7e91b8722bd6f149cc39bd4e4ea3c37096e4b8ba18df6d6adf8e6a3856+FOREST:0x05ceef04554c5b5ae381a0d8edd96eded223fe1551a3f0a052a86593811d6126+LOSS:0xb82a28a376ee9bbc0dadbd4635ec75572928f3c2f71555d2e57f1913b72266a0
```

## Six plot results

| plot | GIS verdict | first failing check | claim on chain | gate |
|---|---|---|---|---|
| compliant-000 | Review | protected_area_intersection (JRC GFC2020 v4 forest baseline) | reverted VerdictNotPass | blocked |
| non_compliant-012 | Fail | high_risk_intersection, tree-cover loss 2021 | reverted VerdictNotPass | blocked |
| boundary_overlap-024 | Fail | high_risk_intersection, tree-cover loss 2023 | reverted VerdictNotPass | blocked |
| adjacent_to_loss-040 | Pass | none | success | opened |
| invalid_geometry-052 | Fail | self_intersection (bow-tie) | not signed, rejected before signing | blocked |
| protected_or_baseline-061 | Review | protected_area_intersection (JRC GFC2020 v4 forest baseline) | reverted VerdictNotPass | blocked |

Note: `compliant-000` is Review under the real JRC baseline, the same finding recorded in the
companion `scripts/scenarios.mjs`. The corpus label `compliant` is not the verdict here. Only
`adjacent_to_loss-040` is Pass with these layers.

For every plot the run minted two lots, bound each lot to the plot commitment computed by
`script/geospatial_commit.py`, set `claimRequired` true, built and signed the EIP-712
`GeospatialClaim` (lot, plot commitment, keccak of the verdict string, ruleset epoch, expiry, per
lot one time nonce), submitted it, then attempted `transferLot`, `split` and `merge`. All three
gate operations succeed for the Pass plot and all three revert with `ComplianceClaimRequired` for
the others. Non-Pass claims are signed with their actual verdict and rejected on chain by
`VerdictNotPass`. The invalid geometry plot is refused before any signature is produced.

## Reviewer findings, measured only

Two extra rows are in `anvil/findings.csv` and in `anvil/gates.csv`. No contract was changed.

1. **Generic claim from the same key.** On `non_compliant-012` lot 3, whose Fail geospatial claim
   was rejected, a plain `ComplianceClaim` signed by the same verifier key was accepted by the
   inherited `acceptSignedClaim` and a `transferLot` then succeeded. The gate is opened by any
   signed claim from that key, not only by a geospatial Pass verdict. See test
   `test_finding_generic_claim_opens_flagged_lot`.
2. **Retire is not gated.** On `compliant-000` lot 1, with `claimRequired` true, a Fail/Review
   flagged lot and no accepted claim, `retire(lot, 10)` succeeded. See test
   `test_finding_retire_flagged_lot_succeeds`.

These are observations of the current contract behaviour. They are not fixes and not a security
opinion. Paper line 252 is the line the reviewer flagged; this run only measures its consequence.
The two probe calls are sent without asserting success, so the same one command can be rerun after
`fix/claim-gate` merges to measure the new behaviour. The Solidity tests that assert the current
behaviour will need updating at that point; no contract is changed by this PR.

## Files

- `anvil/verdicts.json` and `anvil/verdicts.csv`: raw verifier output and the reason per plot.
- `anvil/claims.csv`: one row per signed claim, with digest, nonce, expiry, accept status, tx
  hash, gasUsed and revert reason.
- `anvil/gates.csv`: one row per operation, including the two finding probes.
- `anvil/summary.csv`: one row per plot with verdict, reason and gate outcome.
- `anvil/findings.csv`: the two reviewer finding rows.
- `anvil/deployment.json`, `anvil/run.json`: addresses, chain id, domain and full result objects.

`gasUsed` comes from transaction receipts. Reverted transactions were sent with an explicit gas
limit so that a hash and a receipt with gasUsed exist. Revert reasons are decoded custom errors.

## Tests

```
forge build                     # no warnings, only existing forge lint notes
forge test
PYTHONPATH=script /tmp/opencode/palmgeo2e-venv/bin/python -m unittest test.geospatial_claims_test -v
```
The Solidity suite adds `test/unit/GeospatialE2E.t.sol` (7 tests) covering the six real plot
outcomes, the commitment helper against all six real polygons, and the two findings. The Python
suite (12 tests) covers claim fields, EIP-712 digest and signature, one time nonce binding,
expected gate outcomes and the generic claim finding.

## Limits

One machine, one chain, one ruleset id, one signer key, one run set. No age or legality limb, no
concession layer, no TEE, no ZK proof, no bundler and no testnet run in this session. The
Arbitrum Sepolia command is provided but not yet run because the Etherscan/deploy step is pending.
The findings are token layer observations, not claims about the geospatial verifier.

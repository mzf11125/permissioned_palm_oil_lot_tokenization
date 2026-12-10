# Geospatial e2e after the merged claim gate fix

Run on local anvil on 10 Dec 2026 on top of PR 29 merge 91a8d86. The old results in
`results/geospatial-e2e/anvil/` are the before fix run from PR 28 and were left untouched. This
directory is the after fix run.

Command:
```
forge build
anvil --silent --chain-id 31337 --port 8545
python3 script/geospatial_e2e.py --network anvil --out-dir results/geospatial-e2e/anvil-gatefix
```
The six plots and their verdicts are produced by `script/geospatial_verdicts.mjs` from the
companion Paper B verifier with its committed real layers. No verdict is hand typed. The claim
builder now reads `geospatialClaimNonces(lotId)` because the fix separated the geospatial nonce
stream from the generic one. The EIP-712 type and domain are unchanged.

## Before and after per plot

| plot | verdict | claim before | claim after | gate before | gate after | retire before | retire after |
|---|---|---|---|---|---|---|---|
| compliant-000 | Review | reverted VerdictNotPass | reverted VerdictNotPass | blocked | blocked | succeeded | reverted GeospatialClaimRequired |
| non_compliant-012 | Fail | reverted VerdictNotPass | success, lot frozen | blocked | blocked | succeeded | reverted FailVerdictActive |
| boundary_overlap-024 | Fail | reverted VerdictNotPass | success, lot frozen | blocked | blocked | succeeded | reverted FailVerdictActive |
| adjacent_to_loss-040 | Pass | success | success | opened for transfer, split, merge | opened for transfer, split, merge and retire | not attempted | succeeded |
| invalid_geometry-052 | Fail | not signed | not signed | blocked | blocked | not attempted | reverted GeospatialClaimRequired |
| protected_or_baseline-061 | Review | reverted VerdictNotPass | reverted VerdictNotPass | blocked | blocked | succeeded | reverted GeospatialClaimRequired |

The Fail plots are frozen by the accepted Fail verdict. In this run `isLotFrozen` is true for
`non_compliant-012` and `boundary_overlap-024`. Both `unfreeze` and `setClaimRequired(false)` are
refused with `FailVerdictActive` on `non_compliant-012`, gas 23,761 and 28,411.

## Findings before and after

| probe | before | after |
|---|---|---|
| generic claim from the verifier key on a flagged lot | accepted, gate opened, 101,994 gas | refused with `GenericClaimNotAllowed`, 31,032 gas, gate blocked |
| retire of a flagged lot with no geospatial Pass | succeeded, 99,051 gas | refused with `GeospatialClaimRequired`, 47,187 gas |
| Fail verdict freezes the lot | not present | true, `unfreeze` refused with `FailVerdictActive`, 23,761 gas |
| Fail verdict blocks flag clearing | not present | `setClaimRequired(false)` refused with `FailVerdictActive`, 28,411 gas |

## Gas per step

`gates.csv` has one row per transaction with status, gasUsed, tx hash and decoded revert reason.
For the Pass plot gas is transfer 155,703, split 621,318, merge 259,651 and retire 112,540. For
Review and invalid geometry lots the refusals are transfer 68,073 or 72,287, split 43,093, merge
43,031 and retire 47,187. For Fail lots transfer is refused by the freeze check at 28,721, while
split, merge and retire are refused by `FailVerdictActive` at 36,638, 36,576 and 42,732. Gas for a
reverted transaction is the receipt gasUsed with an explicit gas limit so a tx hash exists.

## Files

`verdicts.json`, `verdicts.csv`, `claims.csv`, `gates.csv`, `summary.csv`, `findings.csv`,
`deployment.json` and `run.json` have the same meaning as in the before directory. `summary.csv`
adds `retire_status` and `frozen`. `findings.csv` adds `frozen`.

## Limits

One machine, one anvil chain, one ruleset id, one verifier key, one run set. The age and legality
limbs of the companion verifier remain off, as in the before run. No testnet run in this session.
The e2e command is unchanged apart from the output path, so the same command can be pointed at
Arbitrum Sepolia with `--network arbitrum-sepolia` when that deploy is ready.

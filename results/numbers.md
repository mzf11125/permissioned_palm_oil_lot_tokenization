# Number provenance for paper/main.tex after the claim gate fix

Scope: every empirical or derived number printed in `paper/main.tex`. Paper text was not edited. The
current branch is `fix/claim-gate` at the contract fix. `OLD` is the value printed in the paper,
`NOW` is the value in the regenerated artifact. `SAME` means the artifact literal is unchanged.
`CHANGED` means the paper number is stale. `DERIVED` means no artifact contains the literal, the
value is computed from cited artifact lines. `NOT REPRODUCED` means the historical artifact exists
but this rerun did not repeat the manual experiment.

Regeneration commands (from repo root, one forge command at a time):

```
python3 script/run_benchmarks.py
python3 eval/gas_isolated.py
python3 eval/onboarding_gas.py
FOUNDRY_CONFIG=eval/foundry.toml forge test
forge test
forge test --match-path test/invariant/LotTokenInvariant.t.sol -vv
FOUNDRY_PROFILE=strict forge test --match-path test/invariant/LotTokenInvariant.t.sol -vv
FOUNDRY_CONFIG=eval/foundry.toml forge build --ast --force
FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --forge-build-out results/eval/out --contract <name> --loop 4 --solver-timeout-assertion 0
FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --forge-build-out results/eval/out --contract <name> --solver-timeout-assertion 0
bash script/dry-run-local.sh
```

## 1. Numbers named in the task

| Paper line | Number as printed | Exact artifact file and line | NOW | Status |
|---|---|---|---|---|
| main.tex:161, 238, 240 | 467,360 onboarding gas, ERC-3643 | `results/size.csv:4` field 7; emitted by `test/benchmark/DeploymentGas.t.sol:159-168`, parsed by `script/run_benchmarks.py:84,88,108-121` | 467360 | SAME |
| main.tex:240 | 573,656 isolated onboarding gas | `results/eval/onboarding-gas.txt:23,28` (496471 + 77185), parsed copies `:44-45`; emitted by `eval/test/Onboarding.t.sol:13-14` | 573656 | DERIVED, SAME |
| main.tex:240 | 52,554 isolated onboarding gas, ERC-7518 | `results/eval/onboarding-gas.txt:20`, parsed copy `:43`; emitted by `eval/test/Onboarding.t.sol:12` | 52554 | SAME |
| main.tex:161 | 26,663 onboarding gas, ERC-1400 | `results/size.csv:3` field 7 | 26663 | SAME |
| main.tex:161, 240 | 26,665 onboarding gas, ERC-7518 | `results/size.csv:5` field 7 | 26665 | SAME |
| main.tex:238 | 119,950 gas per identity claim | `results/eval/onboarding-gas.txt:32`, parsed copy `:46`; emitted by `eval/test/Onboarding.t.sol:15` | 119950 | SAME |
| main.tex:27, 240, 258 | 11 to 17 times registration cost | `results/eval/onboarding-gas.txt:44-46` gives 573656 / 52554 = 10.92 and `results/size.csv:4-5` gives 467360 / 26665 = 17.53 | 10.92 to 17.53 | DERIVED, SAME |
| main.tex:145, 244 | 24,576 byte EIP-170 limit | `script/run_benchmarks.py:17` (`EIP170_LIMIT = 24576`), `results/eval/geospatial-claim.txt:56` | 24576 | SAME |
| main.tex:203, 244 | 1,516 bytes added by the binding module | `results/eval/geospatial-claim.txt:55` delta 2506, computed from `:53-54` 18427 - 15921; bytecode from `results/eval/out/GeospatialClaimToken.sol/GeospatialClaimToken.json` and `results/eval/out/ERC3643LotToken.sol/ERC3643LotToken.json` | 2506 | CHANGED |
| main.tex:220 | 16,585 bytes deployed geospatial bytecode | `results/eval/geospatial-claim.txt:53`, build artifact above | 18427 | CHANGED |
| main.tex:214 | 90,973 gas claim registration cold | `results/eval/geospatial-claim.txt:39`, logged by `eval/test/GeospatialClaim.t.sol:359` | 178528 | CHANGED |
| main.tex:190 | 107,423 gas accept signed claim cold, ERC-1155 | `results/gas.csv:9`, also `results/eval/gas-isolated.csv:9` | 109646 | CHANGED |
| main.tex:228 | 47 Halmos checks | `results/eval/halmos.txt:199,207-210` (11+11+14+11); rerun `results/eval/halmos-fix-claim-gate.txt:1099,2198,3300,4399` (11+11+14+11) | 47 | SAME, all pass |
| main.tex:228 | 13 hand picked mutants | `results/eval/halmos.txt:97`, list at `:68-81` | 13 | NOT REPRODUCED, historical manual experiment |
| main.tex:228 | 22 deliberate breaks | `eval/REPORT.md:124` (13 earlier plus 9 extension mutants listed there); `results/eval/halmos.txt:115-121,144-151,177-185,212-218` | 22 | NOT REPRODUCED, historical manual experiment |
| main.tex:228 | Forty regression tests | `paper/REPORT-paper.md:60` (26 Access + 8 Replay + 3 Reentrancy + 2 Fuzz + 1 Onboarding), `eval/REPORT.md:109` | 40 old, 114 current eval suite | REPRODUCIBLE BY COUNT, scope expanded by 9 new tests in `eval/test/GeospatialGateFix.t.sol` |
| main.tex:65, 133, 258 | 320,000 calls per function | `foundry.toml:12-14` (10000 runs x depth 32); rerun `results/eval/invariant-fix-claim-gate/default.txt:4` and `strict.txt:4`, 16 lines each | 320000 per property, 0 reverts in both profiles | SAME |

## 2. Table I, footprint and setup cost (main.tex:157-161)

Source for every cell: `results/size.csv` lines 2 to 5, produced by `python3 script/run_benchmarks.py`
which runs `test/benchmark/DeploymentGas.t.sol` and reads `out/<Contract>.sol/<Contract>.json`.

| Paper line | Metric | OLD 1155 / 1400 / 3643 / 7518 | Artifact field and lines | NOW 1155 / 1400 / 3643 / 7518 | Status |
|---|---|---|---|---|---|
| main.tex:157 | Deployed bytecode bytes | 12,757 / 12,657 / 15,069 / 18,176 | `results/size.csv:2-5` field 3 | 13,604 / 13,504 / 15,921 / 19,038 | CHANGED, all four |
| main.tex:158 | EIP-170 headroom bytes | 11,819 / 11,919 / 9,507 / 6,400 | `results/size.csv:2-5` field 4, equals 24576 minus field 3 | 10,972 / 11,072 / 8,655 / 5,538 | CHANGED, all four |
| main.tex:159 | Token deployment gas | 2,705,553 / 2,684,513 / 3,236,747 / 3,812,175 | `results/size.csv:2-5` field 5 | 2,875,424 / 2,854,364 / 3,407,623 / 3,985,081 | CHANGED, all four |
| main.tex:160 | Full stack deployment gas | 2,705,544 / 2,880,731 / 3,991,663 / 4,698,928 | `results/size.csv:2-5` field 6 | 2,875,415 / 3,050,582 / 4,162,539 / 4,871,834 | CHANGED, all four |
| main.tex:161 | Participant onboarding gas | 0 / 26,663 / 467,360 / 26,665 | `results/size.csv:2-5` field 7 | 0 / 26,663 / 467,360 / 26,665 | SAME |

## 3. Table II, isolated operation gas (main.tex:179-190)

Source for every cell: `results/gas.csv` lines 2 to 9 and 10 to 19, produced by
`python3 script/run_benchmarks.py` from `test/benchmark/GasBenchmark.t.sol`. The cold rows are
duplicated in `results/eval/gas-isolated.csv:2-9`, produced by `python3 eval/gas_isolated.py`.

| Paper line | Operation | OLD 1155 / 1400 / 3643 / 7518 | Artifact line | NOW 1155 / 1400 / 3643 / 7518 | Status |
|---|---|---|---|---|---|
| main.tex:179 | Mint cold, Shape 1 | 187,677 / 325,692 / 291,286 / 196,059 | `results/gas.csv:2` | 187,677 / 325,692 / 291,286 / 196,037 | CHANGED, 7518 only |
| main.tex:180 | Mint warm | 146,971 / 250,786 / 173,988 / 155,353 | `results/gas.csv:10` | 146,971 / 250,786 / 173,988 / 155,331 | CHANGED, 7518 only |
| main.tex:181 | Split cold, Shape 1 | 359,477 / 642,087 / 365,035 / 374,276 | `results/gas.csv:3` | 413,497 / 696,107 / 419,169 / 428,274 | CHANGED, all four |
| main.tex:182 | Split Shape 2 | 567,042 / 1,026,721 / 569,343 / 581,841 | `results/gas.csv:18` | 648,171 / 1,107,850 / 650,586 / 662,949 | CHANGED, all four |
| main.tex:183 | Merge cold, Shape 1 | 166,708 / 271,467 / 178,041 / 190,066 | `results/gas.csv:4` | 166,730 / 271,467 / 182,313 / 190,044 | CHANGED, 1155 / 3643 / 7518 |
| main.tex:184 | Merge Shape 2 | 184,277 / 288,219 / 196,150 / 216,198 | `results/gas.csv:19` | 184,299 / 288,219 / 202,558 / 216,176 | CHANGED, 1155 / 3643 / 7518 |
| main.tex:185 | Retire cold | 70,529 / 82,712 / 99,539 / 85,327 | `results/gas.csv:5` | 74,931 / 87,114 / 103,941 / 89,707 | CHANGED, all four |
| main.tex:186 | Freeze cold | 49,757 / 49,712 / 49,690 / 73,289 | `results/gas.csv:6` | 49,690 / 49,712 / 49,690 / 73,334 | CHANGED, 1155 / 7518 |
| main.tex:187 | Unfreeze cold | 27,785 / 27,852 / 27,829 / 31,375 | `results/gas.csv:7` | 27,807 / 27,785 / 27,829 / 31,375 | CHANGED, 1155 / 1400 |
| main.tex:188 | Transfer verified cold | 67,800 / 118,400 / 149,429 / 89,969 | `results/gas.csv:8` | 69,958 / 120,536 / 151,565 / 92,105 | CHANGED, all four |
| main.tex:189 | Transfer warm | 48,697 / 54,930 / 85,720 / 70,866 | `results/gas.csv:16` | 50,855 / 57,066 / 87,856 / 73,002 | CHANGED, all four |
| main.tex:190 | Accept signed claim cold | 107,423 / 107,504 / 107,412 / 107,539 | `results/gas.csv:9` | 109,646 / 109,705 / 109,745 / 109,762 | CHANGED, all four |

Other gas.csv rows with no printed paper number: warm repeats `results/gas.csv:10-17`, Shape 3
`results/gas.csv:20-21`. They were regenerated in the same run.

## 4. Table III, binding layer (main.tex:214-220)

Source: `results/eval/geospatial-claim.txt:39-46`, a manual transcript of `GEO_TABLE` logs from
`eval/test/GeospatialClaim.t.sol:359-366`. There is no script that writes this txt file.

| Paper line | Metric | OLD | Artifact line | NOW | Status |
|---|---|---|---|---|---|
| main.tex:214 | Claim registration cold | 90,973 | `results/eval/geospatial-claim.txt:39` | 178,528 | CHANGED |
| main.tex:215 | Claim registration warm | 9,373 | `results/eval/geospatial-claim.txt:40` | 11,186 | CHANGED |
| main.tex:216 | Transfer gate enabled | 13,605 | `results/eval/geospatial-claim.txt:42` | 14,085 | CHANGED |
| main.tex:217 | Transfer gate disabled | 13,620 | `results/eval/geospatial-claim.txt:41` | 13,488 | CHANGED, different lot, see note below |
| main.tex:218 | Split gated | 332,221 | `results/eval/geospatial-claim.txt:43` | 560,254 | CHANGED |
| main.tex:219 | Merge gated | 177,593 | `results/eval/geospatial-claim.txt:45` | 178,727 | CHANGED |
| main.tex:220 | Deployed bytecode | 16,585 | `results/eval/geospatial-claim.txt:53` | 18,427 | CHANGED |
| new table rows | Split ungated | not present | `results/eval/geospatial-claim.txt:44` | 253,257 | NEW baseline |
| new table rows | Merge ungated | not present | `results/eval/geospatial-claim.txt:46` | 116,556 | NEW baseline |

The transfer comparison in the paper toggled `claimRequired` on one warmed lot. After the fix a lot
with a stored geospatial claim cannot have its flag cleared, so the ungated baseline now uses a
separate lot with no plot binding. The enabled minus disabled difference is now 597 gas.

## 5. Test, suite and verification counts

| Paper line | Number | Artifact file and line | NOW | Status |
|---|---|---|---|---|
| main.tex:143 | 103 shipped tests | `results/eval/geospatial-claim.txt:70`, `forge test` final line | 103 | SAME |
| main.tex:143 | 38 unit, 16 invariant, 49 benchmark | `test/unit/*.sol` test functions (7+9+10+12), `test/invariant/LotTokenInvariant.t.sol`, `test/benchmark/*.t.sol` (17+32); `paper/REPORT-paper.md:59` | 38 / 16 / 49 | SAME |
| main.tex:143 | 105 eval tests, 96 plus 9 binding, 11 suites | `eval/REPORT.md:14,109`, `results/eval/geospatial-claim.txt:54` in the old commit; current `results/eval/geospatial-claim.txt:69` and `FOUNDRY_CONFIG=eval/foundry.toml forge test` final line | 114, 12 suites | CHANGED, 9 new gap tests added |
| main.tex:65 | nine binding tests | `eval/test/GeospatialClaim.t.sol` (9 test functions) plus `eval/test/GeospatialGateFix.t.sol` (9 new test functions) | 18 | CHANGED |
| main.tex:133 | 10,000 runs, depth 32, 16 functions, five properties | `foundry.toml:12-14`, `test/invariant/LotTokenInvariant.t.sol` invariant functions, `paper/REPORT-paper.md:63-65` | 10000 / 32 / 16 / 5 | SAME |
| main.tex:228 | Halmos 47 checks plus 13 mutants and 22 breaks | see section 1 | 47 pass, 0 fail | SAME for checks, NOT REPRODUCED for mutants and breaks |
| main.tex:228 | Slither run | `results/eval/slither-fix-claim-gate/*.txt` final line, JSON impact counts in same folder | 156 results across 10 entry contracts, 0 High (44 Medium, 73 Low, 23 Informational, 16 Optimization) | NEW rerun, no paper number changed |

## 6. Derived economics and ratios (main.tex:27, 139, 238, 240, 244)

Inputs: `paper/refs-A.bib:373-380` records median base fee 0.137 gwei, ETH USD 1,722.68 on 23
November 2026, peak 22.45 gwei on 20 November, sampled 16 to 23 November 2026. No script computes
the dollar figures; they are hand derived from the cited rates.

| Paper line | Number | Derivation from artifacts | NOW | Status |
|---|---|---|---|---|
| main.tex:139 | 100,000 gas is about 2.4 US cents | 100000 x 0.137e-9 x 1722.68 = USD 0.0236 | 2.36 cents | DERIVED, SAME |
| main.tex:139 | 100,000 gas at peak is about $3.87 | 100000 x 22.45e-9 x 1722.68 = USD 3.866 | $3.87 | DERIVED, SAME |
| main.tex:27, 244 | verdict costs about 2 US cents | old: 90973 x 0.137e-9 x 1722.68 = USD 0.0215; new: 178528 x 0.137e-9 x 1722.68 = USD 0.0421 (`results/eval/geospatial-claim.txt:39`) | about 4 cents | CHANGED |
| main.tex:27, 240 | registration about 11 US cents | 467360 x 0.137e-9 x 1722.68 = USD 0.1103 (`results/size.csv:4`) | 11 cents | DERIVED, SAME |
| main.tex:240 | registration about $18 at peak | 467360 x 22.45e-9 x 1722.68 = USD 18.07 | $18 | DERIVED, SAME |
| main.tex:244 | peak is about 160 times higher | 22.45 / 0.137 = 163.9 | 164 | DERIVED, SAME |
| main.tex:244 | 22.45 gwei peak, 20 November | `paper/refs-A.bib:380` | 22.45 | SAME, external source not regenerated |

## 7. Other numbers in main.tex that are not artifact backed

| Paper line | Number | Source | Status |
|---|---|---|---|
| main.tex:36 | EUDR 2023/1115, 31 December 2020 cutoff | external regulation, cites `eudr2023`, `kothke2023` in `paper/refs-A.bib` | NOT REPRODUCIBLE from repo artifacts |
| main.tex:61, 238, 244 | 41% Indonesian smallholder share | external cite `ostfeld2024`, traced in `paper/REPORT-paper.md:41` | NOT REPRODUCIBLE from repo artifacts |
| main.tex:63 | 30 November 2026, 213 records, fourteen queries | `paper/REPORT-paper.md:44-50` names a `search-log.md` that is absent from this worktree | NOT REPRODUCIBLE |
| main.tex:67, 111 | six sample plots | `script/geospatial_commit.py:17-37` needs external corpus `/home/zidan/Documents/Github/thesis-paper/prototype/data/corpus/corpus.geojson`; commitments in `results/eval/geospatial-plots.json` | PARTIAL, input corpus not in repo |
| main.tex:129 | Solidity 0.8.24, 200 optimizer runs, Cancun | `foundry.toml:5-8` | SAME |
| main.tex:137 | 21,000 base transaction cost | EVM protocol constant, reflected in `results/eval/geospatial-claim.txt:37` | SAME, external protocol constant |
| main.tex:137 | three lot shapes, 2 to 5 children | `script/run_benchmarks.py:184-187`, `test/benchmark/GasBenchmark.t.sol:693-860` | SAME |
| main.tex:82, 91 | steps 1 to 10 in the process figures | `paper/figures/fig-lifecycle.pdf` caption and `paper/main.tex:91` | SAME, descriptive |
| main.tex:248 | ERC Final and Review statuses, closed issue | cached web extracts in `results/eval/web/*.json`; `paper/REPORT-paper.md:64` marks the issue number unverified | NOT REPRODUCIBLE from a script |

## 8. Paper statements made stale by the contract change, not edited here

These are not numbers but the paper owner should know that the text no longer matches the contract:
`main.tex:27, 82, 108, 111, 203, 252, 258, 260` say retirement is ungated, an agent can clear the
flag freely, a generic claim satisfies the gate, and gate setting adds no measurable gas. The fix
gates retirement of flagged lots, blocks flag clearing while a verdict stands, refuses generic
claims on flagged geospatial lots, and the enabled transfer path now costs 597 gas more than the
ungated baseline. `main.tex:50` also says both claim kinds share a nonce; they now have separate
nonce streams.

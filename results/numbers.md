# Number provenance for rewritten paper/main.tex

Scope: every empirical, derived, and parameter number in `paper/main.tex` after the claim gate fix (PR 29), Anvil e2e rerun (PR 30), and paper rewrite (PR 31). `MATCHES` means the paper number equals the current artifact literal. `DERIVED` means computed from cited artifact lines. `EXTERNAL` means a parameter or figure from a cited external source or verifier rule.

## 1. Abstract, Introduction, and Onboarding Ratios

| Paper line | Number as printed | Exact artifact file and line | Artifact value | Status |
|---|---|---|---|---|
| main.tex:26, 191 | 178,528 gas cold verdict | `results/eval/geospatial-claim.txt:39`, `eval/test/GeospatialClaim.t.sol:359` | 178528 | MATCHES |
| main.tex:26, 191 | 11,186 gas warm verdict | `results/eval/geospatial-claim.txt:40`, `eval/test/GeospatialClaim.t.sol:360` | 11186 | MATCHES |
| main.tex:26, 180 | 597 gas transfer gate delta | `results/eval/geospatial-claim.txt:41-42` (`14085 - 13488`) | 597 | DERIVED, MATCHES |
| main.tex:26, 41, 147, 208 | 467,360 gas ERC-3643 onboarding | `results/size.csv:4` field 7, `test/benchmark/DeploymentGas.t.sol:159-168` | 467360 | MATCHES |
| main.tex:26, 41, 208 | 17.53 times in-test onboarding ratio | `results/size.csv:4-5` (`467360 / 26665`) | 17.53 | DERIVED, MATCHES |
| main.tex:26, 208 | 10.92 times isolated onboarding ratio | `results/eval/onboarding-gas.txt:43-45` (`(496471 + 77185) / 52554`) | 10.92 | DERIVED, MATCHES |
| main.tex:208 | 573,656 isolated ERC-3643 onboarding | `results/eval/onboarding-gas.txt:23,28` (`496471 + 77185`) | 573656 | DERIVED, MATCHES |
| main.tex:208 | 52,554 isolated ERC-7518 onboarding | `results/eval/onboarding-gas.txt:20`, parsed copy `:43` | 52554 | MATCHES |
| main.tex:208 | 119,950 gas per identity claim | `results/eval/onboarding-gas.txt:32`, parsed copy `:46` | 119950 | MATCHES |
| main.tex:127, 176 | 21,000 base transaction cost | EVM protocol constant, excluded in `results/eval/geospatial-claim.txt:37` | 21000 | EXTERNAL |
| main.tex:131, 180 | 24,576 byte EIP-170 limit | `script/run_benchmarks.py:17`, `results/eval/geospatial-claim.txt:56` | 24576 | MATCHES |
| main.tex:131 | 9 gas ERC-1155 full-stack delta | `results/size.csv:2` fields 5 and 6 (`2875424 - 2875415`) | 9 | DERIVED, MATCHES |

## 2. Table I, Footprint and Setup Cost (main.tex:143-147)

Source: `results/size.csv:2-5`, produced by `python3 script/run_benchmarks.py`.

| Paper line | Metric | Paper values (1155 / 1400 / 3643 / 7518) | Artifact line | Status |
|---|---|---|---|---|
| main.tex:143 | Deployed bytecode bytes | 13,604 / 13,504 / 15,921 / 19,038 | `results/size.csv:2-5` field 3 | MATCHES |
| main.tex:144 | EIP-170 headroom bytes | 10,972 / 11,072 / 8,655 / 5,538 | `results/size.csv:2-5` field 4 (`24576 - field 3`) | MATCHES |
| main.tex:145 | Token deployment gas | 2,875,424 / 2,854,364 / 3,407,623 / 3,985,081 | `results/size.csv:2-5` field 5 | MATCHES |
| main.tex:146 | Full stack deployment gas | 2,875,415 / 3,050,582 / 4,162,539 / 4,871,834 | `results/size.csv:2-5` field 6 | MATCHES |
| main.tex:147 | Participant onboarding gas | 0 / 26,663 / 467,360 / 26,665 | `results/size.csv:2-5` field 7 | MATCHES |

## 3. Table II, Isolated Operation Gas (main.tex:163-174)

Source: `results/gas.csv:2-19` and `results/eval/gas-isolated.csv:2-9`.

| Paper line | Operation | Paper values (1155 / 1400 / 3643 / 7518) | Artifact line | Status |
|---|---|---|---|---|
| main.tex:163 | Mint (Shape 1, cold) | 187,677 / 325,692 / 291,286 / 196,037 | `results/gas.csv:2` | MATCHES |
| main.tex:164 | Mint (Shape 1, warm) | 146,971 / 250,786 / 173,988 / 155,331 | `results/gas.csv:10` | MATCHES |
| main.tex:165 | Split (Shape 1, cold) | 413,497 / 696,107 / 419,169 / 428,274 | `results/gas.csv:3` | MATCHES |
| main.tex:166 | Split (Shape 2, cold) | 648,171 / 1,107,850 / 650,586 / 662,949 | `results/gas.csv:18` | MATCHES |
| main.tex:167 | Merge (Shape 1, cold) | 166,730 / 271,467 / 182,313 / 190,044 | `results/gas.csv:4` | MATCHES |
| main.tex:168 | Merge (Shape 2, cold) | 184,299 / 288,219 / 202,558 / 216,176 | `results/gas.csv:19` | MATCHES |
| main.tex:169 | Retire (200 kg, cold) | 74,931 / 87,114 / 103,941 / 89,707 | `results/gas.csv:5` | MATCHES |
| main.tex:170 | Freeze (cold) | 49,690 / 49,712 / 49,690 / 73,334 | `results/gas.csv:6` | MATCHES |
| main.tex:171 | Unfreeze (cold) | 27,807 / 27,785 / 27,829 / 31,375 | `results/gas.csv:7` | MATCHES |
| main.tex:172 | Transfer, verified (cold) | 69,958 / 120,536 / 151,565 / 92,105 | `results/gas.csv:8` | MATCHES |
| main.tex:173 | Transfer (warm) | 50,855 / 57,066 / 87,856 / 73,002 | `results/gas.csv:16` | MATCHES |
| main.tex:174 | Accept signed claim (cold) | 109,646 / 109,705 / 109,745 / 109,762 | `results/gas.csv:9` | MATCHES |

## 4. Table III, Geospatial Binding Layer (main.tex:191-195)

Source: `results/eval/geospatial-claim.txt:39-55`, logged by `eval/test/GeospatialClaim.t.sol:359-366`.

| Paper line | Metric | Paper value | Artifact line | Status |
|---|---|---|---|---|
| main.tex:191 | Verdict acceptance (cold / warm) | 178,528 / 11,186 | `results/eval/geospatial-claim.txt:39-40` | MATCHES |
| main.tex:192 | Transfer, gate enabled / disabled | 14,085 / 13,488 | `results/eval/geospatial-claim.txt:41-42` | MATCHES |
| main.tex:193 | Split, gated / ungated | 560,254 / 253,257 | `results/eval/geospatial-claim.txt:43-44` | MATCHES |
| main.tex:194 | Merge, gated / ungated | 178,727 / 116,556 | `results/eval/geospatial-claim.txt:45-46` | MATCHES |
| main.tex:195 | Deployed bytecode (delta over ERC-3643) | 18,427 (2,506) | `results/eval/geospatial-claim.txt:53-55` | MATCHES |

## 5. Test, Invariant, Symbolic, Static, Anvil, and Sepolia E2E Counts

| Paper line | Metric | Artifact source | Artifact value | Status |
|---|---|---|---|---|
| main.tex:131 | 110 shipped tests (11 suites, 45 unit, 16 invariant, 49 benchmark) | `results/eval/geospatial-claim.txt:70`, `forge test` | 110 (11 suites) | MATCHES |
| main.tex:131 | 114 eval tests (12 suites, 9 GeospatialClaimTest, 9 GeospatialGateFixTest) | `results/eval/geospatial-claim.txt:59,63,69`, `FOUNDRY_CONFIG=eval/foundry.toml forge test` | 114 (12 suites) | MATCHES |
| main.tex:45, 125, 202 | 10,000 runs, depth 32, 320,000 calls per invariant, 16 functions, 5 properties, 0 reverts | `foundry.toml:12-14`, `results/eval/invariant-fix-claim-gate/default.txt`, `strict.txt` | 10000 / 32 / 320000 / 16 / 5 / 0 | MATCHES |
| main.tex:202 | 47 backend checks plus 4 base checks (Halmos) | `results/eval/halmos-fix-claim-gate.txt:1099,2198,3300,4399,5490,6579` | 47 + 4 | MATCHES |
| main.tex:202 | 156 Slither findings, 10 entry contracts, 0 High (44 M, 73 L, 23 I, 16 O) | `results/eval/slither-fix-claim-gate/*.json` | 156 / 10 / 0 High | MATCHES |
| main.tex:204 | Pass Anvil E2E receipt gas (transfer 155,703, split 621,318, merge 259,651, retire 112,540) | `results/geospatial-e2e/anvil-gatefix/gates.csv:4-7` | 155703 / 621318 / 259651 / 112540 | MATCHES |
| main.tex:204 | Pass Sepolia E2E receipt gas (transfer 313,537, split 2,734,166, merge 878,427, retire 231,460; warm 215,617 / 133,540) | `results/sepolia/geospatial-e2e/gates.csv:4-7,10,12` | 313537 / 2734166 / 878427 / 231460 | MATCHES |
| main.tex:204 | Sepolia ERC-3643 10-run medians (mint 555,976, transfer 209,020, split 1,473,256, merge 536,218, retire 124,453) | `results/sepolia/scenarios/gas-timing.csv:2,5-7,10` | 555976 / 209020 / 1473256 / 536218 / 124453 | MATCHES |
| main.tex:204 | Post-fix Anvil probes (generic claim 31,032, flagged retire 47,187) | `results/geospatial-e2e/anvil-gatefix/findings.csv:2-3` | 31032 / 47187 | MATCHES |
| main.tex:204 | Post-fix Sepolia probes (generic claim 37,784, flagged retire 41,587) | `results/sepolia/geospatial-e2e/findings.csv:2-3` | 37784 / 41587 | MATCHES |

## 6. External Verifier Parameters, Illustrative Examples, and Regulatory Figures

| Paper line | Number | Source | Status |
|---|---|---|---|
| main.tex:112 | ~30 m Hansen pixel resolution | `hansen2013` (DOI `10.1126/science.1244693`) | EXTERNAL |
| main.tex:96 | `< 6` decimals, `< 0.01 ha` minimum area, `> 4 ha` polygon requirement (Point allowed `<= 4 ha`) | `script/eudr_verifier.py` (`ART9_MIN_DECIMALS = 6`, `MIN_AREA_HA = 0.01`, `ART9_POLYGON_THRESHOLD_HA = 4.0`) | MATCHES |
| main.tex:97-98 | `max(0.1 ha, 5%)` material EUDR deforestation threshold | `script/eudr_verifier.py` (`MATERIAL_MIN_HA = 0.1`, `MATERIAL_FRACTION = 0.05`) | MATCHES |
| main.tex:99 | Any OSM protected area overlap -> Review | `script/eudr_verifier.py` (`script/layer_protected.geojson`) | MATCHES |
| main.tex:94, 99 | Illustrative loss example (`lambda = 0.05`, 1,000 kg -> 950 kg) and worked 1,000 kg batch (400, 350, 250 kg, 600+400 kg, 200 kg) | Shape 1 in `results/gas.csv:2-5` and illustrative arithmetic | DERIVED / ILLUSTRATIVE |
| main.tex:36 | EUDR 2023/1115, 31 December 2020, Art. 2(28) (>4 ha, 6 decimal digits) | `eudr2023` | EXTERNAL |
| main.tex:36 | Regulation 2025/2650, 30 December 2026 and 30 June 2027, Art. 38(2) | `reg20252650` | EXTERNAL |
| main.tex:41 | 41% Indonesian smallholder production share | `ostfeld2024` (Perspective quoting Solidaridad 2023) | EXTERNAL |
| main.tex:123, 127 | Solidity 0.8.24, 200 runs, Cancun, Shapes 1 to 3 | `foundry.toml:5-8`, `test/benchmark/GasBenchmark.t.sol:693-860` | MATCHES |
| main.tex:204 | Sepolia Glamsterdam fork (`activationTime` 1791294816, 6 Oct 2026), EIP-8037 (~77,920/slot: +2,112,848 split, +618,776 merge) | `eth_config`, `eip8037`, `eip8038`, `cast run --quick` (`621,318` Cancun replay) | MATCHES |

## 7. Updated Verifier V3 (Zero De Minimis) and 67-Plot Corpus Run

| Metric | Artifact source | Artifact value | Status |
|---|---|---|---|
| 67-plot corpus run (Pass 16, Review 39, Fail 12; 32/67 exact match, 47.8%) | `results/eudr-corpus/verdicts.csv`, `results/eudr-corpus/README.md` | 16 / 39 / 12 (32/67) | MATCHES |
| Six-plot Anvil V3 rerun (1 Pass: compliant-000; 4 Review: non_compliant-012, boundary_overlap-024, adjacent_to_loss-040, protected_or_baseline-061; 1 unsigned Fail: invalid_geometry-052) | `results/geospatial-e2e/anvil-gatefix/summary.csv:2-7` | 1 Pass / 4 Review / 1 Fail | MATCHES |

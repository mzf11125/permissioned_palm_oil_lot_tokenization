# Paper A Rewrite Report (`paper/REPORT-paper.md`)

- **Venue target:** ICETISI 2027 (Universitas Nasional, Jakarta, 8 to 9 February 2027, `https://icetisi.unas.ac.id/icetisi-2027/`), IEEEtran conference format (`\documentclass[conference]{IEEEtran}`), double-blind review (`main-anon.pdf`), 5 pages base (max 7 pages with 2 extra pages).
- **Measured page count:** 6 pages (`main.pdf` and `main-anon.pdf`).
- **Build checks:** 0 BibTeX warnings, 0 undefined citations/references, 0 `??`, 0 overfull boxes, 0 em/en dashes or semicolons in `main.tex`, anonymous PDF check clean.

## Number-to-Artifact Provenance Table

Every empirical and derived number in `paper/main.tex` maps to `results/numbers.md` and its underlying artifact:

| Number in `paper/main.tex` | Artifact Source |
|---|---|
| Table I bytecode and headroom (`13,604` / `13,504` / `15,921` / `19,038` B) | `results/size.csv:2-5`, `results/numbers.md` Sec. 2 |
| Table I deployment and onboarding gas (`0` / `26,663` / `467,360` / `26,665`) | `results/size.csv:2-5`, `results/numbers.md` Sec. 2 |
| Onboarding ratios (`10.92x` isolated `573,656/52,554`, `17.53x` in-test `467,360/26,665`, `119,950` claim) | `results/eval/onboarding-gas.txt:20,23,28,32`, `results/size.csv:4-5`, `results/numbers.md` Sec. 1 |
| Table II isolated operation gas (Shapes 1, 2, 3) | `results/gas.csv:2-21`, `results/numbers.md` Sec. 3 |
| Table III geospatial module (`178,528` cold, `11,186` warm, `14,085` vs `13,488` transfer, `560,254` vs `253,257` split, `178,727` vs `116,556` merge, `18,427` B / `2,506` B delta) | `results/eval/geospatial-claim.txt:39-56`, `results/numbers.md` Sec. 4 |
| Shipped test suite (`110` tests, `11` suites: `45` unit, `16` invariant, `49` benchmark) | `forge test`, `results/numbers.md` Sec. 5 |
| Eval test suite (`114` tests, `12` suites: incl. `9` `GeospatialClaimTest` + `9` `GeospatialGateFixTest`) | `FOUNDRY_CONFIG=eval/foundry.toml forge test`, `results/numbers.md` Sec. 5 |
| Invariants (`10,000` runs, depth `32`, `320,000` calls/invariant, `16` functions, `5` properties, `0` reverts default and strict) | `foundry.toml:12-14`, `results/eval/invariant-fix-claim-gate/default.txt`, `strict.txt` |
| Halmos (`47` backend checks + `4` base checks) | `results/eval/halmos-fix-claim-gate.txt`, `results/numbers.md` Sec. 5 |
| Slither (`156` results, `10` entry contracts, `0` High, `44` M, `73` L, `23` I, `16` O) | `results/eval/slither-fix-claim-gate/*.json`, `results/numbers.md` Sec. 5 |
| Anvil E2E before/after (`155,703` / `621,318` / `259,651` / `112,540` Pass, `101,994` -> `31,032` generic probe, `99,051` -> `47,187` retire probe) | `results/geospatial-e2e/anvil/*.csv`, `results/geospatial-e2e/anvil-gatefix/*.csv` |
| 41% Indonesian smallholder production share | `ostfeld2024` (DOI `10.3389/fsufs.2024.1398877`, peer-reviewed Perspective quoting Solidaridad 2023) |

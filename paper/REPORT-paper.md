# Report: Paper A Final Draft Benchmark Integration and Compilation

## Summary
- **Document Title:** Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518
- **Format:** IEEEtran conference format (`\documentclass[conference]{IEEEtran}`)
- **Toolchain:** `pdflatex` (TeX Live 2026), `bibtex`, and `cairosvg`
- **Output Artifact:** [`main.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.pdf)
- **Measured Page Count:** Exactly 6 pages (`Pages: 6`), strictly adhering to the 6-page budget limit.
- **Marker Status:** Zero `TODO-HARNESS` and zero `TODO-RESULTS` markers remain.
- **Objectivity Status:** Strict neutrality preserved throughout. Zero claims of a single "best standard", "winner", or universal recommendation.
- **Punctuation Constraints:** 0 semicolons, 0 em-dashes (`---` or `—`), 0 punctuation dashes (` - ` or ` -- `) in prose.

---

## Applied Audit Findings from `audit-A.md` (A1 to A13)
The following audit findings from `/home/zidan/Documents/Github/audit-A.md` were rigorously addressed in [`paper/main.tex`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex) and [`paper/refs-A.bib`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/refs-A.bib):

- **A1 (Invariant volume and counts):** Replaced outdated claims with verified Foundry execution metrics: 10,000 runs of depth 32 per invariant function (320,000 calls per invariant function per standard across 16 invariant functions total, 4 per standard backend, across 5 distinct invariant properties). Reconciled in Abstract, Section IV-B, Section V-C, and number tables.
- **A2 (Real invariant function names and backend distribution):** Listed the five actual invariant function names in Section IV-B and Section V-C: `MassConservation`, `HolderBalancesSumToLotMass`, and `FrozenLotImmovable` run on all four backends; `NoUnverifiedHolderOwnsTokens` runs on ERC-1400, ERC-3643 style (simplified), and ERC-7518 style (simplified); `TotalRetiredAccounting` runs on ERC-1155. Moved unauthorized transfer rejection to the unit and regression suite description.
- **A3-H (Harness compliance overclaims):** Reconciled harness compliance claims against reality: (a) Clarified that ERC-3643 style (simplified) checks on-chain identity presence and a compliance hook without evaluating trusted issuers or claim topic semantics; (b) Clarified that the measured `transferLot` row reflects custodial transfers in simplified backends (89,969 gas in 7518 style vs 149,429 gas in 3643 style), dynamic vouchers were not separately profiled, and no gas savings from vouchers are claimed.
- **A3 (Test suite count breakdown and reentrancy):** Reconciled test suite accounting in Section V and Abstract: 103 Foundry tests comprising 38 unit, 16 invariant, and 49 benchmark tests, supplemented by 40 separate evaluation tests in `eval/test`. Clarified that while reentrancy through ERC-1155 receiver hooks remains possible, mass conservation invariants held across all tested execution modes.
- **A4 (Participant onboarding gas methodology):** Clarified in Abstract and Section V-A that in-harness onboarding measurements (0 for ERC-1155, 26,663 for ERC-1400, 26,665 for ERC-7518 style (simplified), and 467,360 for ERC-3643 style (simplified)) reflect verification mapping updates and contract deployment without claims under shared test harness execution; separately reported isolated transaction onboarding with intrinsic gas (52,555 for ERC-1400, 52,554 for ERC-7518 style (simplified), and 573,656 for ERC-3643 style (simplified) with 119,950 gas per identity claim).
- **A5 (Unprofiled causal claims):** Removed unverified causal assertions ("due to") across Section V-B and replaced them with measured observations and non-profiled attributions ("which we attribute to (not separately profiled)").
- **A6 ("style (simplified)" labeling):** Added explicit "style (simplified)" qualifiers to every mention of ERC-3643 and ERC-7518 in results sentences throughout Abstract, Section V, Section VI, Section VII, and Table I caption, headers, and footnotes.
- **A7 (Mass balance conservation model vs implementation):** Clarified in Section III-C that the benchmark harness strictly enforces the $\lambda = 0$ case (exact mass conservation), reverting any output volume inflation; clarified that Equation (1) with $\lambda > 0$ represents the theoretical processing loss model and is not implemented in smart contracts.
- **A8 (Signed compliance claims scope):** Clarified in Section III-D the exact on-chain cryptographic checks performed: signature recovery against an authorized verifier, timestamp expiration check (`validUntil`), and domain binding (token address and chain ID). Explicitly noted that claim topic semantics and policy matching logic are not evaluated on-chain.
- **A9 (Full-stack deployment cost attribution):** Clarified in Section VII and Section V that ERC-1155 minimizes full-stack deployment gas (2,705,544 gas), while token-only deployment is lowest for ERC-1400 (2,684,513 gas).
- **A10 (Literature search claim softening):** Softened negative literature claim in Section I, referencing the systematic search log executed across OpenAlex and Crossref on 2026-11-30.
- **A11 (Upstream reference audit status):** Stated in Section VI-D and Threats to Validity that the independent audit status of upstream reference implementations remains unverified.
- **A12 (ERC-1400 bib entry and citation):** Restored and cited `@misc{erc1400}` in `paper/refs-A.bib` as `\cite{erc1400}` in Section II-D and Section VI-D, resolving uncommitted references.
- **A13 (Smallholder share):** SUPERSEDED by re-audit M1 below. The 41% and 27% figures are production shares, not area.

---

## Number-to-Source Verification Table

Every numeric value appearing in [`paper/main.tex`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex) is mapped directly to its authoritative project source below:

| Metric / Parameter | Value in `main.tex` | Location in Paper | Authoritative Source File | Source Context / Verification |
| :--- | :--- | :--- | :--- | :--- |
| Indonesian Smallholder Production Share | 41% | Sec. I, Sec. VI-B | `ostfeld2024` (Frontiers Sust. Food Syst. 8:1398877), quoting Solidaridad 2023 | Source text: "in Indonesia smallholders produce 41% of palm oil" (quoted in the re-audit from the fetched article). Production share, not area. |
| Malaysian Smallholder Production Share | 27% | Sec. I | `ostfeld2024`, quoting Solidaridad 2023 | Source text: "stallholders produce 27% of palm oil" in Malaysia. Production share, not area. |
| EUDR Cutoff Date | 31 December 2020 | Sec. I | EUDR Regulation / `kothke2023` | Regulatory deforestation-free baseline cutoff date |
| Search Log Screened Records | 213 records | Sec. I | `search-log.md` | Total records screened across 14 targeted queries (not de-duplicated) |
| Search Log Total Queries | 14 queries | Sec. I | `search-log.md` | Systematic queries S1 through S14 executed on 2026-11-30 |
| Query S1 (ERC-3643) Hits / Screened | 30 hits, 16 screened | Sec. I | `search-log.md` | OpenAlex hits and screened candidate papers |
| Query S2 (ERC-1400) Hits / Screened | 24 hits, 16 screened | Sec. I | `search-log.md` | Identifies single peer-reviewed SoK paper (`luo2026`) |
| Query S3 (ERC-7518) OpenAlex Hits | 0 hits | Sec. I | `search-log.md` | Confirms zero indexed peer-reviewed papers on ERC-7518 |
| Query S5 (Palm Oil Tokenization) Hits | 385 hits, 16 screened | Sec. I | `search-log.md` | Confirms zero standard-level comparative studies in agri-food |
| Query S12 (ERC-1155 Gas) Hits | 117 hits | Sec. I | `search-log.md` | Identifies graph usage paper (`loporchio2026`) |
| ERC-1155 Specification Creation Year | 2018 | Sec. II-A | `ercs/ERCS/erc-1155.md` | EIP header `created: 2018-06-17`, status: Final |
| ERC-1155 Interface ID | 0xd9b67a26 | Sec. II-A | `ercs/ERCS/erc-1155.md` | ERC-165 interface identifier for ERC-1155 |
| ERC-3643 Specification Creation Year | 2021 | Sec. II-B | `ercs/ERCS/erc-3643.md` | EIP header `created: 2021-07-09`, status: Final |
| ERC-7518 Creation Month & Year | September 2023 | Sec. II-C | `ercs/ERCS/erc-7518.md` | EIP header `created: 2023-09-15`, status: Review |
| ERC-1400 GitHub Issue Number & Year | Issue 1411 (opened 2018-09-13, closed 2022-06-11) | Sec. II-D, VI-D | `search-log.md` / `luo2026` / `erc1400` | `gh api repos/ethereum/EIPs/issues/1411`, 3 Dec 2026: created_at 2018-09-13T21:22:51Z, closed_at 2022-06-11T07:09:24Z, state_reason completed |
| EIP-170 Bytecode Limit | 24,576 bytes | Abstract, Sec. V-A | EIP-170 Specification | Maximum deployed contract bytecode limit on EVM |
| Compiler Optimization Runs | 200 runs | Sec. IV-A | `foundry.toml` / `FIXES.md` | Standard Solidity compiler optimization run setting |
| Compiler Solc Version | 0.8.24 | Sec. IV-A | `foundry.toml` / `FIXES.md` | Solc compiler release for Cancun EVM |
| Total Benchmark Test Cases | 103 tests | Abstract, Sec. V | `test/` suite | 38 unit, 16 invariant, 49 benchmark tests |
| Evaluation Regression Test Cases | 40 tests | Sec. V-C | `eval/test/` suite | Access (26), Replay (8), Reentrancy (3), Fuzz (2), Onboarding (1) |
| Invariant Fuzzing Runs per Function | 10,000 runs | Abstract, Sec. IV-B, V-C | `foundry.toml` | Invariant fuzzer run count parameter per test function |
| Invariant Fuzzing Depth | 32 depth | Abstract, Sec. IV-B, V-C | `foundry.toml` | Invariant fuzzer depth parameter |
| Calls per Invariant Function per Standard | 320,000 calls | Abstract, Sec. IV-B, V-C | `foundry.toml` / test run | 10,000 runs * depth 32 |
| Invariant Functions Total | 16 functions | Abstract, Sec. IV-B, V-C | `LotTokenInvariant.t.sol` | 4 invariant test functions across 4 standard backends |
| Distinct Invariant Properties | 5 properties | Abstract, Sec. IV-B, V-C | `LotTokenInvariant.t.sol` | MassConservation, HolderBalancesSumToLotMass, FrozenLotImmovable, NoUnverifiedHolderOwnsTokens, TotalRetiredAccounting |
| ERC-1155 Deployed Bytecode Size | 12,757 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC1155LotToken` |
| ERC-1155 EIP-170 Headroom | 11,819 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 12,757 B |
| ERC-1155 Token Deployment Gas | 2,705,553 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-1155 Full-Stack Deployment Gas | 2,705,544 gas | Table I, Sec. V-A, VII | `results/size.csv` | Full stack deployment gas (standalone contract) |
| ERC-1155 Participant Onboarding Gas | 0 gas | Table I, Sec. V-A, VI-B, VII | `results/size.csv` | Native permissionless onboarding overhead |
| ERC-1400 Deployed Bytecode Size | 12,657 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC1400LotToken` |
| ERC-1400 EIP-170 Headroom | 11,919 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 12,657 B |
| ERC-1400 Token Deployment Gas | 2,684,513 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-1400 Full-Stack Deployment Gas | 2,880,731 gas | Table I, Sec. V-A | `results/size.csv` | Token contract plus mock validator deployment gas |
| ERC-1400 In-Harness Onboarding Gas | 26,663 gas | Table I, Sec. V-A, VI-B, VII | `results/size.csv` | In-harness validator mapping update gas |
| ERC-1400 Isolated Onboarding Gas | 52,555 gas | Sec. V-A, VI-B | `results/eval/onboarding-gas.txt` | Isolated transaction onboarding with intrinsic gas |
| ERC-3643 Deployed Bytecode Size | 15,069 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC3643LotToken` after results regeneration |
| ERC-3643 EIP-170 Headroom | 9,507 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 15,069 B |
| ERC-3643 Token Deployment Gas | 3,236,747 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-3643 Full-Stack Deployment Gas | 3,991,663 gas | Table I, Sec. V-A | `results/size.csv` | Token + Compliance + Identity Registry deployment gas |
| ERC-3643 In-Harness Onboarding Gas | 467,360 gas | Table I, Sec. V-A, VI-B, VII | `results/size.csv` | In-harness OnchainID deployment and registration gas |
| ERC-3643 Isolated Onboarding Gas | 573,656 gas | Sec. V-A, VI-B | `results/eval/onboarding-gas.txt` | Isolated OnchainID deployment (496,471) + registry (77,185) |
| ERC-3643 Identity Claim Gas | 119,950 gas | Sec. V-A | `results/eval/onboarding-gas.txt` | Additional gas per identity claim addition |
| ERC-7518 Deployed Bytecode Size | 18,176 B | Table I, Sec. V-A, VII | `results/size.csv` | Deployed bytecode of `ERC7518LotToken` |
| ERC-7518 EIP-170 Headroom | 6,400 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 18,176 B |
| ERC-7518 Token Deployment Gas | 3,812,175 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-7518 Full-Stack Deployment Gas | 4,698,928 gas | Table I, Sec. V-A, VII | `results/size.csv` | Token contract plus voucher validator deployment gas |
| ERC-7518 In-Harness Onboarding Gas | 26,665 gas | Table I, Sec. V-A, VI-B, VII | `results/size.csv` | In-harness validator mapping update gas |
| ERC-7518 Isolated Onboarding Gas | 52,554 gas | Sec. V-A, VI-B | `results/eval/onboarding-gas.txt` | Isolated transaction onboarding with intrinsic gas |
| `mintLot` Cold (Shape 1: 1,000 kg) | 187,677 / 325,692 / 291,286 / 196,059 | Table I, Sec. V-B | `results/gas.csv` | Isolated transaction gas across 1155 / 1400 / 3643 / 7518 |
| `mintLot` Warm Repeat | 146,971 / 250,786 / 173,988 / 155,353 | Table I | `results/gas.csv` | Warm state repeat invocation gas |
| `split` Cold (Shape 1: 1 to 3 lots) | 359,477 / 642,087 / 365,035 / 374,276 | Table I, Sec. V-B, VII | `results/gas.csv` | 1,000 kg split into 400, 350, 250 kg |
| `split` Cold (Shape 2: 1 to 5 lots) | 567,042 / 1,026,721 / 569,343 / 581,841 | Table I, Sec. V-B, VII | `results/gas.csv` | 5,000 kg split into 5 * 1,000 kg lots |
| `merge` Cold (Shape 1: 2 to 1 lot) | 166,708 / 271,467 / 178,041 / 190,066 | Table I, Sec. V-B | `results/gas.csv` | 600 kg + 400 kg blended into 1,000 kg |
| `merge` Cold (Shape 2: 3 to 1 lot) | 184,277 / 288,219 / 196,150 / 216,198 | Table I | `results/gas.csv` | 3 * 1,000 kg blended into 3,000 kg |
| `retire` Cold (200 kg consumed) | 70,529 / 82,712 / 99,539 / 85,327 | Table I | `results/gas.csv` | Terminal retirement gas |
| `freeze` Cold (Administrative lock) | 49,757 / 49,712 / 49,690 / 73,289 | Table I | `results/gas.csv` | Lot suspension gas |
| `unfreeze` Cold (Administrative unlock) | 27,785 / 27,852 / 27,829 / 31,375 | Table I | `results/gas.csv` | Lot reactivation gas |
| `transferLot` Cold | 67,800 / 118,400 / 149,429 / 89,969 | Table I, Sec. V-B, VI-C | `results/gas.csv` | Custodial transfer to verified recipient |
| `transferLot` Warm Repeat | 48,697 / 54,930 / 85,720 / 70,866 | Table I | `results/gas.csv` | Warm state repeat transfer gas |
| `acceptSignedClaim` Cold (EIP-712) | 107,423 / 107,504 / 107,412 / 107,539 | Table I, Sec. V-B | `results/gas.csv` | Off-chain signed EIP-712 claim ingestion gas |

Note on regenerated results. `results/size.csv`, `results/gas.csv`, and `results/eval/gas-isolated.csv` were regenerated in branch `chore/regen-gas-results` at commit `9621e8f`. The ERC-3643 deployed bytecode is 15,069 B with 9,507 B headroom, token deployment is 3,236,747 gas, and full stack deployment is 3,991,663 gas. `GeospatialClaimToken` is 16,585 B, a 1,516 B delta. The paper uses these regenerated values. The other three token rows and all onboarding values are unchanged.

---

## Style and Verification Audit
- **Prose Style Constraints:** Verified via automated script.
  - Semicolons in prose: 0.
  - Em dashes (`---` or `—`): 0.
  - Punctuation en dashes (`--` or `–`): 0.
  - Punctuation hyphens as dashes: 0.
- **Reference Integrity:**
  - Total cited references: 23.
  - All 23 active citations resolve to entries in `refs-A.bib`.
  - Upstream `erc1400` entry cited in Section II-D and Section VI-D.
- **Compilation Output:** Clean build with 0 errors and 0 unresolved citations.
  ```bash
  cd paper && pdflatex -interaction=nonstopmode main.tex && bibtex main && pdflatex -interaction=nonstopmode main.tex && pdflatex -interaction=nonstopmode main.tex
  ```
- **Page Budget Verification:** `pdfinfo paper/main.pdf | grep Pages` reports `Pages: 6`.

## FINAL-A fixes (2026-12-01)
- Overfull hboxes: added `hyphenat` with the `htt` option so `\texttt` names break, `\sloppy` plus `\emergencystretch=3em` in the preamble, table tabcolsep 1.5pt and 7pt font. `main.log` now has 0 Overfull hboxes over 5pt. Still 6 pages, 0 undefined refs.
- LOC sentence: replaced the unsourced 91/235/293/423 with 414/623/759/815 from the LOC column of `results/size.csv`.
- Hacken figure: removed. A fetch of the Hacken page returned no text I could check, so the paper now says the audit status of the upstream reference code was only partly established.


---

## Re-audit fixes (3 Dec 2026, branch paper-a-fixes, from reaudit-paperA-final.md)

| Finding | Change | Source |
| :--- | :--- | :--- |
| H1 | Dropped `hyphenat` (not in stock TeX Live). `\texttt` is redefined in the preamble with expl3 regex to allow breaks at camelCase, `.`, `/`, `=>` and to set `\hyphenchar` (which is all `hyphenat[htt]` does, per its dtx). Removed `\fussy` so `\sloppy` holds. Clean build: pdflatex, bibtex, pdflatex, pdflatex all exit 0, 6 pages, 0 undefined, one 2.6 pt Overfull in the table, figures still `figure*` full width and full column width. Prose shortened (abstract, search log, contributions, scope paragraph) to fit. | `paper/main.log` |
| M1 | 41% and 27% are shares of production reported by Solidaridad (2023), relayed by Ostfeld and Reiner. | see table above |
| M2 | Claim struct now `<lotId, claimType, value, validUntil, nonce>` plus signature, per-lot single-use nonce, no recipient binding, no data digest. Figure uses `transferLot()`, `retire`, `split()`, `merge()`, `freeze()`. Freeze is lot-level only (the account-level wording was removed). | `src/common/LotTokenBase.sol` (`CLAIM_TYPEHASH`, `acceptSignedClaim`, `_checkClaimGate`), `src/interfaces/ILotToken.sol` |
| M3, M5 | Causes reworded as unprofiled hypotheses ("may reflect", "possibly", "not profiled"). The claim-ingestion sentence now says equal gas holds by construction (shared inherited function). Voucher comparison replaced by "remains untested". Per-lot deployment overhead stated as unmeasured. 18,176 bytes is attributed to our simplified backend. | no new measurement |
| M4 | Threats list now states: shared base class and bookkeeping choices, ERC-1400 facts from issue 1411 and secondary sources, deployment/full-stack/onboarding rows are in-test `gasleft()` deltas and not isolated. Abstract reworded so only operation rows are called isolated transactions. | `script/run_benchmarks.py`, `test/benchmark/DeploymentGas.t.sol` |
| M6 | "opened in 2018, closed in 2022 without a merged EIP"; bib note fixed. | GitHub API, see above |
| L1 | Figure text raised to 6.5 SVG units minimum (effective about 6.6 pt as printed, was about 5 pt), `retire` label no longer crossed by the arrow. SVG edited directly and re-exported with `cairosvg x.svg -o x.pdf` (as `generate_figures.py` does). `generate_figures.py` is stale relative to the committed SVGs and was not run. The `.excalidraw` files are stubs and were not changed. | `paper/figures/*.svg` |
| L2 | fig-standards: removed unmeasured batch claims and "3.2M" label. Now only measured items: lowest full-stack deploy gas (ERC-1155), highest split gas (ERC-1400), highest onboarding gas (ERC-3643), "Optional signed vouchers" for ERC-7518. | `results/size.csv`, `results/gas.csv` |
| L3 | Stale-file note appended to `results/eval/deployment-components.txt`. | `results/size.csv` |
| L4 | ERC-1155 full stack (2,705,544) is 9 gas below token-only (2,705,553) because both are non-isolated in-test deltas. Not changed, noted here. | `results/size.csv` |
| L5 | Warm rows for freeze and unfreeze equal the cold rows, so the cold and warm distinction carries information only for mint, retire, transfer and claim. Noted, no change to the paper. | `results/gas.csv` |
| L6 | 1 to 3 gas difference between `results/eval/gas-isolated.csv` and `results/gas.csv` is a different run. Text says approximately 107,500. No change. | both files |
| L7 | LOC sentence says non-blank lines with shared base and interfaces. | `script/run_benchmarks.py` |
| L8 | README install command without `--no-commit` (tested on forge 1.5.1 in a scratch `git init`, installs forge-std v1.16.2 and OpenZeppelin v5.1.0). | forge run |
| L9 | 71 tracked files under `results/eval/out-iso/` and `results/eval/cache-iso/` untracked, both added to `.gitignore` with `paper/main.bbl|log|blg`. Source kept. | `git ls-files` |
| L10 | Not changed: the paper claims no conformance, and the live ERC-7518 page now lists more required EIPs than the local copy. Status Review is correct on both. | audit |
| Not fixed | No EIP-712 or EIP-170 citation was added (no verified reference at hand). `luo2026`, `loporchio2026` and `dossantos2021` content claims remain NOT CHECKED. | audit |
| L13 | Production readiness sentence in the conclusion hedged (the benchmark does not assess production readiness, Layer-2 cost not measured). fig-standards ERC-7518 bullet 'Cross-chain hooks' changed to 'Token wrapping interop', which is what erc-7518.md describes (token wrapping interoperability, front matter says cross-chain interoperability). | `ercs/ERCS/erc-7518.md` |

## Polish pass (3 Dec 2026, branch paper-a-polish)

- **fig-lifecycle (audit L11):** the retire arrow moved from x=52 to x=84 and its label to its left, so "split() 1 to N lots" now sits under the split loop only and crosses no arrow. Checked at 150 dpi, text still 6.5 SVG units, content unchanged, re-exported with `cairosvg`. Figure stays `width=\columnwidth`, fig-standards stays `width=\textwidth`.
- **Identifier breaks (audit L12):** the expl3 `\texttt` rule now breaks at a case change only when at least 3 characters stand on each side. `tokenId` no longer splits. `TotalRetired` / `Accounting` still breaks at a word boundary with no hyphen character. Extracted text of `HolderBalancesSumToLotMass` and `tokenId` is contiguous.
- **Citations:** `eip712` and `eip170` added to refs-A.bib and cited at the EIP-712 claim struct sentence and the 24,576-byte limit sentence. Both pages were fetched on 2026-12-03 and title, authors, status (Final) and created date (2017-09-12, 2016-11-04) match the entries, so status VERIFIED. EIP-170 page also states the 24,576 byte limit.
- **Author block:** the anonymous block in main.tex was replaced by the author block the owner supplied, nothing else added.
- **Layout:** the title block and two references pushed the paper to 7 pages. Fixed by removing the `\clearpage` before the Conclusion and the `\IEEEtriggeratref{9}` column break (both only forced page breaks, no text deleted, no limitation changed). Result: 6 pages.
- Build: `rm main.pdf main.log`, then pdflatex, bibtex, pdflatex, pdflatex with `-halt-on-error`, all exit 0, 6 pages, 0 undefined, one Overfull of 2.57 pt. No change under src, test, eval, script, foundry.toml or results.
- 2026-12-07 refs task: cited references raised from 17 to 34 (9 new in refs-A.bib, 8 previously uncited now cited), paper stays at 6 pages. See refs-report.md in the scratchpad.

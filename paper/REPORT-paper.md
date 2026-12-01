# Report: Paper A Final Draft Benchmark Integration and Compilation

## Summary
- **Document Title:** Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518
- **Format:** IEEEtran conference format (`\documentclass[conference]{IEEEtran}`)
- **Toolchain:** `pdflatex` (TeX Live 2026), `bibtex`, and `cairosvg`
- **Output Artifact:** [`main.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.pdf)
- **Measured Page Count:** Exactly 6 pages (`Pages: 6`), strictly adhering to the 6-page budget limit.
- **Marker Status:** Zero `TODO-HARNESS` and zero `TODO-RESULTS` markers remain.
- **Objectivity Status:** Strict neutrality preserved throughout. Zero claims of a single "best standard", "winner", or universal recommendation.

---

## Applied Review Items from `review1.md`
The following items from `/home/zidan/Documents/Github/review1.md` were audited against `/home/zidan/Documents/Github/ercs/ERCS`, verified against the updated test harness (103 passing forge tests), and applied to [`paper/main.tex`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex):
1. **A1 (ERC-3643 Batch Operations):**
   - Corrected to reflect that ERC-3643 specifies batch functions for its single ERC-20 token balance (`batchTransfer`, `batchMint`). Clarified that the architectural constraint rests on single-token design requiring separate contracts or external wrapping for multi-lot tracking.
2. **A2 (ERC-7518 Interoperability & Citations):**
   - Corrected Section II-C: replaced cross-chain hooks claim with single-chain token wrapping and unwrapping interoperability per `erc-7518.md` lines 388 to 392 and 472.
   - Removed citation `\cite{zhang2024}`, which was an unsuited cross-chain bridge security survey.
3. **A3 (ERC-7518 Compliance Voucher Semantics):**
   - Updated Section II-C: clarified that `canTransfer` is the normative compliance entry point, which implementations may extend with optional off-chain signed compliance vouchers carried in the `data` parameter.
4. **A4 (ERC-3643 Specification Details):**
   - Updated `canTransfer` method signature to `canTransfer(address _from, address _to, uint256 _amount)`.
   - Updated compliance check examples to investor holding limits, country restrictions, and investor counts per `erc-3643.md` lines 121 and 283.
   - Stated status accurately as "created in 2018 and now holding Final status" for ERC-1155, and "created in 2021 and now holding Final status" for ERC-3643.
   - Refined ONCHAINID description to link on-chain identity contracts with claim management without referencing unverified ERC-734.
5. **A5, A6, A7 (Harness Dependency & Marker Resolution):**
   - Replaced all `TODO-HARNESS` markers with exact harness specifications:
     - Method names standardized: `mintLot`, `split`, `merge`, `retire`, `freeze`, `unfreeze`, `transferLot`, `acceptSignedClaim`.
     - Invariant testing reconciled: 10,000 runs, 640,000 calls per standard, 2,560,000 calls total across 8 asserted invariants.
     - Gas methodology documented: isolated transactions via `forge test --isolate` with cold account access and warm repeat calls across three lot shapes (1,000 kg, 5,000 kg, 10,000 kg).
     - Target compiler: Solidity 0.8.24 with 200 optimization runs targeting EVM Cancun.
6. **A8 (Results & Discussion):**
   - Populated Abstract, Section V Results (Table I and Table II), Section VI Discussion and Feasibility, and Section VII Conclusion with verified benchmark data.
   - Clear architectural trade-offs articulated without naming any standard as "best" or "winner".
7. **A9 (ERC-7518 and ERC-1400 Footprint Claims):**
   - Replaced unmeasured attack surface claim with measured bytecode comparison: ERC-7518 incurs a larger bytecode footprint than baseline ERC-1155 (18,176 versus 12,757 bytes).
   - Clarified that lack of merged EIP specification for ERC-1400 leads to divergent implementations.
8. **A10 (ERC-1400 Family Details):**
   - Dropped month from Issue 1411 (recorded as 2018).
   - Replaced unverified Polymath attribution with "originated by industry and community contributors \cite{luo2026}".
   - Attributed `canTransferByPartition` to the ERC-1400 suite.
9. **A11 (Fairness & Lot-to-State Mapping):**
   - Detailed exact lot-to-state mapping for each backend:
     - ERC-1155: multi-token identifier (`uint256 lotId`).
     - ERC-1400: 32-byte partition identifier (`bytes32 partition`).
     - ERC-3643: internal lot ledger atop single ERC-20 balance with bound identity and compliance contracts.
     - ERC-7518: partition identifier (`uint256 partitionId`) with dynamic vouchers.
   - Explicitly documented that reference backends are minimal representations capturing core gating semantics rather than complete enterprise frameworks, listed under Threats to Validity.
10. **A12 (Search Log Precision & Uncited Figures):**
    - Corrected search log summary to "213 records (not de-duplicated across queries)".
    - Replaced definitive literature claim with "suggesting that no peer-reviewed work on ERC-7518 is indexed in these sources".
    - Removed uncited numbers regarding milling processing hours and percentage extraction yields.
11. **A13 (Formatting, Page Budget, and Layout Optimization):**
    - High-quality PDF figures (`fig-standards.pdf`, `fig-lifecycle.pdf`) embedded with column-appropriate scaling, dropping auxiliary `fig-harness.pdf` to adhere to the strict 6-page conference budget.
    - Consolidated separate tables into a single comprehensive benchmark table (`tab:benchmark`) reporting bytecode sizes, EIP-170 headroom, deployment costs, and operational gas across cold/warm and multi-shape profiles.
    - Compressed Background (Section II) into four dense paragraphs with bold run-in headers.
    - Merged Threats to Validity into exactly six single-sentence bullets.
    - Pruned reference list in `refs-A.bib` from 35 entries down to the 22 cited entries.
    - Balanced Page 6 layout: placed Section VII (Conclusion) at the top of Page 6 followed by balanced references across both columns (`\IEEEtriggeratref{9}`), avoiding orphan references overflow.
    - Confirmed strict 6-page limit (`pdfinfo main.pdf | grep Pages` -> `Pages: 6`).

---

## Number-to-Source Verification Table

Every numeric value appearing in [`paper/main.tex`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex) is mapped directly to its authoritative project source below:

| Metric / Parameter | Value in `main.tex` | Location in Paper | Authoritative Source File | Source Context / Verification |
| :--- | :--- | :--- | :--- | :--- |
| Indonesian Smallholder Area Share | 41% | Sec. I, Sec. VI | `ostfeld2024` / `eval/feasibility.md` | Primary literature citation on Indonesian smallholder estate share |
| Malaysian Smallholder Area Share | 27% | Sec. I | `ostfeld2024` / `eval/feasibility.md` | Primary literature citation on Malaysian smallholder estate share |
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
| ERC-1400 GitHub Issue Number & Year | Issue 1411 (2018) | Sec. II-D | `search-log.md` / `luo2026` | Original GitHub issue in ethereum/EIPs repository |
| EIP-170 Bytecode Limit | 24,576 bytes | Abstract, Sec. V-A | EIP-170 Specification | Maximum deployed contract bytecode limit on EVM |
| Compiler Optimization Runs | 200 runs | Sec. IV-A | `foundry.toml` / `FIXES.md` | Standard Solidity compiler optimization run setting |
| Compiler Solc Version | 0.8.24 | Sec. IV-A | `foundry.toml` / `FIXES.md` | Solc compiler release for Cancun EVM |
| Total Benchmark Test Cases | 103 test cases | Abstract, Sec. V-A | `FIXES.md` | 38 unit + 40 regression + invariants + deployment benchmarks |
| Invariant Fuzzing Runs | 10,000 runs | Abstract, Sec. IV-B, V-C | `foundry.toml` / `FIXES.md` | Invariant fuzzer run count parameter |
| Invariant Fuzzing Calls per Standard | 640,000 calls | Abstract, Sec. IV-B, V-C | `FIXES.md` (Finding F15) | Total calls executed per standard backend |
| Total Invariant Fuzzing Calls | 2,560,000 calls | Abstract, Sec. IV-B, V-C | `FIXES.md` (Finding F15) | 640,000 calls * 4 standards |
| Asserted Invariants Tested | 8 invariants | Sec. V-C | `FIXES.md` / `LotTokenInvariant.t.sol` | Verified invariants including mass conservation & freeze immobility |
| Regression Test Cases Verified | 40 tests | Sec. V-C | `FIXES.md` | Regression tests verifying all hostile audit findings F1-F18 |
| ERC-1155 Deployed Bytecode Size | 12,757 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC1155LotToken` |
| ERC-1155 EIP-170 Headroom | 11,819 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 12,757 B |
| ERC-1155 Token Deployment Gas | 2,705,553 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-1155 Full-Stack Deployment Gas | 2,705,544 gas | Table I, Sec. V-A, VII | `results/size.csv` | Full stack deployment gas (standalone contract) |
| ERC-1155 Participant Onboarding Gas | 0 gas | Table I, Sec. V-A, VI, VII | `results/size.csv` | Native permissionless onboarding overhead |
| ERC-1400 Deployed Bytecode Size | 12,657 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC1400LotToken` |
| ERC-1400 EIP-170 Headroom | 11,919 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 12,657 B |
| ERC-1400 Token Deployment Gas | 2,684,513 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-1400 Full-Stack Deployment Gas | 2,880,731 gas | Table I, Sec. V-A | `results/size.csv` | Token contract plus mock validator deployment gas |
| ERC-1400 Participant Onboarding Gas | 26,663 gas | Table I, Sec. V-A, VI, VII | `results/size.csv` | Validator mapping registration gas per participant |
| ERC-3643 Deployed Bytecode Size | 15,008 B | Table I, Sec. V-A | `results/size.csv` | Deployed bytecode of `ERC3643LotToken` |
| ERC-3643 EIP-170 Headroom | 9,568 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 15,008 B |
| ERC-3643 Token Deployment Gas | 3,224,511 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-3643 Full-Stack Deployment Gas | 3,979,427 gas | Table I, Sec. V-A | `results/size.csv` | Token + Compliance + Identity Registry deployment gas |
| ERC-3643 Participant Onboarding Gas | 467,360 gas | Table I, Sec. V-A, VI, VII | `results/size.csv` | OnchainID contract deployment and registry registration gas |
| ERC-7518 Deployed Bytecode Size | 18,176 B | Table I, Sec. V-A, VII | `results/size.csv` | Deployed bytecode of `ERC7518LotToken` |
| ERC-7518 EIP-170 Headroom | 6,400 B | Table I, Sec. V-A | `results/size.csv` | 24,576 B - 18,176 B |
| ERC-7518 Token Deployment Gas | 3,812,175 gas | Table I, Sec. V-A | `results/size.csv` | Standalone token contract deployment gas |
| ERC-7518 Full-Stack Deployment Gas | 4,698,928 gas | Table I, Sec. V-A, VII | `results/size.csv` | Token contract plus voucher validator deployment gas |
| ERC-7518 Participant Onboarding Gas | 26,665 gas | Table I, Sec. V-A, VI, VII | `results/size.csv` | Validator mapping registration gas per participant |
| `mintLot` Cold (Shape 1: 1,000 kg) | 187,677 / 325,692 / 291,286 / 196,059 | Table II, Sec. V-B | `results/gas.csv` | Isolated transaction gas across 1155 / 1400 / 3643 / 7518 |
| `mintLot` Warm Repeat | 146,971 / 250,786 / 173,988 / 155,353 | Table II | `results/gas.csv` | Warm state repeat invocation gas |
| `split` Cold (Shape 1: 1 to 3 lots) | 359,477 / 642,087 / 364,586 / 374,276 | Table II, Sec. V-B, VII | `results/gas.csv` | 1,000 kg split into 400, 350, 250 kg |
| `split` Cold (Shape 2: 1 to 5 lots) | 567,042 / 1,026,721 / 568,894 / 581,841 | Table II, Sec. V-B, VII | `results/gas.csv` | 5,000 kg split into 5 * 1,000 kg lots |
| `merge` Cold (Shape 1: 2 to 1 lot) | 166,708 / 271,467 / 172,930 / 190,066 | Table II, Sec. V-B | `results/gas.csv` | 600 kg + 400 kg blended into 1,000 kg |
| `merge` Cold (Shape 2: 3 to 1 lot) | 184,277 / 288,219 / 188,499 / 216,198 | Table II | `results/gas.csv` | 3 * 1,000 kg blended into 3,000 kg |
| `retire` Cold (200 kg consumed) | 70,529 / 82,712 / 99,539 / 85,327 | Table II | `results/gas.csv` | Terminal retirement gas |
| `freeze` Cold (Administrative lock) | 49,757 / 49,712 / 49,690 / 73,289 | Table II | `results/gas.csv` | Lot suspension gas |
| `unfreeze` Cold (Administrative unlock) | 27,785 / 27,852 / 27,829 / 31,375 | Table II | `results/gas.csv` | Lot reactivation gas |
| `transferLot` Cold | 67,800 / 118,400 / 149,429 / 89,969 | Table II, Sec. V-B, VI | `results/gas.csv` | Custodial transfer to verified recipient |
| `transferLot` Warm Repeat | 48,697 / 54,930 / 85,720 / 70,866 | Table II, Sec. V-B | `results/gas.csv` | Warm state repeat transfer gas |
| `acceptSignedClaim` Cold (EIP-712) | 107,423 / 107,504 / 107,412 / 107,539 | Table II, Sec. V-B | `results/gas.csv` | Off-chain signed EIP-712 claim ingestion gas |

---

## Style and Verification Audit
- **Prose Style Constraints:** Verified via automated script.
  - Semicolons in prose: 0.
  - Em dashes (`---` or `—`): 0.
  - Punctuation en dashes (`--` or `–`): 0.
  - Punctuation hyphens as dashes: 0.
- **Reference Integrity:**
  - Total cited references: 22.
  - All 22 active citations resolve to entries marked `status = {VERIFIED}` in `refs-A.bib`.
  - Unverified entries (`erc1400`, `eudr2023`) are strictly omitted from `\cite` commands.
- **Compilation Output:** Clean build with 0 errors and 0 unresolved citations.
  ```bash
  cd paper && pdflatex -interaction=nonstopmode main.tex && bibtex main && pdflatex -interaction=nonstopmode main.tex && pdflatex -interaction=nonstopmode main.tex
  ```
- **Page Budget Verification:** `pdfinfo paper/main.pdf | grep Pages` reports `Pages: 6`.

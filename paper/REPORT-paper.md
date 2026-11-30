# Report: Paper A Draft Compilation and Figures Integration (Workstream W4)

## Summary
- **Document Title:** Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518
- **Format:** IEEEtran conference format (`\documentclass[conference]{IEEEtran}`)
- **Toolchain:** `pdflatex` (TeX Live 2026), `bibtex`, and `cairosvg`
- **Output Artifact:** [`main.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.pdf) (298,539 bytes)
- **Measured Page Count:** Exactly 6 pages (`Pages: 6`), strictly adhering to the 6-page budget limit.

## Figures Integration
Paper A includes three print-safe black and white / grayscale vector figures placed in [`paper/figures/`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/):
1. **Fig. 1: Architectural Comparison Across Standards (`fig-standards`)**
   - Files: [`fig-standards.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.pdf), [`fig-standards.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.svg), [`fig-standards.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.excalidraw)
   - Layout: Two-column width float (`\begin{figure*}[t]`, width `0.88\textwidth`) placed in Section II.
   - Contents: Structured comparison of ERC-1155, ERC-1400, ERC-3643, and ERC-7518 detailing token standards, multi-lot support, identity gating, compliance evaluation, and administrative freezing.
2. **Fig. 2: Palm Oil Lot Lifecycle State Machine (`fig-lifecycle`)**
   - Files: [`fig-lifecycle.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.pdf), [`fig-lifecycle.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.svg), [`fig-lifecycle.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.excalidraw)
   - Layout: Single-column float (`\begin{figure}[htbp]`, width `0.98\columnwidth`) placed in Section III.
   - Contents: State machine covering Mint, Split, Merge, Custodial Transfers, Administrative Freeze, and Terminal Retirement, coupled with the mass balance conservation rule.
3. **Fig. 3: Unified Benchmark Harness Architecture (`fig-harness`)**
   - Files: [`fig-harness.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.pdf), [`fig-harness.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.svg), [`fig-harness.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.excalidraw)
   - Layout: Single-column float (`\begin{figure}[htbp]`, width `0.98\columnwidth`) placed in Section IV.
   - Contents: Unified Foundry harness architecture showing property-based invariant fuzzing (10,000 runs), the shared `ILotToken` wrapper interface, four concrete backend targets, and standardized metric outputs (`gas.csv`, `size.csv`, `REPORT.md`).
4. **Figure Catalog:**
   - Cataloged with section numbers and full captions in [`paper/figures/README.md`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/README.md).

## Section Inventory
1. **Abstract:** Includes placeholder tokens `[TODO-RESULTS-GAS]`, `[TODO-RESULTS-BYTECODE]`, and `[TODO-RESULTS-INVARIANTS]` pending completion of the Foundry benchmark harness.
2. **Section I (Introduction and Gap):**
   - Details palm oil supply chain characteristics: Fresh Fruit Bunch (FFB) perishability, crude palm oil extraction mills, storage bulking, refining, and international export.
   - Highlights smallholder significance (41% of Indonesian and 27% of Malaysian production, cited from Ostfeld and Reiner 2024).
   - Frames regulatory and certification pressures: EUDR plot geolocation and deforestation-free verification, alongside RSPO supply chain custody models (Identity Preserved, Segregated, and Mass Balance).
   - Incorporates precise findings from `erc-palm-oil-research/lit/search-log.md`:
     - Query S1 (ERC-3643 T-REX): 30 OpenAlex hits, 16 screened, 0 peer-reviewed papers.
     - Query S2 (ERC-1400): 24 hits, 16 screened, 1 peer-reviewed paper (Luo et al. 2026 SoK on RWA tokenization).
     - Query S3 (ERC-7518): 0 hits on OpenAlex, Crossref returned only unrelated records, demonstrating that peer-reviewed literature does not exist.
     - Query S5 (palm oil tokenization): 385 OpenAlex hits, 16 screened, 0 papers comparing token standards.
     - Query S12 (ERC-1155 gas efficiency): 117 hits, only Loporchio et al. 2026 graph analysis, no gas comparison vs security token standards.
     - Total records screened: 213 across PRISMA search strings S1 to S14.
   - Formalizes three literature gaps: Gap G1 (no security token evaluations for commodities), Gap G2 (lack of formal lot transformation and invariant models), and Gap G3 (deficit of empirical gas and footprint benchmarks).
   - Explicitly bounds scope to the token execution layer, consuming external compliance as signed cryptographic claims while strictly excluding on-chain GIS, satellite processing, oracles, or hardware enclaves.
3. **Section II (Background on the Four Standards):**
   - ERC-1155: Multi Token Standard (Radomski et al., Final status, 2018).
   - ERC-3643: T-REX Security Token Standard (Lebrun et al., Final status, 2021).
   - ERC-7518: Dynamic Compliant Interop Security Token (Abhinav et al., Review status in header, created 2023-09-14).
   - ERC-1400: Partitioned security token suite (Polymath / community, GitHub Issue 1411 in ethereum/EIPs, closed, not merged as formal EIP; cited via Luo et al. 2026).
   - Integrated Fig. 1 summarizing the comparative architectural matrix.
4. **Section III (Palm Oil Lot Lifecycle Model):**
   - Physical palm oil mapping across plantation harvest, mill extraction, storage bulking, refining, and export.
   - Five formal state transitions: `mint`, `split`, `merge`, `retire`, and `freeze`.
   - Formal mass balance conservation invariant: $\sum_{j=1}^{N} q_{\text{out}, j} \le \sum_{i=1}^{M} q_{\text{in}, i} \times (1-\lambda)$, with exact conservation $\sum q_{\text{out}} = \sum q_{\text{in}}$ for non-processing logistical operations.
   - Signed external compliance claim schema $\mathcal{C} = \langle \text{lotId}, \text{subject}, \text{claimTopic}, \text{validUntil}, \mathcal{H}_{\text{data}}, \sigma \rangle$ verified via ECDSA on-chain.
   - Integrated Fig. 2 illustrating state machine transitions and physical supply chain stages.
5. **Section IV (Benchmark Harness Design):**
   - Fairness principle: identical inputs, identical test vectors, and unified `ILotToken` wrapper interface.
   - Invariant testing framework: Foundry property-based fuzzing with 10,000 iterations per rule (conservation of mass, unauthorized transfer rejection, freeze immutability).
   - Gas measurement methodology: cold versus warm storage isolation under EIP-2929, zero-to-nonzero storage allocation profiling, and consignment batch amortization curves.
   - Integrated Fig. 3 detailing harness component interactions.
6. **Section V (Results Stub):**
   - Lists target artifacts: `results/gas.csv`, `results/size.csv`, and `REPORT.md`.
   - Dedicated stub subsections for gas consumption, bytecode footprint, and invariant outcomes.
7. **Section VI (Discussion and Feasibility Stub):**
   - Outlines trade-off dimensions: deployment overhead versus operational amortization, contract size and EIP-170 limits, implementation complexity, and supply chain tier fit.
8. **Section VII (Conclusion):**
   - Summarizes evaluation framework and anticipated empirical deliverables.

## Style and Verification Audit
- **Prose Style Constraints:** Verified via automated script.
  - Semicolons in prose: 0.
  - Em dashes (`---` or `—`): 0.
  - Punctuation en dashes (`--` or `–`): 0.
  - Punctuation hyphens: 0.
- **Reference Integrity:**
  - Total cited references: 23.
  - All 23 citations resolve to entries marked `status = {VERIFIED}` in `refs-A.bib`.
  - Unverified entries (`erc1400`, `eudr2023`) are strictly omitted from `\cite` commands.

## Commands to Reproduce
From the paper directory `/home/zidan/Documents/Github/erc-lot-benchmark/paper`:
```bash
pdflatex -interaction=nonstopmode main.tex
bibtex main
pdflatex -interaction=nonstopmode main.tex
pdflatex -interaction=nonstopmode main.tex
pdfinfo main.pdf | grep Pages
```

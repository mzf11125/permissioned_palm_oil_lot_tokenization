# Report: Paper A Draft Compilation (Workstream W4)

## Summary
- **Document Title:** Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518
- **Format:** IEEEtran conference format (`\documentclass[conference]{IEEEtran}`)
- **Toolchain:** `pdflatex` (TeX Live 2026) and `bibtex`
- **Output Artifact:** `main.pdf` (210,919 bytes)
- **Measured Page Count:** Exactly 6 pages (`Pages: 6`), strictly adhering to the 6-page budget limit.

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
   - Comparative architectural summary provided in Table I.
4. **Section III (Lot Lifecycle Model):**
   - Physical palm oil mapping across plantation harvest, mill extraction, storage bulking, refining, and export.
   - Five formal state transitions: `mint`, `split`, `merge`, `retire`, and `freeze`.
   - Formal mass balance conservation invariant: $\sum_{j=1}^{N} q_{\text{out}, j} \le \sum_{i=1}^{M} q_{\text{in}, i} \times (1-\lambda)$, with exact conservation $\sum q_{\text{out}} = \sum q_{\text{in}}$ for non-processing logistical operations.
   - Signed external compliance claim schema $\mathcal{C} = \langle \text{lotId}, \text{subject}, \text{claimTopic}, \text{validUntil}, \mathcal{H}_{\text{data}}, \sigma \rangle$ verified via ECDSA on-chain.
   - Strict architectural boundary isolating the token contract from geospatial and satellite computation.
5. **Section IV (Benchmark Harness Design):**
   - Fairness principle: identical inputs, identical test vectors, and unified `ILotToken` wrapper interface.
   - Invariant testing framework: Foundry property-based fuzzing with 10,000 iterations per rule (conservation of mass, unauthorized transfer rejection, freeze immutability).
   - Gas measurement methodology: cold versus warm storage isolation under EIP-2929, zero-to-nonzero storage allocation profiling, and consignment batch amortization curves.
6. **Section V (Results Stub):**
   - Lists target artifacts: `results/gas.csv`, `results/size.csv`, and `REPORT.md`.
   - Dedicated stub subsections for gas consumption, bytecode footprint, and invariant outcomes.
7. **Section VI (Discussion and Feasibility Stub):**
   - Outlines trade-off dimensions: deployment overhead versus operational amortization, contract size and EIP-170 limits, implementation complexity, and supply chain tier fit.
8. **Section VII (Conclusion):**
   - Summarizes evaluation framework and anticipated empirical deliverables.

## Style and Verification Audit
- **Prose Style Constraints:** Checked via automated verification script.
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

# Workstream W4: Paper A Draft Report

## What is Done
1. Initialized `/home/zidan/Documents/Github/erc-lot-benchmark/paper` directory on git branch `write-a`.
2. Created `refs-A.bib` in the paper directory containing 35 references, with unverified entries excluded from active citations.
3. Authored the full LaTeX conference paper draft in `main.tex` following the IEEEtran conference format:
   - Abstract with `[TODO-RESULTS]` placeholders.
   - Section I (Introduction and Gap) citing PRISMA search log metrics (S1, S2, S3, S5, S12; 213 screened records), establishing Gaps G1, G2, G3, and delineating supply chain context (Ostfeld & Reiner 2024 smallholder data).
   - Section II (Background on Standards) covering ERC-1155 (Final), ERC-3643 (Final), ERC-7518 (Review status from spec header), and ERC-1400 (Polymath Issue 1411 / Luo et al. 2026).
   - Section III (Lot Lifecycle Model) formalizing mint, split, merge, retire, freeze, mass balance invariant, and signed compliance claims, explicitly excluding on-chain GIS, satellite processing, and oracles.
   - Section IV (Benchmark Harness Design) describing fairness principles, the unified `ILotToken` interface, invariant fuzzing, and gas measurement protocols.
   - Sections V, VI, and VII structured as clean stubs awaiting benchmark harness outputs (`results/gas.csv`, `results/size.csv`, and `REPORT.md`).
4. Successfully compiled `main.pdf` using `pdflatex` and `bibtex`. The document is exactly 6 pages (`Pages: 6`), strictly matching the target page budget.
5. Verified prose style: 0 semicolons, 0 em dashes, and 0 punctuation dashes in prose.
6. Verified citation validity: all 23 cited references resolve to verified Crossref/EIP records.

## What is Measured vs Assumed
- **Measured:**
  - PDF page count: Exactly 6 pages (`Pages: 6`).
  - Search log record counts from `erc-palm-oil-research/lit/search-log.md` (queries S1 to S14, 213 total records screened).
  - Specification metadata from local markdown checkouts (`status: Final` for ERC-1155 and ERC-3643; `status: Review` for ERC-7518).
- **Assumed / Pending Harness Run:**
  - Execution gas values, deployment costs, bytecode sizes, and invariant test pass counts are designated as `[TODO-RESULTS]` stubs and will be populated once the Foundry harness produces `results/gas.csv`, `results/size.csv`, and root `REPORT.md`.

## Commands to Reproduce
```bash
cd /home/zidan/Documents/Github/erc-lot-benchmark/paper
pdflatex -interaction=nonstopmode main.tex
bibtex main
pdflatex -interaction=nonstopmode main.tex
pdflatex -interaction=nonstopmode main.tex
pdfinfo main.pdf | grep Pages
```

## Open Problems
- Awaiting execution artifacts from the proto-A agent (workstream W1): `results/gas.csv`, `results/size.csv`, and test run summaries to populate Section V and the quantitative discussion in Section VI.

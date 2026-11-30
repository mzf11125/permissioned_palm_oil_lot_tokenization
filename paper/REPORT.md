# Workstream W4: Paper A Draft Report

## What is Done
1. Created Paper A vector figures in `/home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/`:
   - `fig-lifecycle.svg`, `fig-lifecycle.pdf`, `fig-lifecycle.excalidraw` (single column lifecycle state machine and mass balance conservation rule).
   - `fig-standards.svg`, `fig-standards.pdf`, `fig-standards.excalidraw` (double column architectural comparison matrix across ERC-1155, ERC-1400, ERC-3643, and ERC-7518).
   - `fig-harness.svg`, `fig-harness.pdf`, `fig-harness.excalidraw` (single column unified Foundry harness architecture).
2. Generated `paper/figures/README.md` cataloging each figure, its target section, caption, and dimensions.
3. Included all three figures in `paper/main.tex` with captions:
   - Fig. 1 (`fig-standards.pdf`) in Section II.
   - Fig. 2 (`fig-lifecycle.pdf`) in Section III.
   - Fig. 3 (`fig-harness.pdf`) in Section IV.
4. Compiled `paper/main.pdf` using `pdflatex` and `bibtex`. The compiled PDF is exactly 6 pages (`Pages: 6`), strictly matching the page budget.
5. Audited and verified prose style: 0 semicolons, 0 em dashes, and 0 punctuation dashes.
6. Verified citation validity: all 23 active citations in `main.tex` resolve to verified entries in `refs-A.bib`.

## What is Measured vs Assumed
- **Measured:**
  - PDF page count: Exactly 6 pages (`Pages: 6`).
  - Generated figure vector dimensions: `fig-standards` (7.0 in / double column), `fig-lifecycle` (3.5 in / single column), `fig-harness` (3.5 in / single column).
  - Search log record counts from `erc-palm-oil-research/lit/search-log.md` (queries S1 to S14, 213 total records screened).
  - Specification metadata from local markdown checkouts (`status: Final` for ERC-1155 and ERC-3643; `status: Review` for ERC-7518).
- **Assumed / Pending Harness Run:**
  - Operational gas numbers, bytecode measurements, and test outcomes will be inserted into Section V from `results/gas.csv`, `results/size.csv`, and root `REPORT.md`.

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
- None for the draft and figures. Ready to receive empirical data from `results/gas.csv` and `results/size.csv` when populating Section V.

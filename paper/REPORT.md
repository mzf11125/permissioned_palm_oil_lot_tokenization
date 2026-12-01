# Workstream W4: Paper A Draft Report

## What is Done
1. Reviewed `/home/zidan/Documents/Github/review1.md` and applied items A1 to A7 and A9 to A12 to `/home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex`:
   - Verified all specification details against `/home/zidan/Documents/Github/ercs/ERCS` (`erc-1155.md`, `erc-3643.md`, `erc-7518.md`).
   - Corrected ERC-3643 batch capabilities (`batchTransfer`, `batchMint`), `canTransfer` parameter signature, and compliance examples.
   - Refined ERC-7518 interoperability description to single-chain token wrapping/unwrapping and compliance vouchers to optional parameters.
   - Dropped unrelated citation `zhang2024`.
   - Clarified ERC-1400 origin (Issue 1411 in 2018), removed unverified author attributions, and attributed `canTransferByPartition` to the ERC-1400 suite.
   - Added `TODO-HARNESS` markers for pending harness updates (A5, A6, A7), while documenting the backend lot-to-state mapping (A11).
   - Removed uncited operational percentages and corrected search log summary statements (A12).
   - Skipped A8 (results) as instructed, keeping clean stubs.
2. Recompiled `paper/main.pdf` using `pdflatex` and `bibtex`. The document is **exactly 6 pages** (`Pages: 6`).
3. Audited and verified prose style: 0 semicolons, 0 em dashes, and 0 punctuation dashes.
4. Audited and verified citation validity: all 22 active citations in `main.tex` resolve to verified entries in `refs-A.bib`.

## What is Measured vs Assumed
- **Measured:**
  - PDF page count: Exactly 6 pages (`Pages: 6`).
  - Search log record counts from `erc-palm-oil-research/lit/search-log.md` (queries S1 to S14, 213 records screened, not de-duplicated).
  - Specification metadata from local markdown checkouts (`status: Final` for ERC-1155 and ERC-3643; `status: Review` for ERC-7518).
  - Bytecode footprint numbers: ERC-1155 (11,258 bytes) versus ERC-7518 (14,704 bytes).
- **Assumed / Pending Harness Run:**
  - Updated operational gas numbers, compiler EVM version confirmations, and invariant fuzz run counts are marked with `TODO-HARNESS` stubs.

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
- Awaiting updated harness artifacts from the benchmark owner to resolve the `TODO-HARNESS` markers in Section IV and populate Section V.

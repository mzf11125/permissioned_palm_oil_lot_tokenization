# Paper A: Figures Documentation

This directory contains vector graphics (PDF for LaTeX inclusion) and editable source files (SVG and Excalidraw) for Paper A (*Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518*).

All figures are rendered in print-safe black and white and grayscale following IEEE formatting standards. Text sizes are calibrated to remain at or above the IEEE 7 pt minimum threshold when printed.

---

## Figure Catalog

### 1. `fig-lifecycle` (Lot Lifecycle State Transitions and Mass Balance Model)
- **Files**:
  - Vector PDF: [`fig-lifecycle.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.pdf)
  - Editable SVG: [`fig-lifecycle.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.svg)
  - Excalidraw Source: [`fig-lifecycle.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-lifecycle.excalidraw)
- **Target Section**: Section III (Palm Oil Lot Lifecycle Model)
- **Width**: Single column (3.5 inches / 252 pt)
- **Caption Text**:
  > State machine and physical transformation flows for palm oil lot tokens. Initial lot creation occurs upon mill extraction through `mintLot`, binding an immutable parcel and delivery metadata hash. Active lots undergo custodial transfers gated by signed compliance claims, split operations into child consignments, and merge operations into certified blends under the mass balance conservation invariant. Non-compliant lots transition to a suspended state via `freezeLot`, while processed or exported lots reach a terminal burn state via `retireLot`.

---

### 2. `fig-standards` (Architectural Comparison of Candidate Token Standards)
- **Files**:
  - Vector PDF: [`fig-standards.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.pdf)
  - Editable SVG: [`fig-standards.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.svg)
  - Excalidraw Source: [`fig-standards.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-standards.excalidraw)
- **Target Section**: Section II (Background on the Four Standards)
- **Width**: Double column (7.0 inches / 504 pt)
- **Caption Text**:
  > Architectural comparison of four candidate Ethereum token standards evaluated for commodity lot traceability. ERC-1155 provides an efficient multi-token baseline without native transfer restrictions. ERC-1400 organizes balances into partition tranches with pre-transfer inspection hooks. ERC-3643 enforces institutional permissioning via on-chain identity registries and modular compliance engines on an ERC-20 foundation. ERC-7518 extends ERC-1155 with dynamic semi-fungible partitions, off-chain signed compliance vouchers, and administrative locking.

---

### 3. `fig-harness` (Unified Benchmark and Invariant Testing Harness Architecture)
- **Files**:
  - Vector PDF: [`fig-harness.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.pdf)
  - Editable SVG: [`fig-harness.svg`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.svg)
  - Excalidraw Source: [`fig-harness.excalidraw`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/figures/fig-harness.excalidraw)
- **Target Section**: Section IV (Benchmark Harness Design)
- **Width**: Double column (7.0 inches / 504 pt)
- **Caption Text**:
  > Architecture of the unified Foundry benchmark harness. A property-based invariant fuzzing suite executes 10,000 iterations to verify mass conservation, unauthorized transfer rejection, and freeze immutability. An abstraction layer exposes an identical `ILotToken` wrapper interface and supplies standardized test vectors across four concrete backends (`ERC1155LotToken`, `ERC1400LotToken`, `ERC3643LotToken`, and `ERC7518LotToken`), outputting gas receipts, bytecode headroom measurements, and verification logs.

---

## Technical Specifications
- **Color Profile**: Grayscale / black and white (0% chroma, print-safe for IEEE monochrome publications).
- **Typography**: Helvetica, Arial, and Courier monospace. Primary headers 8 to 8.5 pt bold, body text 6.5 to 7.5 pt, ensuring full legibility above 7 pt at printed publication scale.
- **Formats Delivered**: Direct vector PDF for LaTeX `\includegraphics` inclusion, standard SVG, and editable JSON `.excalidraw`.

## Regenerating the two data model figures

`fig-data-model` mirrors the Solidity structures in `LotTokenBase` and `GeospatialClaimToken`. `fig-claim-flow` shows the signed verdict path from the external verifier to the three gated lifecycle calls.

```
PATH=/home/linuxbrew/.linuxbrew/bin:$PATH /tmp/opencode/diagram-venv/bin/python paper/figures/data_model.py
/usr/bin/python3 paper/figures/claim_flow.py
```

The first command uses erdantic and pygraphviz from the diagram venv and Graphviz at `/home/linuxbrew/.linuxbrew/bin/dot`. CairoSVG is provided by `/usr/bin/python3` and converts both SVGs to PDF. Both figures use black and gray only and are placed at column width. The claim flow uses 8 pt body text and 9 pt title text. The entity diagram uses erdantic terminal entities to keep its 8 pt labels above 7 pt after scaling to column width.

The process flow figure replaces the older lifecycle figure. It is generated the same way as the claim flow:

```
/usr/bin/python3 paper/figures/process_flow.py
```

It is placed at paper width with source font sizes from 7 pt to 9 pt, so no scaling reduces legibility. Light boxes are outside token tracking, gray boxes are on chain, and the dashed arrow marks the prior signed EUDR verdict consumed at the claim gate.

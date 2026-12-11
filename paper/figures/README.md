# Paper Figures

All diagrams in `paper/main.tex` and `paper/main-anon.tex` are native TikZ (`\usepackage{tikz}`), typeset directly with the paper's `newtxtext`/`newtxmath` Times fonts using the shared `\tikzset` styles in the preamble of `paper/main.tex`.

- `fig-process-flow.tex`: Full-width process flow (`figure*`) showing Lane A (off-chain physical supply chain), Lane B (on-chain token lifecycle), the Freeze exception state, and the off-chain EUDR geospatial verifier.
- `fig-claim-flow.tex`: Single-column signed verdict flow (`figure`) showing the external geospatial layer, cross-boundary signed claim, and on-chain claim gate.

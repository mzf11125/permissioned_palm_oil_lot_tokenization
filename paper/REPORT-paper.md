# Report: Paper A Draft Review Revisions and Compilation (Workstream W4)

## Summary
- **Document Title:** Benchmarking Ethereum Token Standards for Palm Oil Lot Traceability: A Comparative Evaluation of ERC-1155, ERC-1400, ERC-3643, and ERC-7518
- **Format:** IEEEtran conference format (`\documentclass[conference]{IEEEtran}`)
- **Toolchain:** `pdflatex` (TeX Live 2026), `bibtex`, and `cairosvg`
- **Output Artifact:** [`main.pdf`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.pdf) (297,414 bytes)
- **Measured Page Count:** Exactly 6 pages (`Pages: 6`), strictly adhering to the 6-page budget limit.

## Applied Review Items from `review1.md`
The following items from `/home/zidan/Documents/Github/review1.md` were audited against `/home/zidan/Documents/Github/ercs/ERCS` and applied to [`paper/main.tex`](file:///home/zidan/Documents/Github/erc-lot-benchmark/paper/main.tex):
1. **A1 (ERC-3643 Batch Operations):**
   - Corrected line 87 to reflect that ERC-3643 specifies batch functions for its single ERC-20 token balance (`batchTransfer`, `batchMint`). Clarified that the limitation rests on lacking multi-id partitioning within a single contract instance rather than missing batching capability.
2. **A2 (ERC-7518 Interoperability & Citations):**
   - Corrected Section II-C: replaced cross-chain hooks claim with single-chain token wrapping and unwrapping interoperability per `erc-7518.md` lines 388 to 392 and 472.
   - Removed citation `\cite{zhang2024}`, which was a cross-chain bridge security survey unsuited to ERC-7518 specification text.
3. **A3 (ERC-7518 Compliance Voucher Semantics):**
   - Updated Section II-C: clarified that `canTransfer` is the normative compliance entry point, which implementations may extend with optional off-chain signed compliance vouchers carried in the `data` parameter, with application-defined schema.
4. **A4 (ERC-3643 Specification Details):**
   - Updated `canTransfer` method signature to `canTransfer(address _from, address _to, uint256 _amount)`.
   - Updated compliance check examples to investor holding limits, country restrictions, and investor counts per `erc-3643.md` lines 121 and 283.
   - Stated status accurately as "created in 2018 and now holding Final status" for ERC-1155, and "created in 2021 and now holding Final status" for ERC-3643.
   - Refined ONCHAINID description to "linking an on-chain identity contract with cryptographic claim management", removing unverified references to ERC-734.
5. **A5, A6, A7 (Harness Dependency & Marker Placement):**
   - Added explicit `TODO-HARNESS` markers for pending harness regeneration:
     - Section IV-A: added `[TODO-HARNESS: Verify unified interface method names against regenerated harness]` and `[TODO-HARNESS: Confirm EVM target and compiler configuration from updated harness run]` (noting Solidity 0.8.24 with 200 runs on EVM Cancun).
     - Section IV-B: updated `isLotFrozen(lotId)` check and added `[TODO-HARNESS: Reconcile exact fuzz run count, depth D, and total calls from regenerated invariant suite]`.
     - Section IV-C: added `[TODO-HARNESS: Gas methodology details pending updated harness run]`, describing current fresh-state measurement across single and batch operations.
     - Section III-B: updated lot quantity formalization to $Q_k \in \mathbb{N}$ (discrete integer kilograms).
     - Section III-D: updated signature specification to EIP-712 structured typed data signed with ECDSA: $\sigma = \text{Sign}_{sk_{\text{verifier}}}(\text{EIP712}(\mathcal{C}_{\text{payload}}))$.
6. **A8 (Results):** Skipped as instructed, maintaining clean stubs for Section V and VI awaiting updated harness output.
7. **A9 (ERC-7518 and ERC-1400 Footprint Claims):**
   - Replaced unmeasured attack surface claim with measured bytecode comparison: ERC-7518 incurs a larger bytecode footprint than baseline ERC-1155 (14,704 versus 11,258 bytes).
   - Replaced unverified engineering burden statement with "because ERC-1400 has no merged EIP specification, implementations diverge across real world asset deployments \cite{luo2026}".
8. **A10 (ERC-1400 Family Details):**
   - Dropped month from Issue 1411 (recorded as 2018).
   - Replaced unverified Polymath attribution with "originated by industry and community contributors \cite{luo2026}".
   - Attributed `canTransferByPartition` to the ERC-1400 suite.
9. **A11 (Fairness & Lot-to-State Mapping):**
   - Added an explicit paragraph in Section IV-A detailing how each backend maps physical lots to smart contract state:
     - ERC-1155: multi-token identifier (`uint256 lotId`).
     - ERC-1400: 32-byte partition identifier (`bytes32 partition`).
     - ERC-3643: internal lot ledger atop the single ERC-20 token balance with bound identity and compliance contracts.
     - ERC-7518: partition identifier (`uint256 partitionId`) with configurable compliance parameters.
10. **A12 (Search Log Precision & Uncited Figures):**
    - Corrected search log summary to "213 records (not de-duplicated across queries)".
    - Replaced definitive literature claim with "suggesting that no peer-reviewed work on ERC-7518 is indexed in these sources".
    - Removed uncited numbers regarding milling processing hours and percentage extraction yields in Section I and Section III-A.
11. **A13 (Formatting & Space Management):**
    - Inlined the ERC-1155 balance mapping display equation to text.
    - Streamlined physical supply chain stages in Section III-A.
    - Compacted introductory supply chain narrative while preserving all citations (`ostfeld2024`, `pratamevia2025`, `palevi2026`, `kothke2023`).

## Style and Verification Audit
- **Prose Style Constraints:** Verified via automated script.
  - Semicolons in prose: 0.
  - Em dashes (`---` or `—`): 0.
  - Punctuation en dashes (`--` or `–`): 0.
  - Punctuation hyphens: 0.
- **Reference Integrity:**
  - Total cited references: 22.
  - All 22 active citations resolve to entries marked `status = {VERIFIED}` in `refs-A.bib`.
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

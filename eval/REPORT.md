# EVAL-A report: hostile review of the Paper A benchmark

Reviewer: agent EVAL-A (did not build the harness). Target: erc-lot-benchmark at main e9b280d. Branch for this work: eval-a. Only eval/ and results/eval/ were written. src and test were not edited.
> Update 4 Dec 2026. This report records the first review and its findings F1 to F18, all fixed since (FIXES.md). The sections at the end, "Security and edge case test suites", add the later test work. The counts in the Reproduction section below are the counts at the time of the first review.

Companion files: fairness-audit.md, threat-model.md, feasibility.md. Raw data in results/eval.

## Bottom line
The numbers in results/gas.csv and size.csv reproduce exactly. They do not support a ranking of standards. The back ends differ in how much checking and bookkeeping the harness author wrote, several are weaker than their real standards, the gas is measured in a way that understates state changing cost, and the security properties claimed as verified are bypassable through each standard's own native functions. Paper A may report the measurements as a harness characterisation. It may not name a best standard.

## Reproduction (measured)
- Rerun of script/run_benchmarks.py in a scratch copy: gas.csv and size.csv identical to the committed files.
- Shipped tests: 38 unit tests pass. 16 invariants pass, each 10,000 runs, 320,000 calls.
- My tests: 105 pass (eval/test). Command: `FOUNDRY_CONFIG=eval/foundry.toml forge test`
- Isolated transaction gas: `python3 eval/gas_isolated.py` writes results/eval/gas-isolated.csv.
- Slither 0.11.6: raw JSON in results/eval/slither. It needed a fresh venv because the installed slither was broken (module missing).

## Findings by severity

### Critical
- F1 Anyone can freeze or unfreeze any lot on all four back ends (LotTokenBase.freeze has no access control). A regulator freeze can be undone by anyone. Test FINDING_anyoneCanFreezeAndUnfreeze.
- F2 Anyone can mint any mass with any origin hash on ERC-1155, ERC-1400 and ERC-7518. Minting 2^256-1 once permanently blocks all later minting through overflow of totalActiveMass. ERC-3643 is the only protected back end, which distorts every comparison of "compliance". Tests FINDING_anyoneCanMint, FINDING_mintMaxMassBricksMinting.
- F3 The benchmarked "unverified holder blocked" property is bypassable on ERC-7518 through the inherited safeTransferFrom and safeBatchTransferFrom, which never call the validator. Test FINDING_7518_safeTransferFromBypassesVerification.

### High
- F4 ERC-3643 back end: ERC-20 transfer and transferFrom ignore lot freeze and do not update the per lot ledger, so the two ledgers diverge and a later retire underflows. Test FINDING_3643_erc20Transfer.
- F5 ERC-1400: redeemByPartition burns a frozen lot and leaves lot.mass and totalActiveMass unchanged. The shipped MassConservation invariant compares counters and metadata only, so it cannot see this. Owner issueByPartition inflates balances beyond lot mass. Tests FINDING_1400_redeemByPartition, FINDING_1400_ownerIssue.
- F6 The unified interface hides these differences. Gas columns compare different semantics (fairness-audit.md section 3).
- F7 Gas methodology (resolved for the gas figures): the earlier run used one test transaction, which made setup slots warm and dirty and understated costs. The current results/gas.csv reports cold rows that equal results/eval/gas-isolated.csv (unfreeze 27,785 to 31,375) plus separate warm repeat rows, and the retire ranking is 1155 < 1400 < 7518 < 3643 in both. Paper section IV also promises batch sizes 1, 5, 10, 20, which do not appear in gas.csv (not re-verified).
- F8 Compliance claims gate nothing. No transfer, split, merge or retire reads the claim. The paper text says transfers consume claims. The harness records one hash per lot, overwrites it on each new claim, does not store expiry, drops it on merge and copies it on split.

### Medium
- F9 ERC-3643 identity is presence of an OnchainID address. No trusted issuers, no claim topics, no signature check, zero claims passes. Compliance never evaluates country or holder cap. freezePartialTokens is inert. This makes 3643 cheaper than a conformant deployment, so its transfer cost is a lower bound.
- F10 ERC-3643 benchmark adds a per lot ledger that the standard does not have, contradicting Table I of the paper ("requires separate contracts"). The column measures a hybrid.
- F11 ERC-7518: voucher path is dead code (transferLot passes empty data), vouchers have no nonce, expiry or token binding, usedVouchers is never written, forceTransfer is the inverse of the spec text, payout and wrapping are missing. The live spec page now defines an EIP-712 ComplianceAuthorization with nonce and verifyingContract, which this harness does not follow.
- F12 The 7518 and 1400 gas gaps are largely bookkeeping choices (double freeze flags, partition arrays, redundant checks in _update). The 3643 split and merge cost is lower than ERC-1400 and ERC-7518 (and no longer lower than ERC-1155) because that back end emits no events and calls no compliance hook on those operations.
- F13 Revoked verification does not stop retire, split or merge (1400, 3643). Frozen addresses can still split on 3643 but not on 7518.
- F14 Deployment cost and LOC are not comparable. Token only deployment ignores registry, compliance, validators and per participant OnchainIDs. Full stack (results/size.csv): 2.71M, 2.88M, 3.99M, 4.70M gas. Onboarding one participant, isolated transactions (results/eval/onboarding-gas.txt): 0, 52.6k, 573.7k (plus 120k per claim), 52.6k gas. The size.csv onboarding column is a separate measurement: 0, 26.7k, 467.4k, 26.7k gas.

### Low
- F15 REPORT.md overstated invariant volume. The current run has 16 invariants at 320,000 calls each. The claim that no frozen lot invariant exists is wrong. invariant_FrozenLotImmovable exists in test/invariant/LotTokenInvariant.t.sol.
- F16 Paper draft inconsistencies with the harness: EVM Paris versus cancun in foundry.toml, method names splitLot, mergeLots, transferLotWithClaim versus split, merge, transferLot, "freezeLot(lotId, true)".
- F17 Slither: no true positives. Every reported item is a false positive, low value or style (triage table in threat-model.md). It did not detect F1 to F5. Details in threat-model.md.
- F18 Reentrancy through ERC-1155 receiver hooks is possible (retire, split, transfer, freeze and mint re-entry succeeded) but accounting invariants held in every mode tried. No receiver hooks exist on 1400 and 3643.

### Checks that passed (protections that hold)
Cross back end, cross chain id, same contract and cross lot claim replay are rejected. High s, compact and bad length signatures are rejected. Zero mass mint, zero child split, zero retire, double split, duplicate id merge, frozen lot merge and split overflow all revert. Sequence fuzz (256 runs x 40 steps) kept holder balances equal to lot mass on all four. Exact conservation held for random 3 way splits and merges (256 runs). A same chain id fork would accept replays.

## Paper A claims

| Claim (source) | Verdict | Why |
|---|---|---|
| All four back ends execute "the exact same business logic semantics" (paper IV.A) | UNSUPPORTED | Section 3 of fairness-audit.md. Different mint authority, different native entry gating, grafted ledger on 3643 |
| Gas table (REPORT.md) is a measurement of the standards | PARTIAL | Reproducible, but single sample, warm dirty slots, and gaps are mostly wrapper choices |
| ERC-1155 and ERC-7518 are cheapest for mint, ERC-3643 cheapest for split and merge | PARTIAL | Order of mint, split, merge, freeze, unfreeze and transfer survives isolation. The 3643 split and merge lead exists because it skips events and hooks |
| Retire ranking 1400 < 1155 < 3643 < 7518 | UNSUPPORTED | Isolated order is 1155 < 1400 < 7518 < 3643 |
| ERC-3643 transfer cost is due to dual balance tracking and compliance calls | PARTIAL | Plausible and consistent with code, but the dual ledger is a harness artifact and the identity depth is understated |
| ERC-1400 split cost is due to iterative partition creation | PARTIAL | True mechanism, but the partition registry arrays are harness choices |
| Claim ingestion costs the same on all standards, so crypto overhead is standard independent | PARTIAL | True but tautological: one shared inherited function |
| Invariants verify mass conservation | PARTIAL | They check counters and metadata, not holder balances. Holds only for the ILotToken path |
| Invariants verify frozen lot immovability and total restriction of unverified actors | SUPPORTED | invariant_FrozenLotImmovable exists in test/invariant/LotTokenInvariant.t.sol and is included in the 16 invariant run. Separate bypass findings F3, F4, F5 remain |
| Bytecode and headroom are comparable across standards | PARTIAL | Token contract only, with 3643 and 7518 simplified. Real headroom would be smaller for them |
| ERC-7518 has Review status, ERC-3643 and ERC-1155 are Final | SUPPORTED | Local ERCS headers read. The live 7518 page text differs from the local copy and its live status is UNKNOWN. 3643 Final is also stated on the Hacken page (opened) |
| ERC-1400 is a closed GitHub issue 1411, never an EIP | UNVERIFIED | Not checked by me |
| Smallholder onboarding favours lighter standards | SUPPORTED as a harness measurement | 573.7k versus 52.6k gas for the first participant, 3643 omits trusted issuer setup so real cost is higher |
| 7518 uses vouchers for dynamic compliance in the benchmark | UNSUPPORTED | The voucher branch is unreachable in all benchmarked calls |
| Claims are consumed in transfers (paper III.D) | UNSUPPORTED | No operation reads a stored claim |

## What the paper may and may not conclude

May state:
- A reproducible Foundry harness exists, with measured gas and bytecode for one lot shape, and the figures are a characterisation of that implementation.
- Registry style checks (1400, 7518 pre-verification) cost about 1.1x (ERC-1400) and 1.3x (ERC-7518) of the permissionless baseline on a single transfer in isolated transactions (69,342 and 83,153 versus 63,351), and the 3643 style check about 2.2x (139,818). The committed single transaction figures give 1.05x, 1.5x and 2.6x.
- The first 3643 participant costs about 11x the gas of registry onboarding in this harness.
- Mass conservation holds on the lot operation path under fuzzing for all four.
- EIP-712 claim replay across back ends, chains, lots and nonces is blocked, and signature malleability is blocked.

May not state:
- That any standard is "best", "most suitable" or "recommended" for palm oil lots. Evidence is implementation dependent.
- That compliance is enforced, since freeze is unauthenticated on all four back ends, mint on three, and native entry points bypass checks.
- Any security guarantee derived from the invariant suite or slither.
- Per standard gas ratios as properties of ERC-3643, ERC-1400 or ERC-7518 (the 3643 and 7518 back ends do not follow the real specs, 3643 has no lot concept).
- Anything about audit status or adoption of 1400 and 7518 (UNKNOWN), or the 1411 status of ERC-1400 (UNVERIFIED).
- That claims gate transfers.

## Minimum fixes before the paper uses the numbers (for the harness owner, I did not edit src)
1. Add owner or agent authorisation to mintLot and freeze across the base class.
2. Make every native entry point enforce the same rules or remove it (7518 safeTransferFrom, 3643 transfer and transferFrom, 1400 redeemByPartition, issueByPartition).
3. Add an invariant that holder balances sum to lot mass, and a frozen lot invariant, and let the handler call native entry points.
4. Measure each operation in its own transaction (forge --isolate), several lot shapes, report cold first call and warm.
5. Report full stack deployment and per participant onboarding. Either implement real 3643 trusted issuer and claim topic checks or label the column "3643 style, simplified" everywhere.
6. Either make claims gate something or remove the sentence that transfers consume claims.
7. State which ERC-7518 text (local Review copy or the live revision) is implemented, and implement vouchers in a reachable path with nonce and token binding.

## Open problems and limits of this review
- I did not review the paper's literature claims, search log or references beyond the points above.
- Real world adoption and audit status are largely UNKNOWN by design. Only pages I opened are cited.
- My fuzz suites use 256 runs, not 10,000. The reentrancy test covers 1155 style hooks only for modes listed.
- The isolated gas run adds 21,000 intrinsic gas and cold access to every operation. Only differences across columns are meaningful.

## Security and edge case test suites (added 4 Dec 2026)

This is test coverage, not an audit. Details per threat are in threat-model.md (T26 to T41).

### Counts
| | Before | After |
|---|---|---|
| Shipped suite (`forge test`) | 103 | 103 |
| Eval suite (`FOUNDRY_CONFIG=eval/foundry.toml forge test`) | 40 | 105 |
| Total | 143 | 208 |

New eval test files: Edge (23 tests), Interfaces (5), Events (12), Dos (14), Differential (2), plus Halmos.t.sol with symbolic `check_` properties that forge does not count.

### Fuzz strength
- Eval fuzz tests at 10,000 runs (`--fuzz-runs 10000` on the command line): testFuzz_sequence, testFuzz_split3_exact and the new testFuzz_differential_sequence all pass.
- Shipped invariants rerun with a strict profile (`FOUNDRY_PROFILE=strict`, fail_on_revert = true, 10,000 runs, depth 32): 16 of 16 pass, 320,000 calls each, 0 reverts. The handler guards its inputs, so every handler call succeeds.

### Measurements
- Largest split and merge that fit a 30,000,000 gas call, and the gas table for 2 to 400 inputs: threat-model.md (T38) and results/eval/dos-gas.txt. Two runs gave identical gas numbers.
- ERC-1400 partitionsOf view gas grows linearly with received lots (T39).

### Static and symbolic tools
- Slither rerun on the current sources: results/eval/slither-rerun-2026-12-04. No High findings. Four extra detector results compared with the first run, all triaged low in threat-model.md.
- Halmos 0.3.3, bounded verification (not an audit), current scope as of 5 Dec 2026: 11 symbolic checks per back end plus 3 additional ERC-3643 controls checks (47 across the four backends) on ERC-1155, ERC-1400, ERC-3643 and ERC-7518, plus 2 base contracts for 51 total. Properties: 2-, 3- and 4-way split/merge mass conservation, "a frozen lot never moves" through the back end's own entry points (ERC-3643 has only `transferLot`), 2-way split/merge with uint128 masses at or above 2^64, two fixed multi-step call chains (split-then-merge; freeze, blocked transfer, unfreeze, allowed transfer), and on ERC-3643 only: pause blocks transfer/split/merge/retire and sender address/partial freezes block `transferLot`. All 51 pass unmutated. Bounds: `--loop 4` (loop 3 errors on 4-element arrays), one holder, fixed actors, mass <= type(uint128).max with totalActiveMass capped there; sequence checks cover up to 4 state-changing calls after mint. 13 earlier mutants plus 9 extension mutants (S4, M4, LS, LM, SM, UF, PAUSE, ADDR, PARTIAL) each produced a counterexample and were reverted; `git diff -- src` is empty. A redundancy probe shows ERC-7518's freeze is enforced by multiple layers (results/eval/halmos.txt).
  - Superseded earlier scope: the first 20 checks (5 per back end) covered 2- and 3-way split/merge, masses below 2^64 and single-step frozen-lot checks; the 3 earlier non-vacuity breaks there were parent mass not zeroed, merged mass +1 and a removed isFrozen guard. Those results remain in results/eval/halmos.txt but no longer describe the current bound.
  - Not covered: arrays of 5 or more, 3-/4-way operations above 2^64, overflow behaviour above type(uint128).max, ERC-7518 address freezes, forceTransfer, vouchers, operator/approved transfers, claim gating, ERC-1400 partitions other than bytes32(lotId), reentrancy, partial-freeze amounts smaller than the whole balance, arbitrary interleavings or invariant-depth campaigns. Pause and address/partial freezes are covered on ERC-3643 only. This is bounded verification, not an audit.
  - Re-run: `FOUNDRY_CONFIG=eval/foundry.toml forge build --ast --force`, then for each contract `FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --forge-build-out results/eval/out --contract <C> --solver-timeout-assertion 0`, adding `--loop 4` for Halmos1155Wide, Halmos1400, Halmos3643 and Halmos7518. The force flag is needed on a warm cache.
- Echidna, Medusa and Mythril were not installed and nothing was installed.

### Finding
- F-SEC-1 (low): in the ERC-3643 style Compliance contract the holder cap counts every account that ever held and never decreases (Compliance.sol lines 60 to 73). After maxHolders distinct holders no new verified holder can receive until the owner raises the cap. Test [test_dos_3643_holderSlotsAreNeverFreed] documents the behaviour and passes. src was not changed.

### Limits that remain
Simplified 3643 and 7518 back ends, no audit, no Sepolia run, bounded symbolic checks on all four back ends (scope above), interface ids for 7518, 1400 and 3643 not asserted because the spec files do not state them.

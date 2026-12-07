# Fairness audit of the four back ends

Scope: src/ at commit e9b280d on branch main. Evidence: eval/test/*.t.sol (all pass), results/eval/gas-isolated.csv, source reading.

## 1. Rerun of the gas script

I copied src, test, script and lib to a scratch directory and ran script/run_benchmarks.py there. results/gas.csv and results/size.csv were byte identical to the committed files (diff printed nothing). The numbers are deterministic and reproducible. The unit suite gives 38 passed. The invariant suite gives 16 passed (4 per back end) at 10,000 runs and 320,000 calls per invariant, so 1,280,000 calls per back end.

## 2. Measurement defects (apply to every column)

Note: M2, M3 and M5 to M7 were not re-verified against the current results files. M2 and M3 describe the earlier harness. The current results/gas.csv labels rows cold and warm repeat and has three lot shapes, so those two defects may be partly resolved. Batch sizes of 1, 5, 10, 20 do not appear in gas.csv.

| # | Defect | Evidence | Effect |
|---|---|---|---|
| M1 (resolved in the current results) | The earlier run measured all operations inside one Foundry test transaction, so storage written by the setup mint was warm and "dirty" when the measured call ran and SSTORE and SLOAD were priced at 100 gas instead of 2,100 or 5,000 | The current results/gas.csv is labelled cold and its cold rows equal results/eval/gas-isolated.csv in every cell, for example unfreeze 27,785 to 31,375 in both files. Warm repeat rows are reported separately, for example transferLot 48,697 to 85,720 warm versus 67,800 to 149,429 cold | The current gas.csv no longer has the warm and dirty understatement. The earlier figures that were 2x to 10x too low are superseded |
| M2 | The paper says cold and warm access, zero to nonzero writes and batch sizes N of 1, 5, 10, 20 are profiled. test/ contains none of that (grep for batch, cold, warm finds nothing) | | Section IV of the paper describes a methodology that was not run |
| M3 | One sample per operation, one lot shape (1000 kg, 3 children, 2 inputs) | | No variance, no scaling curve |
| M4 | size.csv "TokenDeploymentGas" and "DeployedBytecodeBytes" cover the token contract only. ERC-3643 also needs IdentityRegistry, Compliance and one OnchainID per actor. ERC-1400 needs a validator. ERC-7518 needs a voucher validator | results/size.csv (FullStackDeploymentGas and TokenDeploymentGas columns). results/eval/deployment-components.txt is marked stale and is not used | Token only deployment gas (size.csv TokenDeploymentGas): ERC-1155 2,705,553. ERC-1400 2,684,513. ERC-3643 3,236,747. ERC-7518 3,812,175. Full stack (size.csv FullStackDeploymentGas): ERC-1155 2,705,544. ERC-1400 2,880,731. ERC-3643 3,991,663. ERC-7518 4,698,928. The component split and the per actor OnchainID cost from the stale file are dropped. Per participant onboarding is 467,360 for ERC-3643 in size.csv ParticipantOnboardingGas |
| M5 | LOC counts non empty lines including comments, and each row sums a different set of files (3643 includes registry, compliance, OnchainID and five interfaces) | script/run_benchmarks.py | LOC is not comparable across rows |
| M6 | REPORT.md says 2,560,000 fuzz calls per standard. The current run has 4 invariants per back end, each 10,000 runs at depth 32 = 320,000 calls, so 1,280,000 per back end and 5,120,000 across the four. The old 2,560,000 per standard figure was overstated | forge output | Overstated 2x per standard |
| M7 | REPORT.md says the invariants verify "immovability of frozen lots". The current suite includes invariant_FrozenLotImmovable at test/invariant/LotTokenInvariant.t.sol lines 60 and 126. MassConservation compares counters and lot metadata, never holder balances | test/invariant/LotTokenInvariant.t.sol | Claim supported for frozen lots, and balance versus metadata drift is invisible to MassConservation (see F5 in REPORT.md) |

## 3. Semantic gaps between back ends

| Area | ERC-1155 | ERC-1400 | ERC-3643 | ERC-7518 |
|---|---|---|---|---|
| Mint authority | anyone | anyone | agent or owner only | anyone |
| Freeze and unfreeze authority | anyone | anyone | anyone | anyone (restrictTransfer is owner only, freeze is not) |
| Recipient check on lot transfer | none by design | validator isVerified | registry isVerified plus Compliance.canTransfer | validator isVerified or voucher (voucher unreachable, see below) |
| Native entry points gated | safeTransfer ungated by design | transferByPartition gated, redeemByPartition ungated by lot rules | transferLot gated, ERC-20 transfer and transferFrom gated but bypass lot ledger | safeTransferFrom and safeBatchTransferFrom NOT gated for verification |
| Per lot ledger | native | native (partition) | bolted on top of an ERC-20, not part of ERC-3643 | native |
| Frozen address blocks split, merge, retire | no concept | no concept | no (checked only in transfer paths) | yes (via _update) |
| Events on split and merge | TransferSingle per burn and mint | Issued and Redeemed per partition | none | TransferSingle per burn and mint |
| Compliance hooks on split, merge | none | none | none (created and destroyed only on mint and retire) | none |
| Holder registry bookkeeping | none | partition arrays (first holder only) | hasHeldTokens counter in Compliance | none |

## 4. Gas gap explanations

Numbers are the cold rows of results/gas.csv, which equal results/eval/gas-isolated.csv. Differences between columns are unaffected by the constant 21,000.

| Gap | Verdict | Reason |
|---|---|---|
| ERC-1400 mint 325,692 versus ERC-1155 187,677 | Mostly implementation artifact | _issueByPartition writes _partitionExists, pushes to _totalPartitions and pushes to _partitionsOf for every new lot (three fresh storage writes plus array length). ERC-1410 describes partitionsOf, so some registry is standard driven, but the totalPartitions global array and the existence map are this harness's choices |
| ERC-1400 split 642,087 versus ERC-1155 359,477 | Same artifact, times three children | See above. Also redeem plus issue are separate events and SSTOREs |
| ERC-3643 split 365,035 and merge 178,041 versus ERC-1155 359,477 and 166,708 | Implementation artifact, no longer a 3643 advantage over 1155 | The 3643 back end updates only _lotBalances and emits no event and calls no compliance hook on split and merge. The earlier claim that this made 3643 cheaper than ERC-1155 does not hold in the current numbers, 3643 is 5,558 gas more on split and 11,333 more on merge. It is still cheaper than ERC-1400 (642,087 and 271,467) and ERC-7518 (374,276 and 190,066) |
| ERC-3643 transferLot 149,429 versus ERC-1155 67,800 | Partly standard, partly artifact | Standard driven part: identity registry call plus Compliance.canTransfer plus Compliance.transferred. Artifact part: it writes four balances (_lotBalances and _balances for both sides), because the harness grafted a per lot ledger onto an ERC-20. Real ERC-3643 has no per lot ledger. Compliance.transferred also SSTOREs hasHeldTokens and currentHolders, state that is never read for any decision |
| ERC-3643 mint 291,286 versus ERC-1155 187,677 | Partly standard | Registry check plus compliance.created plus extra ERC-20 totals and per lot ledger |
| ERC-7518 freeze 73,289 versus ERC-1155 49,757 | Implementation artifact | freeze writes both _lots.isFrozen and _transferRestricted (two flags for one concept) and emits two events |
| ERC-7518 retire 85,327 versus ERC-1155 70,529, transferLot 89,969 versus 67,800 | Artifact | _update re-reads two frozen address slots, restricted flag, lots.isFrozen and the lock record for every id, redundant with checks already done in the entry function |
| acceptSignedClaim about 107,400 for all (107,412 to 107,539) | Tautology | All four inherit the same LotTokenBase.acceptSignedClaim. Equal cost proves the code is shared, not that cryptography cost is independent of the standard |

Ranking stability: results/gas.csv and results/eval/gas-isolated.csv now agree on every cold row, so the ordering is the same in both. Retire order is 1155 (70,529) < 1400 (82,712) < 7518 (85,327) < 3643 (99,539). The older committed order 1400 < 1155 < 3643 < 7518 came from the superseded single transaction run and should not be quoted.

## 5. Where each back end is simpler or stronger than the real standard

ERC-3643
- Identity is "has an OnchainID address registered". The real standard requires trusted issuers registry, claim topics registry and valid signed claims on the identity. OnchainID.isClaimValid ignores signature and data. A fresh OnchainID with zero claims counts as verified (test FINDING_3643_identityIsPresenceOnly).
- Compliance.canTransfer returns true if the token is bound. Country, holder limits and lock rules are never evaluated. maxHolders = 1000 is never enforced. freezePartialTokens records a number that no transfer reads.
- Missing from the real interface (each term appears in the live spec page https://eips.ethereum.org/EIPS/eip-3643): forcedTransfer, recoveryAddress, batchTransfer, TrustedIssuersRegistry, ClaimTopicsRegistry. The harness is weaker than the standard on every identity and compliance axis, which makes its gas LOWER than a conformant deployment would be. The headline 3643 transfer gap is therefore a lower bound on standard cost.
- Stronger than the standard in one way: it adds a per lot ledger and lot freeze that the standard does not have.

ERC-1400
- Only a thin subset of ERC-1410 and ERC-1594. No operators, no controller (ERC-1644), no documents (ERC-1643), no canTransfer status code semantics beyond three codes, no data field handling. redeemByPartition and issueByPartition are exposed without lot accounting.
- partitionsOf is wrong for receivers of transfers.

ERC-7518
- The local spec copy (ERCS/erc-7518.md, an external checkout not in this repo, status Review) says safeTransferFrom MUST call canTransfer. The harness uses OpenZeppelin's safeTransferFrom unmodified, so it does not.
- The spec says forceTransfer MUST revert if from is not frozen and MUST bypass restrictions. The harness does the opposite on both counts.
- payout, batchPayout, wrapping and unFreeze (named unfreezeAddress here) are absent.
- The voucher is a raw signed hash of (from, to, id, amount, chainid) with no nonce, no expiry, no token address. transferLot passes empty data, so a voucher can never be presented through the unified interface. The voucher branch is unreachable in every benchmarked call. usedVouchers is declared and never written.
- The live page https://eips.ethereum.org/EIPS/eip-7518 (extracted 2026-11-30, results/eval/web) now lists EIP-712, EIP-1271 and EIP-5267 as requirements and defines a ComplianceAuthorization typed struct with token, nonce, validAfter, validBefore and an AuthorizationConsumed event. The local ercs checkout is older. The harness matches neither the local nor the live text for vouchers, and the paper should state which version it follows.

ERC-1155 baseline
- Honest baseline, but it carries the same unrestricted mint and freeze as the others, so it is not "no compliance", it is "no recipient check".

## 6. Verdict

The four columns do not implement the same semantics. The unified base class hides this by sharing 190 lines of lifecycle code, so the only real differences between columns are which extra checks and bookkeeping each wrapper added. Gas differences therefore measure how much bookkeeping the harness author chose to add, not what each standard requires.

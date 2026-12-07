# Threat model: token layer of the palm oil lot benchmark

State of this document: post-fix. The first review (eval/REPORT.md, findings F1 to F18) found the issues listed in the matrix. FIXES.md records that all of them were fixed and each fix has a regression test. This revision updates the statuses from FIXES.md and adds the security test suites written afterwards (Edge, Interfaces, Events, Dos, Differential, Halmos). It is a test-backed threat model for a benchmark, not an audit.

Assets: lot mass accounting, lot provenance (originHash), lot freeze state, the recorded compliance claim hash, who may hold a lot.
Actors: owner or admin (trusted), agents (trusted, removable), claim issuer (trusted EOA), verified holders (alice, bob), unverified outsider (mallory), a malicious contract holder.
Out of scope per Paper A: oracles, GIS, TEE, off-chain evidence truth.

Run everything with `FOUNDRY_CONFIG=eval/foundry.toml forge test`. This runs 105 tests. The shipped suite under test/ runs 103 tests with plain `forge test`. "Fixed" means a regression test in eval/test demonstrates the fixed behaviour. Test names are given in brackets.

## Findings matrix (first review, now fixed)

| ID | Threat | Status | Evidence |
|---|---|---|---|
| T1 | Unauthorised mint of any mass and origin (1155, 1400, 7518) | Fixed (F2), onlyAgent on all four | [test_regression_unauthorizedMintReverts_all_four] |
| T2 | Unauthorised freeze and unfreeze of any lot | Fixed (F1), onlyAgent on the base class | [test_regression_unauthorizedFreezeAndUnfreezeReverts_all_four] |
| T3 | Mint of 2^256-1 mass overflows totalActiveMass and bricks minting | Fixed (F2), mass capped at uint128 max | [test_regression_mintMaxMassRevertsAndDoesNotBrick] |
| T4 | Unverified recipient through the native ERC-1155 entry points of 7518 | Fixed (F3), safeTransferFrom and safeBatchTransferFrom gated | [test_regression_7518_safeTransferFromEnforcesVerification] |
| T5 | Frozen lot bypass (1400 redeemByPartition, 3643 ERC-20 transfer) | Fixed (F4, F5) | [test_regression_1400_redeemByPartitionRespectsFreezeAndAccounting] [test_regression_3643_erc20TransferRevertsToPreventDesync] [test_OK_frozenLotCannotBeMergedSplitRetiredOrTransferred] [test_OK_batchTransferOfFrozenLotBlocked_1155_7518] |
| T6 | Ledger desync between holder balances and lot mass | Fixed (F4, F5), invariant added | [test_regression_1400_ownerIssueByPartitionDisabled] [invariant_HolderBalancesSumToLotMass] |
| T7 | Claim ingestion makes an unverified holder eligible | Not possible by construction, claims never touch the verification state. No test targets this directly | [test_OK_1400_and_3643_blockUnverified] covers the unverified block itself |
| T8 | Claims gate nothing | Fixed (F8), optional per lot gate with stored expiry | [test_regression_claimsGateTransfersWhenRequired] [test_regression_claimExpiryStoredAndEnforced] |
| T9 | Claim replay across back ends | Blocked by the EIP-712 domain | [test_OK_crossBackendReplayRejected] |
| T10 | Claim replay across chains | Blocked by chainId. A fork that keeps the same chainId would accept it | [test_OK_crossChainReplayRejected_but_sameChainIdForkIsNot] |
| T11 | Claim replay on the same contract or another lot | Blocked by per lot nonce and lotId in the struct | [test_OK_sameContractReplayRejectedByNonce] [test_OK_sameAddressRedeployReplayAcrossLotIdsRejected] |
| T12 | Signature malleability (high s, compact EIP-2098, bad length) | Blocked by OpenZeppelin ECDSA | [test_OK_malleatedHighSRejected] [test_OK_compactEip2098SignatureRejected_and_wrongLengthRejected] |
| T13 | Claim semantics: expiry, overwrite, merge, split | Fixed (F8), expiry stored, merge keeps a claim only when all inputs share valid ones, split copies | [test_regression_mergeAndSplitPreserveClaims] [test_OK_wrongSignerAndExpiredAndWrongNonceRejected] |
| T14 | Single issuer EOA and single owner with no rotation delay or multisig | Open by design, documented limit | [test_FINDING_issuerRotationDoesNotInvalidateNothingStored_and_ownerCanSwapIssuer] (passes, characterises the limit) |
| T15 | ERC-7518 voucher replay and dead voucher path | Fixed (F11), EIP-712 voucher with token binding, expiry and nonce | [test_regression_7518_voucherPathBoundAndConsumed] |
| T16 | ERC-7518 forceTransfer inverse of the spec text | Fixed (F11) | [test_regression_7518_forceTransferCompliesWithSpec] |
| T17 | Revoked identity keeps operating | Fixed (F13) | [test_regression_revokedHolderBlockedOnSplitMergeRetire] |
| T18 | Frozen address can still split, retire, merge | Fixed (F13) | [test_regression_frozenAddressBlockedOnBoth_3643_and_7518] |
| T19 | Partial token freeze and holder cap inert in 3643 | Fixed (F9), see T31 for a remaining cap limitation | [test_regression_3643_partialFreezeEnforced] |
| T20 | 3643 verification is presence of an OnchainID only | Open, labelled "simplified" (F9) | [test_regression_3643_identityPresenceOnly_simplified] |
| T21 | Reentrancy through ERC-1155 receiver hooks (1155, 7518) | Accounting invariants held in every mode tried. No hooks on 1400 and 3643 | [test_reentrancyViaMintHook_1155_7518_allModes] [test_reentrancyViaSplitHook_1155_7518] [test_noReceiverHooksOn_1400_3643] |
| T22 | Rounding on double split or merge | No division exists. Exact conservation | [test_OK_doubleSplitAndDuplicateMergeRevert] [testFuzz_split3_exact] |
| T23 | Zero amounts | Zero mass mint, zero child split and zero retire revert | [test_zeroAmountTransfers] [test_OK_zeroMassMintAndSplit] [test_edge_mintZeroMassReverts_all_four] |
| T24 | Mass overflow inside split | Blocked by checked arithmetic | [test_OK_massOverflowInSplitReverts] |
| T25 | Sequence fuzz keeps holders equal to lot mass | Held on all four | [testFuzz_sequence] |

## Added by the security test suites

| ID | Threat or property | 1155 | 1400 | 3643 | 7518 | Evidence |
|---|---|---|---|---|---|---|
| T26 | Zero address as mint target or transfer target | Reverts | Reverts | Reverts | Reverts | [test_edge_mintToZeroAddressRevertsAndLeavesNoState_all_four] [test_edge_transferToZeroAddressReverts_all_four] |
| T27 | Owner registers address(0) as an agent | Accepted | Accepted | Accepted | Accepted | [test_edge_setAgentZeroAddressIsAcceptedByOwner_all_four] Harmless because nobody can call from address(0). Characterised, not fixed |
| T28 | Array shape: split with fewer than 2 or a zero child, merge with fewer than 2 lots, duplicate id in merge, lots the caller does not hold | Revert | Revert | Revert | Revert | [test_edge_splitNeedsAtLeastTwoNonZeroChildren_all_four] [test_edge_mergeNeedsAtLeastTwoLots_all_four] [test_edge_mergeDuplicateIdReverts_all_four] [test_edge_mergeWithUnknownOrOwnedByOtherLotReverts_all_four] [test_edge_splitMassMismatchRevertsBothDirections_all_four] |
| T29 | Batch transfer with mismatched ids and values arrays | Reverts | n/a | n/a | Reverts | [test_edge_batchTransferLengthMismatchReverts_1155_7518] The revert reason was not asserted. By code reading the 7518 case with more ids than values ends in an out of bounds panic inside the compliance loop |
| T30 | Unauthorised, double and over retire | Revert | Revert | Revert | Revert | [test_edge_unauthorisedRetireReverts_all_four] [test_edge_doubleRetireAndOverRetireRevert_all_four] [test_edge_retireAccountingAddsUp_all_four] |
| T31 | Holder cap is a lifetime cap, not a live cap. Compliance.currentHolders only grows and hasHeldTokens is never cleared, so after maxHolders distinct accounts have ever held, no new verified holder can receive until the owner raises the cap | n/a | n/a | Observed | n/a | [test_dos_3643_holderSlotsAreNeverFreed] Finding F-SEC-1, src/standards/erc3643/Compliance.sol lines 60 to 73. Not fixed because src is out of scope for this work |
| T32 | Receiver contract that reverts or returns a wrong magic value | Blocks mint and transfer | n/a (no hooks) | n/a (no hooks) | Blocks mint and transfer | [test_edge_rejectingReceiverBlocksMintAndTransfer_1155_7518] |
| T33 | Agent removal takes away mint, freeze and claim requirement rights. The owner keeps its rights even after removing itself as agent | Held | Held | Held | Held | [test_edge_removedAgentLosesAllPrivileges_all_four] |
| T34 | Pause blocks mint, split, merge, retire, transferLot and canTransfer. Only agents can pause or unpause. The other back ends have no pause | no pause | no pause | Held | no pause | [test_edge_3643_pauseBlocksEveryLifecycleCallAndUnpauseRestores] [test_edge_3643_canTransferIsFalseWhilePaused] [test_edge_3643_pauseAndUnpauseAreAgentOnly] [test_edge_otherBackendsHaveNoPause_1155_1400_7518] |
| T35 | Claim expiry boundary: valid at validUntil, rejected one second later | Held | Held | Held | Held | [test_edge_claimAcceptedAtExactExpiryAndRejectedOneSecondLater_all_four] |
| T36 | ERC-165: 1155 and 7518 declare 0x01ffc9a7, 0xd9b67a26 and 0x0e89341c, reject 0xffffffff and do not claim the receiver id 0x4e2312e0. 1400 and 3643 do not implement supportsInterface | Held | Observed | Observed | Held | [Interfaces.t.sol] Ids read from erc-165.md and erc-1155.md. The 7518, 1400, 3643 and ERC-20 interface ids are UNVERIFIED because the spec files do not state them, so they are not asserted |
| T37 | Event emission with topics and data checked for mint, split, merge, retire, freeze, unfreeze, agent, claim requirement and claim accepted, plus pause, address and token freeze and ERC-20 Transfer (3643), partition events (1400), lock, address freeze and restriction events (7518). No event on a reverted call | Held | Held | Held | Held | [Events.t.sol] |
| T38 | Unbounded loops: split cost is linear in the number of children and merge in the number of lots. Largest input that fits a 30,000,000 gas call is in the table below | Measured | Measured | Measured | Measured | [Dos.t.sol], results/eval/dos-gas.txt. Only the lot holder can run its own split or merge [test_dos_noOneCanSplitOrMergeAnothersLot_all_four], so the bound limits the holder and does not let a third party block others |
| T39 | ERC-1400 partitionsOf is an unbounded array read. Gas of the view grows with the lots a holder received | n/a | Measured | n/a | n/a | [test_dos_1400_partitionsOfGrowsWithHeldLots] 3,321 gas at 10 lots, 24,553 at 100, 96,241 at 400 |
| T40 | Differential: the same random call sequence on all four back ends yields the same outcome, lot ids, lot masses, frozen flags, origin hashes, holder balances and total, minted and retired mass | Held | Held | Held | Held | [testFuzz_differential_sequence] [test_differential_scriptedHappyPath] |
| T41 | Symbolic checks by Halmos for split and merge mass conservation, frozen lot immovability, large mass operations and bounded call chains on all four backends with loop 4 | Proved (bounded) | Proved (bounded) | Proved (bounded) | Proved (bounded) | [Halmos.t.sol], results/eval/halmos.txt |

### Gas bound for unbounded loops (T38)

Largest input that still succeeds when the call is given exactly 30,000,000 gas. The figure is callee gas from vm.lastCallGas, so a real transaction needs slightly more for the 21,000 base cost and calldata.

| Back end | split children | merge lots |
|---|---|---|
| ERC-1155 | 290 | 3,926 |
| ERC-1400 | 156 | 4,657 |
| ERC-3643 (simplified) | 294 | 5,783 |
| ERC-7518 (simplified) | 289 | 1,849 |

Split costs about 100 thousand gas per child on 1155, 3643 and 7518 and about 190 thousand on 1400 because each child writes a full lot record. Merge is far cheaper per lot. This is a measurement and not a fix. Integrations that call split and merge must cap the input size.

## Slither

Two runs exist. The first run (0.11.6, results/eval/slither) reported no true positives. A rerun on the current sources with Slither 0.11.5 from the pipx environment and solc 0.8.24 is stored in results/eval/slither-rerun-2026-12-04. It reports the same detectors plus four additional findings on three contracts:

| Detector | Where | Verdict |
|---|---|---|
| naming-convention | Compliance | Style only |
| timestamp | ComplianceVoucherValidator.verifyVoucher (block.timestamp > validUntil) | Intended use, expiry of a signed voucher. Skew of seconds does not matter |
| calls-loop | ERC7518LotToken._canTransfer and safeBatchTransferFrom call the voucher validator inside the batch loop | Low. Gas cost grows with the batch, the validator is owner set, no state is written after the call |
| unused-return | ERC7518LotToken.safeTransferFrom and safeBatchTransferFrom ignore the bool from consumeVoucher | Low. consumeVoucher returns false instead of reverting, but _canTransfer has already required the same validity check in the same transaction, so a false result cannot reach this line. Fragile if the call order changes |

The older triage still stands. incorrect-equality on createdAt == 0 is a sentinel on a value set from block.timestamp. missing-zero-check on setTrustedClaimIssuer and setComplianceSigner is true but low because address(0) recovery is rejected. reentrancy-events in ERC-3643 is informational. Slither does not model missing authorisation and spec conformance, so a clean result is not assurance. The two runs used different Slither versions, so part of the difference can come from the tool and not from code changes. This was not separated.

## Tools

| Tool | Available | Used |
|---|---|---|
| forge (fuzz, invariant) | Yes | Yes, 10,000 fuzz runs and a strict invariant profile |
| Slither | Yes, pipx environment only (the binary on PATH is broken) | Yes |
| Halmos 0.3.3 | Yes | Yes, 11, 11, 14 and 11 checks |
| Echidna | No | No |
| Medusa | No | No |
| Mythril | No | No |

Nothing was installed.

## Residual risk not tested
- Real transfers to contract holders on 1400 and 3643 (no receiver hooks exist, a deviation from ERC-1155 style safe transfers only).
- Upgradeability and proxy storage. None of the contracts is upgradeable.
- Symbolic checks with arrays of five or more elements and with three or four way operations above 2^64 remain untested. Halmos was run on all four backends with loop bound 4.
- ERC-7518, ERC-1400 and ERC-3643 interface ids (UNVERIFIED against the spec files).
- Echidna, Medusa and Mythril were not available.
- Economic and governance attacks on the single owner and single claim issuer (T14).
- This is not an audit. The 3643 and 7518 back ends are simplified and do not claim to be conformant implementations.

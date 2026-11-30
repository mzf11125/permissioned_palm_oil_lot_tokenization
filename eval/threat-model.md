# Threat model: token layer of the palm oil lot benchmark

Assets: lot mass accounting, lot provenance (originHash), lot freeze state, the recorded compliance claim hash, who may hold a lot.
Actors: owner or admin (trusted), claim issuer (trusted EOA), verified holders (alice, bob), unverified outsider (mallory), a malicious contract holder.
Out of scope per Paper A: oracles, GIS, TEE, off-chain evidence truth.
Every row below is backed by a test in eval/test (run `FOUNDRY_CONFIG=eval/foundry.toml forge test`, 39 security tests pass, plus one onboarding gas probe). "Confirmed" means a test demonstrates it. Test names are given in brackets.

## Findings matrix

| ID | Threat | 1155 | 1400 | 3643 | 7518 | Evidence |
|---|---|---|---|---|---|---|
| T1 | Unauthorised mint of any mass and origin | Confirmed | Confirmed | Blocked (agent only) | Confirmed | [FINDING_anyoneCanMint] |
| T2 | Unauthorised freeze and unfreeze of any lot (grief, or undo a regulator freeze) | Confirmed | Confirmed | Confirmed | Confirmed | [FINDING_anyoneCanFreezeAndUnfreeze] |
| T3 | Mint of 2^256-1 mass overflows totalActiveMass and bricks all later minting | Confirmed | Confirmed | Needs agent key | Confirmed | [FINDING_mintMaxMassBricksMinting] |
| T4 | Unverified recipient via native entry point | Baseline by design | Blocked | ERC-20 path gated but desyncs ledgers (T6) | Confirmed: safeTransferFrom and safeBatchTransferFrom skip the validator | [FINDING_7518_safeTransferFromBypassesVerification] |
| T5 | Frozen lot bypass | Blocked | redeemByPartition burns a frozen lot | ERC-20 transfer ignores lot freeze | Blocked | [FINDING_1400_redeemByPartition...] [FINDING_3643_erc20Transfer...] [OK_frozenLotCannotBeMerged...] [OK_batchTransfer...] |
| T6 | Ledger desync: holder balances differ from lot.mass | n/a | redeemByPartition and owner issueByPartition | ERC-20 transfer moves balance without lot ledger, retire then underflows | n/a | same tests |
| T7 | Claim ingestion makes an unverified holder eligible | Not possible | Not possible | Not possible | Not possible | [FINDING_claimsAreRecordedButNeverGateAnything] |
| T8 | Claims gate nothing at all (no transfer, split, merge or retire reads complianceClaimHash) | Confirmed | Confirmed | Confirmed | Confirmed | same test. Design gap versus the paper text that says transfers consume claims |
| T9 | Claim replay across back ends | Blocked (EIP-712 domain has name and verifyingContract) | Blocked | Blocked | Blocked | [OK_crossBackendReplayRejected] |
| T10 | Claim replay across chains | Blocked by chainId in domain. Not blocked if a fork keeps the same chainId | same | same | same | [OK_crossChainReplayRejected_but_sameChainIdForkIsNot] |
| T11 | Claim replay on the same contract or another lot | Blocked by per lot nonce and lotId in the struct | same | same | same | [OK_sameContractReplay...] [OK_sameAddressRedeployReplayAcrossLotIds] |
| T12 | Signature malleability (high s, compact EIP-2098, bad length) | Blocked by OpenZeppelin ECDSA 5.1.0 | same | same | same | [OK_malleatedHighSRejected] [OK_compactEip2098...] |
| T13 | Claim semantics: expiry is checked only at ingestion and not stored, last claim overwrites earlier ones, merge drops the claim, split copies it | Confirmed | Confirmed | Confirmed | Confirmed | [FINDING_claimOverwriteAndExpiryNotStored] [FINDING_mergeDropsClaim_splitInherits] |
| T14 | Single issuer EOA and single owner with no rotation delay or multisig | Confirmed | Confirmed | Confirmed | Confirmed | [FINDING_issuerRotation...] (design limit) |
| T15 | ERC-7518 voucher replay: no nonce, no expiry, no token binding, usedVouchers never written, valid on any deployment with the same signer | n/a | n/a | n/a | Confirmed | [FINDING_7518_voucherPathIsDeadCode...] |
| T16 | ERC-7518 forceTransfer cannot bypass a freeze and works on a non-frozen holder, opposite of the spec text | n/a | n/a | n/a | Confirmed | [FINDING_7518_forceTransfer...] |
| T17 | Revoked identity keeps operating (retire, split, merge) | n/a | Confirmed | Confirmed | Probable (same pattern, not tested separately) | [FINDING_revokedHolderKeepsOperating] |
| T18 | Frozen address can still split, retire, merge | n/a | n/a | Confirmed | Blocked | [FINDING_3643_frozenAddress...] |
| T19 | Partial token freeze and holder cap are inert in 3643 | n/a | n/a | Confirmed | n/a | [FINDING_3643_partialFreeze...] |
| T20 | 3643 verification is presence of an OnchainID only. A registry entry with zero claims passes | n/a | n/a | Confirmed | n/a | [FINDING_3643_identityIsPresenceOnly] |
| T21 | Reentrancy through ERC-1155 receiver hooks | Hook can re-enter retire, split, transfer, freeze and mint. Accounting invariants held in all modes tried | n/a (no hooks) | n/a (no hooks) | same as 1155 | [reentrancyViaMintHook] [reentrancyViaSplitHook] |
| T22 | Rounding on double split or merge | No division exists, so no rounding. Exact conservation holds, parent mass goes to 0, a second split or a duplicate id merge reverts | same | same | same | [OK_doubleSplitAndDuplicateMergeRevert] [testFuzz_split3_exact 256 runs] |
| T23 | Zero amounts | Zero mass mint, zero child split, zero retire revert. Zero transfer to an unverified holder succeeds only on the 1155 baseline | | | | [test_zeroAmountTransfers] [OK_zeroMassMintAndSplit] |
| T24 | Mass overflow inside split | Blocked by checked arithmetic | same | same | same | [OK_massOverflowInSplitReverts] |
| T25 | Sequence fuzz: holders sum equals lot mass and totalActiveMass equals sum of lot masses, using only the normal lot operations | Held | Held | Held | Held | [testFuzz_sequence 256 runs x 40 steps x 4 back ends] |

Notes on T25. The property only holds because the fuzz stays inside ILotToken. The native entry points of T4 to T6 break it and the shipped invariant suite does not call them.

Severity inside a deployment: T1 and T2 are the worst because they undo the point of a regulated lot (anyone can create supply or lift a freeze). They are common to the shared base class, so they are properties of the harness, not of any standard.

## Slither (0.11.6, run on each back end and each helper contract, raw output in results/eval/slither)

All reported items triaged. Count by detector across back ends: incorrect-equality 9 or 10 per token (Medium), timestamp 8 to 16 (Low), missing-zero-check 1 to 3 (Low), reentrancy-events 5 in ERC-3643 (Low), naming, unindexed event address and immutable-states (informational and optimisation).

| Detector | Verdict | Why |
|---|---|---|
| incorrect-equality (createdAt == 0) | False positive | Used as an existence sentinel on a value set from block.timestamp, which is never 0 |
| timestamp | False positive for lot existence checks. Intended for claim validUntil and 7518 lock release | Miner skew of seconds is irrelevant to those uses |
| missing-zero-check on setTrustedClaimIssuer, setComplianceSigner | True but low | Zero issuer is rejected anyway by the signer == address(0) guard in acceptSignedClaim. The voucher validator guards address(0) recovery too |
| reentrancy-events in ERC-3643 | Informational | External calls are to owner-set Compliance. Events are emitted after the call. No state is written after the call |
| naming-convention, unindexed-event-address, immutable-states | Style and gas only | None affect security |

Slither raised none of T1 to T6, T13, T15, T16, T20. These are missing authorisation and spec conformance issues that a pattern detector does not model. The clean slither result must not be read as assurance.

## Residual risk not tested
- Real transfers to contract holders on 1400 and 3643 (no receiver hooks exist, which is itself a spec deviation for 1155 style safe transfers only).
- Upgradeability and proxy storage, gas griefing through unbounded partition arrays (1400 _totalPartitions grows forever).
- Formal verification. Only 256 fuzz runs were used for my own suites (the shipped suite uses 10,000).

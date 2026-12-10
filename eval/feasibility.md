# Feasibility per standard

Rules: every measured number comes from a file named in the row. Web facts cite only pages I opened with `tvly extract` on 2026-11-30 (raw extracts in results/eval/web). Anything I could not verify is UNKNOWN. Search result lists were not treated as sources.

## Measured integration effort (from this harness, so a lower bound for 3643 and 7518)

Note: the LOC rows are my own count and were not re-checked against the LOC column of results/size.csv (414, 623, 815, 759), which uses a different counting rule. Bytecode, headroom, deployment and onboarding rows below were updated to results/size.csv and results/eval/onboarding-gas.txt.

| Item | ERC-1155 | ERC-1400 | ERC-3643 | ERC-7518 |
|---|---|---|---|---|
| Non empty LOC of the standard specific folder (src/standards/*, my count) | 91 | 235 (incl. validator) | 423 (incl. registry, compliance, OnchainID) | 293 (incl. voucher validator) |
| Shared lifecycle base LOC | 162 | 162 | 162 | 162 |
| Deployed bytecode of token (results/size.csv) | 13,604 B | 13,504 B | 15,921 B | 19,038 B |
| EIP-170 headroom of token (size.csv) | 10,972 B | 11,072 B | 8,655 B | 5,538 B |
| Separate contracts needed | 1 | 2 | 3 plus one OnchainID per participant | 2 |
| Token only deployment gas (results/size.csv TokenDeploymentGas) | 2,875,424 | 2,854,364 | 3,407,623 | 3,985,081 |
| Full stack deployment gas (results/size.csv FullStackDeploymentGas) | 2,875,415 | 3,050,582 | 4,162,539 | 4,871,834 |
| Onboard one participant, gas, isolated transactions (results/eval/onboarding-gas.txt, Onboard event gas) | 0 (no step) | 52,555 | 496,471 deploy OnchainID + 77,185 register = 573,656, plus 119,950 per claim | 52,554 |
| Onboard one participant, gas (results/size.csv ParticipantOnboardingGas, a separate measurement from the row above) | 0 | 26,663 | 467,360 | 26,665 |
| Onboarding steps | none | 1 tx (validator.setVerification) | 3 or more: deploy OnchainID, register in registry, add each required claim, plus trusted issuer and claim topic setup that this harness omits | 1 tx |
| Per lot cost shape | one id | one partition (bytes32) | ERC-3643 is one fungible token per contract. This harness fakes lots with an internal ledger. A conformant design would need one token contract per lot or a wrapper | one id |

Headroom caveat. The harness 3643 and 7518 are simplified (see fairness-audit.md section 5). A conformant ERC-3643 (trusted issuers registry, claim topics registry, modular compliance, recovery) and a spec-following ERC-7518 (payout, wrapping, EIP-712 authorizations from the live spec) would be larger than the numbers above. The headroom column is therefore an upper bound. The full stack row for ERC-1155 (2,875,415) is 9 gas below its token only row (2,875,424) in size.csv, due to single-contract harness setup.

## Tooling, audit and spec status

| Item | ERC-1155 | ERC-1400 | ERC-3643 | ERC-7518 |
|---|---|---|---|---|
| Spec status in local ERCS checkout (header line read) | Final | Not an EIP in that checkout. Paper cites GitHub issue 1411 as closed. UNVERIFIED by me | Final | Review |
| Live page | https://eips.ethereum.org/EIPS/eip-1155 opened, created 2018-06-17, extract shows status Final | none opened | https://eips.ethereum.org/EIPS/eip-3643 opened, created 2021-07-09. Status row absent in the extract. The Hacken page (opened) states it reached Final status | https://eips.ethereum.org/EIPS/eip-7518 opened, created 2023-09-14. Text differs from the local copy (adds EIP-712, 1271, 5267 and a ComplianceAuthorization struct). Live status UNKNOWN |
| Library maturity | OpenZeppelin ERC1155 is used by this harness at v5.1.0 | Reference code exists (Polymath page https://www.polymath.network/erc-1400 opened). Maintenance status UNKNOWN | Reference suite audited by Hacken per https://hacken.io/case-studies/hacken-erc-3643-tokeny-blockridge-audits (opened): audit period December 2022 to February 2025, 102 findings across three audits (T-REX token suite, ONCHAINID, BlockRidge Base implementation). That is a vendor case study by the auditor, not the report itself, and it does not state which commit is the current one. Treat as partial | Reference repository https://github.com/zoniqx/erc7518_reference opened. Its README lists "Audit, document, license" as a to-do style item, so no audit claim is made. Audit status UNKNOWN |
| Audit status (token implementation used here) | None. Harness code was never audited. OpenZeppelin ERC1155 audit status UNKNOWN (not checked) | UNKNOWN | Harness: none. Upstream: see above | Harness: none. Upstream: UNKNOWN |
| Real world adoption | Not researched here, UNKNOWN | The Polymath page (opened) is the vendor's own page. Independent adoption data UNKNOWN | Hacken page (opened) says the ERC-3643 Association is a Luxembourg non-profit founded in July 2023 and lists Tokeny and BlockRidge as clients. Quantified market share UNKNOWN. A blog (daniilkozin.com) claims the largest tokenized funds do not use it. I did not open it, so it is not used | Zoniqx (the authors' company) publishes marketing pages. I did not open independent evidence of production use. UNKNOWN |

## What this means for the palm oil use case
- The cost that matters for smallholders is onboarding. The measured gap is large: about 574,000 gas for the first 3643 participant versus about 52,500 for the registry based approaches in isolated transactions (onboarding-gas.txt), before claims. The size.csv onboarding column measures the same step differently and gives about 467,000 versus about 26,700. The gap is large under both measurements.
- Whether a standard makes sense for lots at all differs: 3643 is single fungible asset per contract by construction (the paper says so itself), so the benchmark's 3643 column measures a modified artifact.
- Nothing here establishes that any standard is production ready for physical commodity lots.

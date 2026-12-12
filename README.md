# Permissioned Palm Oil Lot Tokenization Research

This is the research repository for the paper Permissioned Tokenization of Palm Oil Supply Chain Assets Using ERC 3643 with Geospatial Traceability for EUDR Compliance. It holds the token layer benchmark, the geospatial claim binding module, the evaluation harness, the verification reports, and the paper source. The geospatial verification layer itself belongs to the separate thesis repository and is cited here as prior work.

This repository provides an empirical benchmark evaluating Ethereum token standards for palm oil commodity lot lifecycle management. The benchmark implements a single unified interface across four smart contract back ends.

## Back Ends Evaluated

1. ERC-1155 Baseline: Multi-token standard where each lot is represented as a distinct token ID. Transfers are permissionless and do not restrict recipients.
2. ERC-1400 Style: Partitioned security token standard where each lot is represented as a partition. Transfers enforce verification checks through an external validator contract.
3. ERC-3643 (3643 style, simplified): Permissioned token architecture featuring on-chain identity contracts and compliance rules layered with discrete lot state tracking.
4. ERC-7518 (7518 style, simplified): Standard combining semi-fungible partitions with dynamic EIP-712 compliance vouchers, token locking, and address freezing.

## Shared Lot Lifecycle Specification

All four implementations adhere to the unified `ILotToken` interface:

* `mintLot(address to, uint256 mass, bytes32 originHash)`: Creates a new lot with physical mass and cryptographic origin hash. Restricted to authorized agents and contract owner.
* `split(uint256 lotId, uint256[] masses)`: Divides a lot into multiple child lots while preserving total mass balance.
* `merge(uint256[] lotIds)`: Combines multiple input lots into a single output lot with a blended origin hash while conserving mass.
* `retire(uint256 lotId, uint256 amount)`: Burns a given mass upon physical export or processing.
* `freeze(uint256 lotId)` and `unfreeze(uint256 lotId)`: Halts or restores all movements and lifecycle operations on a specific lot. Restricted to authorized agents and contract owner.
* `transferLot(address to, uint256 lotId, uint256 amount)`: Transfers mass to another actor. Reverts if the recipient is unverified under standards that enforce permissioning.
* `acceptSignedClaim(uint256 lotId, ComplianceClaim claim, bytes signature)`: Consumes an EIP-712 external compliance claim without on-chain oracle logic.
* `setClaimRequired(uint256 lotId, bool required)`: Toggles compliance claim gating on transfers for a specific lot.

## Scope Boundaries and Architectural Clarifications

To ensure honest evaluation, the following details should be noted:

1. ERC-3643 simplified model: Full enterprise T-REX deployments utilize claim topics registries and trusted issuer registries. This harness uses a simplified model checking OnchainID presence and country code directly. Generic ERC-20 `transfer` and `transferFrom` calls are reverted to prevent ledger desync with the discrete lot tracker.
2. ERC-7518 simplified model: Implements local Review draft specification with EIP-712 structured `TransferVoucher` verification, token binding, and single-use voucher consumption. Cross-chain messaging hooks are omitted.
3. Claims gating: Compliance claims store expiration timestamps. When claim requirement is enabled for a lot, transfers strictly require a valid unexpired claim.
4. Isolated transaction measurement: All operation gas benchmarks are measured in isolated transactions (`forge test --isolate`) to capture realistic cold storage access and state transition overhead.

## Plain Language Guide to the Mathematics

The paper has one main equation, a set of bounded checks, and several gas measurements. This section explains each one without formulas.

1. Mass balance. The output mass from a split or merge must equal the input mass. The formal rule allows a processing loss written as lambda. The benchmark sets lambda to zero, so nothing may be lost or created. A 1,000 kg lot split into 300 kg and 700 kg is valid. A split into 300 kg and 800 kg is rejected. Retirement is separate because it deliberately removes mass from active circulation.

2. Signed claims. A claim is a signed digital permit. It carries the lot id, the claim type, a value blob, an expiry time, and a per lot counter called a nonce. An issuer signs it. The contract checks the signature, the lot id, the expiry, and the nonce. It stores only a fingerprint of the permit. It does not interpret the value blob.

3. Plot commitment. The plot coordinates are turned into a fingerprint with keccak256 before they leave the verification layer. The token contract sees the fingerprint, not the coordinates. The nonce stops replay. Once a permit with nonce five is used, the same permit cannot be used again.

4. Gas. Gas measures how much work a transaction does on Ethereum. Cold means the first time a storage slot is touched. Warm means a later use of the same slot. Verdict acceptance costs 178,528 gas cold and 11,186 gas warm. The first use writes new storage. The repeat reuses it. The transfer gate costs 14,085 gas enabled and 13,488 gas disabled (separate unflagged baseline lot), a 597 gas delta.

5. Contract size. Ethereum limits contract code to 24,576 bytes under EIP 170. The geospatial module adds 2,506 bytes over ERC-3643 (15,921 bytes) and brings the contract to 18,427 bytes. That leaves 6,149 bytes of room.

6. Fuzzing. Fuzzing tries many random action sequences. The harness runs 10,000 attempts. Each attempt can make up to 32 calls. That gives 320,000 calls per function. It checks mass conservation, holder balances, freeze immutability, not verified holder exclusion, and retired volume accounting.

7. Bounded verification. Halmos reasons about many inputs at once within stated limits. The limits are splits and merges with two, three, and four lots, masses below 2 to the power 128, one holder with fixed actors, and histories of at most four state changing steps. Within those limits 51 checks passed in total, with 47 across the four backend suites and 4 in the two base contracts. results/eval/halmos.txt records 13 distinct hand picked mutants in its first campaign and 22 named deliberate breaks across all sections, each with a counterexample and a revert. This is strong evidence inside the stated bounds. It is not a full proof and not an audit.

## Possible Further Uses

The token layer is a research prototype. The following uses are possible extensions, not features that are finished or deployed.

1. Proof of palm oil transaction. A transfer of lot mass can be recorded as a signed token event. A buyer or regulator can later check that the lot existed, that its mass changed only by allowed splits and merges, and that the holder was verified at the time.

2. Chain of custody. Each split and merge links child lots to parent lots. This creates an auditable trail from mill extraction to export. It can help answer which mill and which estate a blended lot came from, within the limits of the recorded data.

3. EUDR evidence handling. The geospatial layer produces a signed verdict. The token gate enforces that verdict at transfer. A compliance team can show that a lot moved only while a valid verdict existed. The chain stores a fingerprint of the verdict, not the plot coordinates.

4. Mass balance audit. Regulators can check that output mass never exceeded input mass. This supports mass balance claims used in certified supply chains. The harness proves this only within the stated bounds.

5. Inventory and financing. Lenders can use lot state and transfer history as evidence of inventory that exists and is under a verified custodian. Frozen lots are visible on chain, which can support collateral controls. This needs legal work before use.

6. Dispute resolution and insurance. A signed history of custody and mass changes can help resolve disputes about quantity or responsibility. Insurers can use the same history to assess where loss occurred. The record does not prove physical quality on its own.

7. Certification workflows. A certifier can issue signed claims for a lot. The token contract can require a fresh claim before each sensitive transfer. This reduces the chance that expired or revoked evidence is used.

8. Integration with the thesis layer. The thesis work proves geospatial facts without revealing coordinates. The token layer consumes those facts as signed claims. Together they form a design for privacy preserving compliance evidence at transfer time.

These uses are research directions. They are not audit results, not legal advice, and not a claim that the system is production ready.

## Repository Structure

* `src/interfaces/`: Interface definitions including `ILotToken`, `IERC1400Lot`, `IERC3643Lot`, and `IERC7518Lot`.
* `src/common/`: Common lot accounting, access control, and EIP-712 logic (`LotTokenBase.sol`).
* `src/standards/`: Concrete implementations for all four token standards.
* `test/unit/`: Unit tests verifying operations and error paths for every back end.
* `test/invariant/`: Property-based invariant tests verifying mass conservation, holder balances, and frozen lot immovability.
* `test/benchmark/`: Standardized gas benchmark harness using isolated transactions.
* `eval/`: Independent audit harness and security regression suites.
* `script/run_benchmarks.py`: Automated measurement script generating gas and size data.
* `results/`: Output data files `gas.csv`, `size.csv`, and archived original numbers `gas-v1.csv`.

## Step by Step Reproduction

Follow these steps in order. Run each command from the repository root unless a step says otherwise.

1. Install prerequisites. Install Foundry 1.5.1 or newer and TeX Live. Have Python 3 available.

2. Install contract dependencies. Run:
```bash
forge install foundry-rs/forge-std@v1.16.2 OpenZeppelin/openzeppelin-contracts@v5.1.0
```
The lib directory is not committed. Create it with this command before building.

3. Compile contracts. Run:
```bash
forge build
```

4. Run unit tests. Run:
```bash
forge test --match-path "test/unit/*"
```

5. Run the evaluation suite. Run:
```bash
FOUNDRY_CONFIG=eval/foundry.toml forge test
```

6. Run invariant fuzzing. Run:
```bash
FOUNDRY_INVARIANT_RUNS=10000 forge test --match-path "test/invariant/*"
```

7. Run isolated gas benchmarks. Run:
```bash
python3 script/run_benchmarks.py
```

8. Run isolated onboarding gas. Run:
```bash
python3 eval/onboarding_gas.py
```
This writes results/eval/onboarding-gas.txt.

9. Run geospatial claim tests. Run:
```bash
FOUNDRY_CONFIG=eval/foundry.toml forge test --match-contract GeospatialClaimTest -vv
```

10. Rebuild the paper. From the paper folder run pdflatex, bibtex, pdflatex, pdflatex. Check each exit status. Then run make-anon.sh to regenerate the anonymized paper.

11. Verify the paper. Both PDFs must be six pages. There must be no undefined references. The anonymized PDF must contain no identifying strings.

## Reproduce on testnet

TESTNET ONLY. Never use mainnet keys and never send real funds to any address in this section. Wallets are created fresh by `script/gen-wallets.sh`. Keys are written only to `.env` and to a backup under `~/.config/tawf-secrets/palm-oil-testnet.env` with permission 600. The scripts never print a key.

Supported networks are Arbitrum Sepolia (chain 421614) as the main testnet and Ethereum Sepolia (chain 11155111) as the second testnet. `ETHERSCAN_API_KEY` is a single Etherscan API v2 key and works for both Sepolia and Arbiscan Sepolia. The Arbitrum Sepolia RPC defaults to `https://sepolia-rollup.arbitrum.io/rpc` and can be overridden with `ARBITRUM_SEPOLIA_RPC_URL`.

### Wallets

```bash
chmod +x script/*.sh
bash script/gen-wallets.sh                         # prints six addresses only, refuses to overwrite existing keys
python3 script/fund.py --dry-run                   # prints the funding plan only, sends nothing
```

The six roles are admin, agent, issuer, compliance, investor A and investor B. Admin is the deployer. Compliance owns the identity registry, compliance contract and validators. Agent is an authorized operator. Issuer signs EIP-712 compliance claims. The two investors are verified holders. `script/fund.py --live` sends ETH from admin to the other roles on Ethereum Sepolia and bridges ETH for all roles through the official Arbitrum Delayed Inbox at `0xaAe29B0366299461418F5324a79Afc425BE5ae21`. The address comes from <https://docs.arbitrum.io/arbitrum-essentials/reference/contract-addresses>. Do not run the live command until admin holds testnet ETH.

The palm deployer is funded from the zakat-water-ledger admin wallet after this change merges. That source holds about 0.9 Sepolia ETH and sends about 0.6 ETH to the palm deployer. The default helper amounts send 0.01 ETH to each of the five other roles and bridge 0.005 ETH for each of the six roles. That spends 0.08 ETH and leaves about 0.52 ETH for deployments on both networks. Both amounts are configurable with `SEPOLIA_FUND_AMOUNT` and `ARBITRUM_BRIDGE_AMOUNT`. Keep the total inside 0.6 ETH.

### Local dry run on anvil

```bash
bash script/dry-run-local.sh
```

This starts anvil, builds with warnings denied, runs the tests, deploys the full system, writes `deployments/local/anvil.json` with addresses, tx hashes, block, compiler and commit, then writes `results/local/anvil/scenarios.csv` and `results/local/anvil/gas-timing.csv`. It uses only the public deterministic development keys of anvil.

### Arbitrum Sepolia, chain 421614

```bash
set -a; . ./.env; set +a
export DEPLOYER_PRIVATE_KEY="$PRIVATE_KEY_ADMIN"
export DEPLOYER_COMPLIANCE_KEY="$PRIVATE_KEY_COMPLIANCE"
export TESTNET_ISSUER="$(cast wallet address --private-key "$PRIVATE_KEY_ISSUER")"
export TESTNET_AGENT="$(cast wallet address --private-key "$PRIVATE_KEY_AGENT")"
export TESTNET_INVESTOR_A="$(cast wallet address --private-key "$PRIVATE_KEY_INVESTOR_A")"
export TESTNET_INVESTOR_B="$(cast wallet address --private-key "$PRIVATE_KEY_INVESTOR_B")"
export DEPLOYMENT_NETWORK=arbitrumSepolia
export DEPLOYMENT_OUTPUT=deployments/testnet/arbitrumSepolia.json
export COMPILER_VERSION=0.8.24
export GIT_COMMIT="$(git rev-parse HEAD)"
mkdir -p deployments/testnet results/testnet/arbitrumSepolia
forge script script/Deploy.s.sol:Deploy --rpc-url "${ARBITRUM_SEPOLIA_RPC_URL:-https://sepolia-rollup.arbitrum.io/rpc}" --broadcast --verify -vvv
python3 script/finalize_deployment.py broadcast/Deploy.s.sol/421614/run-latest.json deployments/testnet/arbitrumSepolia.json
python3 script/run_testnet_scenarios.py --network arbitrumSepolia
```

Results are written to `results/testnet/arbitrumSepolia/scenarios.csv` and `results/testnet/arbitrumSepolia/gas-timing.csv`. Explorer links use `https://sepolia.arbiscan.io/tx/`.

### Ethereum Sepolia, chain 11155111

```bash
set -a; . ./.env; set +a
export DEPLOYER_PRIVATE_KEY="$PRIVATE_KEY_ADMIN"
export DEPLOYER_COMPLIANCE_KEY="$PRIVATE_KEY_COMPLIANCE"
export TESTNET_ISSUER="$(cast wallet address --private-key "$PRIVATE_KEY_ISSUER")"
export TESTNET_AGENT="$(cast wallet address --private-key "$PRIVATE_KEY_AGENT")"
export TESTNET_INVESTOR_A="$(cast wallet address --private-key "$PRIVATE_KEY_INVESTOR_A")"
export TESTNET_INVESTOR_B="$(cast wallet address --private-key "$PRIVATE_KEY_INVESTOR_B")"
export DEPLOYMENT_NETWORK=sepolia
export DEPLOYMENT_OUTPUT=deployments/testnet/sepolia.json
export COMPILER_VERSION=0.8.24
export GIT_COMMIT="$(git rev-parse HEAD)"
mkdir -p deployments/testnet results/testnet/sepolia
forge script script/Deploy.s.sol:Deploy --rpc-url "${SEPOLIA_RPC_URL:-https://rpc.sepolia.org}" --broadcast --verify -vvv
python3 script/finalize_deployment.py broadcast/Deploy.s.sol/11155111/run-latest.json deployments/testnet/sepolia.json
python3 script/run_testnet_scenarios.py --network sepolia
```

Results are written to `results/testnet/sepolia/scenarios.csv` and `results/testnet/sepolia/gas-timing.csv`. Explorer links use `https://sepolia.etherscan.io/tx/`.

The scenario runner uses the ERC-3643 lot token because it is the main standard in the paper. It records mint, claim gating, claim acceptance, split, merge, retire, freeze, unfreeze and transfer. `gas-timing.csv` has one row per key function with ten runs, median gas, gas range, median seconds and seconds range. Seconds are measured from before send until the receipt with one confirmation.

## Summary of Measured Results

### Contract Size and Deployment (from results/size.csv)

| Standard | Contract | Deployed Bytecode | EIP-170 Headroom | Token Deployment Gas | Full Stack Deployment Gas | Participant Onboarding Gas | LOC |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| ERC-1155 Baseline | ERC1155LotToken | 13,604 B | 10,972 B | 2,875,424 | 2,875,415 | 0 | 465 |
| ERC-1400 Partitioned | ERC1400LotToken | 13,504 B | 11,072 B | 2,854,364 | 3,050,582 | 26,663 | 674 |
| ERC-3643 (3643 style, simplified) | ERC3643LotToken | 15,921 B | 8,655 B | 3,407,623 | 4,162,539 | 467,360 | 866 |
| ERC-7518 (7518 style, simplified) | ERC7518LotToken | 19,038 B | 5,538 B | 3,985,081 | 4,871,834 | 26,665 | 810 |

### Operation Gas Costs in Isolated Transactions (from results/gas.csv)

| Operation | ERC-1155 | ERC-1400 | ERC-3643 | ERC-7518 |
| :--- | :--- | :--- | :--- | :--- |
| mintLot (Shape 1: 1000 kg, cold) | 187,677 | 325,692 | 291,286 | 196,037 |
| split (Shape 1: 1 into 3 lots: 400, 350, 250, cold) | 413,497 | 696,107 | 419,169 | 428,274 |
| merge (Shape 1: 2 lots: 600 + 400 into 1000 kg, cold) | 166,730 | 271,467 | 182,313 | 190,044 |
| retire (Shape 1: 200 kg consumed, cold) | 74,931 | 87,114 | 103,941 | 89,707 |
| freeze (lot immobilisation, cold) | 49,690 | 49,712 | 49,690 | 73,334 |
| unfreeze (lot reactivation, cold) | 27,807 | 27,785 | 27,829 | 31,375 |
| transferLot (to verified holder, cold) | 69,958 | 120,536 | 151,565 | 92,105 |
| acceptSignedClaim (EIP-712 claim, cold) | 109,646 | 109,705 | 109,745 | 109,762 |
| transferLot (warm repeat) | 50,855 | 57,066 | 87,856 | 73,002 |
| split (Shape 2: 1 into 5 lots of 1000 kg) | 648,171 | 1,107,850 | 650,586 | 662,949 |
| merge (Shape 2: 3 lots of 1000 kg into 3000 kg) | 184,299 | 288,219 | 202,558 | 216,176 |
| split (Shape 3: 1 into 2 lots of 5000 kg) | 296,688 | 490,762 | 303,987 | 311,465 |
| merge (Shape 3: 4 lots of 2500 kg into 10000 kg) | 201,591 | 304,693 | 222,524 | 242,030 |

## Dependencies (lib/ is not committed)

`lib/` holds third party Foundry dependencies and is git-ignored. In this checkout `lib` is a symlink to `../erc-lot-benchmark/lib`, which is outside the repo. The `.gitignore` pattern `lib/` has a trailing slash and does not match the symlink, so `git status` shows `?? lib`. Recreate it before `forge build`:

```bash
forge install foundry-rs/forge-std@v1.16.2 OpenZeppelin/openzeppelin-contracts@v5.1.0
```

Run it inside a git repository. On forge 1.x the `--no-commit` flag no longer exists (it fails with `unexpected argument`), and `forge install` only stages the submodules (tested on forge 1.5.1 in a fresh `git init` directory, 3 Dec 2026).

Building `paper/main.pdf` needs only stock TeX Live (`IEEEtran`, `cite`, `booktabs`, `enumitem`, `expl3`), no `hyphenat`: run `pdflatex`, `bibtex`, `pdflatex`, `pdflatex` in `paper/` and check each exit status.

These are the versions the reported results were produced with (forge-std 1.16.2, OpenZeppelin Contracts 5.1.0).

## Geospatial layers map

![Riau geospatial layers and six synthetic test plots](docs/fig-geomap.png)

Overview of Riau province and zoomed views of the six synthetic test plots (`script/plots.geojson`) against the four external screening layers (`paper/figures/make-geomap.py`, source PDF at `paper/figures/fig-geomap.pdf`). Plots are synthetic test shapes, not real farms.

| Inset | Label | Plot ID | Verdict | Reason |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Compliant | `compliant-000` | Pass | `eudr_clear` |
| 2 | Non compliant | `non_compliant-012` | Review | `hansen_loss_outside_jrc_forest` |
| 3 | Boundary overlap | `boundary_overlap-024` | Review | `hansen_loss_outside_jrc_forest` |
| 4 | Adjacent to loss | `adjacent_to_loss-040` | Review | `hansen_loss_outside_jrc_forest` |
| 5 | Invalid geometry | `invalid_geometry-052` | Fail | `self_intersection` |
| 6 | Protected or baseline | `protected_or_baseline-061` | Review | `protected_area_intersection` |

### Sampled real oil palm locations (Descals et al. 2024)

![Riau geospatial layers and six sampled real oil palm plots](docs/fig-geomap-real.png)

Six ~2.55 ha plot shapes sampled (`script/sample_real_oilpalm_plots.py`, seed `20261211`) from detected oil palm areas in Descals et al. 2024 GlobalOilPalm OP-YoP v1.2 (`results/real-oilpalm-plots/plots.geojson`, source PDF at `paper/figures/fig-geomap-real.pdf`) and screened with `script/eudr_verifier.py` (`results/real-oilpalm-plots/verdicts.json`). These are sampled real oil palm locations with no ownership data, and these verdicts are screening results, not compliance findings.

| Inset | Plot ID | Planting year | Verdict | Reason |
| :--- | :--- | :--- | :--- | :--- |
| A | `real-op-1` | 2000 | Pass | `eudr_clear` |
| B | `real-op-2` | 2004 | Pass | `eudr_clear` |
| C | `real-op-3` | 2012 | Pass | `eudr_clear` |
| D | `real-op-4` | 2015 | Pass | `eudr_clear` |
| E | `real-op-5` | 2019 | Pass | `eudr_clear` |
| F | `real-op-6` | 2021 | Review | `hansen_loss_outside_jrc_forest` |

Layer sources and licences:
* Region boundary: Natural Earth 1:10m cultural boundaries (Public domain).
* Forest baseline (31 Dec 2020): JRC GFC2020 v4 (`10.2905/JRC.3KATEH8`).
* Tree cover loss (2021 to 2025): Hansen et al. GFC-2025-v1.13 (CC BY 4.0).
* Oil palm extent and planting year: Descals et al. 2024 GlobalOilPalm OP-YoP v1.2 (`10.5281/zenodo.13379129`, CC BY 4.0).
* Protected areas: © OpenStreetMap contributors (ODbL 1.0).

## License

This project is licensed under the Apache License, Version 2.0. See LICENSE for the full text and NOTICE for the copyright notice.

The research paper is a separate written work. Its copyright terms are stated in the paper PDF.

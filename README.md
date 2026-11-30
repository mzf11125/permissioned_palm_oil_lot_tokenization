# Palm Oil Lot Lifecycle Benchmark (ERC-1155, ERC-1400, ERC-3643, ERC-7518)

This repository provides an empirical benchmark evaluating Ethereum token standards for palm oil commodity lot lifecycle management. The benchmark implements a single unified interface across four smart contract back ends.

## Back Ends Evaluated

1. ERC-1155 Baseline: Multi-token standard where each lot is represented as a distinct token ID. Transfers are permissionless and do not restrict recipients.
2. ERC-1400 Style: Partitioned security token standard where each lot is represented as a partition. Transfers enforce verification checks through an external validator contract.
3. ERC-3643 Style: T-REX permissioned security token standard. Binds token holders to on-chain identity contracts and validates compliance rules prior to transfer.
4. ERC-7518 Style: DyCIST standard combining semi-fungible partitions with dynamic compliance vouchers, address freezing, and token locking.

## Shared Lot Lifecycle Specification

All four implementations adhere to the unified `ILotToken` interface:

* `mintLot(address to, uint256 mass, bytes32 originHash)`: Creates a new lot with physical mass and cryptographic origin hash.
* `split(uint256 lotId, uint256[] masses)`: Divides a lot into multiple child lots while preserving total mass balance.
* `merge(uint256[] lotIds)`: Combines multiple input lots into a single output lot with a blended origin hash while conserving mass.
* `retire(uint256 lotId, uint256 amount)`: Burns a given mass upon physical export or processing.
* `freeze(uint256 lotId)` and `unfreeze(uint256 lotId)`: Halts or restores all movements and lifecycle operations on a specific lot.
* `transferLot(address to, uint256 lotId, uint256 amount)`: Transfers mass to another actor. Reverts if the recipient is unverified under standards that enforce permissioning.
* `acceptSignedClaim(uint256 lotId, ComplianceClaim claim, bytes signature)`: Consumes an EIP-712 external compliance claim without on-chain oracle logic.

## Simplifications and Scope Boundaries

To maintain reproducibility and fair evaluation, the following simplifications were applied:

1. Identity claims: In ERC-3643, full enterprise T-REX architectures deploy distinct claim topics registries and trusted issuer registries. This harness uses lightweight OnchainID and IdentityRegistry contracts that verify identity presence and country code directly.
2. Cross-chain messaging: The draft ERC-7518 specification proposes cross-chain transfer hooks. Cross-chain relays were omitted because this benchmark measures single-ledger lot lifecycle execution and EVM gas.
3. External compliance evidence: External EUDR or RSPO audit evidence is ingested as a signed EIP-712 payload. No oracle networks, trusted execution environments, or GIS pipelines are incorporated into the token layer.

## Repository Structure

* `src/interfaces/`: Interface definitions including `ILotToken`, `IERC1400Lot`, `IERC3643Lot`, and `IERC7518Lot`.
* `src/common/`: Common lot accounting and EIP-712 logic (`LotTokenBase.sol`).
* `src/standards/`: Concrete implementations for all four token standards.
* `test/unit/`: Unit tests verifying operations and error paths for every back end.
* `test/invariant/`: Property-based invariant tests running 10,000 iterations per standard.
* `test/benchmark/`: Standardized gas benchmark harness using identical parameters.
* `script/run_benchmarks.py`: Automated measurement script generating gas and size data.
* `results/`: Output data files `gas.csv` and `size.csv`.

## Commands to Reproduce

Compile contracts:
```bash
forge build
```

Run all unit tests:
```bash
forge test --match-path "test/unit/*"
```

Run invariant tests (10,000 iterations per back end):
```bash
FOUNDRY_INVARIANT_RUNS=10000 forge test --match-path "test/invariant/*"
```

Run gas benchmarks and update snapshot:
```bash
python3 script/run_benchmarks.py
```

## Summary of Measured Results

### Contract Size and Deployment (from results/size.csv)

| Standard | Contract | Deployed Bytecode | EIP-170 Headroom | Deployment Gas | LOC |
| :--- | :--- | :--- | :--- | :--- | :--- |
| ERC-1155 Baseline | ERC1155LotToken | 11,258 B | 13,318 B | 2,382,745 | 345 |
| ERC-1400 Partitioned | ERC1400LotToken | 10,341 B | 14,235 B | 2,197,877 | 535 |
| ERC-3643 T-REX | ERC3643LotToken | 14,922 B | 9,654 B | 3,207,219 | 756 |
| ERC-7518 DyCIST | ERC7518LotToken | 14,704 B | 9,872 B | 3,093,944 | 575 |

### Operation Gas Consumption (from results/gas.csv)

| Operation | ERC-1155 | ERC-1400 | ERC-3643 | ERC-7518 |
| :--- | :--- | :--- | :--- | :--- |
| mintLot (1000 kg lot creation) | 158,821 | 296,754 | 264,644 | 167,035 |
| split (1 parent to 3 child lots) | 306,927 | 571,696 | 292,635 | 319,377 |
| merge (2 lots into 1 blended lot) | 114,718 | 201,638 | 103,610 | 135,618 |
| retire (200 kg consumed) | 30,773 | 29,938 | 31,866 | 43,200 |
| freeze (lot immobilisation) | 22,337 | 22,270 | 22,270 | 45,653 |
| unfreeze (lot reactivation) | 2,365 | 2,410 | 2,387 | 3,842 |
| transferLot (to verified holder) | 33,067 | 34,558 | 86,934 | 50,369 |
| acceptSignedClaim (EIP-712 claim) | 52,974 | 53,022 | 53,072 | 53,056 |

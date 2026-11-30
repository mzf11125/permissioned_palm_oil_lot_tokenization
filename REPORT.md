# Workstream W1 Technical Report: Palm Oil Lot Lifecycle Benchmark

## What Is Done

1. A unified smart contract interface named ILotToken was specified to model palm oil lot lifecycle transitions across four Ethereum token standards.
2. Four concrete back ends were implemented in Solidity for Foundry:
   * ERC-1155 Baseline: standard multi-token contract serving as a permissionless baseline.
   * ERC-1400 Style: partitioned security token standard with partitions representing lots and a transfer validator hook.
   * ERC-3643 Style: T-REX permissioned architecture featuring on-chain identity contracts, an identity registry, and compliance rule verification.
   * ERC-7518 Style: DyCIST implementation featuring partition IDs, dynamic compliance vouchers, address freezing, and token locking.
3. Supported operations on all four standards include lot minting with origin hashes, splitting, blending and merging under mass balance constraints, retirement, freezing and unfreezing, verified transfers, unverified transfer blocking, and ingestion of EIP-712 signed external compliance claims.
4. Comprehensive test coverage was achieved:
   * 38 unit tests verifying all lifecycle transitions, authorization checks, and revert cases.
   * Invariant test suites executed across 10,000 runs and 2,560,000 fuzz calls per standard verifying mass conservation, immovability of frozen lots, and total restriction of unverified actors.
5. Automated benchmarking tools were created producing results/gas.csv and results/size.csv.

## Measured Findings versus Assumptions

All figures below are measured directly from the compiled bytecode and Foundry execution receipts.

### Contract Footprint and Deployment (Measured)
* ERC-1155 Baseline: 11,258 bytes deployed bytecode, 13,318 bytes headroom below the 24,576 byte EIP-170 limit, 2,382,745 deployment gas, 345 lines of code.
* ERC-1400 Partitioned: 10,341 bytes deployed bytecode, 14,235 bytes headroom, 2,197,877 deployment gas, 535 lines of code.
* ERC-3643 T-REX: 14,922 bytes deployed bytecode, 9,654 bytes headroom, 3,207,219 deployment gas, 756 lines of code.
* ERC-7518 DyCIST: 14,704 bytes deployed bytecode, 9,872 bytes headroom, 3,093,944 deployment gas, 575 lines of code.

### Operation Gas Costs (Measured)
* Lot minting (1000 kg): ERC-1155 required 158,821 gas. ERC-7518 required 167,035 gas. ERC-3643 required 264,644 gas due to identity validation and compliance recording. ERC-1400 required 296,754 gas due to partition mapping.
* Lot splitting (1 into 3 lots): ERC-3643 required 292,635 gas. ERC-1155 required 306,927 gas. ERC-7518 required 319,377 gas. ERC-1400 required 571,696 gas because of iterative partition creation.
* Lot merging (2 into 1 lot): ERC-3643 required 103,610 gas. ERC-1155 required 114,718 gas. ERC-7518 required 135,618 gas. ERC-1400 required 201,638 gas.
* Lot retirement (200 kg): ERC-1400 required 29,938 gas. ERC-1155 required 30,773 gas. ERC-3643 required 31,866 gas. ERC-7518 required 43,200 gas.
* Lot freezing: ERC-1400 and ERC-3643 required 22,270 gas. ERC-1155 required 22,337 gas. ERC-7518 required 45,653 gas due to partition restriction storage and event logging.
* Transfer to verified holder: ERC-1155 required 33,067 gas. ERC-1400 required 34,558 gas. ERC-7518 required 50,369 gas. ERC-3643 required 86,934 gas because of dual balance tracking and external compliance contract interaction.
* EIP-712 compliance claim ingestion: Gas cost was uniform across all four standards at approximately 53,000 gas (52,974 to 53,072 gas), confirming that cryptographic verification overhead is independent of the underlying token standard.

### Assumptions
* Gas measurements assume a local Cancun EVM environment without dynamic network congestion or priority fee spikes.
* Off-chain geospatial analysis and satellite evidence are assumed to be validated by a trusted certifier before producing the signed EIP-712 payload.

## Sepolia Deployment Status

Sepolia deployment was skipped. No funded private key or deployment environment variable was provided by the owner. In accordance with instruction rule 6, no keys were searched or created.

## Commands to Reproduce

1. Build contracts:
```bash
forge build
```

2. Execute all unit tests:
```bash
forge test --match-path "test/unit/*"
```

3. Execute invariant property tests (10,000 runs per standard):
```bash
FOUNDRY_INVARIANT_RUNS=10000 forge test --match-path "test/invariant/*"
```

4. Regenerate gas and contract size benchmarks:
```bash
python3 script/run_benchmarks.py
```

## Open Problems and Limitations

1. Enterprise identity onboarding: While ERC-3643 provides rigorous transfer compliance, registering individual OnchainID contracts for thousands of smallholders incurs substantial setup gas that may necessitate Layer 2 deployment.
2. Partition storage overhead: ERC-1400 partition management leads to higher gas consumption during split and merge operations compared to multi-token balance updates.
3. Dynamic voucher revocation: In ERC-7518, revoking off-chain vouchers before their timestamp expiration requires maintaining an on-chain nullifier or nonce registry.

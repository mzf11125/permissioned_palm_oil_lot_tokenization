# Workstream W1 Technical Report: Palm Oil Lot Lifecycle Benchmark

## What Is Done

1. A unified smart contract interface named ILotToken was specified to model palm oil lot lifecycle transitions across four Ethereum token standards.
2. Four concrete back ends were implemented in Solidity for Foundry:
   * ERC-1155 Baseline: standard multi-token contract serving as a permissionless baseline.
   * ERC-1400 Style: partitioned security token standard with partitions representing lots and a transfer validator hook.
   * ERC-3643 (3643 style, simplified): permissioned token architecture featuring on-chain identity contracts, an identity registry, and compliance rule verification layered with discrete lot tracking.
   * ERC-7518 (7518 style, simplified): implementation featuring partition IDs, dynamic EIP-712 compliance vouchers, address freezing, and token locking.
3. Access control is enforced across all implementations. Only designated agents or the contract owner may mint lots, freeze lots, or unfreeze lots.
4. Native entry points are aligned with lot lifecycle invariants. Generic ERC-20 transfers on ERC-3643 are disabled to prevent ledger desync. ERC-1400 redeemByPartition respects freeze status and decrements active lot mass. ERC-7518 safeTransferFrom enforces recipient verification and voucher consumption.
5. Supported operations on all four standards include lot minting with origin hashes, splitting, blending and merging under mass balance constraints, retirement, freezing and unfreezing, verified transfers, unverified transfer blocking, and ingestion of EIP-712 signed external compliance claims.
6. Comprehensive test coverage was achieved:
   * 38 unit tests verifying all lifecycle transitions, authorization checks, and revert cases.
   * The evaluation suite (105 passing tests across 11 suites, 17 of them named test_regression) confirms that vulnerabilities F1 through F18 from the hostile review are eliminated.
   * Invariant test suites executed as 16 invariant functions, 4 per backend, each with 10,000 runs and 320,000 calls, giving 1,280,000 calls per backend and 5,120,000 across four backends, verifying mass conservation, holder balances sum to lot mass, and frozen lot immovability.
7. Automated benchmarking tools produce results/gas.csv and results/size.csv using isolated transactions. The original single-transaction benchmark numbers are preserved in results/gas-v1.csv.

## Measured Findings versus Assumptions

All figures below are measured directly from compiled bytecode and Foundry execution receipts in Cancun EVM mode.

### Contract Footprint and Deployment (Measured)

* ERC-1155 Baseline: 12,757 bytes deployed bytecode, 11,819 bytes headroom below the 24,576 byte EIP-170 limit, 2,705,553 token deployment gas, 2,705,544 full stack deployment gas, 0 participant onboarding gas, 414 lines of code.
* ERC-1400 Partitioned: 12,657 bytes deployed bytecode, 11,919 bytes headroom, 2,684,513 token deployment gas, 2,880,731 full stack deployment gas, 26,663 participant onboarding gas, 623 lines of code.
* ERC-3643 (3643 style, simplified): 15,069 bytes deployed bytecode, 9,507 bytes headroom, 3,236,747 token deployment gas, 3,991,663 full stack deployment gas, 467,360 participant onboarding gas, 815 lines of code.
* ERC-7518 (7518 style, simplified): 18,176 bytes deployed bytecode, 6,400 bytes headroom, 3,812,175 token deployment gas, 4,698,928 full stack deployment gas, 26,665 participant onboarding gas, 759 lines of code.

### Operation Gas Costs in Isolated Transactions (Measured)

* Lot minting (Shape 1: 1000 kg, cold): ERC-1155 required 187,677 gas. ERC-7518 required 196,059 gas. ERC-3643 required 291,286 gas due to identity validation and compliance recording. ERC-1400 required 325,692 gas due to partition mapping.
* Lot splitting (Shape 1: 1 into 3 lots: 400, 350, 250, cold): ERC-1155 required 359,477 gas. ERC-3643 required 365,035 gas. ERC-7518 required 374,276 gas. ERC-1400 required 642,087 gas due to iterative partition creation.
* Lot merging (Shape 1: 2 into 1 lot: 600 + 400 into 1000 kg, cold): ERC-1155 required 166,708 gas. ERC-3643 required 178,041 gas. ERC-7518 required 190,066 gas. ERC-1400 required 271,467 gas.
* Lot retirement (Shape 1: 200 kg consumed, cold): ERC-1155 required 70,529 gas. ERC-1400 required 82,712 gas. ERC-7518 required 85,327 gas. ERC-3643 required 99,539 gas.
* Lot freezing (cold): ERC-3643 required 49,690 gas. ERC-1400 required 49,712 gas. ERC-1155 required 49,757 gas. ERC-7518 required 73,289 gas due to partition restriction storage and event logging.
* Lot unfreezing (cold): ERC-1155 required 27,785 gas. ERC-3643 required 27,829 gas. ERC-1400 required 27,852 gas. ERC-7518 required 31,375 gas.
* Transfer to verified holder (cold): ERC-1155 required 67,800 gas. ERC-7518 required 89,969 gas. ERC-1400 required 118,400 gas. ERC-3643 required 149,429 gas due to dual balance tracking and compliance contract interactions.
* Transfer to verified holder (warm repeat): ERC-1155 required 48,697 gas. ERC-1400 required 54,930 gas. ERC-7518 required 70,866 gas. ERC-3643 required 85,720 gas.
* Multi-shape split (Shape 2: 1 into 5 lots of 1000 kg): ERC-1155 required 567,042 gas. ERC-3643 required 569,343 gas. ERC-7518 required 581,841 gas. ERC-1400 required 1,026,721 gas.
* Multi-shape merge (Shape 2: 3 lots of 1000 kg into 3000 kg): ERC-1155 required 184,277 gas. ERC-3643 required 196,150 gas. ERC-7518 required 216,198 gas. ERC-1400 required 288,219 gas.
* EIP-712 compliance claim ingestion (cold): Gas cost was uniform across all four standards at approximately 107,500 gas (107,412 to 107,539 gas).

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

3. Execute regression tests:
```bash
FOUNDRY_CONFIG=eval/foundry.toml forge test
```

4. Execute invariant property tests (10,000 runs per standard):
```bash
FOUNDRY_INVARIANT_RUNS=10000 forge test --match-path "test/invariant/*"
```

5. Regenerate gas and contract size benchmarks:
```bash
python3 script/run_benchmarks.py
```

## Open Problems and Limitations

1. Enterprise identity onboarding: While ERC-3643 provides rigorous transfer compliance, registering individual OnchainID contracts for thousands of smallholders incurs substantial setup gas that may necessitate Layer 2 deployment.
2. Partition storage overhead: ERC-1400 partition management leads to higher gas consumption during split and merge operations compared to multi-token balance updates.
3. Dynamic voucher revocation: In ERC-7518, revoking off-chain vouchers before their timestamp expiration requires maintaining an on-chain nullifier or nonce registry.

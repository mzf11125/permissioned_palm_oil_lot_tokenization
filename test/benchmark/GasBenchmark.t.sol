// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

/**
 * @title GasBenchmarkTest
 * @notice Standardized gas benchmark harness executing identical operation sequences
 *         with identical parameters across all four ERC lot token back ends.
 *         Measures cold and warm executions as well as multiple lot shapes.
 */
contract GasBenchmarkTest is BaseLotTest {
    ERC1155LotToken internal token1155;
    ERC1400LotToken internal token1400;
    ERC1400TokensValidator internal validator1400;
    ERC3643LotToken internal token3643;
    IdentityRegistry internal idRegistry3643;
    Compliance internal compliance3643;
    ERC7518LotToken internal token7518;
    ComplianceVoucherValidator internal voucherValidator7518;

    uint256 internal constant BENCH_MINT_MASS = 1000;
    uint256 internal constant BENCH_RETIRE_MASS = 200;
    uint256 internal constant BENCH_TRANSFER_MASS = 200;

    event GasResult(string standard, string operation, uint256 gasUsed);
    event GasResultWarm(string standard, string operation, uint256 gasUsed);
    event GasResultShape(string standard, string operation, string shape, uint256 gasUsed);

    function setUp() public {
        setUpActors();

        vm.startPrank(admin);

        // 1. ERC-1155 Baseline
        token1155 = new ERC1155LotToken("https://ipfs.io/ipfs/{id}.json", claimIssuer);

        // 2. ERC-1400
        validator1400 = new ERC1400TokensValidator();
        validator1400.setVerification(alice, true);
        validator1400.setVerification(bob, true);
        token1400 = new ERC1400LotToken(address(validator1400), claimIssuer);

        // 3. ERC-3643
        idRegistry3643 = new IdentityRegistry();
        compliance3643 = new Compliance();
        OnchainID aliceId = new OnchainID();
        OnchainID bobId = new OnchainID();
        idRegistry3643.registerIdentity(alice, aliceId, 360);
        idRegistry3643.registerIdentity(bob, bobId, 360);
        token3643 = new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            address(idRegistry3643),
            address(compliance3643),
            claimIssuer
        );
        compliance3643.bindToken(address(token3643));

        // 4. ERC-7518
        voucherValidator7518 = new ComplianceVoucherValidator(claimIssuer);
        voucherValidator7518.setVerification(alice, true);
        voucherValidator7518.setVerification(bob, true);
        token7518 = new ERC7518LotToken(
            "https://ipfs.io/ipfs/{id}.json",
            address(voucherValidator7518),
            claimIssuer
        );

        token1155.setAgent(address(this), true);
        token1400.setAgent(address(this), true);
        token3643.setAgent(address(this), true);
        token7518.setAgent(address(this), true);

        vm.stopPrank();
    }

    // --- Mint Benchmarks (Cold and Warm) ---
    function test_Benchmark_Mint_ERC1155() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "mintLot", gUsed);

        vm.prank(admin);
        g0 = gasleft();
        token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "mintLot", gWarm);
    }

    function test_Benchmark_Mint_ERC1400() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "mintLot", gUsed);

        vm.prank(admin);
        g0 = gasleft();
        token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "mintLot", gWarm);
    }

    function test_Benchmark_Mint_ERC3643() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "mintLot", gUsed);

        vm.prank(admin);
        g0 = gasleft();
        token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "mintLot", gWarm);
    }

    function test_Benchmark_Mint_ERC7518() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "mintLot", gUsed);

        vm.prank(admin);
        g0 = gasleft();
        token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "mintLot", gWarm);
    }

    // --- Split Benchmarks (Cold and Warm) ---
    function test_Benchmark_Split_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "split", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1155.split(lotId2, masses);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "split", gWarm);
    }

    function test_Benchmark_Split_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "split", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1400.split(lotId2, masses);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "split", gWarm);
    }

    function test_Benchmark_Split_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "split", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token3643.split(lotId2, masses);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "split", gWarm);
    }

    function test_Benchmark_Split_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "split", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token7518.split(lotId2, masses);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "split", gWarm);
    }

    // --- Merge Benchmarks (Cold and Warm) ---
    function test_Benchmark_Merge_ERC1155() public {
        vm.startPrank(admin);
        uint256 l1 = token1155.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token1155.mintLot(alice, 400, ORIGIN_B);
        uint256 l3 = token1155.mintLot(alice, 600, ORIGIN_A);
        uint256 l4 = token1155.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);
        uint256[] memory toMerge2 = _mergeIds(l3, l4);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "merge", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1155.merge(toMerge2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "merge", gWarm);
    }

    function test_Benchmark_Merge_ERC1400() public {
        vm.startPrank(admin);
        uint256 l1 = token1400.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token1400.mintLot(alice, 400, ORIGIN_B);
        uint256 l3 = token1400.mintLot(alice, 600, ORIGIN_A);
        uint256 l4 = token1400.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);
        uint256[] memory toMerge2 = _mergeIds(l3, l4);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "merge", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1400.merge(toMerge2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "merge", gWarm);
    }

    function test_Benchmark_Merge_ERC3643() public {
        vm.startPrank(admin);
        uint256 l1 = token3643.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token3643.mintLot(alice, 400, ORIGIN_B);
        uint256 l3 = token3643.mintLot(alice, 600, ORIGIN_A);
        uint256 l4 = token3643.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);
        uint256[] memory toMerge2 = _mergeIds(l3, l4);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "merge", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token3643.merge(toMerge2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "merge", gWarm);
    }

    function test_Benchmark_Merge_ERC7518() public {
        vm.startPrank(admin);
        uint256 l1 = token7518.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token7518.mintLot(alice, 400, ORIGIN_B);
        uint256 l3 = token7518.mintLot(alice, 600, ORIGIN_A);
        uint256 l4 = token7518.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);
        uint256[] memory toMerge2 = _mergeIds(l3, l4);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "merge", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token7518.merge(toMerge2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "merge", gWarm);
    }

    // --- Retire Benchmarks (Cold and Warm) ---
    function test_Benchmark_Retire_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "retire", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1155.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "retire", gWarm);
    }

    function test_Benchmark_Retire_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "retire", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1400.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "retire", gWarm);
    }

    function test_Benchmark_Retire_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "retire", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token3643.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "retire", gWarm);
    }

    function test_Benchmark_Retire_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "retire", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token7518.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "retire", gWarm);
    }

    // --- Freeze / Unfreeze Benchmarks (Cold and Warm) ---
    function test_Benchmark_Freeze_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);

        uint256 g0 = gasleft();
        token1155.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC1155", "freeze", gUsedFreeze);

        g0 = gasleft();
        token1155.freeze(lotId2);
        uint256 gWarmFreeze = g0 - gasleft();
        emit GasResultWarm("ERC1155", "freeze", gWarmFreeze);

        g0 = gasleft();
        token1155.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC1155", "unfreeze", gUsedUnfreeze);

        g0 = gasleft();
        token1155.unfreeze(lotId2);
        uint256 gWarmUnfreeze = g0 - gasleft();
        emit GasResultWarm("ERC1155", "unfreeze", gWarmUnfreeze);
    }

    function test_Benchmark_Freeze_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);

        uint256 g0 = gasleft();
        token1400.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC1400", "freeze", gUsedFreeze);

        g0 = gasleft();
        token1400.freeze(lotId2);
        uint256 gWarmFreeze = g0 - gasleft();
        emit GasResultWarm("ERC1400", "freeze", gWarmFreeze);

        g0 = gasleft();
        token1400.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC1400", "unfreeze", gUsedUnfreeze);

        g0 = gasleft();
        token1400.unfreeze(lotId2);
        uint256 gWarmUnfreeze = g0 - gasleft();
        emit GasResultWarm("ERC1400", "unfreeze", gWarmUnfreeze);
    }

    function test_Benchmark_Freeze_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);

        uint256 g0 = gasleft();
        token3643.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC3643", "freeze", gUsedFreeze);

        g0 = gasleft();
        token3643.freeze(lotId2);
        uint256 gWarmFreeze = g0 - gasleft();
        emit GasResultWarm("ERC3643", "freeze", gWarmFreeze);

        g0 = gasleft();
        token3643.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC3643", "unfreeze", gUsedUnfreeze);

        g0 = gasleft();
        token3643.unfreeze(lotId2);
        uint256 gWarmUnfreeze = g0 - gasleft();
        emit GasResultWarm("ERC3643", "unfreeze", gWarmUnfreeze);
    }

    function test_Benchmark_Freeze_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        vm.prank(admin);
        uint256 lotId2 = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);

        uint256 g0 = gasleft();
        token7518.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC7518", "freeze", gUsedFreeze);

        g0 = gasleft();
        token7518.freeze(lotId2);
        uint256 gWarmFreeze = g0 - gasleft();
        emit GasResultWarm("ERC7518", "freeze", gWarmFreeze);

        g0 = gasleft();
        token7518.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC7518", "unfreeze", gUsedUnfreeze);

        g0 = gasleft();
        token7518.unfreeze(lotId2);
        uint256 gWarmUnfreeze = g0 - gasleft();
        emit GasResultWarm("ERC7518", "unfreeze", gWarmUnfreeze);
    }

    // --- Transfer Verified Benchmarks (Cold and Warm) ---
    function test_Benchmark_TransferVerified_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "transferVerified", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1155.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "transferVerified", gWarm);
    }

    function test_Benchmark_TransferVerified_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "transferVerified", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token1400.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "transferVerified", gWarm);
    }

    function test_Benchmark_TransferVerified_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "transferVerified", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token3643.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "transferVerified", gWarm);
    }

    function test_Benchmark_TransferVerified_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "transferVerified", gUsed);

        vm.prank(alice);
        g0 = gasleft();
        token7518.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "transferVerified", gWarm);
    }

    // --- Accept Compliance Claim Benchmarks (Cold and Warm) ---
    function test_Benchmark_AcceptClaim_ERC1155() public {
        vm.startPrank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 lotId2 = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        vm.stopPrank();

        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token1155),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );
        (ILotToken.ComplianceClaim memory claim2, bytes memory sig2) = signClaim(
            address(token1155),
            lotId2,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token1155.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "acceptSignedClaim", gUsed);

        g0 = gasleft();
        token1155.acceptSignedClaim(lotId2, claim2, sig2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1155", "acceptSignedClaim", gWarm);
    }

    function test_Benchmark_AcceptClaim_ERC1400() public {
        vm.startPrank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 lotId2 = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        vm.stopPrank();

        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token1400),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );
        (ILotToken.ComplianceClaim memory claim2, bytes memory sig2) = signClaim(
            address(token1400),
            lotId2,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token1400.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "acceptSignedClaim", gUsed);

        g0 = gasleft();
        token1400.acceptSignedClaim(lotId2, claim2, sig2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC1400", "acceptSignedClaim", gWarm);
    }

    function test_Benchmark_AcceptClaim_ERC3643() public {
        vm.startPrank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 lotId2 = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        vm.stopPrank();

        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token3643),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );
        (ILotToken.ComplianceClaim memory claim2, bytes memory sig2) = signClaim(
            address(token3643),
            lotId2,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token3643.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "acceptSignedClaim", gUsed);

        g0 = gasleft();
        token3643.acceptSignedClaim(lotId2, claim2, sig2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC3643", "acceptSignedClaim", gWarm);
    }

    function test_Benchmark_AcceptClaim_ERC7518() public {
        vm.startPrank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 lotId2 = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_B);
        vm.stopPrank();

        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token7518),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );
        (ILotToken.ComplianceClaim memory claim2, bytes memory sig2) = signClaim(
            address(token7518),
            lotId2,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token7518.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "acceptSignedClaim", gUsed);

        g0 = gasleft();
        token7518.acceptSignedClaim(lotId2, claim2, sig2);
        uint256 gWarm = g0 - gasleft();
        emit GasResultWarm("ERC7518", "acceptSignedClaim", gWarm);
    }

    // --- Multi-Shape Benchmarks ---
    // Shape 1: Standard (1000 kg, 3-split: 400,350,250, 2-merge: 600+400)
    // Shape 2: Bulk Multi-split (5000 kg, 5-split: 1000x5, 3-merge: 1000x3)
    // Shape 3: Industrial (10000 kg, 2-split: 5000x2, 4-merge: 2500x4)

    function test_Benchmark_Shapes_ERC1155() public {
        // Shape 2: Split 5000 -> 5x 1000
        vm.prank(admin);
        uint256 lS2 = token1155.mintLot(alice, 5000, ORIGIN_A);
        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.split(lS2, _splitMassesShape2());
        emit GasResultShape("ERC1155", "split", "Shape2_5split", g0 - gasleft());

        // Shape 2: Merge 3x 1000 -> 3000
        vm.startPrank(admin);
        uint256 m1 = token1155.mintLot(alice, 1000, ORIGIN_A);
        uint256 m2 = token1155.mintLot(alice, 1000, ORIGIN_B);
        uint256 m3 = token1155.mintLot(alice, 1000, ORIGIN_A);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token1155.merge(_mergeIdsShape2(m1, m2, m3));
        emit GasResultShape("ERC1155", "merge", "Shape2_3merge", g0 - gasleft());

        // Shape 3: Split 10000 -> 2x 5000
        vm.prank(admin);
        uint256 lS3 = token1155.mintLot(alice, 10000, ORIGIN_A);
        vm.prank(alice);
        g0 = gasleft();
        token1155.split(lS3, _splitMassesShape3());
        emit GasResultShape("ERC1155", "split", "Shape3_2split", g0 - gasleft());

        // Shape 3: Merge 4x 2500 -> 10000
        vm.startPrank(admin);
        uint256 k1 = token1155.mintLot(alice, 2500, ORIGIN_A);
        uint256 k2 = token1155.mintLot(alice, 2500, ORIGIN_B);
        uint256 k3 = token1155.mintLot(alice, 2500, ORIGIN_A);
        uint256 k4 = token1155.mintLot(alice, 2500, ORIGIN_B);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token1155.merge(_mergeIdsShape3(k1, k2, k3, k4));
        emit GasResultShape("ERC1155", "merge", "Shape3_4merge", g0 - gasleft());
    }

    function test_Benchmark_Shapes_ERC1400() public {
        // Shape 2: Split 5000 -> 5x 1000
        vm.prank(admin);
        uint256 lS2 = token1400.mintLot(alice, 5000, ORIGIN_A);
        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.split(lS2, _splitMassesShape2());
        emit GasResultShape("ERC1400", "split", "Shape2_5split", g0 - gasleft());

        // Shape 2: Merge 3x 1000 -> 3000
        vm.startPrank(admin);
        uint256 m1 = token1400.mintLot(alice, 1000, ORIGIN_A);
        uint256 m2 = token1400.mintLot(alice, 1000, ORIGIN_B);
        uint256 m3 = token1400.mintLot(alice, 1000, ORIGIN_A);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token1400.merge(_mergeIdsShape2(m1, m2, m3));
        emit GasResultShape("ERC1400", "merge", "Shape2_3merge", g0 - gasleft());

        // Shape 3: Split 10000 -> 2x 5000
        vm.prank(admin);
        uint256 lS3 = token1400.mintLot(alice, 10000, ORIGIN_A);
        vm.prank(alice);
        g0 = gasleft();
        token1400.split(lS3, _splitMassesShape3());
        emit GasResultShape("ERC1400", "split", "Shape3_2split", g0 - gasleft());

        // Shape 3: Merge 4x 2500 -> 10000
        vm.startPrank(admin);
        uint256 k1 = token1400.mintLot(alice, 2500, ORIGIN_A);
        uint256 k2 = token1400.mintLot(alice, 2500, ORIGIN_B);
        uint256 k3 = token1400.mintLot(alice, 2500, ORIGIN_A);
        uint256 k4 = token1400.mintLot(alice, 2500, ORIGIN_B);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token1400.merge(_mergeIdsShape3(k1, k2, k3, k4));
        emit GasResultShape("ERC1400", "merge", "Shape3_4merge", g0 - gasleft());
    }

    function test_Benchmark_Shapes_ERC3643() public {
        // Shape 2: Split 5000 -> 5x 1000
        vm.prank(admin);
        uint256 lS2 = token3643.mintLot(alice, 5000, ORIGIN_A);
        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.split(lS2, _splitMassesShape2());
        emit GasResultShape("ERC3643", "split", "Shape2_5split", g0 - gasleft());

        // Shape 2: Merge 3x 1000 -> 3000
        vm.startPrank(admin);
        uint256 m1 = token3643.mintLot(alice, 1000, ORIGIN_A);
        uint256 m2 = token3643.mintLot(alice, 1000, ORIGIN_B);
        uint256 m3 = token3643.mintLot(alice, 1000, ORIGIN_A);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token3643.merge(_mergeIdsShape2(m1, m2, m3));
        emit GasResultShape("ERC3643", "merge", "Shape2_3merge", g0 - gasleft());

        // Shape 3: Split 10000 -> 2x 5000
        vm.prank(admin);
        uint256 lS3 = token3643.mintLot(alice, 10000, ORIGIN_A);
        vm.prank(alice);
        g0 = gasleft();
        token3643.split(lS3, _splitMassesShape3());
        emit GasResultShape("ERC3643", "split", "Shape3_2split", g0 - gasleft());

        // Shape 3: Merge 4x 2500 -> 10000
        vm.startPrank(admin);
        uint256 k1 = token3643.mintLot(alice, 2500, ORIGIN_A);
        uint256 k2 = token3643.mintLot(alice, 2500, ORIGIN_B);
        uint256 k3 = token3643.mintLot(alice, 2500, ORIGIN_A);
        uint256 k4 = token3643.mintLot(alice, 2500, ORIGIN_B);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token3643.merge(_mergeIdsShape3(k1, k2, k3, k4));
        emit GasResultShape("ERC3643", "merge", "Shape3_4merge", g0 - gasleft());
    }

    function test_Benchmark_Shapes_ERC7518() public {
        // Shape 2: Split 5000 -> 5x 1000
        vm.prank(admin);
        uint256 lS2 = token7518.mintLot(alice, 5000, ORIGIN_A);
        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.split(lS2, _splitMassesShape2());
        emit GasResultShape("ERC7518", "split", "Shape2_5split", g0 - gasleft());

        // Shape 2: Merge 3x 1000 -> 3000
        vm.startPrank(admin);
        uint256 m1 = token7518.mintLot(alice, 1000, ORIGIN_A);
        uint256 m2 = token7518.mintLot(alice, 1000, ORIGIN_B);
        uint256 m3 = token7518.mintLot(alice, 1000, ORIGIN_A);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token7518.merge(_mergeIdsShape2(m1, m2, m3));
        emit GasResultShape("ERC7518", "merge", "Shape2_3merge", g0 - gasleft());

        // Shape 3: Split 10000 -> 2x 5000
        vm.prank(admin);
        uint256 lS3 = token7518.mintLot(alice, 10000, ORIGIN_A);
        vm.prank(alice);
        g0 = gasleft();
        token7518.split(lS3, _splitMassesShape3());
        emit GasResultShape("ERC7518", "split", "Shape3_2split", g0 - gasleft());

        // Shape 3: Merge 4x 2500 -> 10000
        vm.startPrank(admin);
        uint256 k1 = token7518.mintLot(alice, 2500, ORIGIN_A);
        uint256 k2 = token7518.mintLot(alice, 2500, ORIGIN_B);
        uint256 k3 = token7518.mintLot(alice, 2500, ORIGIN_A);
        uint256 k4 = token7518.mintLot(alice, 2500, ORIGIN_B);
        vm.stopPrank();
        vm.prank(alice);
        g0 = gasleft();
        token7518.merge(_mergeIdsShape3(k1, k2, k3, k4));
        emit GasResultShape("ERC7518", "merge", "Shape3_4merge", g0 - gasleft());
    }

    // --- Helpers ---
    function _splitMasses() internal pure returns (uint256[] memory m) {
        m = new uint256[](3);
        m[0] = 400;
        m[1] = 350;
        m[2] = 250;
    }

    function _splitMassesShape2() internal pure returns (uint256[] memory m) {
        m = new uint256[](5);
        m[0] = 1000;
        m[1] = 1000;
        m[2] = 1000;
        m[3] = 1000;
        m[4] = 1000;
    }

    function _splitMassesShape3() internal pure returns (uint256[] memory m) {
        m = new uint256[](2);
        m[0] = 5000;
        m[1] = 5000;
    }

    function _mergeIds(uint256 l1, uint256 l2) internal pure returns (uint256[] memory toMerge) {
        toMerge = new uint256[](2);
        toMerge[0] = l1;
        toMerge[1] = l2;
    }

    function _mergeIdsShape2(uint256 l1, uint256 l2, uint256 l3) internal pure returns (uint256[] memory toMerge) {
        toMerge = new uint256[](3);
        toMerge[0] = l1;
        toMerge[1] = l2;
        toMerge[2] = l3;
    }

    function _mergeIdsShape3(
        uint256 l1,
        uint256 l2,
        uint256 l3,
        uint256 l4
    ) internal pure returns (uint256[] memory toMerge) {
        toMerge = new uint256[](4);
        toMerge[0] = l1;
        toMerge[1] = l2;
        toMerge[2] = l3;
        toMerge[3] = l4;
    }
}

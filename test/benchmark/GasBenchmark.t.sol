// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

/**
 * @title GasBenchmarkTest
 * @notice Standardized gas benchmark harness executing identical operation sequences
 *         with identical parameters across all four ERC lot token back ends.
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

    // --- Mint Benchmarks ---
    function test_Benchmark_Mint_ERC1155() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "mintLot", gUsed);
    }

    function test_Benchmark_Mint_ERC1400() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "mintLot", gUsed);
    }

    function test_Benchmark_Mint_ERC3643() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "mintLot", gUsed);
    }

    function test_Benchmark_Mint_ERC7518() public {
        vm.prank(admin);
        uint256 g0 = gasleft();
        token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "mintLot", gUsed);
    }

    // --- Split Benchmarks ---
    function test_Benchmark_Split_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "split", gUsed);
    }

    function test_Benchmark_Split_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "split", gUsed);
    }

    function test_Benchmark_Split_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "split", gUsed);
    }

    function test_Benchmark_Split_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        uint256[] memory masses = _splitMasses();

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.split(lotId, masses);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "split", gUsed);
    }

    // --- Merge Benchmarks ---
    function test_Benchmark_Merge_ERC1155() public {
        vm.startPrank(admin);
        uint256 l1 = token1155.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token1155.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "merge", gUsed);
    }

    function test_Benchmark_Merge_ERC1400() public {
        vm.startPrank(admin);
        uint256 l1 = token1400.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token1400.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "merge", gUsed);
    }

    function test_Benchmark_Merge_ERC3643() public {
        vm.startPrank(admin);
        uint256 l1 = token3643.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token3643.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "merge", gUsed);
    }

    function test_Benchmark_Merge_ERC7518() public {
        vm.startPrank(admin);
        uint256 l1 = token7518.mintLot(alice, 600, ORIGIN_A);
        uint256 l2 = token7518.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();
        uint256[] memory toMerge = _mergeIds(l1, l2);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.merge(toMerge);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "merge", gUsed);
    }

    // --- Retire Benchmarks ---
    function test_Benchmark_Retire_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "retire", gUsed);
    }

    function test_Benchmark_Retire_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "retire", gUsed);
    }

    function test_Benchmark_Retire_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "retire", gUsed);
    }

    function test_Benchmark_Retire_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.retire(lotId, BENCH_RETIRE_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "retire", gUsed);
    }

    // --- Freeze / Unfreeze Benchmarks ---
    function test_Benchmark_Freeze_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        uint256 g0 = gasleft();
        token1155.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC1155", "freeze", gUsedFreeze);

        g0 = gasleft();
        token1155.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC1155", "unfreeze", gUsedUnfreeze);
    }

    function test_Benchmark_Freeze_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        uint256 g0 = gasleft();
        token1400.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC1400", "freeze", gUsedFreeze);

        g0 = gasleft();
        token1400.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC1400", "unfreeze", gUsedUnfreeze);
    }

    function test_Benchmark_Freeze_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        uint256 g0 = gasleft();
        token3643.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC3643", "freeze", gUsedFreeze);

        g0 = gasleft();
        token3643.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC3643", "unfreeze", gUsedUnfreeze);
    }

    function test_Benchmark_Freeze_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        uint256 g0 = gasleft();
        token7518.freeze(lotId);
        uint256 gUsedFreeze = g0 - gasleft();
        emit GasResult("ERC7518", "freeze", gUsedFreeze);

        g0 = gasleft();
        token7518.unfreeze(lotId);
        uint256 gUsedUnfreeze = g0 - gasleft();
        emit GasResult("ERC7518", "unfreeze", gUsedUnfreeze);
    }

    // --- Transfer Verified Benchmarks ---
    function test_Benchmark_TransferVerified_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1155.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "transferVerified", gUsed);
    }

    function test_Benchmark_TransferVerified_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token1400.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "transferVerified", gUsed);
    }

    function test_Benchmark_TransferVerified_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token3643.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "transferVerified", gUsed);
    }

    function test_Benchmark_TransferVerified_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);

        vm.prank(alice);
        uint256 g0 = gasleft();
        token7518.transferLot(bob, lotId, BENCH_TRANSFER_MASS);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "transferVerified", gUsed);
    }

    // --- Accept Compliance Claim Benchmarks ---
    function test_Benchmark_AcceptClaim_ERC1155() public {
        vm.prank(admin);
        uint256 lotId = token1155.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token1155),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token1155.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1155", "acceptSignedClaim", gUsed);
    }

    function test_Benchmark_AcceptClaim_ERC1400() public {
        vm.prank(admin);
        uint256 lotId = token1400.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token1400),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token1400.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC1400", "acceptSignedClaim", gUsed);
    }

    function test_Benchmark_AcceptClaim_ERC3643() public {
        vm.prank(admin);
        uint256 lotId = token3643.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token3643),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token3643.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC3643", "acceptSignedClaim", gUsed);
    }

    function test_Benchmark_AcceptClaim_ERC7518() public {
        vm.prank(admin);
        uint256 lotId = token7518.mintLot(alice, BENCH_MINT_MASS, ORIGIN_A);
        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token7518),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            block.timestamp + 1 days,
            0
        );

        uint256 g0 = gasleft();
        token7518.acceptSignedClaim(lotId, claim, sig);
        uint256 gUsed = g0 - gasleft();
        emit GasResult("ERC7518", "acceptSignedClaim", gUsed);
    }

    // --- Helpers ---
    function _splitMasses() internal pure returns (uint256[] memory m) {
        m = new uint256[](3);
        m[0] = 400;
        m[1] = 350;
        m[2] = 250;
    }

    function _mergeIds(uint256 l1, uint256 l2) internal pure returns (uint256[] memory toMerge) {
        toMerge = new uint256[](2);
        toMerge[0] = l1;
        toMerge[1] = l2;
    }
}

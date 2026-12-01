// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

contract ERC1155LotTokenTest is BaseLotTest {
    ERC1155LotToken internal token;

    function setUp() public {
        setUpActors();
        vm.prank(admin);
        token = new ERC1155LotToken("https://ipfs.io/ipfs/{id}.json", claimIssuer);
    }

    function test_MintLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        assertEq(lotId, 1);
        assertEq(token.totalActiveMass(), 1000);
        assertEq(token.lotBalanceOf(alice, lotId), 1000);

        ILotToken.LotMetadata memory meta = token.getLot(lotId);
        assertEq(meta.mass, 1000);
        assertEq(meta.originHash, ORIGIN_A);
        assertFalse(meta.isFrozen);
    }

    function test_SplitLot() public {
        vm.prank(admin);
        uint256 parentLotId = token.mintLot(alice, 1000, ORIGIN_A);

        uint256[] memory splitMasses = new uint256[](3);
        splitMasses[0] = 400;
        splitMasses[1] = 350;
        splitMasses[2] = 250;

        vm.prank(alice);
        uint256[] memory newLots = token.split(parentLotId, splitMasses);

        assertEq(newLots.length, 3);
        assertEq(token.totalActiveMass(), 1000);
        assertEq(token.lotBalanceOf(alice, parentLotId), 0);
        assertEq(token.lotBalanceOf(alice, newLots[0]), 400);
        assertEq(token.lotBalanceOf(alice, newLots[1]), 350);
        assertEq(token.lotBalanceOf(alice, newLots[2]), 250);

        // Mismatched split mass must revert
        uint256[] memory badMasses = new uint256[](2);
        badMasses[0] = 300;
        badMasses[1] = 200;
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.MassBalanceMismatch.selector, 400, 500)
        );
        token.split(newLots[0], badMasses);
    }

    function test_MergeLots() public {
        vm.startPrank(admin);
        uint256 lot1 = token.mintLot(alice, 600, ORIGIN_A);
        uint256 lot2 = token.mintLot(alice, 400, ORIGIN_B);
        vm.stopPrank();

        uint256[] memory toMerge = new uint256[](2);
        toMerge[0] = lot1;
        toMerge[1] = lot2;

        vm.prank(alice);
        uint256 mergedLotId = token.merge(toMerge);

        assertEq(token.totalActiveMass(), 1000);
        assertEq(token.lotBalanceOf(alice, lot1), 0);
        assertEq(token.lotBalanceOf(alice, lot2), 0);
        assertEq(token.lotBalanceOf(alice, mergedLotId), 1000);

        ILotToken.LotMetadata memory meta = token.getLot(mergedLotId);
        assertEq(meta.mass, 1000);
        assertTrue(meta.originHash != bytes32(0));
    }

    function test_RetireLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(alice);
        token.retire(lotId, 300);

        assertEq(token.totalActiveMass(), 700);
        assertEq(token.lotBalanceOf(alice, lotId), 700);

        // Retiring more than available reverts
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.InsufficientLotBalance.selector, lotId, 700, 800)
        );
        token.retire(lotId, 800);
    }

    function test_FreezeAndImmovable() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(admin);
        token.freeze(lotId);
        assertTrue(token.isLotFrozen(lotId));

        // Transferring frozen lot must revert
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, lotId));
        token.transferLot(bob, lotId, 200);

        // Splitting frozen lot must revert
        uint256[] memory splitMasses = new uint256[](2);
        splitMasses[0] = 500;
        splitMasses[1] = 500;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, lotId));
        token.split(lotId, splitMasses);

        // Unfreeze allows transfer
        vm.prank(admin);
        token.unfreeze(lotId);
        assertFalse(token.isLotFrozen(lotId));

        vm.prank(alice);
        token.transferLot(bob, lotId, 200);
        assertEq(token.lotBalanceOf(bob, lotId), 200);
        assertEq(token.lotBalanceOf(alice, lotId), 800);
    }

    function test_TransferToUnverifiedSucceedsOnBaseline() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        // In baseline ERC-1155, transfers to unverified party charlie succeed
        vm.prank(alice);
        token.transferLot(charlie, lotId, 500);

        assertEq(token.lotBalanceOf(charlie, lotId), 500);
    }

    function test_AcceptSignedComplianceClaim() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        uint256 validUntil = block.timestamp + 1 days;
        (ILotToken.ComplianceClaim memory claim, bytes memory sig) = signClaim(
            address(token),
            lotId,
            EUDR_CLAIM_TYPE,
            1,
            validUntil,
            0
        );

        token.acceptSignedClaim(lotId, claim, sig);

        ILotToken.LotMetadata memory meta = token.getLot(lotId);
        assertTrue(meta.complianceClaimHash != bytes32(0));

        // Replay of same nonce must revert
        vm.expectRevert(abi.encodeWithSelector(ILotToken.InvalidNonce.selector, 1, 0));
        token.acceptSignedClaim(lotId, claim, sig);
    }
}

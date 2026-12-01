// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

contract ERC3643LotTokenTest is BaseLotTest {
    IdentityRegistry internal idRegistry;
    Compliance internal compliance;
    ERC3643LotToken internal token;

    OnchainID internal aliceId;
    OnchainID internal bobId;

    function setUp() public {
        setUpActors();
        vm.startPrank(admin);

        idRegistry = new IdentityRegistry();
        compliance = new Compliance();

        aliceId = new OnchainID();
        bobId = new OnchainID();

        idRegistry.registerIdentity(alice, aliceId, 360); // Indonesia ISO country code
        idRegistry.registerIdentity(bob, bobId, 360);
        // charlie is left unregistered / unverified

        token = new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            address(idRegistry),
            address(compliance),
            claimIssuer
        );

        compliance.bindToken(address(token));
        vm.stopPrank();
    }

    function test_MintLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        assertEq(lotId, 1);
        assertEq(token.totalActiveMass(), 1000);
        assertEq(token.lotBalanceOf(alice, lotId), 1000);
        assertEq(token.balanceOf(alice), 1000);
        assertEq(token.totalSupply(), 1000);

        ILotToken.LotMetadata memory meta = token.getLot(lotId);
        assertEq(meta.mass, 1000);
        assertEq(meta.originHash, ORIGIN_A);
        assertFalse(meta.isFrozen);
    }

    function test_MintToUnverifiedReverts() public {
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.TransferNotAllowed.selector, address(0), charlie, 0)
        );
        token.mintLot(charlie, 1000, ORIGIN_A);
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
        assertEq(token.balanceOf(alice), 1000);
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
        assertEq(token.balanceOf(alice), 1000);
    }

    function test_RetireLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(alice);
        token.retire(lotId, 300);

        assertEq(token.totalActiveMass(), 700);
        assertEq(token.lotBalanceOf(alice, lotId), 700);
        assertEq(token.balanceOf(alice), 700);
        assertEq(token.totalSupply(), 700);
    }

    function test_FreezeAndImmovable() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(admin);
        token.freeze(lotId);
        assertTrue(token.isLotFrozen(lotId));

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, lotId));
        token.transferLot(bob, lotId, 200);

        vm.prank(admin);
        token.unfreeze(lotId);
        assertFalse(token.isLotFrozen(lotId));

        vm.prank(alice);
        token.transferLot(bob, lotId, 200);
        assertEq(token.lotBalanceOf(bob, lotId), 200);
    }

    function test_AddressFreeze() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(admin);
        token.setAddressFrozen(alice, true);

        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ERC3643LotToken.AddressIsFrozen.selector, alice)
        );
        token.transferLot(bob, lotId, 200);
    }

    function test_TransferToVerifiedSucceeds() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(alice);
        token.transferLot(bob, lotId, 400);

        assertEq(token.lotBalanceOf(alice, lotId), 600);
        assertEq(token.lotBalanceOf(bob, lotId), 400);
        assertEq(token.balanceOf(alice), 600);
        assertEq(token.balanceOf(bob), 400);
    }

    function test_TransferToUnverifiedReverts() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        // Charlie has no registered OnchainID in IdentityRegistry
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.TransferNotAllowed.selector, alice, charlie, lotId)
        );
        token.transferLot(charlie, lotId, 400);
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
    }
}

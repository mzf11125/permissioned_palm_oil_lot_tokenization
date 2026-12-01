// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

contract ERC7518LotTokenTest is BaseLotTest {
    uint256 internal voucherSignerKey = 0xB0B5;
    address internal voucherSigner;

    ComplianceVoucherValidator internal voucherValidator;
    ERC7518LotToken internal token;

    function setUp() public {
        setUpActors();
        voucherSigner = vm.addr(voucherSignerKey);
        vm.label(voucherSigner, "VoucherSigner");

        vm.startPrank(admin);
        voucherValidator = new ComplianceVoucherValidator(voucherSigner);
        voucherValidator.setVerification(alice, true);
        voucherValidator.setVerification(bob, true);
        // charlie is left unverified

        token = new ERC7518LotToken(
            "https://ipfs.io/ipfs/{id}.json",
            address(voucherValidator),
            claimIssuer
        );
        vm.stopPrank();
    }

    function _signVoucher(
        address from,
        address to,
        uint256 id,
        uint256 amount
    ) internal view returns (bytes memory) {
        uint256 validUntil = block.timestamp + 1 hours;
        uint256 nonce = 1;
        bytes32 digest = voucherValidator.computeVoucherHash(
            address(token),
            from,
            to,
            id,
            amount,
            validUntil,
            nonce
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(voucherSignerKey, digest);
        bytes memory sig = abi.encodePacked(r, s, v);
        return abi.encode(validUntil, nonce, sig);
    }

    function test_MintLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        assertEq(lotId, 1);
        assertEq(token.totalActiveMass(), 1000);
        assertEq(token.lotBalanceOf(alice, lotId), 1000);
        assertEq(token.transferableBalance(alice, lotId), 1000);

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
    }

    function test_RetireLot() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(alice);
        token.retire(lotId, 300);

        assertEq(token.totalActiveMass(), 700);
        assertEq(token.lotBalanceOf(alice, lotId), 700);
    }

    function test_FreezeAndImmovable() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(admin);
        token.freeze(lotId);
        assertTrue(token.isLotFrozen(lotId));
        assertTrue(token.isTransferRestricted(lotId));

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
        token.freezeAddress(alice, "");

        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ERC7518LotToken.AddressIsFrozen.selector, alice)
        );
        token.transferLot(bob, lotId, 200);
    }

    function test_TokenLocking() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        // Lock 400 kg until block.timestamp + 100
        uint256 release = block.timestamp + 100;
        vm.prank(admin);
        token.lockTokens(alice, lotId, 400, release);

        assertEq(token.lockedBalanceOf(alice, lotId), 400);
        assertEq(token.transferableBalance(alice, lotId), 600);

        // Trying to transfer more than transferable (700 > 600) reverts
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.TransferNotAllowed.selector, alice, bob, lotId)
        );
        token.transferLot(bob, lotId, 700);

        // Transferring 600 succeeds
        vm.prank(alice);
        token.transferLot(bob, lotId, 600);
        assertEq(token.lotBalanceOf(bob, lotId), 600);

        // Advance time past lock release
        vm.warp(release + 1);
        token.unlockToken(alice, lotId);
        assertEq(token.transferableBalance(alice, lotId), 400);

        vm.prank(alice);
        token.transferLot(bob, lotId, 400);
        assertEq(token.lotBalanceOf(bob, lotId), 1000);
    }

    function test_TransferToVerifiedSucceeds() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        vm.prank(alice);
        token.transferLot(bob, lotId, 400);

        assertEq(token.lotBalanceOf(alice, lotId), 600);
        assertEq(token.lotBalanceOf(bob, lotId), 400);
    }

    function test_TransferToUnverifiedRevertsWithoutVoucher() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        // Charlie is unverified and has no voucher
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(ILotToken.TransferNotAllowed.selector, alice, charlie, lotId)
        );
        token.transferLot(charlie, lotId, 400);
    }

    function test_TransferToUnverifiedWithSignedVoucherSucceeds() public {
        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, 1000, ORIGIN_A);

        // Generate dynamic compliance voucher for Charlie
        bytes memory voucher = _signVoucher(alice, charlie, lotId, 400);

        // Verify canTransfer evaluates true with voucher
        assertTrue(token.canTransfer(alice, charlie, lotId, 400, voucher));

        // Execute safeTransferFrom with voucher in data
        vm.prank(alice);
        token.safeTransferFrom(alice, charlie, lotId, 400, voucher);

        assertEq(token.lotBalanceOf(charlie, lotId), 400);
        assertEq(token.lotBalanceOf(alice, lotId), 600);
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

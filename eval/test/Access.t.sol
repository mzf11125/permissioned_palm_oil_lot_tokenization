// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Access control, bypass and desync regression tests.
/// Hostile audit findings F1-F18 are verified here as resolved regression tests.
contract AccessTest is EvalFixture {
    function setUp() public {
        _deploy();
    }

    // ---- unauthenticated state changes (F1, F2) -------------------------------------------------
    function test_regression_unauthorizedMintReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(mallory);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].mintLot(alice, 1_000, ORIGIN);
        }
    }

    function test_regression_unauthorizedFreezeAndUnfreezeReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);

            // Mallory cannot freeze
            vm.prank(mallory);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].freeze(id);
            assertFalse(toks[i].isLotFrozen(id));

            // Admin can freeze
            vm.prank(admin);
            toks[i].freeze(id);
            assertTrue(toks[i].isLotFrozen(id));

            // Frozen lot cannot be transferred
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, id));
            toks[i].transferLot(bob, id, 1);

            // Mallory cannot unfreeze
            vm.prank(mallory);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].unfreeze(id);
            assertTrue(toks[i].isLotFrozen(id));

            // Admin can unfreeze
            vm.prank(admin);
            toks[i].unfreeze(id);
            assertFalse(toks[i].isLotFrozen(id));
        }
    }

    function test_regression_mintMaxMassRevertsAndDoesNotBrick() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(alice, type(uint256).max, ORIGIN);

            // Normal mint still succeeds afterwards without bricking
            uint256 id = _mint(i, alice, 100);
            assertEq(toks[i].lotBalanceOf(alice, id), 100);
        }
    }

    function test_OK_massOverflowInSplitReverts() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory m = new uint256[](3);
            m[0] = type(uint256).max - 50;
            m[1] = 100;
            m[2] = 50; // wraps to 100 without checked math
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m);
        }
    }

    // ---- ERC-7518: voucher/verification enforcement on native entry points (F3) ---
    function test_regression_7518_safeTransferFromEnforcesVerification() public {
        uint256 id = _mint(3, alice, 100);
        vm.prank(alice);
        vm.expectRevert();
        toks[3].transferLot(mallory, id, 10); // gated path reverts

        vm.prank(alice);
        vm.expectRevert();
        ERC7518LotToken(address(toks[3])).safeTransferFrom(alice, mallory, id, 10, ""); // native safeTransferFrom also reverts

        uint256[] memory ids = new uint256[](1);
        ids[0] = id;
        uint256[] memory vs = new uint256[](1);
        vs[0] = 5;
        vm.prank(alice);
        vm.expectRevert();
        ERC7518LotToken(address(toks[3])).safeBatchTransferFrom(alice, mallory, ids, vs, ""); // safeBatchTransferFrom also reverts
    }

    function test_OK_1155_baseline_isPermissionlessByDesign() public {
        uint256 id = _mint(0, alice, 100);
        vm.prank(alice);
        toks[0].transferLot(mallory, id, 10);
        assertEq(toks[0].lotBalanceOf(mallory, id), 10);
    }

    function test_OK_1400_and_3643_blockUnverified() public {
        for (uint256 i = 1; i <= 2; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(mallory, id, 10);
        }
    }

    // ---- ERC-3643: native ERC-20 transfer reverted to prevent ledger desync (F4) --------------------
    function test_regression_3643_erc20TransferRevertsToPreventDesync() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        t.freeze(id);
        vm.prank(alice);
        vm.expectRevert();
        t.transferLot(bob, id, 10); // lot path respects freeze

        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.GenericTransferDisabled.selector);
        t.transfer(bob, 10); // ERC-20 generic transfer reverts

        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.GenericTransferDisabled.selector);
        t.transferFrom(alice, bob, 10); // ERC-20 generic transferFrom reverts
    }

    // ---- ERC-1400: redeemByPartition respects freeze and mass accounting (F5) ----------------
    function test_regression_1400_redeemByPartitionRespectsFreezeAndAccounting() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(admin);
        t.freeze(id);

        vm.prank(alice);
        vm.expectRevert();
        t.retire(id, 10);

        vm.prank(alice);
        vm.expectRevert(); // Cannot redeem frozen lot
        t.redeemByPartition(bytes32(id), 100, "");

        // When unfreezing, redeemByPartition updates lot metadata and totalActiveMass
        vm.prank(admin);
        t.unfreeze(id);

        vm.prank(alice);
        t.redeemByPartition(bytes32(id), 40, "");
        assertEq(t.lotBalanceOf(alice, id), 60);
        assertEq(t.getLot(id).mass, 60, "lot metadata decremented");
        assertEq(t.totalActiveMass(), 60, "global mass decremented");
    }

    function test_regression_1400_partitionsOfUpdatedForReceiver() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(alice);
        t.transferLot(bob, id, 10);
        assertEq(t.lotBalanceOf(bob, id), 10);
        bytes32[] memory parts = t.partitionsOf(bob);
        assertEq(parts.length, 1, "ERC-1410 partitionsOf updated for receiver");
        assertEq(parts[0], bytes32(id));
    }

    function test_regression_1400_ownerIssueByPartitionDisabled() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(admin);
        vm.expectRevert(ILotToken.Unauthorized.selector);
        t.issueByPartition(bytes32(id), mallory, 1_000_000, ""); // Unauthorized
    }

    // ---- ERC-3643 simplified identity and partial freeze enforcement (F9) ------------------
    function test_regression_3643_identityPresenceOnly_simplified() public {
        OnchainID empty = new OnchainID();
        vm.prank(admin);
        reg3643.registerIdentity(mallory, empty, 840);
        assertTrue(reg3643.isVerified(mallory), "verified in simplified 3643 model");
        uint256 id = _mint(2, alice, 100);
        vm.prank(alice);
        toks[2].transferLot(mallory, id, 10);
        assertEq(toks[2].lotBalanceOf(mallory, id), 10);
    }

    function test_regression_3643_partialFreezeEnforced() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        t.freezePartialTokens(alice, 100);
        vm.prank(alice);
        vm.expectRevert(); // Now enforced: partial frozen tokens cannot be transferred
        t.transferLot(bob, id, 100);
    }

    function test_regression_frozenAddressBlockedOnBoth_3643_and_7518() public {
        uint256 a3 = _mint(2, alice, 100);
        uint256 a7 = _mint(3, alice, 100);
        vm.prank(admin);
        ERC3643LotToken(address(toks[2])).setAddressFrozen(alice, true);
        vm.prank(admin);
        ERC7518LotToken(address(toks[3])).freezeAddress(alice, "");
        uint256[] memory m = new uint256[](2);
        m[0] = 40;
        m[1] = 60;

        vm.prank(alice);
        vm.expectRevert();
        toks[2].split(a3, m); // 3643 blocks split for frozen address

        vm.prank(alice);
        vm.expectRevert();
        toks[3].split(a7, m); // 7518 blocks split for frozen address
    }

    // ---- ERC-7518 spec compliance (F11) ---------------------------------------------------
    function test_regression_7518_forceTransferCompliesWithSpec() public {
        ERC7518LotToken t = ERC7518LotToken(address(toks[3]));
        uint256 id = _mint(3, alice, 100);

        // Spec: MUST revert if from is NOT frozen
        vm.prank(admin);
        vm.expectRevert();
        t.forceTransfer(alice, bob, id, 10, "");

        // Spec: from frozen is the intended recovery case, bypasses restrictions
        vm.prank(admin);
        t.freezeAddress(alice, "");
        vm.prank(admin);
        t.forceTransfer(alice, bob, id, 10, "");
        assertEq(t.lotBalanceOf(bob, id), 10);
    }

    function test_regression_7518_voucherPathBoundAndConsumed() public {
        uint256 id = _mint(3, alice, 100);
        bytes memory voucherData;
        {
            uint256 validUntil = block.timestamp + 1 hours;
            bytes32 digest = v7518.computeVoucherHash(address(toks[3]), alice, mallory, id, 10, validUntil, 1);
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerKey, digest);
            voucherData = abi.encode(validUntil, uint256(1), abi.encodePacked(r, s, v));
        }

        ERC7518LotToken t = ERC7518LotToken(address(toks[3]));
        assertTrue(t.canTransfer(alice, mallory, id, 10, voucherData));

        // Transfer with voucher succeeds
        vm.prank(alice);
        t.transferLotWithVoucher(mallory, id, 10, voucherData);
        assertEq(t.lotBalanceOf(mallory, id), 10);

        // Voucher is consumed; replay reverts
        assertFalse(t.canTransfer(alice, mallory, id, 10, voucherData));
        vm.prank(alice);
        vm.expectRevert();
        t.transferLotWithVoucher(mallory, id, 10, voucherData);

        // Cross-contract replay rejected
        vm.startPrank(admin);
        ComplianceVoucherValidator v2 = new ComplianceVoucherValidator(issuer);
        vm.stopPrank();
        assertFalse(v2.isValidTransfer(address(toks[3]), alice, mallory, id, 10, voucherData));
    }

    // ---- revocation (F13) -----------------------------------------------------------------
    function test_regression_revokedHolderBlockedOnSplitMergeRetire() public {
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        reg3643.deleteIdentity(alice);
        vm.prank(alice);
        vm.expectRevert();
        toks[2].retire(id, 10); // Blocked on 3643

        uint256 id1 = _mint(1, alice, 100);
        vm.prank(admin);
        v1400.setVerification(alice, false);
        vm.prank(alice);
        vm.expectRevert();
        toks[1].retire(id1, 10); // Blocked on 1400
    }

    function test_zeroAmountTransfers() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            try toks[i].transferLot(mallory, id, 0) {
                assertEq(i, 0, "only the permissionless baseline accepts a 0 transfer to an unverified holder");
            } catch {
                assertTrue(i != 0);
            }
            vm.prank(alice);
            vm.expectRevert();
            toks[i].retire(id, 0);
        }
    }

    function test_OK_zeroMassMintAndSplit() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(alice, 0, ORIGIN);
            uint256 id = _mint(i, alice, 100);
            uint256[] memory m = new uint256[](2);
            m[0] = 100;
            m[1] = 0;
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m);
        }
    }

    function test_OK_doubleSplitAndDuplicateMergeRevert() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory m = new uint256[](2);
            m[0] = 30;
            m[1] = 70;
            vm.prank(alice);
            toks[i].split(id, m);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m); // parent is empty now
            uint256 b = _mint(i, alice, 50);
            uint256[] memory ids = new uint256[](2);
            ids[0] = b;
            ids[1] = b;
            vm.prank(alice);
            vm.expectRevert();
            toks[i].merge(ids);
        }
    }

    function test_OK_frozenLotCannotBeMergedSplitRetiredOrTransferred() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 f = _mint(i, alice, 100);
            uint256 g = _mint(i, alice, 50);
            vm.prank(admin);
            toks[i].freeze(f);
            uint256[] memory ids = new uint256[](2);
            ids[0] = f;
            ids[1] = g;
            uint256[] memory m = new uint256[](2);
            m[0] = 40;
            m[1] = 60;
            vm.startPrank(alice);
            vm.expectRevert();
            toks[i].merge(ids);
            vm.expectRevert();
            toks[i].split(f, m);
            vm.expectRevert();
            toks[i].retire(f, 1);
            vm.expectRevert();
            toks[i].transferLot(bob, f, 1);
            vm.stopPrank();
        }
    }

    function test_OK_batchTransferOfFrozenLotBlocked_1155_7518() public {
        for (uint256 k = 0; k < 2; k++) {
            uint256 i = k == 0 ? 0 : 3;
            uint256 f = _mint(i, alice, 100);
            vm.prank(admin);
            toks[i].freeze(f);
            uint256[] memory ids = new uint256[](1);
            ids[0] = f;
            uint256[] memory vs = new uint256[](1);
            vs[0] = 1;
            vm.prank(alice);
            vm.expectRevert();
            ERC1155(address(toks[i])).safeBatchTransferFrom(alice, bob, ids, vs, "");
        }
    }

    // ---- claim semantics (F8) -------------------------------------------------------------
    function test_regression_claimsGateTransfersWhenRequired() public {
        for (uint256 i = 1; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(admin);
            toks[i].setClaimRequired(id, true);

            // Transfer without claim reverts
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.ComplianceClaimRequired.selector, id));
            toks[i].transferLot(bob, id, 1);

            // Accept claim
            ILotToken.ComplianceClaim memory c =
                ILotToken.ComplianceClaim(id, CT, 1, block.timestamp + 1 days, 0);
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            vm.prank(mallory);
            toks[i].acceptSignedClaim(id, c, sig);
            assertTrue(toks[i].getLot(id).complianceClaimHash != bytes32(0));

            // Now transfer succeeds
            vm.prank(alice);
            toks[i].transferLot(bob, id, 1);
            assertEq(toks[i].lotBalanceOf(bob, id), 1);
        }
    }

    function test_regression_claimExpiryStoredAndEnforced() public {
        uint256 id = _mint(2, alice, 100);
        uint256 expiry = block.timestamp + 1 days;
        ILotToken.ComplianceClaim memory c0 = ILotToken.ComplianceClaim(id, CT, 1, expiry, 0);
        toks[2].acceptSignedClaim(id, c0, _sign(address(toks[2]), issuerKey, c0));
        assertEq(toks[2].getLot(id).claimExpiry, expiry, "claim expiry stored on metadata");

        vm.prank(admin);
        toks[2].setClaimRequired(id, true);

        // Before expiry: transfer works
        vm.prank(alice);
        toks[2].transferLot(bob, id, 1);

        // After expiry: transfer reverts
        skip(2 days);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.ClaimExpired.selector, expiry, block.timestamp));
        toks[2].transferLot(bob, id, 1);
    }

    function test_regression_mergeAndSplitPreserveClaims() public {
        uint256 a = _mint(2, alice, 100);
        uint256 b = _mint(2, alice, 50);
        ILotToken.ComplianceClaim memory c = ILotToken.ComplianceClaim(a, CT, 1, block.timestamp + 1 days, 0);
        toks[2].acceptSignedClaim(a, c, _sign(address(toks[2]), issuerKey, c));

        // Merging certified lot with uncertified lot drops claim (mass balance contamination)
        uint256[] memory ids = new uint256[](2);
        ids[0] = a;
        ids[1] = b;
        vm.prank(alice);
        uint256 m = toks[2].merge(ids);
        assertEq(toks[2].getLot(m).complianceClaimHash, bytes32(0), "merging uncertified lot drops certification");

        // Splitting certified lot preserves claim on child lots
        uint256 s = _mint(2, alice, 100);
        ILotToken.ComplianceClaim memory c2 = ILotToken.ComplianceClaim(s, CT, 1, block.timestamp + 1 days, 0);
        toks[2].acceptSignedClaim(s, c2, _sign(address(toks[2]), issuerKey, c2));
        uint256[] memory mm = new uint256[](2);
        mm[0] = 50;
        mm[1] = 50;
        vm.prank(alice);
        uint256[] memory kids = toks[2].split(s, mm);
        assertEq(toks[2].getLot(kids[0]).complianceClaimHash, toks[2].getLot(s).complianceClaimHash);
        assertEq(toks[2].getLot(kids[1]).complianceClaimHash, toks[2].getLot(s).complianceClaimHash);
    }

    function test_OK_merge_origin_isOrderDependent() public {
        uint256 a = _mint(0, alice, 10);
        uint256 b = _mint(0, alice, 10);
        uint256 c = _mint(0, alice, 10);
        uint256 d = _mint(0, alice, 10);
        uint256[] memory x = new uint256[](2);
        x[0] = a;
        x[1] = b;
        uint256[] memory y = new uint256[](2);
        y[0] = d;
        y[1] = c;
        vm.startPrank(alice);
        uint256 m1 = toks[0].merge(x);
        uint256 m2 = toks[0].merge(y);
        vm.stopPrank();
        assertTrue(toks[0].getLot(m1).originHash != toks[0].getLot(m2).originHash);
    }
}

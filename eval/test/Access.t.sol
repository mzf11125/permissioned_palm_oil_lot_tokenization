// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Access control, bypass and desync probes. A test named FINDING_* asserts that a weakness is
/// REAL (the test passes while the weakness exists). OK_* asserts a protection holds.
contract AccessTest is EvalFixture {
    function setUp() public { _deploy(); }

    // ---- unauthenticated state changes -------------------------------------------------
    function test_FINDING_anyoneCanMint_1155_1400_7518_not_3643() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(mallory);
            try toks[i].mintLot(alice, 1_000, ORIGIN) returns (uint256 id) {
                assertTrue(i != 2, "3643 must not allow");
                assertEq(toks[i].lotBalanceOf(alice, id), 1_000);
            } catch {
                assertEq(i, 2, "only 3643 restricts mint");
            }
        }
    }

    function test_FINDING_anyoneCanFreezeAndUnfreeze_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(mallory);
            toks[i].freeze(id); // griefing: freeze someone else's lot
            assertTrue(toks[i].isLotFrozen(id));
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(bob, id, 1);
            vm.prank(mallory);
            toks[i].unfreeze(id); // and defeat a regulator freeze
            assertFalse(toks[i].isLotFrozen(id));
        }
    }

    function test_FINDING_mintMaxMassBricksMinting_1155_1400_7518() public {
        for (uint256 i = 0; i < 4; i++) {
            if (i == 2) continue;
            vm.prank(mallory);
            toks[i].mintLot(alice, type(uint256).max, ORIGIN);
            vm.prank(mallory);
            vm.expectRevert(); // totalActiveMass overflow, every later mint reverts for ever
            toks[i].mintLot(alice, 1, ORIGIN);
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(alice, 1, ORIGIN);
        }
    }

    function test_OK_massOverflowInSplitReverts() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory m = new uint256[](3);
            m[0] = type(uint256).max - 50; m[1] = 100; m[2] = 50; // wraps to 100 without checked math
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m);
        }
    }

    // ---- ERC-7518: voucher/verification bypass through inherited ERC-1155 entry points ---
    function test_FINDING_7518_safeTransferFromBypassesVerification() public {
        uint256 id = _mint(3, alice, 100);
        vm.prank(alice);
        vm.expectRevert();
        toks[3].transferLot(mallory, id, 10); // gated path
        vm.prank(alice);
        ERC7518LotToken(address(toks[3])).safeTransferFrom(alice, mallory, id, 10, ""); // ungated path
        assertEq(toks[3].lotBalanceOf(mallory, id), 10);
        uint256[] memory ids = new uint256[](1); ids[0] = id;
        uint256[] memory vs = new uint256[](1); vs[0] = 5;
        vm.prank(alice);
        ERC7518LotToken(address(toks[3])).safeBatchTransferFrom(alice, mallory, ids, vs, "");
        assertEq(toks[3].lotBalanceOf(mallory, id), 15);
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

    // ---- ERC-3643: ERC-20 path vs lot path desync + frozen lot bypass --------------------
    function test_FINDING_3643_erc20TransferIgnoresLotFreezeAndDesyncsLots() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        t.freeze(id);
        vm.prank(alice);
        vm.expectRevert();
        t.transferLot(bob, id, 10); // lot path respects freeze
        vm.prank(alice);
        t.transfer(bob, 10); // ERC-20 path does not know about lots
        assertEq(t.balanceOf(bob), 10);
        assertEq(t.lotBalanceOf(bob, id), 0, "lot ledger and token ledger disagree");
        assertEq(t.lotBalanceOf(alice, id), 100, "alice still holds all 100 per lot ledger");
        // alice can now double-spend: ERC-20 balance 90 but lot ledger 100
        vm.prank(admin);
        t.unfreeze(id);
        vm.prank(alice);
        t.retire(id, 90); // ok
        vm.prank(alice);
        vm.expectRevert(); // retire last 10 underflows _balances
        t.retire(id, 10);
        assertEq(t.lotBalanceOf(alice, id), 10);
        assertEq(t.balanceOf(alice), 0);
    }

    // ---- ERC-1400: redeemByPartition bypasses lot accounting and the freeze ----------------
    function test_FINDING_1400_redeemByPartitionBypassesFreezeAndAccounting() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(admin);
        t.freeze(id);
        vm.prank(alice);
        vm.expectRevert();
        t.retire(id, 10);
        vm.prank(alice);
        t.redeemByPartition(bytes32(id), 100, ""); // burns a frozen lot
        assertEq(t.lotBalanceOf(alice, id), 0);
        assertEq(t.getLot(id).mass, 100, "lot metadata still says 100");
        assertEq(t.totalActiveMass(), 100, "global mass counter not decremented");
    }

    function test_FINDING_1400_partitionsOfNotUpdatedForReceiver() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(alice);
        t.transferLot(bob, id, 10);
        assertEq(t.lotBalanceOf(bob, id), 10);
        assertEq(t.partitionsOf(bob).length, 0, "ERC-1410 partitionsOf is wrong for receivers");
    }

    function test_FINDING_1400_ownerIssueByPartitionInflatesBeyondLotMass() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 id = _mint(1, alice, 100);
        vm.prank(admin);
        t.issueByPartition(bytes32(id), mallory, 1_000_000, ""); // unverified, no mass accounting
        assertEq(t.lotBalanceOf(mallory, id), 1_000_000);
        assertEq(t.getLot(id).mass, 100);
    }

    // ---- ERC-3643 identity depth ---------------------------------------------------------
    function test_FINDING_3643_identityIsPresenceOnly_noClaimTopicsNoIssuers() public {
        OnchainID empty = new OnchainID(); // no claims at all
        vm.prank(admin);
        reg3643.registerIdentity(mallory, empty, 840);
        assertTrue(reg3643.isVerified(mallory), "verified with zero claims");
        uint256 id = _mint(2, alice, 100);
        vm.prank(alice);
        toks[2].transferLot(mallory, id, 10);
        assertEq(toks[2].lotBalanceOf(mallory, id), 10);
    }

    function test_FINDING_3643_partialFreezeAndMaxHoldersNeverEnforced() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        t.freezePartialTokens(alice, 100);
        vm.prank(alice);
        t.transferLot(bob, id, 100); // frozen tokens still move
        assertEq(t.lotBalanceOf(bob, id), 100);
    }

    function test_FINDING_3643_frozenAddressStillSplitsRetiresMerges_7518_blocks() public {
        uint256 a3 = _mint(2, alice, 100);
        uint256 a7 = _mint(3, alice, 100);
        vm.prank(admin);
        ERC3643LotToken(address(toks[2])).setAddressFrozen(alice, true);
        vm.prank(admin);
        ERC7518LotToken(address(toks[3])).freezeAddress(alice, "");
        uint256[] memory m = new uint256[](2); m[0] = 40; m[1] = 60;
        vm.prank(alice);
        toks[2].split(a3, m); // frozen holder keeps operating on 3643
        vm.prank(alice);
        vm.expectRevert();
        toks[3].split(a7, m); // 7518 blocks it
    }

    // ---- ERC-7518 spec deviations ---------------------------------------------------------
    function test_FINDING_7518_forceTransferCannotBypassAndIsNotGatedOnFrozenFrom() public {
        ERC7518LotToken t = ERC7518LotToken(address(toks[3]));
        uint256 id = _mint(3, alice, 100);
        // spec: MUST revert if from is NOT frozen. Harness allows it.
        vm.prank(admin);
        t.forceTransfer(alice, bob, id, 10, "");
        assertEq(t.lotBalanceOf(bob, id), 10);
        // spec: from frozen is the intended case, MUST bypass restrictions. Harness reverts.
        vm.prank(admin);
        t.freezeAddress(alice, "");
        vm.prank(admin);
        vm.expectRevert();
        t.forceTransfer(alice, bob, id, 10, "");
    }

    function test_FINDING_7518_voucherPathIsDeadCodeAndReplayable() public {
        uint256 id = _mint(3, alice, 100);
        bytes32 h = keccak256(abi.encode(alice, mallory, id, uint256(10), block.chainid));
        bytes32 d = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", h));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerKey, d);
        bytes memory sig = abi.encodePacked(r, s, v);
        ERC7518LotToken t = ERC7518LotToken(address(toks[3]));
        assertTrue(t.canTransfer(alice, mallory, id, 10, sig));
        assertTrue(t.canTransfer(alice, mallory, id, 10, sig), "no nonce, never consumed");
        assertFalse(v7518.usedVouchers(h));
        vm.prank(alice);
        vm.expectRevert(); // transferLot hardcodes empty data, voucher cannot be presented
        t.transferLot(mallory, id, 10);
        // not bound to the token or validator address: valid on a second deployment with same signer
        vm.startPrank(admin);
        ComplianceVoucherValidator v2 = new ComplianceVoucherValidator(issuer);
        vm.stopPrank();
        assertTrue(v2.isValidTransfer(alice, mallory, id, 10, sig), "cross-deployment replay");
    }

    // ---- revocation and zero amounts ------------------------------------------------------
    function test_FINDING_revokedHolderKeepsOperating() public {
        uint256 id = _mint(2, alice, 100);
        vm.prank(admin);
        reg3643.deleteIdentity(alice);
        vm.prank(alice);
        toks[2].retire(id, 10); // no re-verification on retire/split/merge
        uint256 id1 = _mint(1, alice, 100);
        vm.prank(admin);
        v1400.setVerification(alice, false);
        vm.prank(alice);
        toks[1].retire(id1, 10);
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
            uint256[] memory m = new uint256[](2); m[0] = 100; m[1] = 0;
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m);
        }
    }

    function test_OK_doubleSplitAndDuplicateMergeRevert() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory m = new uint256[](2); m[0] = 30; m[1] = 70;
            vm.prank(alice);
            toks[i].split(id, m);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m); // parent is empty now
            uint256 b = _mint(i, alice, 50);
            uint256[] memory ids = new uint256[](2); ids[0] = b; ids[1] = b;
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
            uint256[] memory ids = new uint256[](2); ids[0] = f; ids[1] = g;
            uint256[] memory m = new uint256[](2); m[0] = 40; m[1] = 60;
            vm.startPrank(alice);
            vm.expectRevert(); toks[i].merge(ids);
            vm.expectRevert(); toks[i].split(f, m);
            vm.expectRevert(); toks[i].retire(f, 1);
            vm.expectRevert(); toks[i].transferLot(bob, f, 1);
            vm.stopPrank();
        }
    }

    function test_OK_batchTransferOfFrozenLotBlocked_1155_7518() public {
        for (uint256 k = 0; k < 2; k++) {
            uint256 i = k == 0 ? 0 : 3;
            uint256 f = _mint(i, alice, 100);
            vm.prank(admin);
            toks[i].freeze(f);
            uint256[] memory ids = new uint256[](1); ids[0] = f;
            uint256[] memory vs = new uint256[](1); vs[0] = 1;
            vm.prank(alice);
            vm.expectRevert();
            ERC1155(address(toks[i])).safeBatchTransferFrom(alice, bob, ids, vs, "");
        }
    }

    // ---- claim semantics --------------------------------------------------------------------
    function test_FINDING_claimsAreRecordedButNeverGateAnything() public {
        for (uint256 i = 1; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            ILotToken.ComplianceClaim memory c = ILotToken.ComplianceClaim(id, CT, 1, block.timestamp + 1 days, 0);
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            vm.prank(mallory); // any relayer
            toks[i].acceptSignedClaim(id, c, sig);
            assertTrue(toks[i].getLot(id).complianceClaimHash != bytes32(0));
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(mallory, id, 1); // claim does not make an unverified holder eligible
            // an unclaimed lot moves exactly as freely as a claimed one, claims gate nothing
            uint256 id2 = _mint(i, alice, 100);
            vm.prank(alice);
            toks[i].transferLot(bob, id2, 1);
        }
    }

    function test_FINDING_claimOverwriteAndExpiryNotStored() public {
        uint256 id = _mint(2, alice, 100);
        ILotToken.ComplianceClaim memory c0 = ILotToken.ComplianceClaim(id, CT, 1, block.timestamp + 1, 0);
        toks[2].acceptSignedClaim(id, c0, _sign(address(toks[2]), issuerKey, c0));
        bytes32 h0 = toks[2].getLot(id).complianceClaimHash;
        skip(10 days); // claim expired but stored hash still looks valid, no expiry field on lot
        assertEq(toks[2].getLot(id).complianceClaimHash, h0);
        ILotToken.ComplianceClaim memory c1 = ILotToken.ComplianceClaim(id, keccak256("REVOKED"), 0, block.timestamp + 1, 1);
        toks[2].acceptSignedClaim(id, c1, _sign(address(toks[2]), issuerKey, c1));
        assertTrue(toks[2].getLot(id).complianceClaimHash != h0, "last claim wins, history only in events");
    }

    function test_FINDING_mergeDropsClaim_splitInherits() public {
        uint256 a = _mint(2, alice, 100);
        uint256 b = _mint(2, alice, 50);
        ILotToken.ComplianceClaim memory c = ILotToken.ComplianceClaim(a, CT, 1, block.timestamp + 1 days, 0);
        toks[2].acceptSignedClaim(a, c, _sign(address(toks[2]), issuerKey, c));
        uint256[] memory ids = new uint256[](2); ids[0] = a; ids[1] = b;
        vm.prank(alice);
        uint256 m = toks[2].merge(ids);
        assertEq(toks[2].getLot(m).complianceClaimHash, bytes32(0));
        uint256 s = _mint(2, alice, 100);
        ILotToken.ComplianceClaim memory c2 = ILotToken.ComplianceClaim(s, CT, 1, block.timestamp + 1 days, 0);
        toks[2].acceptSignedClaim(s, c2, _sign(address(toks[2]), issuerKey, c2));
        uint256[] memory mm = new uint256[](2); mm[0] = 50; mm[1] = 50;
        vm.prank(alice);
        uint256[] memory kids = toks[2].split(s, mm);
        assertEq(toks[2].getLot(kids[0]).complianceClaimHash, toks[2].getLot(s).complianceClaimHash);
    }

    function test_OK_merge_origin_isOrderDependent() public {
        uint256 a = _mint(0, alice, 10);
        uint256 b = _mint(0, alice, 10);
        uint256 c = _mint(0, alice, 10);
        uint256 d = _mint(0, alice, 10);
        uint256[] memory x = new uint256[](2); x[0] = a; x[1] = b;
        uint256[] memory y = new uint256[](2); y[0] = d; y[1] = c;
        vm.startPrank(alice);
        uint256 m1 = toks[0].merge(x);
        uint256 m2 = toks[0].merge(y);
        vm.stopPrank();
        assertTrue(toks[0].getLot(m1).originHash != toks[0].getLot(m2).originHash);
    }
}

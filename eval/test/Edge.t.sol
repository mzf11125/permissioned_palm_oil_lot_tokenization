// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// A receiver contract that always rejects ERC-1155 transfers (reverts in the hook).
contract RevertingReceiver {
    function onERC1155Received(address, address, uint256, uint256, bytes calldata) external pure returns (bytes4) {
        revert("no");
    }
    function onERC1155BatchReceived(address, address, uint256[] calldata, uint256[] calldata, bytes calldata)
        external pure returns (bytes4) {
        revert("no");
    }
}

/// A receiver that returns a wrong magic value instead of reverting.
contract WrongMagicReceiver {
    function onERC1155Received(address, address, uint256, uint256, bytes calldata) external pure returns (bytes4) {
        return 0xdeadbeef;
    }
    function onERC1155BatchReceived(address, address, uint256[] calldata, uint256[] calldata, bytes calldata)
        external pure returns (bytes4) {
        return 0xdeadbeef;
    }
}

/// Edge cases: zero values, length mismatches, double operations, rejecting receivers,
/// agent removal, and the ERC-3643 pause switch. Every test runs against the backends it applies to.
contract EdgeTest is EvalFixture {
    function setUp() public { _deploy(); }

    // ---- zero address and zero mass ---------------------------------------------------------------
    function test_edge_mintToZeroAddressRevertsAndLeavesNoState_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 activeBefore = toks[i].totalActiveMass();
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(address(0), 100, ORIGIN);
            assertEq(toks[i].totalActiveMass(), activeBefore, names[i]);
            // the failed mint consumed no lot id
            uint256 id = _mint(i, alice, 100);
            assertEq(id, 1, names[i]);
        }
    }

    function test_edge_mintZeroMassReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(admin);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].mintLot(alice, 0, ORIGIN);
        }
    }

    function test_edge_transferToZeroAddressReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(address(0), id, 10);
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    /// Documented behaviour: the owner may register address(0) as an agent. It is harmless because
    /// nobody can call from address(0), but the contract does not reject it.
    function test_edge_setAgentZeroAddressIsAcceptedByOwner_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(admin);
            toks[i].setAgent(address(0), true);
            assertTrue(toks[i].isAgent(address(0)), names[i]);
            vm.prank(admin);
            toks[i].setAgent(address(0), false);
            assertFalse(toks[i].isAgent(address(0)), names[i]);
        }
    }

    function test_edge_setAgentByNonOwnerReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(mallory);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].setAgent(mallory, true);
            assertFalse(toks[i].isAgent(mallory), names[i]);
        }
    }

    // ---- array shape --------------------------------------------------------------------------------
    function test_edge_splitNeedsAtLeastTwoNonZeroChildren_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory none = new uint256[](0);
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].split(id, none);

            uint256[] memory one = new uint256[](1);
            one[0] = 100;
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].split(id, one);

            uint256[] memory withZero = new uint256[](2);
            withZero[0] = 100;
            withZero[1] = 0;
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].split(id, withZero);

            assertEq(toks[i].getLot(id).mass, 100, names[i]);
        }
    }

    function test_edge_splitMassMismatchRevertsBothDirections_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory under = new uint256[](2);
            under[0] = 40;
            under[1] = 59;
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.MassBalanceMismatch.selector, 100, 99));
            toks[i].split(id, under);

            uint256[] memory over = new uint256[](2);
            over[0] = 40;
            over[1] = 61;
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.MassBalanceMismatch.selector, 100, 101));
            toks[i].split(id, over);
        }
    }

    function test_edge_mergeNeedsAtLeastTwoLots_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory none = new uint256[](0);
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].merge(none);

            uint256[] memory one = new uint256[](1);
            one[0] = id;
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].merge(one);
        }
    }

    /// The same lot listed twice must not be counted twice (would mint mass from nothing).
    function test_edge_mergeDuplicateIdReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256 activeBefore = toks[i].totalActiveMass();
            uint256[] memory dup = new uint256[](2);
            dup[0] = id;
            dup[1] = id;
            vm.prank(alice);
            vm.expectRevert();
            toks[i].merge(dup);
            assertEq(toks[i].totalActiveMass(), activeBefore, names[i]);
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    function test_edge_mergeWithUnknownOrOwnedByOtherLotReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 a = _mint(i, alice, 100);
            uint256 b = _mint(i, bob, 50);
            uint256[] memory ids = new uint256[](2);
            ids[0] = a;
            ids[1] = b; // alice does not hold b
            vm.prank(alice);
            vm.expectRevert();
            toks[i].merge(ids);

            ids[1] = 9999; // unknown lot
            vm.prank(alice);
            vm.expectRevert();
            toks[i].merge(ids);
            assertEq(toks[i].lotBalanceOf(alice, a), 100, names[i]);
        }
    }

    function test_edge_splitAndMergeOfDrainedLotRevert_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256 other = _mint(i, alice, 10);
            vm.prank(alice);
            toks[i].retire(id, 100); // fully retired, lot mass is now 0

            uint256[] memory m = new uint256[](2);
            m[0] = 1;
            m[1] = 1;
            vm.prank(alice);
            vm.expectRevert();
            toks[i].split(id, m);

            uint256[] memory ids = new uint256[](2);
            ids[0] = id;
            ids[1] = other;
            vm.prank(alice);
            vm.expectRevert(ILotToken.InvalidMass.selector);
            toks[i].merge(ids);
        }
    }

    function test_edge_batchTransferLengthMismatchReverts_1155_7518() public {
        uint256[2] memory which = [uint256(0), uint256(3)];
        for (uint256 k = 0; k < 2; k++) {
            uint256 i = which[k];
            uint256 id = _mint(i, alice, 100);
            uint256[] memory ids = new uint256[](1);
            ids[0] = id;
            uint256[] memory vals = new uint256[](2);
            vals[0] = 5;
            vals[1] = 5;
            vm.prank(alice);
            vm.expectRevert();
            ERC1155(address(toks[i])).safeBatchTransferFrom(alice, bob, ids, vals, "");

            ids = new uint256[](2);
            ids[0] = id;
            ids[1] = id;
            vals = new uint256[](1);
            vals[0] = 5;
            vm.prank(alice);
            vm.expectRevert();
            ERC1155(address(toks[i])).safeBatchTransferFrom(alice, bob, ids, vals, "");
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    // ---- retire ---------------------------------------------------------------------------------------
    function test_edge_unauthorisedRetireReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256 activeBefore = toks[i].totalActiveMass();
            vm.prank(mallory); // holds nothing, not verified
            vm.expectRevert();
            toks[i].retire(id, 10);
            vm.prank(bob); // verified but holds nothing of this lot
            vm.expectRevert();
            toks[i].retire(id, 10);
            assertEq(toks[i].totalActiveMass(), activeBefore, names[i]);
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    function test_edge_doubleRetireAndOverRetireRevert_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            toks[i].retire(id, 100);
            assertEq(toks[i].totalActiveMass(), 0, names[i]);

            vm.prank(alice);
            vm.expectRevert();
            toks[i].retire(id, 1); // second retire of a spent lot

            uint256 id2 = _mint(i, alice, 50);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].retire(id2, 51); // more than the lot holds
            vm.prank(alice);
            vm.expectRevert();
            toks[i].retire(id2, 0); // zero retire is rejected
            assertEq(toks[i].totalActiveMass(), 50, names[i]);
        }
    }

    function test_edge_retireAccountingAddsUp_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            toks[i].retire(id, 30);
            assertEq(toks[i].lotBalanceOf(alice, id), 70, names[i]);
            assertEq(toks[i].getLot(id).mass, 70, names[i]);
            assertEq(toks[i].totalActiveMass(), 70, names[i]);
        }
    }

    function test_edge_unknownLotReverts_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotNotFound.selector, 77));
            toks[i].getLot(77);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotNotFound.selector, 77));
            toks[i].isLotFrozen(77);
            vm.prank(admin);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotNotFound.selector, 77));
            toks[i].freeze(77);
            vm.prank(admin);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotNotFound.selector, 77));
            toks[i].setClaimRequired(77, true);
        }
    }

    // ---- receivers that refuse the token ------------------------------------------------------------
    function test_edge_rejectingReceiverBlocksMintAndTransfer_1155_7518() public {
        RevertingReceiver bad = new RevertingReceiver();
        WrongMagicReceiver wrong = new WrongMagicReceiver();
        uint256[2] memory which = [uint256(0), uint256(3)];
        for (uint256 k = 0; k < 2; k++) {
            uint256 i = which[k];
            if (i == 3) {
                // the 7518 back end only lets verified holders receive, so verify the test receivers
                vm.startPrank(admin);
                v7518.setVerification(address(bad), true);
                v7518.setVerification(address(wrong), true);
                vm.stopPrank();
            }
            uint256 activeBefore = toks[i].totalActiveMass();
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(address(bad), 100, ORIGIN);
            vm.prank(admin);
            vm.expectRevert();
            toks[i].mintLot(address(wrong), 100, ORIGIN);
            assertEq(toks[i].totalActiveMass(), activeBefore, names[i]);

            uint256 id = _mint(i, alice, 100);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(address(bad), id, 10);
            vm.prank(alice);
            vm.expectRevert();
            toks[i].transferLot(address(wrong), id, 10);
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    // ---- agent removal ---------------------------------------------------------------------------------
    function test_edge_removedAgentLosesAllPrivileges_all_four() public {
        address agent = address(0xA9);
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(admin);
            toks[i].setAgent(agent, true);
            vm.prank(agent);
            uint256 id = toks[i].mintLot(alice, 100, ORIGIN);
            vm.prank(agent);
            toks[i].freeze(id);
            vm.prank(agent);
            toks[i].unfreeze(id);

            vm.prank(admin);
            toks[i].setAgent(agent, false);
            assertFalse(toks[i].isAgent(agent), names[i]);

            vm.prank(agent);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].mintLot(alice, 100, ORIGIN);
            vm.prank(agent);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].freeze(id);
            vm.prank(agent);
            vm.expectRevert(ILotToken.Unauthorized.selector);
            toks[i].setClaimRequired(id, true);

            // the owner can never lock itself out by removing itself as agent
            vm.prank(admin);
            toks[i].setAgent(admin, false);
            vm.prank(admin);
            toks[i].mintLot(alice, 1, ORIGIN);
        }
    }

    // ---- ERC-3643 pause ------------------------------------------------------------------------------
    function test_edge_3643_pauseBlocksEveryLifecycleCallAndUnpauseRestores() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        uint256 id = _mint(2, alice, 100);
        uint256 id2 = _mint(2, alice, 40);

        assertFalse(t.paused());
        vm.prank(admin);
        t.pause();
        assertTrue(t.paused());

        vm.prank(admin);
        vm.expectRevert(ERC3643LotToken.ContractPaused.selector);
        t.mintLot(alice, 10, ORIGIN);

        uint256[] memory m = new uint256[](2);
        m[0] = 60;
        m[1] = 40;
        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.ContractPaused.selector);
        t.split(id, m);

        uint256[] memory ids = new uint256[](2);
        ids[0] = id;
        ids[1] = id2;
        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.ContractPaused.selector);
        t.merge(ids);

        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.ContractPaused.selector);
        t.retire(id, 10);

        vm.prank(alice);
        vm.expectRevert(ERC3643LotToken.ContractPaused.selector);
        t.transferLot(bob, id, 10);

        // state untouched
        assertEq(t.lotBalanceOf(alice, id), 100);

        vm.prank(admin);
        t.unpause();
        assertFalse(t.paused());
        vm.prank(alice);
        t.transferLot(bob, id, 10);
        assertEq(t.lotBalanceOf(bob, id), 10);
    }

    function test_edge_3643_canTransferIsFalseWhilePaused() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        _mint(2, alice, 100);
        vm.prank(alice);
        assertTrue(t.canTransfer(bob, 10));
        vm.prank(admin);
        t.pause();
        vm.prank(alice);
        assertFalse(t.canTransfer(bob, 10));
    }

    function test_edge_3643_pauseAndUnpauseAreAgentOnly() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        vm.prank(mallory);
        vm.expectRevert(ILotToken.Unauthorized.selector);
        t.pause();
        vm.prank(admin);
        t.pause();
        vm.prank(mallory);
        vm.expectRevert(ILotToken.Unauthorized.selector);
        t.unpause();
        assertTrue(t.paused());
        vm.prank(alice);
        vm.expectRevert(ILotToken.Unauthorized.selector);
        t.unpause();
    }

    /// The other three back ends have no pause switch: the selector is simply not there.
    function test_edge_otherBackendsHaveNoPause_1155_1400_7518() public {
        uint256[3] memory which = [uint256(0), uint256(1), uint256(3)];
        for (uint256 k = 0; k < 3; k++) {
            (bool ok,) = address(toks[which[k]]).staticcall(abi.encodeWithSignature("paused()"));
            assertFalse(ok, names[which[k]]);
            vm.prank(admin);
            (bool ok2,) = address(toks[which[k]]).call(abi.encodeWithSignature("pause()"));
            assertFalse(ok2, names[which[k]]);
        }
    }

    // ---- claim expiry boundary ---------------------------------------------------------------------------
    function test_edge_claimAcceptedAtExactExpiryAndRejectedOneSecondLater_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            ILotToken.ComplianceClaim memory c = ILotToken.ComplianceClaim({
                lotId: id, claimType: CT, value: 1, validUntil: block.timestamp, nonce: 0
            });
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            toks[i].acceptSignedClaim(id, c, sig); // block.timestamp == validUntil is still valid
            assertEq(LotTokenBase(address(toks[i])).claimNonces(id), 1, names[i]);

            uint256 id2 = _mint(i, alice, 100);
            c = ILotToken.ComplianceClaim({lotId: id2, claimType: CT, value: 1, validUntil: block.timestamp, nonce: 0});
            sig = _sign(address(toks[i]), issuerKey, c);
            vm.warp(block.timestamp + 1);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.ClaimExpired.selector, c.validUntil, block.timestamp));
            toks[i].acceptSignedClaim(id2, c, sig);
        }
    }
}

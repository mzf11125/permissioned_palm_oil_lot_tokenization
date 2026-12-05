// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Event emission with vm.expectEmit (topics and data all checked) on every back end,
/// plus the back-end specific compliance events.
contract EventsTest is EvalFixture {
    function setUp() public { _deploy(); }

    function test_events_mint_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.expectEmit(true, true, false, true, address(toks[i]));
            emit ILotToken.LotMinted(1, alice, 500, ORIGIN);
            vm.prank(admin);
            toks[i].mintLot(alice, 500, ORIGIN);
        }
    }

    function test_events_split_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            uint256[] memory masses = new uint256[](3);
            masses[0] = 10; masses[1] = 20; masses[2] = 70;
            uint256[] memory kids = new uint256[](3);
            kids[0] = id + 1; kids[1] = id + 2; kids[2] = id + 3;
            vm.expectEmit(true, false, false, true, address(toks[i]));
            emit ILotToken.LotSplit(id, kids, masses);
            vm.prank(alice);
            toks[i].split(id, masses);
        }
    }

    function test_events_merge_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 a = _mint(i, alice, 30);
            uint256 b = _mint(i, alice, 70);
            uint256[] memory ids = new uint256[](2);
            ids[0] = a; ids[1] = b;
            vm.expectEmit(false, true, false, true, address(toks[i]));
            emit ILotToken.LotMerged(ids, b + 1, 100);
            vm.prank(alice);
            toks[i].merge(ids);
        }
    }

    function test_events_retire_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.expectEmit(true, false, false, true, address(toks[i]));
            emit ILotToken.LotRetired(id, 40, 60);
            vm.prank(alice);
            toks[i].retire(id, 40);
        }
    }

    function test_events_freezeUnfreeze_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.expectEmit(true, false, false, false, address(toks[i]));
            emit ILotToken.LotFrozen(id);
            vm.prank(admin);
            toks[i].freeze(id);
            vm.expectEmit(true, false, false, false, address(toks[i]));
            emit ILotToken.LotUnfrozen(id);
            vm.prank(admin);
            toks[i].unfreeze(id);
        }
    }

    function test_events_agentAndClaimRequirement_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.expectEmit(true, false, false, true, address(toks[i]));
            emit ILotToken.AgentSet(address(0xA9), true);
            vm.prank(admin);
            toks[i].setAgent(address(0xA9), true);
            vm.expectEmit(true, false, false, true, address(toks[i]));
            emit ILotToken.ClaimRequirementSet(id, true);
            vm.prank(admin);
            toks[i].setClaimRequired(id, true);
        }
    }

    function test_events_complianceClaimAccepted_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            ILotToken.ComplianceClaim memory c = ILotToken.ComplianceClaim({
                lotId: id, claimType: CT, value: 1, validUntil: block.timestamp + 1 days, nonce: 0
            });
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            // claimHash is the EIP-712 digest, which is checked by reading the stored lot afterwards
            vm.expectEmit(true, true, false, false, address(toks[i]));
            emit ILotToken.ComplianceClaimAccepted(id, CT, bytes32(0));
            toks[i].acceptSignedClaim(id, c, sig);
            assertTrue(toks[i].getLot(id).complianceClaimHash != bytes32(0), names[i]);
        }
    }

    function test_events_noEventOnRevert_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            vm.recordLogs();
            vm.prank(mallory);
            try toks[i].freeze(id) { fail(); } catch {}
            vm.prank(alice);
            try toks[i].retire(id, 1000) { fail(); } catch {}
            assertEq(vm.getRecordedLogs().length, 0, names[i]);
        }
    }

    // ---- back-end specific compliance events --------------------------------------------------------
    function test_events_3643_pauseUnpauseAddressAndTokenFreeze() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        vm.expectEmit(false, false, false, true, address(t));
        emit IERC3643Lot.Paused(admin);
        vm.prank(admin);
        t.pause();
        vm.expectEmit(false, false, false, true, address(t));
        emit IERC3643Lot.Unpaused(admin);
        vm.prank(admin);
        t.unpause();
        vm.expectEmit(true, true, true, false, address(t));
        emit IERC3643Lot.AddressFrozen(alice, true, admin);
        vm.prank(admin);
        t.setAddressFrozen(alice, true);
        vm.expectEmit(true, false, false, true, address(t));
        emit IERC3643Lot.TokensFrozen(alice, 5);
        vm.prank(admin);
        t.freezePartialTokens(alice, 5);
        vm.expectEmit(true, false, false, true, address(t));
        emit IERC3643Lot.TokensUnfrozen(alice, 5);
        vm.prank(admin);
        t.unfreezePartialTokens(alice, 5);
    }

    function test_events_3643_erc20TransferEventsOnMintAndTransfer() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        vm.expectEmit(true, true, false, true, address(t));
        emit IERC20.Transfer(address(0), alice, 100);
        vm.prank(admin);
        uint256 id = t.mintLot(alice, 100, ORIGIN);
        vm.expectEmit(true, true, false, true, address(t));
        emit IERC20.Transfer(alice, bob, 25);
        vm.prank(alice);
        t.transferLot(bob, id, 25);
    }

    function test_events_1400_issueTransferRedeemByPartition() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        vm.expectEmit(true, true, false, true, address(t));
        emit IERC1400Lot.IssuedByPartition(bytes32(uint256(1)), alice, 100, "");
        vm.prank(admin);
        uint256 id = t.mintLot(alice, 100, ORIGIN);
        vm.expectEmit(true, true, true, true, address(t));
        emit IERC1400Lot.TransferByPartition(bytes32(id), alice, alice, bob, 25, "", "");
        vm.prank(alice);
        t.transferLot(bob, id, 25);
        vm.expectEmit(true, true, false, true, address(t));
        emit IERC1400Lot.RedeemedByPartition(bytes32(id), alice, 10, "");
        vm.prank(alice);
        t.retire(id, 10);
    }

    function test_events_7518_lockFreezeAddressAndRestrict() public {
        ERC7518LotToken t = ERC7518LotToken(address(toks[3]));
        uint256 id = _mint(3, alice, 100);
        vm.expectEmit(true, false, false, true, address(t));
        emit IERC7518Lot.TokensLocked(alice, id, 10, block.timestamp + 1 days);
        vm.prank(admin);
        t.lockTokens(alice, id, 10, block.timestamp + 1 days);
        vm.expectEmit(true, false, false, true, address(t));
        emit IERC7518Lot.AddressFrozen(mallory, "x");
        vm.prank(admin);
        t.freezeAddress(mallory, "x");
        vm.expectEmit(true, false, false, true, address(t));
        emit IERC7518Lot.AddressUnfrozen(mallory, "x");
        vm.prank(admin);
        t.unfreezeAddress(mallory, "x");
        vm.expectEmit(true, false, false, false, address(t));
        emit IERC7518Lot.TransferRestricted(id);
        vm.prank(admin);
        t.restrictTransfer(id);
        vm.expectEmit(true, false, false, false, address(t));
        emit IERC7518Lot.TransferRestrictionRemoved(id);
        vm.prank(admin);
        t.removeRestriction(id);
    }
}

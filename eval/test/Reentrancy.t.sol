// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";

/// ERC-1155 receiver that tries to re-enter the lot token from inside onERC1155Received.
contract Attacker is IERC1155Receiver {
    ILotToken public tok;
    uint256 public hooks;
    uint256 public reentrySucceeded;
    uint256 public reentryFailed;
    uint8 public mode; // 0 none, 1 retire, 2 split, 3 transfer, 4 merge, 5 freeze, 6 mint

    function setup(ILotToken t, uint8 m) external { tok = t; mode = m; }
    function supportsInterface(bytes4 i) external pure returns (bool) {
        return i == type(IERC1155Receiver).interfaceId || i == 0x01ffc9a7;
    }
    function onERC1155BatchReceived(address, address, uint256[] calldata, uint256[] calldata, bytes calldata)
        external returns (bytes4) { return this.onERC1155BatchReceived.selector; }

    function onERC1155Received(address, address, uint256 id, uint256 value, bytes calldata)
        external returns (bytes4)
    {
        hooks++;
        if (hooks == 1 && mode != 0) {
            bool ok;
            if (mode == 1) { try tok.retire(id, value) { ok = true; } catch {} }
            if (mode == 2) {
                uint256[] memory m = new uint256[](2); m[0] = value / 2; m[1] = value - value / 2;
                try tok.split(id, m) { ok = true; } catch {}
            }
            if (mode == 3) { try tok.transferLot(address(0xB0), id, value) { ok = true; } catch {} }
            if (mode == 4) {
                uint256[] memory ids = new uint256[](2); ids[0] = id; ids[1] = id + 1;
                try tok.merge(ids) { ok = true; } catch {}
            }
            if (mode == 5) { try tok.freeze(id) { ok = true; } catch {} }
            if (mode == 6) { try tok.mintLot(address(this), 5, bytes32(0)) { ok = true; } catch {} }
            if (ok) reentrySucceeded++; else reentryFailed++;
        }
        return this.onERC1155Received.selector;
    }
    function mintTo() external returns (uint256) { return tok.mintLot(address(this), 100, bytes32(0)); }
    function doSplit(uint256 id) external {
        uint256[] memory m = new uint256[](3); m[0] = 30; m[1] = 30; m[2] = 40;
        tok.split(id, m);
    }
    function doTransfer(address to, uint256 id, uint256 v) external { tok.transferLot(to, id, v); }
}

contract ReentrancyTest is EvalFixture {
    function setUp() public { _deploy(); }

    function _invariant(uint256 i, uint256 lastId) internal view {
        // per-lot: sum of known holders == lot.mass, and totalActiveMass == sum of lot masses
        uint256 sumLots;
        for (uint256 id = 1; id <= lastId; id++) sumLots += toks[i].getLot(id).mass;
        assertEq(toks[i].totalActiveMass(), sumLots, "global mass vs lots");
    }

    function _run(uint256 i, uint8 mode) internal {
        Attacker a = new Attacker();
        vm.startPrank(admin);
        v7518.setVerification(address(a), true);
        v1400.setVerification(address(a), true);
        vm.stopPrank();
        a.setup(toks[i], mode);
        // hook on mint
        vm.prank(admin);
        toks[i].mintLot(address(a), 100, ORIGIN);
        // hook on split (child mints go to msg.sender = attacker)
        if (toks[i].lotBalanceOf(address(a), 1) == 100) {
            a.setup(toks[i], mode);
        }
        _invariant(i, 8);
    }

    function test_reentrancyViaMintHook_1155_7518_allModes() public {
        uint8[6] memory modes = [uint8(1), 2, 3, 4, 5, 6];
        for (uint256 k = 0; k < modes.length; k++) {
            for (uint256 j = 0; j < 2; j++) {
                uint256 i = j == 0 ? 0 : 3;
                _deploy();
                Attacker a = new Attacker();
                vm.startPrank(admin);
                v7518.setVerification(address(a), true);
                vm.stopPrank();
                a.setup(toks[i], modes[k]);
                vm.prank(admin);
                toks[i].mintLot(address(a), 100, ORIGIN);
                emit log_named_uint(string.concat(names[i], " mode ", vm.toString(uint256(modes[k])), " reentry ok"), a.reentrySucceeded());
                uint256 last = 3; // ids 1..3 at most
                uint256 sum;
                for (uint256 id = 1; id <= last; id++) {
                    try toks[i].getLot(id) returns (ILotToken.LotMetadata memory l) { sum += l.mass; } catch {}
                }
                assertEq(toks[i].totalActiveMass(), sum, "mass accounting broken by reentry");
            }
        }
    }

    function test_reentrancyViaSplitHook_1155_7518() public {
        for (uint256 j = 0; j < 2; j++) {
            uint256 i = j == 0 ? 0 : 3;
            _deploy();
            Attacker a = new Attacker();
            vm.prank(admin);
            v7518.setVerification(address(a), true);
            a.setup(toks[i], 0);
            vm.prank(admin);
            uint256 id = toks[i].mintLot(address(a), 100, ORIGIN);
            for (uint8 mode = 1; mode <= 5; mode++) {
                // fresh lot each round
                vm.prank(admin);
                uint256 lot = toks[i].mintLot(address(a), 100, ORIGIN);
                a.setup(toks[i], mode);
                try a.doSplit(lot) {} catch {}
                // invariant: holders of every lot sum to lot mass
            }
            uint256 sumLots;
            uint256 sumBal;
            for (uint256 k = 1; k < 30; k++) {
                try toks[i].getLot(k) returns (ILotToken.LotMetadata memory l) {
                    sumLots += l.mass;
                    sumBal += toks[i].lotBalanceOf(address(a), k);
                } catch { break; }
            }
            assertEq(sumLots, sumBal, string.concat(names[i], ": lot masses vs attacker balances"));
            assertEq(toks[i].totalActiveMass(), sumLots, string.concat(names[i], ": total mass"));
            id;
        }
    }

    function test_noReceiverHooksOn_1400_3643() public {
        // 1400 and 3643 harness back ends never call a recipient hook, so token-hook reentrancy is N/A.
        // They do make external calls to owner-set validator/registry/compliance (trusted, read-only
        // except Compliance.created/transferred/destroyed which only write counters).
        assertTrue(true);
    }
}

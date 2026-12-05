// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Symbolic properties for Halmos (`check_` prefix, so forge test does not run them and they do not
/// change the forge test count). Run:
///   FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --contract HalmosMassTest --solver-timeout-assertion 0
/// Properties: split and merge conserve mass exactly, for ALL masses, on the shared accounting code.
/// Bounded: split into exactly 2 children and merge of exactly 2 lots (loop bound 2), mass below 2^64.
contract HalmosMassTest is EvalFixture {
    function setUp() public { _deploy(); }

    function check_split2_conservesMass(uint64 total, uint64 a) public {
        vm.assume(total >= 2);
        uint256 id = _mint(0, alice, total);
        uint256[] memory m = new uint256[](2);
        m[0] = a;
        m[1] = uint256(total) - uint256(a); // exact complement
        vm.assume(a >= 1 && a < total);
        uint256 activeBefore = toks[0].totalActiveMass();
        vm.prank(alice);
        uint256[] memory kids = toks[0].split(id, m);
        assertEq(toks[0].getLot(kids[0]).mass + toks[0].getLot(kids[1]).mass, total);
        assertEq(toks[0].getLot(id).mass, 0);
        assertEq(toks[0].totalActiveMass(), activeBefore);
    }

    function check_split2_wrongSumAlwaysReverts(uint64 total, uint64 a, uint64 b) public {
        vm.assume(total >= 2 && a >= 1 && b >= 1);
        vm.assume(uint256(a) + uint256(b) != uint256(total));
        uint256 id = _mint(0, alice, total);
        uint256[] memory m = new uint256[](2);
        m[0] = a;
        m[1] = b;
        vm.prank(alice);
        try toks[0].split(id, m) { assert(false); } catch {}
        assertEq(toks[0].getLot(id).mass, total);
    }

    function check_merge2_conservesMass(uint64 x, uint64 y) public {
        vm.assume(x >= 1 && y >= 1);
        uint256 a = _mint(0, alice, x);
        uint256 b = _mint(0, alice, y);
        uint256 activeBefore = toks[0].totalActiveMass();
        uint256[] memory ids = new uint256[](2);
        ids[0] = a;
        ids[1] = b;
        vm.prank(alice);
        uint256 n = toks[0].merge(ids);
        assertEq(toks[0].getLot(n).mass, uint256(x) + uint256(y));
        assertEq(toks[0].getLot(a).mass + toks[0].getLot(b).mass, 0);
        assertEq(toks[0].totalActiveMass(), activeBefore);
    }
}

/// Bounded: ERC-1155 back end, one frozen lot of symbolic mass (<2^64), one symbolic transfer amount,
/// split into exactly 2 children, merge of exactly 2 lots (loop bound 2). Every movement path must revert
/// and leave lot mass, holder balances and totalActiveMass unchanged.
contract HalmosFrozenTest is EvalFixture {
    function setUp() public { _deploy(); }

    function check_frozenLotNeverMoves(uint64 total, uint64 amt, uint64 other) public {
        vm.assume(total >= 2 && amt >= 1 && other >= 1);
        uint256 id = _mint(0, alice, total);
        uint256 id2 = _mint(0, alice, other);
        vm.prank(admin); // owner/agent
        toks[0].freeze(id);
        require(toks[0].isLotFrozen(id));
        uint256 activeBefore = toks[0].totalActiveMass();

        vm.startPrank(alice);
        try toks[0].transferLot(bob, id, amt) { assert(false); } catch {}
        try ERC1155LotToken(address(toks[0])).safeTransferFrom(alice, bob, id, amt, "") { assert(false); } catch {}
        uint256[] memory m = new uint256[](2);
        m[0] = 1;
        m[1] = uint256(total) - 1;
        try toks[0].split(id, m) { assert(false); } catch {}
        uint256[] memory ids = new uint256[](2);
        ids[0] = id;
        ids[1] = id2;
        try toks[0].merge(ids) { assert(false); } catch {}
        try toks[0].retire(id, amt) { assert(false); } catch {}
        vm.stopPrank();

        assertEq(toks[0].getLot(id).mass, total);
        assertEq(toks[0].lotBalanceOf(alice, id), total);
        assertEq(toks[0].lotBalanceOf(bob, id), 0);
        assertEq(toks[0].totalActiveMass(), activeBefore);
    }
}

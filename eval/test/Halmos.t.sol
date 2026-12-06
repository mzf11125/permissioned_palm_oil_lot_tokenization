// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Symbolic properties for Halmos (`check_` prefix, so forge test does not run them and they do not
/// change the forge test count). Run:
///   FOUNDRY_CONFIG=eval/foundry.toml forge build --ast --force
///   FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --forge-build-out results/eval/out --contract HalmosMassTest --solver-timeout-assertion 0
///   Add --loop 4 for Halmos1155Wide, Halmos1400, Halmos3643 and Halmos7518. HalmosMassTest and HalmosFrozenTest need no --loop.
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

/// Back-end generic checks. Subclasses fix the token index (0=1155 1=1400 2=3643 3=7518) and add the
/// back end's own movement entry points via _extraMoves. Bounds: 2-, 3- and 4-way split, 2-, 3- and 4-way
/// merge (loop bound 4), masses < 2^64, single holder (alice).
abstract contract HalmosBackendBase is EvalFixture {
    uint256 internal idx;
    function setUp() public { _deploy(); }

    function _extraMoves(uint256 id, uint256 amt) internal virtual {}

    function check_split2_mass(uint64 total, uint64 a) public {
        vm.assume(total >= 2 && a >= 1 && a < total);
        uint256 id = _mint(idx, alice, total);
        uint256[] memory m = new uint256[](2);
        m[0] = a; m[1] = uint256(total) - a;
        uint256 before_ = toks[idx].totalActiveMass();
        vm.prank(alice);
        uint256[] memory k = toks[idx].split(id, m);
        assertEq(toks[idx].getLot(k[0]).mass + toks[idx].getLot(k[1]).mass, total);
        assertEq(toks[idx].getLot(id).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, k[0]) + toks[idx].lotBalanceOf(alice, k[1]), total);
        assertEq(toks[idx].lotBalanceOf(alice, id), 0);
    }

    function check_split3_mass(uint64 total, uint64 a, uint64 b) public {
        vm.assume(a >= 1 && b >= 1 && uint256(a) + b < total);
        uint256 id = _mint(idx, alice, total);
        uint256[] memory m = new uint256[](3);
        m[0] = a; m[1] = b; m[2] = uint256(total) - a - b;
        uint256 before_ = toks[idx].totalActiveMass();
        vm.prank(alice);
        uint256[] memory k = toks[idx].split(id, m);
        assertEq(toks[idx].getLot(k[0]).mass + toks[idx].getLot(k[1]).mass + toks[idx].getLot(k[2]).mass, total);
        assertEq(toks[idx].getLot(id).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, k[0]) + toks[idx].lotBalanceOf(alice, k[1]) + toks[idx].lotBalanceOf(alice, k[2]), total);
        assertEq(toks[idx].lotBalanceOf(alice, id), 0);
    }

    function check_split4_mass(uint64 total, uint64 a, uint64 b, uint64 c) public {
        vm.assume(a >= 1 && b >= 1 && c >= 1 && uint256(a) + b + c < total);
        uint256 id = _mint(idx, alice, total);
        uint256[] memory m = new uint256[](4);
        m[0] = a; m[1] = b; m[2] = c; m[3] = uint256(total) - a - b - c;
        uint256 before_ = toks[idx].totalActiveMass();
        vm.prank(alice);
        uint256[] memory k = toks[idx].split(id, m);
        assertEq(toks[idx].getLot(k[0]).mass + toks[idx].getLot(k[1]).mass
               + toks[idx].getLot(k[2]).mass + toks[idx].getLot(k[3]).mass, total);
        assertEq(toks[idx].getLot(id).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, k[0]) + toks[idx].lotBalanceOf(alice, k[1])
               + toks[idx].lotBalanceOf(alice, k[2]) + toks[idx].lotBalanceOf(alice, k[3]), total);
        assertEq(toks[idx].lotBalanceOf(alice, id), 0);
    }

    function check_merge2_mass(uint64 x, uint64 y) public {
        vm.assume(x >= 1 && y >= 1);
        uint256 a = _mint(idx, alice, x);
        uint256 b = _mint(idx, alice, y);
        uint256 before_ = toks[idx].totalActiveMass();
        uint256[] memory ids = new uint256[](2);
        ids[0] = a; ids[1] = b;
        vm.prank(alice);
        uint256 n = toks[idx].merge(ids);
        assertEq(toks[idx].getLot(n).mass, uint256(x) + y);
        assertEq(toks[idx].getLot(a).mass + toks[idx].getLot(b).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, n), uint256(x) + y);
        assertEq(toks[idx].lotBalanceOf(alice, a) + toks[idx].lotBalanceOf(alice, b), 0);
    }

    function check_merge3_mass(uint64 x, uint64 y, uint64 z) public {
        vm.assume(x >= 1 && y >= 1 && z >= 1);
        uint256 a = _mint(idx, alice, x);
        uint256 b = _mint(idx, alice, y);
        uint256 c = _mint(idx, alice, z);
        uint256 before_ = toks[idx].totalActiveMass();
        uint256[] memory ids = new uint256[](3);
        ids[0] = a; ids[1] = b; ids[2] = c;
        vm.prank(alice);
        uint256 n = toks[idx].merge(ids);
        assertEq(toks[idx].getLot(n).mass, uint256(x) + y + z);
        assertEq(toks[idx].getLot(a).mass + toks[idx].getLot(b).mass + toks[idx].getLot(c).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, n), uint256(x) + y + z);
        assertEq(toks[idx].lotBalanceOf(alice, a) + toks[idx].lotBalanceOf(alice, b) + toks[idx].lotBalanceOf(alice, c), 0);
    }

    function check_merge4_mass(uint64 w, uint64 x, uint64 y, uint64 z) public {
        vm.assume(w >= 1 && x >= 1 && y >= 1 && z >= 1);
        uint256 a = _mint(idx, alice, w);
        uint256 b = _mint(idx, alice, x);
        uint256 c = _mint(idx, alice, y);
        uint256 d = _mint(idx, alice, z);
        uint256 before_ = toks[idx].totalActiveMass();
        uint256[] memory ids = new uint256[](4);
        ids[0] = a; ids[1] = b; ids[2] = c; ids[3] = d;
        vm.prank(alice);
        uint256 n = toks[idx].merge(ids);
        assertEq(toks[idx].getLot(n).mass, uint256(w) + x + y + z);
        assertEq(toks[idx].getLot(a).mass + toks[idx].getLot(b).mass
               + toks[idx].getLot(c).mass + toks[idx].getLot(d).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, n), uint256(w) + x + y + z);
        assertEq(toks[idx].lotBalanceOf(alice, a) + toks[idx].lotBalanceOf(alice, b)
               + toks[idx].lotBalanceOf(alice, c) + toks[idx].lotBalanceOf(alice, d), 0);
    }

    // Masses at or above 2^64. _baseMintLot permits up to type(uint128).max, and also caps
    // totalActiveMass there, so the merge check constrains the two inputs to fit that cap.
    function check_split2_massLarge(uint128 total, uint128 a) public {
        vm.assume(total >= (1 << 64) && a >= 1 && uint256(a) < uint256(total));
        uint256 id = _mint(idx, alice, total);
        uint256[] memory m = new uint256[](2);
        m[0] = a; m[1] = uint256(total) - uint256(a);
        uint256 before_ = toks[idx].totalActiveMass();
        vm.prank(alice);
        uint256[] memory k = toks[idx].split(id, m);
        assertEq(toks[idx].getLot(k[0]).mass + toks[idx].getLot(k[1]).mass, uint256(total));
        assertEq(toks[idx].getLot(id).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, k[0]) + toks[idx].lotBalanceOf(alice, k[1]), uint256(total));
        assertEq(toks[idx].lotBalanceOf(alice, id), 0);
    }

    function check_merge2_massLarge(uint128 x, uint128 y) public {
        vm.assume(x >= (1 << 64) && y >= (1 << 64));
        vm.assume(uint256(x) + uint256(y) <= uint256(type(uint128).max));
        uint256 a = _mint(idx, alice, x);
        uint256 b = _mint(idx, alice, y);
        uint256 before_ = toks[idx].totalActiveMass();
        uint256[] memory ids = new uint256[](2);
        ids[0] = a; ids[1] = b;
        vm.prank(alice);
        uint256 n = toks[idx].merge(ids);
        assertEq(toks[idx].getLot(n).mass, uint256(x) + uint256(y));
        assertEq(toks[idx].getLot(a).mass + toks[idx].getLot(b).mass, 0);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, n), uint256(x) + uint256(y));
        assertEq(toks[idx].lotBalanceOf(alice, a) + toks[idx].lotBalanceOf(alice, b), 0);
    }

    // Bounded call sequence: mint, split into 3, then merge the 3 children back. Checks the state
    // after the second operation, not just each operation in isolation.
    function check_splitThenMerge_mass(uint64 total, uint64 a, uint64 b) public {
        vm.assume(a >= 1 && b >= 1 && uint256(a) + b < total);
        uint256 parent = _mint(idx, alice, total);
        uint256 before_ = toks[idx].totalActiveMass();
        vm.startPrank(alice);
        uint256[] memory m = new uint256[](3);
        m[0] = a; m[1] = b; m[2] = uint256(total) - a - b;
        uint256[] memory kids = toks[idx].split(parent, m);
        uint256[] memory ids = new uint256[](3);
        ids[0] = kids[0]; ids[1] = kids[1]; ids[2] = kids[2];
        uint256 n = toks[idx].merge(ids);
        vm.stopPrank();
        assertEq(toks[idx].getLot(parent).mass, 0);
        assertEq(toks[idx].getLot(kids[0]).mass + toks[idx].getLot(kids[1]).mass
               + toks[idx].getLot(kids[2]).mass, 0);
        assertEq(toks[idx].getLot(n).mass, total);
        assertEq(toks[idx].totalActiveMass(), before_);
        assertEq(toks[idx].lotBalanceOf(alice, n), total);
        assertEq(toks[idx].lotBalanceOf(alice, parent), 0);
        assertEq(toks[idx].lotBalanceOf(alice, kids[0]) + toks[idx].lotBalanceOf(alice, kids[1])
               + toks[idx].lotBalanceOf(alice, kids[2]), 0);
    }

    // Bounded call sequence: freeze, blocked transfer, unfreeze, allowed transfer. Exercises the
    // transition between the two freeze states, which the single-step frozen check cannot see.
    function check_freezeAttemptUnfreezeThenTransfer(uint64 total, uint64 amt) public {
        vm.assume(total >= 2 && amt >= 1 && amt <= total);
        uint256 id = _mint(idx, alice, total);
        uint256 before_ = toks[idx].totalActiveMass();
        vm.prank(admin);
        toks[idx].freeze(id);
        require(toks[idx].isLotFrozen(id));
        vm.prank(alice);
        try toks[idx].transferLot(bob, id, amt) { assert(false); } catch {}
        assertEq(toks[idx].lotBalanceOf(bob, id), 0);
        vm.prank(admin);
        toks[idx].unfreeze(id);
        // The final balance assertions below require this transfer to have succeeded; catching here
        // keeps a broken unfreeze from ending in an all-paths-reverted ERROR instead of a counterexample.
        vm.prank(alice);
        try toks[idx].transferLot(bob, id, amt) {} catch {}
        assertEq(toks[idx].getLot(id).mass, total);
        assertEq(toks[idx].lotBalanceOf(alice, id), uint256(total) - amt);
        assertEq(toks[idx].lotBalanceOf(bob, id), amt);
        assertEq(toks[idx].totalActiveMass(), before_);
    }

    function check_frozenLotNeverMoves(uint64 total, uint64 amt, uint64 other) public {
        vm.assume(total >= 3 && amt >= 1 && other >= 1);
        uint256 id = _mint(idx, alice, total);
        uint256 id2 = _mint(idx, alice, other);
        vm.prank(admin);
        toks[idx].freeze(id);
        require(toks[idx].isLotFrozen(id));
        uint256 before_ = toks[idx].totalActiveMass();
        vm.startPrank(alice);
        try toks[idx].transferLot(bob, id, amt) { assert(false); } catch {}
        _extraMoves(id, amt);
        uint256[] memory m = new uint256[](3);
        m[0] = 1; m[1] = 1; m[2] = uint256(total) - 2;
        try toks[idx].split(id, m) { assert(false); } catch {}
        uint256[] memory ids = new uint256[](2);
        ids[0] = id; ids[1] = id2;
        try toks[idx].merge(ids) { assert(false); } catch {}
        uint256[] memory ids3 = new uint256[](3);
        ids3[0] = id2; ids3[1] = id; ids3[2] = id2;
        try toks[idx].merge(ids3) { assert(false); } catch {}
        try toks[idx].retire(id, amt) { assert(false); } catch {}
        vm.stopPrank();
        assertEq(toks[idx].getLot(id).mass, total);
        assertEq(toks[idx].lotBalanceOf(alice, id), total);
        assertEq(toks[idx].lotBalanceOf(bob, id), 0);
        assertEq(toks[idx].totalActiveMass(), before_);
    }
}

contract Halmos1155Wide is HalmosBackendBase {
    constructor() { idx = 0; }
    function _extraMoves(uint256 id, uint256 amt) internal override {
        try ERC1155LotToken(address(toks[0])).safeTransferFrom(alice, bob, id, amt, "") { assert(false); } catch {}
        uint256[] memory ids = new uint256[](1); ids[0] = id;
        uint256[] memory vs = new uint256[](1); vs[0] = amt;
        try ERC1155LotToken(address(toks[0])).safeBatchTransferFrom(alice, bob, ids, vs, "") { assert(false); } catch {}
    }
}

contract Halmos1400 is HalmosBackendBase {
    constructor() { idx = 1; }
    function _extraMoves(uint256 id, uint256 amt) internal override {
        try ERC1400LotToken(address(toks[1])).transferByPartition(bytes32(id), bob, amt, "") { assert(false); } catch {}
    }
}

// ERC-3643 exposes only transferLot as a movement path (fungible transfer/transferFrom are pure reverts).
contract Halmos3643 is HalmosBackendBase {
    constructor() { idx = 2; }

    function check_pausedBlocksOperations(uint64 total, uint64 amt) public {
        vm.assume(total >= 3 && amt >= 1 && amt <= total);
        uint256 id = _mint(2, alice, total);
        uint256 other = _mint(2, alice, 1);
        uint256 before_ = toks[2].totalActiveMass();
        vm.prank(admin);
        ERC3643LotToken(address(toks[2])).pause();
        require(ERC3643LotToken(address(toks[2])).paused());
        vm.startPrank(alice);
        try toks[2].transferLot(bob, id, amt) { assert(false); } catch {}
        uint256[] memory m = new uint256[](2);
        m[0] = 1; m[1] = uint256(total) - 1;
        try toks[2].split(id, m) { assert(false); } catch {}
        uint256[] memory ids2 = new uint256[](2);
        ids2[0] = id; ids2[1] = other;
        try toks[2].merge(ids2) { assert(false); } catch {}
        try toks[2].retire(id, amt) { assert(false); } catch {}
        vm.stopPrank();
        assertEq(toks[2].getLot(id).mass, total);
        assertEq(toks[2].getLot(other).mass, 1);
        assertEq(toks[2].lotBalanceOf(alice, id), total);
        assertEq(toks[2].lotBalanceOf(bob, id), 0);
        assertEq(toks[2].totalActiveMass(), before_);
    }

    function check_addressFreezeBlocksTransfer(uint64 total, uint64 amt) public {
        vm.assume(total >= 2 && amt >= 1 && amt <= total);
        uint256 id = _mint(2, alice, total);
        uint256 before_ = toks[2].totalActiveMass();
        vm.prank(admin);
        ERC3643LotToken(address(toks[2])).setAddressFrozen(alice, true);
        require(ERC3643LotToken(address(toks[2])).isFrozen(alice));
        vm.prank(alice);
        try toks[2].transferLot(bob, id, amt) { assert(false); } catch {}
        assertEq(toks[2].getLot(id).mass, total);
        assertEq(toks[2].lotBalanceOf(alice, id), total);
        assertEq(toks[2].lotBalanceOf(bob, id), 0);
        assertEq(toks[2].totalActiveMass(), before_);
    }

    function check_partialFreezeBlocksTransfer(uint64 total, uint64 amt) public {
        vm.assume(total >= 2 && amt >= 1 && amt <= total);
        uint256 id = _mint(2, alice, total);
        uint256 before_ = toks[2].totalActiveMass();
        vm.prank(admin);
        ERC3643LotToken(address(toks[2])).freezePartialTokens(alice, total);
        vm.prank(alice);
        try toks[2].transferLot(bob, id, amt) { assert(false); } catch {}
        assertEq(toks[2].getLot(id).mass, total);
        assertEq(toks[2].lotBalanceOf(alice, id), total);
        assertEq(toks[2].lotBalanceOf(bob, id), 0);
        assertEq(toks[2].totalActiveMass(), before_);
    }
}

contract Halmos7518 is HalmosBackendBase {
    constructor() { idx = 3; }
    function _extraMoves(uint256 id, uint256 amt) internal override {
        try ERC7518LotToken(address(toks[3])).safeTransferFrom(alice, bob, id, amt, "") { assert(false); } catch {}
        uint256[] memory ids = new uint256[](1); ids[0] = id;
        uint256[] memory vs = new uint256[](1); vs[0] = amt;
        try ERC7518LotToken(address(toks[3])).safeBatchTransferFrom(alice, bob, ids, vs, "") { assert(false); } catch {}
    }
}

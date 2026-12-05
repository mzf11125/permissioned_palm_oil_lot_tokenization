// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";
import "forge-std/console2.sol";

/// Gas-griefing and unbounded-loop measurements. split() loops over `masses` and merge() loops
/// over `lotIds` with no cap in any back end. This file MEASURES the cost as the input grows and
/// finds the largest input that still fits a 30,000,000 gas block. It does not fix anything.
/// Gas is the callee-side figure from vm.lastCallGas().gasTotalUsed (frame gas, excludes the 21,000 base
/// cost and calldata cost of a real transaction, so a real transaction needs slightly more).
contract DosTest is EvalFixture {
    uint256 internal constant BLOCK_GAS = 30_000_000;

    function setUp() public { _deploy(); }

    function _evenMasses(uint256 n) internal pure returns (uint256[] memory m) {
        m = new uint256[](n);
        for (uint256 k = 0; k < n; k++) m[k] = 1;
    }

    /// returns gas used by split of a lot of mass n into n children of mass 1
    function _splitGas(uint256 i, uint256 n) internal returns (uint256 used, bool ok) {
        uint256 id = _mint(i, alice, n);
        uint256[] memory m = _evenMasses(n);
        vm.prank(alice);
        try toks[i].split(id, m) { ok = true; } catch { ok = false; }
        used = vm.lastCallGas().gasTotalUsed;
    }

    /// returns gas used by merge of n lots of mass 1
    function _mergeGas(uint256 i, uint256 n) internal returns (uint256 used, bool ok) {
        uint256[] memory ids = new uint256[](n);
        for (uint256 k = 0; k < n; k++) ids[k] = _mint(i, alice, 1);
        vm.prank(alice);
        try toks[i].merge(ids) { ok = true; } catch { ok = false; }
        used = vm.lastCallGas().gasTotalUsed;
    }

    function test_dos_gasTable_splitAndMerge() public {
        uint256[5] memory sizes = [uint256(2), 10, 50, 200, 400];
        console2.log("DOS_TABLE op,backend,n,gas");
        for (uint256 i = 0; i < 4; i++) {
            uint256 prev;
            for (uint256 s = 0; s < sizes.length; s++) {
                uint256 snap = vm.snapshotState();
                (uint256 gs, bool oks) = _splitGas(i, sizes[s]);
                assertTrue(oks, "split reverted below the limit");
                console2.log(string.concat("DOS split,", names[i], ",", vm.toString(sizes[s]), ","), gs);
                assertGt(gs, prev, "split gas must grow with n");
                prev = gs;
                vm.revertToState(snap);
            }
            prev = 0;
            for (uint256 s = 0; s < sizes.length; s++) {
                uint256 snap = vm.snapshotState();
                (uint256 gm, bool okm) = _mergeGas(i, sizes[s]);
                assertTrue(okm, "merge reverted below the limit");
                console2.log(string.concat("DOS merge,", names[i], ",", vm.toString(sizes[s]), ","), gm);
                assertGt(gm, prev, "merge gas must grow with n");
                prev = gm;
                vm.revertToState(snap);
            }
        }
    }

    /// growth is linear: the cost per child at n=400 is within 25 percent of the cost per child at n=50
    function test_dos_costIsLinearInInputSize_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 snap = vm.snapshotState();
            (uint256 g50,) = _splitGas(i, 50);
            vm.revertToState(snap);
            snap = vm.snapshotState();
            (uint256 g400,) = _splitGas(i, 400);
            vm.revertToState(snap);
            uint256 p50 = g50 / 50;
            uint256 p400 = g400 / 400;
            assertLt(p400, p50 * 125 / 100, names[i]);
            assertGt(p400 * 125 / 100, p50, names[i]);
        }
    }

    /// The largest split or merge input that still succeeds when the call is given exactly BLOCK_GAS.
    /// Found by binary search, then confirmed: size max succeeds, size max+1 runs out of gas.
    /// Probes are capped at BLOCK_GAS each, so the search itself stays cheap.
    function _splitFits(uint256 i, uint256 n) internal returns (bool ok, uint256 used) {
        uint256 snap = vm.snapshotState();
        uint256 id = _mint(i, alice, n);
        uint256[] memory m = _evenMasses(n);
        vm.prank(alice);
        try toks[i].split{gas: BLOCK_GAS}(id, m) { ok = true; } catch { ok = false; }
        used = vm.lastCallGas().gasTotalUsed;
        vm.revertToState(snap);
    }

    function _splitLimit(uint256 i) internal {
        uint256 lo = 2;
        uint256 hi = 64;
        while (true) {
            (bool ok,) = _splitFits(i, hi);
            if (!ok) break;
            lo = hi;
            hi *= 2;
        }
        while (lo + 1 < hi) {
            uint256 mid = (lo + hi) / 2;
            (bool ok,) = _splitFits(i, mid);
            if (ok) lo = mid; else hi = mid;
        }
        (bool okLo, uint256 gLo) = _splitFits(i, lo);
        (bool okHi,) = _splitFits(i, lo + 1);
        console2.log(string.concat("DOSLIMIT split,", names[i], ",", vm.toString(lo), ","), gLo);
        assertTrue(okLo, "max size must fit");
        assertFalse(okHi, "max+1 must not fit");
        assertGt(lo, 100);
    }

    function _mergeLimit(uint256 i, uint256 cap) internal {
        vm.pauseGasMetering(); // minting the input lots is test setup, not the measurement
        uint256[] memory ids = new uint256[](cap);
        for (uint256 k = 0; k < cap; k++) ids[k] = _mint(i, alice, 1);
        vm.resumeGasMetering();
        uint256 lo = 2;
        uint256 hi = cap;
        (bool okCap,) = _mergeFits(i, ids, cap);
        require(!okCap, "cap too small: search bound would be hit");
        while (lo + 1 < hi) {
            uint256 mid = (lo + hi) / 2;
            (bool ok,) = _mergeFits(i, ids, mid);
            if (ok) lo = mid; else hi = mid;
        }
        (bool okLo, uint256 gLo) = _mergeFits(i, ids, lo);
        (bool okHi,) = _mergeFits(i, ids, lo + 1);
        console2.log(string.concat("DOSLIMIT merge,", names[i], ",", vm.toString(lo), ","), gLo);
        assertTrue(okLo, "max size must fit");
        assertFalse(okHi, "max+1 must not fit");
        assertGt(lo, 100);
    }

    function _mergeFits(uint256 i, uint256[] memory all, uint256 n) internal returns (bool ok, uint256 used) {
        uint256 snap = vm.snapshotState();
        uint256[] memory sub = new uint256[](n);
        for (uint256 k = 0; k < n; k++) sub[k] = all[k];
        vm.prank(alice);
        try toks[i].merge{gas: BLOCK_GAS}(sub) { ok = true; } catch { ok = false; }
        used = vm.lastCallGas().gasTotalUsed;
        vm.revertToState(snap);
    }

    function test_dos_limit_split_1155() public { _splitLimit(0); }
    function test_dos_limit_split_1400() public { _splitLimit(1); }
    function test_dos_limit_split_3643() public { _splitLimit(2); }
    function test_dos_limit_split_7518() public { _splitLimit(3); }
    function test_dos_limit_merge_1155() public { _mergeLimit(0, 7000); }
    function test_dos_limit_merge_1400() public { _mergeLimit(1, 7000); }
    function test_dos_limit_merge_3643() public { _mergeLimit(2, 7000); }
    function test_dos_limit_merge_7518() public { _mergeLimit(3, 7000); }

    /// No third party can force a split or merge of someone else's lot: the loops are paid for by the
    /// lot owner, so the unbounded loop is a self-inflicted limit and not an attack on others.
    function test_dos_noOneCanSplitOrMergeAnothersLot_all_four() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 10);
            uint256 id2 = _mint(i, alice, 10);
            uint256[] memory m = _evenMasses(10);
            vm.prank(bob);
            vm.expectRevert();
            toks[i].split(id, m);
            uint256[] memory ids = new uint256[](2);
            ids[0] = id;
            ids[1] = id2;
            vm.prank(bob);
            vm.expectRevert();
            toks[i].merge(ids);
            assertEq(toks[i].lotBalanceOf(alice, id), 10, names[i]);
        }
    }

    /// Dust attack: sending 1 unit of a lot to a holder costs the holder nothing and does not change
    /// what the holder can do with the rest (1155 baseline excepted by design: anyone can send to anyone).
    function test_dos_unverifiedSenderCannotDustAHolder_1400_3643_7518() public {
        for (uint256 i = 1; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            // mallory holds nothing and is unverified, so cannot send anything to alice
            vm.prank(mallory);
            vm.expectRevert();
            toks[i].transferLot(alice, id, 1);
            assertEq(toks[i].lotBalanceOf(alice, id), 100, names[i]);
        }
    }

    /// Measurement: ERC-1400 keeps an unbounded array of partitions per holder. partitionsOf() is a
    /// view that returns the whole array, so its gas grows with the number of lots the holder ever received.
    function test_dos_1400_partitionsOfGrowsWithHeldLots() public {
        ERC1400LotToken t = ERC1400LotToken(address(toks[1]));
        uint256 prev;
        uint256[3] memory sizes = [uint256(10), 100, 400];
        uint256 minted;
        console2.log("DOS_PARTITIONS n,gas_of_partitionsOf_view");
        for (uint256 s = 0; s < sizes.length; s++) {
            while (minted < sizes[s]) { _mint(1, alice, 1); minted++; }
                bytes32[] memory parts = t.partitionsOf(alice);
            uint256 used = vm.lastCallGas().gasTotalUsed;
            assertEq(parts.length, sizes[s]);
            assertGt(used, prev);
            prev = used;
            console2.log(string.concat("DOSPART ", vm.toString(sizes[s]), ","), used);
        }
    }

    /// Observation: the ERC-3643 style Compliance counter currentHolders only ever goes up
    /// (hasHeldTokens is never cleared). With maxHolders reached, no NEW verified holder can receive
    /// a lot even after earlier holders have retired or moved everything. The cap is a lifetime cap
    /// of distinct holders, not a live cap. See REPORT-erc-sec.md finding F-SEC-1.
    function test_dos_3643_holderSlotsAreNeverFreed() public {
        ERC3643LotToken t = ERC3643LotToken(address(toks[2]));
        address carol = address(0xCA201);
        vm.startPrank(admin);
        reg3643.registerIdentity(carol, new OnchainID(), 360);
        comp3643.setMaxHolders(2); // alice and bob are the two lifetime holders after the mints below
        vm.stopPrank();
        uint256 a = _mint(2, alice, 100);
        _mint(2, bob, 100);
        assertEq(comp3643.currentHolders(), 2);

        // alice sends everything to bob and retires nothing: carol is still blocked
        vm.prank(alice);
        t.transferLot(bob, a, 100);
        assertEq(t.balanceOf(alice), 0);
        assertEq(comp3643.currentHolders(), 2, "alice's slot is not released");

        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.TransferNotAllowed.selector, bob, carol, a));
        t.transferLot(carol, a, 1);

        // only the owner raising the cap unblocks carol
        vm.prank(admin);
        comp3643.setMaxHolders(3);
        vm.prank(bob);
        t.transferLot(carol, a, 1);
        assertEq(t.lotBalanceOf(carol, a), 1);
    }
}

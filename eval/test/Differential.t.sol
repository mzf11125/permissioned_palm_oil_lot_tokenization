// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Differential fuzzing: the same random sequence of mint, split, merge, retire, transfer and
/// freeze calls is applied, in lockstep, to all four back ends through ILotToken only. After every
/// step the four back ends must agree on success or revert, on the new lot id, on every lot's mass
/// and on both holders' balances. At the end total, minted and retired mass must be equal.
contract DifferentialTest is EvalFixture {
    uint256 internal maxId;

    function setUp() public { _deploy(); }

    function _run(uint256 i, uint256 op, uint256 a, uint256 id, uint256 id2) internal returns (bool ok, uint256 produced) {
        address actor = (a & 1) == 0 ? alice : bob;
        address other = actor == alice ? bob : alice;
        if (op == 0) {
            vm.prank(admin);
            try toks[i].mintLot(actor, 1 + a % 10_000, ORIGIN) returns (uint256 n) { return (true, n); } catch { return (false, 0); }
        } else if (op == 1) {
            uint256 mass = toks[i].getLot(id).mass;
            uint256 parts = 2 + (a >> 12) % 3; // 2 to 4 children
            if (mass < parts) {
                // fixed invalid split: masses that cannot add up
                uint256[] memory bad = new uint256[](2);
                bad[0] = mass + 1; bad[1] = 1;
                vm.prank(actor);
                try toks[i].split(id, bad) returns (uint256[] memory r) { return (true, r[0]); } catch { return (false, 0); }
            }
            uint256[] memory m = new uint256[](parts);
            uint256 left = mass;
            for (uint256 k = 0; k + 1 < parts; k++) {
                uint256 x = 1 + (a >> (8 + k)) % (left - (parts - 1 - k));
                m[k] = x;
                left -= x;
            }
            m[parts - 1] = left;
            vm.prank(actor);
            try toks[i].split(id, m) returns (uint256[] memory r) { return (true, r[parts - 1]); } catch { return (false, 0); }
        } else if (op == 2) {
            uint256[] memory ids = new uint256[](2);
            ids[0] = id; ids[1] = id2; // may be equal: must revert identically everywhere
            vm.prank(actor);
            try toks[i].merge(ids) returns (uint256 n) { return (true, n); } catch { return (false, 0); }
        } else if (op == 3) {
            vm.prank(actor);
            try toks[i].retire(id, 1 + (a >> 8) % 10_000) { return (true, 0); } catch { return (false, 0); }
        } else if (op == 4) {
            vm.prank(actor);
            try toks[i].transferLot(other, id, 1 + (a >> 8) % 10_000) { return (true, 0); } catch { return (false, 0); }
        } else {
            vm.prank(admin);
            if ((a >> 8) & 1 == 0) toks[i].freeze(id); else toks[i].unfreeze(id);
            return (true, 0);
        }
    }

    function _agree(uint256 upTo, uint256 step) internal view {
        for (uint256 id = 1; id <= upTo; id++) {
            ILotToken.LotMetadata memory ref = toks[0].getLot(id);
            for (uint256 i = 1; i < 4; i++) {
                ILotToken.LotMetadata memory l = toks[i].getLot(id);
                assertEq(l.mass, ref.mass, string.concat(names[i], " mass differs at step ", vm.toString(step)));
                assertEq(l.isFrozen, ref.isFrozen, string.concat(names[i], " frozen differs at step ", vm.toString(step)));
                assertEq(l.originHash, ref.originHash, string.concat(names[i], " origin differs at step ", vm.toString(step)));
                assertEq(toks[i].lotBalanceOf(alice, id), toks[0].lotBalanceOf(alice, id), string.concat(names[i], " alice bal differs"));
                assertEq(toks[i].lotBalanceOf(bob, id), toks[0].lotBalanceOf(bob, id), string.concat(names[i], " bob bal differs"));
            }
        }
    }

    function testFuzz_differential_sequence(uint8[30] memory ops, uint32[30] memory args) public {
        maxId = 0;
        for (uint256 k = 0; k < 30; k++) {
            uint256 op = ops[k] % 6;
            uint256 a = uint256(args[k]);
            if (maxId == 0) op = 0;
            uint256 id = maxId == 0 ? 0 : 1 + (a >> 1) % maxId;
            uint256 id2 = maxId == 0 ? 0 : 1 + (a >> 9) % maxId;

            bool refOk;
            uint256 refProduced;
            for (uint256 i = 0; i < 4; i++) {
                (bool ok, uint256 produced) = _run(i, op, a, id, id2);
                if (i == 0) { refOk = ok; refProduced = produced; }
                else {
                    assertEq(ok, refOk, string.concat(names[i], " outcome differs at step ", vm.toString(k), " op ", vm.toString(op)));
                    assertEq(produced, refProduced, string.concat(names[i], " produced id differs"));
                }
            }
            if (refOk && refProduced > maxId) maxId = refProduced;
            _agree(maxId, k);
        }
        // global accounting
        uint256 active0 = toks[0].totalActiveMass();
        uint256 minted0 = LotTokenBase(address(toks[0])).totalMintedMass();
        uint256 retired0 = LotTokenBase(address(toks[0])).totalRetiredMass();
        assertEq(minted0 - retired0, active0, "ERC1155: minted - retired != active");
        for (uint256 i = 1; i < 4; i++) {
            assertEq(toks[i].totalActiveMass(), active0, string.concat(names[i], " active mass"));
            assertEq(LotTokenBase(address(toks[i])).totalMintedMass(), minted0, string.concat(names[i], " minted mass"));
            assertEq(LotTokenBase(address(toks[i])).totalRetiredMass(), retired0, string.concat(names[i], " retired mass"));
        }
    }

    /// Scripted sequence in which every step must succeed on every back end, so the equality checks
    /// above are known to be exercised on real state changes and not only on shared reverts.
    function test_differential_scriptedHappyPath() public {
        (bool ok, uint256 a) = _run(0, 0, 2, 0, 0); // alice (a even): mint to alice on 1155 only, then mirror below
        assertTrue(ok);
        for (uint256 i = 1; i < 4; i++) {
            (ok,) = _run(i, 0, 2, 0, 0);
            assertTrue(ok);
        }
        assertEq(a, 1);
        // op 0 with a=2: mass 1 + 2 % 10000 = 3, owner alice. Mint a bigger lot too: a=1002 -> mass 1003
        uint256 b;
        for (uint256 i = 0; i < 4; i++) {
            (ok, b) = _run(i, 0, 1002, 0, 0);
            assertTrue(ok);
        }
        assertEq(b, 2);
        // split lot 2 (mass 1003, alice) into parts; a=1002 -> parts = 2 + (1002 >> 12) % 3 = 2
        uint256 kid;
        for (uint256 i = 0; i < 4; i++) {
            (ok, kid) = _run(i, 1, 1002, 2, 0);
            assertTrue(ok);
        }
        assertEq(kid, 4);
        // merge lots 1 and 4 (both alice)
        uint256 merged;
        for (uint256 i = 0; i < 4; i++) {
            (ok, merged) = _run(i, 2, 1002, 1, 4);
            assertTrue(ok);
        }
        assertEq(merged, 5);
        // retire part of lot 3, transfer part of lot 5 to bob, freeze lot 3
        for (uint256 i = 0; i < 4; i++) {
            (ok,) = _run(i, 3, 2, 3, 0);
            assertTrue(ok);
            (ok,) = _run(i, 4, 2, 5, 0);
            assertTrue(ok);
            (ok,) = _run(i, 5, 2, 3, 0);
            assertTrue(ok);
        }
        _agree(5, 99);
        assertEq(toks[0].totalActiveMass(), toks[1].totalActiveMass());
        assertEq(toks[2].totalActiveMass(), toks[3].totalActiveMass());
        assertEq(toks[0].totalActiveMass(), toks[2].totalActiveMass());
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// Stateless sequence fuzzing across all four back ends using ONLY the public ILotToken surface
/// that a normal participant can reach. Asserts mass conservation per lot and globally.
contract FuzzTest is EvalFixture {
    function setUp() public { _deploy(); }

    function _check(uint256 i, uint256 maxId) internal view {
        uint256 sumMass; uint256 sumBal;
        for (uint256 id = 1; id <= maxId; id++) {
            ILotToken.LotMetadata memory l = toks[i].getLot(id);
            sumMass += l.mass;
            uint256 b = toks[i].lotBalanceOf(alice, id) + toks[i].lotBalanceOf(bob, id);
            assertEq(b, l.mass, string.concat(names[i], ": holders != lot mass"));
            sumBal += b;
        }
        assertEq(toks[i].totalActiveMass(), sumMass, string.concat(names[i], ": totalActiveMass != lots"));
        assertEq(sumBal, sumMass);
    }

    function testFuzz_sequence(uint8[40] memory ops, uint32[40] memory args) public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 maxId;
            for (uint256 k = 0; k < 40; k++) {
                uint256 op = ops[k] % 6;
                uint256 a = uint256(args[k]);
                address actor = (a & 1) == 0 ? alice : bob;
                if (maxId == 0) op = 0;
                uint256 id = maxId == 0 ? 0 : 1 + (a >> 1) % maxId;
                vm.startPrank(actor == alice ? alice : bob);
                if (op == 0) {
                    vm.stopPrank();
                    vm.prank(admin);
                    uint256 got = toks[i].mintLot(actor, 1 + a % 10_000, ORIGIN);
                    maxId = got; // lot ids are sequential: assert it
                    vm.startPrank(actor);
                } else if (op == 1) {
                    uint256 mass = toks[i].getLot(id).mass;
                    if (mass >= 2) {
                        uint256 x = 1 + (a >> 8) % (mass - 1);
                        uint256[] memory m = new uint256[](2); m[0] = x; m[1] = mass - x;
                        uint256 before = toks[i].lotBalanceOf(actor, id);
                        try toks[i].split(id, m) returns (uint256[] memory ids2) { maxId = ids2[1]; before; } catch {}
                    }
                } else if (op == 2 && maxId >= 2) {
                    uint256 id2 = 1 + (a >> 9) % maxId;
                    uint256[] memory ids = new uint256[](2); ids[0] = id; ids[1] = id2;
                    try toks[i].merge(ids) returns (uint256 n) { maxId = n; } catch {}
                } else if (op == 3) {
                    uint256 bal = toks[i].lotBalanceOf(actor, id);
                    if (bal > 0) { try toks[i].retire(id, 1 + (a >> 8) % bal) {} catch {} }
                } else if (op == 4) {
                    uint256 bal = toks[i].lotBalanceOf(actor, id);
                    if (bal > 0) {
                        address other = actor == alice ? bob : alice;
                        try toks[i].transferLot(other, id, 1 + (a >> 8) % bal) {} catch {}
                    }
                } else if (op == 5) {
                    vm.stopPrank();
                    vm.prank(admin);
                    if ((a >> 8) & 1 == 0) toks[i].freeze(id); else toks[i].unfreeze(id);
                    vm.startPrank(actor);
                }
                vm.stopPrank();
            }
            // retire changes mass of lots; totalActiveMass tracks that, so the check covers it
            _check(i, maxId);
        }
    }

    /// pure rounding check: arbitrary split vectors, exact conservation, no dust.
    function testFuzz_split3_exact(uint32 a, uint32 b, uint32 c) public {
        a = a % 1_000_000 + 1; b = b % 1_000_000 + 1; c = c % 1_000_000 + 1;
        uint256 total = uint256(a) + b + c;
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, total);
            uint256[] memory m = new uint256[](3); m[0] = a; m[1] = b; m[2] = c;
            vm.prank(alice);
            uint256[] memory kids = toks[i].split(id, m);
            uint256 s;
            for (uint256 k = 0; k < 3; k++) s += toks[i].lotBalanceOf(alice, kids[k]);
            assertEq(s, total);
            assertEq(toks[i].getLot(id).mass, 0);
            // merge them back (double operation), still exact
            vm.prank(alice);
            uint256 back = toks[i].merge(kids);
            assertEq(toks[i].lotBalanceOf(alice, back), total);
            assertEq(toks[i].getLot(back).mass, total);
        }
    }
}

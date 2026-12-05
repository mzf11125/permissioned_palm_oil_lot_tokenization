// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// ERC-165 behaviour of the four back ends.
/// Identifier values are copied from the spec files in /home/zidan/Documents/Github/ercs/ERCS:
///   0x01ffc9a7 ERC-165 itself        (erc-165.md line 73)
///   0xffffffff must be false         (erc-165.md line 78)
///   0xd9b67a26 ERC-1155 main         (erc-1155.md lines 35 and 43)
///   0x0e89341c ERC-1155 metadata URI (erc-1155.md lines 405 and 416)
///   0x4e2312e0 ERC-1155 receiver     (erc-1155.md line 160)
/// NOT asserted because the spec files do not state them (UNVERIFIED): the ERC-7518 interface id,
/// the ERC-1400 interface id, the ERC-3643 interface id and the ERC-20 interface id.
contract InterfacesTest is EvalFixture {
    bytes4 internal constant ERC165_ID = 0x01ffc9a7;
    bytes4 internal constant INVALID_ID = 0xffffffff;
    bytes4 internal constant ERC1155_ID = 0xd9b67a26;
    bytes4 internal constant ERC1155_URI_ID = 0x0e89341c;
    bytes4 internal constant ERC1155_RECEIVER_ID = 0x4e2312e0;

    function setUp() public { _deploy(); }

    function _supports(address token, bytes4 id) internal view returns (bool ok, bool result) {
        (bool success, bytes memory ret) = token.staticcall(abi.encodeWithSelector(ERC165_ID, id));
        if (!success || ret.length != 32) return (false, false);
        return (true, abi.decode(ret, (bool)));
    }

    function test_interfaces_1155_and_7518_declareERC165_ERC1155_and_URI() public view {
        address[2] memory t = [address(toks[0]), address(toks[3])];
        for (uint256 k = 0; k < 2; k++) {
            (bool ok, bool r) = _supports(t[k], ERC165_ID);
            assertTrue(ok && r, "erc165");
            (ok, r) = _supports(t[k], ERC1155_ID);
            assertTrue(ok && r, "erc1155");
            (ok, r) = _supports(t[k], ERC1155_URI_ID);
            assertTrue(ok && r, "erc1155 metadata uri");
        }
    }

    function test_interfaces_1155_and_7518_rejectInvalidId() public view {
        address[2] memory t = [address(toks[0]), address(toks[3])];
        for (uint256 k = 0; k < 2; k++) {
            (bool ok, bool r) = _supports(t[k], INVALID_ID);
            assertTrue(ok, "call must succeed");
            assertFalse(r, "0xffffffff must be false (erc-165.md)");
        }
    }

    /// The tokens are not receivers, so they must not claim the receiver interface.
    function test_interfaces_1155_and_7518_doNotClaimReceiverInterface() public view {
        address[2] memory t = [address(toks[0]), address(toks[3])];
        for (uint256 k = 0; k < 2; k++) {
            (bool ok, bool r) = _supports(t[k], ERC1155_RECEIVER_ID);
            assertTrue(ok);
            assertFalse(r);
        }
    }

    /// Observation, not an ERC fact: the ERC-1400 and ERC-3643 style back ends do not implement
    /// supportsInterface at all, so an ERC-165 probe reverts. A reviewer should know this.
    function test_interfaces_1400_and_3643_doNotImplementERC165() public view {
        address[2] memory t = [address(toks[1]), address(toks[2])];
        for (uint256 k = 0; k < 2; k++) {
            (bool ok,) = _supports(t[k], ERC165_ID);
            assertFalse(ok, "unexpected supportsInterface implementation");
        }
    }

    /// Ids the token never registered must read false.
    function test_interfaces_unknownIdsAreFalse_1155_7518() public view {
        bytes4[3] memory unknown = [bytes4(0x12345678), bytes4(0x00000000), bytes4(0xdeadbeef)];
        address[2] memory t = [address(toks[0]), address(toks[3])];
        for (uint256 k = 0; k < 2; k++) {
            for (uint256 j = 0; j < 3; j++) {
                (bool ok, bool r) = _supports(t[k], unknown[j]);
                assertTrue(ok);
                assertFalse(r);
            }
        }
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Fixture.sol";

/// EIP-712 claim replay (cross back end, cross chain, same contract) and signature malleability.
contract ReplayTest is EvalFixture {
    uint256 constant N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;

    function setUp() public { _deploy(); }

    function _claim(uint256 id) internal view returns (ILotToken.ComplianceClaim memory) {
        return ILotToken.ComplianceClaim(id, CT, 1, block.timestamp + 1 days, 0);
    }

    function test_OK_crossBackendReplayRejected() public {
        uint256[4] memory ids;
        for (uint256 i = 0; i < 4; i++) ids[i] = _mint(i, alice, 100); // every back end: lot id 1
        for (uint256 s = 0; s < 4; s++) {
            ILotToken.ComplianceClaim memory c = _claim(ids[s]);
            bytes memory sig = _sign(address(toks[s]), issuerKey, c);
            for (uint256 t = 0; t < 4; t++) {
                if (t == s) continue;
                vm.expectRevert(ILotToken.InvalidClaimSignature.selector);
                toks[t].acceptSignedClaim(ids[t], c, sig);
            }
        }
    }

    function test_OK_sameContractReplayRejectedByNonce() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            ILotToken.ComplianceClaim memory c = _claim(id);
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            toks[i].acceptSignedClaim(id, c, sig);
            vm.expectRevert();
            toks[i].acceptSignedClaim(id, c, sig);
        }
    }

    function test_OK_crossChainReplayRejected_but_sameChainIdForkIsNot() public {
        uint256 id = _mint(2, alice, 100);
        ILotToken.ComplianceClaim memory c = _claim(id);
        bytes memory sig = _sign(address(toks[2]), issuerKey, c);
        vm.chainId(31337 + 1);
        vm.expectRevert(ILotToken.InvalidClaimSignature.selector);
        toks[2].acceptSignedClaim(id, c, sig);
        vm.chainId(31337);
        toks[2].acceptSignedClaim(id, c, sig); // same chain id (e.g. a fork that keeps its id) accepts it
    }

    function test_OK_sameAddressRedeployReplayAcrossLotIdsRejected() public {
        // a claim for lot 1 does not apply to lot 2 (lotId is in the typed data)
        uint256 a = _mint(0, alice, 10);
        uint256 b = _mint(0, alice, 10);
        ILotToken.ComplianceClaim memory c = _claim(a);
        bytes memory sig = _sign(address(toks[0]), issuerKey, c);
        vm.expectRevert();
        toks[0].acceptSignedClaim(b, c, sig);
    }

    function test_OK_malleatedHighSRejected() public {
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = _mint(i, alice, 100);
            ILotToken.ComplianceClaim memory c = _claim(id);
            bytes memory sig = _sign(address(toks[i]), issuerKey, c);
            bytes32 r; bytes32 s; uint8 v;
            assembly { r := mload(add(sig, 32)) s := mload(add(sig, 64)) v := byte(0, mload(add(sig, 96))) }
            bytes memory mal = abi.encodePacked(r, bytes32(N - uint256(s)), v == 27 ? uint8(28) : uint8(27));
            vm.expectRevert(); // OZ ECDSA rejects s in the upper half
            toks[i].acceptSignedClaim(id, c, mal);
            toks[i].acceptSignedClaim(id, c, sig); // original still works
        }
    }

    function test_OK_compactEip2098SignatureRejected_and_wrongLengthRejected() public {
        uint256 id = _mint(0, alice, 100);
        ILotToken.ComplianceClaim memory c = _claim(id);
        bytes memory sig = _sign(address(toks[0]), issuerKey, c);
        bytes32 r; bytes32 s; uint8 v;
        assembly { r := mload(add(sig, 32)) s := mload(add(sig, 64)) v := byte(0, mload(add(sig, 96))) }
        bytes32 vs = bytes32(uint256(s) | (uint256(v - 27) << 255));
        vm.expectRevert();
        toks[0].acceptSignedClaim(id, c, abi.encodePacked(r, vs));
        vm.expectRevert();
        toks[0].acceptSignedClaim(id, c, new bytes(0));
    }

    function test_OK_wrongSignerAndExpiredAndWrongNonceRejected() public {
        uint256 id = _mint(1, alice, 100);
        ILotToken.ComplianceClaim memory c = _claim(id);
        bytes memory s1 = _sign(address(toks[1]), 0xBEEF, c);
        vm.expectRevert(ILotToken.InvalidClaimSignature.selector);
        toks[1].acceptSignedClaim(id, c, s1);
        c.validUntil = block.timestamp - 1;
        s1 = _sign(address(toks[1]), issuerKey, c);
        vm.expectRevert();
        toks[1].acceptSignedClaim(id, c, s1);
        c = _claim(id); c.nonce = 5;
        s1 = _sign(address(toks[1]), issuerKey, c);
        vm.expectRevert();
        toks[1].acceptSignedClaim(id, c, s1);
    }

    function test_FINDING_issuerRotationDoesNotInvalidateNothingStored_and_ownerCanSwapIssuer() public {
        uint256 id = _mint(0, alice, 100);
        ILotToken.ComplianceClaim memory c = _claim(id);
        vm.prank(admin);
        LotTokenBase(address(toks[0])).setTrustedClaimIssuer(vm.addr(0xBEEF));
        bytes memory sg = _sign(address(toks[0]), issuerKey, c);
        vm.expectRevert(ILotToken.InvalidClaimSignature.selector);
        toks[0].acceptSignedClaim(id, c, sg);
        // single EOA issuer, single owner, no multisig / timelock / key rotation history: documented limit
    }
}

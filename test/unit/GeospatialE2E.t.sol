// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import {ILotToken} from "src/interfaces/ILotToken.sol";
import {GeospatialClaimToken} from "src/standards/erc3643/GeospatialClaimToken.sol";
import {IdentityRegistry} from "src/standards/erc3643/IdentityRegistry.sol";
import {Compliance} from "src/standards/erc3643/Compliance.sol";
import {OnchainID} from "src/standards/erc3643/OnchainID.sol";

/// Token side of the six-plot end to end run. Plot commitments come from script/geospatial_commit.py;
/// verdicts come from script/eudr_verifier.py on JRC GFC2020 v4, Hansen GFC-2025-v1.13, and OSM
/// protected areas. The verifier results are data here, not a new geospatial evaluation.
contract GeospatialE2ETest is Test {
    uint256 internal constant ISSUER_KEY = 0xA11CE;
    address internal issuer;
    address internal admin = address(0xAD);
    address internal alice = address(0xA1);
    address internal bob = address(0xB0);

    bytes32 internal constant ORIGIN = keccak256("geospatial-e2e");
    bytes32 internal constant VERDICT_PASS = keccak256("Pass");
    bytes32 internal constant VERDICT_REVIEW = keccak256("Review");
    bytes32 internal constant VERDICT_FAIL = keccak256("Fail");
    bytes32 internal constant RULESET_EPOCH = keccak256(
        "EUDR-ID-HONESTY-1.0.0+YIELD:0xa57f5d7e+FOREST:0x05ceef04+LOSS:0xb82a28a3"
    );

    // script/geospatial_commit.py on data/corpus/corpus.geojson.
    bytes32 internal constant PLOT_COMPLIANT = 0xb7832b358af64c7a44e29a789581e8fa7fcab0705727058ebe83386070fec7d2;
    bytes32 internal constant PLOT_NON_COMPLIANT = 0x3dd2e567c21082852ec7eecc34af27d62c5db62cf9f121cd38086798fc9ffaf1;
    bytes32 internal constant PLOT_BOUNDARY = 0xfeb032ec3cad4b34ebc9bec51708354ddbe942879c56893c9e986cf0f6c8a934;
    bytes32 internal constant PLOT_ADJACENT = 0x747add9765927f75773636ced471256e0ef59aca7d202f092e82f86be2de0279;
    bytes32 internal constant PLOT_INVALID = 0x6ccbb20a8a9defae3504c7c1d630913bfd2fe95b4a08b44c450c532dca03a5d0;
    bytes32 internal constant PLOT_PROTECTED = 0x5c260dcac81ea6eb3f70677476eec199bd2c7aa282a99b3b81679e8eb26a8eb9;

    GeospatialClaimToken internal token;

    function setUp() public {
        issuer = vm.addr(ISSUER_KEY);
        vm.startPrank(admin);
        IdentityRegistry reg = new IdentityRegistry();
        Compliance comp = new Compliance();
        reg.registerIdentity(alice, new OnchainID(), 360);
        reg.registerIdentity(bob, new OnchainID(), 360);
        token = new GeospatialClaimToken("Palm Oil Geospatial Lot", "CPO-GEO", address(reg), address(comp), issuer);
        comp.bindToken(address(token));
        vm.stopPrank();
    }

    function _lot(bytes32 plot) internal returns (uint256 id) {
        vm.prank(admin);
        id = token.mintLot(alice, 100, ORIGIN);
        vm.prank(admin);
        token.bindPlot(id, plot);
        vm.prank(admin);
        token.setClaimRequired(id, true);
    }

    function _claim(uint256 id, bytes32 plot, bytes32 verdict, uint256 nonce)
        internal
        view
        returns (GeospatialClaimToken.GeospatialClaim memory c)
    {
        c = GeospatialClaimToken.GeospatialClaim({
            lotId: id,
            plotCommitment: plot,
            verdict: verdict,
            rulesetEpoch: RULESET_EPOCH,
            validUntil: block.timestamp + 1 hours,
            nonce: nonce
        });
    }

    function _sign(GeospatialClaimToken.GeospatialClaim memory c) internal view returns (bytes memory) {
        (, string memory name, string memory version, uint256 chainId, address verifying,,) =
            EIP712(address(token)).eip712Domain();
        bytes32 ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(name)), keccak256(bytes(version)), chainId, verifying
        ));
        bytes32 sh = keccak256(abi.encode(
            token.GEOSPATIAL_CLAIM_TYPEHASH(), c.lotId, c.plotCommitment, c.verdict,
            c.rulesetEpoch, c.validUntil, c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ISSUER_KEY, keccak256(abi.encodePacked("\x19\x01", ds, sh)));
        return abi.encodePacked(r, s, v);
    }

    function _signGeneric(ILotToken.ComplianceClaim memory c) internal view returns (bytes memory) {
        (, string memory name, string memory version, uint256 chainId, address verifying,,) =
            EIP712(address(token)).eip712Domain();
        bytes32 ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(name)), keccak256(bytes(version)), chainId, verifying
        ));
        bytes32 sh = keccak256(abi.encode(
            keccak256("ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)"),
            c.lotId, c.claimType, c.value, c.validUntil, c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ISSUER_KEY, keccak256(abi.encodePacked("\x19\x01", ds, sh)));
        return abi.encodePacked(r, s, v);
    }

    function _expectBlocked(uint256 id) private {
        // A flagged geospatial lot with no accepted verdict needs a geospatial Pass.
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.transferLot(bob, id, 10);

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.split(id, masses);
    }

    /// The one Pass plot under the real layers: the signed claim opens transfer, split and merge.
    function test_real_pass_opens_gate() public {
        uint256 first = _lot(PLOT_ADJACENT);
        uint256 second = _lot(PLOT_ADJACENT);

        token.acceptGeospatialClaim(first, _claim(first, PLOT_ADJACENT, VERDICT_PASS, 0), _sign(_claim(first, PLOT_ADJACENT, VERDICT_PASS, 0)));
        token.acceptGeospatialClaim(second, _claim(second, PLOT_ADJACENT, VERDICT_PASS, 0), _sign(_claim(second, PLOT_ADJACENT, VERDICT_PASS, 0)));
        assertTrue(token.getLot(first).claimRequired);

        vm.prank(alice);
        token.transferLot(bob, first, 10);
        assertEq(token.lotBalanceOf(bob, first), 10);

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        vm.prank(alice);
        uint256[] memory kids = token.split(second, masses);

        uint256[] memory pair = new uint256[](2);
        pair[0] = kids[0];
        pair[1] = kids[1];
        vm.prank(alice);
        uint256 merged = token.merge(pair);
        assertEq(token.getLot(merged).mass, 100);
    }

    /// Two Review-capable plots: when the verifier signs Review, the token rejects it and the gate stays closed.
    function test_real_review_stays_blocked() public {
        bytes32[2] memory plots = [PLOT_COMPLIANT, PLOT_PROTECTED];
        for (uint256 i = 0; i < plots.length; i++) {
            uint256 first = _lot(plots[i]);
            uint256 second = _lot(plots[i]);
            GeospatialClaimToken.GeospatialClaim memory c = _claim(first, plots[i], VERDICT_REVIEW, 0);
            bytes memory signature = _sign(c);
            vm.expectRevert(abi.encodeWithSelector(GeospatialClaimToken.VerdictNotPass.selector, VERDICT_REVIEW));
            token.acceptGeospatialClaim(first, c, signature);
            assertEq(token.claimNonces(first), 0);
            _expectBlocked(first);

            uint256[] memory pair = new uint256[](2);
            pair[0] = first;
            pair[1] = second;
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, first));
            token.merge(pair);
        }
    }

    /// Two Fail-capable plots: when a Fail verdict is recorded, the lot freezes and all four operations stay blocked.
    function test_real_fail_stays_blocked() public {
        bytes32[2] memory plots = [PLOT_NON_COMPLIANT, PLOT_BOUNDARY];
        for (uint256 i = 0; i < plots.length; i++) {
            uint256 first = _lot(plots[i]);
            uint256 second = _lot(plots[i]);
            GeospatialClaimToken.GeospatialClaim memory c = _claim(first, plots[i], VERDICT_FAIL, 0);
            token.acceptGeospatialClaim(first, c, _sign(c));
            assertTrue(token.getGeospatialClaim(first).failed);
            assertTrue(token.isLotFrozen(first));

            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, first));
            token.transferLot(bob, first, 10);

            uint256[] memory masses = new uint256[](2);
            masses[0] = 40;
            masses[1] = 60;
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, first));
            token.split(first, masses);

            uint256[] memory pair = new uint256[](2);
            pair[0] = first;
            pair[1] = second;
            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, first));
            token.merge(pair);

            vm.prank(alice);
            vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, first));
            token.retire(first, 10);
        }
    }

    /// Invalid geometry is refused before signing: no claim reaches the token, gate stays closed.
    function test_real_invalid_geometry_never_signed() public {
        uint256 first = _lot(PLOT_INVALID);
        uint256 second = _lot(PLOT_INVALID);
        assertEq(token.claimNonces(first), 0);
        assertEq(token.getLot(first).complianceClaimHash, bytes32(0));
        _expectBlocked(first);

        uint256[] memory pair = new uint256[](2);
        pair[0] = first;
        pair[1] = second;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, first));
        token.merge(pair);
    }

    /// Finding a, now fixed: a generic claim from the same issuer key cannot open a flagged lot.
    function test_finding_generic_claim_cannot_open_flagged_lot() public {
        uint256 id = _lot(PLOT_NON_COMPLIANT);
        assertEq(token.getLot(id).claimRequired, true);
        assertEq(token.getLot(id).complianceClaimHash, bytes32(0));

        ILotToken.ComplianceClaim memory generic = ILotToken.ComplianceClaim({
            lotId: id,
            claimType: keccak256("NON_GEOSPATIAL_GENERIC_CLAIM"),
            value: 1,
            validUntil: block.timestamp + 1 hours,
            nonce: 0
        });
        bytes memory signature = _signGeneric(generic);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GenericClaimNotAllowed.selector, id));
        token.acceptSignedClaim(id, generic, signature);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.transferLot(bob, id, 10);
        assertEq(token.lotBalanceOf(bob, id), 0);
    }

    /// Finding b, now fixed: retire of a flagged lot needs the same valid geospatial Pass.
    function test_finding_retire_flagged_lot_blocked() public {
        uint256 id = _lot(PLOT_NON_COMPLIANT);
        assertEq(token.getLot(id).claimRequired, true);
        assertEq(token.getLot(id).complianceClaimHash, bytes32(0));

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.retire(id, 10);
        assertEq(token.getLot(id).mass, 100);
    }

    function _coords(int256[8] memory values) private pure returns (int256[] memory out) {
        out = new int256[](8);
        for (uint256 i = 0; i < values.length; i++) out[i] = values[i];
    }

    /// The on chain helper reproduces all six commitments computed by script/geospatial_commit.py.
    function test_real_plot_commitments_match_helper() public view {
        assertEq(token.computePlotCommitment(_coords([int256(101985252), 528227, 101986749, 528227, 101986749, 529724, 101985252, 529724])), PLOT_COMPLIANT);
        assertEq(token.computePlotCommitment(_coords([int256(101451353), -1026120, 101452696, -1026120, 101452696, -1024777, 101451353, -1024777])), PLOT_NON_COMPLIANT);
        assertEq(token.computePlotCommitment(_coords([int256(101076544), 206401, 101078456, 206401, 101078456, 208313, 101076544, 208313])), PLOT_BOUNDARY);
        assertEq(token.computePlotCommitment(_coords([int256(103612327), 1455008, 103613561, 1455008, 103613561, 1456242, 103612327, 1456242])), PLOT_ADJACENT);
        assertEq(token.computePlotCommitment(_coords([int256(101985252), 528227, 101986749, 529724, 101986749, 528227, 101985252, 529724])), PLOT_INVALID);
        assertEq(token.computePlotCommitment(_coords([int256(103466399), 1731316, 103467452, 1731316, 103467452, 1732369, 103466399, 1732369])), PLOT_PROTECTED);
    }
}

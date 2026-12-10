// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import "src/interfaces/ILotToken.sol";
import "src/standards/erc3643/GeospatialClaimToken.sol";
import "src/standards/erc3643/IdentityRegistry.sol";
import "src/standards/erc3643/Compliance.sol";
import "src/standards/erc3643/OnchainID.sol";

/// Regressions for the claim gate gaps: generic claim preemption and overwrite, Fail freeze,
/// rebinding to a stale plot, ungated retire, and unchanged behaviour for unflagged lots.
contract GeospatialGateFixTest is Test {
    uint256 internal constant ISSUER_KEY = 0xA11CE;
    address internal issuer;
    address internal admin = address(0xAD);
    address internal alice = address(0xA1);
    address internal bob = address(0xB0);

    bytes32 internal constant ORIGIN = keccak256("origin");
    bytes32 internal constant EPOCH_1 = bytes32(uint256(1));
    bytes32 internal constant EPOCH_2 = bytes32(uint256(2));
    bytes32 internal constant CLAIM_TYPE = keccak256("EUDR");
    bytes32 internal constant PLOT_A = keccak256("plot A");
    bytes32 internal constant PLOT_B = keccak256("plot B");

    GeospatialClaimToken internal token;

    function setUp() public {
        issuer = vm.addr(ISSUER_KEY);
        vm.startPrank(admin);
        IdentityRegistry reg = new IdentityRegistry();
        Compliance comp = new Compliance();
        reg.registerIdentity(alice, new OnchainID(), 360);
        reg.registerIdentity(bob, new OnchainID(), 360);
        token = new GeospatialClaimToken("PalmLot", "PLOT", address(reg), address(comp), issuer);
        comp.bindToken(address(token));
        vm.stopPrank();
    }

    function _mint(address to, uint256 mass) internal returns (uint256 id) {
        vm.prank(admin);
        id = token.mintLot(to, mass, ORIGIN);
    }

    function _bind(uint256 id, bytes32 plot) internal {
        vm.prank(admin);
        token.bindPlot(id, plot);
    }

    function _claim(
        uint256 id,
        bytes32 plot,
        bytes32 verdict,
        bytes32 epoch,
        uint256 validUntil,
        uint256 nonce
    ) internal pure returns (GeospatialClaimToken.GeospatialClaim memory c) {
        c = GeospatialClaimToken.GeospatialClaim({
            lotId: id,
            plotCommitment: plot,
            verdict: verdict,
            rulesetEpoch: epoch,
            validUntil: validUntil,
            nonce: nonce
        });
    }

    function _domainSeparator() internal view returns (bytes32 ds) {
        (, string memory n, string memory ver, uint256 cid, address vc,,) = EIP712(address(token)).eip712Domain();
        ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(n)), keccak256(bytes(ver)), cid, vc
        ));
    }

    function _signGeo(GeospatialClaimToken.GeospatialClaim memory c) internal view returns (bytes memory) {
        bytes32 sh = keccak256(abi.encode(
            token.GEOSPATIAL_CLAIM_TYPEHASH(), c.lotId, c.plotCommitment, c.verdict,
            c.rulesetEpoch, c.validUntil, c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ISSUER_KEY, keccak256(abi.encodePacked("\x19\x01", _domainSeparator(), sh)));
        return abi.encodePacked(r, s, v);
    }

    function _signGeneric(ILotToken.ComplianceClaim memory c) internal view returns (bytes memory) {
        bytes32 sh = keccak256(abi.encode(
            token.CLAIM_TYPEHASH(), c.lotId, c.claimType, c.value, c.validUntil, c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ISSUER_KEY, keccak256(abi.encodePacked("\x19\x01", _domainSeparator(), sh)));
        return abi.encodePacked(r, s, v);
    }

    function _acceptGeo(GeospatialClaimToken.GeospatialClaim memory c) internal {
        token.acceptGeospatialClaim(c.lotId, c, _signGeo(c));
    }

    function _genericClaim(uint256 id, uint256 nonce)
        internal
        view
        returns (ILotToken.ComplianceClaim memory c, bytes memory sig)
    {
        c = ILotToken.ComplianceClaim({
            lotId: id,
            claimType: CLAIM_TYPE,
            value: 1,
            validUntil: block.timestamp + 1 days,
            nonce: nonce
        });
        sig = _signGeneric(c);
    }

    function _acceptGeneric(uint256 id, uint256 nonce) internal {
        (ILotToken.ComplianceClaim memory c, bytes memory sig) = _genericClaim(id, nonce);
        token.acceptSignedClaim(id, c, sig);
    }

    function test_gapGenericClaimCannotOpenFlaggedGeospatialLot() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        vm.prank(admin);
        token.setClaimRequired(id, true);

        (ILotToken.ComplianceClaim memory generic, bytes memory genericSig) = _genericClaim(id, 0);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GenericClaimNotAllowed.selector, id));
        token.acceptSignedClaim(id, generic, genericSig);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.transferLot(bob, id, 1);
        assertEq(token.claimNonces(id), 0);
    }

    function test_gapGenericClaimCannotPreemptGeospatialNonce() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        GeospatialClaimToken.GeospatialClaim memory c =
            _claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0);
        bytes memory geoSignature = _signGeo(c);

        // A signed generic claim is accepted while the lot is unflagged. It must not consume
        // the verdict nonce, so the older geospatial signature remains usable.
        _acceptGeneric(id, 0);
        assertEq(token.claimNonces(id), 1);
        token.acceptGeospatialClaim(id, c, geoSignature);
        assertEq(token.geospatialClaimNonces(id), 1);
    }

    function test_gapGenericClaimCannotOverwriteStoredPass() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        _acceptGeo(_claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0));
        LotTokenBase.GeospatialClaimState memory g = token.getGeospatialClaim(id);
        assertTrue(g.digest != bytes32(0));
        assertEq(g.plotCommitment, PLOT_A);
        assertFalse(g.failed);

        (ILotToken.ComplianceClaim memory generic, bytes memory genericSig) = _genericClaim(id, 1);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GenericClaimNotAllowed.selector, id));
        token.acceptSignedClaim(id, generic, genericSig);

        LotTokenBase.GeospatialClaimState memory afterClaim = token.getGeospatialClaim(id);
        assertEq(afterClaim.digest, g.digest);
        assertEq(afterClaim.plotCommitment, PLOT_A);
        assertFalse(afterClaim.failed);
        vm.prank(alice);
        token.transferLot(bob, id, 1);
        assertEq(token.lotBalanceOf(bob, id), 1);
    }

    function test_gapFailFreezesFourOperationsAndLocksFlag() public {
        uint256 lotId = _mint(alice, 100);
        uint256 otherLot = _mint(alice, 40);
        _bind(lotId, PLOT_A);
        _acceptGeo(_claim(lotId, PLOT_A, token.VERDICT_FAIL(), EPOCH_1, block.timestamp + 1 days, 0));

        assertTrue(token.isLotFrozen(lotId));
        assertTrue(token.getLot(lotId).claimRequired);
        assertTrue(token.getGeospatialClaim(lotId).failed);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, lotId));
        token.transferLot(bob, lotId, 1);

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, lotId));
        token.split(lotId, masses);

        uint256[] memory ids = new uint256[](2);
        ids[0] = lotId;
        ids[1] = otherLot;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, lotId));
        token.merge(ids);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, lotId));
        token.retire(lotId, 1);

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, lotId));
        token.setClaimRequired(lotId, false);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, lotId));
        token.unfreeze(lotId);
    }

    function test_gapFailLiftRequiresNewerPassForSamePlot() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        _acceptGeo(_claim(id, PLOT_A, token.VERDICT_FAIL(), EPOCH_1, block.timestamp + 1 days, 0));

        GeospatialClaimToken.GeospatialClaim memory sameEpoch =
            _claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 1);
        bytes memory sameEpochSig = _signGeo(sameEpoch);
        vm.expectRevert(abi.encodeWithSelector(
            ILotToken.RulesetEpochNotHigher.selector, id, EPOCH_1, EPOCH_1
        ));
        token.acceptGeospatialClaim(id, sameEpoch, sameEpochSig);

        GeospatialClaimToken.GeospatialClaim memory otherPlot =
            _claim(id, PLOT_B, token.VERDICT_PASS(), EPOCH_2, block.timestamp + 1 days, 1);
        bytes memory otherPlotSig = _signGeo(otherPlot);
        vm.expectRevert(abi.encodeWithSelector(
            GeospatialClaimToken.PlotBindingMismatch.selector, id, PLOT_A, PLOT_B
        ));
        token.acceptGeospatialClaim(id, otherPlot, otherPlotSig);

        _acceptGeo(_claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_2, block.timestamp + 1 days, 1));
        assertFalse(token.isLotFrozen(id));
        assertFalse(token.getGeospatialClaim(id).failed);
    }

    function test_gapRebindRefusedAfterVerdictAndBeforeVerdictChangesPlot() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        GeospatialClaimToken.GeospatialClaim memory stale =
            _claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0);
        bytes memory staleSignature = _signGeo(stale);

        _bind(id, PLOT_B);
        vm.expectRevert(abi.encodeWithSelector(
            GeospatialClaimToken.PlotBindingMismatch.selector, id, PLOT_B, PLOT_A
        ));
        token.acceptGeospatialClaim(id, stale, staleSignature);

        _acceptGeo(_claim(id, PLOT_B, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0));
        vm.expectRevert(abi.encodeWithSelector(ILotToken.PlotAlreadyClaimed.selector, id));
        _bind(id, PLOT_A);
        assertEq(token.lotPlotCommitment(id), PLOT_B);
    }

    function test_gapFlaggedRetireNeedsValidPass() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_A);
        vm.prank(admin);
        token.setClaimRequired(id, true);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.retire(id, 1);

        _acceptGeo(_claim(id, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0));
        vm.prank(alice);
        token.retire(id, 1);
        assertEq(token.totalRetiredMass(), 1);
        assertEq(token.getLot(id).mass, 99);

        vm.warp(block.timestamp + 2 days);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.ClaimExpired.selector, block.timestamp - 1 days, block.timestamp));
        token.retire(id, 1);
    }

    function test_gapSplitChildrenInheritGeospatialGate() public {
        uint256 parent = _mint(alice, 100);
        _bind(parent, PLOT_A);
        _acceptGeo(_claim(parent, PLOT_A, token.VERDICT_PASS(), EPOCH_1, block.timestamp + 1 days, 0));

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        vm.prank(alice);
        uint256[] memory kids = token.split(parent, masses);
        assertEq(token.lotPlotCommitment(kids[0]), PLOT_A);
        assertTrue(token.getGeospatialClaim(kids[0]).digest != bytes32(0));
        vm.prank(alice);
        token.transferLot(bob, kids[0], 1);
        assertEq(token.lotBalanceOf(bob, kids[0]), 1);
    }

    function test_gapUnflaggedLotsKeepLegacyBehaviour() public {
        uint256 id = _mint(alice, 100);
        uint256 other = _mint(alice, 40);

        _acceptGeneric(id, 0);
        vm.prank(alice);
        token.transferLot(bob, id, 10);
        vm.prank(alice);
        token.retire(id, 5);
        assertEq(token.totalRetiredMass(), 5);

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        uint256 splitSource = _mint(alice, 100);
        vm.prank(alice);
        uint256[] memory kids = token.split(splitSource, masses);
        uint256[] memory ids = new uint256[](2);
        ids[0] = kids[0];
        ids[1] = other;
        vm.prank(alice);
        token.merge(ids);

        vm.prank(admin);
        token.setClaimRequired(other, true);
        vm.prank(admin);
        token.setClaimRequired(other, false);
        assertFalse(token.getLot(other).claimRequired);
        assertFalse(token.isLotFrozen(other));
    }
}

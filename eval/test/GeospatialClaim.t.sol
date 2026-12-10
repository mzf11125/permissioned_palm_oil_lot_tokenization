// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import "src/interfaces/ILotToken.sol";
import "src/standards/erc3643/GeospatialClaimToken.sol";
import "src/standards/erc3643/IdentityRegistry.sol";
import "src/standards/erc3643/Compliance.sol";
import "src/standards/erc3643/OnchainID.sol";

/// Token layer tests for signed geospatial verdict binding. The plot commitments come from the
/// prior geospatial corpus through script/geospatial_commit.py. Verdict values here are signer
/// inputs, not new geospatial findings.
contract GeospatialClaimTest is Test {
    uint256 internal constant ISSUER_KEY = 0xA11CE;
    address internal issuer;
    address internal admin = address(0xAD);
    address internal alice = address(0xA1);
    address internal bob = address(0xB0);

    bytes32 internal constant ORIGIN = keccak256("origin");
    bytes32 internal constant EPOCH = keccak256("jrc-hansen-descals-epoch");
    bytes32 internal constant VERDICT_PASS = keccak256("Pass");
    bytes32 internal constant VERDICT_FAIL = keccak256("Fail");
    bytes32 internal constant EPOCH_2 = bytes32(uint256(EPOCH) + 1);

    bytes32 internal constant PLOT_COMPLIANT =
        0xb7832b358af64c7a44e29a789581e8fa7fcab0705727058ebe83386070fec7d2;
    bytes32 internal constant PLOT_NON_COMPLIANT =
        0x3dd2e567c21082852ec7eecc34af27d62c5db62cf9f121cd38086798fc9ffaf1;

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

    function _bind(uint256 id, bytes32 commitment) internal {
        vm.prank(admin);
        token.bindPlot(id, commitment);
    }

    function _claim(
        uint256 id,
        bytes32 commitment,
        bytes32 verdict,
        uint256 validUntil,
        uint256 nonce
    ) internal pure returns (GeospatialClaimToken.GeospatialClaim memory c) {
        c = GeospatialClaimToken.GeospatialClaim({
            lotId: id,
            plotCommitment: commitment,
            verdict: verdict,
            rulesetEpoch: EPOCH,
            validUntil: validUntil,
            nonce: nonce
        });
    }

    function _sign(GeospatialClaimToken.GeospatialClaim memory c) internal view returns (bytes memory) {
        (, string memory n, string memory ver, uint256 cid, address vc,,) = EIP712(address(token)).eip712Domain();
        bytes32 ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(n)),
            keccak256(bytes(ver)),
            cid,
            vc
        ));
        bytes32 sh = keccak256(abi.encode(
            token.GEOSPATIAL_CLAIM_TYPEHASH(),
            c.lotId,
            c.plotCommitment,
            c.verdict,
            c.rulesetEpoch,
            c.validUntil,
            c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ISSUER_KEY, keccak256(abi.encodePacked("\x19\x01", ds, sh)));
        return abi.encodePacked(r, s, v);
    }

    function _claimWithEpoch(
        uint256 id,
        bytes32 commitment,
        bytes32 verdict,
        uint256 validUntil,
        uint256 nonce,
        bytes32 epoch
    ) internal pure returns (GeospatialClaimToken.GeospatialClaim memory c) {
        c = GeospatialClaimToken.GeospatialClaim({
            lotId: id,
            plotCommitment: commitment,
            verdict: verdict,
            rulesetEpoch: epoch,
            validUntil: validUntil,
            nonce: nonce
        });
    }

    function _accept(GeospatialClaimToken.GeospatialClaim memory c) internal {
        token.acceptGeospatialClaim(c.lotId, c, _sign(c));
    }

    function test_geospatial_claimAcceptedAndGateEnforced() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        vm.prank(admin);
        token.setClaimRequired(id, true);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, id));
        token.transferLot(bob, id, 10);

        _accept(_claim(id, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0));
        ILotToken.LotMetadata memory lot = token.getLot(id);
        assertTrue(lot.complianceClaimHash != bytes32(0));
        assertTrue(lot.claimRequired);
        assertEq(token.geospatialClaimNonces(id), 1);

        vm.prank(alice);
        token.transferLot(bob, id, 10);
        assertEq(token.lotBalanceOf(bob, id), 10);
        assertEq(token.lotBalanceOf(alice, id), 90);
    }

    function test_geospatial_splitAndMergeEnforced() public {
        uint256 parent = _mint(alice, 100);
        uint256 other = _mint(alice, 40);
        _bind(parent, PLOT_COMPLIANT);
        _bind(other, PLOT_COMPLIANT);
        vm.prank(admin);
        token.setClaimRequired(parent, true);
        vm.prank(admin);
        token.setClaimRequired(other, true);

        uint256[] memory masses = new uint256[](2);
        masses[0] = 40;
        masses[1] = 60;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, parent));
        token.split(parent, masses);

        uint256[] memory pair = new uint256[](2);
        pair[0] = parent;
        pair[1] = other;
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.GeospatialClaimRequired.selector, parent));
        token.merge(pair);

        _accept(_claim(parent, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0));
        _accept(_claim(other, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0));

        vm.prank(alice);
        uint256[] memory kids = token.split(parent, masses);
        assertEq(token.getLot(kids[0]).mass, 40);
        assertEq(token.getLot(kids[1]).mass, 60);

        pair[0] = kids[0];
        pair[1] = other;
        vm.prank(alice);
        uint256 merged = token.merge(pair);
        assertEq(token.getLot(merged).mass, 80);
    }

    function test_geospatial_expiredClaimReverts() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        uint256 expired = block.timestamp - 1;
        GeospatialClaimToken.GeospatialClaim memory c = _claim(id, PLOT_COMPLIANT, VERDICT_PASS, expired, 0);
        bytes memory sig = _sign(c);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.ClaimExpired.selector, expired, block.timestamp));
        token.acceptGeospatialClaim(id, c, sig);
    }

    function test_geospatial_nonceReplayReverts() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        GeospatialClaimToken.GeospatialClaim memory c =
            _claim(id, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0);
        _accept(c);
        bytes memory sig = _sign(c);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.InvalidNonce.selector, 1, 0));
        token.acceptGeospatialClaim(id, c, sig);
    }

    function test_geospatial_invalidSignatureReverts() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        GeospatialClaimToken.GeospatialClaim memory c =
            _claim(id, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0);
        (, string memory n, string memory ver, uint256 cid, address vc,,) = EIP712(address(token)).eip712Domain();
        bytes32 ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(n)), keccak256(bytes(ver)), cid, vc
        ));
        bytes32 sh = keccak256(abi.encode(
            token.GEOSPATIAL_CLAIM_TYPEHASH(), c.lotId, c.plotCommitment, c.verdict,
            c.rulesetEpoch, c.validUntil, c.nonce
        ));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xB0B, keccak256(abi.encodePacked("\x19\x01", ds, sh)));
        bytes memory badSig = abi.encodePacked(r, s, v);
        vm.expectRevert(ILotToken.InvalidClaimSignature.selector);
        token.acceptGeospatialClaim(id, c, badSig);
    }

    function test_geospatial_wrongPlotAndLotBindingRevert() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        GeospatialClaimToken.GeospatialClaim memory wrongPlot =
            _claim(id, PLOT_NON_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0);
        bytes memory plotSig = _sign(wrongPlot);
        vm.expectRevert(abi.encodeWithSelector(
            GeospatialClaimToken.PlotBindingMismatch.selector, id, PLOT_COMPLIANT, PLOT_NON_COMPLIANT
        ));
        token.acceptGeospatialClaim(id, wrongPlot, plotSig);

        uint256 otherLot = _mint(alice, 50);
        GeospatialClaimToken.GeospatialClaim memory wrongLot =
            _claim(otherLot, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0);
        bytes memory lotSig = _sign(wrongLot);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotNotFound.selector, otherLot));
        token.acceptGeospatialClaim(id, wrongLot, lotSig);
    }

    function test_geospatial_failVerdictRecordedAndFreezes() public {
        uint256 id = _mint(alice, 100);
        _bind(id, PLOT_COMPLIANT);
        GeospatialClaimToken.GeospatialClaim memory c =
            _claim(id, PLOT_COMPLIANT, VERDICT_FAIL, block.timestamp + 1 days, 0);
        _accept(c);

        LotTokenBase.GeospatialClaimState memory g = token.getGeospatialClaim(id);
        assertTrue(g.digest != bytes32(0));
        assertTrue(g.failed);
        assertEq(g.rulesetEpoch, EPOCH);
        assertEq(g.validUntil, block.timestamp + 1 days);
        assertTrue(token.isLotFrozen(id));
        assertTrue(token.getLot(id).claimRequired);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.LotIsFrozen.selector, id));
        token.transferLot(bob, id, 1);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, id));
        token.unfreeze(id);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(ILotToken.FailVerdictActive.selector, id));
        token.setClaimRequired(id, false);

        // The only lift path: newer Pass for the same plot with a higher ruleset epoch.
        _accept(_claimWithEpoch(id, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 2 days, 1, EPOCH_2));
        assertFalse(token.isLotFrozen(id));
        assertFalse(token.getGeospatialClaim(id).failed);
        vm.prank(alice);
        token.transferLot(bob, id, 1);
        assertEq(token.lotBalanceOf(bob, id), 1);
    }

    function test_geospatial_commitmentMatchesOnChainHelper() public view {
        int256[] memory coords = new int256[](8);
        coords[0] = 101985252;
        coords[1] = 528227;
        coords[2] = 101986749;
        coords[3] = 528227;
        coords[4] = 101986749;
        coords[5] = 529724;
        coords[6] = 101985252;
        coords[7] = 529724;
        assertEq(token.computePlotCommitment(coords), PLOT_COMPLIANT);
    }

    function test_geospatial_gasRegistrationAndEnforcement() public {
        uint256[8] memory g;
        uint256 gated = _mint(alice, 100);
        _bind(gated, PLOT_COMPLIANT);
        vm.prank(admin);
        token.setClaimRequired(gated, true);
        _accept(_claim(gated, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0));

        // Ungated baselines use a lot with no binding and no flag. The flag can no longer be
        // cleared on a lot with a stored geospatial claim, which is the intended gate fix.
        uint256 plain = _mint(alice, 100);

        uint256 coldLot = _mint(alice, 100);
        _bind(coldLot, PLOT_COMPLIANT);
        {
            GeospatialClaimToken.GeospatialClaim memory cold =
                _claim(coldLot, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0);
            bytes memory coldSig = _sign(cold);
            token.acceptGeospatialClaim(coldLot, cold, coldSig);
            g[0] = vm.lastCallGas().gasTotalUsed;
        }
        {
            // Same lot and warmed storage for both measurements. Epoch rises, the second Pass
            // is a legal replacement of the first one under the no downgrade rule.
            GeospatialClaimToken.GeospatialClaim memory warm =
                _claimWithEpoch(coldLot, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 2 days, 1, EPOCH_2);
            bytes memory warmSig = _sign(warm);
            token.acceptGeospatialClaim(coldLot, warm, warmSig);
            g[1] = vm.lastCallGas().gasTotalUsed;
        }

        vm.prank(alice);
        token.transferLot(bob, gated, 1);
        vm.prank(alice);
        token.transferLot(bob, gated, 1);
        g[3] = vm.lastCallGas().gasTotalUsed;

        vm.prank(alice);
        token.transferLot(bob, plain, 1);
        vm.prank(alice);
        token.transferLot(bob, plain, 1);
        g[2] = vm.lastCallGas().gasTotalUsed;

        uint256[] memory masses = new uint256[](2);
        masses[0] = 10;
        masses[1] = 90;
        uint256[] memory ids = new uint256[](2);
        // Split needs a lot whose full mass is still held by the caller, so use fresh lots.
        uint256 splitGated = _mint(alice, 100);
        _bind(splitGated, PLOT_COMPLIANT);
        _accept(_claim(splitGated, PLOT_COMPLIANT, VERDICT_PASS, block.timestamp + 1 days, 0));
        vm.prank(alice);
        uint256[] memory kids = token.split(splitGated, masses);
        g[4] = vm.lastCallGas().gasTotalUsed;

        ids[0] = kids[0];
        ids[1] = kids[1];
        vm.prank(alice);
        token.merge(ids);
        g[6] = vm.lastCallGas().gasTotalUsed;

        uint256 splitPlain = _mint(alice, 100);
        vm.prank(alice);
        uint256[] memory plainKids = token.split(splitPlain, masses);
        g[5] = vm.lastCallGas().gasTotalUsed;

        ids[0] = plainKids[0];
        ids[1] = plainKids[1];
        vm.prank(alice);
        token.merge(ids);
        g[7] = vm.lastCallGas().gasTotalUsed;

        console2.log("GEO_TABLE metric,gas");
        console2.log("GEO_TABLE acceptGeospatialClaimCold", g[0]);
        console2.log("GEO_TABLE acceptGeospatialClaimWarm", g[1]);
        console2.log("GEO_TABLE transferLotGateDisabled", g[2]);
        console2.log("GEO_TABLE transferLotGateEnabled", g[3]);
        console2.log("GEO_TABLE splitWithClaimGate", g[4]);
        console2.log("GEO_TABLE splitWithoutClaimGate", g[5]);
        console2.log("GEO_TABLE mergeWithClaimGate", g[6]);
        console2.log("GEO_TABLE mergeWithoutClaimGate", g[7]);
    }
}

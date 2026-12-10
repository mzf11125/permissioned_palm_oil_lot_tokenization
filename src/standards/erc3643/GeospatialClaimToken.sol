// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "./ERC3643LotToken.sol";

/// Permissioned lot token that binds a signed geospatial EUDR verdict to an ERC-3643 lot id.
/// The verdict is produced by an external verification layer, reported in prior work, and is
/// consumed here as an EIP-712 claim. No plot geometry or geospatial result is computed on chain.
/// A Pass opens a flagged lot only when its plot commitment matches the lot's current binding.
/// A Fail freezes the lot. Only a newer Pass for the same plot with a higher ruleset epoch
/// clears that freeze, so an agent cannot unfreeze or clear the flag by a separate transaction.
contract GeospatialClaimToken is ERC3643LotToken {
    struct GeospatialClaim {
        uint256 lotId;
        bytes32 plotCommitment;
        bytes32 verdict;
        bytes32 rulesetEpoch;
        uint256 validUntil;
        uint256 nonce;
    }

    bytes32 public constant GEOSPATIAL_CLAIM_TYPEHASH = keccak256(
        "GeospatialClaim(uint256 lotId,bytes32 plotCommitment,bytes32 verdict,bytes32 rulesetEpoch,uint256 validUntil,uint256 nonce)"
    );
    bytes32 public constant VERDICT_PASS = keccak256("Pass");
    bytes32 public constant VERDICT_FAIL = keccak256("Fail");

    event PlotBound(uint256 indexed lotId, bytes32 indexed plotCommitment);
    event GeospatialClaimAccepted(
        uint256 indexed lotId,
        bytes32 indexed plotCommitment,
        bytes32 verdict,
        bytes32 rulesetEpoch,
        bytes32 digest
    );

    error PlotNotBound(uint256 lotId);
    error PlotBindingMismatch(uint256 lotId, bytes32 expected, bytes32 actual);
    error VerdictNotPass(bytes32 verdict);

    constructor(
        string memory _name,
        string memory _symbol,
        address _identityRegistry,
        address _compliance,
        address _trustedClaimIssuer
    ) ERC3643LotToken(_name, _symbol, _identityRegistry, _compliance, _trustedClaimIssuer) {}

    /// Agent supplied binding from a lot id to the commitment of a real plot in the prior corpus.
    /// Binding may change only before a verdict is recorded. After a verdict the lot is pinned to
    /// that plot, so a stale Pass cannot be made valid by rebinding the lot to a different plot.
    function bindPlot(uint256 lotId, bytes32 plotCommitment) external onlyAgent {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        if (plotCommitment == bytes32(0)) revert PlotNotBound(lotId);
        if (_geospatialClaims[lotId].digest != bytes32(0) || _geospatialClaims[lotId].failed) {
            revert PlotAlreadyClaimed(lotId);
        }
        lotPlotCommitment[lotId] = plotCommitment;
        emit PlotBound(lotId, plotCommitment);
    }

    /// Stored verdict for a lot. digest is zero until the first signed verdict is accepted.
    function getGeospatialClaim(uint256 lotId) external view returns (LotTokenBase.GeospatialClaimState memory) {
        return _geospatialClaims[lotId];
    }

    /// Accepts a signed Pass or Fail verdict for the plot bound to lotId. Pass and Fail share the
    /// verdict typehash but use a nonces stream separate from generic ComplianceClaim, so a generic
    /// claim cannot preempt a signed verdict. The verdict is stored in base state, which the claim
    /// gate reads, and never in the generic compliance claim fields.
    function acceptGeospatialClaim(
        uint256 lotId,
        GeospatialClaim calldata claim,
        bytes calldata signature
    ) external {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        if (claim.lotId != lotId) revert LotNotFound(claim.lotId);

        bytes32 expected = lotPlotCommitment[lotId];
        if (expected == bytes32(0)) revert PlotNotBound(lotId);
        if (claim.plotCommitment != expected) revert PlotBindingMismatch(lotId, expected, claim.plotCommitment);
        if (claim.verdict != VERDICT_PASS && claim.verdict != VERDICT_FAIL) revert VerdictNotPass(claim.verdict);
        if (block.timestamp > claim.validUntil) revert ClaimExpired(claim.validUntil, block.timestamp);
        if (claim.nonce != geospatialClaimNonces[lotId]) {
            revert InvalidNonce(geospatialClaimNonces[lotId], claim.nonce);
        }

        bytes32 structHash = keccak256(abi.encode(
            GEOSPATIAL_CLAIM_TYPEHASH,
            claim.lotId,
            claim.plotCommitment,
            claim.verdict,
            claim.rulesetEpoch,
            claim.validUntil,
            claim.nonce
        ));
        bytes32 digest = _hashTypedDataV4(structHash);
        address signer = ECDSA.recover(digest, signature);
        if (signer != trustedClaimIssuer || signer == address(0)) revert InvalidClaimSignature();

        bool isPass = claim.verdict == VERDICT_PASS;
        LotTokenBase.GeospatialClaimState storage current = _geospatialClaims[lotId];
        if (current.digest != bytes32(0) || current.failed) {
            if (claim.plotCommitment != current.plotCommitment) {
                revert PlotBindingMismatch(lotId, current.plotCommitment, claim.plotCommitment);
            }
            // No verdict downgrade: a replacement must use a strictly higher ruleset epoch.
            if (uint256(claim.rulesetEpoch) <= uint256(current.rulesetEpoch)) {
                revert RulesetEpochNotHigher(lotId, current.rulesetEpoch, claim.rulesetEpoch);
            }
        }

        bool wasFailed = current.failed;
        geospatialClaimNonces[lotId]++;
        current.digest = digest;
        current.plotCommitment = claim.plotCommitment;
        current.rulesetEpoch = claim.rulesetEpoch;
        current.validUntil = claim.validUntil;
        current.failed = !isPass;
        // Keep the legacy metadata fields in sync for readers that still inspect getLot().
        // The gate itself reads the separate geospatial record.
        _lots[lotId].complianceClaimHash = digest;
        _lots[lotId].claimExpiry = claim.validUntil;
        _lots[lotId].claimRequired = true;

        if (isPass && wasFailed) {
            // A newer Pass for the same plot and a higher ruleset epoch is the only way to lift
            // a Fail freeze. The event records who observed the lift.
            _lots[lotId].isFrozen = false;
            emit LotUnfrozen(lotId);
        } else if (!isPass && !wasFailed) {
            _lots[lotId].isFrozen = true;
            emit LotFrozen(lotId);
        }

        emit GeospatialClaimAccepted(lotId, claim.plotCommitment, claim.verdict, claim.rulesetEpoch, digest);
    }

    /// An agent cannot lift a Fail freeze directly. Only a newer Pass can, through the verdict path.
    function unfreeze(uint256 lotId) public override(ILotToken, LotTokenBase) {
        if (_geospatialClaims[lotId].failed) revert FailVerdictActive(lotId);
        super.unfreeze(lotId);
    }

    /// Canonical plot commitment helper. Input is scaled integer coordinates from the prior corpus,
    /// packed as signed 32 byte big endian words, matching the script used to prepare fixtures.
    function computePlotCommitment(int256[] calldata scaledCoordinates) external pure returns (bytes32) {
        return keccak256(abi.encodePacked(scaledCoordinates));
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "./ERC3643LotToken.sol";

/// Permissioned lot token that binds a signed geospatial EUDR verdict to an ERC-3643 lot id.
/// The verdict is produced by an external verification layer, reported in prior work, and is
/// consumed here as an EIP-712 claim. No plot geometry or geospatial result is computed on chain.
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

    /// Agent supplied binding from a lot id to the commitment of a real plot in the prior corpus.
    mapping(uint256 => bytes32) public lotPlotCommitment;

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

    function bindPlot(uint256 lotId, bytes32 plotCommitment) external onlyAgent {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        if (plotCommitment == bytes32(0)) revert PlotNotBound(lotId);
        lotPlotCommitment[lotId] = plotCommitment;
        emit PlotBound(lotId, plotCommitment);
    }

    /// Accepts a signed verdict for the plot bound to lotId. Uses the inherited claim nonce and
    /// stores the EIP-712 digest in the inherited claim gate fields, so transfer, split and merge
    /// all enforce the claim once claimRequired is set.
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
        if (claim.verdict != VERDICT_PASS) revert VerdictNotPass(claim.verdict);
        if (block.timestamp > claim.validUntil) revert ClaimExpired(claim.validUntil, block.timestamp);
        if (claim.nonce != claimNonces[lotId]) revert InvalidNonce(claimNonces[lotId], claim.nonce);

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

        claimNonces[lotId]++;
        _lots[lotId].complianceClaimHash = digest;
        _lots[lotId].claimExpiry = claim.validUntil;
        _lots[lotId].claimRequired = true;

        emit GeospatialClaimAccepted(lotId, claim.plotCommitment, claim.verdict, claim.rulesetEpoch, digest);
    }

    /// Canonical plot commitment helper. Input is scaled integer coordinates from the prior corpus,
    /// packed as signed 32 byte big endian words, matching the script used to prepare fixtures.
    function computePlotCommitment(int256[] calldata scaledCoordinates) external pure returns (bytes32) {
        return keccak256(abi.encodePacked(scaledCoordinates));
    }
}

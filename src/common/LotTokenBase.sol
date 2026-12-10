// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "../interfaces/ILotToken.sol";

/**
 * @title LotTokenBase
 * @notice Abstract base contract managing lot metadata, lifecycle state transitions,
 *         mass balance accounting, agent authorization, and EIP-712 compliance claims.
 */
abstract contract LotTokenBase is ILotToken, EIP712 {
    bytes32 public constant CLAIM_TYPEHASH =
        keccak256("ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)");

    address public owner;
    address public trustedClaimIssuer;

    mapping(address => bool) public override isAgent;

    uint256 internal _nextLotId = 1;
    mapping(uint256 => LotMetadata) internal _lots;
    // Generic and geospatial claims use different EIP-712 typehashes and different nonce streams,
    // so a signed generic claim cannot consume the nonce of a signed geospatial verdict.
    mapping(uint256 => uint256) public claimNonces;
    mapping(uint256 => uint256) public geospatialClaimNonces;

    struct GeospatialClaimState {
        bytes32 digest;
        bytes32 plotCommitment;
        bytes32 rulesetEpoch;
        uint256 validUntil;
        bool failed;
    }

    /// Geospatial verdicts live outside LotMetadata. A signed generic claim can never replace a
    /// stored verdict, and the claim gate reads this record instead of the generic claim fields.
    mapping(uint256 => GeospatialClaimState) internal _geospatialClaims;
    /// Agent supplied binding from a lot id to the commitment of a real plot. Kept in the base
    /// so the gate can compare the verdict plot with the lot's current binding.
    mapping(uint256 => bytes32) public lotPlotCommitment;

    uint256 public override totalActiveMass;
    uint256 public totalMintedMass;
    uint256 public totalRetiredMass;

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier onlyAgent() {
        if (!isAgent[msg.sender] && msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor(
        string memory tokenName,
        string memory tokenVersion,
        address _trustedClaimIssuer
    ) EIP712(tokenName, tokenVersion) {
        owner = msg.sender;
        isAgent[msg.sender] = true;
        trustedClaimIssuer = _trustedClaimIssuer;
    }

    function setAgent(address agent, bool status) external override onlyOwner {
        isAgent[agent] = status;
        emit AgentSet(agent, status);
    }

    function setTrustedClaimIssuer(address _issuer) external onlyOwner {
        trustedClaimIssuer = _issuer;
    }

    function setClaimRequired(uint256 lotId, bool required) external override onlyAgent {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        if (!required) {
            if (_geospatialClaims[lotId].failed) revert FailVerdictActive(lotId);
            if (_geospatialClaims[lotId].digest != bytes32(0)) revert GeospatialClaimActive(lotId);
        }
        _lots[lotId].claimRequired = required;
        emit ClaimRequirementSet(lotId, required);
    }

    function getLot(uint256 lotId) external view override returns (LotMetadata memory) {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        return _lots[lotId];
    }

    function isLotFrozen(uint256 lotId) public view override returns (bool) {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        return _lots[lotId].isFrozen;
    }

    function freeze(uint256 lotId) public virtual override onlyAgent {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        _lots[lotId].isFrozen = true;
        emit LotFrozen(lotId);
    }

    function unfreeze(uint256 lotId) public virtual override onlyAgent {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        _lots[lotId].isFrozen = false;
        emit LotUnfrozen(lotId);
    }

    function acceptSignedClaim(
        uint256 lotId,
        ComplianceClaim calldata claim,
        bytes calldata signature
    ) external virtual override {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        if (claim.lotId != lotId) revert LotNotFound(claim.lotId);
        // A flagged geospatial lot must be opened by a signed geospatial verdict. Accepting a
        // generic claim here used to overwrite the stored Pass and open the lot.
        if (
            _lots[lotId].claimRequired
                && (lotPlotCommitment[lotId] != bytes32(0) || _geospatialClaims[lotId].digest != bytes32(0))
        ) revert GenericClaimNotAllowed(lotId);
        if (block.timestamp > claim.validUntil) revert ClaimExpired(claim.validUntil, block.timestamp);
        if (claim.nonce != claimNonces[lotId]) revert InvalidNonce(claimNonces[lotId], claim.nonce);

        bytes32 structHash = keccak256(
            abi.encode(CLAIM_TYPEHASH, claim.lotId, claim.claimType, claim.value, claim.validUntil, claim.nonce)
        );
        bytes32 digest = _hashTypedDataV4(structHash);
        address signer = ECDSA.recover(digest, signature);
        if (signer != trustedClaimIssuer || signer == address(0)) revert InvalidClaimSignature();

        claimNonces[lotId]++;
        _lots[lotId].complianceClaimHash = digest;
        _lots[lotId].claimExpiry = claim.validUntil;
        emit ComplianceClaimAccepted(lotId, claim.claimType, digest);
    }

    function _checkClaimGate(uint256 lotId) internal view {
        LotMetadata storage lot = _lots[lotId];
        GeospatialClaimState storage geo = _geospatialClaims[lotId];
        if (geo.failed) revert FailVerdictActive(lotId);

        if (lot.claimRequired) {
            if (lotPlotCommitment[lotId] != bytes32(0) || geo.digest != bytes32(0)) {
                // A flagged geospatial lot needs an unexpired Pass for its own bound plot.
                if (geo.digest == bytes32(0)) revert GeospatialClaimRequired(lotId);
                if (geo.plotCommitment != lotPlotCommitment[lotId]) {
                    revert GeospatialClaimPlotMismatch(lotId, lotPlotCommitment[lotId], geo.plotCommitment);
                }
                if (block.timestamp > geo.validUntil) revert ClaimExpired(geo.validUntil, block.timestamp);
            } else {
                // Generic compliance claim path. Unflagged lots keep the old expiry check below.
                if (lot.complianceClaimHash == bytes32(0)) revert ComplianceClaimRequired(lotId);
                if (block.timestamp > lot.claimExpiry) revert ClaimExpired(lot.claimExpiry, block.timestamp);
            }
        } else if (lot.claimExpiry > 0 && block.timestamp > lot.claimExpiry) {
            revert ClaimExpired(lot.claimExpiry, block.timestamp);
        }
    }

    function _baseMintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) internal returns (uint256 lotId) {
        if (mass == 0 || mass > type(uint128).max) revert InvalidMass();
        if (totalActiveMass + mass > type(uint128).max) revert InvalidMass();

        lotId = _nextLotId++;
        _lots[lotId] = LotMetadata({
            mass: mass,
            originHash: originHash,
            isFrozen: false,
            createdAt: block.timestamp,
            complianceClaimHash: bytes32(0),
            claimExpiry: 0,
            claimRequired: false
        });
        totalActiveMass += mass;
        totalMintedMass += mass;
        emit LotMinted(lotId, to, mass, originHash);
    }

    function _baseSplit(
        uint256 parentLotId,
        uint256[] calldata masses
    ) internal returns (uint256[] memory newLotIds) {
        if (_lots[parentLotId].createdAt == 0) revert LotNotFound(parentLotId);
        if (_lots[parentLotId].isFrozen) revert LotIsFrozen(parentLotId);
        if (masses.length < 2) revert InvalidMass();

        uint256 parentMass = _lots[parentLotId].mass;
        uint256 totalChildMass = 0;
        for (uint256 i = 0; i < masses.length; i++) {
            if (masses[i] == 0) revert InvalidMass();
            totalChildMass += masses[i];
        }
        if (totalChildMass != parentMass) {
            revert MassBalanceMismatch(parentMass, totalChildMass);
        }

        bytes32 parentOrigin = _lots[parentLotId].originHash;
        bytes32 parentClaim = _lots[parentLotId].complianceClaimHash;
        uint256 parentExpiry = _lots[parentLotId].claimExpiry;
        bool parentRequired = _lots[parentLotId].claimRequired;
        GeospatialClaimState memory parentGeo = _geospatialClaims[parentLotId];
        bytes32 parentPlot = lotPlotCommitment[parentLotId];
        _lots[parentLotId].mass = 0;

        newLotIds = new uint256[](masses.length);
        for (uint256 i = 0; i < masses.length; i++) {
            uint256 childLotId = _nextLotId++;
            bytes32 derivedOrigin = keccak256(abi.encodePacked(parentOrigin, parentLotId, i));
            _lots[childLotId] = LotMetadata({
                mass: masses[i],
                originHash: derivedOrigin,
                isFrozen: false,
                createdAt: block.timestamp,
                complianceClaimHash: parentClaim,
                claimExpiry: parentExpiry,
                claimRequired: parentRequired
            });
            _geospatialClaims[childLotId] = parentGeo;
            lotPlotCommitment[childLotId] = parentPlot;
            newLotIds[i] = childLotId;
        }

        emit LotSplit(parentLotId, newLotIds, masses);
    }

    function _baseMerge(
        uint256[] calldata lotIds
    ) internal returns (uint256 newLotId, uint256 totalMass, bytes32 blendedOrigin) {
        if (lotIds.length < 2) revert InvalidMass();

        bytes32[] memory origins = new bytes32[](lotIds.length);
        bool allHaveValidClaims = true;
        uint256 minExpiry = type(uint256).max;
        bool anyRequired = false;

        for (uint256 i = 0; i < lotIds.length; i++) {
            uint256 id = lotIds[i];
            if (_lots[id].createdAt == 0) revert LotNotFound(id);
            if (_lots[id].isFrozen) revert LotIsFrozen(id);
            if (_lots[id].mass == 0) revert InvalidMass();
            totalMass += _lots[id].mass;
            origins[i] = _lots[id].originHash;

            if (_lots[id].complianceClaimHash == bytes32(0) || block.timestamp > _lots[id].claimExpiry) {
                allHaveValidClaims = false;
            } else if (_lots[id].claimExpiry < minExpiry) {
                minExpiry = _lots[id].claimExpiry;
            }

            if (_lots[id].claimRequired) {
                anyRequired = true;
            }

            _lots[id].mass = 0;
        }

        blendedOrigin = keccak256(abi.encode(lotIds, origins));
        newLotId = _nextLotId++;

        bytes32 blendedClaim = allHaveValidClaims ? keccak256(abi.encode(lotIds, blendedOrigin)) : bytes32(0);
        uint256 mergedExpiry = allHaveValidClaims ? minExpiry : 0;

        _lots[newLotId] = LotMetadata({
            mass: totalMass,
            originHash: blendedOrigin,
            isFrozen: false,
            createdAt: block.timestamp,
            complianceClaimHash: blendedClaim,
            claimExpiry: mergedExpiry,
            claimRequired: anyRequired
        });

        emit LotMerged(lotIds, newLotId, totalMass);
    }

    function _baseRetire(uint256 lotId, uint256 amount) internal {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        // Export is the regulated step. A flagged lot must satisfy the same gate as a transfer.
        // The extra check is skipped for unflagged lots to keep their gas profile unchanged.
        if (_lots[lotId].claimRequired || _geospatialClaims[lotId].failed) _checkClaimGate(lotId);
        if (_lots[lotId].isFrozen) revert LotIsFrozen(lotId);
        if (amount == 0 || amount > _lots[lotId].mass) {
            revert InsufficientLotBalance(lotId, _lots[lotId].mass, amount);
        }

        _lots[lotId].mass -= amount;
        totalActiveMass -= amount;
        totalRetiredMass += amount;

        emit LotRetired(lotId, amount, _lots[lotId].mass);
    }
}

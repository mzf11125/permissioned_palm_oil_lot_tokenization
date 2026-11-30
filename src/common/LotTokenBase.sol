// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "../interfaces/ILotToken.sol";

/**
 * @title LotTokenBase
 * @notice Abstract base contract managing lot metadata, lifecycle state transitions,
 *         mass balance accounting, and EIP-712 external compliance claims.
 */
abstract contract LotTokenBase is ILotToken, EIP712 {
    bytes32 public constant CLAIM_TYPEHASH =
        keccak256("ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)");

    address public owner;
    address public trustedClaimIssuer;

    uint256 internal _nextLotId = 1;
    mapping(uint256 => LotMetadata) internal _lots;
    mapping(uint256 => uint256) public claimNonces;

    uint256 public override totalActiveMass;
    uint256 public totalMintedMass;
    uint256 public totalRetiredMass;

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor(
        string memory tokenName,
        string memory tokenVersion,
        address _trustedClaimIssuer
    ) EIP712(tokenName, tokenVersion) {
        owner = msg.sender;
        trustedClaimIssuer = _trustedClaimIssuer;
    }

    function setTrustedClaimIssuer(address _issuer) external onlyOwner {
        trustedClaimIssuer = _issuer;
    }

    function getLot(uint256 lotId) external view override returns (LotMetadata memory) {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        return _lots[lotId];
    }

    function isLotFrozen(uint256 lotId) public view override returns (bool) {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        return _lots[lotId].isFrozen;
    }

    function freeze(uint256 lotId) external virtual override {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
        _lots[lotId].isFrozen = true;
        emit LotFrozen(lotId);
    }

    function unfreeze(uint256 lotId) external virtual override {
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
        emit ComplianceClaimAccepted(lotId, claim.claimType, digest);
    }

    function _baseMintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) internal returns (uint256 lotId) {
        if (mass == 0) revert InvalidMass();
        lotId = _nextLotId++;
        _lots[lotId] = LotMetadata({
            mass: mass,
            originHash: originHash,
            isFrozen: false,
            createdAt: block.timestamp,
            complianceClaimHash: bytes32(0)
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
                complianceClaimHash: parentClaim
            });
            newLotIds[i] = childLotId;
        }

        emit LotSplit(parentLotId, newLotIds, masses);
    }

    function _baseMerge(
        uint256[] calldata lotIds
    ) internal returns (uint256 newLotId, uint256 totalMass, bytes32 blendedOrigin) {
        if (lotIds.length < 2) revert InvalidMass();

        bytes32[] memory origins = new bytes32[](lotIds.length);
        for (uint256 i = 0; i < lotIds.length; i++) {
            uint256 id = lotIds[i];
            if (_lots[id].createdAt == 0) revert LotNotFound(id);
            if (_lots[id].isFrozen) revert LotIsFrozen(id);
            if (_lots[id].mass == 0) revert InvalidMass();
            totalMass += _lots[id].mass;
            origins[i] = _lots[id].originHash;
            _lots[id].mass = 0;
        }

        blendedOrigin = keccak256(abi.encode(lotIds, origins));
        newLotId = _nextLotId++;
        _lots[newLotId] = LotMetadata({
            mass: totalMass,
            originHash: blendedOrigin,
            isFrozen: false,
            createdAt: block.timestamp,
            complianceClaimHash: bytes32(0)
        });

        emit LotMerged(lotIds, newLotId, totalMass);
    }

    function _baseRetire(uint256 lotId, uint256 amount) internal {
        if (_lots[lotId].createdAt == 0) revert LotNotFound(lotId);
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

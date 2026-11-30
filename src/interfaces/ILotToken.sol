// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title ILotToken
 * @notice Unified interface for palm oil lot lifecycle operations across four ERC back ends:
 *         ERC-1155 baseline, ERC-1400 style, ERC-3643 style, and ERC-7518 style.
 */
interface ILotToken {
    struct LotMetadata {
        uint256 mass;
        bytes32 originHash;
        bool isFrozen;
        uint256 createdAt;
        bytes32 complianceClaimHash;
    }

    struct ComplianceClaim {
        uint256 lotId;
        bytes32 claimType;
        uint256 value;
        uint256 validUntil;
        uint256 nonce;
    }

    event LotMinted(uint256 indexed lotId, address indexed to, uint256 mass, bytes32 originHash);
    event LotSplit(uint256 indexed parentLotId, uint256[] newLotIds, uint256[] masses);
    event LotMerged(uint256[] sourceLotIds, uint256 indexed newLotId, uint256 totalMass);
    event LotRetired(uint256 indexed lotId, uint256 massRetired, uint256 remainingMass);
    event LotFrozen(uint256 indexed lotId);
    event LotUnfrozen(uint256 indexed lotId);
    event ComplianceClaimAccepted(uint256 indexed lotId, bytes32 indexed claimType, bytes32 claimHash);

    error LotNotFound(uint256 lotId);
    error LotIsFrozen(uint256 lotId);
    error InvalidMass();
    error MassBalanceMismatch(uint256 expected, uint256 actual);
    error InsufficientLotBalance(uint256 lotId, uint256 available, uint256 required);
    error TransferNotAllowed(address from, address to, uint256 lotId);
    error InvalidClaimSignature();
    error ClaimExpired(uint256 validUntil, uint256 currentTimestamp);
    error InvalidNonce(uint256 expected, uint256 actual);
    error Unauthorized();

    /**
     * @notice Mints a new palm oil lot with physical mass and cryptographic origin hash.
     */
    function mintLot(address to, uint256 mass, bytes32 originHash) external returns (uint256 lotId);

    /**
     * @notice Splits a lot into multiple sub-lots, conserving total mass.
     */
    function split(uint256 lotId, uint256[] calldata masses) external returns (uint256[] memory newLotIds);

    /**
     * @notice Blends multiple lots into a single output lot, conserving total mass.
     */
    function merge(uint256[] calldata lotIds) external returns (uint256 newLotId);

    /**
     * @notice Retires (burns) a given mass of a lot upon export, consumption, or processing.
     */
    function retire(uint256 lotId, uint256 amount) external;

    /**
     * @notice Freezes a lot, preventing transfers and lifecycle operations.
     */
    function freeze(uint256 lotId) external;

    /**
     * @notice Unfreezes a frozen lot.
     */
    function unfreeze(uint256 lotId) external;

    /**
     * @notice Checks whether a lot is currently frozen.
     */
    function isLotFrozen(uint256 lotId) external view returns (bool);

    /**
     * @notice Transfers a lot (or fraction thereof) to a recipient.
     */
    function transferLot(address to, uint256 lotId, uint256 amount) external;

    /**
     * @notice Consumes a signed EIP-712 external compliance claim without onchain oracle calls.
     */
    function acceptSignedClaim(uint256 lotId, ComplianceClaim calldata claim, bytes calldata signature) external;

    /**
     * @notice Returns metadata for a given lot ID.
     */
    function getLot(uint256 lotId) external view returns (LotMetadata memory);

    /**
     * @notice Returns the lot balance of a specific holder.
     */
    function lotBalanceOf(address account, uint256 lotId) external view returns (uint256);

    /**
     * @notice Total active mass in existence across all lots.
     */
    function totalActiveMass() external view returns (uint256);

    /**
     * @notice Returns the standard name for identification and benchmarking.
     */
    function standardName() external pure returns (string memory);
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title ILotToken
 * @notice Unified interface for palm oil lot lifecycle operations across four ERC back ends:
 *         ERC-1155 baseline, ERC-1400 style, ERC-3643 style (simplified), and ERC-7518 style (simplified).
 */
interface ILotToken {
    struct LotMetadata {
        uint256 mass;
        bytes32 originHash;
        bool isFrozen;
        uint256 createdAt;
        bytes32 complianceClaimHash;
        uint256 claimExpiry;
        bool claimRequired;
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
    event AgentSet(address indexed agent, bool status);
    event ClaimRequirementSet(uint256 indexed lotId, bool required);

    error LotNotFound(uint256 lotId);
    error LotIsFrozen(uint256 lotId);
    error InvalidMass();
    error MassBalanceMismatch(uint256 expected, uint256 actual);
    error InsufficientLotBalance(uint256 lotId, uint256 available, uint256 required);
    error TransferNotAllowed(address from, address to, uint256 lotId);
    error InvalidClaimSignature();
    error ClaimExpired(uint256 validUntil, uint256 currentTimestamp);
    error ComplianceClaimRequired(uint256 lotId);
    error InvalidNonce(uint256 expected, uint256 actual);
    error Unauthorized();
    error GeospatialClaimRequired(uint256 lotId);
    error GeospatialClaimPlotMismatch(uint256 lotId, bytes32 expected, bytes32 actual);
    error FailVerdictActive(uint256 lotId);
    error GeospatialClaimActive(uint256 lotId);
    error GenericClaimNotAllowed(uint256 lotId);
    error PlotAlreadyClaimed(uint256 lotId);
    error RulesetEpochNotHigher(uint256 lotId, bytes32 current, bytes32 incoming);

    /**
     * @notice Mints a new palm oil lot with physical mass and cryptographic origin hash.
     *         Callable only by authorized agents / owner.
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
     *         Callable only by authorized agents / owner.
     */
    function freeze(uint256 lotId) external;

    /**
     * @notice Unfreezes a frozen lot.
     *         Callable only by authorized agents / owner.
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
     * @notice Enables or disables mandatory valid compliance claim gating for lot transfers.
     */
    function setClaimRequired(uint256 lotId, bool required) external;

    /**
     * @notice Authorizes or revokes an operational agent (e.g. mill operator, inspector).
     */
    function setAgent(address agent, bool status) external;

    /**
     * @notice Checks if an address is an authorized agent.
     */
    function isAgent(address agent) external view returns (bool);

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

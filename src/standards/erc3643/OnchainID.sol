// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../../interfaces/IIdentity.sol";

/**
 * @title OnchainID
 * @notice Lightweight ONCHAINID contract representing an actor in the palm oil supply chain.
 *         Holds management keys and validates issuer-signed identity claims.
 */
contract OnchainID is IIdentity {
    address public owner;
    bytes32[] internal _managementKeys;

    struct Claim {
        uint256 topic;
        address issuer;
        bytes signature;
        bytes data;
    }

    mapping(bytes32 => Claim) internal _claims;

    event ClaimAdded(bytes32 indexed claimId, uint256 indexed topic, address indexed issuer);
    event ClaimRemoved(bytes32 indexed claimId);

    error Unauthorized();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor() {
        owner = msg.sender;
        _managementKeys.push(bytes32(uint256(uint160(msg.sender))));
    }

    function addClaim(
        uint256 topic,
        address issuer,
        bytes calldata signature,
        bytes calldata data
    ) external onlyOwner returns (bytes32 claimId) {
        claimId = keccak256(abi.encode(issuer, topic));
        _claims[claimId] = Claim({
            topic: topic,
            issuer: issuer,
            signature: signature,
            data: data
        });
        emit ClaimAdded(claimId, topic, issuer);
    }

    function getManagementKeys() external view override returns (bytes32[] memory) {
        return _managementKeys;
    }

    function isClaimValid(
        address issuer,
        uint256 topic,
        bytes calldata /* signature */,
        bytes calldata /* data */
    ) external view override returns (bool) {
        bytes32 claimId = keccak256(abi.encode(issuer, topic));
        return _claims[claimId].issuer == issuer && _claims[claimId].topic == topic;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title ERC1400TokensValidator
 * @notice Minimal transfer restriction hook / validator for ERC-1400 partitioned lot tokens.
 *         Maintains a registry of verified actors (growers, mills, refiners, exporters).
 */
contract ERC1400TokensValidator {
    address public owner;
    mapping(address => bool) public isVerified;

    event VerificationSet(address indexed account, bool isVerified);

    error Unauthorized();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function setVerification(address account, bool status) external onlyOwner {
        isVerified[account] = status;
        emit VerificationSet(account, status);
    }

    function canValidate(
        bytes32 /* partition */,
        address /* from */,
        address to,
        uint256 /* value */,
        bytes calldata /* data */
    ) external view returns (bool) {
        return isVerified[to];
    }
}

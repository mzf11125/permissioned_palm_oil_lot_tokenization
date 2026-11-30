// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title IIdentity
 * @notice Lightweight ONCHAINID identity interface for ERC-3643 actors.
 */
interface IIdentity {
    function getManagementKeys() external view returns (bytes32[] memory);
    function isClaimValid(
        address issuer,
        uint256 topic,
        bytes calldata signature,
        bytes calldata data
    ) external view returns (bool);
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./ILotToken.sol";

/**
 * @title IERC1400Lot
 * @notice ERC-1400 partition-based security token interface tailored for commodity lot lifecycle.
 */
interface IERC1400Lot is ILotToken {
    event IssuedByPartition(bytes32 indexed partition, address indexed to, uint256 value, bytes data);
    event RedeemedByPartition(bytes32 indexed partition, address indexed from, uint256 value, bytes data);
    event TransferByPartition(
        bytes32 indexed fromPartition,
        address operator,
        address indexed from,
        address indexed to,
        uint256 value,
        bytes data,
        bytes operatorData
    );

    function balanceOfByPartition(bytes32 partition, address tokenHolder) external view returns (uint256);
    function partitionsOf(address tokenHolder) external view returns (bytes32[] memory);
    function totalPartitions() external view returns (bytes32[] memory);
    function transferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes calldata data
    ) external returns (bytes32);
    function canTransferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes calldata data
    ) external view returns (bytes1 statusCode, bytes32 reason, bytes32 targetPartition);
    function issueByPartition(
        bytes32 partition,
        address tokenHolder,
        uint256 value,
        bytes calldata data
    ) external;
    function redeemByPartition(
        bytes32 partition,
        uint256 value,
        bytes calldata data
    ) external;
}

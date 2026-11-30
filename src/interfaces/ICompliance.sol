// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title ICompliance
 * @notice Interface for ERC-3643 modular compliance contract.
 */
interface ICompliance {
    function canTransfer(address from, address to, uint256 value) external view returns (bool);
    function transferred(address from, address to, uint256 value) external;
    function created(address to, uint256 value) external;
    function destroyed(address from, uint256 value) external;
    function isTokenBound(address token) external view returns (bool);
    function bindToken(address token) external;
    function unbindToken(address token) external;
}

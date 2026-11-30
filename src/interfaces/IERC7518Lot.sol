// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./ILotToken.sol";

/**
 * @title IERC7518Lot
 * @notice ERC-7518 (DyCIST) dynamic compliant security token interface tailored for lot lifecycle.
 */
interface IERC7518Lot is ILotToken {
    event TokensLocked(address indexed account, uint256 indexed id, uint256 amount, uint256 releaseTime);
    event TokenUnlocked(address indexed account, uint256 indexed id);
    event TokensForceTransferred(address indexed from, address indexed to, uint256 indexed id, uint256 amount);
    event AddressFrozen(address indexed account, bytes data);
    event AddressUnfrozen(address indexed account, bytes data);
    event TransferRestricted(uint256 indexed id);
    event TransferRestrictionRemoved(uint256 indexed id);

    function transferableBalance(address account, uint256 id) external view returns (uint256);
    function lockedBalanceOf(address account, uint256 id) external view returns (uint256);
    function restrictTransfer(uint256 id) external returns (bool);
    function removeRestriction(uint256 id) external returns (bool);
    function canTransfer(address from, address to, uint256 id, uint256 amount, bytes calldata data) external view returns (bool);
    function lockTokens(address account, uint256 id, uint256 amount, uint256 releaseTime) external returns (bool);
    function unlockToken(address account, uint256 id) external;
    function forceTransfer(address from, address to, uint256 id, uint256 amount, bytes memory data) external returns (bool);
    function freezeAddress(address account, bytes calldata data) external returns (bool);
    function unfreezeAddress(address account, bytes calldata data) external returns (bool);
    function isAddressFrozen(address account) external view returns (bool);
    function isTransferRestricted(uint256 id) external view returns (bool);
}

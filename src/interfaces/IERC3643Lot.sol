// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./ILotToken.sol";
import "./IIdentityRegistry.sol";
import "./ICompliance.sol";

/**
 * @title IERC3643Lot
 * @notice ERC-3643 (T-REX) permissioned token interface adapted for commodity lot lifecycle.
 */
interface IERC3643Lot is ILotToken {
    event UpdatedTokenInformation(string newName, string newSymbol, uint8 newDecimals, string newVersion, address newOnchainID);
    event IdentityRegistryAdded(address indexed identityRegistry);
    event ComplianceAdded(address indexed compliance);
    event AddressFrozen(address indexed userAddress, bool indexed isFrozen, address indexed owner);
    event TokensFrozen(address indexed userAddress, uint256 amount);
    event TokensUnfrozen(address indexed userAddress, uint256 amount);
    event Paused(address account);
    event Unpaused(address account);

    function identityRegistry() external view returns (IIdentityRegistry);
    function compliance() external view returns (ICompliance);
    function isFrozen(address userAddress) external view returns (bool);
    function setAddressFrozen(address userAddress, bool freezeStatus) external;
    function freezePartialTokens(address userAddress, uint256 amount) external;
    function unfreezePartialTokens(address userAddress, uint256 amount) external;
    function paused() external view returns (bool);
    function pause() external;
    function unpause() external;
    function canTransfer(address to, uint256 value) external view returns (bool);
}

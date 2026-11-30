// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./IIdentity.sol";

/**
 * @title IIdentityRegistry
 * @notice Interface for ERC-3643 identity registry managing on-chain identities and verification status.
 */
interface IIdentityRegistry {
    event IdentityRegistered(address indexed investorAddress, IIdentity indexed identity);
    event IdentityRemoved(address indexed investorAddress, IIdentity indexed identity);
    event IdentityUpdated(address indexed investorAddress, IIdentity indexed oldIdentity, IIdentity indexed newIdentity);
    event CountryUpdated(address indexed investorAddress, uint16 indexed country);

    function registerIdentity(address userAddress, IIdentity identityContract, uint16 country) external;
    function deleteIdentity(address userAddress) external;
    function setIdentity(address userAddress, IIdentity identityContract) external;
    function setCountry(address userAddress, uint16 country) external;
    function identity(address userAddress) external view returns (IIdentity);
    function investorCountry(address userAddress) external view returns (uint16);
    function isVerified(address userAddress) external view returns (bool);
}

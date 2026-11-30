// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../../interfaces/IIdentityRegistry.sol";
import "../../interfaces/IIdentity.sol";

/**
 * @title IdentityRegistry
 * @notice T-REX style Identity Registry mapping supply-chain actor addresses to OnchainID contracts.
 */
contract IdentityRegistry is IIdentityRegistry {
    address public owner;

    mapping(address => IIdentity) internal _identities;
    mapping(address => uint16) internal _countries;

    error Unauthorized();
    error IdentityAlreadyExists(address userAddress);
    error IdentityDoesNotExist(address userAddress);

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function registerIdentity(
        address userAddress,
        IIdentity identityContract,
        uint16 country
    ) external override onlyOwner {
        if (address(_identities[userAddress]) != address(0)) revert IdentityAlreadyExists(userAddress);
        _identities[userAddress] = identityContract;
        _countries[userAddress] = country;
        emit IdentityRegistered(userAddress, identityContract);
        emit CountryUpdated(userAddress, country);
    }

    function deleteIdentity(address userAddress) external override onlyOwner {
        IIdentity oldIdentity = _identities[userAddress];
        if (address(oldIdentity) == address(0)) revert IdentityDoesNotExist(userAddress);
        delete _identities[userAddress];
        delete _countries[userAddress];
        emit IdentityRemoved(userAddress, oldIdentity);
    }

    function setIdentity(address userAddress, IIdentity identityContract) external override onlyOwner {
        IIdentity oldIdentity = _identities[userAddress];
        _identities[userAddress] = identityContract;
        emit IdentityUpdated(userAddress, oldIdentity, identityContract);
    }

    function setCountry(address userAddress, uint16 country) external override onlyOwner {
        _countries[userAddress] = country;
        emit CountryUpdated(userAddress, country);
    }

    function identity(address userAddress) external view override returns (IIdentity) {
        return _identities[userAddress];
    }

    function investorCountry(address userAddress) external view override returns (uint16) {
        return _countries[userAddress];
    }

    function isVerified(address userAddress) external view override returns (bool) {
        return address(_identities[userAddress]) != address(0);
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../../interfaces/ICompliance.sol";

/**
 * @title Compliance
 * @notice T-REX modular compliance contract enforcing transfer rules across palm oil lot holders.
 */
contract Compliance is ICompliance {
    address public owner;
    mapping(address => bool) internal _boundTokens;

    // Optional compliance rules (e.g. max holders, country restrictions)
    uint256 public maxHolders;
    uint256 public currentHolders;
    mapping(address => bool) public hasHeldTokens;

    event TokenBound(address indexed token);
    event TokenUnbound(address indexed token);

    error Unauthorized();
    error NotBoundToken();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor() {
        owner = msg.sender;
        maxHolders = 1000;
    }

    function bindToken(address token) external override onlyOwner {
        _boundTokens[token] = true;
        emit TokenBound(token);
    }

    function unbindToken(address token) external override onlyOwner {
        _boundTokens[token] = false;
        emit TokenUnbound(token);
    }

    function isTokenBound(address token) external view override returns (bool) {
        return _boundTokens[token];
    }

    function canTransfer(address /* from */, address /* to */, uint256 /* value */) external view override returns (bool) {
        // Base compliance rules: token must be bound
        if (!_boundTokens[msg.sender]) return false;
        return true;
    }

    function transferred(address /* from */, address to, uint256 /* value */) external override {
        if (!_boundTokens[msg.sender]) revert NotBoundToken();
        if (!hasHeldTokens[to]) {
            hasHeldTokens[to] = true;
            currentHolders++;
        }
    }

    function created(address to, uint256 /* value */) external override {
        if (!_boundTokens[msg.sender]) revert NotBoundToken();
        if (!hasHeldTokens[to]) {
            hasHeldTokens[to] = true;
            currentHolders++;
        }
    }

    function destroyed(address /* from */, uint256 /* value */) external view override {
        if (!_boundTokens[msg.sender]) revert NotBoundToken();
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../../common/LotTokenBase.sol";
import "../../interfaces/IERC3643Lot.sol";
import "./IdentityRegistry.sol";
import "./Compliance.sol";

/**
 * @title ERC3643LotToken
 * @notice T-REX (ERC-3643) permissioned security token implementation for palm oil lot lifecycle.
 *         Combines ERC-20 compliance, on-chain Identity Registry checks, and modular Compliance rules.
 *         Transfers to unverified holders strictly revert.
 */
contract ERC3643LotToken is LotTokenBase, IERC3643Lot, IERC20 {
    IIdentityRegistry public override identityRegistry;
    ICompliance public override compliance;

    string public name;
    string public symbol;
    uint8 public constant decimals = 0; // Lots measured in integer mass units (e.g. kg)

    uint256 internal _totalSupply;
    mapping(address => uint256) internal _balances;
    mapping(address => mapping(address => uint256)) internal _allowances;

    // Per-lot balance tracking
    mapping(uint256 => mapping(address => uint256)) internal _lotBalances;

    // Freezing and pause state
    mapping(address => bool) internal _frozenAddresses;
    mapping(address => uint256) internal _frozenTokens;
    bool internal _paused;

    mapping(address => bool) public isAgent;

    error ContractPaused();
    error AddressIsFrozen(address userAddress);
    error NotAgent();

    modifier onlyAgent() {
        if (!isAgent[msg.sender] && msg.sender != owner) revert NotAgent();
        _;
    }

    modifier whenNotPaused() {
        if (_paused) revert ContractPaused();
        _;
    }

    constructor(
        string memory _name,
        string memory _symbol,
        address _identityRegistry,
        address _compliance,
        address _trustedClaimIssuer
    ) LotTokenBase("ERC3643LotToken", "1", _trustedClaimIssuer) {
        name = _name;
        symbol = _symbol;
        identityRegistry = IIdentityRegistry(_identityRegistry);
        compliance = ICompliance(_compliance);
        isAgent[msg.sender] = true;
    }

    function standardName() external pure override returns (string memory) {
        return "ERC-3643 T-REX";
    }

    function setAgent(address agent, bool status) external onlyOwner {
        isAgent[agent] = status;
    }

    function setIdentityRegistry(address _identityRegistry) external onlyOwner {
        identityRegistry = IIdentityRegistry(_identityRegistry);
        emit IdentityRegistryAdded(_identityRegistry);
    }

    function setCompliance(address _compliance) external onlyOwner {
        compliance = ICompliance(_compliance);
        emit ComplianceAdded(_compliance);
    }

    // --- Lot Lifecycle Operations ---

    function mintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) external override onlyAgent whenNotPaused returns (uint256 lotId) {
        if (!identityRegistry.isVerified(to)) {
            revert TransferNotAllowed(address(0), to, 0);
        }
        lotId = _baseMintLot(to, mass, originHash);
        _lotBalances[lotId][to] += mass;
        _balances[to] += mass;
        _totalSupply += mass;

        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            compliance.created(to, mass);
        }

        emit Transfer(address(0), to, mass);
    }

    function split(
        uint256 lotId,
        uint256[] calldata masses
    ) external override whenNotPaused returns (uint256[] memory newLotIds) {
        uint256 lotMass = _lots[lotId].mass;
        if (_lotBalances[lotId][msg.sender] < lotMass) {
            revert InsufficientLotBalance(lotId, _lotBalances[lotId][msg.sender], lotMass);
        }
        newLotIds = _baseSplit(lotId, masses);
        _lotBalances[lotId][msg.sender] -= lotMass;

        for (uint256 i = 0; i < newLotIds.length; i++) {
            _lotBalances[newLotIds[i]][msg.sender] += masses[i];
        }
    }

    function merge(
        uint256[] calldata lotIds
    ) external override whenNotPaused returns (uint256 newLotId) {
        if (lotIds.length < 2) revert InvalidMass();
        for (uint256 i = 0; i < lotIds.length; i++) {
            uint256 id = lotIds[i];
            uint256 m = _lots[id].mass;
            if (_lotBalances[id][msg.sender] < m) {
                revert InsufficientLotBalance(id, _lotBalances[id][msg.sender], m);
            }
            _lotBalances[id][msg.sender] -= m;
        }
        uint256 totalMass;
        bytes32 blendedOrigin;
        (newLotId, totalMass, blendedOrigin) = _baseMerge(lotIds);
        _lotBalances[newLotId][msg.sender] += totalMass;
    }

    function retire(uint256 lotId, uint256 amount) external override whenNotPaused {
        if (_lotBalances[lotId][msg.sender] < amount) {
            revert InsufficientLotBalance(lotId, _lotBalances[lotId][msg.sender], amount);
        }
        _baseRetire(lotId, amount);
        _lotBalances[lotId][msg.sender] -= amount;
        _balances[msg.sender] -= amount;
        _totalSupply -= amount;

        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            compliance.destroyed(msg.sender, amount);
        }

        emit Transfer(msg.sender, address(0), amount);
    }

    function transferLot(address to, uint256 lotId, uint256 amount) external override whenNotPaused {
        if (isLotFrozen(lotId)) revert LotIsFrozen(lotId);
        if (_frozenAddresses[msg.sender]) revert AddressIsFrozen(msg.sender);
        if (_frozenAddresses[to]) revert AddressIsFrozen(to);
        if (_lotBalances[lotId][msg.sender] < amount) {
            revert InsufficientLotBalance(lotId, _lotBalances[lotId][msg.sender], amount);
        }
        if (!identityRegistry.isVerified(to)) {
            revert TransferNotAllowed(msg.sender, to, lotId);
        }
        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            if (!compliance.canTransfer(msg.sender, to, amount)) {
                revert TransferNotAllowed(msg.sender, to, lotId);
            }
        }

        _lotBalances[lotId][msg.sender] -= amount;
        _lotBalances[lotId][to] += amount;
        _balances[msg.sender] -= amount;
        _balances[to] += amount;

        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            compliance.transferred(msg.sender, to, amount);
        }

        emit Transfer(msg.sender, to, amount);
    }

    function lotBalanceOf(address account, uint256 lotId) external view override returns (uint256) {
        return _lotBalances[lotId][account];
    }

    // --- ERC-3643 Standard Compliance & Controls ---

    function canTransfer(address to, uint256 value) external view override returns (bool) {
        if (_paused) return false;
        if (_frozenAddresses[msg.sender] || _frozenAddresses[to]) return false;
        if (_balances[msg.sender] < value) return false;
        if (!identityRegistry.isVerified(to)) return false;
        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            return compliance.canTransfer(msg.sender, to, value);
        }
        return true;
    }

    function isFrozen(address userAddress) external view override returns (bool) {
        return _frozenAddresses[userAddress];
    }

    function setAddressFrozen(address userAddress, bool freezeStatus) external override onlyAgent {
        _frozenAddresses[userAddress] = freezeStatus;
        emit AddressFrozen(userAddress, freezeStatus, msg.sender);
    }

    function freezePartialTokens(address userAddress, uint256 amount) external override onlyAgent {
        _frozenTokens[userAddress] += amount;
        emit TokensFrozen(userAddress, amount);
    }

    function unfreezePartialTokens(address userAddress, uint256 amount) external override onlyAgent {
        if (_frozenTokens[userAddress] >= amount) {
            _frozenTokens[userAddress] -= amount;
        } else {
            _frozenTokens[userAddress] = 0;
        }
        emit TokensUnfrozen(userAddress, amount);
    }

    function paused() external view override returns (bool) {
        return _paused;
    }

    function pause() external override onlyAgent {
        _paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external override onlyAgent {
        _paused = false;
        emit Unpaused(msg.sender);
    }

    // --- ERC-20 Standard Interface ---

    function totalSupply() external view override returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address to, uint256 value) external override whenNotPaused returns (bool) {
        if (_frozenAddresses[msg.sender]) revert AddressIsFrozen(msg.sender);
        if (_frozenAddresses[to]) revert AddressIsFrozen(to);
        if (_balances[msg.sender] < value) revert InsufficientLotBalance(0, _balances[msg.sender], value);
        if (!identityRegistry.isVerified(to)) revert TransferNotAllowed(msg.sender, to, 0);
        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            if (!compliance.canTransfer(msg.sender, to, value)) revert TransferNotAllowed(msg.sender, to, 0);
        }

        _balances[msg.sender] -= value;
        _balances[to] += value;

        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            compliance.transferred(msg.sender, to, value);
        }

        emit Transfer(msg.sender, to, value);
        return true;
    }

    function allowance(address tokenOwner, address spender) external view override returns (uint256) {
        return _allowances[tokenOwner][spender];
    }

    function approve(address spender, uint256 value) external override returns (bool) {
        _allowances[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    function transferFrom(address from, address to, uint256 value) external override whenNotPaused returns (bool) {
        if (_frozenAddresses[from]) revert AddressIsFrozen(from);
        if (_frozenAddresses[to]) revert AddressIsFrozen(to);
        if (_balances[from] < value) revert InsufficientLotBalance(0, _balances[from], value);
        if (_allowances[from][msg.sender] < value) revert Unauthorized();
        if (!identityRegistry.isVerified(to)) revert TransferNotAllowed(from, to, 0);
        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            if (!compliance.canTransfer(from, to, value)) revert TransferNotAllowed(from, to, 0);
        }

        _allowances[from][msg.sender] -= value;
        _balances[from] -= value;
        _balances[to] += value;

        if (address(compliance) != address(0) && compliance.isTokenBound(address(this))) {
            compliance.transferred(from, to, value);
        }

        emit Transfer(from, to, value);
        return true;
    }
}

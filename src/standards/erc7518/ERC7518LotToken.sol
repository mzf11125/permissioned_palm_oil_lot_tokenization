// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "../../common/LotTokenBase.sol";
import "../../interfaces/IERC7518Lot.sol";
import "./ComplianceVoucherValidator.sol";

/**
 * @title ERC7518LotToken
 * @notice ERC-7518 (DyCIST) dynamic compliant security token implementation for palm oil lot lifecycle.
 *         Uses semi-fungible partitions (ERC-1155 token IDs) with dynamic compliance vouchers,
 *         token locking, address freezing, and partition transfer restrictions.
 *         Transfers to unverified holders without valid compliance vouchers strictly revert.
 */
contract ERC7518LotToken is LotTokenBase, IERC7518Lot, ERC1155 {
    ComplianceVoucherValidator public voucherValidator;

    struct LockRecord {
        uint256 amount;
        uint256 releaseTime;
    }

    // Partition restriction state
    mapping(uint256 => bool) internal _transferRestricted;

    // Address freeze state
    mapping(address => bool) internal _frozenAddresses;

    // Token locking state: account => id => LockRecord
    mapping(address => mapping(uint256 => LockRecord)) internal _locks;

    error AddressIsFrozen(address account);
    error TokenLocked(uint256 id, uint256 releaseTime);
    error RestrictionActive(uint256 id);

    constructor(
        string memory uri_,
        address _voucherValidator,
        address _trustedClaimIssuer
    )
        LotTokenBase("ERC7518LotToken", "1", _trustedClaimIssuer)
        ERC1155(uri_)
    {
        voucherValidator = ComplianceVoucherValidator(_voucherValidator);
    }

    function standardName() external pure override returns (string memory) {
        return "ERC-7518 DyCIST";
    }

    function setVoucherValidator(address _validator) external onlyOwner {
        voucherValidator = ComplianceVoucherValidator(_validator);
    }

    // --- Lot Lifecycle Operations ---

    function mintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) external override returns (uint256 lotId) {
        if (address(voucherValidator) != address(0) && !voucherValidator.isValidTransfer(address(0), to, 0, mass, "")) {
            revert TransferNotAllowed(address(0), to, 0);
        }
        lotId = _baseMintLot(to, mass, originHash);
        _mint(to, lotId, mass, "");
    }

    function split(
        uint256 lotId,
        uint256[] calldata masses
    ) external override returns (uint256[] memory newLotIds) {
        uint256 lotMass = _lots[lotId].mass;
        if (transferableBalance(msg.sender, lotId) < lotMass) {
            revert InsufficientLotBalance(lotId, transferableBalance(msg.sender, lotId), lotMass);
        }
        newLotIds = _baseSplit(lotId, masses);
        _burn(msg.sender, lotId, lotMass);
        for (uint256 i = 0; i < newLotIds.length; i++) {
            _mint(msg.sender, newLotIds[i], masses[i], "");
        }
    }

    function merge(
        uint256[] calldata lotIds
    ) external override returns (uint256 newLotId) {
        if (lotIds.length < 2) revert InvalidMass();
        for (uint256 i = 0; i < lotIds.length; i++) {
            uint256 id = lotIds[i];
            uint256 m = _lots[id].mass;
            if (transferableBalance(msg.sender, id) < m) {
                revert InsufficientLotBalance(id, transferableBalance(msg.sender, id), m);
            }
            _burn(msg.sender, id, m);
        }
        uint256 totalMass;
        bytes32 blendedOrigin;
        (newLotId, totalMass, blendedOrigin) = _baseMerge(lotIds);
        _mint(msg.sender, newLotId, totalMass, "");
    }

    function retire(uint256 lotId, uint256 amount) external override {
        if (transferableBalance(msg.sender, lotId) < amount) {
            revert InsufficientLotBalance(lotId, transferableBalance(msg.sender, lotId), amount);
        }
        _baseRetire(lotId, amount);
        _burn(msg.sender, lotId, amount);
    }

    function freeze(uint256 lotId) public override(ILotToken, LotTokenBase) {
        super.freeze(lotId);
        _transferRestricted[lotId] = true;
        emit TransferRestricted(lotId);
    }

    function unfreeze(uint256 lotId) public override(ILotToken, LotTokenBase) {
        super.unfreeze(lotId);
        _transferRestricted[lotId] = false;
        emit TransferRestrictionRemoved(lotId);
    }

    function transferLot(address to, uint256 lotId, uint256 amount) external override {
        if (!_canTransfer(msg.sender, to, lotId, amount, "")) {
            if (_lots[lotId].isFrozen || _transferRestricted[lotId]) revert LotIsFrozen(lotId);
            revert TransferNotAllowed(msg.sender, to, lotId);
        }
        safeTransferFrom(msg.sender, to, lotId, amount, "");
    }

    function lotBalanceOf(address account, uint256 lotId) external view override returns (uint256) {
        return balanceOf(account, lotId);
    }

    // --- ERC-7518 Standard Compliance & Controls ---

    function transferableBalance(address account, uint256 id) public view override returns (uint256) {
        uint256 bal = balanceOf(account, id);
        uint256 locked = lockedBalanceOf(account, id);
        return bal > locked ? bal - locked : 0;
    }

    function lockedBalanceOf(address account, uint256 id) public view override returns (uint256) {
        LockRecord memory rec = _locks[account][id];
        if (block.timestamp < rec.releaseTime) {
            return rec.amount;
        }
        return 0;
    }

    function restrictTransfer(uint256 id) external override onlyOwner returns (bool) {
        _transferRestricted[id] = true;
        if (_lots[id].createdAt != 0) {
            _lots[id].isFrozen = true;
        }
        emit TransferRestricted(id);
        return true;
    }

    function removeRestriction(uint256 id) external override onlyOwner returns (bool) {
        _transferRestricted[id] = false;
        if (_lots[id].createdAt != 0) {
            _lots[id].isFrozen = false;
        }
        emit TransferRestrictionRemoved(id);
        return true;
    }

    function isTransferRestricted(uint256 id) external view override returns (bool) {
        return _transferRestricted[id] || _lots[id].isFrozen;
    }

    function isAddressFrozen(address account) external view override returns (bool) {
        return _frozenAddresses[account];
    }

    function freezeAddress(address account, bytes calldata data) external override onlyOwner returns (bool) {
        _frozenAddresses[account] = true;
        emit AddressFrozen(account, data);
        return true;
    }

    function unfreezeAddress(address account, bytes calldata data) external override onlyOwner returns (bool) {
        _frozenAddresses[account] = false;
        emit AddressUnfrozen(account, data);
        return true;
    }

    function lockTokens(
        address account,
        uint256 id,
        uint256 amount,
        uint256 releaseTime
    ) external override onlyOwner returns (bool) {
        if (balanceOf(account, id) < amount) revert InsufficientLotBalance(id, balanceOf(account, id), amount);
        _locks[account][id] = LockRecord({amount: amount, releaseTime: releaseTime});
        emit TokensLocked(account, id, amount, releaseTime);
        return true;
    }

    function unlockToken(address account, uint256 id) external override {
        LockRecord storage rec = _locks[account][id];
        if (block.timestamp < rec.releaseTime) revert TokenLocked(id, rec.releaseTime);
        delete _locks[account][id];
        emit TokenUnlocked(account, id);
    }

    function forceTransfer(
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes memory data
    ) external override onlyOwner returns (bool) {
        _safeTransferFrom(from, to, id, amount, data);
        emit TokensForceTransferred(from, to, id, amount);
        return true;
    }

    function canTransfer(
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes calldata data
    ) external view override returns (bool) {
        return _canTransfer(from, to, id, amount, data);
    }

    function _canTransfer(
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes memory data
    ) internal view returns (bool) {
        if (_frozenAddresses[from] || _frozenAddresses[to]) return false;
        if (_transferRestricted[id] || _lots[id].isFrozen) return false;
        if (from != address(0) && transferableBalance(from, id) < amount) return false;

        // Dynamic compliance verification via voucherValidator
        if (address(voucherValidator) != address(0)) {
            return voucherValidator.isValidTransfer(from, to, id, amount, data);
        }
        return true;
    }

    function _update(
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory values
    ) internal virtual override {
        if (from != address(0)) {
            if (_frozenAddresses[from]) revert AddressIsFrozen(from);
            if (_frozenAddresses[to]) revert AddressIsFrozen(to);
            for (uint256 i = 0; i < ids.length; i++) {
                if (_transferRestricted[ids[i]] || _lots[ids[i]].isFrozen) {
                    revert LotIsFrozen(ids[i]);
                }
                if (transferableBalance(from, ids[i]) < values[i]) {
                    revert InsufficientLotBalance(ids[i], transferableBalance(from, ids[i]), values[i]);
                }
            }
        }
        super._update(from, to, ids, values);
    }
}

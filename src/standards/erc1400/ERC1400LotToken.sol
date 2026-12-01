// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../../common/LotTokenBase.sol";
import "../../interfaces/IERC1400Lot.sol";
import "./ERC1400TokensValidator.sol";

/**
 * @title ERC1400LotToken
 * @notice ERC-1400 style partitioned security token implementation for palm oil lot lifecycle.
 *         Partitions map directly to lot IDs (bytes32(lotId)).
 *         Enforces transfer restrictions via an ERC1400TokensValidator hook.
 *         Transfers to unverified holders revert.
 */
contract ERC1400LotToken is LotTokenBase, IERC1400Lot {
    ERC1400TokensValidator public validator;

    mapping(bytes32 => mapping(address => uint256)) internal _balancesByPartition;
    mapping(bytes32 => uint256) internal _totalSupplyByPartition;
    mapping(address => bytes32[]) internal _partitionsOf;
    bytes32[] internal _totalPartitions;
    mapping(bytes32 => bool) internal _partitionExists;

    constructor(
        address _validator,
        address _trustedClaimIssuer
    ) LotTokenBase("ERC1400LotToken", "1", _trustedClaimIssuer) {
        validator = ERC1400TokensValidator(_validator);
    }

    function standardName() external pure override returns (string memory) {
        return "ERC-1400 Partitioned";
    }

    function setValidator(address _validator) external onlyOwner {
        validator = ERC1400TokensValidator(_validator);
    }

    function mintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) external override onlyAgent returns (uint256 lotId) {
        // Enforce verified recipient at mint where applicable
        if (address(validator) != address(0) && !validator.canValidate(bytes32(0), address(0), to, mass, "")) {
            revert TransferNotAllowed(address(0), to, 0);
        }
        lotId = _baseMintLot(to, mass, originHash);
        bytes32 partition = bytes32(lotId);
        _issueByPartition(partition, to, mass, "");
    }

    function split(
        uint256 lotId,
        uint256[] calldata masses
    ) external override returns (uint256[] memory newLotIds) {
        if (address(validator) != address(0) && !validator.canValidate(bytes32(0), msg.sender, msg.sender, 0, "")) {
            revert TransferNotAllowed(msg.sender, msg.sender, lotId);
        }
        bytes32 parentPartition = bytes32(lotId);
        uint256 lotMass = _lots[lotId].mass;
        if (_balancesByPartition[parentPartition][msg.sender] < lotMass) {
            revert InsufficientLotBalance(lotId, _balancesByPartition[parentPartition][msg.sender], lotMass);
        }
        newLotIds = _baseSplit(lotId, masses);
        _redeemByPartition(parentPartition, msg.sender, lotMass, "");

        for (uint256 i = 0; i < newLotIds.length; i++) {
            bytes32 childPartition = bytes32(newLotIds[i]);
            _issueByPartition(childPartition, msg.sender, masses[i], "");
        }
    }

    function merge(
        uint256[] calldata lotIds
    ) external override returns (uint256 newLotId) {
        if (address(validator) != address(0) && !validator.canValidate(bytes32(0), msg.sender, msg.sender, 0, "")) {
            revert TransferNotAllowed(msg.sender, msg.sender, 0);
        }
        if (lotIds.length < 2) revert InvalidMass();
        for (uint256 i = 0; i < lotIds.length; i++) {
            uint256 id = lotIds[i];
            bytes32 part = bytes32(id);
            uint256 m = _lots[id].mass;
            if (_balancesByPartition[part][msg.sender] < m) {
                revert InsufficientLotBalance(id, _balancesByPartition[part][msg.sender], m);
            }
            _redeemByPartition(part, msg.sender, m, "");
        }
        uint256 totalMass;
        bytes32 blendedOrigin;
        (newLotId, totalMass, blendedOrigin) = _baseMerge(lotIds);
        bytes32 blendedPartition = bytes32(newLotId);
        _issueByPartition(blendedPartition, msg.sender, totalMass, "");
    }

    function retire(uint256 lotId, uint256 amount) external override {
        if (address(validator) != address(0) && !validator.canValidate(bytes32(0), msg.sender, msg.sender, 0, "")) {
            revert TransferNotAllowed(msg.sender, msg.sender, lotId);
        }
        bytes32 partition = bytes32(lotId);
        if (_balancesByPartition[partition][msg.sender] < amount) {
            revert InsufficientLotBalance(lotId, _balancesByPartition[partition][msg.sender], amount);
        }
        _baseRetire(lotId, amount);
        _redeemByPartition(partition, msg.sender, amount, "");
    }

    function transferLot(address to, uint256 lotId, uint256 amount) external override {
        _checkClaimGate(lotId);
        bytes32 partition = bytes32(lotId);
        _executeTransferByPartition(partition, to, amount, "");
    }

    function balanceOfByPartition(bytes32 partition, address tokenHolder) external view override returns (uint256) {
        return _balancesByPartition[partition][tokenHolder];
    }

    function lotBalanceOf(address account, uint256 lotId) external view override returns (uint256) {
        return _balancesByPartition[bytes32(lotId)][account];
    }

    function partitionsOf(address tokenHolder) external view override returns (bytes32[] memory) {
        return _partitionsOf[tokenHolder];
    }

    function totalPartitions() external view override returns (bytes32[] memory) {
        return _totalPartitions;
    }

    function canTransferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes calldata data
    ) external view override returns (bytes1 statusCode, bytes32 reason, bytes32 targetPartition) {
        return _canTransferByPartition(partition, to, value, data);
    }

    function _canTransferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes memory data
    ) internal view returns (bytes1 statusCode, bytes32 reason, bytes32 targetPartition) {
        uint256 lotId = uint256(partition);
        targetPartition = partition;

        if (_lots[lotId].createdAt == 0) {
            return (0x50, "Lot not found", partition);
        }
        if (_lots[lotId].isFrozen) {
            return (0x54, "Lot frozen", partition);
        }
        if (_balancesByPartition[partition][msg.sender] < value) {
            return (0x52, "Insufficient balance", partition);
        }
        if (address(validator) != address(0) && !validator.canValidate(partition, msg.sender, to, value, data)) {
            return (0x50, "Unverified recipient", partition);
        }
        return (0x51, "Transfer allowed", partition);
    }

    function transferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes calldata data
    ) external override returns (bytes32) {
        uint256 lotId = uint256(partition);
        _checkClaimGate(lotId);
        return _executeTransferByPartition(partition, to, value, data);
    }

    function _executeTransferByPartition(
        bytes32 partition,
        address to,
        uint256 value,
        bytes memory data
    ) internal returns (bytes32) {
        (bytes1 statusCode, , ) = _canTransferByPartition(partition, to, value, data);
        if (statusCode != 0x51) {
            uint256 lotId = uint256(partition);
            if (_lots[lotId].isFrozen) revert LotIsFrozen(lotId);
            revert TransferNotAllowed(msg.sender, to, lotId);
        }

        if (_balancesByPartition[partition][to] == 0) {
            _partitionsOf[to].push(partition);
        }

        _balancesByPartition[partition][msg.sender] -= value;
        _balancesByPartition[partition][to] += value;

        emit TransferByPartition(partition, msg.sender, msg.sender, to, value, data, "");
        return partition;
    }

    function issueByPartition(
        bytes32 /* partition */,
        address /* tokenHolder */,
        uint256 /* value */,
        bytes calldata /* data */
    ) external pure override {
        revert Unauthorized(); // Native issueByPartition disabled to preserve lot mass integrity; use mintLot
    }

    function redeemByPartition(
        bytes32 partition,
        uint256 value,
        bytes calldata data
    ) external override {
        uint256 lotId = uint256(partition);
        if (address(validator) != address(0) && !validator.canValidate(bytes32(0), msg.sender, msg.sender, 0, "")) {
            revert TransferNotAllowed(msg.sender, msg.sender, lotId);
        }
        if (_balancesByPartition[partition][msg.sender] < value) {
            revert InsufficientLotBalance(lotId, _balancesByPartition[partition][msg.sender], value);
        }
        _baseRetire(lotId, value);
        _redeemByPartition(partition, msg.sender, value, data);
    }

    function _issueByPartition(
        bytes32 partition,
        address tokenHolder,
        uint256 value,
        bytes memory data
    ) internal {
        if (!_partitionExists[partition]) {
            _partitionExists[partition] = true;
            _totalPartitions.push(partition);
            _partitionsOf[tokenHolder].push(partition);
        }
        _balancesByPartition[partition][tokenHolder] += value;
        _totalSupplyByPartition[partition] += value;
        emit IssuedByPartition(partition, tokenHolder, value, data);
    }

    function _redeemByPartition(
        bytes32 partition,
        address tokenHolder,
        uint256 value,
        bytes memory data
    ) internal {
        _balancesByPartition[partition][tokenHolder] -= value;
        _totalSupplyByPartition[partition] -= value;
        emit RedeemedByPartition(partition, tokenHolder, value, data);
    }
}

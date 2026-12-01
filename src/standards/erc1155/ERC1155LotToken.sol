// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "../../common/LotTokenBase.sol";

/**
 * @title ERC1155LotToken
 * @notice Baseline ERC-1155 multi-token implementation of palm oil lot lifecycle.
 *         Represents permissionless commodity lots where each token ID is a lot.
 *         Transfers to unverified holders succeed by design as a benchmark baseline.
 */
contract ERC1155LotToken is LotTokenBase, ERC1155 {
    constructor(
        string memory uri_,
        address _trustedClaimIssuer
    )
        LotTokenBase("ERC1155LotToken", "1", _trustedClaimIssuer)
        ERC1155(uri_)
    {}

    function standardName() external pure override returns (string memory) {
        return "ERC-1155 Baseline";
    }

    function mintLot(
        address to,
        uint256 mass,
        bytes32 originHash
    ) external override onlyAgent returns (uint256 lotId) {
        lotId = _baseMintLot(to, mass, originHash);
        _mint(to, lotId, mass, "");
    }

    function split(
        uint256 lotId,
        uint256[] calldata masses
    ) external override returns (uint256[] memory newLotIds) {
        uint256 lotMass = _lots[lotId].mass;
        if (balanceOf(msg.sender, lotId) < lotMass) {
            revert InsufficientLotBalance(lotId, balanceOf(msg.sender, lotId), lotMass);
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
            if (balanceOf(msg.sender, id) < m) {
                revert InsufficientLotBalance(id, balanceOf(msg.sender, id), m);
            }
            _burn(msg.sender, id, m);
        }
        uint256 totalMass;
        bytes32 blendedOrigin;
        (newLotId, totalMass, blendedOrigin) = _baseMerge(lotIds);
        _mint(msg.sender, newLotId, totalMass, "");
    }

    function retire(uint256 lotId, uint256 amount) external override {
        if (balanceOf(msg.sender, lotId) < amount) {
            revert InsufficientLotBalance(lotId, balanceOf(msg.sender, lotId), amount);
        }
        _baseRetire(lotId, amount);
        _burn(msg.sender, lotId, amount);
    }

    function transferLot(address to, uint256 lotId, uint256 amount) external override {
        if (isLotFrozen(lotId)) revert LotIsFrozen(lotId);
        _checkClaimGate(lotId);
        safeTransferFrom(msg.sender, to, lotId, amount, "");
    }

    function lotBalanceOf(address account, uint256 lotId) external view override returns (uint256) {
        return balanceOf(account, lotId);
    }

    function _update(
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory values
    ) internal virtual override {
        // Enforce frozen lot immovability across all transfer paths
        if (from != address(0)) {
            for (uint256 i = 0; i < ids.length; i++) {
                if (_lots[ids[i]].isFrozen) {
                    revert LotIsFrozen(ids[i]);
                }
            }
        }
        super._update(from, to, ids, values);
    }
}

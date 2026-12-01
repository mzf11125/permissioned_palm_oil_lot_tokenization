// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "src/interfaces/ILotToken.sol";
import "src/interfaces/IERC1400Lot.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title LotTokenHandler
 * @notice Fuzz/Invariant test handler exercising state transitions across palm oil lots.
 *         Maintains ghost variables for minted/retired mass and validates immovability.
 */
contract LotTokenHandler is Test {
    ILotToken public token;
    address public admin;
    address public alice; // Verified grower/mill
    address public bob;   // Verified refiner
    address public charlie; // Unverified third party

    bool public enforcesVerification;

    uint256[] public activeLotIds;
    mapping(uint256 => bool) public isActiveLot;

    uint256 public ghost_totalMinted;
    uint256 public ghost_totalRetired;

    constructor(
        address _token,
        address _admin,
        address _alice,
        address _bob,
        address _charlie,
        bool _enforcesVerification
    ) {
        token = ILotToken(_token);
        admin = _admin;
        alice = _alice;
        bob = _bob;
        charlie = _charlie;
        enforcesVerification = _enforcesVerification;
    }

    function activeLotCount() external view returns (uint256) {
        return activeLotIds.length;
    }

    function sumActiveLotMasses() external view returns (uint256 total) {
        for (uint256 i = 0; i < activeLotIds.length; i++) {
            total += token.getLot(activeLotIds[i]).mass;
        }
    }

    function getCharlieBalanceTotal() external view returns (uint256 total) {
        for (uint256 i = 0; i < activeLotIds.length; i++) {
            total += token.lotBalanceOf(charlie, activeLotIds[i]);
        }
    }

    function mint(uint256 massSeed) external {
        uint256 mass = bound(massSeed, 100, 100_000);
        bytes32 origin = keccak256(abi.encodePacked("ORIGIN_", ghost_totalMinted));

        vm.prank(admin);
        uint256 lotId = token.mintLot(alice, mass, origin);

        activeLotIds.push(lotId);
        isActiveLot[lotId] = true;
        ghost_totalMinted += mass;
    }

    function split(uint256 lotIndexSeed, uint256 ratioSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 index = lotIndexSeed % activeLotIds.length;
        uint256 lotId = activeLotIds[index];

        ILotToken.LotMetadata memory meta = token.getLot(lotId);
        if (meta.isFrozen) {
            // Immovable property check: split on frozen lot must revert
            uint256[] memory dummy = new uint256[](2);
            dummy[0] = meta.mass / 2;
            dummy[1] = meta.mass - dummy[0];
            vm.prank(alice);
            try token.split(lotId, dummy) {
                revert("Frozen lot split unexpectedly succeeded");
            } catch {}
            return;
        }

        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal != meta.mass || meta.mass < 2) return;

        uint256 m1 = bound(ratioSeed, 1, meta.mass - 1);
        uint256 m2 = meta.mass - m1;
        uint256[] memory masses = new uint256[](2);
        masses[0] = m1;
        masses[1] = m2;

        vm.prank(alice);
        uint256[] memory newLots = token.split(lotId, masses);

        // Remove parent lot, add child lots
        _removeLotAtIndex(index);
        for (uint256 i = 0; i < newLots.length; i++) {
            activeLotIds.push(newLots[i]);
            isActiveLot[newLots[i]] = true;
        }
    }

    function merge(uint256 idx1Seed, uint256 idx2Seed) external {
        if (activeLotIds.length < 2) return;
        uint256 i1 = idx1Seed % activeLotIds.length;
        uint256 i2 = idx2Seed % activeLotIds.length;
        if (i1 == i2) return;

        uint256 lot1 = activeLotIds[i1];
        uint256 lot2 = activeLotIds[i2];

        bool isF1 = token.isLotFrozen(lot1);
        bool isF2 = token.isLotFrozen(lot2);

        uint256[] memory toMerge = new uint256[](2);
        toMerge[0] = lot1;
        toMerge[1] = lot2;

        if (isF1 || isF2) {
            // Immovable property check: merge involving frozen lot must revert
            vm.prank(alice);
            try token.merge(toMerge) {
                revert("Frozen lot merge unexpectedly succeeded");
            } catch {}
            return;
        }

        if (token.lotBalanceOf(alice, lot1) != token.getLot(lot1).mass ||
            token.lotBalanceOf(alice, lot2) != token.getLot(lot2).mass) {
            return;
        }

        vm.prank(alice);
        uint256 newLotId = token.merge(toMerge);

        // Remove both lots (higher index first to prevent index shift)
        if (i1 > i2) {
            _removeLotAtIndex(i1);
            _removeLotAtIndex(i2);
        } else {
            _removeLotAtIndex(i2);
            _removeLotAtIndex(i1);
        }

        activeLotIds.push(newLotId);
        isActiveLot[newLotId] = true;
    }

    function retire(uint256 lotIndexSeed, uint256 amountSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 index = lotIndexSeed % activeLotIds.length;
        uint256 lotId = activeLotIds[index];

        ILotToken.LotMetadata memory meta = token.getLot(lotId);
        if (meta.isFrozen) {
            // Immovable property check: retire on frozen lot must revert
            vm.prank(alice);
            try token.retire(lotId, 1) {
                revert("Frozen lot retire unexpectedly succeeded");
            } catch {}
            return;
        }

        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal == 0) return;

        uint256 amount = bound(amountSeed, 1, bal);

        vm.prank(alice);
        token.retire(lotId, amount);
        ghost_totalRetired += amount;

        if (token.getLot(lotId).mass == 0) {
            _removeLotAtIndex(index);
        }
    }

    function freezeLot(uint256 lotIndexSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 lotId = activeLotIds[lotIndexSeed % activeLotIds.length];
        token.freeze(lotId);
    }

    function unfreezeLot(uint256 lotIndexSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 lotId = activeLotIds[lotIndexSeed % activeLotIds.length];
        token.unfreeze(lotId);
    }

    function transferVerified(uint256 lotIndexSeed, uint256 amountSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 lotId = activeLotIds[lotIndexSeed % activeLotIds.length];

        if (token.isLotFrozen(lotId)) {
            // Immovable property check: transfer on frozen lot must revert
            vm.prank(alice);
            try token.transferLot(bob, lotId, 1) {
                revert("Frozen lot transfer unexpectedly succeeded");
            } catch {}
            return;
        }

        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal == 0) return;

        uint256 amount = bound(amountSeed, 1, bal);
        vm.prank(alice);
        token.transferLot(bob, lotId, amount);

        // Bob transfers back to Alice to maintain liquidity in pool
        vm.prank(bob);
        token.transferLot(alice, lotId, amount);
    }

    function transferUnverified(uint256 lotIndexSeed, uint256 amountSeed) external {
        if (activeLotIds.length == 0) return;
        uint256 lotId = activeLotIds[lotIndexSeed % activeLotIds.length];

        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal == 0) return;

        uint256 amount = bound(amountSeed, 1, bal);

        if (enforcesVerification) {
            // Standards enforcing identity MUST revert when transferring to unverified charlie
            vm.prank(alice);
            try token.transferLot(charlie, lotId, amount) {
                revert("Unverified transfer unexpectedly succeeded");
            } catch {}
        } else {
            // Baseline ERC-1155 allows transfer to unverified holder
            if (!token.isLotFrozen(lotId)) {
                vm.prank(alice);
                token.transferLot(charlie, lotId, amount);
            }
        }
    }

    function verifyHolderBalancesSumToLotMass() external view returns (bool) {
        for (uint256 i = 0; i < activeLotIds.length; i++) {
            uint256 lotId = activeLotIds[i];
            uint256 lotMass = token.getLot(lotId).mass;
            uint256 sumBalances = token.lotBalanceOf(alice, lotId) +
                token.lotBalanceOf(bob, lotId) +
                token.lotBalanceOf(charlie, lotId) +
                token.lotBalanceOf(admin, lotId);
            if (sumBalances != lotMass) {
                return false;
            }
        }
        return true;
    }

    function verifyFrozenLotsImmovable() external returns (bool) {
        for (uint256 i = 0; i < activeLotIds.length; i++) {
            uint256 lotId = activeLotIds[i];
            if (token.isLotFrozen(lotId)) {
                // Transfer on frozen lot must revert
                vm.prank(alice);
                try token.transferLot(bob, lotId, 1) {
                    return false;
                } catch {}

                // Retire on frozen lot must revert
                vm.prank(alice);
                try token.retire(lotId, 1) {
                    return false;
                } catch {}
            }
        }
        return true;
    }

    function nativeSafeTransfer(uint256 lotIndexSeed, uint256 amountSeed) external {
        if (activeLotIds.length == 0) return;
        string memory std = token.standardName();
        bytes32 stdHash = keccak256(bytes(std));
        if (
            stdHash != keccak256(bytes("ERC-1155 Baseline")) &&
            stdHash != keccak256(bytes("ERC-7518 (7518 style, simplified)"))
        ) {
            return;
        }

        uint256 lotId = activeLotIds[lotIndexSeed % activeLotIds.length];
        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal == 0) return;
        uint256 amount = bound(amountSeed, 1, bal);
        bool frozen = token.isLotFrozen(lotId);

        vm.prank(alice);
        try IERC1155(address(token)).safeTransferFrom(alice, bob, lotId, amount, "") {
            if (frozen) revert("safeTransferFrom on frozen lot should have reverted");
            // Transfer back to keep balance on alice
            vm.prank(bob);
            IERC1155(address(token)).safeTransferFrom(bob, alice, lotId, amount, "");
        } catch {
            if (!frozen && !enforcesVerification) {
                revert("safeTransferFrom unexpectedly reverted");
            }
        }
    }

    function nativeERC20Transfer(uint256 amountSeed) external {
        string memory std = token.standardName();
        if (keccak256(bytes(std)) != keccak256(bytes("ERC-3643 (3643 style, simplified)"))) {
            return;
        }
        uint256 amount = bound(amountSeed, 1, 100);
        vm.prank(alice);
        try IERC20(address(token)).transfer(bob, amount) {
            revert("ERC-20 transfer on ERC-3643 must revert to prevent desync");
        } catch {}
    }

    function nativeERC1400PartitionOps(uint256 lotIndexSeed, uint256 amountSeed) external {
        string memory std = token.standardName();
        if (keccak256(bytes(std)) != keccak256(bytes("ERC-1400 Partitioned"))) {
            return;
        }
        if (activeLotIds.length == 0) return;
        uint256 index = lotIndexSeed % activeLotIds.length;
        uint256 lotId = activeLotIds[index];

        // 1. issueByPartition must always revert
        vm.prank(admin);
        try IERC1400Lot(address(token)).issueByPartition(bytes32(lotId), alice, 100, "") {
            revert("issueByPartition must revert to prevent unauthorized minting");
        } catch {}

        // 2. redeemByPartition
        uint256 bal = token.lotBalanceOf(alice, lotId);
        if (bal == 0) return;
        uint256 amount = bound(amountSeed, 1, bal);
        bool frozen = token.isLotFrozen(lotId);

        vm.prank(alice);
        try IERC1400Lot(address(token)).redeemByPartition(bytes32(lotId), amount, "") {
            if (frozen) revert("redeemByPartition on frozen lot should have reverted");
            ghost_totalRetired += amount;
            if (token.getLot(lotId).mass == 0) {
                _removeLotAtIndex(index);
            }
        } catch {
            if (!frozen) revert("redeemByPartition unexpectedly reverted");
        }
    }

    function _removeLotAtIndex(uint256 index) internal {
        uint256 id = activeLotIds[index];
        isActiveLot[id] = false;
        activeLotIds[index] = activeLotIds[activeLotIds.length - 1];
        activeLotIds.pop();
    }
}

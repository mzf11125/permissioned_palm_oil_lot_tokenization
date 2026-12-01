// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "src/interfaces/ILotToken.sol";
import "src/standards/erc1155/ERC1155LotToken.sol";
import "src/standards/erc1400/ERC1400LotToken.sol";
import "src/standards/erc1400/ERC1400TokensValidator.sol";
import "src/standards/erc3643/ERC3643LotToken.sol";
import "src/standards/erc3643/IdentityRegistry.sol";
import "src/standards/erc3643/Compliance.sol";
import "src/standards/erc3643/OnchainID.sol";
import "src/standards/erc7518/ERC7518LotToken.sol";
import "src/standards/erc7518/ComplianceVoucherValidator.sol";

/**
 * @title BaseLotTest
 * @notice Shared test fixture establishing standardized identities, EIP-712 claim signing,
 *         and uniform test inputs across all four palm oil lot token back ends.
 */
abstract contract BaseLotTest is Test {
    uint256 internal issuerPrivateKey = 0xA11CE;
    address internal claimIssuer;

    address internal admin = address(0xAD);
    address internal alice = address(0xA1); // Verified mill / grower
    address internal bob = address(0xB0);   // Verified refiner
    address internal charlie = address(0xC3); // Unverified third party

    bytes32 internal constant ORIGIN_A = keccak256("LAT_0.5123_LON_101.4422_PLANTATION_RIAU_PLOT_42");
    bytes32 internal constant ORIGIN_B = keccak256("LAT_0.5891_LON_101.5129_PLANTATION_RIAU_PLOT_99");

    bytes32 internal constant EUDR_CLAIM_TYPE = keccak256("EUDR_DEFORESTATION_FREE_2020");
    bytes32 internal constant RSPO_CLAIM_TYPE = keccak256("RSPO_IDENTITY_PRESERVED");

    function setUpActors() internal {
        claimIssuer = vm.addr(issuerPrivateKey);
        vm.label(admin, "Admin");
        vm.label(alice, "Alice_VerifiedMill");
        vm.label(bob, "Bob_VerifiedRefiner");
        vm.label(charlie, "Charlie_Unverified");
        vm.label(claimIssuer, "ClaimIssuer");
    }

    function _computeDigest(address tokenContract, bytes32 structHash) internal view returns (bytes32) {
        string memory tokenName = ILotToken(tokenContract).standardName();
        string memory eip712Name = "ERC7518LotToken";
        bytes32 nameHash = keccak256(bytes(tokenName));
        if (nameHash == keccak256(bytes("ERC-1155 Baseline"))) {
            eip712Name = "ERC1155LotToken";
        } else if (nameHash == keccak256(bytes("ERC-1400 Partitioned"))) {
            eip712Name = "ERC1400LotToken";
        } else if (nameHash == keccak256(bytes("ERC-3643 (3643 style, simplified)")) || nameHash == keccak256(bytes("ERC-3643 T-REX"))) {
            eip712Name = "ERC3643LotToken";
        } else if (nameHash == keccak256(bytes("ERC-7518 (7518 style, simplified)")) || nameHash == keccak256(bytes("ERC-7518 Dynamic Compliant"))) {
            eip712Name = "ERC7518LotToken";
        }

        bytes32 domainSeparator = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes(eip712Name)),
                keccak256(bytes("1")),
                block.chainid,
                tokenContract
            )
        );

        return keccak256(abi.encodePacked("\x19\x01", domainSeparator, structHash));
    }

    function signClaim(
        address tokenContract,
        uint256 lotId,
        bytes32 claimType,
        uint256 value,
        uint256 validUntil,
        uint256 nonce
    ) internal view returns (ILotToken.ComplianceClaim memory claim, bytes memory signature) {
        claim = ILotToken.ComplianceClaim({
            lotId: lotId,
            claimType: claimType,
            value: value,
            validUntil: validUntil,
            nonce: nonce
        });

        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)"),
                lotId,
                claimType,
                value,
                validUntil,
                nonce
            )
        );

        bytes32 digest = _computeDigest(tokenContract, structHash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerPrivateKey, digest);
        signature = abi.encodePacked(r, s, v);
    }
}

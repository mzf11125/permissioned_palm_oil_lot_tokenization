// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

/**
 * @title ComplianceVoucherValidator
 * @notice Validates off-chain signed transfer vouchers for ERC-7518 dynamic compliance.
 *         Implements EIP-712 typed vouchers with token binding, nonces, and replay protection.
 *         Also supports a pre-verified registry of supply chain actors.
 */
contract ComplianceVoucherValidator is EIP712 {
    address public owner;
    address public complianceSigner;
    mapping(address => bool) public isVerified;
    mapping(bytes32 => bool) public usedVouchers;

    bytes32 public constant VOUCHER_TYPEHASH = keccak256(
        "TransferVoucher(address token,address from,address to,uint256 id,uint256 amount,uint256 validUntil,uint256 nonce)"
    );

    event VerificationSet(address indexed account, bool status);
    event ComplianceSignerUpdated(address indexed newSigner);
    event VoucherConsumed(bytes32 indexed voucherHash, address indexed from, address indexed to, uint256 id);

    error Unauthorized();
    error VoucherAlreadyUsed(bytes32 voucherHash);
    error VoucherExpired(uint256 validUntil, uint256 currentTimestamp);
    error InvalidVoucherSignature();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor(address _complianceSigner) EIP712("ERC7518ComplianceValidator", "1") {
        owner = msg.sender;
        complianceSigner = _complianceSigner;
    }

    function setVerification(address account, bool status) external onlyOwner {
        isVerified[account] = status;
        emit VerificationSet(account, status);
    }

    function setComplianceSigner(address _signer) external onlyOwner {
        complianceSigner = _signer;
        emit ComplianceSignerUpdated(_signer);
    }

    function computeVoucherHash(
        address token,
        address from,
        address to,
        uint256 id,
        uint256 amount,
        uint256 validUntil,
        uint256 nonce
    ) public view returns (bytes32) {
        bytes32 structHash = keccak256(
            abi.encode(VOUCHER_TYPEHASH, token, from, to, id, amount, validUntil, nonce)
        );
        return _hashTypedDataV4(structHash);
    }

    function verifyVoucher(
        address token,
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes calldata voucherData
    ) public view returns (bool, bytes32) {
        if (voucherData.length < 65) return (false, bytes32(0));

        if (voucherData.length == 65) {
            bytes32 legacyDigest = keccak256(
                abi.encodePacked(
                    "\x19Ethereum Signed Message:\n32",
                    keccak256(abi.encode(address(this), token, from, to, id, amount, block.chainid))
                )
            );
            address legacyRecovered = ECDSA.recover(legacyDigest, voucherData);
            if (legacyRecovered == complianceSigner && legacyRecovered != address(0) && !usedVouchers[legacyDigest]) {
                return (true, legacyDigest);
            }
            return (false, bytes32(0));
        }

        (uint256 validUntil, uint256 nonce, bytes memory signature) = abi.decode(
            voucherData,
            (uint256, uint256, bytes)
        );

        if (block.timestamp > validUntil) return (false, bytes32(0));

        bytes32 digest = computeVoucherHash(token, from, to, id, amount, validUntil, nonce);
        if (usedVouchers[digest]) return (false, bytes32(0));

        address recovered = ECDSA.recover(digest, signature);
        if (recovered == complianceSigner && recovered != address(0)) {
            return (true, digest);
        }
        return (false, bytes32(0));
    }

    function isValidTransfer(
        address token,
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes calldata voucherData
    ) external view returns (bool) {
        if (isVerified[to]) return true;
        (bool valid, ) = verifyVoucher(token, from, to, id, amount, voucherData);
        return valid;
    }

    function consumeVoucher(
        address token,
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes calldata voucherData
    ) external returns (bool) {
        if (isVerified[to]) return true;

        (bool valid, bytes32 voucherHash) = verifyVoucher(token, from, to, id, amount, voucherData);
        if (!valid) return false;

        usedVouchers[voucherHash] = true;
        emit VoucherConsumed(voucherHash, from, to, id);
        return true;
    }
}

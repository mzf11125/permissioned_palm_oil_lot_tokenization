// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/**
 * @title ComplianceVoucherValidator
 * @notice Validates off-chain signed transfer vouchers for ERC-7518 dynamic compliance.
 *         Also supports a pre-verified registry of supply chain actors.
 */
contract ComplianceVoucherValidator {
    address public owner;
    address public complianceSigner;
    mapping(address => bool) public isVerified;
    mapping(bytes32 => bool) public usedVouchers;

    event VerificationSet(address indexed account, bool status);
    event ComplianceSignerUpdated(address indexed newSigner);

    error Unauthorized();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    constructor(address _complianceSigner) {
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

    /**
     * @notice Verifies whether a transfer is allowed via pre-verification or signed voucher.
     */
    function isValidTransfer(
        address from,
        address to,
        uint256 id,
        uint256 amount,
        bytes calldata voucherData
    ) external view returns (bool) {
        // If recipient is pre-verified in the registry, allow
        if (isVerified[to]) {
            return true;
        }

        // Otherwise verify voucher payload if present
        if (voucherData.length >= 65) {
            bytes32 digest = keccak256(
                abi.encodePacked(
                    "\x19Ethereum Signed Message:\n32",
                    keccak256(abi.encode(from, to, id, amount, block.chainid))
                )
            );
            address recovered = ECDSA.recover(digest, voucherData);
            return (recovered == complianceSigner && recovered != address(0));
        }

        return false;
    }
}

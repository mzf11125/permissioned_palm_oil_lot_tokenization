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

/// Eval-A fixture: deploys all four back ends with the same actors as the harness.
abstract contract EvalFixture is Test {
    uint256 internal issuerKey = 0xA11CE;
    address internal issuer;
    address internal admin = address(0xAD);
    address internal alice = address(0xA1);
    address internal bob = address(0xB0);
    address internal mallory = address(0xBAD); // unverified, malicious

    ILotToken[4] internal toks; // 0=1155 1=1400 2=3643 3=7518
    string[4] internal names = ["ERC1155", "ERC1400", "ERC3643", "ERC7518"];
    ERC1400TokensValidator internal v1400;
    IdentityRegistry internal reg3643;
    Compliance internal comp3643;
    ComplianceVoucherValidator internal v7518;

    bytes32 internal constant ORIGIN = keccak256("origin");
    bytes32 internal constant CT = keccak256("EUDR");

    function _deploy() internal {
        issuer = vm.addr(issuerKey);
        vm.startPrank(admin);
        toks[0] = new ERC1155LotToken("u", issuer);
        v1400 = new ERC1400TokensValidator();
        v1400.setVerification(alice, true);
        v1400.setVerification(bob, true);
        toks[1] = new ERC1400LotToken(address(v1400), issuer);
        reg3643 = new IdentityRegistry();
        comp3643 = new Compliance();
        reg3643.registerIdentity(alice, new OnchainID(), 360);
        reg3643.registerIdentity(bob, new OnchainID(), 360);
        ERC3643LotToken t3 = new ERC3643LotToken("n", "s", address(reg3643), address(comp3643), issuer);
        comp3643.bindToken(address(t3));
        toks[2] = t3;
        v7518 = new ComplianceVoucherValidator(issuer);
        v7518.setVerification(alice, true);
        v7518.setVerification(bob, true);
        toks[3] = new ERC7518LotToken("u", address(v7518), issuer);
        vm.stopPrank();
    }

    function _mint(uint256 i, address to, uint256 mass) internal returns (uint256 id) {
        vm.prank(admin);
        id = toks[i].mintLot(to, mass, ORIGIN);
    }

    function _sign(address token, uint256 key, ILotToken.ComplianceClaim memory c) internal view returns (bytes memory) {
        (, string memory n, string memory ver, uint256 cid, address vc,,) = EIP712(token).eip712Domain();
        bytes32 ds = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes(n)), keccak256(bytes(ver)), cid, vc));
        bytes32 sh = keccak256(abi.encode(
            keccak256("ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)"),
            c.lotId, c.claimType, c.value, c.validUntil, c.nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, keccak256(abi.encodePacked("\x19\x01", ds, sh)));
        return abi.encodePacked(r, s, v);
    }
}

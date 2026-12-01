// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../BaseLotTest.sol";

contract DeploymentGasTest is BaseLotTest {
    event DeploymentGas(string contractType, uint256 gasUsed);
    event FullStackDeploymentGas(string standard, uint256 gasUsed);
    event OnboardingGas(string standard, uint256 gasUsed);

    function setUp() public {
        setUpActors();
    }

    function test_Deploy_ERC1155() public {
        uint256 g0 = gasleft();
        new ERC1155LotToken("https://ipfs.io/ipfs/{id}.json", claimIssuer);
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ERC1155LotToken", gUsed);
    }

    function test_Deploy_ERC1400Validator() public {
        uint256 g0 = gasleft();
        new ERC1400TokensValidator();
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ERC1400TokensValidator", gUsed);
    }

    function test_Deploy_ERC1400() public {
        ERC1400TokensValidator val = new ERC1400TokensValidator();
        uint256 g0 = gasleft();
        new ERC1400LotToken(address(val), claimIssuer);
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ERC1400LotToken", gUsed);
    }

    function test_Deploy_IdentityRegistry() public {
        uint256 g0 = gasleft();
        new IdentityRegistry();
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("IdentityRegistry", gUsed);
    }

    function test_Deploy_Compliance() public {
        uint256 g0 = gasleft();
        new Compliance();
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("Compliance", gUsed);
    }

    function test_Deploy_OnchainID() public {
        uint256 g0 = gasleft();
        new OnchainID();
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("OnchainID", gUsed);
    }

    function test_Deploy_ERC3643() public {
        IdentityRegistry idReg = new IdentityRegistry();
        Compliance comp = new Compliance();
        uint256 g0 = gasleft();
        new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            address(idReg),
            address(comp),
            claimIssuer
        );
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ERC3643LotToken", gUsed);
    }

    function test_Deploy_ComplianceVoucherValidator() public {
        uint256 g0 = gasleft();
        new ComplianceVoucherValidator(claimIssuer);
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ComplianceVoucherValidator", gUsed);
    }

    function test_Deploy_ERC7518() public {
        ComplianceVoucherValidator val = new ComplianceVoucherValidator(claimIssuer);
        uint256 g0 = gasleft();
        new ERC7518LotToken(
            "https://ipfs.io/ipfs/{id}.json",
            address(val),
            claimIssuer
        );
        uint256 gUsed = g0 - gasleft();
        emit DeploymentGas("ERC7518LotToken", gUsed);
    }

    // --- Full Stack Deployment Benchmarks ---
    function test_FullStackDeployment_ERC1155() public {
        vm.startPrank(admin);
        uint256 g0 = gasleft();
        new ERC1155LotToken("https://ipfs.io/ipfs/{id}.json", claimIssuer);
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit FullStackDeploymentGas("ERC1155", gUsed);
    }

    function test_FullStackDeployment_ERC1400() public {
        vm.startPrank(admin);
        uint256 g0 = gasleft();
        ERC1400TokensValidator val = new ERC1400TokensValidator();
        new ERC1400LotToken(address(val), claimIssuer);
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit FullStackDeploymentGas("ERC1400", gUsed);
    }

    function test_FullStackDeployment_ERC3643() public {
        vm.startPrank(admin);
        uint256 g0 = gasleft();
        IdentityRegistry idReg = new IdentityRegistry();
        Compliance comp = new Compliance();
        ERC3643LotToken tok = new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            address(idReg),
            address(comp),
            claimIssuer
        );
        comp.bindToken(address(tok));
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit FullStackDeploymentGas("ERC3643", gUsed);
    }

    function test_FullStackDeployment_ERC7518() public {
        vm.startPrank(admin);
        uint256 g0 = gasleft();
        ComplianceVoucherValidator val = new ComplianceVoucherValidator(claimIssuer);
        new ERC7518LotToken(
            "https://ipfs.io/ipfs/{id}.json",
            address(val),
            claimIssuer
        );
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit FullStackDeploymentGas("ERC7518", gUsed);
    }

    // --- Participant Onboarding Benchmarks ---
    function test_Onboarding_ERC1155() public {
        emit OnboardingGas("ERC1155", 0);
    }

    function test_Onboarding_ERC1400() public {
        vm.startPrank(admin);
        ERC1400TokensValidator val = new ERC1400TokensValidator();
        uint256 g0 = gasleft();
        val.setVerification(alice, true);
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit OnboardingGas("ERC1400", gUsed);
    }

    function test_Onboarding_ERC3643() public {
        vm.startPrank(admin);
        IdentityRegistry idReg = new IdentityRegistry();
        uint256 g0 = gasleft();
        OnchainID id = new OnchainID();
        idReg.registerIdentity(alice, id, 360);
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit OnboardingGas("ERC3643", gUsed);
    }

    function test_Onboarding_ERC7518() public {
        vm.startPrank(admin);
        ComplianceVoucherValidator val = new ComplianceVoucherValidator(claimIssuer);
        uint256 g0 = gasleft();
        val.setVerification(alice, true);
        uint256 gUsed = g0 - gasleft();
        vm.stopPrank();
        emit OnboardingGas("ERC7518", gUsed);
    }
}

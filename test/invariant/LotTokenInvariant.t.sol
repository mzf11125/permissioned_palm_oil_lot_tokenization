// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../BaseLotTest.sol";
import "./handlers/LotTokenHandler.sol";

contract ERC1155InvariantTest is BaseLotTest {
    ERC1155LotToken internal token;
    LotTokenHandler internal handler;

    function setUp() public {
        setUpActors();
        vm.startPrank(admin);
        token = new ERC1155LotToken("https://ipfs.io/ipfs/{id}.json", claimIssuer);

        handler = new LotTokenHandler(
            address(token),
            admin,
            alice,
            bob,
            charlie,
            false // Baseline does NOT enforce verification
        );

        token.setAgent(address(handler), true);
        vm.stopPrank();

        targetContract(address(handler));
    }

    function invariant_MassConservation() public view {
        assertEq(
            token.totalActiveMass(),
            handler.ghost_totalMinted() - handler.ghost_totalRetired(),
            "Total active mass must equal minted minus retired"
        );
        assertEq(
            token.totalActiveMass(),
            handler.sumActiveLotMasses(),
            "Total active mass must equal sum of active lot masses"
        );
    }

    function invariant_TotalRetiredAccounting() public view {
        assertEq(
            token.totalRetiredMass(),
            handler.ghost_totalRetired(),
            "Total retired mass accounting must match ghost records"
        );
    }

    function invariant_HolderBalancesSumToLotMass() public view {
        assertTrue(
            handler.verifyHolderBalancesSumToLotMass(),
            "Holder balances must sum to lot mass for every active lot"
        );
    }

    function invariant_FrozenLotImmovable() public {
        assertTrue(
            handler.verifyFrozenLotsImmovable(),
            "Frozen lots must be immovable"
        );
    }
}

contract ERC1400InvariantTest is BaseLotTest {
    ERC1400TokensValidator internal validator;
    ERC1400LotToken internal token;
    LotTokenHandler internal handler;

    function setUp() public {
        setUpActors();
        vm.startPrank(admin);
        validator = new ERC1400TokensValidator();
        validator.setVerification(alice, true);
        validator.setVerification(bob, true);
        // charlie is left unverified

        token = new ERC1400LotToken(address(validator), claimIssuer);

        handler = new LotTokenHandler(
            address(token),
            admin,
            alice,
            bob,
            charlie,
            true // Enforces verification
        );

        token.setAgent(address(handler), true);
        vm.stopPrank();

        targetContract(address(handler));
    }

    function invariant_MassConservation() public view {
        assertEq(
            token.totalActiveMass(),
            handler.ghost_totalMinted() - handler.ghost_totalRetired(),
            "Total active mass must equal minted minus retired"
        );
        assertEq(
            token.totalActiveMass(),
            handler.sumActiveLotMasses(),
            "Total active mass must equal sum of active lot masses"
        );
    }

    function invariant_NoUnverifiedHolderOwnsTokens() public view {
        assertEq(
            handler.getCharlieBalanceTotal(),
            0,
            "Unverified holder Charlie must never hold lot tokens under ERC-1400"
        );
    }

    function invariant_HolderBalancesSumToLotMass() public view {
        assertTrue(
            handler.verifyHolderBalancesSumToLotMass(),
            "Holder balances must sum to lot mass for every active lot"
        );
    }

    function invariant_FrozenLotImmovable() public {
        assertTrue(
            handler.verifyFrozenLotsImmovable(),
            "Frozen lots must be immovable"
        );
    }
}

contract ERC3643InvariantTest is BaseLotTest {
    IdentityRegistry internal idRegistry;
    Compliance internal compliance;
    ERC3643LotToken internal token;
    LotTokenHandler internal handler;

    function setUp() public {
        setUpActors();
        vm.startPrank(admin);
        idRegistry = new IdentityRegistry();
        compliance = new Compliance();

        OnchainID aliceId = new OnchainID();
        OnchainID bobId = new OnchainID();

        idRegistry.registerIdentity(alice, aliceId, 360);
        idRegistry.registerIdentity(bob, bobId, 360);
        // charlie is unverified

        token = new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            address(idRegistry),
            address(compliance),
            claimIssuer
        );
        compliance.bindToken(address(token));

        handler = new LotTokenHandler(
            address(token),
            admin,
            alice,
            bob,
            charlie,
            true // Enforces verification
        );

        token.setAgent(address(handler), true);
        vm.stopPrank();

        targetContract(address(handler));
    }

    function invariant_MassConservation() public view {
        assertEq(
            token.totalActiveMass(),
            handler.ghost_totalMinted() - handler.ghost_totalRetired(),
            "Total active mass must equal minted minus retired"
        );
        assertEq(
            token.totalActiveMass(),
            handler.sumActiveLotMasses(),
            "Total active mass must equal sum of active lot masses"
        );
        assertEq(
            token.totalSupply(),
            token.totalActiveMass(),
            "ERC-20 totalSupply must equal active lot mass"
        );
    }

    function invariant_NoUnverifiedHolderOwnsTokens() public view {
        assertEq(
            handler.getCharlieBalanceTotal(),
            0,
            "Unverified holder Charlie must never hold lot tokens under ERC-3643"
        );
        assertEq(
            token.balanceOf(charlie),
            0,
            "Unverified holder Charlie must have zero ERC-20 balance under ERC-3643"
        );
    }

    function invariant_HolderBalancesSumToLotMass() public view {
        assertTrue(
            handler.verifyHolderBalancesSumToLotMass(),
            "Holder balances must sum to lot mass for every active lot"
        );
    }

    function invariant_FrozenLotImmovable() public {
        assertTrue(
            handler.verifyFrozenLotsImmovable(),
            "Frozen lots must be immovable"
        );
    }
}

contract ERC7518InvariantTest is BaseLotTest {
    ComplianceVoucherValidator internal voucherValidator;
    ERC7518LotToken internal token;
    LotTokenHandler internal handler;

    function setUp() public {
        setUpActors();
        vm.startPrank(admin);
        voucherValidator = new ComplianceVoucherValidator(claimIssuer);
        voucherValidator.setVerification(alice, true);
        voucherValidator.setVerification(bob, true);
        // charlie is unverified

        token = new ERC7518LotToken(
            "https://ipfs.io/ipfs/{id}.json",
            address(voucherValidator),
            claimIssuer
        );

        handler = new LotTokenHandler(
            address(token),
            admin,
            alice,
            bob,
            charlie,
            true // Enforces verification
        );

        token.setAgent(address(handler), true);
        vm.stopPrank();

        targetContract(address(handler));
    }

    function invariant_MassConservation() public view {
        assertEq(
            token.totalActiveMass(),
            handler.ghost_totalMinted() - handler.ghost_totalRetired(),
            "Total active mass must equal minted minus retired"
        );
        assertEq(
            token.totalActiveMass(),
            handler.sumActiveLotMasses(),
            "Total active mass must equal sum of active lot masses"
        );
    }

    function invariant_NoUnverifiedHolderOwnsTokens() public view {
        assertEq(
            handler.getCharlieBalanceTotal(),
            0,
            "Unverified holder Charlie must never hold lot tokens under ERC-7518"
        );
    }

    function invariant_HolderBalancesSumToLotMass() public view {
        assertTrue(
            handler.verifyHolderBalancesSumToLotMass(),
            "Holder balances must sum to lot mass for every active lot"
        );
    }

    function invariant_FrozenLotImmovable() public {
        assertTrue(
            handler.verifyFrozenLotsImmovable(),
            "Frozen lots must be immovable"
        );
    }
}

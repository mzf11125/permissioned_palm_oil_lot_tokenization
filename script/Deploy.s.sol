// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/interfaces/IIdentity.sol";
import "../src/standards/erc1155/ERC1155LotToken.sol";
import "../src/standards/erc1400/ERC1400LotToken.sol";
import "../src/standards/erc1400/ERC1400TokensValidator.sol";
import "../src/standards/erc3643/Compliance.sol";
import "../src/standards/erc3643/ERC3643LotToken.sol";
import "../src/standards/erc3643/GeospatialClaimToken.sol";
import "../src/standards/erc3643/IdentityRegistry.sol";
import "../src/standards/erc3643/OnchainID.sol";
import "../src/standards/erc7518/ComplianceVoucherValidator.sol";
import "../src/standards/erc7518/ERC7518LotToken.sol";

/**
 * @title Deploy
 * @notice Deploys the full four backend system and writes deployments/<network>.json.
 *         Pass --verify to forge script on a testnet to verify through Etherscan API v2.
 *         No private key is logged. Only addresses are printed.
 * @dev Environment variables:
 *      DEPLOYER_PRIVATE_KEY      key used to deploy the four token contracts (admin),
 *      DEPLOYER_COMPLIANCE_KEY   key owning Compliance, IdentityRegistry and validators,
 *      TESTNET_ISSUER, TESTNET_AGENT, TESTNET_INVESTOR_A, TESTNET_INVESTOR_B  role addresses,
 *      DEPLOYMENT_NETWORK        label written to the JSON file,
 *      DEPLOYMENT_OUTPUT         relative path of the JSON file,
 *      COMPILER_VERSION, GIT_COMMIT  metadata written to the JSON file.
 */
contract Deploy is Script {
    string constant BASE_URI = "https://ipfs.io/ipfs/{id}.json";

    struct Actors {
        address admin;
        address compliance;
        address issuer;
        address agent;
        address investorA;
        address investorB;
    }

    struct Support {
        address identityRegistry;
        address compliance;
        address erc1400Validator;
        address voucherValidator;
        address idA;
        address idB;
        address idAgent;
    }

    struct Tokens {
        address erc1155;
        address erc1400;
        address erc3643;
        address geospatial;
        address erc7518;
    }

    function deploySupport(uint256 complianceKey, address issuer) internal returns (Support memory s) {
        vm.startBroadcast(complianceKey);
        IdentityRegistry identityRegistry = new IdentityRegistry();
        Compliance compliance = new Compliance();
        ERC1400TokensValidator erc1400Validator = new ERC1400TokensValidator();
        ComplianceVoucherValidator voucherValidator = new ComplianceVoucherValidator(issuer);
        OnchainID idA = new OnchainID();
        OnchainID idB = new OnchainID();
        OnchainID idAgent = new OnchainID();
        vm.stopBroadcast();

        s = Support({
            identityRegistry: address(identityRegistry),
            compliance: address(compliance),
            erc1400Validator: address(erc1400Validator),
            voucherValidator: address(voucherValidator),
            idA: address(idA),
            idB: address(idB),
            idAgent: address(idAgent)
        });
    }

    function deployTokens(uint256 adminKey, address issuer, address agent, Support memory s)
        internal
        returns (Tokens memory t)
    {
        vm.startBroadcast(adminKey);
        ERC1155LotToken erc1155 = new ERC1155LotToken(BASE_URI, issuer);
        ERC1400LotToken erc1400 = new ERC1400LotToken(s.erc1400Validator, issuer);
        ERC3643LotToken erc3643 = new ERC3643LotToken(
            "Palm Oil Regulated Lot",
            "CPO-3643",
            s.identityRegistry,
            s.compliance,
            issuer
        );
        GeospatialClaimToken geospatial = new GeospatialClaimToken(
            "Palm Oil Geospatial Lot",
            "CPO-GEO",
            s.identityRegistry,
            s.compliance,
            issuer
        );
        ERC7518LotToken erc7518 = new ERC7518LotToken(BASE_URI, s.voucherValidator, issuer);

        erc1155.setAgent(agent, true);
        erc1400.setAgent(agent, true);
        erc3643.setAgent(agent, true);
        geospatial.setAgent(agent, true);
        erc7518.setAgent(agent, true);
        vm.stopBroadcast();

        t = Tokens({
            erc1155: address(erc1155),
            erc1400: address(erc1400),
            erc3643: address(erc3643),
            geospatial: address(geospatial),
            erc7518: address(erc7518)
        });
    }

    function wire(uint256 complianceKey, Support memory s, Tokens memory t, Actors memory a) internal {
        vm.broadcast(complianceKey);
        IdentityRegistry(s.identityRegistry).registerIdentity(a.investorA, IIdentity(s.idA), 360);
        vm.broadcast(complianceKey);
        IdentityRegistry(s.identityRegistry).registerIdentity(a.investorB, IIdentity(s.idB), 360);
        vm.broadcast(complianceKey);
        IdentityRegistry(s.identityRegistry).registerIdentity(a.agent, IIdentity(s.idAgent), 360);

        vm.broadcast(complianceKey);
        Compliance(s.compliance).bindToken(t.erc3643);
        vm.broadcast(complianceKey);
        Compliance(s.compliance).bindToken(t.geospatial);

        vm.broadcast(complianceKey);
        ERC1400TokensValidator(s.erc1400Validator).setVerification(a.investorA, true);
        vm.broadcast(complianceKey);
        ERC1400TokensValidator(s.erc1400Validator).setVerification(a.investorB, true);
        vm.broadcast(complianceKey);
        ERC1400TokensValidator(s.erc1400Validator).setVerification(a.agent, true);

        vm.broadcast(complianceKey);
        ComplianceVoucherValidator(s.voucherValidator).setVerification(a.investorA, true);
        vm.broadcast(complianceKey);
        ComplianceVoucherValidator(s.voucherValidator).setVerification(a.investorB, true);
        vm.broadcast(complianceKey);
        ComplianceVoucherValidator(s.voucherValidator).setVerification(a.agent, true);
    }

    function kv(string memory name, string memory value) internal pure returns (string memory) {
        return string.concat('"', name, '":"', value, '"');
    }

    function kvUint(string memory name, uint256 value) internal pure returns (string memory) {
        return string.concat('"', name, '":', vm.toString(value));
    }

    function object(string[] memory entries) internal pure returns (string memory) {
        string memory result = "{";
        for (uint256 i = 0; i < entries.length; i++) {
            if (i > 0) {
                result = string.concat(result, ",");
            }
            result = string.concat(result, entries[i]);
        }
        return string.concat(result, "}");
    }

    function writeRecord(
        Actors memory a,
        Support memory s,
        Tokens memory t,
        string memory network,
        string memory output,
        string memory compiler,
        string memory commit
    ) internal {
        string[] memory roleEntries = new string[](6);
        roleEntries[0] = kv("admin", vm.toString(a.admin));
        roleEntries[1] = kv("agent", vm.toString(a.agent));
        roleEntries[2] = kv("issuer", vm.toString(a.issuer));
        roleEntries[3] = kv("compliance", vm.toString(a.compliance));
        roleEntries[4] = kv("investor_a", vm.toString(a.investorA));
        roleEntries[5] = kv("investor_b", vm.toString(a.investorB));

        string[] memory contractEntries = new string[](12);
        contractEntries[0] = kv("ERC1155LotToken", vm.toString(t.erc1155));
        contractEntries[1] = kv("ERC1400TokensValidator", vm.toString(s.erc1400Validator));
        contractEntries[2] = kv("ERC1400LotToken", vm.toString(t.erc1400));
        contractEntries[3] = kv("IdentityRegistry", vm.toString(s.identityRegistry));
        contractEntries[4] = kv("Compliance", vm.toString(s.compliance));
        contractEntries[5] = kv("OnchainIDInvestorA", vm.toString(s.idA));
        contractEntries[6] = kv("OnchainIDInvestorB", vm.toString(s.idB));
        contractEntries[7] = kv("OnchainIDAgent", vm.toString(s.idAgent));
        contractEntries[8] = kv("ERC3643LotToken", vm.toString(t.erc3643));
        contractEntries[9] = kv("GeospatialClaimToken", vm.toString(t.geospatial));
        contractEntries[10] = kv("ComplianceVoucherValidator", vm.toString(s.voucherValidator));
        contractEntries[11] = kv("ERC7518LotToken", vm.toString(t.erc7518));

        string[] memory top = new string[](11);
        top[0] = kv("network", network);
        top[1] = kvUint("chain_id", block.chainid);
        top[2] = kv("deployer", vm.toString(a.admin));
        top[3] = kv("compliance_owner", vm.toString(a.compliance));
        top[4] = string.concat('"roles":', object(roleEntries));
        top[5] = string.concat('"contracts":', object(contractEntries));
        top[6] = '"tx_hashes":{}';
        top[7] = kvUint("block", block.number);
        top[8] = kv("compiler_version", compiler);
        top[9] = kv("commit_hash", commit);
        top[10] = kv(
            "verification",
            "forge script --verify populates explorer entries"
        );

        vm.writeJson(object(top), output);
    }

    function run() external {
        uint256 adminKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        uint256 complianceKey = vm.envOr("DEPLOYER_COMPLIANCE_KEY", adminKey);
        Actors memory a = Actors({
            admin: vm.addr(adminKey),
            compliance: vm.addr(complianceKey),
            issuer: vm.envOr("TESTNET_ISSUER", vm.addr(adminKey)),
            agent: vm.envOr("TESTNET_AGENT", vm.addr(adminKey)),
            investorA: vm.envOr("TESTNET_INVESTOR_A", vm.addr(adminKey)),
            investorB: vm.envOr("TESTNET_INVESTOR_B", vm.addr(adminKey))
        });
        string memory network = vm.envOr("DEPLOYMENT_NETWORK", string("anvil"));
        string memory output = vm.envOr("DEPLOYMENT_OUTPUT", string("deployments/local/anvil.json"));
        string memory compiler = vm.envOr("COMPILER_VERSION", string("0.8.24"));
        string memory commit = vm.envOr("GIT_COMMIT", string("unknown"));

        Support memory s = deploySupport(complianceKey, a.issuer);
        Tokens memory t = deployTokens(adminKey, a.issuer, a.agent, s);
        wire(complianceKey, s, t, a);
        writeRecord(a, s, t, network, output, compiler, commit);

        console.log("network:", network);
        console.log("deployer:", a.admin);
        console.log("ERC3643LotToken:", t.erc3643);
        console.log("deployment file:", output);
    }
}

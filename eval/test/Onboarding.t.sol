// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "./Fixture.sol";
/// Gas to onboard ONE new participant per standard (isolated tx: run with --isolate).
contract OnboardingTest is EvalFixture {
    event Onboard(string standard, string step, uint256 gas);
    function setUp() public { _deploy(); }
    function test_onboard() public {
        address p = address(0x777);
        vm.startPrank(admin);
        uint256 g = gasleft(); v1400.setVerification(p, true); emit Onboard("ERC1400", "validator.setVerification", g - gasleft());
        g = gasleft(); v7518.setVerification(p, true); emit Onboard("ERC7518", "validator.setVerification", g - gasleft());
        g = gasleft(); OnchainID id = new OnchainID(); emit Onboard("ERC3643", "deploy OnchainID", g - gasleft());
        g = gasleft(); reg3643.registerIdentity(p, id, 360); emit Onboard("ERC3643", "registry.registerIdentity", g - gasleft());
        g = gasleft(); id.addClaim(1, issuer, hex"01", hex"02"); emit Onboard("ERC3643", "identity.addClaim (1 claim)", g - gasleft());
        vm.stopPrank();
    }
}

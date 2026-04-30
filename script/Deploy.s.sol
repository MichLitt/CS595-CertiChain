// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {IssuerRegistry} from "../src/IssuerRegistry.sol";
import {CertiChain} from "../src/CertiChain.sol";

/// @notice Deploys IssuerRegistry and CertiChain to the target network.
///         Usage: forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
contract Deploy is Script {
    function run() external returns (IssuerRegistry registry, CertiChain certi) {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        vm.startBroadcast(pk);
        registry = new IssuerRegistry(deployer);
        certi = new CertiChain(address(registry));
        vm.stopBroadcast();

        console2.log("Deployer:        ", deployer);
        console2.log("IssuerRegistry:  ", address(registry));
        console2.log("CertiChain:      ", address(certi));
    }
}

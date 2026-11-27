// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import "forge-std/Script.sol";
import { ReactiveEscrow } from "../src/ReactiveEscrow.sol";

/// @notice Deploy the Reactive contract on Reactive Lasna (chain 5318007).
/// Usage:
///   forge script script/DeployReactive.s.sol \
///     --rpc-url $LASNA_RPC --broadcast --private-key $BURNER_PRIVATE_KEY
contract DeployReactive is Script {
    function run() external returns (ReactiveEscrow rc) {
        uint256 pk = vm.envUint("BURNER_PRIVATE_KEY");
        // origin = Base Sepolia, destination = Base Sepolia
        vm.startBroadcast(pk);
        rc = new ReactiveEscrow(84532, 84532);
        vm.stopBroadcast();
        console.log("ReactiveEscrow deployed on Lasna at:", address(rc));
    }
}
// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import "forge-std/Script.sol";
import { ReactiveEscrow } from "../src/ReactiveEscrow.sol";

/// @notice One-time wiring on Lasna: subscribe to Escrow's Delivered event + set AI resolver.
/// Env: REACTIVE_ADDRESS, ESCROW_ADDRESS, AI_RESOLVER_ADDRESS.
/// Usage:
///   forge script script/ConfigureReactive.s.sol \
///     --rpc-url $LASNA_RPC --broadcast --private-key $BURNER_PRIVATE_KEY
contract ConfigureReactive is Script {
    // keccak256("Delivered(uint256,string)")
    uint256 constant DELIVERED_TOPIC0 = 0x9054fd9a0d1b103c108f8395a05bb15d9c357cd6b29a24a1b6d77f6bafd4d48e;

    function run() external {
        uint256 pk = vm.envUint("BURNER_PRIVATE_KEY");
        address reactiveAddr = vm.envAddress("REACTIVE_ADDRESS");
        address escrowAddr = vm.envAddress("ESCROW_ADDRESS");
        address aiResolver = vm.envAddress("AI_RESOLVER_ADDRESS");

        vm.startBroadcast(pk);
        ReactiveEscrow rc = ReactiveEscrow(payable(reactiveAddr));
        rc.configure(escrowAddr, DELIVERED_TOPIC0);
        rc.setAiResolver(aiResolver);
        vm.stopBroadcast();
        console.log("Configured reactive: subscribed + AI resolver set");
    }
}
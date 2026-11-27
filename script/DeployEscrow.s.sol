// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import "forge-std/Script.sol";
import { Escrow } from "../src/Escrow.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";

/// @notice Deploy the Escrow on Base Sepolia (chain 84532).
/// Env: REACTIVE_ADDRESS (from DeployReactive), BASE_SEPOLIA_CALLBACK_PROXY.
/// Usage:
///   forge script script/DeployEscrow.s.sol \
///     --rpc-url $BASE_SEPOLIA_RPC --broadcast --private-key $BURNER_PRIVATE_KEY
contract DeployEscrow is Script {
    function run() external returns (Escrow escrow) {
        uint256 pk = vm.envUint("BURNER_PRIVATE_KEY");
        address reactive = vm.envAddress("REACTIVE_ADDRESS");
        address proxy = vm.envAddress("BASE_SEPOLIA_CALLBACK_PROXY");

        vm.startBroadcast(pk);
        escrow = new Escrow(IPayable(payable(proxy)), reactive);
        vm.stopBroadcast();
        console.log("Escrow deployed on Base Sepolia at:", address(escrow));
    }
}
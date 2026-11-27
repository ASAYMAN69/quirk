// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import "forge-std/Test.sol";
import { Escrow } from "../src/Escrow.sol";
import { ReactiveEscrow } from "../src/ReactiveEscrow.sol";
import { IReactive } from "@reactive/interfaces/IReactive.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";

/// @dev The hardcoded Reactive system contract address.
address constant SYSTEM = 0x8888888888888888888888888888888888888888;

contract QuirkTest is Test {
    Escrow escrow;
    ReactiveEscrow reactive;

    address buyer = address(0xB0);
    address seller = address(0x5E1);
    address ai = address(0xA1);
    address payable proxy = payable(address(0x9A7)); // Base Sepolia callback proxy (stand-in)

    function setUp() public {
        vm.deal(buyer, 10 ether);
        vm.deal(seller, 10 ether);
        // Reactive contract on "Lasna".
        reactive = new ReactiveEscrow(84532, 84532);
        vm.deal(address(reactive), 1 ether);

        // Escrow on "Base Sepolia", authorized reactive = the reactive contract.
        escrow = new Escrow(IPayable(proxy), address(reactive));

        // Wire + subscribe (mock the system contract's subscribe).
        vm.mockCall(SYSTEM, abi.encodeWithSignature("subscribe(uint256,address,uint256,uint256,uint256,uint256)"), "");
        vm.prank(address(reactive));
        reactive.configure(address(escrow), 0x1234);

        vm.mockCall(SYSTEM, abi.encodeWithSignature("requestCallbackV_1_0((uint256,address,uint64,bytes))"), "");
        reactive.setAiResolver(ai);
    }

    function _deliver(uint256 id, string memory uri) internal {
        vm.prank(buyer);
        escrow.fund{value: 1 ether}(seller, keccak256("evidence"));
        vm.prank(seller);
        escrow.markDelivered(id, uri);
    }

    function test_full_loop_approve_moves_funds_to_seller() public {
        uint256 id = 0;
        _deliver(id, "work delivered and verified");

        // Reactive reacts to the Delivered log.
        IReactive.LogRecord memory log;
        log.data = abi.encode(id, "work delivered and verified");
        vm.prank(SYSTEM);
        reactive.react(log);
        assertTrue(reactive.pending(id), "pending set");

        // AI resolves -> triggers callback (mocked system). Then simulate the proxy delivering.
        vm.prank(ai);
        reactive.resolve(id, true, "verified");
        assertFalse(reactive.pending(id), "pending cleared");

        // Simulate callback proxy calling settle with injected reactive address.
        vm.prank(proxy);
        escrow.settle(address(reactive), id, true, "verified");

        Escrow.Deal memory d = escrow.getDeal(id);
        assertTrue(d.settled, "settled");
        assertEq(seller.balance, 11 ether, "seller paid");
    }

    function test_full_loop_refund_moves_funds_to_buyer() public {
        uint256 id = 0;
        _deliver(id, "not delivered");
        IReactive.LogRecord memory log;
        log.data = abi.encode(id, "not delivered");
        vm.prank(SYSTEM);
        reactive.react(log);

        vm.prank(ai);
        reactive.resolve(id, false, "no delivery");
        vm.prank(proxy);
        escrow.settle(address(reactive), id, false, "no delivery");

        Escrow.Deal memory d = escrow.getDeal(id);
        assertTrue(d.settled);
        assertEq(buyer.balance, 10 ether, "buyer refunded");
    }

    function test_resolve_only_ai() public {
        uint256 id = 0;
        _deliver(id, "x");
        IReactive.LogRecord memory log;
        log.data = abi.encode(id, "x");
        vm.prank(SYSTEM);
        reactive.react(log);

        vm.prank(address(0xFEE));
        vm.expectRevert();
        reactive.resolve(id, true, "");
    }

    function test_settle_rejects_wrong_reactive_sender() public {
        uint256 id = 0;
        _deliver(id, "x");
        vm.prank(proxy);
        vm.expectRevert();
        escrow.settle(address(0xBAD), id, true, "");
    }
}
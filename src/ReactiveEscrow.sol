// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import { AbstractReactive } from "@reactive/base/AbstractReactive.sol";
import { ISystemContract } from "@reactive/interfaces/ISystemContract.sol";
import { IReactive } from "@reactive/interfaces/IReactive.sol";

/**
 * @title ReactiveEscrow
 * @notice Reactive contract on Reactive Lasna (chain 5318007).
 *         Watches the Escrow's `Delivered` event on Base Sepolia. When a deal is
 *         delivered, it records a pending decision and emits `DecisionNeeded`.
 *         The off-chain AI arbiter (part of the live system) reads that, judges the
 *         evidence, and calls `resolve`, which fires a cross-chain callback to the
 *         Escrow to release or refund the funds.
 *
 *         The AI is therefore mandatory: without its decision, funds never move.
 */
contract ReactiveEscrow is AbstractReactive {
    uint256 public immutable originChainId;      // Base Sepolia
    uint256 public immutable destinationChainId; // Base Sepolia
    uint64 public constant GAS_LIMIT = 2_000_000;

    address public escrow;        // Escrow contract on the destination chain
    address public aiResolver;    // Authorized AI arbiter signer (off-chain service)

    event DecisionNeeded(uint256 indexed id, string evidenceURI);
    event Resolved(uint256 indexed id, bool approved, string reason);

    mapping(uint256 => bool) public pending;

    constructor(uint256 originChainId_, uint256 destinationChainId_) payable {
        originChainId = originChainId_;
        destinationChainId = destinationChainId_;
    }

    /// @notice One-time wiring: set the Escrow address and subscribe to its `Delivered` event.
    /// @param escrow_ Escrow contract address on the origin chain.
    /// @param topic0_ keccak256 of the Delivered(uint256,string) signature.
    function configure(address escrow_, uint256 topic0_) external {
        require(escrow == address(0), "already configured");
        require(escrow_ != address(0), "escrow=0");
        escrow = escrow_;
        SYSTEM.subscribe(originChainId, escrow_, topic0_, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE);
    }

    /// @notice Set the authorized AI arbiter (one-time).
    function setAiResolver(address aiResolver_) external {
        require(aiResolver == address(0), "already set");
        require(aiResolver_ != address(0), "ai=0");
        aiResolver = aiResolver_;
    }

    /// @notice Entry point invoked by the Reactive Network system contract.
    function react(IReactive.LogRecord calldata log_) external onlySystem {
        // Delivered(uint256 id, string evidenceURI) -> both non-indexed in data.
        (uint256 id, string memory uri) = abi.decode(log_.data, (uint256, string));
        require(!pending[id], "already pending");
        pending[id] = true;
        emit DecisionNeeded(id, uri);
    }

    /// @notice Called by the authorized AI arbiter with its judgment; fires the callback.
    function resolve(uint256 id, bool approved, string calldata reason) external {
        require(msg.sender == aiResolver, "not ai resolver");
        require(pending[id], "not pending");
        pending[id] = false;

        bytes memory payload = abi.encodeWithSignature(
            "settle(address,uint256,bool,string)",
            address(0), // placeholder; callback proxy injects this contract's address
            id,
            approved,
            reason
        );

        ISystemContract.CallbackConfiguration_V_1_0 memory cfg = ISystemContract.CallbackConfiguration_V_1_0({
            chainId: destinationChainId,
            recipient: escrow,
            gasLimit: GAS_LIMIT,
            payload: payload
        });
        SYSTEM.requestCallbackV_1_0(cfg);

        emit Resolved(id, approved, reason);
    }
}
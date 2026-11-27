// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

import { AbstractCallback } from "@reactive/base/AbstractCallback.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";

/**
 * @title Escrow
 * @notice Origin + destination contract on Base Sepolia.
 *         - Holds escrowed native funds.
 *         - Emits `Funded` and `Delivered` events that the Reactive contract watches.
 *         - Receives the `settle` callback (release / refund) from the Reactive Network.
 *
 * @dev Deployed on Base Sepolia (chain 84532). Base Sepolia produces 200ms blocks,
 *      so all timing uses block.timestamp, never block.number.
 */
contract Escrow is AbstractCallback {
    struct Deal {
        address buyer;
        address seller;
        uint256 amount;
        bytes32 evidenceHash;
        string evidenceURI;
        bool funded;
        bool delivered;
        bool settled;
    }

    event Funded(uint256 id, address indexed buyer, address indexed seller, uint256 amount, bytes32 evidenceHash);
    event Delivered(uint256 id, string evidenceURI);
    event Settled(uint256 indexed id, bool approved, address indexed recipient, uint256 amount, string reason);

    /// @notice The Reactive contract (on Lasna) authorized to trigger settlement.
    address public immutable reactive;

    uint256 public nextId;
    mapping(uint256 => Deal) public deals;

    /// @param callbackProxy_ Base Sepolia callback proxy.
    /// @param reactive_ Address of the ReactiveEscrow contract on Lasna.
    constructor(IPayable callbackProxy_, address reactive_) AbstractCallback(callbackProxy_, reactive_) {
        require(reactive_ != address(0), "reactive=0");
        reactive = reactive_;
    }

    /// @notice Buyer locks funds for a seller; an AI-arbitrated deal is created.
    function fund(address seller, bytes32 evidenceHash) external payable returns (uint256 id) {
        require(msg.value > 0, "no funds");
        require(seller != address(0), "seller=0");
        id = nextId++;
        deals[id] = Deal({
            buyer: msg.sender,
            seller: seller,
            amount: msg.value,
            evidenceHash: evidenceHash,
            evidenceURI: "",
            funded: true,
            delivered: false,
            settled: false
        });
        emit Funded(id, msg.sender, seller, msg.value, evidenceHash);
    }

    /// @notice Seller signals the work is delivered, pointing at off-chain evidence.
    function markDelivered(uint256 id, string calldata evidenceURI) external {
        Deal storage d = deals[id];
        require(d.funded, "not funded");
        require(!d.delivered, "already delivered");
        require(!d.settled, "settled");
        d.delivered = true;
        d.evidenceURI = evidenceURI;
        emit Delivered(id, evidenceURI);
    }

    /**
     * @notice Called by the Base Sepolia callback proxy after the AI arbiter's decision
     *         is relayed by the Reactive contract.
     * @dev First param is the injected callback sender (placeholder address(0) in the payload).
     */
    function settle(
        address callbackSender_,
        uint256 id,
        bool approved,
        string calldata reason
    ) external onlyServiceProvider onlyCallbackSender(callbackSender_) {
        Deal storage d = deals[id];
        require(d.funded, "not funded");
        require(!d.settled, "settled");

        d.settled = true;
        if (approved) {
            _pay(payable(d.seller), d.amount);
            emit Settled(id, true, d.seller, d.amount, reason);
        } else {
            _pay(payable(d.buyer), d.amount);
            emit Settled(id, false, d.buyer, d.amount, reason);
        }
    }

    /// @notice Owner can rescue stuck funds (e.g. if a deal is never settled).
    function getDeal(uint256 id) external view returns (Deal memory) {
        return deals[id];
    }
}
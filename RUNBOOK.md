# RUNBOOK — deploy & demo (Quirk)

> Prereqs: `foundry` installed, `.env` filled (burner funded — see `SETUP.md`),
> `REACTIVE_ADDRESS` / `ESCROW_ADDRESS` exported as you go.

## 1. Deploy Reactive contract on Lasna
```bash
export PATH="$PATH:$HOME/.foundry/bin"
set -a; source .env; set +a
forge script script/DeployReactive.s.sol --rpc-url "$LASNA_RPC" --broadcast --private-key "$BURNER_PRIVATE_KEY"
# copy the printed address -> export REACTIVE_ADDRESS=0x...
```

## 2. Deploy Escrow on Base Sepolia
```bash
export REACTIVE_ADDRESS=0x...   # from step 1
forge script script/DeployEscrow.s.sol --rpc-url "$BASE_SEPOLIA_RPC" --broadcast --private-key "$BURNER_PRIVATE_KEY"
# copy the printed address -> export ESCROW_ADDRESS=0x...
```

## 3. Wire the Reactive contract (subscribe + AI resolver)
```bash
export ESCROW_ADDRESS=0x...            # from step 2
export AI_RESOLVER_ADDRESS=0x...       # the burner address (AI service signer)
forge script script/ConfigureReactive.s.sol --rpc-url "$LASNA_RPC" --broadcast --private-key "$BURNER_PRIVATE_KEY"
```

## 4. Fund the contracts
- Reactive contract (Lasna): send it some **lREACT** (from the faucet, see SETUP.md).
- Escrow (Base Sepolia): it holds the buyer's deposit at `fund()` time, so no pre-funding needed —
  but keep the **callback contract** (the Escrow) funded with a little Base Sepolia ETH to pay
  callback gas (the callback is billed to the recipient Escrow).

## 5. Run the AI arbiter (the live AI in the loop)
```bash
cd ai
python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt
export REACTIVE_ADDRESS=0x...     # same as step 1
export BURNER_PRIVATE_KEY=0x...   # AI resolver signer
export LASNA_RPC=https://lasna-rpc.rnk.dev/
python3 arbiter.py
```

## 6. Drive a deal (demo)
```bash
# buyer funds a deal (emits Funded)  -- use cast
cast send "$ESCROW_ADDRESS" "fund(address,bytes32)" 0x<seller> 0x<evidenceHash> \
  --rpc-url "$BASE_SEPOLIA_RPC" --private-key "$BURNER_PRIVATE_KEY" --value 0.01ether

# seller marks delivered (emits Delivered) -> reactive picks it up -> arbiter judges -> resolve -> settle
cast send "$ESCROW_ADDRESS" "markDelivered(uint256,string)" 0 "work delivered and verified" \
  --rpc-url "$BASE_SEPOLIA_RPC" --private-key "$BURNER_PRIVATE_KEY"
```

## 7. Capture the full loop for submission
Record the tx hashes for: `fund` → `markDelivered` → reactive `react` (on Lasna) → `resolve` (on Lasna) → `settle` (on Base Sepolia). These prove the loop end-to-end.
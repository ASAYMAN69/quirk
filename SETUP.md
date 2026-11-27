# SETUP.md — Manual steps (human / external agent only)

These are the things that **cannot be automated** because they need a browser, captcha, social login, or a real click. Everything else (code, tests, deploy scripts) is handled in-repo.

> ⚠️ Use a **fresh burner wallet with zero real funds**. Never reuse a wallet that holds real assets. Testnet only.

---

## What's a "burner wallet"?
A throwaway crypto keypair (address + private key) used only for testnet. The **address** is public (like an email); the **private key** is the password that authorizes transactions. We generate one for you (see below) — you only need to **fund its address** with free test coins.

---

## Step 0 — Get the burner address
The repo owner (build agent) will generate a burner and give you:
- `BURNER_ADDRESS` (public — you fund this)
- `BURNER_PRIVATE_KEY` (secret — used to deploy; testnet only)

Put them in the repo `.env` (git-ignored). If you prefer to make your own, any wallet app works (MetaMask → "Create new wallet" → export the testnet key).

---

## Step 1 — Fund the burner with test ETH  *(BLOCKER — start this first)*
Testnet ETH comes from **faucets** that usually need a captcha / social login, so a human must do this.

**A) Ethereum Sepolia ETH** (needed to convert into lREACT — see Step 2). Try any:
- https://sepoliafaucet.com/ (Alchemy — may need login)
- https://cloud.google.com/application/web3/faucet/ethereum/sepolia (Google — needs Google login)
- https://quicknode.com/faucet (QuickNode)
- Paste `BURNER_ADDRESS` → request ~1–2 ETH.

**B) Base Sepolia ETH** (needed for gas on Base Sepolia where the escrow lives). Try any:
- https://www.alchemy.com/faucet (select Base Sepolia)
- https://thirdweb.com/base-sepolia-testnet-faucet
- Bridge from Ethereum Sepolia: https://bridge.base.org/ (Sepolia testnet mode)
- Paste `BURNER_ADDRESS` → request ~0.5–1 ETH.

> If a faucet is dry or blocked, tell the build agent — we can switch the escrow to **Ethereum Sepolia** instead of Base Sepolia (both are supported origin/destination chains).

---

## Step 2 — Convert Sepolia ETH → lREACT (Reactive gas)  *(BLOCKER)*
lREACT is the gas token on Reactive Lasna. You get it by sending Sepolia ETH to the **faucet contract**:

- **On Ethereum Sepolia (chain 11155111):** send **≤ 5 ETH** to
  `0x9b9BB25f1A81078C544C829c5EB7822d747Cf434`
  → receive `lREACT` on Reactive Lasna.
- **Or on Base Sepolia (chain 84532):** send **≤ 5 ETH** to
  `0x2afaFD298b23b62760711756088F75B7409f5967`

Rules from the docs:
- Rate: **1 Sepolia ETH = 100 lREACT**.
- **Max 5 ETH per transaction** — sending more than 5 ETH is **lost** and gives no extra lREACT.
- Max 500 lREACT per transaction.
- Sending ~1 ETH is plenty for the whole hackathon.

After a short wait, check your lREACT balance on Lasna (chain `5318007`).

---

## Step 3 — Hand back
Tell the build agent: "funded." They will run the deploy + full-loop demo and produce the tx hashes.

---

## What is NOT a blocker (handled automatically in-repo)
- Writing all Solidity contracts, tests, deploy scripts
- Running the AI arbiter service locally
- Generating the burner keypair
- Producing the demo script and submission text

## What only you can do at the end
- Record the **< 3 min demo video**
- Click **Submit** on DoraHacks (you're already registered ✅)
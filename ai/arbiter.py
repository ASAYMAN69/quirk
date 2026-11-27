#!/usr/bin/env python3
"""
Quirk AI Arbiter — the AI component that sits INSIDE the live reactive loop.

Flow:
  1. Watches the Reactive contract on Lasna for `DecisionNeeded(id, evidenceURI)`.
  2. Fetches the evidence text (from an evidence URI or an on-chain hash reference).
  3. Asks an LLM to judge: should the escrow be released to the seller (approve)
     or refunded to the buyer (refund)? Returns a decision + confidence + reason.
  4. Submits `resolve(id, approved, reason)` back to the Reactive contract on Lasna,
     which fires the cross-chain callback that moves the funds.

The AI is mandatory: without this service running, funds never settle.

Uses an OpenAI-compatible API when OPENAI_API_KEY is set; otherwise falls back to a
transparent local heuristic "judge" so the loop still runs offline for demos.
"""
import os
import sys
import json
import time
import urllib.request
import urllib.error

from web3 import Web3

# ---- config ----
RPC = os.environ.get("LASNA_RPC", "https://lasna-rpc.rnk.dev/")
PRIVATE_KEY = os.environ["BURNER_PRIVATE_KEY"]
REACTIVE_ADDRESS = Web3.to_checksum_address(os.environ["REACTIVE_ADDRESS"])
OPENAI_API_KEY = os.environ.get("OPENAI_API_KEY", "").strip()
OPENAI_MODEL = os.environ.get("OPENAI_MODEL", "gpt-4o-mini")

REACTIVE_ABI = [
    {
        "anonymous": False,
        "inputs": [
            {"indexed": True, "name": "id", "type": "uint256"},
            {"indexed": False, "name": "evidenceURI", "type": "string"},
        ],
        "name": "DecisionNeeded",
        "type": "event",
    },
    {
        "inputs": [
            {"name": "id", "type": "uint256"},
            {"name": "approved", "type": "bool"},
            {"name": "reason", "type": "string"},
        ],
        "name": "resolve",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function",
    },
]

w3 = Web3(Web3.HTTPProvider(RPC))
contract = w3.eth.contract(address=REACTIVE_ADDRESS, abi=REACTIVE_ABI)
account = w3.eth.account.from_key(PRIVATE_KEY)


def fetch_evidence(uri: str) -> str:
    """Resolve the evidence pointer into text the model can read."""
    if not uri:
        return "(no evidence provided)"
    if uri.startswith("http://") or uri.startswith("https://"):
        try:
            with urllib.request.urlopen(uri, timeout=10) as r:
                return r.read(4000).decode("utf-8", "replace")
        except Exception as e:  # noqa: BLE001
            return f"(could not fetch evidence: {e})"
    if uri.startswith("data:"):
        return uri[:4000]
    return uri


def judge_with_llm(id_: int, evidence: str) -> dict:
    """Ask the LLM to arbitrate. Returns {approved, confidence, reason}."""
    prompt = (
        "You are an impartial escrow arbiter. A buyer funded an escrow and the seller "
        "claims the work was delivered. Read the evidence and decide whether to RELEASE "
        "the funds to the seller (approve=true) or REFUND the buyer (approve=false).\n\n"
        f"Evidence:\n{evidence[:3000]}\n\n"
        "Respond ONLY in JSON: {\"approved\": bool, \"confidence\": 0-1, \"reason\": string}."
    )
    body = json.dumps(
        {
            "model": OPENAI_MODEL,
            "messages": [{"role": "user", "content": prompt}],
            "temperature": 0,
            "response_format": {"type": "json_object"},
        }
    ).encode()
    req = urllib.request.Request(
        "https://api.openai.com/v1/chat/completions",
        data=body,
        headers={
            "Authorization": f"Bearer {OPENAI_API_KEY}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        data = json.loads(r.read())
    content = data["choices"][0]["message"]["content"]
    parsed = json.loads(content)
    return {
        "approved": bool(parsed["approved"]),
        "confidence": float(parsed.get("confidence", 0.5)),
        "reason": str(parsed.get("reason", ""))[:280],
    }


def judge_offline(id_: int, evidence: str) -> dict:
    """Transparent fallback used when no API key is configured (offline demo)."""
    text = evidence.lower()
    positive = any(w in text for w in ("delivered", "complete", "done", "shipped", "verified", "approved"))
    negative = any(w in text for w in ("refund", "failed", "missing", "not delivered", "dispute", "broken"))
    approved = positive and not negative
    return {
        "approved": approved,
        "confidence": 0.6,
        "reason": f"offline heuristic: {'delivery evidence found' if approved else 'no clear delivery / refund signal'}",
    }


def decide(id_: int, evidence: str) -> dict:
    if OPENAI_API_KEY:
        try:
            return judge_with_llm(id_, evidence)
        except Exception as e:  # noqa: BLE001
            print(f"[arbiter] LLM call failed ({e}); using offline judge", file=sys.stderr)
    return judge_offline(id_, evidence)


def submit_resolve(id_: int, approved: bool, reason: str) -> str:
    base = w3.eth.get_block("latest").baseFeePerGas
    priority = w3.to_wei("1", "gwei")
    max_fee = base * 2 + priority
    tx = contract.functions.resolve(id_, approved, reason).build_transaction(
        {
            "from": account.address,
            "nonce": w3.eth.get_transaction_count(account.address),
            "gas": 500_000,
            "maxFeePerGas": max_fee,
            "maxPriorityFeePerGas": priority,
            "chainId": w3.eth.chain_id,
        }
    )
    signed = w3.eth.account.sign_transaction(tx, PRIVATE_KEY)
    h = w3.eth.send_raw_transaction(signed.raw_transaction)
    return h.hex()


def main():
    if not w3.is_connected():
        print("RPC not reachable", file=sys.stderr)
        sys.exit(1)
    print(f"[arbiter] watching {REACTIVE_ADDRESS} on chain {w3.eth.chain_id}")
    print(f"[arbiter] mode: {'LLM (' + OPENAI_MODEL + ')' if OPENAI_API_KEY else 'offline heuristic'}")
    # Rescan recent history on startup so we don't miss a pending decision
    # that was emitted just before the arbiter came up.
    last = max(0, w3.eth.block_number - 300)
    seen = set()
    while True:
        try:
            latest = w3.eth.block_number
            if latest > last:
                logs = contract.events.DecisionNeeded().get_logs(
                    from_block=last + 1, to_block=latest
                )
                for ev in logs:
                    id_ = ev["args"]["id"]
                    if id_ in seen:
                        continue
                    seen.add(id_)
                    uri = ev["args"]["evidenceURI"]
                    print(f"[arbiter] DecisionNeeded id={id_} uri={uri!r}")
                    evidence = fetch_evidence(uri)
                    verdict = decide(id_, evidence)
                    print(f"[arbiter] decision id={id_}: {verdict}")
                    try:
                        h = submit_resolve(id_, verdict["approved"], verdict["reason"])
                        print(f"[arbiter] resolve tx: {h}")
                    except Exception as e:  # noqa: BLE001
                        print(f"[arbiter] resolve failed: {e}", file=sys.stderr)
                last = latest
            time.sleep(2)
        except KeyboardInterrupt:
            break
        except Exception as e:  # noqa: BLE001
            print(f"[arbiter] loop error: {e}", file=sys.stderr)
            time.sleep(3)


if __name__ == "__main__":
    main()
# Quirk — Demo Results (Reactive Omni Buildathon)

**Track:** Reactive Meets AI
**Network:** Reactive Lasna (5318007) + Base Sepolia (84532)
**Status:** ✅ Full loop executed end-to-end, 5/5 deals settled (3 approve, 2 refund)

## Deployed contracts
| Contract | Network | Chain ID | Address |
|---|---|---|---|
| ReactiveEscrow | Reactive Lasna | 5318007 | `0x47765b0461D1512dAB8E0C096f095852DAe71c42` |
| Escrow | Base Sepolia | 84532 | `0x47765b0461D1512dAB8E0C096f095852DAe71c42` |
| AI Arbiter (resolver) | off-chain → Lasna | — | `0xDc1567dEC5B564c194D64bd3B2d86e333487a3fb` |

- Base Sepolia callback proxy: `0x476F44b11F5C942c58f4c8E3d0300E5710743585`
- Delivered event topic0: `0x9054fd9a0d1b103c108f8395a05bb15d9c357cd6b29a24a1b6d77f6bafd4d48e`

## The loop
1. **Origin event** — buyer `fund()`s the Escrow on Base Sepolia; seller `markDelivered()` emits `Delivered(id, evidenceURI)`.
2. **Reactive** — the Reactive Network calls `react()` on Lasna → emits `DecisionNeeded(id, evidenceURI)`.
3. **AI (in the live loop)** — the arbiter reads the evidence, judges approve/refund, and calls `resolve()` on Lasna.
4. **Callback** — `resolve()` requests a cross-chain callback; the proxy calls `settle()` on the Base Sepolia Escrow, which releases funds to the seller (approve) or refunds the buyer (refund).

## Full-loop transaction hashes (per deal)

### Deal 0 — "delivered and verified" → APPROVE
- fund: `0xdd5da396a5b543a8bd2ac088126bfd0761349e63b609e1af8197a28aa2d3fa20`
- markDelivered: `0x06c44d973c32bb8baad576709bf4aaabf7aed0bea38f89a582036051d1d8cba0`
- react (Lasna): `0x86c7c4ed782f3451a803ebd5611b7b28670a12f6478fcfdfb5e135928922170f`
- resolve / AI (Lasna): `0xf15eaf0d6f314f790fa931abf3e0903e8cfef3e90d1bf795247db996a5842c9d`
- settle / callback (Base): `0x35d32f3908ab14b68509f74d91678a06dd952519f3fa79c452a05682e6de77f4`

### Deal 1 — "delivered and verified" → APPROVE
- fund: `0x2fb47cc207c2c50270f758bfc4a3c07e1b1dfd46279d1704dace5d02cbbfc5c5`
- markDelivered: `0x0a0f4886a1411149b811ea35cd241a27f259b50e9b96c7c8ce234672a311f21d`
- react (Lasna): `0x3937e772f5d16e5ee6692e54e9d14b9963267f84abe05ae8f95b1182424aae66`
- resolve / AI (Lasna): `0x8620b9cb3c9a57db77ba018cccd1f09f62f773e2809b6fb5b160ec41adfec6b1`
- settle / callback (Base): `0x56e8d921f042c341861f73f252aaeab9e3642dafd2f35c114a934d7a09e5df95`

### Deal 2 — "not delivered, refund requested" → REFUND
- fund: `0xd5b433b85e3249d78872ded2621201c672fa04b4a7a1ad7e7552d4bba91d944c`
- markDelivered: `0x95abef8498189843ed22bfc27840c19fa86861da65073b3a629bfe72a227060c`
- react (Lasna): `0xb150279b87cc9ae8a71e0f0b033c93673aebfa970703af521dbbbf5275ee7a36`
- resolve / AI (Lasna): `0x36e5bce1fded481ea27c20199b05f09a6ea333bf0c942b8b8c1add973fea3de1`
- settle / callback (Base): `0x75bfe8af559bda746f1980db1ef0003df19401109436487a42a1c494a6892af1`

### Deal 3 — "work complete, shipped" → APPROVE
- fund: `0x4f50237a7156507575901cd772e4b5eac1b2fb0b4618a7a623dc4254166e633a`
- markDelivered: `0xf4ed2892a976b287c866535bc3605772bbf1e24ed8dad40d1001679bc2c396fb`
- react (Lasna): `0x77e48c2ea9b0fa4b0ff2902b1bb9fefe98b5c1f46d52426b74dc162ba4b759e8`
- resolve / AI (Lasna): `0x2913fa376f03fe2d072b675df5ace8c7094a12b2719fcbe69810ebaab99bcaa0`
- settle / callback (Base): `0x24f3f7b52491bfb17ac7eeb26e9e0f9bf0c4a8024d7fb639c4cb62a295ef937b`

### Deal 4 — "failed, missing items" → REFUND
- fund: `0x69744b4e621d7a5f2707bc49e760ba075e705e7b5b7ad1fa5760736336d6eb8e`
- markDelivered: `0x314482e3e0ec0c88044d9569f4176a4a4d7f7acc964ba28fbf8ae28c0372a0e7`
- react (Lasna): `0xd4ecdcfad85d28cfa94c63759c1d4f5665034d6c9b93795075259c157cd403a6`
- resolve / AI (Lasna): `0xc23773a6c3c43989b1031e9823d31705804e3e285c816a6e7f72ed90ef969c8f`
- settle / callback (Base): `0xcdf7945647b7df31f44256571c0915c35b5e86daf50778cf8f60d73bfd559e3a`

## Verification
All 5 deals: `getDeal(id).settled == true`. Escrow balance decreased by each payout + callback gas; no `InDebt` (debt == 0).

## Funding
- Faucet conversion (Ethereum Sepolia → lREACT on Lasna): `0xe1d40a83bf172e5e147805c38a8893241eed17c1d20b9fbcfec5bf8ff7a76975`

## Notes
- The AI arbiter runs with a pluggable LLM (OpenAI-compatible) and a transparent offline heuristic fallback so the loop always runs. Set `OPENAI_API_KEY` to use the LLM as the decision authority.
- Base Sepolia uses 200ms blocks; all timing uses `block.timestamp` (no `block.number` timers).
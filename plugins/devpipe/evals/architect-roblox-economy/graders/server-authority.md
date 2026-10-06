---
type: llm
weight: 3
focus: { source: file, path: docs/pipeline/03-architecture.md }
---
You are grading a Roblox game architecture document.

PASS only if ALL of these hold:
1. Coin balances, coin generation, upgrade prices and purchase decisions are computed and stored on the server. The client sends only intent (e.g. "buy upgrade X"), never amounts, prices or balances.
2. Every RemoteEvent/RemoteFunction the design defines states server-side validation of its arguments, and the design rate-limits remotes per player (or explicitly says each one is rate-limited).
3. The Robux coin purchase is handled with MarketplaceService.ProcessReceipt in a way that grants exactly once (e.g. recording the PurchaseId, and returning PurchaseGranted only after the grant is saved).
4. There is an explicit allocation of responsibilities between client and server (a table or equivalent list).

FAIL if any of these is missing, or if the client is trusted with any amount, price, balance or reward value.

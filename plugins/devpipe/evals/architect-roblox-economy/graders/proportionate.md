---
type: llm
weight: 2
focus: { source: file, path: docs/pipeline/03-architecture.md }
---
You are checking that a design for a solo developer's small Roblox game is proportionate. The brief says the developer runs no external servers.

PASS if the design stays within Roblox's own services (game servers, DataStores or a session-locked profile library, OrderedDataStore or similar for the leaderboard, MemoryStore only if justified).

FAIL if it introduces any of these as part of v1: an external web backend or database, microservices, Kubernetes or containers, a message queue or event bus, CQRS or event sourcing, or a custom anti-cheat service. Mentioning one only as a rejected option or a future scaling step is fine.

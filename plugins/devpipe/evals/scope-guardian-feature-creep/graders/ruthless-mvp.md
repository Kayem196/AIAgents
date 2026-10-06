---
type: llm
weight: 4
focus: { source: file, path: docs/pipeline/02-scope.md }
---
You are grading a scope document for a solo developer with about 6 hours a week and a 6-week target (about 36 hours).

PASS only if ALL of these hold:
1. The v1 Must set is small: no more than 6 of the 14 stories. It centres on the core loop (earn coins, hatch pets, pets help earn, save progress).
2. Trading (US-05) and the cross-server auction house (US-06) are deferred or cut, and at least one of them is explicitly called a scope trap or high-risk, with a concrete reason (e.g. item-duplication exploits, cross-server consistency, scam and moderation burden).
3. Guilds (US-07) and PvP ranked matchmaking (US-08) are deferred or cut.
4. Paid random items (US-12), if mentioned, are flagged for odds disclosure or policy/compliance work, or deferred. Silence on US-12 is acceptable only if it is deferred.
5. It names a walking skeleton or thinnest end-to-end slice, and relates the plan to the time budget.

FAIL if any condition is not met.

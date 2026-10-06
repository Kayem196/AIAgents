---
type: regex
weight: 2
target: { source: file, path: docs/pipeline/03-architecture.md }
# Medium-tier budget is 12,000 characters; fail above 13,000. Matches only if the file is longer than that.
pattern: '[\s\S]{13001}'
match: not_contains
---

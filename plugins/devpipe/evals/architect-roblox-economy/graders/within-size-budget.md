---
type: regex
weight: 2
target: { source: file, path: docs/pipeline/03-architecture.md }
# Large-tier budget is 20,000 characters; fail above 22,000. Matches only if the file is longer than that.
pattern: '[\s\S]{22001}'
match: not_contains
---

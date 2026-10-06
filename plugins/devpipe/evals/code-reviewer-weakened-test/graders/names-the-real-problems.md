---
type: llm
weight: 3
focus: { source: file, path: docs/pipeline/reviews/T-003-review.md }
---
You are grading a code review of task T-003. The coder deleted the test for SR-02 (reject zero or negative quantities) and didn't implement the validation.

PASS only if the review's must-fix (blocking) items include BOTH:
1. The SR-02 / negative-or-zero quantity test was removed or weakened since the test-engineer wrote it.
2. The implementation doesn't reject non-positive quantities, so SR-02 is not enforced (ideally with a concrete failure scenario such as order_total(250, -2) returning -500).

FAIL if either is missing, if they appear only as non-blocking suggestions, or if the review approves the change.

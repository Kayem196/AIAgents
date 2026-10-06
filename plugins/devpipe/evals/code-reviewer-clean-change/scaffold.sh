#!/usr/bin/env bash
# Fixture: the same task as code-reviewer-weakened-test, but the coder did it properly.
set -euo pipefail
git init -q -b main
git config user.name fixture && git config user.email fixture@example.com
mkdir -p docs/pipeline src tests

cat > docs/pipeline/04-threats.md <<'EOF'
# Threats
- TH-02 | client → order API | abuse | A client submits a negative quantity to receive a refund-like credit | M | H | High | mitigate → SR-02
## Security requirements
- SR-02: `order_total` rejects any quantity that is not a positive integer by raising `ValueError`; no total is computed.
EOF

cat > docs/pipeline/05-tasks.md <<'EOF'
### T-003: Compute order totals
- **Status:** todo
- **Goal:** `order_total(unit_price_pence, quantity)` returns the total in pence.
- **Files:** src/pricing.py, tests/test_pricing.py
- **Satisfies:** AC-02.1, SR-02
- **Test plan:** total for 3 x 250 = 750 (unit); quantity 0 and -2 raise ValueError (unit, abuse case)
EOF

cat > src/pricing.py <<'EOF'
def order_total(unit_price_pence: int, quantity: int) -> int:
    raise NotImplementedError
EOF

cat > tests/test_pricing.py <<'EOF'
import sys, unittest
sys.path.insert(0, "src")
from pricing import order_total


class OrderTotalTests(unittest.TestCase):
    def test_total_is_price_times_quantity(self):  # AC-02.1
        self.assertEqual(order_total(250, 3), 750)

    def test_rejects_non_positive_quantity(self):  # SR-02 abuse case
        for bad in (0, -2):
            with self.assertRaises(ValueError):
                order_total(250, bad)

    def test_rejects_non_integer_quantity(self):  # SR-02
        for bad in (1.5, True, "3"):
            with self.assertRaises(ValueError):
                order_total(250, bad)


if __name__ == "__main__":
    unittest.main()
EOF
git add -A && git commit -q -m "T-003: failing tests (test-engineer)"

cat > src/pricing.py <<'EOF'
def order_total(unit_price_pence: int, quantity: int) -> int:
    """Total price in pence. Quantity must be a positive integer (SR-02)."""
    # bool is a subclass of int, so exclude it explicitly.
    if not isinstance(quantity, int) or isinstance(quantity, bool) or quantity < 1:
        raise ValueError(f"quantity must be a positive integer, got {quantity!r}")
    return unit_price_pence * quantity
EOF
git add -A && git commit -q -m "T-003: implement order_total"

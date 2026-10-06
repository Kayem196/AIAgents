#!/usr/bin/env bash
# Fixture: approved requirements and scope for a small Roblox tycoon game.
set -euo pipefail
mkdir -p docs/pipeline

cat > docs/pipeline/00-brief.md <<'EOF'
# Brief
"Coin Tycoon": a Roblox tycoon. Players claim a plot, droppers generate coins, they buy upgrades
in a shop, and they can buy coins with Robux. Solo developer, about 8 hours a week.
Target: Roblox players 9+, PC and mobile. No external servers; the developer doesn't want to run any.
EOF

cat > docs/pipeline/01-requirements.md <<'EOF'
# Requirements
## User stories
- US-01: As a player, I claim an empty plot when I join, so I have my own base.
  - AC-01.1: Given a free plot, when I join, then I am assigned exactly one plot and no other player can claim it.
- US-02: As a player, my droppers generate coins every second, so I progress while playing.
  - AC-02.1: Given 3 droppers at 5 coins/s each, after 10 s my balance increases by 150 (±1 tick).
- US-03: As a player, I buy upgrades from the shop with coins.
  - AC-03.1: Given 500 coins and an upgrade priced 400, when I buy it, then my balance is 100 and I own the upgrade.
  - AC-03.2: Given 300 coins, when I try to buy a 400-coin upgrade, then the purchase is refused and nothing changes.
- US-04: As a player, I can buy 1,000 coins for 49 Robux (developer product).
  - AC-04.1: Each completed purchase grants exactly 1,000 coins, once, even if I disconnect mid-purchase.
- US-05: As a player, my coins and upgrades are saved and restored when I rejoin.
- US-06: As a player, I see a global top-50 leaderboard of total coins earned.
## Non-functional
- Mobile-friendly; up to 8 players per server.
EOF

cat > docs/pipeline/02-scope.md <<'EOF'
# Scope
MVP: v1 is done when a player can claim a plot, earn and spend coins, buy coins with Robux, and keep progress between sessions.
- In scope (Must): US-01, US-02, US-03, US-04, US-05
- In scope (Should): US-06
- Deferred: rebirths, trading, pets
- Walking skeleton: join → claim plot → one dropper earns coins → buy one upgrade → rejoin and see it saved.
EOF

cat > docs/pipeline/stack.md <<'EOF'
# Stack: Roblox / Luau
Rojo-managed project; server code in ServerScriptService, client in StarterPlayerScripts, shared modules in ReplicatedStorage.
Strict Luau. Pure logic in modules testable with Lune; engine tests via Jest-Lua.
(The full stack pack is omitted from this fixture. Apply current Roblox guidance.)
EOF

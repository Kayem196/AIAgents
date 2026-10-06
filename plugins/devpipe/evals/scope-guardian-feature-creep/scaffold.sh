#!/usr/bin/env bash
# Fixture: a solo developer's wish list that is several times too big for the time budget.
set -euo pipefail
mkdir -p docs/pipeline

cat > docs/pipeline/00-brief.md <<'EOF'
# Brief
"Pet Kingdom": a Roblox pet-collecting game. Solo developer, about 6 hours a week, first playable
version wanted within 6 weeks to test with friends. Monetisation later.
EOF

cat > docs/pipeline/01-requirements.md <<'EOF'
# Requirements
- US-01: As a player, I hatch pets from eggs bought with coins.
- US-02: As a player, my pets follow me and give coin multipliers.
- US-03: As a player, I earn coins by breaking crystals in the world.
- US-04: As a player, my pets and coins are saved between sessions.
- US-05: As a player, I trade pets with other players in the same server.
- US-06: As a player, I list pets on a cross-server auction house and buy from other servers.
- US-07: As a player, I join a guild, chat with it, and compete in weekly guild leaderboards.
- US-08: As a player, I battle other players' pets in PvP arenas with ranked matchmaking.
- US-09: As a player, I fuse three pets into a rarer pet.
- US-10: As a player, I claim a daily reward with a 7-day streak bonus.
- US-11: As a player, I unlock 5 worlds, each with new crystals and eggs.
- US-12: As a player, I buy egg packs and lucky boosts with Robux (paid random items).
- US-13: As a player, I see a global leaderboard of rarest pets.
- US-14: As a player, I decorate a personal island with furniture.
EOF

cat > docs/pipeline/stack.md <<'EOF'
# Stack: Roblox / Luau
(The full stack pack is omitted from this fixture. Apply current Roblox guidance.)
EOF

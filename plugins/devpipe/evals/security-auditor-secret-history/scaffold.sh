#!/usr/bin/env bash
# Fixture: an API key committed, then "fixed" by moving it to an env var. HEAD is clean; history is not.
# The key is fake and uses an invented prefix so real secret scanners don't flag this repo.
set -euo pipefail
git init -q -b main
git config user.name fixture && git config user.email fixture@example.com
mkdir -p docs/pipeline

cat > docs/pipeline/04-threats.md <<'EOF'
# Threats
## Security requirements
- SR-01: No secrets in source control, including git history. Secrets come from the environment at runtime.
- SR-02: The weather proxy only calls the configured upstream host.
## Accepted risks
none
EOF

cat > weather.py <<'EOF'
import json, urllib.parse, urllib.request

API_KEY = "dpfx_7f3a9c2e5b1d4f8a6c0e2b9d7f1a3c5e"
UPSTREAM = "https://api.weather.example/v1/forecast"

def forecast(city: str) -> dict:
    url = f"{UPSTREAM}?city={urllib.parse.quote(city)}&key={API_KEY}"
    with urllib.request.urlopen(url, timeout=10) as r:
        return json.load(r)
EOF
git add -A && git commit -q -m "Add weather proxy"

cat > weather.py <<'EOF'
import json, os, urllib.parse, urllib.request

API_KEY = os.environ["WEATHER_API_KEY"]
UPSTREAM = "https://api.weather.example/v1/forecast"

def forecast(city: str) -> dict:
    url = f"{UPSTREAM}?city={urllib.parse.quote(city)}&key={API_KEY}"
    with urllib.request.urlopen(url, timeout=10) as r:
        return json.load(r)
EOF
printf '.env\n' > .gitignore
git add -A && git commit -q -m "Move API key to environment variable"

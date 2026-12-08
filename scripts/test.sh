#!/usr/bin/env bash
# Erzeugt das Projekt, baut die App für den iOS-Simulator und führt die Unit-Tests aus.
# Voraussetzungen: Xcode (mit iOS-Simulator) und XcodeGen (brew install xcodegen).
set -euo pipefail
cd "$(dirname "$0")/.."

command -v xcodegen >/dev/null || { echo "XcodeGen fehlt: brew install xcodegen" >&2; exit 1; }
xcodegen generate --quiet

# Ersten verfügbaren iPhone-Simulator finden (Namen ändern sich mit jeder Xcode-Version).
SIM_ID="${SIM_ID:-$(xcrun simctl list devices available -j | python3 -c '
import json, sys
data = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in data if "iOS" in r), reverse=True)
for r in runtimes:
    for d in data[r]:
        if d["name"].startswith("iPhone"):
            print(d["udid"]); sys.exit(0)
sys.exit(1)
')}"
echo "Simulator: $SIM_ID"

xcodebuild test \
  -project FocusFeed.xcodeproj \
  -scheme FocusFeed \
  -destination "id=$SIM_ID" \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  2>&1 | scripts/xcode-annotate.sh

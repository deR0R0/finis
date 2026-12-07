#!/usr/bin/env bash
# Builds Finis and launches the fresh build, replacing any running instance.
set -euo pipefail

cd "$(dirname "$0")/.."
configuration="${1:-Debug}"
derived_data="build"
log="$derived_data/last-build.log"
app="$derived_data/Build/Products/$configuration/Finis.app"

mkdir -p "$derived_data"
if ! xcodebuild -project Finis.xcodeproj -scheme Finis -configuration "$configuration" \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath "$derived_data" build >"$log" 2>&1; then
    grep -E "error:" "$log" | sort -u >&2 || true
    echo "Build failed. Full log: $log" >&2
    exit 1
fi

osascript -e 'quit app "Finis"' >/dev/null 2>&1 || true
while pgrep -xq Finis; do sleep 0.2; done
open "$app"
echo "Launched $app"

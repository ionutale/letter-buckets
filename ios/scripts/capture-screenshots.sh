#!/usr/bin/env bash
#
# Capture the App Store screenshot matrix:
#   {en-US,it,ro,de-DE,ru} × {6.9-inch, 6.5-inch} × five screens
# into ios/AppStore/screenshots/.
#
# Requires the iOS 18.5 simulators named below. The status bar is set to a
# deterministic 9:41 / full battery / Wi-Fi state so the accepted status-bar
# strip looks the same in every shot, then restored.
#
#   ./scripts/capture-screenshots.sh
#
# ScreenshotTests skips itself on any other phone size, so a normal test run is
# unaffected. This script is the reproducible way to refresh the store set.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
RUN_OS="${SCREENSHOT_OS:-18-5}"
SIX_NINE_NAME="${SCREENSHOT_69_NAME:-iPhone 16 Pro Max}"
SIX_FIVE_NAME="${SCREENSHOT_65_NAME:-iPhone 11 Pro Max}"

find_simulator() {
    local name="$1"
    xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
data = json.load(sys.stdin)
for key, devices in data["devices"].items():
    if f"iOS-{runtime}" not in key:
        continue
    for device in devices:
        if device.get("name") == name and device.get("isAvailable"):
            print(device["udid"])
            raise SystemExit(0)
raise SystemExit(1)
' "$name" "$RUN_OS"
}

SIX_NINE="$(find_simulator "$SIX_NINE_NAME")" \
    || { echo "error: no $SIX_NINE_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }
SIX_FIVE="$(find_simulator "$SIX_FIVE_NAME")" \
    || { echo "error: no $SIX_FIVE_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }

cleanup() {
    xcrun simctl status_bar "$SIX_NINE" clear >/dev/null 2>&1 || true
    xcrun simctl status_bar "$SIX_FIVE" clear >/dev/null 2>&1 || true
}
trap cleanup EXIT

for simulator in "$SIX_NINE" "$SIX_FIVE"; do
    xcrun simctl boot "$simulator" >/dev/null 2>&1 || true
    xcrun simctl status_bar "$simulator" override \
        --time "9:41" \
        --batteryState charged \
        --batteryLevel 100 \
        --wifiBars 3 \
        --cellularBars 4 \
        --dataNetwork wifi
done

cd "$IOS_DIR"
for simulator in "$SIX_NINE" "$SIX_FIVE"; do
    echo "Capturing on ${simulator}..."
    xcodebuild test \
        -project LetterBuckets.xcodeproj \
        -scheme LetterBuckets \
        -destination "platform=iOS Simulator,id=$simulator" \
        -only-testing:LetterBucketsUITests/ScreenshotTests
done

echo "Captured $(find AppStore/screenshots -name '*.png' | wc -l | tr -d ' ') PNGs."

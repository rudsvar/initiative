#!/bin/sh
# Takes the store screenshots on a simulator. Needs a Mac.
#
#   scripts/screenshots.sh <simulator-udid>
#
# Use a simulator with a 6.9-inch screen, preferably one kept for this: the app
# on it is replaced. List simulators with `xcrun simctl list devices available`.
# The images are written to build/screenshots, which git ignores.
set -eu

if [ $# -ne 1 ]; then
    echo "usage: $0 <simulator-udid>" >&2
    exit 2
fi
udid=$1
cd "$(dirname "$0")/.."
out="$PWD/build/screenshots"
mkdir -p "$out"

xcodegen generate
xcrun simctl bootstatus "$udid" -b
# A fresh install, so nothing saved by an earlier run shows up.
xcrun simctl uninstall "$udid" xyz.rudsvar.initiative || true
xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged \
    --batteryLevel 100 --wifiBars 3 --cellularBars 4

TEST_RUNNER_SCREENSHOT_DIR="$out" xcodebuild test -scheme screenshots -only-testing:initiativeScreenshots/ScreenshotTests \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath build/derived

echo "Screenshots are in $out"

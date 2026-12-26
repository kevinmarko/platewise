#!/usr/bin/env bash
# Build and test Platewise on your own Mac.
#   tools/mac-check.sh                    logic tests, then build the iPhone, widget and Watch apps
#   tools/mac-check.sh screens            the same, then the screen tests and pictures
#   tools/mac-check.sh screens NAME...    only those screen tests, e.g. ScreenshotTests/testLight
#
# Everything lands in build/mac-check/. Needs Xcode 16 or later with the iOS and watchOS components.
# Written for the bash 3.2 that macOS ships.
set -euo pipefail

mode="${1:-build}"
case "$mode" in
    build) ;;
    screens) shift ;;
    *) echo "usage: tools/mac-check.sh [screens [TestClass/testName ...]]" >&2; exit 2 ;;
esac

command -v xcodebuild >/dev/null || { echo "Xcode is not installed, or its command line tools are not selected." >&2; exit 2; }
cd "$(dirname "$0")/.."
out="$PWD/build/mac-check"
derived="$out/derived"
# Old results would be mistaken for new ones. The compiled files stay, so a second run is quicker.
rm -rf "$out/screenshots" "$out/watch" "$out/Platewise.xcresult" "$out"/*.log
mkdir -p "$out"

# set -e alone misses a failed pipeline in the old bash on macOS, so each step says what stops the run.
failed() { echo "$1 failed. See $2" >&2; exit 1; }

echo "== Logic tests"
swift test --package-path PlatewiseKit 2>&1 | tee "$out/kit-tests.log" | { grep -E "error:|Executed [0-9]+ tests" || true; } || failed "The logic tests" "$out/kit-tests.log"

# The newest iPhone simulator that matches this Xcode, or else the newest there is.
udid=$(xcrun simctl list devices available --json | python3 -c '
import json, re, subprocess, sys
sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"], text=True).strip().split(".")
want = (int(sdk[0]), int(sdk[1]) if len(sdk) > 1 else 0)
found = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    m = re.search(r"SimRuntime\.iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in devices:
        if d["name"].startswith("iPhone"):
            plain = bool(re.fullmatch(r"iPhone \d+", d["name"]))
            found.append(((version == want, version, plain, d["name"]), d["udid"]))
if found:
    print(max(found)[1])
')
[ -n "$udid" ] || { echo "No iPhone simulator. In Xcode: Settings > Components, get iOS." >&2; exit 2; }

echo "== Build the iPhone, widget and Watch apps"
xcodebuild build-for-testing \
    -project Platewise.xcodeproj -scheme Platewise -configuration Debug \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$derived" \
    CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$out/build.log" | { grep -E "error:|\*\* " || true; } || failed "The build" "$out/build.log"

if [ "$mode" = build ]; then
    echo "Done. The logic tests passed and the apps build."
    exit 0
fi

echo "== Screen tests (leave the Simulator alone while they run)"
only=""
for name in "$@"; do only="$only -only-testing:PlatewiseUITests/$name"; done
xcrun simctl bootstatus "$udid" -b
status=0
# $only is left unquoted so that each name is its own argument; test names have no spaces.
# shellcheck disable=SC2086
xcodebuild test-without-building \
    -project Platewise.xcodeproj -scheme Platewise -configuration Debug \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$derived" \
    -resultBundlePath "$out/Platewise.xcresult" \
    -parallel-testing-enabled NO \
    -retry-tests-on-failure -test-iterations 2 $only \
    CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$out/ui-tests.log" | { grep -E "Test Case|Test case|error:|\*\* " || true; } || status=$?

echo "== Save the pictures"
mkdir -p "$out/screenshots"
if [ -d "$out/Platewise.xcresult" ]; then
    xcrun xcresulttool export attachments --path "$out/Platewise.xcresult" --output-path "$out/screenshots" || echo "Could not export the pictures (needs Xcode 16 or later)."
fi
# Give the exported files the names the tests chose.
python3 - "$out/screenshots" <<'PY'
import json, os, re, sys
folder = sys.argv[1]
manifest = os.path.join(folder, "manifest.json")
if os.path.exists(manifest):
    for test in json.load(open(manifest)):
        for a in test.get("attachments", []):
            old = os.path.join(folder, a.get("exportedFileName", ""))
            name = a.get("suggestedHumanReadableName", "")
            if os.path.isfile(old) and name:
                stem, ext = os.path.splitext(re.sub(r"[^A-Za-z0-9._-]", "_", name))
                stem = re.sub(r"_\d+_[0-9A-Fa-f-]{36}$", "", stem)
                new, n = os.path.join(folder, stem + ext), 2
                while os.path.exists(new):
                    new, n = os.path.join(folder, f"{stem}-{n}{ext}"), n + 1
                os.rename(old, new)
PY

# Pictures of the Watch app. A missing Watch simulator does not fail the run.
watch_pictures() {
    local app id watch mode
    app=$(find "$derived/Build/Products" -path '*-watchsimulator/*' -name 'PlatewiseWatch.app' | head -1)
    [ -n "$app" ] || return 1
    id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist") || return 1
    watch=$(xcrun simctl list devices available --json | python3 -c 'import json,sys
found=[(d["name"],d["udid"]) for r,l in json.load(sys.stdin)["devices"].items() if "watchOS" in r for d in l]
print(sorted(found, key=lambda x: ("Series" not in x[0], x[0]))[0][1])') || return 1
    mkdir -p "$out/watch"
    xcrun simctl bootstatus "$watch" -b || return 1
    xcrun simctl install "$watch" "$app" || return 1
    for mode in demo demo-workout fresh; do
        xcrun simctl terminate "$watch" "$id" >/dev/null 2>&1 || true
        xcrun simctl launch "$watch" "$id" "-$mode" >/dev/null || return 1
        sleep 12
        xcrun simctl io "$watch" screenshot "$out/watch/$mode.png" || return 1
    done
}
watch_pictures || echo "No Watch pictures (is the watchOS component installed?)."

echo "Pictures: $out/screenshots"
if [ "$status" -ne 0 ]; then
    echo "Screen tests failed. See $out/ui-tests.log" >&2
    exit "$status"
fi
echo "Done. Logic tests, build and screen tests passed."

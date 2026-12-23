#!/usr/bin/env bash
# Type-check the iPhone app, widgets and watch app on Linux against stubs/.
#   tools/check.sh [app|widgets|watch|uitests|all]      exit 0 = clean
#
# Passing here does NOT guarantee Xcode accepts it: stubs/ are hand-written declarations.
#
# Flags: DEBUG always; WATCH_STUB for the watch target.
# Conditional compilation (applied to a temporary copy; line numbers are unchanged):
#   os(iOS)      -> true for app/widgets, false for watch
#   os(watchOS)  -> true for watch only
#   canImport(X) -> not rewritten: each variant only has the modules that platform has
#                   (no ActivityKit/AudioToolbox on watch, no WatchKit on iPhone)
#   #Preview {}  -> blanked (the macro is not available, so previews are NOT checked)
#
# Safe to run concurrently: modules are cached by content hash under $PW_CHECK_CACHE
# (default /tmp/platewise-check), built under a lock and moved into place atomically.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${PW_CHECK_CACHE:-/tmp/platewise-check}"
export PATH="/home/claude/swift/usr/bin:$PATH"
command -v swiftc >/dev/null || { echo "swiftc not found" >&2; exit 2; }
mkdir -p "$CACHE"
WORK="$(mktemp -d "$CACHE/run.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

COMMON=(-swift-version 5 -parse-as-library -wmo -suppress-warnings -D DEBUG)

# Print only errors, mapping temporary paths back to the repo.
errors() { grep -E '(^|: )(error|fatal error):' "$1" | sed -e "s#$WORK/src/##g" -e "s#$ROOT/##g" | awk '!seen[$0]++'; }
report() { # logfile; PW_VERBOSE=1 prints the raw compiler output (with candidate notes)
    [ -n "${PW_VERBOSE:-}" ] && { sed -e "s#$WORK/src/##g" -e "s#$ROOT/##g" "$1"; return; }
    local out; out="$(errors "$1")"
    if grep -q 'unable to type-check' <<<"$out"; then out+=$'\n(hint: "unable to type-check" usually means a wrong label or type somewhere in that body; split it into smaller views to locate it)'; fi
    if [ -n "$out" ]; then echo "$out"; else echo "swiftc failed without a diagnostic:"; tail -20 "$1"; fi
}

prepare() { # dirs... : copy sources into $WORK/src with platform conditions rewritten
    python3 -I - "$ROOT" "$WORK/src" "$@" <<'PY'
import os, re, sys
root, out, dirs = sys.argv[1], sys.argv[2], sys.argv[3:]
def strip_previews(s):
    while True:
        m = re.search(r'^[ \t]*#Preview\b', s, re.M)
        if not m: return s
        i = s.find('{', m.end())
        if i < 0: return s
        depth, j = 0, i
        while j < len(s):
            depth += {'{': 1, '}': -1}.get(s[j], 0)
            if depth == 0: break
            j += 1
        s = s[:m.start()] + '\n' * s[m.start():j+1].count('\n') + s[j+1:]
for d in dirs:
    for base, subdirs, files in os.walk(os.path.join(root, d)):
        subdirs[:] = [x for x in subdirs if not x.startswith('.')]
        for f in files:
            if not f.endswith('.swift'): continue
            p = os.path.join(base, f)
            s = open(p, encoding='utf-8').read()
            s = re.sub(r'^([ \t]*#(?:if|elseif)\b.*)$', lambda m: m.group(1).replace('os(iOS)', '(!WATCH_STUB)').replace('os(watchOS)', 'WATCH_STUB'), s, flags=re.M)
            s = strip_previews(s)
            q = os.path.join(out, os.path.relpath(p, root))
            os.makedirs(os.path.dirname(q), exist_ok=True)
            open(q, 'w', encoding='utf-8').write(s)
PY
}

hash_of() { { swiftc --version 2>/dev/null; echo "$1"; cat "$0"; shift; find "$@" -name '*.swift' -type f -print0 | sort -z | xargs -0 sha256sum; } | sha256sum | cut -c1-16; }

# Build (or reuse) the stub modules + PlatewiseKit for a variant; sets MODS.
modules() { # ios|watch
    local variant="$1" flags=() key
    local mods=(FoundationShim CoreGraphics UniformTypeIdentifiers UIKit AppIntents SwiftUI Charts HealthKit WatchConnectivity UserNotifications AVFoundation)
    if [ "$variant" = watch ]; then flags=(-D WATCH_STUB); mods+=(WatchKit WidgetKit); else mods+=(ActivityKit WidgetKit AudioToolbox FoundationModels); fi
    key="$variant-$(hash_of "$variant" "$ROOT/stubs/Sources" "$ROOT/PlatewiseKit/Sources")"
    MODS="$CACHE/mods-$key"
    [ -f "$MODS/.done" ] && return 0
    (
        flock 9
        [ -f "$MODS/.done" ] && exit 0
        tmp="$WORK/mods"; rm -rf "$tmp"; mkdir -p "$tmp"
        for m in "${mods[@]}"; do
            swiftc "${COMMON[@]}" "${flags[@]}" -emit-module -module-name "$m" -emit-module-path "$tmp/$m.swiftmodule" \
                -I "$tmp" "$ROOT/stubs/Sources/$m"/*.swift >"$WORK/log" 2>&1 || { echo "stub module $m failed ($variant):"; report "$WORK/log"; exit 1; }
        done
        rm -rf "$WORK/src"; prepare PlatewiseKit/Sources
        # SwiftPM generates Bundle.module; declare it so the package compiles without SwiftPM.
        printf 'import Foundation\nextension Bundle { static var module: Bundle { .main } }\n' >"$WORK/bundle.swift"
        find "$WORK/src/PlatewiseKit" -name '*.swift' >"$WORK/kitfiles"
        mapfile -t kit <"$WORK/kitfiles"
        swiftc "${COMMON[@]}" "${flags[@]}" -emit-module -module-name PlatewiseKit -emit-module-path "$tmp/PlatewiseKit.swiftmodule" \
            -I "$tmp" "${kit[@]}" "$WORK/bundle.swift" >"$WORK/log" 2>&1 || { report "$WORK/log"; exit 1; }
        touch "$tmp/.done"; rm -rf "$MODS"; mv "$tmp" "$MODS"
        # drop caches not used for a day
        find "$CACHE" -maxdepth 1 -name 'mods-*' -mtime +0 ! -path "$MODS" -exec rm -rf {} + 2>/dev/null || true
    ) 9>"$CACHE/lock-$variant"
}

check() { # name variant dirs...
    local name="$1" variant="$2"; shift 2
    local dirs=() d flags=()
    for d in "$@"; do [ -d "$ROOT/$d" ] && dirs+=("$d"); done
    [ "$variant" = watch ] && flags=(-D WATCH_STUB)
    modules "$variant" || return 1
    rm -rf "$WORK/src"; mkdir -p "$WORK/src"
    prepare "${dirs[@]}"
    local files; mapfile -t files < <(find "$WORK/src" -name '*.swift' | sort)
    if [ "${#files[@]}" -eq 0 ]; then echo "$name: no sources yet"; return 0; fi
    if swiftc "${COMMON[@]}" "${flags[@]}" -typecheck -module-name "$name" -I "$MODS" "${files[@]}" >"$WORK/log" 2>&1; then
        echo "$name: ok (${#files[@]} files)"
    else
        report "$WORK/log"; echo "$name: FAILED"; return 1
    fi
}

# The screen tests only see XCTest, so they are checked against its stub alone.
check_uitests() {
    rm -rf "$WORK/src" "$WORK/xct"; mkdir -p "$WORK/src" "$WORK/xct"
    swiftc "${COMMON[@]}" -emit-module -module-name XCTest -emit-module-path "$WORK/xct/XCTest.swiftmodule" \
        "$ROOT/stubs/Sources/XCTest"/*.swift >"$WORK/log" 2>&1 || { report "$WORK/log"; echo "stub module XCTest failed"; return 1; }
    prepare UITests
    local files; mapfile -t files < <(find "$WORK/src" -name '*.swift' | sort)
    if swiftc "${COMMON[@]}" -typecheck -module-name PlatewiseUITests -I "$WORK/xct" "${files[@]}" >"$WORK/log" 2>&1; then
        echo "PlatewiseUITests: ok (${#files[@]} files)"
    else
        report "$WORK/log"; echo "PlatewiseUITests: FAILED"; return 1
    fi
}

status=0
case "${1:-all}" in
    app)     check PlatewiseApp ios App Shared || status=1 ;;
    widgets) check PlatewiseWidgets ios Widgets Shared || status=1 ;;
    watch)   check PlatewiseWatch watch Watch || status=1 ;;
    uitests) check_uitests || status=1 ;;
    all)     check PlatewiseApp ios App Shared || status=1
             check PlatewiseWidgets ios Widgets Shared || status=1
             check PlatewiseWatch watch Watch || status=1
             check_uitests || status=1 ;;
    *)       echo "usage: $0 [app|widgets|watch|uitests|all]" >&2; exit 2 ;;
esac
exit $status

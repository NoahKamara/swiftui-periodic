#!/usr/bin/env bash
# Builds the PeriodicBench fixture in release, runs its scenarios on macOS and
# the iOS Simulator, and writes results to Benchmarks/results/<label>-<platform>.json.
#
# Usage: Benchmarks/bench.sh <label> [--vs <previous-label>] [macos] [ios]
#
# Builds are kept per label. With --vs, the previous label's build runs
# alternately with the new one, so background load affects both equally; its
# results are written as "<previous>@<label>". Compare with:
#   Benchmarks/compare.py <previous>@<label> <label>
#
#   RUNS=3                     launches per build and platform; metrics are medians across launches
#   SIMULATOR="iPhone 18 Pro"  simulator to run on
set -euo pipefail

label=${1:?usage: bench.sh <label> [--vs <previous-label>] [macos] [ios]}
shift
previous=
if [[ ${1:-} == --vs ]]; then
    previous=${2:?--vs needs a label}
    shift 2
fi
platforms=${*:-macos ios}

here=$(cd "$(dirname "$0")" && pwd)
fixture="$here/PeriodicBench"
results="$here/results"
builds=/tmp/periodic-bench-builds
derived=/tmp/periodic-bench-dd
simulator=${SIMULATOR:-iPhone 18 Pro}
runs=${RUNS:-3}
mkdir -p "$results/raw"

bundle_id() { echo "dev.periodic.bench.$(echo "$1" | tr -cd '[:alnum:]')"; }

extract() { # log -> json file
    grep '^BENCH_RESULT ' "$1" | tail -1 | sed 's/^BENCH_RESULT //' > "$2"
    [[ -s "$2" ]] || { echo "no result in $1" >&2; cat "$1" >&2; exit 1; }
}

# Merges per-launch results into one file: each metric is the median across launches.
aggregate() { # result-label platform
    python3 - "$results/$1-$2.json" "$results"/raw/"$1-$2"-*.json <<'PY'
import json, statistics, sys
out, files = sys.argv[1], sys.argv[2:]
reports = [json.load(open(f)) for f in files]
merged = dict(reports[0], runs=len(reports))
for name, scenario in reports[0]["scenarios"].items():
    merged["scenarios"][name] = {
        key: statistics.median(r["scenarios"][name][key] for r in reports)
        if isinstance(value, (int, float)) else value
        for key, value in scenario.items()
    }
json.dump(merged, open(out, "w"), sort_keys=True, indent=1)
print(f"wrote {out} ({len(reports)} runs)")
PY
}

simulator_udid() {
    xcrun simctl list devices available -j | python3 -c "
import json, sys
for runtime, devices in sorted(json.load(sys.stdin)['devices'].items(), reverse=True):
    for d in devices:
        if d['name'] == sys.argv[1]: print(d['udid']); sys.exit()
" "$simulator"
}

build_macos() {
    swift build -c release --package-path "$fixture" 2>&1 | grep -E 'error' || true
    mkdir -p "$builds/$label"
    cp "$fixture/.build/release/PeriodicBench" "$builds/$label/PeriodicBench"
}

build_ios() {
    (cd "$fixture" && xcodebuild -scheme PeriodicBench -configuration Release \
        -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" build -quiet 2>/dev/null) || true

    # Wrap the SwiftPM executable in a minimal app bundle, one bundle id per label.
    local app="$builds/$label/PeriodicBench.app"
    rm -rf "$app" && mkdir -p "$app"
    cp "$derived/Build/Products/Release-iphonesimulator/PeriodicBench" "$app/"
    cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$(bundle_id "$label")</string>
  <key>CFBundleExecutable</key><string>PeriodicBench</string>
  <key>CFBundleName</key><string>PeriodicBench</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
  <key>MinimumOSVersion</key><string>18.0</string>
  <key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array>
  <key>UILaunchScreen</key><dict/>
  <key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><true/></dict>
</dict></plist>
PLIST
    codesign --force --sign - "$app" >/dev/null 2>&1
}

launch_macos() { # build-label log
    "$builds/$1/PeriodicBench" -bench > "$2" 2>&1
}

launch_ios() { # build-label log
    xcrun simctl launch --console-pty --terminate-running-process "$udid" "$(bundle_id "$1")" -bench > "$2" 2>&1
}

prepare_ios() {
    udid=$(simulator_udid)
    [[ -n "$udid" ]] || { echo "simulator '$simulator' not found" >&2; exit 1; }
    if xcrun simctl boot "$udid" 2>/dev/null; then
        xcrun simctl bootstatus "$udid" >/dev/null
        sleep 30  # let first-boot daemons calm down
    fi
    for build in $previous $label; do
        xcrun simctl install "$udid" "$builds/$build/PeriodicBench.app"
    done
}

for platform in $platforms; do
    echo "== $platform"
    if [[ -n "$previous" && ! -e "$builds/$previous" ]]; then
        echo "no build for '$previous' in $builds" >&2; exit 1
    fi
    "build_$platform"
    [[ $platform == ios ]] && prepare_ios
    rm -f "$results"/raw/"$label-$platform"-*.json "$results"/raw/"$previous@$label-$platform"-*.json
    log=$(mktemp)
    for run in $(seq "$runs"); do
        if [[ -n "$previous" ]]; then
            "launch_$platform" "$previous" "$log"
            extract "$log" "$results/raw/$previous@$label-$platform-$run.json"
        fi
        "launch_$platform" "$label" "$log"
        extract "$log" "$results/raw/$label-$platform-$run.json"
    done
    [[ -n "$previous" ]] && aggregate "$previous@$label" "$platform"
    aggregate "$label" "$platform"
done

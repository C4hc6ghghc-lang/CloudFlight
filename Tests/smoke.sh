#!/usr/bin/env bash
set -euo pipefail
id=com.c4hc6ghghclang.cloudflight
udid=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
devices=json.load(sys.stdin)["devices"]
phones=[d for runtime, group in devices.items() if "iOS-26" in runtime for d in group if d["name"].startswith("iPhone")]
print(next((d["udid"] for d in phones if d["name"]=="iPhone 17"), phones[0]["udid"]))')
xcrun simctl boot "$udid"
bash build.sh iphonesimulator
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" build/Simulator/CloudFlight.app
capture() {
  local name="$1"
  shift
  xcrun simctl launch --terminate-running-process "$udid" "$id" "$@"
  sleep 10
  xcrun simctl io "$udid" screenshot "build/$name.png"
  xcrun simctl terminate "$udid" "$id"
}
capture Boarding
capture Glass -demoGlass
capture Flying -demoFlight

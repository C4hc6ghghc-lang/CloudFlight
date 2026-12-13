#!/usr/bin/env bash
set -euo pipefail
id=com.c4hc6ghghclang.cloudflight
sim() {
  echo "Simulator: $*" >&2
  python3 - "$@" <<'PY'
import subprocess, sys
limit = 240 if sys.argv[1] in ("bootstatus", "install") else 100
subprocess.run(["xcrun", "simctl", *sys.argv[1:]], check=True, timeout=limit)
PY
}
bash build.sh iphonesimulator
sim list devices available -j >build/phones.json
udid=$(python3 - <<'PY'
import json
with open("build/phones.json") as f:
    devices = json.load(f)["devices"]
runtimes = sorted((r for r in devices if "iOS-26" in r), reverse=True)
phones = [d for r in runtimes for d in devices[r] if d["name"].startswith("iPhone")]
phone = next((d for d in phones if d["name"]=="iPhone 17"), phones[0])
print(phone["udid"])
PY
)
sim bootstatus "$udid" -b
sim install "$udid" build/Simulator/CloudFlight.app
capture() {
  local name="$1"
  shift
  sim launch "$udid" "$id" -AppleLanguages '(zh-Hans)' -AppleLocale zh_CN "$@"
  sleep 12
  for attempt in 1 2 3 4; do
    sim io "$udid" screenshot "build/$name.png"
    # A blank launch screen with only the status bar is about 70 KB on this device.
    if [[ $(stat -f %z "build/$name.png") -gt 180000 ]]; then break; fi
    echo "Still waiting for the first rendered frame of $name"
    sleep 9
  done
  test "$(stat -f %z "build/$name.png")" -gt 180000
  sim terminate "$udid" "$id"
}
capture Boarding
container=$(xcrun simctl get_app_container "$udid" "$id" data)
if [[ -f "$container/Documents/shader-error.txt" ]]; then
  cat "$container/Documents/shader-error.txt"
  exit 1
fi
capture Window -demoWindow
capture Route -demoRoute
capture Flying -demoFlight
capture Map -demoMap
capture Satellite -demoSatellite
capture Ticket -demoPass
capture Collection -demoShelf
capture Glass -demoGlass
sim shutdown "$udid"

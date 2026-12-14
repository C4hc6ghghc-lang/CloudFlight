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
sim bootstatus "$udid" -b &
boot=$!
bash build.sh iphonesimulator
wait "$boot"
sim install "$udid" build/Simulator/CloudFlight.app
capture() {
  local name="$1"
  shift
  sim launch "$udid" "$id" -AppleLanguages '(zh-Hans)' -AppleLocale zh_CN "$@"
  sleep 8
  for attempt in 1 2 3 4; do
    sim io "$udid" screenshot "build/$name.png"
    if python3 Tests/frame.py "build/$name.png"; then break; fi
    echo "Still waiting for the first rendered frame of $name"
    sleep 9
  done
  python3 Tests/frame.py "build/$name.png"
  if [[ "$name" == Window ]]; then
    sleep 4
    sim io "$udid" screenshot build/WindowLater.png
    xcrun swift Tests/Motion.swift build/Window.png build/WindowLater.png
  fi
  sim terminate "$udid" "$id"
}
capture Boarding
container=$(xcrun simctl get_app_container "$udid" "$id" data)
if [[ -f "$container/Documents/shader-error.txt" ]]; then
  cat "$container/Documents/shader-error.txt"
  exit 1
fi
capture Day -demoDay
capture Window -demoWindow -demoDay
capture Schedule -demoSchedule
capture CheckIn -demoCheck -trip -demoDay
capture Waiting -demoWait -trip
capture Route -demoRoute
# Probe the public parsers when the runner can reach the same dated public pages.
curl -fsSL --max-time 12 'https://www.flightsfrom.com/PVG/departures?departureDate=2026-12-15' -o "$container/Documents/board.html" || true
curl -fsSL --max-time 12 'https://www.flightroutes.com/PVG-JFK' -o "$container/Documents/history.html" || true
capture Flying -demoFlight -trip
cat "$container/Documents/source-check.txt"
capture Map -demoMap -trip -demoDay
capture NightMap -trip
capture Satellite -demoSatellite -trip
capture Ticket -demoPass -trip
capture Collection -demoShelf
capture Passport -demoPassport
capture Glass -demoGlass
sim shutdown "$udid"

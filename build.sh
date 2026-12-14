#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
sdk="${1:-iphoneos}"
mkdir -p build
cc Tests/clock.c -lm -o build/test-clock
build/test-clock
case "$sdk" in
  iphoneos) app=build/Payload/CloudFlight.app; target=arm64-apple-ios16.0 ;;
  iphonesimulator) app=build/Simulator/CloudFlight.app; target=$(uname -m)-apple-ios16.0-simulator ;;
  *) exit 2 ;;
esac
rm -rf "$app"
mkdir -p "$app"
cp App/Info.plist Resources/{PrivacyInfo.xcprivacy,Outside.metal,Examples.tsv,Examples.json,Runways.tsv,Zones.txt,Airports.tsv} Resources/*.mp4 "$app"
for scale in 2 3; do
  size=$((60*scale))
  dest="$app/Icon60@${scale}x.png"
  if [[ $(uname) == Darwin ]]; then
    sips -z "$size" "$size" Resources/Icon.png --out "$dest" >/dev/null
  else
    convert Resources/Icon.png -resize "${size}x${size}" "$dest"
  fi
done
flags=(-target "$target" -O2 -fobjc-arc -Wall -Wno-deprecated-declarations)
libs=(-framework Metal -framework MetalKit -framework MapKit -framework CoreLocation -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics -framework AVFoundation -framework UserNotifications)
if [[ $(uname) == Darwin ]]; then
  xcodebuild -version
  platform=iPhoneOS
  if [[ "$sdk" == iphonesimulator ]]; then platform=iPhoneSimulator; fi
  plutil -insert CFBundleSupportedPlatforms -json "[\"$platform\"]" "$app/Info.plist"
  plutil -insert DTPlatformName -string "$sdk" "$app/Info.plist"
  source Native/link.sh
  plutil -lint "$app/Info.plist" "$app/PrivacyInfo.xcprivacy"
else
  : "${SDK:?Provide an iPhoneOS 16.5 SDK path}"
  mkdir -p build/objects
  objects=()
  for f in App/*.m; do
    object="build/objects/$(basename "$f" .m).o"
    clang-19 "${flags[@]}" -isysroot "$SDK" -c "$f" -o "$object"
    objects+=("$object")
  done
  ld64.lld-19 -arch arm64 -platform_version ios 16.0 16.5 -syslibroot "$SDK" "${libs[@]}" -lSystem -lobjc -o "$app/CloudFlight" "${objects[@]}"
fi
file "$app/CloudFlight"
if [[ "$sdk" == iphoneos ]]; then
  (
    cd build
    rm -f CloudFlight-unsigned.ipa CloudFlight-Lite.ipa
    zip -q -r CloudFlight-unsigned.ipa Payload
    zip -q -r CloudFlight-Lite.ipa Payload -x 'Payload/CloudFlight.app/PlugIns/*'
    shasum -a 256 CloudFlight-unsigned.ipa CloudFlight-Lite.ipa
  )
  python3 Tests/package.py
else
  codesign --force --sign - "$app"
fi

#!/usr/bin/env bash
# Called by build.sh with the same SDK and architecture as the Objective-C app.
set -euo pipefail
swift=(xcrun --sdk "$sdk" swiftc -parse-as-library -swift-version 5 -O -sdk "$(xcrun --sdk "$sdk" --show-sdk-path)")
for ext in CloudIsland CloudShield; do
  dir="$app/PlugIns/$ext.appex"
  mkdir -p "$dir"
  python3 Native/manifest.py "$app" "$ext"
  ex_target="$target"
  echo "Linking $ext for $target"
  sources=(Native/Monitor.swift -Xlinker -e -Xlinker _NSExtensionMain)
  if [[ $ext == CloudIsland ]]; then
    sources=(Native/RouteState.swift Native/Island.swift)
    ex_target="${target/16.0/16.2}"
  fi
  "${swift[@]}" -target "$ex_target" -application-extension -module-name "$ext" "${sources[@]}" -o "$dir/$ext"
  if [[ $sdk == iphonesimulator ]]; then codesign --force --sign - "$dir"; fi
done
mkdir -p "build/$sdk"
objects=()
for file in App/*.m; do
  object="build/$sdk/$(basename "$file" .m).o"
  xcrun --sdk "$sdk" clang "${flags[@]}" -isysroot "$(xcrun --sdk "$sdk" --show-sdk-path)" -c "$file" -o "$object"
  objects+=("$object")
done
"${swift[@]}" -target "$target" -module-name CloudFlight Native/RouteState.swift Native/Services.swift "${objects[@]}" "${libs[@]}" -o "$app/CloudFlight"

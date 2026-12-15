#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out
temp=$(mktemp -d out/build.XXXXXXXX)
trap 'rm -r "$temp"' EXIT
bundle="$temp/Buddy Voice.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" "$temp/Buddy.iconset"
cp Info.plist "$bundle/Contents/Info.plist"
cp ../LICENSE "$bundle/Contents/Resources/LICENSE"
plutil -lint "$bundle/Contents/Info.plist"
swift Tools/Icon.swift "$temp/Buddy.iconset"
iconutil -c icns "$temp/Buddy.iconset" -o "$bundle/Contents/Resources/Buddy.icns"
for arch in arm64 x86_64; do
    swiftc -swift-version 5 -target "$arch-apple-macosx26.0" -parse-as-library -warnings-as-errors -O Sources/*.swift -o "$temp/$arch"
done
lipo -create "$temp/arm64" "$temp/x86_64" -output "$bundle/Contents/MacOS/BuddyVoice"
args=(--sign "${BUDDY_SIGN_IDENTITY:--}" --options runtime)
if [[ "${BUDDY_SIGN_IDENTITY:--}" != "-" ]]; then args+=(--timestamp); fi
codesign "${args[@]}" "$bundle"
codesign --verify --strict --verbose=2 "$bundle"
if [[ -e "out/Buddy Voice.app" ]]; then mv "out/Buddy Voice.app" "$temp/previous.app"; fi
mv "$bundle" out/

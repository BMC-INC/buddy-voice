#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="out/Buddy Voice.app"
mkdir -p "$bundle/Contents/MacOS"
cp Info.plist "$bundle/Contents/Info.plist"
plutil -lint "$bundle/Contents/Info.plist"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
for arch in arm64 x86_64; do
    swiftc -swift-version 5 -target "$arch-apple-macosx26.0" -parse-as-library -warnings-as-errors -O Sources/*.swift -o "$temp/$arch"
done
lipo -create "$temp/arm64" "$temp/x86_64" -output "$bundle/Contents/MacOS/BuddyVoice"
codesign --force --sign "${BUDDY_SIGN_IDENTITY:--}" "$bundle"
codesign --verify --strict --verbose=2 "$bundle"

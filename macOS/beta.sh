#!/bin/bash
# Package an already signed app without changing it or the stable release gate.
set -euo pipefail
cd "$(dirname "$0")"
: "${BUDDY_SIGN_IDENTITY:?Specify a Developer ID Application certificate}"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
app="out/preview-$version/Buddy Voice.app"
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
codesign --verify --deep --strict -R='anchor apple generic and identifier "local.buddyvoice.skydive" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
team=$(codesign -dv --verbose=4 "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ "$team" =~ ^[A-Z0-9]{10}$ ]]
lipo "$app/Contents/MacOS/BuddyVoice" -verify_arch arm64 x86_64
temp=$(mktemp -d out/beta-stage.XXXXXXXX)
trap 'rm -r "$temp"' EXIT
mkdir "$temp/image"
ditto --norsrc "$app" "$temp/image/Buddy Voice.app"
cp BETA.txt "$temp/image/Read Me.txt"
ln -s /Applications "$temp/image/Applications"
codesign --verify --strict "$temp/image/Buddy Voice.app"
name="Buddy-Voice-$version-beta.dmg"
hdiutil create -quiet -srcfolder "$temp/image" -volname "Buddy Voice Beta" -format UDZO "$temp/$name"
codesign --sign "$BUDDY_SIGN_IDENTITY" --timestamp "$temp/$name"
codesign --verify --strict -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists" "$temp/$name"
hdiutil verify -quiet "$temp/$name"
(cd "$temp" && shasum -a 256 "$name" > "$name.sha256" && shasum -a 256 -c "$name.sha256")
mkdir -p "out/beta-$version"
mv "$temp/$name" "$temp/$name.sha256" "out/beta-$version/"

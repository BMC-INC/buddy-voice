#!/bin/bash
# Preview packages stay separate from artifacts eligible for distribution.
set -euo pipefail
cd "$(dirname "$0")"
mode=${1:-preview}
case "$mode" in
    preview) ;;
    release)
        : "${BUDDY_SIGN_IDENTITY:?Set a Developer ID Application identity}"
        : "${BUDDY_NOTARY_PROFILE:?Set a notarytool Keychain profile}"
        xcrun notarytool history -p "$BUDDY_NOTARY_PROFILE" -f json >/dev/null
        ;;
    *) echo "Usage: $0 [preview|release]" >&2; exit 2 ;;
esac
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
./build.sh
temp=$(mktemp -d out/package.XXXXXXXX)
trap 'rm -r "$temp"' EXIT
mkdir "$temp/image" "$temp/files"
app="$temp/image/Buddy Voice.app"
ditto "out/Buddy Voice.app" "$app"
notarize() {
    local file=$1 ticket=$2
    xcrun notarytool submit "$file" --keychain-profile "$BUDDY_NOTARY_PROFILE" --wait --timeout 30m --output-format json > "$temp/result.json" || { cat "$temp/result.json"; return 1; }
    cat "$temp/result.json"
    [[ $(plutil -extract status raw "$temp/result.json") == Accepted ]] || return 1
    xcrun stapler staple "$ticket"
    xcrun stapler validate "$ticket"
}
if [[ "$mode" == release ]]; then
    codesign -dv --verbose=4 "$app" 2>&1 | grep '^Authority=Developer ID Application:'
    ditto -c -k --keepParent "$app" "$temp/submission.zip"
    notarize "$temp/submission.zip" "$app"
    spctl --assess --type execute -vv "$app"
    syspolicy_check distribution "$app"
else
    echo "Private preview only. These artifacts have not been notarized." > "$temp/image/LOCAL PREVIEW.txt"
fi
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" "$temp/files/Buddy-Voice.zip"
ln -s /Applications "$temp/image/Applications"
dmg="$temp/files/Buddy-Voice.dmg"
hdiutil create -quiet -srcfolder "$temp/image" -volname "Buddy Voice" -format UDZO "$dmg"
if [[ "${BUDDY_SIGN_IDENTITY:--}" != "-" ]]; then
    codesign --sign "$BUDDY_SIGN_IDENTITY" --timestamp "$dmg"
    codesign --verify --strict "$dmg"
fi
if [[ "$mode" == release ]]; then
    notarize "$dmg" "$dmg"
    spctl --assess --type open --context context:primary-signature -vv "$dmg"
fi
hdiutil verify -quiet "$dmg"
ditto -x -k "$temp/files/Buddy-Voice.zip" "$temp/unpacked"
codesign --verify --strict "$temp/unpacked/Buddy Voice.app"
(cd "$temp/files" && shasum -a 256 Buddy-Voice.{dmg,zip} > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
mv "$app" "$temp/files/"
out="out/$mode-$version"
if [[ -e "$out" ]]; then mv "$out" "$temp/old"; fi
mv "$temp/files" "$out"
echo "Created $out"

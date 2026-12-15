#!/bin/bash
# Install a locally compiled copy. No admin privileges or remote scripts.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(sw_vers -productVersion | cut -d. -f1) -lt 26 ]]; then
    echo "Buddy Voice requires macOS 26 or later." >&2
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "Run xcode-select --install, finish Apple's installation, then try again." >&2
    exit 1
fi
if pgrep -x -u "$(id -u)" BuddyVoice >/dev/null; then
    echo "Quit Buddy Voice from the waveform menu and try again." >&2
    exit 1
fi
target="$HOME/Applications/Buddy Voice.app"
mkdir -p "$HOME/Applications"
if [[ -L "$target" ]] || { [[ -e "$target" ]] && [[ $(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist") != local.buddyvoice.skydive ]]; }; then
    echo "Another item occupies $target. Move it before installing." >&2
    exit 1
fi
bash ./build.sh
stage=$(mktemp -d "$HOME/Applications/.buddy-install.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
ditto "out/Buddy Voice.app" "$stage/Buddy Voice.app"
codesign --verify --strict "$stage/Buddy Voice.app"
backup=""
if [[ -e "$target" ]]; then
    backup=$(mktemp -d "$HOME/Applications/.buddy-previous.XXXXXXXX")
    mv "$target" "$backup/"
    echo "Previous version saved in $backup"
fi
if ! mv "$stage/Buddy Voice.app" "$target"; then
    if [[ -n "$backup" ]]; then mv "$backup/Buddy Voice.app" "$target"; fi
    exit 1
fi
echo "Installed $target"
open "$target"

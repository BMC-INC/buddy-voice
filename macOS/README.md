# Buddy Voice for Skydive · 1.1.0

**Give your Mac a voice.** This free, independent menu-bar app reads short, centered Skydive replies aloud using Apple's installed voices. It runs locally. No Buddy account, API key, cloud voice plan, Node, Python or additional model calls.

<img src="../demo/buddy-mac.png" width="355" alt="Buddy Voice menu with Ava Premium, speed, Preview and the Skydive reading switch off">

The picture shows the native panel with an optional Apple voice already installed. Voice availability varies by Mac.

## Install the Mac beta

1. [Download Buddy Voice 1.1.0 beta](https://github.com/BMC-INC/buddy-voice/releases/download/macos-1.1.0/Buddy-Voice-1.1.0-beta.dmg) from [GitHub Releases](https://github.com/BMC-INC/buddy-voice/releases/tag/macos-1.1.0). Quit an older copy first.
2. Double-click the DMG. Drag **Buddy Voice** into **Applications**, eject the disk image and open Buddy Voice from Applications. No Terminal needed.
3. Click the waveform in your menu bar and choose **Preview**. You can keep Skydive closed until you like the voice. See [First minute](#first-minute) for setup.

**Before opening** · This Developer ID signed beta has no Apple notarization. If macOS cannot verify the app, stop unless you trust the source. After trying to open it, you may see **System Settings → Privacy & Security → Open Anyway** for this app. [Apple explains the risks and this option](https://support.apple.com/en-us/102445). Managed Macs may block it. Never disable Gatekeeper or override a malware or damage warning.

Requires macOS 26. The app includes both Intel and Apple silicon code. Hardware testing to date was on Intel. For a browser preview, [play the demo](https://bmc-inc.github.io/buddy-voice/#demo).

## Build from source

Only the optional source build needs Apple's Command Line Tools 26 or Xcode 26. For automatic reading use Skydive with English controls.

1. If you haven't installed Apple's tools, run `xcode-select --install` in Terminal and finish the [Apple installation](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/).
2. Quit an older copy of Buddy Voice. Paste this command in Terminal. First builds can take several minutes. The command downloads this version, builds both Mac architectures, installs in your own Applications folder and opens the app.

```sh
work=$(mktemp -d) && git clone --quiet --depth 1 --branch macos-1.1.0 https://github.com/BMC-INC/buddy-voice.git "$work/buddy" && "$work/buddy/macOS/install.sh"
```

If you've downloaded and extracted the [Mac source archive](https://github.com/BMC-INC/buddy-voice/releases/tag/macos-1.1.0), run `bash macOS/install.sh` from the extracted folder instead. Review the [installer](install.sh) and [build script](build.sh) first. No administrator access is needed to install Buddy. Keep macOS security checks enabled.

## First minute

1. Click **Preview** while Skydive is closed. Pick a voice and adjust speed. For more voices, use System Settings → Accessibility → Read & Speak, download a voice from Apple and reopen Buddy. The app never changes the system voice.
2. Turn on **Read Skydive replies**. Allow Accessibility for Skydive's controls, then Screen Recording for local text recognition. Click the waveform again after each step. Reopen Buddy if macOS asks. Only Buddy and Skydive need to be running. Terminal can close.
3. Ask Skydive for a short sentence. An answer already on screen at startup is available through **Read last reply**. New stable replies play automatically. The trash button clears replay. Turning reading off clears detection state too.
4. **Resume listening after speech** starts off. Enable it for hands-free follow-ups. Buddy can restart listening only after it stopped voice in the same session and speech finished. Stop or quit cancels a pending restart. Stopping Buddy does not end Skydive.

**Manage usage.** Background listening counts toward [Skydive usage](https://learn.chatgpt.com/docs/features/skydive). End the session when done. For typed requests with spoken answers, choose **Session → Stop Voice** in Skydive. Muting keeps a connection open and suppresses Buddy's automatic speech. Turning off automatic resume does not stop an already idle listening session.

## Troubleshooting and privacy

- Look for the waveform in the menu bar. A filled circle means reading is enabled. If the answer appeared before Buddy was ready, try **Read last reply**.
- A call, recording app, dictation or other active audio input can block or interrupt speech, including previews. Buddy checks Core Audio activity flags, never records microphone audio and never changes system volume. Voice control is limited to Skydive's Session menu.
- Buddy checks the running app's signature and uses Accessibility to validate controls. ScreenCaptureKit targets a single Skydive overlay. Vision runs on the Mac. Missing permissions, ambiguous controls or multiple matching windows prevent reading. Rebuilding can require fresh permissions.
- Text recognition can miss or misread fast, long, off-center, streaming or annotated responses. It cannot reliably identify secrets. Disable reading before sharing sensitive content. This is an independent integration based on observed UI, with no private session API.
- Only preferences are saved. Reply and recognition state stay in memory. No transcript, screenshot archive, audio recording, clipboard watcher, analytics or network client is included in the Mac reader. Skydive operates separately. The optional CLI has different API requirements.
- [Report an issue](https://github.com/BMC-INC/buddy-voice/issues) with macOS version and the panel status. Leave out private text and screenshots.

## Update, roll back or uninstall

For a DMG upgrade, quit Buddy and replace the copy in Applications. Keep a backup if you may need to roll back. The following backup behavior applies to the source installer. The installer prints the backup folder for an existing copy. To roll back, quit, move the newer app to Trash and move the earlier app back to `~/Applications`. If needed, regrant access to the restored app. To uninstall, quit Buddy, move it and any backup copies to Trash, revoke its two permissions under Privacy & Security and optionally run `defaults delete local.buddyvoice.skydive` to clear preferences.

## Development

From the repository root run `macOS/test.sh` and `macOS/build.sh`. The universal, ad hoc signed result is `macOS/out/Buddy Voice.app`. See [packaging and verification](DISTRIBUTION.md) and the [compatibility and expansion plan](ROADMAP.md).

With the menu app closed, run one of the following for an explicitly requested live check. The first uses the actual microphone handoff and may resume listening if enabled. The second starts the menu app with status messages. Neither logs the reply text.

```sh
"macOS/out/Buddy Voice.app/Contents/MacOS/BuddyVoice" --read-current
"macOS/out/Buddy Voice.app/Contents/MacOS/BuddyVoice" --status
```

Verify listening before the reply, idle input during speech and the chosen listening state after completion. Repeat with voice off and ensure it stays off. Stop Skydive before playback completes and verify Buddy does not reopen it. Automated checks require no live session.

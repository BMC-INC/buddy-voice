# Buddy Voice for Skydive

This experimental native menu-bar app reads short Skydive answers aloud using an installed macOS voice. It needs macOS 26, an English Skydive interface, and an active Skydive session. It runs independently of the CLI and editor extension.

## Try it locally

With Xcode 26 installed, run these commands from the repository root.

```sh
macOS/test.sh
macOS/build.sh
open "macOS/out/Buddy Voice.app"
```

Click the waveform in the menu bar. Use **Allow access** to grant Accessibility and Screen Recording in System Settings, then reopen Buddy if macOS requests it. The build script signs the local bundle ad hoc. Rebuilding can require permission again. You can set BUDDY_SIGN_IDENTITY to your own signing identity for a consistent signature.

1. Open Skydive and ask for a short, one-sentence answer.
2. Wait for Buddy to finish before speaking again. The initial visible answer is available through **Read last reply**. Buddy automatically reads new stable text.
3. Pick a voice, stop playback or turn off reading from the waveform menu. Quit Buddy before rebuilding.

## Voice and privacy

When Skydive is listening, Buddy selects **Stop Voice**, waits for macOS audio input to stay idle for half a second, speaks locally and waits for the speech completion callback and a short output delay. It selects **Start Voice** only if it stopped voice and can still identify the same active launcher and overlay. The voice connection is interrupted. A manual mute suppresses playback. For spoken answers to typed requests, choose **Session → Stop Voice** in Skydive. This keeps the microphone off without muting Buddy. A typed session with voice off stays off. Stop, quit, unavailable controls, other active audio inputs and playback failures may leave voice off. Check Skydive's microphone before continuing. The app never changes the system microphone or volume.

Buddy verifies Skydive's code signature and uses Accessibility for its Session menu and microphone controls. ScreenCaptureKit targets a single Skydive overlay window. Apple Vision reads its text on device. Buddy keeps the latest answer and detection state in memory. It saves the voice choice but no screenshots, transcripts or audio files. It makes no network or model calls. Skydive's own usage rules still apply when listening resumes.

## Limits and checks

The app uses observed window and control names. It relies on the upper, centered reply layout and may skip or misread short-lived, long, off-center or annotated replies. Avoid sensitive content in shared spaces. A Skydive update can change these controls or layout. Detection uses the launcher and overlay identity, not a private session API.

With the menu app closed, you can test a visible answer once, or run the menu app with status messages. Neither mode prints answer text.

```sh
"macOS/out/Buddy Voice.app/Contents/MacOS/BuddyVoice" --read-current
"macOS/out/Buddy Voice.app/Contents/MacOS/BuddyVoice" --status
```

For a live check, verify listening before the reply, idle input during speech and listening after completion. Repeat with voice off and ensure it stays off. Stop Skydive before playback completes and verify Buddy does not reopen it. The automated checks use synthetic input and require no microphone, session or account.

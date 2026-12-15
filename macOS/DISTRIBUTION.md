# Mac distribution

The source preview is independent of the Node package versions. Use a `macos-X.Y.Z` tag on the reviewed commit, matching Info.plist. Never use the npm and VSIX workflow's `v*` tags for a Mac release.

## Source release

Run the native checks, Swift lint, universal build, CLI and extension tests and packaging before review. Verify the merged commit and export the Mac source with the license. Replace the version only when cutting a new release.

```sh
version=1.1.0
git archive --format=zip --prefix="Buddy-Voice-$version/" -o "macOS/out/Buddy-Voice-$version-source.zip" HEAD LICENSE macOS demo/buddy-mac.png
(cd macOS/out && shasum -a 256 "Buddy-Voice-$version-source.zip" > SHA256SUMS)
```

Check the extracted installer using a fresh user folder. Publish the archive and checksum as a source preview. The GitHub release page also supplies the repository source. Never attach preview binaries.

## Local packages

Run `macOS/package.sh preview` to create a private preview in `macOS/out/preview-1.1.0/`. Set BUDDY_SIGN_IDENTITY to an available Developer ID Application identity for timestamped signing. Without it, builds use ad hoc signatures. Every app build uses hardened runtime. A signed preview has no notarization ticket.

## Opt-in signed beta

For an explicitly approved unnotarized beta, use a Developer ID signed preview built from the release tag. Run `macOS/beta.sh` with the same BUDDY_SIGN_IDENTITY. This packages the unchanged signed app, an Applications shortcut and the beta notice. It checks the architecture pair, signing team and archive integrity. Test a mounted copy, compare it to the source bundle, verify the signature and checksum, and review the contents for private files. Expect Gatekeeper to flag missing notarization.

Only distribute the versioned beta DMG and matching SHA-256 sidecar from `macOS/out/beta-1.1.0/` as a GitHub prerelease. Disclose missing notarization beside the download. Do not publish the private preview archives or describe the beta as Gatekeeper-approved. Keep the stable release gate below separate.

## Stable binary gate

Use an authorized Developer ID Application certificate with private key, Xcode and a working Apple notary service profile. Configure credentials privately with `xcrun notarytool store-credentials BuddyVoice`. The scripts read a profile name, never a password. From the reviewed commit, with the certificate name in BUDDY_SIGN_IDENTITY, run the following.

```sh
export BUDDY_SIGN_IDENTITY
BUDDY_NOTARY_PROFILE=BuddyVoice macOS/package.sh release
```

This checks profile access, builds both architectures, verifies the Developer ID signature, submits the zipped app to Apple, requires acceptance, staples the app, checks Gatekeeper and system policy, then creates a ZIP and signed DMG. The DMG gets separate notarization, stapling and assessment. Only a successful run emits the new release directory with the app and both archives plus SHA256SUMS. Check the build output for failure before using any directory from a prior run. Never publish a rejected build or distribute the contents of the preview folder.

Download both final archives on a clean Mac, verify `shasum -a 256 -c SHA256SUMS`, test Finder install from each, permissions, preview, opt-in reading and uninstall on both architectures. Publish only verified artifacts. Updates are manual. For rollback, withdraw affected assets, document the issue, and point to the last verified release or the source instructions. No updater or network listener ships.

## Dependency inventory

- Mac reader, icon renderer and checks use Swift, Foundation, AppKit, SwiftUI, Combine, ApplicationServices, Security, Core Audio, AVFoundation, CryptoKit, Vision and ScreenCaptureKit from Apple. No external runtime packages or bundled voice assets. The icon is drawn from repository source. The MIT license is included in the bundle and source archive.
- The separate Node CLI uses built-in modules, macOS speech and optional paid Anthropic requests for conversation. VS Code provides the editor API. The extension has no npm runtime dependencies. Development dependencies and their declared licenses are recorded in the root package lock. Neither package nor its build dependencies ship in the Mac app.
- No cloud voice, third-party model, hosted backend, payment processor, signing credential or analytics SDK ships in the app.

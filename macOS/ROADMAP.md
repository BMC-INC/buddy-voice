# Compatibility and release plan

## What works today

| Surface | Evidence | Limits |
| --- | --- | --- |
| Skydive with English controls | Native control and local OCR. Short replies and stop, speak, resume were observed during development on an Intel Mac running macOS 26. The release changes have offline regression coverage. | No fresh live session for this release. Streaming text, annotations and UI changes can cause misses. |
| Installed Apple voices | Local AVFoundation preview, including Ava Premium on the development Mac | Voice availability depends on installation. No voice assets are bundled. |
| Mac hardware | Universal arm64 and x86_64 build | Apple silicon device verification pending. Older operating systems unsupported. |
| Frostwig and Claude Code | Existing independent CLI and VS Code extension | CLI chat requires an Anthropic key. Editor detection depends on terminal events or a named companion log. |
| ChatGPT desktop outside Skydive, Claude desktop, Codex, Cursor, SovereignClaw, Terminal, iTerm, browsers, local models, PDF, Notes, Mail and TextEdit | No automatic Mac reader support claimed | Future opt-in sources. |

## What to build next

1. **Finish direct distribution.** Validate the Apple notary account and run the [release gates](DISTRIBUTION.md). Check clean install, upgrade, uninstall, first-run permissions, revocation, sleep, two displays, display scaling and short live responses on both architectures. Measure warm speech latency and idle overhead. Review a signed manual upgrade before considering Sparkle. Keep the source install available.
2. **Improve the local reader.** Add deterministic OCR fixtures for wrapping, movement, loading states, partial and repeated replies. Verify on-device with a short, explicitly budgeted session. Add pause, resume, skip, a local queue, accessible shortcuts, volume, per-app speed and voice settings. Never resume a microphone after an interruption.
3. **Read on demand.** Start with macOS Services, selected text and an explicit clipboard action. Test secure fields, payment and password manager exclusions, plain text normalization, character limits and local-only operation. Provide Shortcuts and a caller-validated local interface without an open network port.
4. **Expand sources one at a time.** Add Accessibility adapters before OCR, then scoped window and region selection. Verify each app in the matrix before advertising it. Keep voice controls specific to Skydive. Add source indicators, exclusions, immediate stop, configurable stream stabilization and optional filtering for code, links and terminal output.
5. **Add optional polish.** Test launch at login, VoiceOver, reduced motion and an optional floating Frostwig. Review licenses of engines, weights, individual voices and dependencies before offering optional local voice packs. Require integrity checks, uninstall and Apple voice fallback. Consider older macOS releases separately.
6. **Use demand to decide on paid features.** Start with the public repository, issue tracker and free local reader. Keep the GitHub Pages demo dedicated to the free project. Count actual requests for better voices before adding services. Review provider terms, pricing and privacy at that time. Model net revenue after fees, refunds, storage and inference with a 70% gross margin target. Avoid unlimited paid usage. Only then consider optional Keychain-backed user credentials, explicit consent, a separate private metered backend, spend limits, signed entitlements and billing in test mode. Require separate approval for any expense, live billing or deployment. Preserve unlimited local speech without an account.

No new service is required for the source preview. The free GitHub Pages demo has no billing system, cloud voice provider, model download or hosted account service in this release.

import AppKit
import Combine
import SwiftUI

struct Panel: View {
  @ObservedObject var model: Buddy
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack(spacing: 10) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text("Buddy Voice").font(.title3.bold())
          Text(model.status).foregroundStyle(.secondary).font(.callout)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        Button("Quit") {
          model.stop()
          NSApp.terminate(nil)
        }.buttonStyle(.plain)
      }
      Divider()
      Picker("Voice", selection: $model.voice) {
        ForEach(model.voices, id: \.identifier) { item in
          Text("\(item.name) · \(item.language)").tag(item.identifier)
        }
      }.disabled(model.busy)
      HStack {
        Slider(value: $model.speed, in: 0.7...1.4, step: 0.1) { Text("Speed") }
        Text(String(format: "%.1f×", model.speed)).monospacedDigit().frame(width: 40)
      }.disabled(model.busy)
      if model.busy {
        Button {
          model.stop()
        } label: {
          Label("Stop speaking", systemImage: "stop.fill").frame(maxWidth: .infinity)
        }.controlSize(.large).buttonStyle(.borderedProminent).keyboardShortcut(.cancelAction)
      } else {
        HStack {
          Button {
            model.preview()
          } label: {
            Label("Preview", systemImage: "play.fill").frame(maxWidth: .infinity)
          }.buttonStyle(.borderedProminent).disabled(model.voice.isEmpty)
          if model.enabled && model.latest != nil {
            Button("Read last reply") { model.replay() }
            Button {
              model.forgetReply()
            } label: {
              Image(systemName: "trash")
            }.accessibilityLabel("Clear last reply")
          }
        }.controlSize(.large)
      }
      Divider()
      Toggle("Read Skydive replies", isOn: Binding(get: { model.enabled }, set: model.setEnabled))
        .toggleStyle(.switch)
      if model.enabled {
        if !model.accessibility || !model.screen {
          Text(
            model.accessibility
              ? "Allow Screen Recording to read the Skydive overlay on this Mac. Reopen Buddy if prompted."
              : "Allow Accessibility to check Skydive’s voice controls. Next, allow Screen Recording for on-device text recognition."
          )
          .font(.callout).fixedSize(horizontal: false, vertical: true)
          Button(model.accessibility ? "Allow Screen Recording…" : "Allow Accessibility…") {
            model.requestAccess()
          }
        } else {
          Toggle("Resume listening after speech", isOn: $model.restoreVoice).disabled(model.busy)
          Text(
            model.restoreVoice
              ? "Buddy only resumes a voice connection it stopped. Background listening uses Skydive credits."
              : "Buddy stops active voice before speaking and leaves it off. To type and listen, choose Session → Stop Voice in Skydive."
          )
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
      } else {
        Text(
          "Preview an installed voice with Skydive closed. Turn on reading for new, short replies."
        )
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      Label("On this Mac · No Buddy account or API key", systemImage: "lock.fill")
        .foregroundStyle(.secondary).font(.caption)
    }.padding(18).frame(width: 355)
  }
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
  private var subscriptions = Set<AnyCancellable>()
  let model = Buddy(diagnostic: CommandLine.arguments.contains("--status"))
  let panel = NSPopover()
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  func applicationDidFinishLaunching(_ notification: Notification) {
    item.button?.target = self
    item.button?.action = #selector(toggle)
    panel.contentViewController = NSHostingController(rootView: Panel(model: model))
    panel.behavior = .transient
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(sleeping),
      name: NSWorkspace.willSleepNotification, object: nil)
    model.$enabled.map { $0 ? "waveform.circle.fill" : "waveform" }
      .sink { [weak self] name in
        self?.item.button?.image = NSImage(
          systemSymbolName: name,
          accessibilityDescription: name == "waveform"
            ? "Buddy Voice, reading off" : "Buddy Voice, reading enabled")
      }.store(in: &subscriptions)
    toggle()
    Task { await model.monitor() }
  }
  @objc func sleeping() { model.clearSession() }
  @objc func toggle() {
    guard let button = item.button else { return }
    if panel.isShown {
      panel.performClose(nil)
    } else {
      panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
  }
  func applicationWillTerminate(_ notification: Notification) { model.stop() }
}

@main struct Startup {
  @MainActor static func main() {
    let app = NSApplication.shared
    guard
      NSRunningApplication.runningApplications(withBundleIdentifier: "local.buddyvoice.skydive")
        .allSatisfy({ $0.processIdentifier == ProcessInfo.processInfo.processIdentifier })
    else {
      print("Buddy Voice is already running.")
      exit(1)
    }
    if CommandLine.arguments.dropFirst().first == "--read-current" {
      Task { @MainActor in
        let success = await Buddy(diagnostic: true).readCurrent()
        exit(success ? 0 : 1)
      }
      app.run()
      return
    }
    let delegate = Delegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}

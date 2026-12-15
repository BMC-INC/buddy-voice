import AppKit
import SwiftUI

struct Panel: View {
  @ObservedObject var model: Buddy
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 10) {
        Image(systemName: model.busy ? "waveform" : "speaker.wave.2.fill")
          .font(.system(size: 17, weight: .medium))
          .foregroundStyle(.white).frame(width: 36, height: 36)
          .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 3) {
          Text("Buddy Voice").font(.headline)
          Text(model.status).foregroundStyle(.secondary).font(.callout)
        }
        Spacer()
        Button("Quit") {
          model.stop()
          NSApp.terminate(nil)
        }.buttonStyle(.plain)
      }
      Divider()
      Toggle("Read Skydive replies", isOn: Binding(get: { model.enabled }, set: model.setEnabled))
        .toggleStyle(.switch)
      if !model.access {
        Text(
          "Allow Accessibility to pause and restart Skydive voice, and Screen Recording to read its text overlay locally. Reopen Buddy after granting access."
        ).font(.callout).fixedSize(horizontal: false, vertical: true)
        Button("Allow access…") { model.requestAccess() }
      } else {
        Picker("Voice", selection: $model.voice) {
          ForEach(model.voices, id: \.identifier) { item in
            Text("\(item.name) · \(item.language)").tag(item.identifier)
          }
        }
        Button {
          model.busy ? model.stop() : model.replay()
        } label: {
          Label(
            model.busy ? "Stop" : "Read last reply",
            systemImage: model.busy ? "stop.fill" : "arrow.counterclockwise"
          )
          .frame(maxWidth: .infinity)
        }.controlSize(.large).disabled(!model.busy && (model.latest == nil || !model.enabled))
        Text("Listening pauses while Buddy speaks. Stop leaves voice off.").font(.caption)
          .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }.padding(18).frame(width: 335)
  }
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
  let model = Buddy(diagnostic: CommandLine.arguments.contains("--status"))
  let panel = NSPopover()
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  func applicationDidFinishLaunching(_ notification: Notification) {
    item.button?.image = NSImage(
      systemSymbolName: "waveform", accessibilityDescription: "Buddy Voice")
    item.button?.target = self
    item.button?.action = #selector(toggle)
    panel.contentViewController = NSHostingController(rootView: Panel(model: model))
    panel.behavior = .transient
    toggle()
    Task { await model.monitor() }
  }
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

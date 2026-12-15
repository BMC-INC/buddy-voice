import AppKit
import ApplicationServices

extension AXUIElement {
  func attribute(_ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, key as CFString, &result) == .success else {
      return nil
    }
    return result
  }
  func string(_ key: String) -> String? { attribute(key) as? String }
  func elements(_ key: String) -> [AXUIElement] { attribute(key) as? [AXUIElement] ?? [] }
  var children: [AXUIElement] { elements(kAXChildrenAttribute) }
  var role: String { string(kAXRoleAttribute) ?? "" }
  var title: String { string(kAXTitleAttribute) ?? "" }
  var enabled: Bool { (attribute(kAXEnabledAttribute) as? Bool) == true }
  var windows: [AXUIElement] { elements(kAXWindowsAttribute) }
  var windowSize: CGSize? {
    guard let value = attribute(kAXSizeAttribute), CFGetTypeID(value) == AXValueGetTypeID() else {
      return nil
    }
    var size = CGSize.zero
    guard AXValueGetValue(value as! AXValue, .cgSize, &size) else { return nil }
    return size
  }
  var menuBar: AXUIElement? {
    guard let result = attribute(kAXMenuBarAttribute), CFGetTypeID(result) == AXUIElementGetTypeID()
    else { return nil }
    return (result as! AXUIElement)
  }
}

enum Mic: Equatable {
  case off, muted, live

  static func resolve(menu: [String], buttons: Set<String>) -> Mic? {
    guard menu.contains("Stop Skydive"), buttons.contains("Stop Skydive") else { return nil }
    let actions = menu.filter { $0 == "Start Voice" || $0 == "Stop Voice" }
    // Compact Skydive exposes two buttons. One reports the microphone state,
    // the other may say Working. Only explicit mic states carry authority.
    var buttons = buttons
    if buttons.contains("Listening") { buttons.insert("Mute microphone") }
    if buttons.contains("Microphone muted") { buttons.insert("Unmute microphone") }
    let controls = buttons.intersection([
      "Speak to Skydive", "Mute microphone", "Unmute microphone",
    ])
    guard controls.count == 1, actions.count == 1 else { return nil }
    switch (actions.first, controls.first) {
    case ("Start Voice", "Speak to Skydive"): return .off
    case ("Stop Voice", "Mute microphone"): return .live
    case ("Stop Voice", "Unmute microphone"): return .muted
    default: return nil
    }
  }
}

struct Session: Equatable {
  let pid: pid_t
  let launcher: AXUIElement
  let overlay: AXUIElement
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pid == rhs.pid && CFEqual(lhs.launcher, rhs.launcher) && CFEqual(lhs.overlay, rhs.overlay)
  }
}

struct Observation {
  let session: Session
  let mic: Mic
  let action: AXUIElement
}

@MainActor final class Skydive {
  static let bundle = "com.openai.sky.dive"
  private var verified: NSRunningApplication?

  private func trusted(_ app: NSRunningApplication) -> Bool {
    if let verified, !verified.isTerminated, verified == app { return true }
    var code: SecCode?
    var requirement: SecRequirement?
    let match =
      "anchor apple generic and identifier \"com.openai.sky.dive\" and certificate leaf[subject.OU] = \"2DC432GLL2\""
    let attrs = [kSecGuestAttributePid as String: app.processIdentifier] as CFDictionary
    guard SecCodeCopyGuestWithAttributes(nil, attrs, [], &code) == errSecSuccess, let code,
      SecRequirementCreateWithString(match as CFString, [], &requirement) == errSecSuccess,
      let requirement, SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    else { return false }
    verified = app
    return true
  }

  private func controls(_ element: AXUIElement, depth: Int) -> Set<String> {
    if element.role == kAXButtonRole, element.enabled {
      var labels = Set([
        element.title, element.string(kAXDescriptionAttribute) ?? "",
        element.string(kAXHelpAttribute) ?? "",
      ])
      // In compact mode the same control reports its state in AXValue.
      if labels.contains("Expand voice input") {
        if let value = element.string(kAXValueAttribute) { labels.insert(value) }
      }
      return labels
    }
    guard depth > 0, [kAXWindowRole, kAXGroupRole].contains(element.role) else { return [] }
    return element.children.prefix(20).reduce(into: Set<String>()) {
      $0.formUnion(controls($1, depth: depth - 1))
    }
  }

  func observe() -> Observation? {
    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundle)
    guard apps.count == 1, let app = apps.first, !app.isTerminated, trusted(app) else { return nil }
    let root = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(root, 0.20)
    let windows = root.windows
    let launchers = windows.filter { $0.title == "Skydive Launcher" }
    // Tooltips and the drawing layer are both untitled AX windows.
    let overlays = windows.filter {
      $0.title.isEmpty && $0.role == kAXWindowRole && Answer.isOverlaySize($0.windowSize)
    }
    guard launchers.count == 1, let launcher = launchers.first,
      overlays.count == 1, let overlay = overlays.first,
      let menu = root.menuBar?.children.first(where: { $0.title == "Session" })?.children.first
    else { return nil }
    let items = menu.children.filter { $0.role == kAXMenuItemRole && $0.enabled }
    guard let mic = Mic.resolve(menu: items.map(\.title), buttons: controls(launcher, depth: 5)),
      let action = items.first(where: { $0.title == (mic == .off ? "Start Voice" : "Stop Voice") })
    else { return nil }
    return Observation(
      session: Session(pid: app.processIdentifier, launcher: launcher, overlay: overlay), mic: mic,
      action: action)
  }

  func perform(_ command: VoiceCommand, session: Session) -> Bool {
    guard let fresh = observe(), fresh.session == session,
      fresh.mic == (command == .stop ? .live : .off),
      fresh.action.title == command.label,
      command != .start || InputActivity.snapshot() == .idle
    else { return false }
    return AXUIElementPerformAction(fresh.action, kAXPressAction as CFString) == .success
  }
}

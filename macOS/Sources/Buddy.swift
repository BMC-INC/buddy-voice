import AVFoundation
import AppKit

@MainActor final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
  private let synth = AVSpeechSynthesizer()
  private var current: AVSpeechUtterance?
  private(set) var started = false
  private(set) var finished = false
  private(set) var cancelled = false
  var idle: Bool { !synth.isSpeaking }
  override init() {
    super.init()
    synth.delegate = self
  }
  func say(_ reply: Reply, voice: String, speed: Double) -> Bool {
    guard let installed = AVSpeechSynthesisVoice(identifier: voice), voice.hasPrefix("com.apple.")
    else { return false }
    let item = AVSpeechUtterance(string: reply.text)
    item.voice = installed
    item.rate = AVSpeechUtteranceDefaultSpeechRate * Float(speed)
    started = false
    finished = false
    cancelled = false
    current = item
    synth.speak(item)
    return true
  }
  func stop() {
    current = nil
    synth.stopSpeaking(at: .immediate)
    started = false
    finished = false
    cancelled = false
  }
  nonisolated func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance
  ) {
    let id = ObjectIdentifier(utterance)
    Task { @MainActor in
      if let item = self.current, ObjectIdentifier(item) == id { self.started = true }
    }
  }
  nonisolated func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
  ) {
    let id = ObjectIdentifier(utterance)
    Task { @MainActor in
      if let item = self.current, ObjectIdentifier(item) == id { self.finished = true }
    }
  }
  nonisolated func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
  ) {
    let id = ObjectIdentifier(utterance)
    Task { @MainActor in
      if let item = self.current, ObjectIdentifier(item) == id { self.cancelled = true }
    }
  }
}

@MainActor final class Buddy: ObservableObject {
  @Published private(set) var enabled = UserDefaults.standard.bool(forKey: "readSkydive")
  @Published var restoreVoice = UserDefaults.standard.bool(forKey: "restoreVoice") {
    didSet { UserDefaults.standard.set(restoreVoice, forKey: "restoreVoice") }
  }
  @Published var speed = min(
    1.4, max(0.7, UserDefaults.standard.object(forKey: "speed") as? Double ?? 1))
  {
    didSet { UserDefaults.standard.set(speed, forKey: "speed") }
  }
  @Published private(set) var accessibility = false
  @Published private(set) var screen = false
  @Published private(set) var busy = false
  @Published private(set) var status = "Try a voice or enable Skydive"
  @Published private(set) var latest: Reply?
  @Published var voice: String {
    didSet { UserDefaults.standard.set(voice, forKey: "voice") }
  }
  let voices = AVSpeechSynthesisVoice.speechVoices().filter {
    $0.identifier.hasPrefix("com.apple.")
  }.sorted { $0.name < $1.name }
  private let sky = Skydive()
  private let speaker = Speaker()
  private var overlay = Overlay()
  private var session: Session?
  private var answers = Replies()
  private var lastSeen: TimeInterval = 0
  private var operation: Task<Void, Never>?
  private var generation = 0
  private let diagnostic: Bool
  private var lastNotice: String?
  init(diagnostic: Bool = false) {
    self.diagnostic = diagnostic
    let saved = UserDefaults.standard.string(forKey: "voice")
    voice =
      voices.first { $0.identifier == saved }?.identifier ?? voices.first {
        $0.language == "en-US" && $0.quality == .premium
      }?.identifier
      ?? voices.first { $0.language == "en-US" && $0.quality == .enhanced }?.identifier
      ?? voices.first { $0.name == "Samantha" }?
      .identifier ?? voices.first?.identifier ?? ""
  }
  var access: Bool { AXIsProcessTrusted() && CGPreflightScreenCaptureAccess() }
  func refreshAccess() {
    let ax = AXIsProcessTrusted()
    let capture = ax && CGPreflightScreenCaptureAccess()
    if accessibility != ax { accessibility = ax }
    if screen != capture { screen = capture }
  }
  func requestAccess() {
    if !AXIsProcessTrusted() {
      let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
      _ = AXIsProcessTrustedWithOptions(opts as CFDictionary)
    } else if !CGPreflightScreenCaptureAccess() {
      _ = CGRequestScreenCaptureAccess()
    }
  }
  private func update(_ value: String) {
    if value != status {
      status = value
      if diagnostic {
        print(value)
        fflush(stdout)
      }
    }
  }
  private func reset(_ next: Session?) {
    session = next
    latest = nil
    answers = Replies()
    overlay = Overlay()
    lastNotice = nil
    generation += 1
  }
  func setEnabled(_ value: Bool) {
    stop()
    enabled = value
    UserDefaults.standard.set(value, forKey: "readSkydive")
    if value { refreshAccess() }
    reset(nil)
    update(value ? "Waiting for Skydive" : "Off")
  }
  func stop() {
    generation += 1
    operation?.cancel()
    operation = nil
    speaker.stop()
    busy = false
    lastNotice = "Stopped"
    update("Stopped")
  }
  func monitor() async {
    while !Task.isCancelled {
      if enabled && !busy {
        refreshAccess()
        await scan()
      }
      let ms = session == nil || !enabled ? 1200 : 560
      do { try await Task.sleep(for: .milliseconds(ms)) } catch { break }
    }
  }
  private func scan() async {
    let now = ProcessInfo.processInfo.systemUptime
    guard accessibility, screen, let observation = sky.observe() else {
      // Keep the baseline across a short compact/expanded transition, but
      // require a current, validated observation for every voice command.
      if session != nil && (!access || now - lastSeen >= 6) { reset(nil) }
      update(access ? "Waiting for a Skydive session" : "Allow access to Skydive")
      return
    }
    if let previous = session, previous.pid == observation.session.pid,
      CFEqual(previous.overlay, observation.session.overlay)
    {
      session = observation.session
    } else {
      reset(observation.session)
    }
    lastSeen = now
    let token = generation
    do {
      let reply = try await overlay.read(pid: observation.session.pid)
      guard token == generation, !busy, enabled, access, let current = sky.observe(),
        current.session.pid == observation.session.pid,
        CFEqual(current.session.overlay, observation.session.overlay)
      else { return }
      session = current.session
      let fresh = answers.observe(reply, now: ProcessInfo.processInfo.systemUptime)
      if latest != answers.last { latest = answers.last }
      if let fresh {
        if diagnostic { print("New answer (\(fresh.text.count) characters)") }
        if current.mic == .muted {
          update("Muted · use Session → Stop Voice to type and listen")
          return
        }
        play(fresh)
      } else {
        update(
          current.mic == .muted
            ? "Muted · use Session → Stop Voice to type and listen" : (lastNotice ?? "Ready"))
      }
    } catch {
      if generation == token { update("Waiting for a readable overlay") }
    }
  }
  func forgetReply() {
    answers.forget()
    latest = nil
  }

  func clearSession() {
    stop()
    reset(nil)
  }

  // Preview is deliberately independent of Accessibility, capture, and voice commands.
  func preview() {
    guard !busy, let sample = Reply("Hi, I'm Buddy. This is how I'll read your Skydive replies.")
    else { return }
    busy = true
    generation += 1
    let token = generation
    operation = Task {
      guard !Task.isCancelled, token == generation else { return }
      defer {
        if token == generation {
          speaker.stop()
          busy = false
          operation = nil
        }
      }
      update("Previewing voice")
      var flow = Handoff()
      _ = flow.begin(
        listening: false, now: ProcessInfo.processInfo.systemUptime, restoreVoice: false)
      while !Task.isCancelled {
        let action = flow.advance(
          now: ProcessInfo.processInfo.systemUptime, sameSession: true,
          listening: false, input: InputActivity.snapshot(), startedSpeech: speaker.started,
          finishedSpeech: speaker.finished && speaker.idle)
        switch action {
        case .speak:
          guard speaker.say(sample, voice: voice, speed: speed) else {
            update("Choose an installed Apple voice")
            return
          }
        case .done:
          update("Preview finished")
          return
        case .abort, .command:
          update("Preview stopped · check audio input")
          return
        case .none: break
        }
        if speaker.cancelled {
          update("Preview interrupted")
          return
        }
        do { try await Task.sleep(for: .milliseconds(70)) } catch { return }
      }
    }
  }

  func replay() {
    if let latest { play(latest) }
  }
  private func play(_ reply: Reply) {
    guard enabled, !busy, let session else { return }
    busy = true
    generation += 1
    let token = generation
    operation = Task {
      guard !Task.isCancelled, token == generation else { return }
      let success = await deliver(reply, to: session)
      guard token == generation else { return }
      lastSeen = ProcessInfo.processInfo.systemUptime
      busy = false
      lastNotice = success ? nil : status
      operation = nil
    }
  }

  // A one-shot read exercises the exact capture, control and playback path used by the menu.
  func readCurrent() async -> Bool {
    guard access, let current = sky.observe() else {
      update("No accessible session")
      return false
    }
    do {
      guard let first = try await overlay.read(pid: current.session.pid) else {
        update("No visible answer")
        return false
      }
      try await Task.sleep(for: .milliseconds(900))
      guard first == (try await overlay.read(pid: current.session.pid)) else {
        update("Answer changed")
        return false
      }
      print("Stable Skydive answer (\(first.text.count) characters), voice \(current.mic)")
      return await deliver(first, to: current.session)
    } catch {
      update("Could not read the overlay")
      return false
    }
  }

  private func deliver(_ reply: Reply, to expected: Session) async -> Bool {
    guard access, let initial = sky.observe(), initial.session == expected,
      initial.mic != .muted
    else {
      update("Session changed or muted")
      return false
    }
    let restore = restoreVoice && initial.mic == .live
    var state = Handoff()
    var action = state.begin(
      listening: initial.mic == .live, now: ProcessInfo.processInfo.systemUptime,
      restoreVoice: restore)
    var lastPhase: Handoff.Phase?
    var lastCheck: TimeInterval = 0
    var settleUntil: TimeInterval = 0
    var current = initial
    var sawStart = false
    let token = generation
    defer { if token == generation { speaker.stop() } }
    while !Task.isCancelled {
      guard access else {
        clearSession()
        refreshAccess()
        update("Access changed")
        return false
      }
      if state.phase != lastPhase {
        lastPhase = state.phase
        switch state.phase {
        case .waiting: update("Waiting for quiet")
        case .stopping: update("Stopping Skydive voice")
        case .speaking: update("Speaking")
        case .draining: update("Speech finished")
        case .restarting: update("Restarting Skydive voice")
        case .idle: break
        }
      }
      switch action {
      case .command(let command):
        guard command != .start || (restore && restoreVoice),
          sky.perform(command, session: expected)
        else {
          update("Voice control unavailable")
          return false
        }
        settleUntil = ProcessInfo.processInfo.systemUptime + 2.5
        action = .none
      case .speak:
        guard let check = sky.observe(), check.session == expected, check.mic == .off,
          InputActivity.snapshot() == .idle
        else {
          update("Input busy or session changed")
          return false
        }
        guard speaker.say(reply, voice: voice, speed: speed) else {
          update("Choose an installed Apple voice")
          return false
        }
      case .done:
        update(restore ? "Skydive voice restored" : "Finished with voice off")
        return true
      case .abort:
        update("Stopped for safety · check Skydive")
        return false
      case .none: break
      }

      do { try await Task.sleep(for: .milliseconds(state.phase == .speaking ? 50 : 100)) } catch {
        return false
      }
      guard !Task.isCancelled else { return false }
      let now = ProcessInfo.processInfo.systemUptime
      if state.phase != .speaking || now - lastCheck > 0.25 {
        guard let next = sky.observe() else {
          // The menu title and microphone button change on different UI updates.
          // Only retry reads after our own command. Never repeat a button press.
          if (state.phase == .stopping || state.phase == .restarting) && now < settleUntil {
            continue
          }
          update("Session ended or unavailable")
          return false
        }
        guard next.session == expected, next.mic != .muted else {
          update("Session changed or muted")
          return false
        }
        lastCheck = now
        current = next
      }
      let input = InputActivity.snapshot()
      if speaker.cancelled {
        update("Playback interrupted")
        return false
      }
      if speaker.started && !sawStart {
        sawStart = true
        if diagnostic { print("Speech started, input \(input), voice \(current.mic)") }
      }
      action = state.advance(
        now: now, sameSession: current.session == expected,
        listening: current.mic == .live, input: input,
        startedSpeech: speaker.started, finishedSpeech: speaker.finished && speaker.idle)
    }
    return false
  }
}

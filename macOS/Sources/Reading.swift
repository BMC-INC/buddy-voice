import Foundation

struct Reply: Equatable {
  let text: String
  init?(_ raw: String) {
    let clean = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    guard !clean.isEmpty, clean.count <= 8000 else { return nil }
    text = clean
  }
}

// Read stable answer text once per appearance. Seed an existing answer for manual replay.
struct Replies {
  private var candidate: Reply?
  private var since: TimeInterval = 0
  private var spoken: Reply?
  private var primed = false
  private(set) var last: Reply?

  mutating func forget() {
    last = nil
    spoken = candidate
  }

  mutating func observe(_ value: Reply?, now: TimeInterval) -> Reply? {
    if !primed {
      primed = true
      candidate = value
      since = now
      spoken = value
      last = value
      return nil
    }
    if candidate != value {
      since = now
      candidate = value
      return nil
    }
    guard now - since >= 0.55 else { return nil }
    guard let value else {
      if now - since >= 1.5 { spoken = nil }
      return nil
    }
    guard value != spoken else { return nil }
    spoken = value
    last = value
    return value
  }
}

enum VoiceCommand: Equatable {
  case stop, start
  var label: String { self == .stop ? "Stop Voice" : "Start Voice" }
}

struct Handoff {
  enum Phase: Equatable {
    case idle, stopping, waiting, speaking, draining, restarting
  }
  enum Action: Equatable {
    case none
    case command(VoiceCommand)
    case speak, done, abort
  }
  private(set) var phase = Phase.idle
  private(set) var ownsStop = false
  private var deadline: TimeInterval = 0
  private var quietSince: TimeInterval?
  private var started = false
  private var restore = false

  mutating func begin(listening: Bool, now: TimeInterval, restoreVoice: Bool) -> Action {
    guard phase == .idle else { return .none }
    self = Handoff()
    restore = restoreVoice && listening
    phase = listening ? .stopping : .waiting
    deadline = now + 4
    return listening ? .command(.stop) : .none
  }

  mutating func advance(
    now: TimeInterval, sameSession: Bool, listening: Bool,
    input: InputActivity, startedSpeech: Bool = false,
    finishedSpeech: Bool = false
  ) -> Action {
    guard phase != .idle else { return .none }
    guard sameSession, now < deadline, input != .unknown else { return end(.abort) }
    switch phase {
    case .idle: return .none
    case .stopping:
      if listening { return .none }
      ownsStop = true
      phase = .waiting
      fallthrough
    case .waiting:
      guard !listening else { return end(.abort) }
      guard input == .idle else {
        quietSince = nil
        return .none
      }
      if quietSince == nil { quietSince = now }
      guard let since = quietSince, now - since >= 0.50 else { return .none }
      phase = .speaking
      deadline = now + 4
      return .speak
    case .speaking:
      guard !listening, input == .idle else { return end(.abort) }
      if startedSpeech && !started {
        started = true
        deadline = now + 900
      }
      guard finishedSpeech else { return .none }
      guard started else { return end(.abort) }
      if !ownsStop || !restore { return end(.done) }
      phase = .draining
      quietSince = now
      deadline = now + 2
      return .none
    case .draining:
      guard !listening, input == .idle else { return end(.abort) }
      guard let since = quietSince, now - since >= 0.40 else { return .none }
      phase = .restarting
      deadline = now + 5
      return .command(.start)
    case .restarting:
      return listening ? end(.done) : .none
    }
  }
  mutating func cancel() { self = Handoff() }
  private mutating func end(_ action: Action) -> Action {
    cancel()
    return action
  }
}

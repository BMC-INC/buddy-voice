import Foundation

@main struct Checks {
  static func main() {
    var count = 0
    func check(_ test: Bool, _ name: String) {
      guard test else { fatalError("Failed: \(name)") }
      count += 1
    }
    let tip = CGSize(width: 130, height: 18)
    let layer = CGSize(width: 1536, height: 960)
    let candidates: [CGSize?] = [tip, nil, layer]
    check(candidates.filter(Answer.isOverlaySize) == [layer], "ignore untitled tooltip")
    check(!Answer.isOverlaySize(nil), "unavailable size")
    check([layer, layer].filter(Answer.isOverlaySize).count != 1, "two layers stay ambiguous")
    let off = ["Start Voice", "Stop Skydive"]
    let on = ["Stop Voice", "Stop Skydive"]
    check(
      Mic.resolve(menu: off, buttons: ["Speak to Skydive", "Stop Skydive"]) == .off, "voice off")
    check(
      Mic.resolve(menu: on, buttons: ["Mute microphone", "Stop Skydive"]) == .live, "voice active")
    check(
      Mic.resolve(menu: on, buttons: ["Unmute microphone", "Stop Skydive"]) == .muted, "manual mute"
    )
    check(
      Mic.resolve(menu: off, buttons: ["Mute microphone", "Stop Skydive"]) == nil, "disagreement")
    check(
      Mic.resolve(menu: ["Start Voice"], buttons: ["Speak to Skydive", "Stop Skydive"]) == nil,
      "no session")
    check(
      Mic.resolve(menu: on + ["Start Voice"], buttons: ["Mute microphone", "Stop Skydive"]) == nil,
      "ambiguous")
    func line(_ text: String, _ y: CGFloat, _ x: CGFloat = 0.28, _ confidence: Float = 1) -> Line {
      Line(
        text: text, bounds: CGRect(x: x, y: y, width: 0.37, height: 0.021), confidence: confidence)
    }
    check(
      Mic.resolve(menu: on, buttons: ["Listening", "Working", "Stop Skydive"]) == .live,
      "working with live input")
    check(
      Mic.resolve(menu: on, buttons: ["Microphone muted", "Working", "Stop Skydive"]) == .muted,
      "working with muted input")
    check(
      Mic.resolve(menu: on, buttons: ["Working", "Stop Skydive"]) == nil,
      "working alone grants no control")
    check(
      Mic.resolve(menu: on, buttons: ["Listening", "Microphone muted", "Stop Skydive"]) == nil,
      "conflict")
    let first = line("Older answer.", 0.865)
    let second = line("Latest answer.", 0.801)
    check(Answer.extract([second, first])?.text == second.text, "stacked answers")
    check(
      Answer.extract([first, line("Next line.", 0.837)])?.text == "Older answer. Next line.",
      "wrapped text")
    check(Answer.extract([line("Faint", 0.86, 0.28, 0.3)]) == nil, "low confidence")
    check(Answer.extract([line("Other", 0.86, 0.01)]) == nil, "side annotation")
    check(Answer.extract([first, line("Other", 0.6)]) == nil, "detached text")
    check(Answer.extract([]) == nil, "empty overlay")
    var replies = Replies()
    let initial = Reply(first.text)
    let next = Reply(second.text)
    check(replies.observe(initial, now: 0) == nil && replies.last == initial, "silent baseline")
    check(replies.observe(initial, now: 1) == nil, "unchanged")
    check(replies.observe(Reply("Lat"), now: 1.1) == nil, "partial")
    check(replies.observe(next, now: 1.3) == nil, "new candidate")
    check(replies.observe(next, now: 2.3) == next, "stable answer")
    check(replies.observe(Reply(" Latest  answer. "), now: 3.3) == nil, "ignore whitespace")
    var flow = Handoff()
    func tick(
      _ t: Double, active: Bool = false, input: InputActivity = .idle, finished: Bool = false,
      same: Bool = true
    ) -> Handoff.Action {
      flow.advance(
        now: t, sameSession: same, listening: active, input: input, startedSpeech: finished,
        finishedSpeech: finished)
    }
    check(flow.begin(listening: true, now: 0, restoreVoice: true) == .command(.stop), "stop once")
    check(tick(0.1, active: true) == .none, "wait for menu")
    check(tick(0.3, input: .active) == .none, "wait for input")
    check(tick(0.5) == .none && tick(0.8) == .none, "settle")
    check(tick(1.1) == .speak, "can speak")
    check(tick(2, finished: true) == .none && tick(2.2) == .none, "output tail")
    check(tick(2.6) == .command(.start), "restore")
    check(tick(2.8) == .none && tick(3, active: true) == .done, "verify once")
    check(flow.begin(listening: false, now: 0, restoreVoice: true) == .none, "preserve off")
    check(
      tick(0.1) == .none && tick(0.8) == .speak && tick(1, finished: true) == .done, "no restart")
    func start() {
      flow.cancel()
      _ = flow.begin(listening: true, now: 0, restoreVoice: true)
      _ = tick(0.1)
      precondition(tick(0.8) == .speak)
    }
    start()
    check(tick(1, active: true) == .abort, "external voice change")
    start()
    check(tick(1, input: .unknown) == .abort, "unknown audio")
    start()
    check(tick(1, input: .active) == .abort, "new audio")
    start()
    check(tick(1, same: false) == .abort, "session ended")
    start()
    check(tick(10) == .abort, "speech startup timeout")
    start()
    _ = tick(1, finished: true)
    flow.cancel()
    check(tick(2) == .none && !flow.ownsStop, "cancel before restart")
    start()
    _ = tick(1, finished: true)
    check(tick(2, same: false) == .abort, "changed session before restart")
    check(
      flow.begin(listening: true, now: 0, restoreVoice: false) == .command(.stop),
      "opt out still stops live voice")
    check(tick(0.1) == .none && tick(0.8) == .speak, "opt out waits for quiet")
    check(tick(1, finished: true) == .done && tick(2) == .none, "opt out never restarts")
    check(
      flow.begin(listening: false, now: 0, restoreVoice: false) == .none,
      "preview has no voice command")
    check(
      tick(0.1, input: .active) == .none && tick(4.1, input: .active) == .abort,
      "preview refuses active input")
    check(
      Reply("   ") == nil && Reply(String(repeating: "x", count: 8001)) == nil, "unusable reply")
    _ = replies.observe(nil, now: 4)
    _ = replies.observe(nil, now: 6)
    _ = replies.observe(next, now: 7)
    check(replies.observe(next, now: 8) == next, "repeated answer after disappearance")
    replies.forget()
    check(
      replies.last == nil && replies.observe(next, now: 10) == nil && replies.last == nil,
      "clear removes replay while the same answer stays visible")
    _ = replies.observe(initial, now: 11)
    check(replies.observe(initial, now: 12) == initial, "reading continues after clear")
    print("\(count) native checks passed")
  }
}

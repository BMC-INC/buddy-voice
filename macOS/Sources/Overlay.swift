import AppKit
import CryptoKit
import ScreenCaptureKit
import Vision

struct Line {
  let text: String
  let bounds: CGRect
  let confidence: Float
}

enum Answer {
  static func isOverlaySize(_ size: CGSize?) -> Bool {
    guard let size else { return false }
    return size.width >= 450 && size.height >= 300
  }

  // Only the compact, centered text block immediately below the composer.
  // Reject detached annotations and ambiguous geometry instead of narrating the desktop.
  static func extract(_ lines: [Line]) -> Reply? {
    let sorted = lines.filter { $0.bounds.midY > 0.56 && $0.bounds.midY < 0.94 }
      .sorted { $0.bounds.midY > $1.bounds.midY }
    guard let first = sorted.first, first.bounds.midY >= 0.77,
      abs(first.bounds.midX - 0.5) <= 0.16
    else { return nil }
    var previous = first
    var block: [String] = []
    for line in sorted {
      guard line.confidence >= 0.8, line.bounds.minX > 0.04, line.bounds.maxX < 0.96,
        line.bounds.height >= 0.007, line.bounds.height < 0.08,
        abs(line.bounds.midX - 0.5) < 0.26
      else { return nil }
      let gap = previous.bounds.midY - line.bounds.midY
      if !block.isEmpty {
        guard gap > 0.5 * previous.bounds.height else { return nil }
        if gap > max(0.042, previous.bounds.height * 2.2) {
          guard gap < 0.11, abs(first.bounds.minX - line.bounds.minX) < 0.06 else { return nil }
          block.removeAll()
        }
      }
      block.append(line.text)
      previous = line
    }
    return Reply(block.joined(separator: " "))
  }
}

actor Overlay {
  enum Failure: Error { case unavailable }
  private var previous: SHA256.Digest?
  private var cached: Reply?
  private var windowID: CGWindowID?

  func read(pid: pid_t) async throws -> Reply? {
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    let matches = content.windows.filter {
      $0.owningApplication?.processID == pid
        && $0.owningApplication?.bundleIdentifier == "com.openai.sky.dive"
        && $0.windowLayer == 102 && ($0.title ?? "").isEmpty
        && Answer.isOverlaySize($0.frame.size)
    }
    guard matches.count == 1, let window = matches.first else { throw Failure.unavailable }
    let configuration = SCStreamConfiguration()
    let scale = min(2.0, 3200.0 / window.frame.width, 2400.0 / window.frame.height)
    configuration.width = Int(window.frame.width * scale)
    configuration.height = Int(window.frame.height * scale)
    configuration.showsCursor = false
    configuration.ignoreShadowsSingleWindow = true
    configuration.shouldBeOpaque = false
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let image = try await SCScreenshotManager.captureImage(
      contentFilter: filter, configuration: configuration)
    guard let pixels = image.dataProvider?.data else { throw Failure.unavailable }
    let digest = SHA256.hash(data: pixels as Data)
    if digest == previous && windowID == window.windowID { return cached }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    try VNImageRequestHandler(cgImage: image).perform([request])
    let lines = (request.results ?? []).compactMap { observation -> Line? in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      return Line(
        text: candidate.string, bounds: observation.boundingBox, confidence: candidate.confidence)
    }
    let reply = Answer.extract(lines)
    previous = digest
    windowID = window.windowID
    cached = reply
    return reply
  }
}

import CoreAudio
import Foundation

enum InputActivity: Equatable {
  case idle, active, unknown

  // Read only the stream flags. No audio taps, device changes or microphone samples.
  static func snapshot() -> Self {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var list = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyProcessObjectList,
      mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var bytes: UInt32 = 0
    let stride = UInt32(MemoryLayout<AudioObjectID>.stride)
    guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &bytes) == noErr,
      bytes > 0, bytes % stride == 0
    else { return .unknown }
    var ids = [AudioObjectID](repeating: 0, count: Int(bytes / stride))
    let expected = bytes
    guard AudioObjectGetPropertyData(system, &list, 0, nil, &bytes, &ids) == noErr,
      bytes == expected
    else { return .unknown }
    var flag = AudioObjectPropertyAddress(
      mSelector: kAudioProcessPropertyIsRunningInput,
      mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var result = Self.idle
    for id in ids {
      var value: UInt32 = 0
      var size = UInt32(MemoryLayout.size(ofValue: value))
      guard AudioObjectGetPropertyData(id, &flag, 0, nil, &size, &value) == noErr,
        size == MemoryLayout<UInt32>.size
      else {
        result = .unknown
        continue
      }
      if value != 0 { return .active }
    }
    return result
  }
}

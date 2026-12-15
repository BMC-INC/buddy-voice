import AppKit

// Draw Frostwig and the waveform at the target resolution for each icon slot.
func render(_ pixels: Int, to output: URL) throws {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  defer { NSGraphicsContext.restoreGraphicsState() }
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
  let scale = CGFloat(pixels) / 1024
  NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
  func color(_ hex: Int) -> NSColor {
    NSColor(
      srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: 1)
  }
  func pill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ fill: Int) {
    color(fill).setFill()
    NSBezierPath(
      roundedRect: CGRect(x: x, y: y, width: w, height: h),
      xRadius: w / 2, yRadius: w / 2
    ).fill()
  }
  let base = NSBezierPath(
    roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832),
    xRadius: 191, yRadius: 191)
  NSGradient(starting: color(0x164B51), ending: color(0x071622))!.draw(in: base, angle: -75)
  for x in [CGFloat(190), 834] {
    pill(x - 23, 456, 46, 120, 0x65FBC9)
    pill((x < 512 ? x + 70 : x - 70) - 23, 386, 46, 260, 0x65FBC9)
  }
  let face = NSBezierPath()
  face.move(to: NSPoint(x: 512, y: 625))
  face.curve(
    to: NSPoint(x: 322, y: 505), controlPoint1: NSPoint(x: 430, y: 742),
    controlPoint2: NSPoint(x: 322, y: 675))
  face.curve(
    to: NSPoint(x: 512, y: 326), controlPoint1: NSPoint(x: 322, y: 357),
    controlPoint2: NSPoint(x: 417, y: 326))
  face.curve(
    to: NSPoint(x: 702, y: 505), controlPoint1: NSPoint(x: 607, y: 326),
    controlPoint2: NSPoint(x: 702, y: 357))
  face.curve(
    to: NSPoint(x: 512, y: 625), controlPoint1: NSPoint(x: 702, y: 675),
    controlPoint2: NSPoint(x: 594, y: 742))
  color(0xFFF9E7).setFill()
  face.fill()
  for x in [CGFloat(425), 599] { pill(x - 26, 492, 52, 85, 0x0B2731) }
  let beak = NSBezierPath()
  beak.move(to: NSPoint(x: 443, y: 468))
  beak.curve(
    to: NSPoint(x: 581, y: 468), controlPoint1: NSPoint(x: 472, y: 521),
    controlPoint2: NSPoint(x: 552, y: 521))
  beak.line(to: NSPoint(x: 512, y: 400))
  color(0xFF8051).setFill()
  beak.fill()
  try bitmap.representation(using: .png, properties: [:])!.write(to: output)
}
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
  for factor in 1...2 {
    let name = "icon_\(size)x\(size)" + (factor == 2 ? "@2x" : "") + ".png"
    try render(size * factor, to: destination.appendingPathComponent(name))
  }
}

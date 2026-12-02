// Makes the corners of README screenshots transparent, so the desktop behind
// the window's rounded corners doesn't show as black triangles.
// Usage: swift scripts/round-corners.swift radius picture.png [picture.png ...]
import AppKit

let arguments = CommandLine.arguments
guard arguments.count >= 3, let radius = Double(arguments[1]) else {
    FileHandle.standardError.write("Usage: round-corners.swift radius picture.png ...\n".data(using: .utf8)!)
    exit(2)
}
for path in arguments.dropFirst(2) {
    guard let data = FileManager.default.contents(atPath: path),
          let picture = NSBitmapImageRep(data: data),
          let canvas = NSBitmapImageRep(
              bitmapDataPlanes: nil, pixelsWide: picture.pixelsWide, pixelsHigh: picture.pixelsHigh,
              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
          ) else {
        FileHandle.standardError.write("Couldn't read \(path)\n".data(using: .utf8)!)
        exit(1)
    }
    let bounds = NSRect(x: 0, y: 0, width: Double(picture.pixelsWide), height: Double(picture.pixelsHigh))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
    NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).addClip()
    picture.draw(in: bounds)
    NSGraphicsContext.restoreGraphicsState()
    guard let png = canvas.representation(using: .png, properties: [:]) else { exit(1) }
    try png.write(to: URL(fileURLWithPath: path))
    print("Rounded the corners of \(path)")
}

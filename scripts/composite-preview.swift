// Draws a rendered preview into the blank preview pane of a README screenshot.
// Usage: swift scripts/composite-preview.swift screenshot.png preview.png "x y w h"
import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 4 else {
    FileHandle.standardError.write("Usage: composite-preview.swift screenshot.png preview.png \"x y w h\"\n".data(using: .utf8)!)
    exit(2)
}
let numbers = arguments[3].split(separator: " ").compactMap { Double($0) }
guard numbers.count == 4,
      let shotData = FileManager.default.contents(atPath: arguments[1]),
      let shot = NSBitmapImageRep(data: shotData),
      let previewData = FileManager.default.contents(atPath: arguments[2]),
      let preview = NSBitmapImageRep(data: previewData) else {
    FileHandle.standardError.write("Couldn't read the pictures or the frame.\n".data(using: .utf8)!)
    exit(1)
}
let (x, y, width, height) = (numbers[0], numbers[1], numbers[2], numbers[3])
let canvasHeight = Double(shot.pixelsHigh)

guard let canvas = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: shot.pixelsWide, pixelsHigh: shot.pixelsHigh,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { exit(1) }
let full = NSRect(x: 0, y: 0, width: Double(shot.pixelsWide), height: canvasHeight)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
shot.draw(in: full)
// The frame is measured from the top; drawing counts from the bottom.
preview.draw(in: NSRect(x: x, y: canvasHeight - y - height, width: width, height: height))
NSGraphicsContext.restoreGraphicsState()

guard let png = canvas.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: arguments[1]))
print("Drew the preview at \(arguments[3]) into \(arguments[1])")

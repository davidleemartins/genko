import AppKit
import WebKit
import XCTest
@testable import Genko

/// Renders the README sample's preview as a picture, for the README screenshot
/// of the editor beside the preview. On the Mac build machine, screenshots
/// leave the preview's web page blank, so the readme-screenshots workflow
/// draws this rendering into that pane. It uses the same page, styles and
/// light theme as the app's preview.
@MainActor
final class ReadmePreviewRenderTests: XCTestCase {
    func testRenderReadmePreview() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let size = environment["GENKO_README_PREVIEW_SIZE"], let output = environment["GENKO_README_PREVIEW_OUT"] else {
            throw XCTSkip("Only the README screenshots workflow renders this.")
        }
        let numbers = size.split(separator: " ").compactMap { Double($0) }
        let width = try XCTUnwrap(numbers.first, "No width in \(size)")
        let height = try XCTUnwrap(numbers.last, "No height in \(size)")

        let fixtures = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("TestFixtures")
        let markdown = try String(contentsOf: fixtures.appendingPathComponent("Lorem Ipsum.md"), encoding: .utf8)

        let renderer = ExportRenderer(folder: fixtures)
        defer { renderer.close() }
        renderer.webView.window?.setContentSize(NSSize(width: width, height: height))
        try await renderer.render(markdown)
        try await Task.sleep(nanoseconds: 1_000_000_000)

        let pdf = try await renderer.webView.pdf(configuration: WKPDFConfiguration())
        let page = try XCTUnwrap(NSPDFImageRep(data: pdf), "The preview didn't make a PDF")
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(width), pixelsHigh: Int(height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        // Line the top of the page up with the top of the picture.
        let pageSize = page.size
        page.draw(in: NSRect(x: 0, y: height - pageSize.height, width: pageSize.width, height: pageSize.height))
        NSGraphicsContext.restoreGraphicsState()

        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: URL(fileURLWithPath: output))
    }
}

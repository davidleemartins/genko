import Foundation

/// Maps the editor's scroll position to the preview's, using the source lines
/// that cmark records on each top-level block (`data-sourcepos`).
public enum ScrollSync {
    /// A top-level block in the preview: the source lines it came from and where
    /// it sits on the page, in CSS pixels.
    public struct Block: Equatable, Sendable {
        public var startLine: Int
        public var endLine: Int
        public var top: Double
        public var height: Double

        public init(startLine: Int, endLine: Int, top: Double, height: Double) {
            self.startLine = startLine
            self.endLine = endLine
            self.top = top
            self.height = height
        }

        var bottom: Double { top + height }
    }

    /// Reads the lines from a `data-sourcepos` value such as `"3:1-5:12"`.
    public static func lines(fromSourcePos value: String) -> (start: Int, end: Int)? {
        let parts = value.split(separator: "-")
        guard parts.count == 2,
              let start = parts[0].split(separator: ":").first.flatMap({ Int($0) }),
              let end = parts[1].split(separator: ":").first.flatMap({ Int($0) }),
              start >= 1, end >= start else { return nil }
        return (start, end)
    }

    /// The preview's scroll offset that shows `line` at the top.
    ///
    /// `line` is 1-based and can have a fraction: 12.5 means halfway down line 12.
    /// Inside a block, the offset moves evenly through the block's lines. Between
    /// blocks it moves evenly through the gap.
    public static func offset(forLine line: Double, blocks: [Block]) -> Double {
        let sorted = blocks.sorted { $0.startLine < $1.startLine }
        guard let first = sorted.first else { return 0 }
        if line < Double(first.startLine) {
            // Above the first block: move through the space above it.
            let span = Double(first.startLine - 1)
            return span > 0 ? first.top * max(line - 1, 0) / span : 0
        }
        for (index, block) in sorted.enumerated() {
            let start = Double(block.startLine)
            let end = Double(block.endLine + 1)
            if line < start { continue }
            if line < end {
                return block.top + (line - start) / (end - start) * block.height
            }
            let next = index + 1 < sorted.count ? sorted[index + 1] : nil
            if let next, line < Double(next.startLine) {
                let gapLines = Double(next.startLine) - end
                let fraction = gapLines > 0 ? (line - end) / gapLines : 0
                return block.bottom + fraction * (next.top - block.bottom)
            }
            if next == nil {
                return block.bottom
            }
        }
        return sorted.last?.bottom ?? 0
    }

    /// The 1-based line that contains the UTF-16 offset.
    public static func line(atUTF16Offset offset: Int, lineStarts: [Int]) -> Int {
        guard !lineStarts.isEmpty else { return 1 }
        var low = 0
        var high = lineStarts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if lineStarts[mid] <= offset { low = mid } else { high = mid - 1 }
        }
        return low + 1
    }

    /// UTF-16 offsets where each line starts. `\n`, `\r\n` and `\r` all end lines.
    public static func lineStarts(in text: NSString) -> [Int] {
        var starts = [0]
        let length = text.length
        guard length > 0 else { return starts }
        let chunk = 4096
        var buffer = [unichar](repeating: 0, count: chunk)
        var location = 0
        var previousWasCR = false
        while location < length {
            let size = min(chunk, length - location)
            text.getCharacters(&buffer, range: NSRange(location: location, length: size))
            for i in 0..<size {
                let c = buffer[i]
                let offset = location + i
                if c == 0x0A {
                    if previousWasCR {
                        starts[starts.count - 1] = offset + 1
                    } else {
                        starts.append(offset + 1)
                    }
                    previousWasCR = false
                } else if c == 0x0D {
                    starts.append(offset + 1)
                    previousWasCR = true
                } else {
                    previousWasCR = false
                }
            }
            location += size
        }
        return starts
    }
}

import Foundation

/// Converts cmark source positions (1-based line, 1-based UTF-8 byte column)
/// into UTF-16 offsets, the unit `NSString` and `NSTextView` use.
struct SourceOffsets {
    private let bytes: [UInt8]
    /// UTF-8 offset of the first byte of each line.
    private let lineStartBytes: [Int]
    /// UTF-16 offset of the first character of each line.
    private let lineStartUTF16: [Int]

    init(_ text: String) {
        bytes = Array(text.utf8)
        var byteStarts = [0]
        var utf16Starts = [0]
        var utf16 = 0
        var index = 0
        let count = bytes.count
        while index < count {
            let byte = bytes[index]
            utf16 += Self.utf16Width(ofLeadByte: byte)
            index += 1
            if byte == 0x0A {
                byteStarts.append(index)
                utf16Starts.append(utf16)
            } else if byte == 0x0D {
                if index < count && bytes[index] == 0x0A {
                    utf16 += 1
                    index += 1
                }
                byteStarts.append(index)
                utf16Starts.append(utf16)
            }
        }
        lineStartBytes = byteStarts
        lineStartUTF16 = utf16Starts
        utf16Length = utf16
    }

    /// The length of the whole text in UTF-16 units.
    let utf16Length: Int

    var lineCount: Int { lineStartBytes.count }

    /// UTF-16 offset for a 1-based line and 1-based byte column. Clamped to the text.
    func offset(line: Int, column: Int) -> Int {
        guard line >= 1 else { return 0 }
        guard line <= lineStartBytes.count else { return utf16Length }
        let lineIndex = line - 1
        let startByte = lineStartBytes[lineIndex]
        let targetByte = min(startByte + max(column - 1, 0), bytes.count)
        var utf16 = lineStartUTF16[lineIndex]
        var index = startByte
        while index < targetByte {
            utf16 += Self.utf16Width(ofLeadByte: bytes[index])
            index += 1
        }
        return utf16
    }

    /// The UTF-16 offset where a 1-based line starts.
    func lineStart(_ line: Int) -> Int {
        guard line >= 1 else { return 0 }
        guard line <= lineStartUTF16.count else { return utf16Length }
        return lineStartUTF16[line - 1]
    }

    /// How many UTF-16 units the character starting with this byte takes.
    /// Continuation bytes count as zero.
    @inline(__always)
    static func utf16Width(ofLeadByte byte: UInt8) -> Int {
        switch byte {
        case 0x00...0x7F: return 1
        case 0x80...0xBF: return 0
        case 0xC0...0xEF: return 1
        default: return 2
        }
    }
}

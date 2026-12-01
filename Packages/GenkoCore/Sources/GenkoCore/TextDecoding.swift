import Foundation

/// Reads and writes the bytes of a text document.
///
/// Genko always saves UTF-8 without a byte order mark. When opening, it accepts
/// UTF-8 (with or without a byte order mark), UTF-16 with a byte order mark, and
/// falls back to Windows-1252 for older files that aren't valid UTF-8.
public enum TextDecoding {
    private static let utf8BOM: [UInt8] = [0xEF, 0xBB, 0xBF]

    /// Decodes `data` as text, or returns `nil` if it can't be read as text.
    public static func decode(_ data: Data) -> String? {
        if data.isEmpty {
            return ""
        }
        if data.starts(with: utf8BOM) {
            return String(data: data.dropFirst(utf8BOM.count), encoding: .utf8)
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        if data.contains(0) {
            // A NUL byte in something that isn't UTF-16 means it isn't a text file.
            return nil
        }
        return String(data: data, encoding: .windowsCP1252)
    }

    /// Encodes `text` as UTF-8 without a byte order mark.
    public static func encode(_ text: String) -> Data {
        Data(text.utf8)
    }
}

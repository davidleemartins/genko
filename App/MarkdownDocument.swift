import SwiftUI
import UniformTypeIdentifiers
import GenkoCore

extension UTType {
    /// Markdown files (`.md`, `.markdown`). Declared in Info.plist as an imported type.
    static let markdownDocument = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

/// A Markdown or plain-text file. The file's text is the whole document.
struct MarkdownDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.markdownDocument, .plainText] }
    static var writableContentTypes: [UTType] { [.markdownDocument, .plainText] }

    var text: String

    init(text: String = "") {
        self.text = text
    }

    init(data: Data) throws {
        guard let text = TextDecoding.decode(data) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try self.init(data: data)
    }

    func data() -> Data {
        TextDecoding.encode(text)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data())
    }
}

import SwiftUI
import UniformTypeIdentifiers
import GenkoCore

extension UTType {
    /// Markdown files (`.md`, `.markdown`). Declared in Info.plist as an imported type.
    static let markdownDocument = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

/// A Markdown or plain-text file. The file's text is the whole document.
///
/// This is a reference document so that the editor's own undo stack marks it as
/// edited. A value-type `FileDocument` registers an undo action for every write
/// through its binding, which would fight with the text view's undo.
final class MarkdownDocument: ReferenceFileDocument {
    static var readableContentTypes: [UTType] { [.markdownDocument, .plainText] }
    static var writableContentTypes: [UTType] { [.markdownDocument, .plainText] }

    /// The document's text. The editor keeps this current as you type.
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

    convenience init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try self.init(data: data)
    }

    func data() -> Data {
        TextDecoding.encode(text)
    }

    func snapshot(contentType: UTType) throws -> String {
        text
    }

    func fileWrapper(snapshot: String, configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: TextDecoding.encode(snapshot))
    }
}

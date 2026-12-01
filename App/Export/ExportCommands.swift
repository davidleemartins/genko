import GenkoCore
import SwiftUI

/// File → Export, File → Print… and Edit → Copy as HTML / Rich Text.
struct ExportCommands: Commands {
    @FocusedValue(\.documentExporter) private var exporter

    var body: some Commands {
        CommandGroup(after: .importExport) {
            Menu("Export") {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    if format == .docx { Divider() }
                    Button(format.menuTitle) { exporter?.export(format) }
                }
            }
            .disabled(exporter == nil)
        }
        CommandGroup(replacing: .printItem) {
            Button("Page Setup…") { NSApp.runPageLayout(nil) }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Print…") { exporter?.print() }
                .keyboardShortcut("p")
                .disabled(exporter == nil)
        }
        CommandGroup(after: .pasteboard) {
            Button("Copy as HTML") { exporter?.copyAsHTML() }
                .disabled(exporter == nil)
            Button("Copy as Rich Text") { exporter?.copyAsRichText() }
                .disabled(exporter == nil)
        }
    }
}

/// Lets the menus export the focused window's document.
struct DocumentExporterKey: FocusedValueKey {
    typealias Value = DocumentExporter
}

extension FocusedValues {
    var documentExporter: DocumentExporter? {
        get { self[DocumentExporterKey.self] }
        set { self[DocumentExporterKey.self] = newValue }
    }
}

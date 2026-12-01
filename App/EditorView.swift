import SwiftUI

/// A plain text editor. Milestone 1 replaces it with the styled NSTextView editor.
struct EditorView: View {
    @Binding var text: String

    var body: some View {
        TextEditor(text: $text)
            .font(.system(size: 15))
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(Color(nsColor: .textBackgroundColor))
            .frame(minWidth: 480, minHeight: 360)
    }
}

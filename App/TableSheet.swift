import SwiftUI

/// Asks how big a table to insert.
struct TableSheet: View {
    @Binding var isPresented: Bool
    let insert: (_ rows: Int, _ columns: Int) -> Void

    @State private var rows = 3
    @State private var columns = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Insert Table").font(.headline)
            Form {
                Stepper("Columns: \(columns)", value: $columns, in: 1...20)
                Stepper("Rows: \(rows)", value: $rows, in: 1...50)
            }
            Text("Rows don't count the header row.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Insert") {
                    isPresented = false
                    insert(rows, columns)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 280)
    }
}

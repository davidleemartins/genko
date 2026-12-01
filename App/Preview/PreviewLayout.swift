import Foundation

/// Where the preview appears when it's shown.
enum PreviewLayout: String, CaseIterable, Identifiable {
    case sideBySide
    case previewOnly
    case separateWindow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sideBySide: return "Side by Side"
        case .previewOnly: return "Preview Only"
        case .separateWindow: return "Separate Window"
        }
    }
}

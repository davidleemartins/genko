import GenkoCore
import SwiftUI

/// Which count the status bar shows.
enum StatusStat: String, CaseIterable, Identifiable {
    case words, characters, sentences, paragraphs, readingTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .words: return "Words"
        case .characters: return "Characters"
        case .sentences: return "Sentences"
        case .paragraphs: return "Paragraphs"
        case .readingTime: return "Reading Time"
        }
    }

    func label(for counts: TextCounts) -> String {
        switch self {
        case .words: return Self.count(counts.words, "word", "words")
        case .characters: return Self.count(counts.characters, "character", "characters")
        case .sentences: return Self.count(counts.sentences, "sentence", "sentences")
        case .paragraphs: return Self.count(counts.paragraphs, "paragraph", "paragraphs")
        case .readingTime: return Self.readingTime(counts.readingMinutes)
        }
    }

    static func count(_ value: Int, _ singular: String, _ plural: String) -> String {
        value == 1 ? "1 \(singular)" : "\(value.formatted()) \(plural)"
    }

    static func readingTime(_ minutes: Int) -> String {
        minutes == 0 ? "No reading time" : "\(minutes.formatted()) min read"
    }
}

/// The slim bar under the editor. Clicking the count shows every count.
struct StatusBar: View {
    let counts: TextCounts
    var draftMode = false
    @AppStorage(PreferenceKey.statusStat) private var statName = StatusStat.words.rawValue
    @State private var showDetails = false

    private var stat: StatusStat {
        StatusStat(rawValue: statName) ?? .words
    }

    var body: some View {
        HStack {
            if draftMode {
                Text("Draft Mode")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .help("You can only add text. Turn it off in View → Draft Mode.")
                    .accessibilityIdentifier("draftModeLabel")
            }
            Spacer()
            Button {
                showDetails.toggle()
            } label: {
                Text(stat.label(for: counts))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .buttonStyle(.plain)
            .help("Show statistics")
            .accessibilityIdentifier("statusStat")
            .accessibilityLabel("Statistics")
            .accessibilityValue(stat.label(for: counts))
            .accessibilityHint("Shows every count, and lets you pick the one shown here")
            .popover(isPresented: $showDetails, arrowEdge: .top) {
                StatisticsDetails(counts: counts, statName: $statName)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 24)
    }
}

/// Every count, and which one the status bar shows.
struct StatisticsDetails: View {
    let counts: TextCounts
    @Binding var statName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                row("Words", counts.words.formatted())
                row("Characters", counts.characters.formatted())
                row("Without spaces", counts.charactersExcludingSpaces.formatted())
                row("Sentences", counts.sentences.formatted())
                row("Paragraphs", counts.paragraphs.formatted())
                row("Reading time", StatusStat.readingTime(counts.readingMinutes))
            }
            Divider()
            Picker("Status bar shows", selection: $statName) {
                ForEach(StatusStat.allCases) { stat in
                    Text(stat.title).tag(stat.rawValue)
                }
            }
            .fixedSize()
            Text("Reading time assumes \(TextStatistics.wordsPerMinute) words a minute.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(minWidth: 240)
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Text(value).monospacedDigit().gridColumnAlignment(.trailing)
        }
    }
}

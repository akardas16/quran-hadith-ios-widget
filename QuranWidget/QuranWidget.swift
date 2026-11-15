import WidgetKit
import SwiftUI

// MARK: - Timeline

struct ContentEntry: TimelineEntry {
    let date: Date
    let item: ContentItem
}

/// A placeholder used before data is available / in previews.
private let placeholderItem = ContentItem(
    kind: .quran,
    reference: "Fâtiha Suresi, 1. Ayet",
    text: "Rahman ve Rahim olan Allah'ın adıyla"
)

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> ContentEntry {
        ContentEntry(date: Date(), item: placeholderItem)
    }

    func getSnapshot(in context: Context, completion: @escaping (ContentEntry) -> Void) {
        let item = (try? ContentStore.shared?.item()) ?? placeholderItem
        completion(ContentEntry(date: Date(), item: item))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ContentEntry>) -> Void) {
        guard let store = ContentStore.shared else {
            completion(Timeline(entries: [ContentEntry(date: Date(), item: placeholderItem)],
                                policy: .after(Date().addingTimeInterval(ContentStore.rotationInterval))))
            return
        }
        // Build entries for the next several 4-hour windows so the system can
        // rotate content on schedule without waking the extension each time.
        let upcoming = store.upcomingEntries(windows: 8)
        let entries = upcoming.map { ContentEntry(date: $0.date, item: $0.item) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

struct QuranWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: ContentEntry

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .accessoryRectangular:
            rectangularView
        case .accessoryInline:
            Text(entry.item.text)
        default:
            mediumLargeView
        }
    }

    // Small: short snippet + kind icon.
    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(entry.item.kind.title, systemImage: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)
            Text(entry.item.text)
                .font(.system(size: 13, weight: .regular))
                .lineLimit(5)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(entry.item.reference)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // Medium / Large: fuller text + reference.
    private var mediumLargeView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(entry.item.kind.title, systemImage: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(entry.item.text)
                .font(.system(size: family == .systemLarge ? 18 : 15, weight: .regular))
                .lineSpacing(family == .systemLarge ? 6 : 3)
                .lineLimit(family == .systemLarge ? 12 : 5)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(entry.item.reference)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // Lock-screen rectangular.
    private var rectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.item.text)
                .font(.caption)
                .lineLimit(2)
            Text(entry.item.reference)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var icon: String {
        entry.item.kind == .quran ? "book.closed.fill" : "quote.bubble.fill"
    }
}

// MARK: - Widget

struct QuranWidget: Widget {
    let kind = "QuranWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            QuranWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    Color.black
                }
                .foregroundStyle(.white)
        }
        .configurationDisplayName("Ayet & Hadis")
        .description("Her 4 saatte bir Kur'an-ı Kerim'den bir ayet veya bir hadis-i şerif gösterir.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryRectangular, .accessoryInline
        ])
    }
}

#Preview(as: .systemMedium) {
    QuranWidget()
} timeline: {
    ContentEntry(date: Date(), item: placeholderItem)
    ContentEntry(date: Date(), item: ContentItem(
        kind: .hadith,
        reference: "Sahih-i Buhari, Hadis No: 1",
        text: "Ameller ancak niyetlere göredir ve her kişi için ancak niyet ettiği şey vardır."
    ))
}

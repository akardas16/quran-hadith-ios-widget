import SwiftUI

/// Root reader: two tabs — a random Kur'an verse and a random hadith.
struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            ReaderView(kind: .quran)
                .tabItem { Label("Ayet", systemImage: "book.closed.fill") }

            ReaderView(kind: .hadith)
                .tabItem { Label("Hadis", systemImage: "quote.bubble.fill") }
        }
        .tint(.white)
        // Ask for notification permission and schedule the first batch.
        .task {
            NotificationScheduler.requestAuthorizationAndSchedule()
        }
        // Top up the scheduled notification queue when returning to the foreground.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                NotificationScheduler.scheduleUpcoming()
            }
        }
    }
}

/// A single tab showing one item of a fixed kind, with a shuffle button that
/// loads a new random item from that pool.
struct ReaderView: View {
    let kind: ContentItem.Kind

    /// Item currently displayed. Defaults to the deterministic item for the
    /// current 4-hour window (the same one the matching widget shows).
    @State private var item: ContentItem?

    init(kind: ContentItem.Kind) {
        self.kind = kind
        _item = State(initialValue: try? ContentStore.shared?.item(kind: kind))
    }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            if let item {
                content(for: item)
            } else {
                missingDataView
            }
        }
    }

    // MARK: - Main content

    private func content(for item: ContentItem) -> some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text(item.text)
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(8)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Divider().opacity(0.4)

                    Label(item.reference, systemImage: "bookmark.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }

            footer
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(systemName: kind == .quran ? "book.closed.fill" : "quote.bubble.fill")
                .font(.title2)
                .foregroundStyle(.white)
            Text(kind.title)
                .font(.headline)
                .foregroundStyle(.white)
            Text("Rastgele \(kind == .quran ? "ayet" : "hadis")")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var footer: some View {
        Button {
            withAnimation(.easeInOut) {
                item = (try? ContentStore.shared?.randomItem(kind: kind)) ?? item
            }
        } label: {
            Label("Rastgele göster", systemImage: "shuffle")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(.white.opacity(0.2), in: Capsule())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var missingDataView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.white)
            Text("İçerik yüklenemedi")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Veri dosyaları bulunamadı.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding()
    }

    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.05, green: 0.25, blue: 0.22),
                Color(red: 0.02, green: 0.13, blue: 0.16)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

#Preview {
    ContentView()
}

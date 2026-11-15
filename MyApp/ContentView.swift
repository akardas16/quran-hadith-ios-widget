import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    /// Item currently displayed. Defaults to the deterministic item for the
    /// current 4-hour window (the same one the widget shows).
    @State private var item: ContentItem? = try? ContentStore.shared?.item()

    /// When the current 4-hour window ends (and the widget content changes).
    private var nextChange: Date {
        guard let store = ContentStore.shared else { return Date() }
        return store.bucketStart(for: Date()).addingTimeInterval(ContentStore.rotationInterval)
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
        // Ask for notification permission and schedule the first batch.
        .task {
            NotificationScheduler.requestAuthorizationAndSchedule()
        }
        // Refresh to the current window's item when returning to the foreground,
        // and top up the scheduled notification queue.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                item = try? ContentStore.shared?.item()
                NotificationScheduler.scheduleUpcoming()
            }
        }
        // Opening via the widget just shows the current item.
        .onOpenURL { _ in
            item = try? ContentStore.shared?.item()
        }
    }

    // MARK: - Main content

    private func content(for item: ContentItem) -> some View {
        VStack(spacing: 0) {
            header(for: item.kind)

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

    private func header(for kind: ContentItem.Kind) -> some View {
        VStack(spacing: 6) {
            Image(systemName: kind == .quran ? "book.closed.fill" : "quote.bubble.fill")
                .font(.title2)
                .foregroundStyle(.white)
            Text(kind.title)
                .font(.headline)
                .foregroundStyle(.white)
            Text("Her 4 saatte bir yenilenir")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Text("Sonraki: \(nextChange.formatted(date: .omitted, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))

            Button {
                withAnimation(.easeInOut) {
                    item = try? ContentStore.shared?.randomItem()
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
        }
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

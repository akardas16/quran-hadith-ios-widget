import Foundation

/// Reads the bundled Quran + hadith dataset without loading it all into memory.
///
/// The dataset ships as two files, present in both the app and widget bundles:
///   * `content.jsonl` — one JSON object per line: `{"t","r","x"}`
///   * `content.idx`   — binary offset index: magic `QHW1`, UInt32 count,
///                       then `count` pairs of (UInt32 offset, UInt32 length)
///                       pointing into `content.jsonl`.
///
/// Only the small index and the single requested line are read, so this stays
/// well within the widget extension's tight memory budget even though the full
/// dataset is ~28 MB.
struct ContentStore {

    /// Window length for rotating content: 4 hours.
    static let rotationInterval: TimeInterval = 4 * 60 * 60

    enum StoreError: Error { case missingFiles, badIndex, outOfRange, decodeFailed }

    private let idxURL: URL
    private let jsonlURL: URL
    let count: Int
    /// Number of Quran verses, which occupy indices `0..<quranCount`; hadiths
    /// occupy `quranCount..<count`. Read from the bundled `content.meta` file.
    let quranCount: Int

    /// Shared default instance backed by the main bundle's resources.
    static let shared = try? ContentStore()

    init(bundle: Bundle = .main) throws {
        guard
            let idx = bundle.url(forResource: "content", withExtension: "idx"),
            let jsonl = bundle.url(forResource: "content", withExtension: "jsonl")
        else { throw StoreError.missingFiles }

        self.idxURL = idx
        self.jsonlURL = jsonl

        // Read only the 8-byte header to learn the item count.
        let handle = try FileHandle(forReadingFrom: idx)
        defer { try? handle.close() }
        guard let header = try handle.read(upToCount: 8), header.count == 8 else {
            throw StoreError.badIndex
        }
        guard header.prefix(4) == Data("QHW1".utf8) else { throw StoreError.badIndex }
        self.count = Int(header.subdata(in: 4..<8).toUInt32LE())
        guard count > 0 else { throw StoreError.badIndex }

        // Load the Quran/hadith split (falls back to the whole dataset).
        var quran = 0
        if let metaURL = bundle.url(forResource: "content", withExtension: "meta"),
           let data = try? Data(contentsOf: metaURL),
           let meta = try? JSONDecoder().decode(Meta.self, from: data) {
            quran = max(0, min(meta.quran, count))
        }
        self.quranCount = quran
    }

    private struct Meta: Codable { let quran: Int; let hadith: Int; let total: Int }

    /// Fetch the item at a given index (0..<count) by seeking into the files.
    func item(at index: Int) throws -> ContentItem {
        guard index >= 0 && index < count else { throw StoreError.outOfRange }

        let idxHandle = try FileHandle(forReadingFrom: idxURL)
        defer { try? idxHandle.close() }
        try idxHandle.seek(toOffset: UInt64(8 + index * 8))
        guard let entry = try idxHandle.read(upToCount: 8), entry.count == 8 else {
            throw StoreError.badIndex
        }
        let offset = entry.subdata(in: 0..<4).toUInt32LE()
        let length = entry.subdata(in: 4..<8).toUInt32LE()

        let dataHandle = try FileHandle(forReadingFrom: jsonlURL)
        defer { try? dataHandle.close() }
        try dataHandle.seek(toOffset: UInt64(offset))
        guard let raw = try dataHandle.read(upToCount: Int(length)), !raw.isEmpty else {
            throw StoreError.decodeFailed
        }
        do {
            return try JSONDecoder().decode(ContentItem.self, from: raw)
        } catch {
            throw StoreError.decodeFailed
        }
    }

    // MARK: - Deterministic selection

    /// The 4-hour window index for a given date.
    func bucket(for date: Date) -> Int {
        Int(floor(date.timeIntervalSince1970 / Self.rotationInterval))
    }

    /// The start date of the 4-hour window a date falls in.
    func bucketStart(for date: Date) -> Date {
        Date(timeIntervalSince1970: Double(bucket(for: date)) * Self.rotationInterval)
    }

    /// Deterministic item index for a given 4-hour window. The same window always
    /// maps to the same item across both the app and the widget (no shared state
    /// needed), while consecutive windows jump around the dataset pseudo-randomly.
    ///
    /// Selection alternates by window parity so the content stays balanced even
    /// though hadiths vastly outnumber verses: even windows show a Quran verse,
    /// odd windows a hadith. If one pool is empty, it falls back to the other.
    func index(forBucket bucket: Int) -> Int {
        let hash = Self.splitmix64(UInt64(bitPattern: Int64(bucket)))
        let hadithCount = count - quranCount
        let wantQuran = (bucket % 2 == 0)

        if wantQuran && quranCount > 0 {
            return Int(hash % UInt64(quranCount))
        } else if hadithCount > 0 {
            return quranCount + Int(hash % UInt64(hadithCount))
        } else {
            return Int(hash % UInt64(count)) // only one pool exists
        }
    }

    /// Deterministic item index restricted to a single pool (Quran-only or
    /// hadith-only) for a given 4-hour window. Used by the separate "Ayet" and
    /// "Hadis" widgets, each of which rotates through only its own content.
    ///
    /// A per-kind salt keeps the two pools from jumping in lockstep, so the two
    /// widgets don't visibly change in sync. Falls back to the whole dataset if
    /// the requested pool is empty.
    func index(forBucket bucket: Int, kind: ContentItem.Kind) -> Int {
        let salt: UInt64 = (kind == .hadith) ? 0xD1B54A32D192ED03 : 0
        let hash = Self.splitmix64(UInt64(bitPattern: Int64(bucket)) ^ salt)
        let hadithCount = count - quranCount

        switch kind {
        case .quran:
            guard quranCount > 0 else { return Int(hash % UInt64(count)) }
            return Int(hash % UInt64(quranCount))
        case .hadith:
            guard hadithCount > 0 else { return Int(hash % UInt64(count)) }
            return quranCount + Int(hash % UInt64(hadithCount))
        }
    }

    /// The content item for the 4-hour window containing `date` (default: now).
    func item(for date: Date = Date()) throws -> ContentItem {
        try item(at: index(forBucket: bucket(for: date)))
    }

    /// The content item of a specific kind for the 4-hour window containing `date`.
    func item(for date: Date = Date(), kind: ContentItem.Kind) throws -> ContentItem {
        try item(at: index(forBucket: bucket(for: date), kind: kind))
    }

    /// Item for a window plus its start date — convenient for building widget timelines.
    func timelineEntry(for date: Date) throws -> (date: Date, item: ContentItem) {
        let b = bucket(for: date)
        return (bucketStart(for: date), try item(at: index(forBucket: b)))
    }

    /// Entries covering `windows` consecutive 4-hour buckets starting at `date`.
    func upcomingEntries(from date: Date = Date(), windows: Int = 8) -> [(date: Date, item: ContentItem)] {
        let startBucket = bucket(for: date)
        var result: [(Date, ContentItem)] = []
        for offset in 0..<max(1, windows) {
            let b = startBucket + offset
            let start = Date(timeIntervalSince1970: Double(b) * Self.rotationInterval)
            if let item = try? item(at: index(forBucket: b)) {
                result.append((start, item))
            }
        }
        return result
    }

    /// Entries of a specific kind covering `windows` consecutive 4-hour buckets
    /// starting at `date` — used to build the separate Ayet / Hadis widget timelines.
    func upcomingEntries(from date: Date = Date(), windows: Int = 8, kind: ContentItem.Kind) -> [(date: Date, item: ContentItem)] {
        let startBucket = bucket(for: date)
        var result: [(Date, ContentItem)] = []
        for offset in 0..<max(1, windows) {
            let b = startBucket + offset
            let start = Date(timeIntervalSince1970: Double(b) * Self.rotationInterval)
            if let item = try? item(at: index(forBucket: b, kind: kind)) {
                result.append((start, item))
            }
        }
        return result
    }

    /// A uniformly random item (used for a manual "refresh" button in the app).
    func randomItem() throws -> ContentItem {
        try item(at: Int.random(in: 0..<count))
    }

    /// A uniformly random item restricted to a single pool (Quran-only or
    /// hadith-only) — backs the shuffle button in each of the app's two tabs.
    func randomItem(kind: ContentItem.Kind) throws -> ContentItem {
        let hadithCount = count - quranCount
        switch kind {
        case .quran:
            guard quranCount > 0 else { throw StoreError.outOfRange }
            return try item(at: Int.random(in: 0..<quranCount))
        case .hadith:
            guard hadithCount > 0 else { throw StoreError.outOfRange }
            return try item(at: quranCount + Int.random(in: 0..<hadithCount))
        }
    }

    // SplitMix64 — a tiny, high-quality, deterministic integer hash. Stable across
    // processes and OS versions, unlike Swift's built-in Hasher.
    static func splitmix64(_ input: UInt64) -> UInt64 {
        var z = input &+ 0x9E3779B97F4A7C15
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

private extension Data {
    /// Interpret the first 4 bytes as a little-endian UInt32.
    func toUInt32LE() -> UInt32 {
        var value: UInt32 = 0
        for (i, byte) in self.prefix(4).enumerated() {
            value |= UInt32(byte) << (8 * i)
        }
        return value
    }
}

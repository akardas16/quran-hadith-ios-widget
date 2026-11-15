import Foundation

/// A single piece of content shown by the app and widget:
/// either a Quran verse ("q") or a hadith ("h").
struct ContentItem: Identifiable, Hashable, Codable {
    enum Kind: String, Codable {
        case quran = "q"
        case hadith = "h"

        /// Turkish label for the kind of content.
        var title: String {
            switch self {
            case .quran: return "Kur'an-ı Kerim"
            case .hadith: return "Hadis-i Şerif"
            }
        }
    }

    let kind: Kind
    /// Human-readable source, e.g. "Fâtiha Suresi, 1. Ayet" or "Sahih-i Buhari, Hadis No: 1".
    let reference: String
    /// The Turkish text of the verse / hadith.
    let text: String

    /// Stable identity (reference is unique within the dataset).
    var id: String { reference }

    private enum CodingKeys: String, CodingKey {
        case kind = "t"
        case reference = "r"
        case text = "x"
    }
}

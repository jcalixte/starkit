import Foundation

public enum Keyword {
    /// A **Keyword** typed alone yields an empty **Input** instead of none, because `entry.gleam`'s
    /// decoder expects one to be present.
    public static func split(_ typed: String) -> (keyword: String, input: String) {
        let text = typed.drop(while: \.isWhitespace)
        guard let space = text.firstIndex(where: \.isWhitespace) else {
            return (String(text), "")
        }
        return (String(text[..<space]), String(text[space...].drop(while: \.isWhitespace)))
    }

    public static func matches(_ keyword: String, in catalogue: [Manifest]) -> [Manifest] {
        guard !keyword.isEmpty else { return catalogue }
        let typed = keyword.lowercased()

        // Partitioned, because `sorted(by:)` is not documented to be stable, and inside a band the
        // order is the catalogue's own.
        let ranked = catalogue.compactMap { manifest in
            band(of: manifest, matching: typed).map { (manifest, $0) }
        }
        return (0...3).flatMap { band in ranked.filter { $0.1 == band }.map(\.0) }
    }

    /// Lower is better; `nil` is no match. `typed` must already be lowercased.
    static func band(of manifest: Manifest, matching typed: String) -> Int? {
        let keyword = manifest.keyword.lowercased()
        let others = manifest.otherKeywords.map { $0.lowercased() }
        if keyword == typed { return 0 }
        if others.contains(typed) { return 1 }
        if keyword.hasPrefix(typed) { return 2 }
        if others.contains(where: { $0.hasPrefix(typed) }) { return 3 }
        return nil
    }

    public enum Resolution: Equatable, Sendable {
        /// The canonical **Keyword**.
        case one(String)

        /// Not a refusal: the **Catalogue** is a cache and may be stale, so the caller carries on
        /// with what was typed.
        case unknown

        case several([String])
    }

    /// Exact matches only, unlike the bar: a terminal shows nothing between the typed word and the
    /// **Effects**, so a prefix must not select a **Script**.
    public static func resolve(_ typed: String, in catalogue: [Manifest]) -> Resolution {
        guard !typed.isEmpty else { return .unknown }
        let typed = typed.lowercased()

        let exact = catalogue.compactMap { manifest -> (String, Int)? in
            guard let band = band(of: manifest, matching: typed), band <= 1 else { return nil }
            return (manifest.keyword, band)
        }
        guard let best = exact.map(\.1).min() else { return .unknown }

        let winners = exact.filter { $0.1 == best }.map(\.0)
        return winners.count == 1 ? .one(winners[0]) : .several(winners)
    }
}

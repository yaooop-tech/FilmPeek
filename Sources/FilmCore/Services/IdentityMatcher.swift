import Foundation

public enum IdentityMatcher {
    public static func searchLanguage(_ title: String) -> String {
        let scalars = title.unicodeScalars.map(\.value)
        if scalars.contains(where: { (0x0E00...0x0E7F).contains($0) }) { return "th" }
        if scalars.contains(where: { (0x3040...0x30FF).contains($0) }) { return "ja" }
        if scalars.contains(where: { (0xAC00...0xD7AF).contains($0) }) { return "ko" }
        if scalars.contains(where: { (0x4E00...0x9FFF).contains($0) }) { return "zh" }
        return "en"
    }

    /// Use published titles rather than machine-translating a title into a new, unverified identity.
    public static func searchNames(_ item: MediaItem) -> [String] {
        var names: [String] = []
        let original = item.originalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !original.isEmpty { names.append(original) }
        if let range = original.range(of: "[A-Za-z][A-Za-z0-9 :,'’&.!?–—-]*", options: .regularExpression) {
            let latin = String(original[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if latin.count >= 3 { names.append(latin) }
        }
        let thaiScalars = original.unicodeScalars.filter { (0x0E00...0x0E7F).contains($0.value) || $0.value == 32 }
        let thai = String(String.UnicodeScalarView(thaiScalars)).trimmingCharacters(in: .whitespacesAndNewlines)
        if !thai.isEmpty { names.append(thai) }
        if names.count >= 3, searchLanguage(original) != "en" { names.removeFirst() }
        if !thai.isEmpty, thai.contains(" ") { names.append(thai.replacingOccurrences(of: " ", with: "")) }
        if names.isEmpty { names.append(item.title) }
        var seen = Set<String>()
        return names.filter { seen.insert($0.lowercased()).inserted }
    }

    public static func kindMatches(_ left: String, _ right: String) -> Bool {
        if left.contains("单季") || right.contains("单季") { return left.contains("单季") && right.contains("单季") }
        if left.contains("单集") || right.contains("单集") { return left.contains("单集") && right.contains("单集") }
        if left == "影视作品" || right == "影视作品" { return true }
        return left.contains("剧") == right.contains("剧")
    }

    private static func season(_ item: MediaItem) -> Int? {
        item.externalIDs["season_number"].flatMap(Int.init) ?? CatalogClient.seasonNumber(item.title)
    }

    /// Shared identifiers are useful only when the two sources agree on the scope and other IDs.
    static func compatible(_ item: MediaItem, _ candidate: MediaItem) -> Bool {
        guard kindMatches(item.kind, candidate.kind) else { return false }
        for key in ["wikidata", "series_wikidata", "imdb_series", "imdb", "douban", "tomatoes", "metacritic"] {
            if let a = item.externalIDs[key], let b = candidate.externalIDs[key], a != b { return false }
        }
        if let a = item.url(for: .imdb), let b = candidate.url(for: .imdb), a != b { return false }
        if item.kind.contains("单季"), let a = season(item), let b = season(candidate), a != b { return false }
        return true
    }

    public static func wikiMatch(_ item: MediaItem, candidates: [MediaItem]) -> MediaItem? {
        let candidates = candidates.filter { compatible(item, $0) }
        let sameID = candidates.filter { candidate in
            ["douban", "imdb"].contains { key in item.externalIDs[key] != nil && item.externalIDs[key] == candidate.externalIDs[key] }
        }
        if sameID.count == 1 { return sameID.first }
        guard !item.year.isEmpty else { return nil }
        let names = Set((searchNames(item) + [item.title] + item.aliases).map(MediaQuery.normalized).filter { !$0.isEmpty })
        let matches = candidates.filter { candidate in
            guard candidate.year == item.year else { return false }
            if item.kind.contains("单季") {
                guard let number = season(item), number == season(candidate) else { return false }
            }
            return !names.isDisjoint(with: ([candidate.title, candidate.originalTitle] + candidate.aliases).map(MediaQuery.normalized))
        }
        return matches.count == 1 ? matches.first : nil
    }
}

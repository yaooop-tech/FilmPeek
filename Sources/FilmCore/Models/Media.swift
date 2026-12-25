import Foundation

public enum RatingSite: String, Codable, CaseIterable, Identifiable, Sendable {
    case imdb, douban, tomatoes, metacritic
    public var id: String { rawValue }
    public var title: String {
        switch self { case .imdb: return "IMDb"; case .douban: return "豆瓣"; case .tomatoes: return "烂番茄"; case .metacritic: return "Metacritic" }
    }
    public var metric: String {
        switch self { case .imdb, .douban: return "用户评分"; case .tomatoes: return "影评人新鲜度"; case .metacritic: return "Metascore · 影评人" }
    }
    public var scale: Double { self == .imdb || self == .douban ? 10 : 100 }
    public func detailURL(id: String?) -> URL? {
        guard let id else { return nil }
        let rule: String
        let base: String
        switch self {
        case .imdb: rule = "^tt[0-9]{7,12}$"; base = "https://www.imdb.com/title/"
        case .douban: rule = "^[1-9][0-9]{3,12}$"; base = "https://movie.douban.com/subject/"
        case .tomatoes: rule = "^(m|tv)/[a-zA-Z0-9_-]+(?:/s[0-9]{1,3})?$"; base = "https://www.rottentomatoes.com/"
        case .metacritic: rule = "^(movie|tv)/[a-zA-Z0-9_-]+(?:/season-[0-9]{1,3})?$"; base = "https://www.metacritic.com/"
        }
        guard id.range(of: rule, options: .regularExpression) != nil else { return nil }
        return URL(string: base + id + "/")
    }
    public func validatedURL(_ value: String?) -> URL? {
        guard let value, let url = URL(string: value), url.scheme == "https", url.user == nil, url.password == nil else { return nil }
        let expected = [RatingSite.imdb: "www.imdb.com", .douban: "movie.douban.com", .tomatoes: "www.rottentomatoes.com", .metacritic: "www.metacritic.com"][self]!
        guard url.host == expected, url.port == nil else { return nil }
        var path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if self == .imdb { guard path.hasPrefix("title/") else { return nil }; path.removeFirst(6) }
        if self == .douban { guard path.hasPrefix("subject/") else { return nil }; path.removeFirst(8) }
        return detailURL(id: path)
    }
}

public struct MediaItem: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var originalTitle: String
    public var year: String
    public var kind: String
    public var summary: String
    public var aliases: [String]
    public var externalIDs: [String: String]
    public var posterURL: URL?
    public var details: MediaDetails?
    public init(id: String, title: String, originalTitle: String = "", year: String = "", kind: String = "影视作品", summary: String = "", aliases: [String] = [], externalIDs: [String: String] = [:], posterURL: URL? = nil, details: MediaDetails? = nil) {
        self.id = id; self.title = title; self.originalTitle = originalTitle; self.year = year; self.kind = kind; self.summary = summary; self.aliases = aliases; self.externalIDs = externalIDs; self.posterURL = posterURL
        self.details = details
    }
    public func url(for site: RatingSite) -> URL? { site.detailURL(id: externalIDs[site.rawValue] ?? (site == .imdb ? externalIDs["imdb_series"] : nil)) }
}

public struct RatingResult: Codable, Sendable {
    public enum State: String, Codable, Sendable { case ready, unavailable, verification, failed }
    public var site: RatingSite
    public var value: Double?
    public var votes: Int?
    public var url: URL?
    public var state: State
    public var note: String
    public var source: String
    public var fetchedAt: Date
    public var scope: String?
    public var details: MediaDetails?
    public init(site: RatingSite, value: Double? = nil, votes: Int? = nil, url: URL? = nil, state: State = .unavailable, note: String = "", source: String = "", fetchedAt: Date = Date()) {
        self.site = site; self.value = value; self.votes = votes; self.url = url; self.state = state; self.note = note; self.source = source; self.fetchedAt = fetchedAt
    }
    public var displayValue: String {
        guard let value else { return "—" }
        return site.scale == 10 ? String(format: "%.1f", value) : String(format: "%.0f", value)
    }
}

public struct MediaQuery: Sendable {
    public var title: String
    public var year: String?
    private var unbracketedTitle: String?

    public init(_ input: String) throws {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 120 else { throw LookupError.message("请选中一部影视作品的名称，最多 120 个字。") }
        var title = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        if let range = title.range(of: "[（(\\s]+((?:19|20)[0-9]{2})[)）]?\\s*$", options: .regularExpression) {
            // A bare year can also be part of the title, as in Blade Runner 2049.
            if title[range].allSatisfy({ $0.isWhitespace || $0.isNumber }) {
                unbracketedTitle = TitleNormalizer.clean(title)
            }
            year = String(title[range]).filter(\.isNumber)
            title.removeSubrange(range)
        }
        title = TitleNormalizer.clean(title)
        guard !Self.normalized(title).isEmpty else { throw LookupError.message("请同时提供影视名称。") }
        self.title = title
    }
    var literalFallback: MediaQuery? {
        guard let unbracketedTitle else { return nil }
        var query = self
        query.title = unbracketedTitle
        query.year = nil
        query.unbracketedTitle = nil
        return query
    }
    public static func normalized(_ text: String) -> String {
        TitleNormalizer.simplified(text).folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)).joined()
    }
    public func preferred(in items: [MediaItem]) -> MediaItem? {
        let matches = exactMatches(in: items)
        if !matches.isEmpty { return matches.count == 1 ? matches[0] : nil }
        guard let fallback = literalFallback else { return nil }
        return fallback.preferred(in: items)
    }
    func exactMatches(in items: [MediaItem]) -> [MediaItem] {
        let target = Self.normalized(title)
        guard !target.isEmpty else { return [] }
        let exact = items.filter { item in
            (year == nil || item.year == year) && ([item.title, item.originalTitle, item.details?.nativeTitle ?? ""] + item.aliases).contains { Self.normalized($0) == target }
        }
        if !exact.isEmpty { return exact }
        let parts = TitleNormalizer.bilingualParts(title).map(Self.normalized)
        guard parts.count == 2 else { return [] }
        return items.filter { item in
            let names = Set(([item.title, item.originalTitle, item.details?.nativeTitle ?? ""] + item.aliases).map(Self.normalized))
            return (year == nil || item.year == year) && parts.allSatisfy { names.contains($0) }
        }
    }

    // Joined scripts can form one real title (Hello！树先生) or two aliases (危笑Smile).
    private var joinedScripts: Bool {
        title.range(of: #"\p{Latin}[！!?？:：]?\p{Han}|\p{Han}[！!?？:：]?\p{Latin}"#, options: .regularExpression) != nil
    }
    public var wikiSearchTerms: [String] {
        let parts = TitleNormalizer.bilingualParts(title)
        let names = parts.isEmpty ? [title] : (joinedScripts ? [title] + parts : parts)
        return TitleNormalizer.unique(names.flatMap { TitleNormalizer.containsHan($0) ? [TitleNormalizer.simplified($0), TitleNormalizer.traditional($0)] : [$0] })
    }
    public var doubanSearchTerms: [String] {
        let parts = TitleNormalizer.bilingualParts(title)
        if let first = parts.first, joinedScripts {
            return TitleNormalizer.unique([title, first].map(TitleNormalizer.simplified))
        }
        return [TitleNormalizer.simplified(parts.first ?? title)]
    }
    public var cacheKey: String {
        // A fallback for "Title 1984" must never be reused for a strict "Title (1984)".
        let prefix = unbracketedTitle == nil && !joinedScripts ? "search-v5:" : "search-v6:"
        return prefix + Self.normalized(title) + ":" + (year ?? "") + (unbracketedTitle == nil ? "" : ":bare")
    }
}

public enum LookupError: LocalizedError {
    case message(String)
    public var errorDescription: String? { switch self { case .message(let text): return text } }
}

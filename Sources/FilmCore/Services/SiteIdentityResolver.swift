import Foundation

public struct SiteSearchMatch: Sendable, Equatable {
    public var id: String
    public var title: String
    public var year: String
    public var kind: String
    public var imdbID: String?
    public init(id: String, title: String, year: String, kind: String, imdbID: String? = nil) {
        self.id = id; self.title = title; self.year = year; self.kind = kind; self.imdbID = imdbID
    }
}

public struct SiteIdentityResolver: Sendable {
    public init() {}
    public func complete(_ original: MediaItem) async -> MediaItem {
        // A whole-series search result must never silently replace a season/episode.
        guard !original.year.isEmpty, !original.kind.contains("单季"), !original.kind.contains("单集") else { return original }
        let names = IdentityMatcher.searchNames(original).filter { IdentityMatcher.searchLanguage($0) != "zh" }
        guard !names.isEmpty else { return original }
        // Use Wikidata IDs and the official local dataset for IMDb, never its website.
        let identified = original
        return await withTaskGroup(of: (RatingSite, SiteSearchMatch?).self, returning: MediaItem.self) { group in
            for site in [RatingSite.tomatoes, .metacritic] where identified.url(for: site) == nil {
                group.addTask {
                    var matches: [SiteSearchMatch] = []
                    for name in names.prefix(2) {
                        if Task.isCancelled { break }
                        matches += (try? await search(site, title: name)) ?? []
                    }
                    return (site, Self.match(identified, candidates: matches))
                }
            }
            var item = identified
            for await (site, match) in group {
                guard let match, site.detailURL(id: match.id) != nil else { continue }
                item.externalIDs[site.rawValue] = match.id
            }
            return item
        }
    }

    public static func match(_ item: MediaItem, candidates: [SiteSearchMatch]) -> SiteSearchMatch? {
        let names = Set((IdentityMatcher.searchNames(item) + [item.title] + item.aliases).map(MediaQuery.normalized).filter { !$0.isEmpty })
        let accepted = candidates.filter { candidate in
            guard IdentityMatcher.kindMatches(item.kind, candidate.kind) else { return false }
            if let imdb = item.externalIDs["imdb"], let reference = candidate.imdbID { return imdb == reference }
            return !item.year.isEmpty && candidate.year == item.year && names.contains(MediaQuery.normalized(candidate.title))
        }
        let unique = Dictionary(accepted.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return unique.count == 1 ? unique.values.first : nil
    }

    private func search(_ site: RatingSite, title: String) async throws -> [SiteSearchMatch] {
        let url: URL
        switch site {
        case .tomatoes: url = HTTPClient.url("https://www.rottentomatoes.com/search", ["search": title])
        case .metacritic:
            var components = URLComponents(string: "https://www.metacritic.com")!
            components.path = "/search/\(title)/"
            url = components.url!
        case .douban, .imdb: return []
        }
        let data = try await HTTPClient.shared.data(url)
        return Self.parseHTML(String(decoding: data, as: UTF8.self), site: site)
    }

    public static func parseHTML(_ html: String, site: RatingSite) -> [SiteSearchMatch] {
        if site == .tomatoes {
            return captures("<search-page-media-row\\b[\\s\\S]*?</search-page-media-row>", html).compactMap { row in
                guard let href = capture("<a[^>]+href=[\"']([^\"']+)[\"']", row),
                      let url = site.validatedURL(href.hasPrefix("/") ? "https://www.rottentomatoes.com" + href : href),
                      let title = capture("<a[^>]+slot=[\"']title[\"'][^>]*>([\\s\\S]*?)</a>", row) else { return nil }
                let isTV = url.path.hasPrefix("/tv/")
                let year = capture(isTV ? "start-?year=[\"']([0-9]{4})" : "release-?year=[\"']([0-9]{4})", row) ?? ""
                return SiteSearchMatch(id: url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")), title: plain(title), year: year, kind: isTV ? "电视剧" : "电影")
            }
        }
        if site == .metacritic {
            return captures("<a\\b[^>]*href=[\"']/(?:movie|tv)/[^\"']+[\"'][^>]*>[\\s\\S]*?</a>", html).compactMap { row in
                guard row.contains("search-item"), let href = capture("href=[\"']([^\"']+)[\"']", row),
                      let url = site.validatedURL("https://www.metacritic.com" + href),
                      let title = capture("<p[^>]*>([^<]+)</p>", row) else { return nil }
                let year = capture("<span>(?:[A-Za-z]+ [0-9]{1,2}, )?((?:19|20)[0-9]{2})</span>", row) ?? ""
                let imdb = capture("(?:/|-)(tt[0-9]{7,12})\\.jpg", row)
                return SiteSearchMatch(id: url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")), title: plain(title), year: year, kind: url.path.hasPrefix("/tv/") ? "电视剧" : "电影", imdbID: imdb)
            }
        }
        return []
    }

    private static func captures(_ pattern: String, _ text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { Range($0.range, in: text).map { String(text[$0]) } }
    }
    private static func capture(_ pattern: String, _ text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#x27;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

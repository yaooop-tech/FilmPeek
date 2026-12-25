import Foundation

public struct CatalogResults: Sendable { public var items: [MediaItem]; public var warning: String? }

public struct CatalogClient: Sendable {
    private let http = HTTPClient.shared
    public init() {}

    public func search(_ query: MediaQuery, earlyMatch: (@Sendable (MediaItem) async -> Void)? = nil) async throws -> CatalogResults {
        try await Self.resolve(query) { try await candidates($0, earlyMatch: earlyMatch) }
    }

    static func resolve(_ query: MediaQuery, lookup: (MediaQuery) async throws -> CatalogResults) async throws -> CatalogResults {
        let response = try await lookup(query)
        let filtered = response.items.filter { query.year == nil || query.year == $0.year }
        if let literal = query.literalFallback, query.exactMatches(in: filtered).isEmpty {
            // Prefix searches often include the complete title. Avoid another network round trip then.
            let existing = literal.exactMatches(in: response.items)
            if !existing.isEmpty { return CatalogResults(items: Array(existing.prefix(12)), warning: response.warning) }
            try Task.checkCancellation()
            let retry: CatalogResults
            do { retry = try await lookup(literal) }
            catch {
                guard !filtered.isEmpty, !Task.isCancelled else { throw error }
                return CatalogResults(items: Array(filtered.prefix(12)), warning: response.warning)
            }
            let matches = literal.exactMatches(in: retry.items)
            if !matches.isEmpty { return CatalogResults(items: Array(matches.prefix(12)), warning: retry.warning) }
        }
        return CatalogResults(items: Array(filtered.prefix(12)), warning: response.warning)
    }

    private func candidates(_ query: MediaQuery, earlyMatch: (@Sendable (MediaItem) async -> Void)?) async throws -> CatalogResults {
        async let wiki = Result.capture { try await wikiSearch(query.wikiSearchTerms) }
        async let douban = Result.capture {
            var items: [MediaItem] = []
            for title in query.doubanSearchTerms {
                try Task.checkCancellation()
                let batch: [MediaItem]
                do { batch = try await doubanSearch(title) }
                catch { if items.isEmpty { throw error }; break }
                for item in batch where !items.contains(where: { $0.id == item.id }) { items.append(item) }
                if !query.exactMatches(in: items).isEmpty { break }
            }
            if let item = query.preferred(in: items), query.year == nil || query.year == item.year { await earlyMatch?(item) }
            return items
        }
        let (w, d) = await (wiki, douban)
        try Task.checkCancellation()
        var items = (try? w.get()) ?? []
        for other in (try? d.get()) ?? [] {
            if let index = items.firstIndex(where: {
                $0.externalIDs["douban"] == other.externalIDs["douban"] && IdentityMatcher.compatible($0, other)
            }) {
                items[index].posterURL = other.posterURL
                if items[index].year.isEmpty { items[index].year = other.year }
                items[index].aliases.append(other.title)
                if !other.originalTitle.isEmpty { items[index].aliases.append(other.originalTitle) }
                if items[index].title == items[index].originalTitle { items[index].title = other.title }
            } else { items.append(other) }
        }
        let exactName = MediaQuery.normalized(query.title)
        let parts = TitleNormalizer.bilingualParts(query.title).map(MediaQuery.normalized)
        let ranked = items.map { item -> (item: MediaItem, score: Int) in
            let names = Set(([item.title, item.originalTitle, item.details?.nativeTitle ?? ""] + item.aliases).map(MediaQuery.normalized))
            let matchedParts = parts.filter { names.contains($0) }.count
            return (item, (names.contains(exactName) ? 100 : 0) + matchedParts * 30 + item.externalIDs.count)
        }
        if items.isEmpty, case .failure = w, case .failure = d { throw LookupError.message("暂时无法连接影视目录，请检查网络后重试。") }
        let warning: String? = { if case .failure = w { return "国际影片目录暂时不可用，部分来源链接可能缺失。" }; return nil }()
        return CatalogResults(items: ranked.sorted { $0.score > $1.score }.map(\.item), warning: warning)
    }

    public func enrich(_ item: MediaItem) async -> MediaItem {
        guard RatingSite.allCases.contains(where: { item.url(for: $0) == nil }) else { return item }
        let names = IdentityMatcher.searchNames(item)
        let results = (try? await wikiSearch(Array(names.prefix(3)), limit: 20)) ?? []
        return await SiteIdentityResolver().complete(Self.mergeIdentity(item, results: results))
    }

    static func mergeIdentity(_ item: MediaItem, results: [MediaItem]) -> MediaItem {
        var found = IdentityMatcher.wikiMatch(item, candidates: results)
        if found == nil, let season = Self.seasonNumber(item.title), !item.year.isEmpty, !MediaQuery.normalized(item.originalTitle).isEmpty {
            let parents = results.filter { $0.kind == "电视剧" && MediaQuery.normalized($0.originalTitle) == MediaQuery.normalized(item.originalTitle) }
            if parents.count == 1, let parent = parents.first {
                let matches = results.filter {
                    $0.externalIDs["series_wikidata"] == parent.id && $0.externalIDs["season_number"] == String(season)
                        && $0.year == item.year && IdentityMatcher.compatible(item, $0)
                }
                if matches.count == 1 { found = matches.first }
            }
        }
        var match = found ?? item
        for (key, value) in item.externalIDs where match.externalIDs[key] == nil { match.externalIDs[key] = value }
        // If an exact season match lacks its own IMDb page, fall back only to its explicit parent.
        if match.kind.contains("单季"), match.url(for: .imdb) == nil,
           let parentID = match.externalIDs["series_wikidata"],
           let parent = results.first(where: { $0.id == parentID && $0.kind == "电视剧" }),
           let series = parent.externalIDs["imdb"], RatingSite.imdb.detailURL(id: series) != nil {
            match.externalIDs["imdb_series"] = series
        }
        match.posterURL = item.posterURL ?? match.posterURL
        match.aliases += [item.title, item.originalTitle] + item.aliases
        match.title = item.title
        return match
    }

    public static func seasonNumber(_ title: String) -> Int? {
        guard let range = title.range(of: "(?<=第)[一二三四五六七八九十0-9]+(?=季)", options: .regularExpression) else { return nil }
        let raw = String(title[range])
        if let number = Int(raw), number > 0 { return number }
        let digits: [Character: Int] = ["一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
        if let index = raw.firstIndex(of: "十") {
            let left = raw[..<index].first.flatMap { digits[$0] } ?? 1
            let right = raw[raw.index(after: index)...].first.flatMap { digits[$0] } ?? 0
            return left * 10 + right
        }
        return raw.count == 1 ? raw.first.flatMap { digits[$0] } : nil
    }

    private func wikiSearch(_ titles: [String], limit: Int = 7) async throws -> [MediaItem] {
        struct Hit: Sendable { let id: String; let alias: String }
        let hits = try await withThrowingTaskGroup(of: [Hit].self, returning: [Hit].self) { group in
            for title in titles {
                group.addTask {
                    let language = IdentityMatcher.searchLanguage(title)
                    let url = HTTPClient.url("https://www.wikidata.org/w/api.php", ["action": "wbsearchentities", "search": title, "language": language, "format": "json", "type": "item", "limit": String(limit)])
                    guard let json = try await http.json(url) as? [String: Any], let rows = json["search"] as? [[String: Any]] else { return [] }
                    return rows.compactMap { row in
                        guard let id = row["id"] as? String else { return nil }
                        return Hit(id: id, alias: (row["match"] as? [String: Any])?["text"] as? String ?? "")
                    }
                }
            }
            var result: [Hit] = []; var lastError: Error?
            while !group.isEmpty {
                do { if let batch = try await group.next() { result += batch } }
                catch { lastError = error }
            }
            if result.isEmpty, let lastError { throw lastError }
            return result
        }
        let ids = Array(Set(hits.map(\.id))).sorted().prefix(50)
        guard !ids.isEmpty else { return [] }
        let languages = Set(["zh-cn", "zh", "zh-hans", "zh-hant", "zh-tw", "en"] + titles.map(IdentityMatcher.searchLanguage)).sorted().joined(separator: "|")
        let detailURL = HTTPClient.url("https://www.wikidata.org/w/api.php", ["action": "wbgetentities", "ids": ids.joined(separator: "|"), "props": "labels|descriptions|aliases|claims", "languages": languages, "format": "json"])
        guard let detail = try await http.json(detailURL) as? [String: Any], let entities = detail["entities"] as? [String: [String: Any]] else { return [] }
        return ids.compactMap { id in
            guard var item = entities[id].flatMap({ Self.parseEntity(id: id, entity: $0) }) else { return nil }
            item.aliases += hits.filter { $0.id == id && !$0.alias.isEmpty }.map(\.alias)
            return item
        }
    }

    public static func parseEntity(id: String, entity: [String: Any]) -> MediaItem? {
        let claims = entity["claims"] as? [String: [[String: Any]]] ?? [:]
        func values(_ property: String) -> [Any] {
            (claims[property] ?? []).filter { ($0["rank"] as? String) != "deprecated" }.compactMap {
                (($0["mainsnak"] as? [String: Any])?["datavalue"] as? [String: Any])?["value"]
            }
        }
        func string(_ property: String) -> String? { values(property).first as? String }
        let types = values("P31").compactMap { ($0 as? [String: Any])?["id"] as? String }
        let knownTypes: Set<String> = ["Q11424", "Q5398426", "Q15416", "Q581714", "Q3464665", "Q21191270", "Q24869", "Q506240", "Q1259759"]
        // IMDb also identifies people and games; an IMDb ID alone never proves a film match.
        guard !types.contains("Q5"), !types.contains("Q7889"), !knownTypes.isDisjoint(with: types) || string("P4947") != nil || string("P4983") != nil || string("P4529") != nil else { return nil }
        let labels = entity["labels"] as? [String: [String: String]] ?? [:]
        let descriptions = entity["descriptions"] as? [String: [String: String]] ?? [:]
        func localized(_ source: [String: [String: String]]) -> String { ["zh-cn", "zh-hans", "zh", "zh-hant", "zh-tw", "en"].compactMap { source[$0]?["value"] }.first ?? "" }
        let title = localized(labels)
        guard !title.isEmpty else { return nil }
        let dates = (values("P577") + values("P580")).compactMap { ($0 as? [String: Any])?["time"] as? String }
        let year = dates.first.map { String($0.dropFirst().prefix(4)) } ?? ""
        let kind: String
        if types.contains("Q3464665") { kind = "剧集 · 单季" }
        else if types.contains("Q21191270") { kind = "剧集 · 单集" }
        else if types.contains("Q581714") { kind = "动画剧集" }
        else if string("P4983") != nil || types.contains("Q5398426") || types.contains("Q15416") || types.contains("Q1259759") { kind = "电视剧" }
        else { kind = "电影" }
        var ids: [String: String] = ["wikidata": id]
        if kind == "剧集 · 单季", let member = claims["P179"]?.first,
           let parent = ((member["mainsnak"] as? [String: Any])?["datavalue"] as? [String: Any])?["value"] as? [String: Any] {
            ids["series_wikidata"] = parent["id"] as? String
            if let qualifiers = member["qualifiers"] as? [String: [[String: Any]]],
               let ordinal = qualifiers["P1545"]?.first?["datavalue"] as? [String: Any] { ids["season_number"] = ordinal["value"] as? String }
        }
        for (site, property) in [("imdb", "P345"), ("douban", "P4529"), ("tomatoes", "P1258"), ("metacritic", "P1712"), ("tmdb", kind == "电视剧" ? "P4983" : "P4947")] {
            if let value = string(property) { ids[site] = value }
        }
        let titleClaims = (claims["P1476"] ?? []).filter { $0["rank"] as? String != "deprecated" }
        let orderedTitles = titleClaims.filter { $0["rank"] as? String == "preferred" } + titleClaims.filter { $0["rank"] as? String != "preferred" }
        let originalTitles = orderedTitles.compactMap { claim -> String? in
            let value = ((claim["mainsnak"] as? [String: Any])?["datavalue"] as? [String: Any])?["value"] as? [String: Any]
            return value?["text"] as? String
        }
        // A series duration can be its complete running time; only use unambiguous film/episode lengths.
        let runtime = !kind.contains("剧") || kind.contains("单集")
            ? values("P2047").compactMap { ($0 as? [String: Any]).flatMap(MediaDetails.minutes(wikiQuantity:)) }.first : nil
        let details = MediaDetails(nativeTitle: originalTitles.first, runtimeMinutes: runtime)
        let aliases = (entity["aliases"] as? [String: [[String: String]]] ?? [:]).values.flatMap { $0.compactMap { $0["value"] } } + labels.values.compactMap { $0["value"] } + originalTitles
        return MediaItem(id: id, title: title, originalTitle: labels["en"]?["value"] ?? "", year: year, kind: kind, summary: localized(descriptions), aliases: aliases, externalIDs: ids, details: details)
    }

    private func doubanSearch(_ title: String) async throws -> [MediaItem] {
        let url = HTTPClient.url("https://movie.douban.com/j/subject_suggest", ["q": title])
        guard let entries = try await http.json(url) as? [[String: Any]] else { return [] }
        return entries.compactMap { entry in
            guard let id = entry["id"] as? String, RatingSite.douban.detailURL(id: id) != nil, let name = entry["title"] as? String else { return nil }
            var poster: URL?
            if let raw = entry["img"] as? String, let url = URL(string: raw), url.scheme == "https", url.host?.hasSuffix(".doubanio.com") == true { poster = url }
            let episode = entry["episode"] as? String ?? ""
            let kind = name.range(of: "第.+季", options: .regularExpression) != nil ? "剧集 · 单季" : (!episode.isEmpty ? "电视剧" : "影视作品")
            return MediaItem(id: "douban:" + id, title: name, originalTitle: entry["sub_title"] as? String ?? "", year: entry["year"] as? String ?? "", kind: kind, aliases: [name], externalIDs: ["douban": id], posterURL: poster)
        }
    }
}

extension Result where Failure == Error {
    static func capture(_ operation: () async throws -> Success) async -> Result<Success, Error> {
        do { return .success(try await operation()) } catch { return .failure(error) }
    }
}

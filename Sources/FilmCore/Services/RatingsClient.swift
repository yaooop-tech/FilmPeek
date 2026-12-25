import Foundation

public struct RatingsClient: Sendable {
    public init() {}
    public func fetch(site: RatingSite, item: MediaItem) async -> RatingResult {
        guard let url = item.url(for: site) else { return RatingResult(site: site, note: "尚未匹配到该站条目") }
        do {
            if site == .imdb, let id = item.externalIDs["imdb"] ?? item.externalIDs["imdb_series"] {
                var result = try await IMDbRatingsStore.shared.rating(id: id, url: url)
                if item.externalIDs["imdb"] == nil { result.scope = "整剧" }
                return result
            }
            if site == .douban, let result = try? await DoubanSummaryClient().fetch(url: url) { return result }
            try Task.checkCancellation()
            let data = try await HTTPClient.shared.data(url)
            let html = String(decoding: data, as: UTF8.self)
            if let result = RatingHTMLParser.parse(html, site: site, expectedURL: url) { return result }
            let details = RatingHTMLParser.metadata(html, site: site, expectedURL: url)
            let verification = details == nil && (site == .douban || html.contains("captcha") || html.contains("challenge"))
            var result = RatingResult(site: site, url: url, state: verification ? .verification : .unavailable, note: verification ? "需要在网页中完成读取" : "该页面暂未提供可读取的评分")
            result.details = details
            return result
        } catch is CancellationError {
            return RatingResult(site: site, url: url, state: .failed, note: "查询已取消")
        } catch {
            return RatingResult(site: site, url: url, state: site == .douban ? .verification : .failed, note: error.localizedDescription)
        }
    }

    public func aggregated(item: MediaItem, key: String) async throws -> [RatingSite: RatingResult] {
        guard !item.kind.contains("单季"), !item.kind.contains("单集"), let imdb = item.externalIDs["imdb"],
              RatingSite.imdb.detailURL(id: imdb) != nil else { return [:] }
        let kind = item.kind.contains("剧") ? "show" : "movie"
        let url = HTTPClient.url("https://api.mdblist.com/imdb/\(kind)/\(imdb)", ["apikey": key])
        guard let json = try await HTTPClient.shared.json(url) as? [String: Any], let ratings = json["ratings"] as? [[String: Any]] else { return [:] }
        var results: [RatingSite: RatingResult] = [:]
        for raw in ratings {
            guard let source = raw["source"] as? String, let site = RatingSite(rawValue: source), site != .douban, let value = RatingHTMLParser.number(raw["value"]), value >= 0, value <= site.scale else { continue }
            let votes = RatingHTMLParser.count(raw["votes"])
            if value == 0 && (votes ?? 0) == 0 { continue }
            let detail = site.validatedURL(raw["url"] as? String) ?? item.url(for: site)
            results[site] = RatingResult(site: site, value: value, votes: votes, url: detail, state: .ready, source: "MDBList 聚合数据")
        }
        return results
    }
}

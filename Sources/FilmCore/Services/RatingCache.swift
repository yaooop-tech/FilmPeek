import Foundation

public struct RatingCache: Sendable {
    private let cache: LocalCache
    public init(cache: LocalCache = .shared) { self.cache = cache }
    public static func key(site: RatingSite, url: URL) -> String? {
        guard let canonical = site.validatedURL(url.absoluteString) else { return nil }
        return "rating-url-v1:\(site.rawValue):\(canonical.absoluteString)"
    }
    public func get(site: RatingSite, item: MediaItem) async -> RatingResult? {
        guard let url = item.url(for: site), let key = Self.key(site: site, url: url) else { return nil }
        // The IMDb page may be shared by a series and a season. Scope belongs to this lookup.
        func scoped(_ saved: RatingResult) -> RatingResult {
            var result = saved
            if site == .imdb { result.scope = item.externalIDs["imdb"] == nil ? "整剧" : nil }
            return result
        }
        if let saved = await cache.get(RatingResult.self, key: key, maxAge: 30 * 86_400),
           saved.site == site, saved.state == .ready, saved.url == url { return scoped(saved) }
        // Reuse existing scores when one spelling resolves through Douban and another through Wikidata.
        let ids = Set([item.id, item.externalIDs["wikidata"], item.externalIDs["douban"].map { "douban:" + $0 }].compactMap { $0 })
        for id in ids {
            if let saved = await cache.get(RatingResult.self, key: "rating-v3:\(id):\(site.rawValue)", maxAge: 30 * 86_400),
               saved.site == site, saved.state == .ready, saved.url == url {
                try? await cache.put(saved, key: key); return scoped(saved)
            }
        }
        return nil
    }
    public func put(_ rating: RatingResult) async {
        guard rating.state == .ready, let url = rating.url, let key = Self.key(site: rating.site, url: url) else { return }
        try? await cache.put(rating, key: key)
    }
    public static func isFresh(_ rating: RatingResult, now: Date = Date()) -> Bool {
        rating.state == .ready && now.timeIntervalSince(rating.fetchedAt) < 86_400
    }
}

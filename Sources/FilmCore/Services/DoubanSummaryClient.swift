import Foundation

/// Douban's public subject summary: a small response without rendering the full page.
/// This is a website endpoint, not a versioned API; callers retain the normal-page fallback.
public struct DoubanSummaryClient: Sendable {
    public init() {}

    public func fetch(url: URL) async throws -> RatingResult? {
        guard let canonical = RatingSite.douban.validatedURL(url.absoluteString) else { return nil }
        let endpoint = HTTPClient.url("https://movie.douban.com/j/subject_abstract", ["subject_id": canonical.lastPathComponent])
        let data = try await HTTPClient.shared.data(endpoint, timeout: 2.5)
        try Task.checkCancellation()
        return Self.parse(data, expectedURL: canonical)
    }

    public static func parse(_ data: Data, expectedURL: URL) -> RatingResult? {
        guard data.count < 100_000,
              let canonical = RatingSite.douban.validatedURL(expectedURL.absoluteString),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let status = root["r"] as? Int, status == 0,
              let subject = root["subject"] as? [String: Any],
              let id = subject["id"] as? String, id == canonical.lastPathComponent,
              RatingSite.douban.validatedURL(subject["url"] as? String) == canonical,
              let rawRate = subject["rate"] as? String, let value = Double(rawRate),
              value.isFinite, value > 0, value <= 10 else { return nil }

        var result = RatingResult(site: .douban, value: value, url: canonical, state: .ready, source: "豆瓣公开条目摘要")
        let isTV = subject["is_tv"] as? Bool
        var minutes: Int?
        if let duration = subject["duration"] as? String,
           duration.range(of: #"^[0-9]{1,4}分钟$"#, options: .regularExpression) != nil,
           let number = Int(duration.dropLast(2)), (1...2_000).contains(number), isTV != nil {
            minutes = number
        }
        let details = MediaDetails(runtimeMinutes: minutes, runtimeIsEpisode: isTV == true,
                                   genres: MediaDetails.localizedGenres(subject["types"] as? [String] ?? []))
        result.details = details.isEmpty ? nil : details
        return result
    }
}

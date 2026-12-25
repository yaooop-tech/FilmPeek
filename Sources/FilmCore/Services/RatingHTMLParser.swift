import Foundation

public enum RatingHTMLParser {
    public static func parse(_ html: String, site: RatingSite, expectedURL: URL) -> RatingResult? {
        guard let safeURL = site.validatedURL(expectedURL.absoluteString) else { return nil }
        for object in mediaObjects(html, site: site, expectedURL: safeURL) {
            guard let aggregate = object["aggregateRating"] as? [String: Any],
                  let value = number(aggregate["ratingValue"]), value >= 0, value <= site.scale else { continue }
            if let scale = number(aggregate["bestRating"]), scale != site.scale { continue }
            let name = (aggregate["name"] as? String ?? "").lowercased()
            if site == .metacritic, name.contains("user") { continue }
            if site == .tomatoes, name.contains("audience") || name.contains("popcorn") { continue }
            let votes = count(aggregate["ratingCount"] ?? aggregate["reviewCount"])
            // A zero with zero reviews is a missing score, not an actual rating.
            if value == 0 && (votes ?? 0) == 0 { continue }
            var result = RatingResult(site: site, value: value, votes: votes, url: safeURL, state: .ready, source: "官方网站公开页面")
            result.details = metadata(object, html: html, site: site)
            return result
        }
        return nil
    }
    public static func metadata(_ html: String, site: RatingSite, expectedURL: URL) -> MediaDetails? {
        for object in mediaObjects(html, site: site, expectedURL: expectedURL) {
            if let details = metadata(object, html: html, site: site) { return details }
        }
        return nil
    }
    private static func metadata(_ object: [String: Any], html: String, site: RatingSite) -> MediaDetails? {
        let types = (object["@type"] as? [String]) ?? [object["@type"] as? String ?? ""]
        let series = types.contains("TVSeries") || types.contains("TVSeason")
        let perEpisode = series && site == .douban && html.contains("单集片长")
        // Metacritic currently encodes some 2h05m films as PT2M5S. Use reliable sources for runtime.
        let runtime = site != .metacritic && (!series || perEpisode) ? MediaDetails.minutes(isoDuration: object["duration"] as? String) : nil
        let genres = (object["genre"] as? [String]) ?? (object["genre"] as? String).map { [$0] } ?? []
        let details = MediaDetails(runtimeMinutes: runtime, runtimeIsEpisode: perEpisode, genres: MediaDetails.localizedGenres(genres))
        return details.isEmpty ? nil : details
    }
    private static func mediaObjects(_ html: String, site: RatingSite, expectedURL: URL) -> [[String: Any]] {
        guard let safeURL = site.validatedURL(expectedURL.absoluteString) else { return [] }
        let pattern = #"<script\b[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>([\s\S]*?)</script>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        let text = html as NSString
        var result: [[String: Any]] = []
        for match in regex.matches(in: html, range: NSRange(location: 0, length: text.length)) {
            guard let data = text.substring(with: match.range(at: 1)).data(using: .utf8), let json = try? JSONSerialization.jsonObject(with: data) else { continue }
            for object in objects(json) {
                let types = (object["@type"] as? [String]) ?? [object["@type"] as? String ?? ""]
                guard types.contains(where: { ["Movie", "TVSeries", "TVSeason", "TVEpisode", "CreativeWork"].contains($0) }) else { continue }
                if let rawURL = object["url"] as? String {
                    // Douban publishes root-relative subject URLs in its JSON-LD.
                    guard let resolved = URL(string: rawURL, relativeTo: safeURL)?.absoluteURL,
                          let canonical = site.validatedURL(resolved.absoluteString), canonical == safeURL else { continue }
                }
                result.append(object)
            }
        }
        return result
    }
    private static func objects(_ value: Any) -> [[String: Any]] {
        if let array = value as? [Any] { return array.flatMap(objects) }
        guard let object = value as? [String: Any] else { return [] }
        var result = [object]
        if let graph = object["@graph"] { result += objects(graph) }
        if let entity = object["mainEntity"] { result += objects(entity) }
        return result
    }
    public static func number(_ value: Any?) -> Double? {
        if let value = value as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(), value.doubleValue.isFinite {
            return value.doubleValue
        }
        if let text = value as? String, let number = Double(text.replacingOccurrences(of: ",", with: "")), number.isFinite {
            return number
        }
        return nil
    }
    static func count(_ value: Any?) -> Int? {
        guard let number = number(value), number >= 0 else { return nil }
        return Int(exactly: number)
    }
}

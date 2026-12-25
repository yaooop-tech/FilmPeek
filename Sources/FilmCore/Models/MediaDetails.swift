import Foundation

public struct MediaDetails: Codable, Hashable, Sendable {
    public var nativeTitle: String?
    public var runtimeMinutes: Int?
    public var runtimeIsEpisode: Bool
    public var genres: [String]

    public init(nativeTitle: String? = nil, runtimeMinutes: Int? = nil, runtimeIsEpisode: Bool = false, genres: [String] = []) {
        self.nativeTitle = nativeTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.runtimeMinutes = runtimeMinutes
        self.runtimeIsEpisode = runtimeIsEpisode
        self.genres = genres
    }
    public var isEmpty: Bool { (nativeTitle ?? "").isEmpty && runtimeMinutes == nil && genres.isEmpty }
    public var runtimeLabel: String? {
        runtimeMinutes.map { "\($0) 分钟" + (runtimeIsEpisode ? " / 集" : "") }
    }
    public func merging(_ other: MediaDetails?) -> MediaDetails {
        guard let other else { return self }
        var copy = self
        if let title = other.nativeTitle, !title.isEmpty { copy.nativeTitle = title }
        if let runtime = other.runtimeMinutes {
            copy.runtimeMinutes = runtime; copy.runtimeIsEpisode = other.runtimeIsEpisode
        }
        if !other.genres.isEmpty { copy.genres = other.genres }
        return copy
    }
    public static func minutes(isoDuration: String?) -> Int? {
        guard let duration = isoDuration,
              let regex = try? NSRegularExpression(pattern: #"^P(?:(\d+)D)?T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?$"#, options: .caseInsensitive),
              let match = regex.firstMatch(in: duration, range: NSRange(duration.startIndex..., in: duration)) else { return nil }
        func value(_ group: Int) -> Double {
            guard let range = Range(match.range(at: group), in: duration) else { return 0 }
            return Double(duration[range]) ?? 0
        }
        let minutes = value(1) * 1_440 + value(2) * 60 + value(3) + value(4) / 60
        return validatedMinutes(minutes)
    }
    public static func minutes(wikiQuantity: [String: Any]) -> Int? {
        guard let raw = wikiQuantity["amount"] as? String, let amount = Double(raw),
              let unit = wikiQuantity["unit"] as? String else { return nil }
        let factor: Double
        switch URL(string: unit)?.lastPathComponent {
        case "Q7727": factor = 1
        case "Q11574": factor = 1 / 60
        case "Q25235": factor = 60
        default: return nil
        }
        return validatedMinutes(amount * factor)
    }
    private static func validatedMinutes(_ value: Double) -> Int? {
        guard value.isFinite, value >= 1, value <= 2_000 else { return nil }
        return Int(value.rounded())
    }
    public static func localizedGenres(_ raw: [String]) -> [String] {
        let translations = ["action": "动作", "adventure": "冒险", "animation": "动画", "anime": "动画",
            "comedy": "喜剧", "crime": "犯罪", "documentary": "纪录片", "drama": "剧情", "family": "家庭",
            "fantasy": "奇幻", "history": "历史", "horror": "恐怖", "music": "音乐", "musical": "歌舞",
            "mystery": "悬疑", "romance": "爱情", "science fiction": "科幻", "sci-fi": "科幻",
            "scifi": "科幻", "thriller": "惊悚", "war": "战争", "western": "西部", "biography": "传记",
            "sport": "运动", "sports": "运动", "short": "短片", "reality": "真人秀", "reality-tv": "真人秀",
            "sci-fi & fantasy": "科幻 / 奇幻", "mystery & thriller": "悬疑 / 惊悚", "action & adventure": "动作 / 冒险"]
        var seen = Set<String>()
        return raw.flatMap { $0.components(separatedBy: CharacterSet(charactersIn: ",，")) }.compactMap { value in
            let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, value.count <= 40 else { return nil }
            let translated = translations[value.lowercased()] ?? value
            return seen.insert(translated).inserted ? translated : nil
        }
    }
}

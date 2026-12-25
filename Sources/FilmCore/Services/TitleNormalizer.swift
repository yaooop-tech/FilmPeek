import Foundation

public enum TitleNormalizer {
    public static func simplified(_ text: String) -> String {
        text.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false) ?? text
    }
    public static func traditional(_ text: String) -> String {
        text.applyingTransform(StringTransform("Simplified-Traditional"), reverse: false) ?? text
    }
    public static func containsHan(_ text: String) -> Bool {
        text.range(of: #"\p{Han}"#, options: .regularExpression) != nil
    }
    public static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "《》〈〉\"“”'‘’ ()（）[]【】|/–—-· "))
    }
    /// Retain short embedded Latin tokens in real titles such as 阿Q正传 and X战警.
    public static func bilingualParts(_ title: String) -> [String] {
        guard containsHan(title),
              let regex = try? NSRegularExpression(pattern: #"\p{Latin}[\p{Latin}0-9 :,'’&.!?–—-]*"#) else { return [] }
        let matches = regex.matches(in: title, range: NSRange(title.startIndex..., in: title)).filter {
            guard let range = Range($0.range, in: title) else { return false }
            return title[range].filter(\.isLetter).count >= 3
        }
        guard matches.count == 1, let range = Range(matches[0].range, in: title) else { return [] }
        let english = clean(String(title[range]))
        var chinese = title; chinese.removeSubrange(range); chinese = clean(chinese)
        guard containsHan(chinese), !english.isEmpty else { return [] }
        return [chinese, english]
    }
    public static func unique(_ terms: [String]) -> [String] {
        var seen = Set<String>()
        return terms.map(clean).filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }
}

import Foundation
import FilmCore

@main struct FilmProbe {
    static func main() async {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            let text = args.first ?? "盗梦空间"
            let query = try MediaQuery(text)
            let start = Date()
            if args.contains("--first-douban") {
                // No FilmPeek cache: reproduce early summary fetching alongside catalog resolution.
                let prefetch = SummaryPrefetch()
                let response = try await CatalogClient().search(query) { item in await prefetch.start(item) }
                guard let item = query.preferred(in: response.items), let url = item.url(for: .douban) else {
                    print("AMBIGUOUS_OR_MISSING — requires user choice"); return
                }
                let rating = await prefetch.result(for: url)
                print("FIRST_DOUBAN \(item.title) \(item.year) \(rating?.displayValue ?? "—") elapsed=\(String(format: "%.3f", Date().timeIntervalSince(start)))s cache=none source=\(rating?.source ?? "unavailable")")
                return
            }
            let response = try await CatalogClient().search(query)
            for item in response.items { print("CANDIDATE \(item.id) | \(item.title) | \(item.year) | \(item.kind) | \(item.externalIDs)") }
            guard let match = query.preferred(in: response.items) ?? (response.items.count == 1 ? response.items.first : nil) else {
                print("AMBIGUOUS_OR_MISSING — requires user choice"); return
            }
            let selected = await CatalogClient().enrich(match)
            print("SELECTED \(selected.id) | \(selected.originalTitle) | \(selected.externalIDs) after \(String(format: "%.2f", Date().timeIntervalSince(start)))s")
            print("METADATA native=\(selected.details?.nativeTitle ?? "unknown") runtime=\(selected.details?.runtimeLabel ?? "unknown")")
            if args.contains("--catalog-only") { return }
            await withTaskGroup(of: RatingResult.self) { group in
                for site in RatingSite.allCases { group.addTask { await RatingsClient().fetch(site: site, item: selected) } }
                for await rating in group {
                    print("RATING \(rating.site.rawValue) \(rating.state.rawValue) \(rating.displayValue) \(rating.url?.absoluteString ?? "no-url") \(rating.note) elapsed=\(String(format: "%.2f", Date().timeIntervalSince(start)))s")
                    if let details = rating.details { print("DETAILS \(rating.site.rawValue) runtime=\(details.runtimeLabel ?? "unknown") genres=\(details.genres.joined(separator: ","))") }
                }
            }
        } catch { print("ERROR \(error.localizedDescription)"); exit(1) }
    }
}

private actor SummaryPrefetch {
    private var pending: (url: URL, task: Task<RatingResult?, Never>)?
    func start(_ item: MediaItem) {
        guard let url = item.url(for: .douban) else { return }
        pending = (url, Task { try? await DoubanSummaryClient().fetch(url: url) })
    }
    func result(for url: URL) async -> RatingResult? {
        if let pending, pending.url == url { return await pending.task.value }
        return try? await DoubanSummaryClient().fetch(url: url)
    }
}

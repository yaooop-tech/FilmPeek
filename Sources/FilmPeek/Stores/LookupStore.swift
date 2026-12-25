import SwiftUI
import FilmCore
import OSLog

struct WebReadRequest: Identifiable {
    enum Purpose { case readRating, details }
    let id = UUID()
    let mediaID: String
    let title: String
    let site: RatingSite
    let url: URL
    var automatic = false
    var purpose: Purpose = .readRating
}

@MainActor final class LookupStore: ObservableObject {
    static let shared = LookupStore()
    @Published var queryText = ""
    @Published var queryFocusRequest = UUID()
    @Published var candidates: [MediaItem] = [] {
        didSet { highlighted = nil }
    }
    @Published private(set) var highlighted: Int?
    func moveHighlight(_ direction: Int) {
        guard !candidates.isEmpty else { return }
        let current = highlighted ?? (direction == 1 ? -1 : candidates.count)
        highlighted = max(0, min(candidates.count - 1, current + direction))
    }
    func submit() {
        if let index = highlighted, candidates.indices.contains(index) { choose(candidates[index]) }
        else { search() }
    }
    @Published var selected: MediaItem?
    @Published var ratings: [RatingSite: RatingResult] = [:]
    @Published var loading: Set<RatingSite> = []
    @Published var searching = false
    @Published var message = ""
    @Published var hasSearched = false
    @Published var browserRequest: WebReadRequest?
    @Published var preparingIMDb = false
    private var task: Task<Void, Never>?
    private var generation = UUID()
    private let catalog = CatalogClient()
    private let client = RatingsClient()
    private var catalogDetails: MediaDetails?
    private let ratingCache = RatingCache()
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "LookupTiming")
    private var queryStartedAt = Date()
    private var earlyDouban: (token: UUID, url: URL, task: Task<RatingResult, Never>)?
    private var autoDetailToken: UUID?
    private enum LookupEvent: Sendable {
        case identity(MediaItem)
        case rating(RatingResult)
        case aggregated([RatingSite: RatingResult])
    }
    var allowsAutomaticReader = true
    private struct LastResult: Codable {
        let selected: MediaItem
        let ratings: [RatingSite: RatingResult]
        let candidates: [MediaItem]
    }
    private static let lastKey = "last-visible-result.v1"
    private var shouldSaveLast = false
    private var lastResult: LastResult?
    private var checkedIndex = false
    private var historyGeneration = UUID()
    var hasLastResult: Bool { selected != nil || lastResult != nil }
    var hasDoubanLink: Bool { (selected ?? lastResult?.selected)?.url(for: .douban) != nil }

    func restoreLastResult() async {
        let current = historyGeneration
        let saved = await LocalCache.shared.get(LastResult.self, key: Self.lastKey, maxAge: 86_400)
        if current == historyGeneration, lastResult == nil, !shouldSaveLast { lastResult = saved }
    }
    func presentLastResult(details: Bool) {
        if selected == nil, let lastResult {
            task?.cancel(); generation = UUID(); cancelPrefetch()
            selected = lastResult.selected; ratings = lastResult.ratings; candidates = lastResult.candidates
            loading = []; searching = false; catalogDetails = selected?.details
        }
        if details { showDoubanDetails() } else { WindowRouter.shared.present() }
    }
    func saveLastResult() async {
        guard shouldSaveLast, let lastResult else { return }
        try? await LocalCache.shared.put(lastResult, key: Self.lastKey)
    }
    func clearCache() async throws {
        historyGeneration = UUID()
        lastResult = nil; shouldSaveLast = false
        reset()
        try await LocalCache.shared.clear()
    }
    private func rememberResult() {
        guard let selected else { return }
        lastResult = LastResult(selected: selected, ratings: ratings, candidates: candidates)
        shouldSaveLast = true
    }

    var isBusy: Bool { searching || !loading.isEmpty }

    func reset() {
        cancelPrefetch()
        task?.cancel(); generation = UUID()
        queryText = ""; candidates = []; selected = nil; ratings = [:]; loading = []
        searching = false; message = ""; hasSearched = false; preparingIMDb = false
        // A still-open details window belongs to the reader until another title is submitted.
        if browserRequest?.purpose == .readRating { browserRequest = nil }
        queryFocusRequest = UUID()
    }

    func editQuery(_ value: String) {
        guard value != queryText, selected == nil else { return }
        queryText = value
        if searching || !candidates.isEmpty || !message.isEmpty {
            cancelPrefetch()
            task?.cancel(); task = nil; generation = UUID()
            searching = false; hasSearched = false; candidates = []; message = ""
        }
    }

    func cardDismissed() {
        allowsAutomaticReader = false
        rememberResult()
        stopUnusedWork()
    }
    func stopUnusedWork() {
        guard !allowsAutomaticReader, browserRequest == nil else { return }
        rememberResult()
        cancelPrefetch()
        task?.cancel(); task = nil; generation = UUID()
        loading = []; searching = false; preparingIMDb = false
        Task { await LocalCache.shared.closeWhenIdle() }
    }

    func search(_ input: String? = nil) {
        if let input { queryText = input }
        let query: MediaQuery
        do { query = try MediaQuery(queryText) }
        catch {
            cancelPrefetch()
            task?.cancel(); task = nil; generation = UUID()
            candidates = []; searching = false; message = error.localizedDescription
            return
        }
        queryStartedAt = Date()
        cancelPrefetch()
        queryText = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        task?.cancel(); generation = UUID()
        let token = generation
        selected = nil; ratings = [:]; loading = []; candidates = []; message = ""; browserRequest = nil
        searching = true; hasSearched = true
        task = Task {
            do {
                let key = query.cacheKey
                let items: [MediaItem]
                if let cached = await cachedCandidates(query) { items = cached }
                else {
                    let response = try await catalog.search(query) { [self] item in
                        await prefetchDouban(item, token: token)
                    }
                    guard token == generation, !Task.isCancelled else { return }
                    items = response.items; message = response.warning ?? ""
                    if !items.isEmpty { try? await LocalCache.shared.put(items, key: key) }
                }
                guard token == generation, !Task.isCancelled else { return }
                candidates = items; searching = false
                if items.isEmpty {
                    message = message.isEmpty ? "未找到匹配。试试原名，或在片名后加上年份。" : message
                }
                if let preferred = query.preferred(in: items) { await load(preferred, token: token, force: false) }
            } catch {
                guard token == generation else { return }
                searching = false; message = error.localizedDescription
            }
        }
    }

    func choose(_ item: MediaItem, force: Bool = false) {
        cancelPrefetch()
        highlighted = nil
        queryStartedAt = Date()
        task?.cancel(); generation = UUID(); browserRequest = nil
        let token = generation
        task = Task { await load(item, token: token, force: force) }
    }
    private func cachedCandidates(_ query: MediaQuery) async -> [MediaItem]? {
        if let cached = await LocalCache.shared.get([MediaItem].self, key: query.cacheKey, maxAge: 7 * 86_400) { return cached }
        // A legacy prefix/year key may describe a different film from a literal title.
        if query.cacheKey.hasPrefix("search-v6:") { return nil }
        let terms = TitleNormalizer.unique([query.title] + query.wikiSearchTerms)
        for term in terms {
            let suffix = MediaQuery.normalized(term) + ":" + (query.year ?? "")
            for version in ["search-v5:", "search-v4:"] {
                if let cached = await LocalCache.shared.get([MediaItem].self, key: version + suffix, maxAge: 7 * 86_400),
                   query.preferred(in: cached) != nil { return cached }
            }
        }
        return nil
    }
    func showCandidates() {
        cancelPrefetch()
        task?.cancel(); generation = UUID(); loading = []; selected = nil; browserRequest = nil
        queryFocusRequest = UUID()
    }
    private func load(_ original: MediaItem, token: UUID, force: Bool) async {
        guard token == generation, !Task.isCancelled else { return }
        selected = original; searching = false; ratings = [:]; loading = Set(RatingSite.allCases)
        catalogDetails = original.details
        let cachedIdentity = force ? nil : await LocalCache.shared.get(MediaItem.self, key: "identity-v5:" + original.id, maxAge: 3600)
        guard token == generation, !Task.isCancelled else { return }
        let initial = cachedIdentity ?? original
        selected = initial; catalogDetails = initial.details
        presentAutomaticDetails(initial, token: token)
        let installed = await IMDbRatingsStore.shared.isInstalled
        guard token == generation, !Task.isCancelled else { return }
        // Only consider a refresh when someone actually looks up a title.
        if installed, !checkedIndex {
            checkedIndex = true
            Task {
                guard let date = await IMDbRatingsStore.shared.updatedAt, Date().timeIntervalSince(date) > 86_400,
                      self.allowsAutomaticReader else { return }
                Standby.shared.beginMaintenance()
                defer { Standby.shared.endMaintenance() }
                try? await IMDbRatingsStore.shared.update()
            }
        }
        preparingIMDb = !installed
        let needsIdentity = cachedIdentity == nil && RatingSite.allCases.contains { initial.url(for: $0) == nil }
        let apiKey = CredentialStore.read()
        await withTaskGroup(of: LookupEvent.self) { group in
            var scheduled = Set<RatingSite>()
            var aggregatedStarted = false
            // Existing links and scores are useful immediately; finding other links runs alongside them.
            if needsIdentity { group.addTask { [catalog] in .identity(await catalog.enrich(initial)) } }
            await scheduleAvailable(initial, token: token, force: force, scheduled: &scheduled, group: &group)
            guard token == generation, !Task.isCancelled else { group.cancelAll(); return }
            if !apiKey.isEmpty, initial.externalIDs["imdb"] != nil, !loading.isEmpty {
                aggregatedStarted = true
                group.addTask { [client] in .aggregated((try? await client.aggregated(item: initial, key: apiKey)) ?? [:]) }
            }
            if !needsIdentity { finishUnmatched(initial) }
            for await event in group {
                guard token == generation, !Task.isCancelled else { group.cancelAll(); continue }
                switch event {
                case .identity(let item):
                    selected = item; catalogDetails = item.details; updateDetails()
                    presentAutomaticDetails(item, token: token)
                    try? await LocalCache.shared.put(item, key: "identity-v5:" + original.id)
                    guard token == generation, !Task.isCancelled else { group.cancelAll(); continue }
                    await scheduleAvailable(item, token: token, force: force, scheduled: &scheduled, group: &group)
                    guard token == generation, !Task.isCancelled else { group.cancelAll(); continue }
                    finishUnmatched(item)
                    if !apiKey.isEmpty, !aggregatedStarted, item.externalIDs["imdb"] != nil, !loading.isEmpty {
                        aggregatedStarted = true
                        group.addTask { [client] in .aggregated((try? await client.aggregated(item: item, key: apiKey)) ?? [:]) }
                    }
                case .rating(let incoming):
                    guard incoming.url == selected?.url(for: incoming.site) else { continue }
                    apply(incoming, cached: false)
                    await ratingCache.put(incoming)
                case .aggregated(let batch):
                    for incoming in batch.values where ratings[incoming.site]?.state != .ready && incoming.url == selected?.url(for: incoming.site) {
                        guard token == generation, !Task.isCancelled else { break }
                        apply(incoming, cached: false); await ratingCache.put(incoming)
                    }
                }
            }
        }
    }
    private func scheduleAvailable(_ item: MediaItem, token: UUID, force: Bool, scheduled: inout Set<RatingSite>, group: inout TaskGroup<LookupEvent>) async {
        for site in RatingSite.allCases where !scheduled.contains(site) && item.url(for: site) != nil {
            let cached = await ratingCache.get(site: site, item: item)
            guard token == generation, !Task.isCancelled else { group.cancelAll(); return }
            scheduled.insert(site)
            if let cached {
                apply(cached, cached: true)
                if !force, RatingCache.isFresh(cached) { continue }
                loading.insert(site)
            }
            group.addTask { .rating(await self.fetch(site: site, item: item)) }
        }
    }
    private func fetch(site: RatingSite, item: MediaItem) async -> RatingResult {
        guard !Task.isCancelled else { return RatingResult(site: site, state: .failed) }
        if site == .imdb, !(await IMDbRatingsStore.shared.isInstalled) {
            Standby.shared.beginMaintenance()
            defer { Standby.shared.endMaintenance() }
            return await client.fetch(site: site, item: item)
        }
        if site == .douban, let url = item.url(for: site) {
            if let earlyDouban, earlyDouban.token == generation, earlyDouban.url == url { return await earlyDouban.task.value }
            return await fetchDouban(url: url)
        }
        return await client.fetch(site: site, item: item)
    }
    private func prefetchDouban(_ item: MediaItem, token: UUID) async {
        guard token == generation, !Task.isCancelled, let url = item.url(for: .douban) else { return }
        if let cached = await ratingCache.get(site: .douban, item: item), RatingCache.isFresh(cached) { return }
        guard token == generation, !Task.isCancelled else { return }
        cancelPrefetch()
        let operation = Task {
            let result = await fetchDouban(url: url)
            if !Task.isCancelled, token == generation { await ratingCache.put(result) }
            return result
        }
        earlyDouban = (token, url, operation)
    }
    private func cancelPrefetch() { earlyDouban?.task.cancel(); earlyDouban = nil }
    private func fetchDouban(url: URL) async -> RatingResult {
        if let result = try? await DoubanSummaryClient().fetch(url: url) { return result }
        guard !Task.isCancelled else { return RatingResult(site: .douban, url: url, state: .failed, note: "查询已取消") }
        guard UserDefaults.standard.object(forKey: "autoReadDouban") as? Bool ?? true else {
            return RatingResult(site: .douban, url: url, state: .verification, note: "摘要暂不可用，可右键读取官网评分")
        }
        return await BackgroundRatingReader.shared.fetch(site: .douban, url: url)
    }
    private func finishUnmatched(_ item: MediaItem) {
        for site in RatingSite.allCases where item.url(for: site) == nil {
            ratings[site] = RatingResult(site: site, note: "尚未匹配到该站条目")
            loading.remove(site)
        }
    }
    private func apply(_ incoming: RatingResult, cached: Bool) {
        loading.remove(incoming.site)
        if incoming.site == .imdb { preparingIMDb = false }
        if incoming.state == .ready { ratings[incoming.site] = incoming }
        else if var previous = ratings[incoming.site], previous.state == .ready {
            previous.note = "刷新未成功，显示上次读取的评分"
            previous.details = previous.details?.merging(incoming.details) ?? incoming.details
            ratings[incoming.site] = previous
        } else { ratings[incoming.site] = incoming }
        updateDetails()
        let milliseconds = Int(Date().timeIntervalSince(queryStartedAt) * 1000)
        logger.info("Rating \(incoming.site.rawValue, privacy: .public) \(incoming.state.rawValue, privacy: .public), cached \(cached), elapsed \(milliseconds) ms")
    }
    func readInBrowser(_ site: RatingSite, automatic: Bool = false) {
        guard let item = selected, let url = ratings[site]?.url ?? item.url(for: site) else { return }
        browserRequest = WebReadRequest(mediaID: item.id, title: item.title, site: site, url: url, automatic: automatic)
    }
    func showDoubanDetails() {
        guard let item = selected, let url = item.url(for: .douban) else { return }
        browserRequest = WebReadRequest(mediaID: item.id, title: item.title, site: .douban, url: url, purpose: .details)
    }
    private func presentAutomaticDetails(_ item: MediaItem, token: UUID) {
        guard token == generation, !Task.isCancelled, autoDetailToken != token,
              allowsAutomaticReader, UserDefaults.standard.object(forKey: "autoOpenDoubanDetails") as? Bool ?? true,
              browserRequest == nil, let url = item.url(for: .douban) else { return }
        autoDetailToken = token
        browserRequest = WebReadRequest(mediaID: item.id, title: item.title, site: .douban, url: url, automatic: true, purpose: .details)
    }
    func acceptBrowserRating(_ result: RatingResult, request: WebReadRequest) {
        guard browserRequest?.id == request.id, selected?.url(for: request.site) == request.url, result.url == request.url else { return }
        var accepted = result
        if var previous = ratings[result.site], previous.state == .ready, result.state != .ready {
            previous.details = previous.details?.merging(result.details) ?? result.details
            accepted = previous
        }
        ratings[result.site] = accepted
        updateDetails()
        loading.remove(result.site)
        browserRequest = nil
        let current = historyGeneration
        Task {
            guard current == historyGeneration else { return }
            await ratingCache.put(accepted)
        }
    }
    private func updateDetails() {
        guard var item = selected else { return }
        // Fixed source precedence keeps asynchronous responses from changing the result randomly.
        var details = catalogDetails ?? MediaDetails()
        for site in [RatingSite.metacritic, .tomatoes, .douban] { details = details.merging(ratings[site]?.details) }
        item.details = details.isEmpty ? nil : details
        selected = item
    }
    func open(_ site: RatingSite) {
        guard let item = selected, let url = ratings[site]?.url ?? item.url(for: site), site.validatedURL(url.absoluteString) != nil else { return }
        NSWorkspace.shared.open(url)
    }
}

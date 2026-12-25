import XCTest
@testable import FilmCore

final class TitleAccuracyTests: XCTestCase {
    func testBareYearPreservesReleaseFilterBeforeTryingACompleteTitle() async throws {
        let query = try MediaQuery("三体 2024")
        let target = MediaItem(id: "tv", title: "三体", year: "2024")
        let earlier = MediaItem(id: "earlier", title: "三体", year: "2023")
        let other = MediaItem(id: "other", title: "三体 2024", year: "2022")
        var calls = 0
        let result = try await CatalogClient.resolve(query) { request in
            calls += 1
            XCTAssertEqual(request.title, "三体")
            XCTAssertEqual(request.year, "2024")
            return CatalogResults(items: [earlier, other, target], warning: nil)
        }
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(result.items, [target])
        XCTAssertEqual(query.preferred(in: [earlier, other, target]), target)
    }

    func testYearWithinTitleRetriesLiterallyOnlyWhenNecessary() async throws {
        let title = "Blade Runner 2049"
        let query = try MediaQuery(title)
        let original = MediaItem(id: "original", title: "Blade Runner", year: "1982")
        let sequel = MediaItem(id: "sequel", title: "银翼杀手2049", originalTitle: title, year: "2017")
        var calls: [String] = []
        let response = try await CatalogClient.resolve(query) { request in
            calls.append(request.title)
            return CatalogResults(items: request.title == title ? [sequel, original] : [original], warning: nil)
        }
        XCTAssertEqual(calls, ["Blade Runner", title])
        XCTAssertEqual(response.items, [sequel])
        XCTAssertEqual(query.preferred(in: response.items), sequel)
        let strict = try MediaQuery("Blade Runner (2049)")
        XCTAssertNil(strict.preferred(in: [sequel]))
        XCTAssertNotEqual(query.cacheKey, strict.cacheKey)
        let literal = try MediaQuery("Blade Runner 2049 (2017)")
        XCTAssertEqual(literal.title, title)
        XCTAssertEqual(literal.preferred(in: [sequel]), sequel)
        XCTAssertNil(literal.literalFallback)
    }

    func testYearInTitleReusesExactMatchesAndDoesNotPickOneOfTwo() async throws {
        let query = try MediaQuery("神奇女侠 1984")
        let a = MediaItem(id: "first", title: "神奇女侠1984", year: "2020")
        let b = MediaItem(id: "second", title: "神奇女俠 1984", year: "2021")
        var calls = 0
        let response = try await CatalogClient.resolve(query) { _ in
            calls += 1
            return CatalogResults(items: [a, b], warning: nil)
        }
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(response.items, [a, b])
        XCTAssertNil(query.preferred(in: response.items))
    }

    func testJoinedScriptsPreserveFullTitleAndAliasSearch() throws {
        let mixed = try MediaQuery("Hello！树先生")
        XCTAssertTrue(mixed.wikiSearchTerms.contains(mixed.title))
        XCTAssertEqual(mixed.doubanSearchTerms.first, mixed.title)
        let joined = try MediaQuery("危笑Smile")
        XCTAssertTrue(joined.wikiSearchTerms.contains("Smile"))
        XCTAssertTrue(joined.doubanSearchTerms.contains("危笑"))
        XCTAssertEqual(joined.preferred(in: [MediaItem(id: "smile", title: "危笑", originalTitle: "Smile")])?.id, "smile")
        XCTAssertThrowsError(try MediaQuery("！？"))
    }

    func testTraditionalOnlyLabelsAreNotDiscarded() throws {
        let item: [String: Any] = [
            "labels": ["zh-hant": ["value": "不夠善良的我們"], "en": ["value": "Imperfect Us"]],
            "claims": ["P31": [["mainsnak": ["datavalue": ["value": ["id": "Q5398426"]]]]]]
        ]
        let result = try XCTUnwrap(CatalogClient.parseEntity(id: "example", entity: item))
        XCTAssertEqual(result.title, "不夠善良的我們")
        XCTAssertEqual(try MediaQuery("不够善良的我们").preferred(in: [result]), result)
    }

    func testSharedIdentifierDoesNotOverrideConflictOrWrongScope() {
        let film = MediaItem(id: "a", title: "Example", year: "2020", kind: "电影",
                             externalIDs: ["imdb": "tt1234567", "douban": "11111", "tomatoes": "m/example"])
        for (key, value) in [("douban", "22222"), ("imdb", "tt9876543"), ("tomatoes", "m/another")] {
            var conflict = film
            conflict.externalIDs[key] = value
            XCTAssertNil(IdentityMatcher.wikiMatch(film, candidates: [conflict]))
        }
        let season = MediaItem(id: "s1", title: "某剧 第一季", year: "2020", kind: "剧集 · 单季",
                               externalIDs: ["douban": "11111"])
        var show = MediaItem(id: "show", title: "某剧", year: "2020", kind: "电视剧", externalIDs: ["douban": "11111"])
        XCTAssertNil(IdentityMatcher.wikiMatch(season, candidates: [show]))
        show.kind = "剧集 · 单季"
        show.externalIDs["season_number"] = "2"
        XCTAssertNil(IdentityMatcher.wikiMatch(season, candidates: [show]))
        show.externalIDs["season_number"] = "1"
        XCTAssertEqual(IdentityMatcher.wikiMatch(season, candidates: [show]), show)
    }

    func testIMDbScopeFollowsCurrentSelectionAcrossCacheAndMigration() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = LocalCache(directory: directory)
        let cache = RatingCache(cache: storage)
        let show = MediaItem(id: "series", title: "某剧", externalIDs: ["imdb": "tt1234567"])
        let season = MediaItem(id: "season", title: "某剧 第一季", externalIDs: ["imdb_series": "tt1234567"])
        let url = try XCTUnwrap(show.url(for: .imdb))
        var rating = RatingResult(site: .imdb, value: 8.9, url: url, state: .ready)
        try await storage.put(rating, key: "rating-v3:season:imdb")
        let fromLegacy = await cache.get(site: .imdb, item: season)
        XCTAssertEqual(fromLegacy?.scope, "整剧")
        let fromSharedPage = await cache.get(site: .imdb, item: season)
        XCTAssertEqual(fromSharedPage?.scope, "整剧")
        rating.scope = "整剧"
        await cache.put(rating)
        let direct = await cache.get(site: .imdb, item: show)
        XCTAssertEqual(direct?.value, 8.9)
        XCTAssertNil(direct?.scope)
        await storage.closeWhenIdle()
    }

    func testExactSeasonMatchOnlyInheritsIMDbFromExplicitParent() {
        let source = MediaItem(id: "local", title: "某剧 第一季", year: "2018", kind: "剧集 · 单季",
                               externalIDs: ["douban": "11111"])
        var season = MediaItem(id: "s1", title: "Example season one", year: "2018", kind: "剧集 · 单季",
                               externalIDs: ["douban": "11111", "series_wikidata": "Q12", "season_number": "1"])
        let parent = MediaItem(id: "Q12", title: "Example", kind: "电视剧", externalIDs: ["imdb": "tt1234567"])
        let other = MediaItem(id: "Q13", title: "Example", kind: "电视剧", externalIDs: ["imdb": "tt7654321"])
        let selected = CatalogClient.mergeIdentity(source, results: [season, other, parent])
        XCTAssertEqual(selected.externalIDs["imdb_series"], "tt1234567")
        XCTAssertNil(selected.externalIDs["imdb"])
        XCTAssertNil(CatalogClient.mergeIdentity(source, results: [season, other]).url(for: .imdb))
        season.externalIDs["imdb"] = "tt0012345"
        let direct = CatalogClient.mergeIdentity(source, results: [season, parent])
        XCTAssertNil(direct.externalIDs["imdb_series"])
        XCTAssertEqual(direct.externalIDs["imdb"], "tt0012345")
    }
}

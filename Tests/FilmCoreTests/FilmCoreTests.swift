import XCTest
@testable import FilmCore

final class FilmCoreTests: XCTestCase {
    func testChineseTitleAndYear() throws {
        let query = try MediaQuery(" 《盗梦空间》 （2010） ")
        XCTAssertEqual(query.title, "盗梦空间")
        XCTAssertEqual(query.year, "2010")
        XCTAssertEqual(try MediaQuery("1917").title, "1917")
    }
    func testAmbiguousTitlesRequireChoice() throws {
        let first = MediaItem(id: "a", title: "三体", year: "2023")
        let second = MediaItem(id: "b", title: "三体", year: "2024")
        XCTAssertNil(try MediaQuery("三体").preferred(in: [first, second]))
        XCTAssertEqual(try MediaQuery("三体 (2024)").preferred(in: [first, second])?.id, "b")
        XCTAssertNil(try MediaQuery("三").preferred(in: [first]))
    }
    func testPersonWithIMDbIDIsNotMovie() {
        let entity: [String: Any] = ["labels": ["en": ["value": "Someone"]], "claims": ["P345": [["mainsnak": ["datavalue": ["value": "nm1234567"]]]]]]
        XCTAssertNil(CatalogClient.parseEntity(id: "Q1", entity: entity))
    }
    func testSeasonIdentityDoesNotTreatAnimationAsSeason() throws {
        func claim(_ value: Any) -> [[String: Any]] { [["mainsnak": ["datavalue": ["value": value]]]] }
        let entity: [String: Any] = ["labels": ["en": ["value": "Series season one"]], "claims": ["P31": claim(["id": "Q3464665"]), "P580": claim(["time": "+2008-01-20T00:00:00Z"]), "P179": [["mainsnak": ["datavalue": ["value": ["id": "Q1079"]]], "qualifiers": ["P1545": [["datavalue": ["value": "1"]]]]]]]]
        let item = try XCTUnwrap(CatalogClient.parseEntity(id: "Q1582890", entity: entity))
        XCTAssertEqual(item.kind, "剧集 · 单季")
        XCTAssertEqual(item.year, "2008")
        XCTAssertEqual(item.externalIDs["season_number"], "1")
        XCTAssertEqual(item.externalIDs["series_wikidata"], "Q1079")
        XCTAssertEqual(CatalogClient.seasonNumber("某剧 第十一季"), 11)
        XCTAssertEqual(CatalogClient.seasonNumber("某剧 第2季"), 2)
        XCTAssertNil(CatalogClient.seasonNumber("某剧"))
    }
    func testLinksRejectUnknownOriginsAndInjection() {
        XCTAssertNil(RatingSite.douban.detailURL(id: "1234/../../accounts"))
        XCTAssertNil(RatingSite.imdb.detailURL(id: "nm1234567"))
        XCTAssertNil(RatingSite.metacritic.detailURL(id: "game/inception"))
        XCTAssertNil(RatingSite.douban.validatedURL("https://movie.douban.com.evil.test/subject/3541415/"))
        XCTAssertNil(RatingSite.imdb.validatedURL("https://attacker@www.imdb.com/title/tt1375666/"))
        XCTAssertEqual(RatingSite.tomatoes.detailURL(id: "tv/breaking_bad/s01")?.path, "/tv/breaking_bad/s01")
    }
    func testJSONLDCriticRating() throws {
        let html = #"<script type="application/ld+json">{"@type":"Movie","url":"https://www.metacritic.com/movie/inception/","aggregateRating":{"name":"Metascore","ratingValue":74,"bestRating":100,"reviewCount":42}}</script>"#
        let rating = try XCTUnwrap(RatingHTMLParser.parse(html, site: .metacritic, expectedURL: RatingSite.metacritic.detailURL(id: "movie/inception")!))
        XCTAssertEqual(rating.value, 74)
        XCTAssertEqual(rating.votes, 42)
    }
    func testDoesNotConfuseCriticsWithAudience() {
        let html = #"<script type="application/ld+json">{"@type":"Movie","aggregateRating":{"name":"Popcornmeter audience","ratingValue":91,"bestRating":100}}</script>"#
        XCTAssertNil(RatingHTMLParser.parse(html, site: .tomatoes, expectedURL: RatingSite.tomatoes.detailURL(id: "m/inception")!))
    }
    func testWrongTitleAndWrongScaleRejected() {
        let wrongTitle = #"<script type="application/ld+json">{"@type":"Movie","url":"https://movie.douban.com/subject/1292052/","aggregateRating":{"ratingValue":"9.7","bestRating":"10"}}</script>"#
        let wrongScale = #"<script type="application/ld+json">{"@type":"Movie","aggregateRating":{"ratingValue":4.5,"bestRating":5}}</script>"#
        let url = RatingSite.douban.detailURL(id: "3541415")!
        XCTAssertNil(RatingHTMLParser.parse(wrongTitle, site: .douban, expectedURL: url))
        XCTAssertNil(RatingHTMLParser.parse(wrongScale, site: .douban, expectedURL: url))
        let foreignURL = #"<script type="application/ld+json">{"@type":"Movie","url":"https://unrelated.example/movie/1","aggregateRating":{"ratingValue":9.7,"bestRating":10}}</script>"#
        XCTAssertNil(RatingHTMLParser.parse(foreignURL, site: .douban, expectedURL: url))
    }
    func testWebVerificationAndEmptyScoresNeverBecomeZero() {
        let empty = #"<script type="application/ld+json">{"@type":"Movie","aggregateRating":{"ratingValue":0,"ratingCount":0}}</script>"#
        let url = RatingSite.douban.detailURL(id: "3541415")!
        XCTAssertNil(RatingHTMLParser.parse("<html><title>请验证</title></html>", site: .douban, expectedURL: url))
        XCTAssertNil(RatingHTMLParser.parse(empty, site: .douban, expectedURL: url))
    }
    func testGraphSeasonRating() throws {
        let html = #"<script data-test='a' type='application/ld+json'>{"@graph":[{"@type":"BreadcrumbList"},{"@type":"TVSeason","aggregateRating":{"ratingValue":"9.2","bestRating":"10","ratingCount":"2,300"}}]}</script>"#
        let rating = try XCTUnwrap(RatingHTMLParser.parse(html, site: .douban, expectedURL: RatingSite.douban.detailURL(id: "1393859")!))
        XCTAssertEqual(rating.value, 9.2)
        XCTAssertEqual(rating.votes, 2300)
    }
    func testCachePersistsAndExpires() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = LocalCache(directory: directory)
        try await cache.put(["a", "b"], key: "query")
        await cache.closeWhenIdle()
        let saved = await cache.get([String].self, key: "query")
        let expired = await cache.get([String].self, key: "query", maxAge: -1)
        XCTAssertEqual(saved, ["a", "b"])
        XCTAssertNil(expired)
    }
}

import XCTest
@testable import FilmCore

final class SearchAndCacheTests: XCTestCase {
    func testReportedTaiwanDramaAndSmileSelections() throws {
        let drama = MediaItem(id: "Q125506014", title: "不夠善良的我們", originalTitle: "Imperfect Us", year: "2024", kind: "电视剧")
        XCTAssertEqual(try MediaQuery("不够善良的我们").preferred(in: [drama])?.id, drama.id)
        let smile = MediaItem(id: "Q112623225", title: "微笑", originalTitle: "Smile", year: "2022", aliases: ["危笑"])
        let sequel = MediaItem(id: "sequel", title: "危笑2", originalTitle: "Smile 2", year: "2024")
        XCTAssertEqual(try MediaQuery("危笑 Smile").preferred(in: [smile, sequel])?.id, smile.id)
    }
    func testSimplifiedSelectionMatchesTraditionalTaiwanTitle() throws {
        let item = MediaItem(id: "film", title: "陽光普照", originalTitle: "A Sun", year: "2019")
        XCTAssertEqual(try MediaQuery("阳光普照").preferred(in: [item])?.id, "film")
        XCTAssertEqual(try MediaQuery("陽光普照").cacheKey, try MediaQuery("阳光普照").cacheKey)
        XCTAssertEqual(try MediaQuery("周处除三害").wikiSearchTerms, ["周处除三害", "周處除三害"])
    }
    func testBilingualSelectionsRequireBothNamesToAgree() throws {
        let inception = MediaItem(id: "inception", title: "盗梦空间", originalTitle: "Inception", year: "2010")
        let titanic = MediaItem(id: "titanic", title: "泰坦尼克号", originalTitle: "Titanic", year: "1997")
        for text in ["盗梦空间 Inception", "Inception / 盗梦空间", "《盜夢空間》 Inception (2010)", "盗梦空间\n\nInception"] {
            XCTAssertEqual(try MediaQuery(text).preferred(in: [inception, titanic])?.id, "inception", text)
        }
        XCTAssertNil(try MediaQuery("盗梦空间 Titanic").preferred(in: [inception, titanic]))
        XCTAssertNil(try MediaQuery("盗梦空间 Inception (1997)").preferred(in: [inception]))
        XCTAssertEqual(try MediaQuery("阳光普照 A Sun").doubanSearchTerms, ["阳光普照"])
        let amelie = MediaItem(id: "amelie", title: "天使爱美丽", originalTitle: "Amélie")
        XCTAssertEqual(try MediaQuery("天使爱美丽 Amélie").preferred(in: [amelie])?.id, "amelie")
    }
    func testActualMixedScriptTitlesAndYearTitlesArePreserved() throws {
        for title in ["阿Q正传", "X战警", "头文字D", "K歌情人"] {
            XCTAssertTrue(TitleNormalizer.bilingualParts(title).isEmpty, title)
            XCTAssertEqual(try MediaQuery(title).title, title)
        }
        let mixed = MediaItem(id: "hello", title: "Hello！树先生", year: "2011")
        XCTAssertEqual(try MediaQuery("Hello！树先生").preferred(in: [mixed])?.id, "hello")
        XCTAssertEqual(try MediaQuery("1917").title, "1917")
        XCTAssertNil(try MediaQuery("1917").year)
        XCTAssertNil(try MediaQuery("三體").preferred(in: [MediaItem(id: "a", title: "三体"), MediaItem(id: "b", title: "三體")]))
    }
    func testCanonicalSiteCacheReusesScoresAcrossCatalogIdentities() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = LocalCache(directory: directory)
        let cache = RatingCache(cache: storage)
        let url = RatingSite.douban.detailURL(id: "3541415")!
        let rating = RatingResult(site: .douban, value: 9.4, url: url, state: .ready)
        try await storage.put(rating, key: "rating-v3:Q25188:douban")
        let wiki = MediaItem(id: "Q25188", title: "盗梦空间", externalIDs: ["douban": "3541415"])
        let migrated = await cache.get(site: .douban, item: wiki)
        XCTAssertEqual(migrated?.value, 9.4)
        let alternate = MediaItem(id: "douban:3541415", title: "盜夢空間 Inception", externalIDs: ["douban": "3541415"])
        let reused = await cache.get(site: .douban, item: alternate)
        XCTAssertEqual(reused?.value, 9.4)
        XCTAssertNil(RatingCache.key(site: .douban, url: URL(string: "https://example.com/subject/3541415/")!))
        XCTAssertFalse(RatingCache.isFresh(rating, now: rating.fetchedAt.addingTimeInterval(86_401)))
    }
}

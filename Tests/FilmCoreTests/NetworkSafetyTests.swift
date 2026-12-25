import XCTest
@testable import FilmCore

final class NetworkSafetyTests: XCTestCase {
    func testRejectsMisleadingCountsAndRatings() {
        for raw: Any in [true, "-1", "1.3", "1e30", "NaN", "Infinity", NSNull()] {
            XCTAssertNil(RatingHTMLParser.count(raw))
        }
        XCTAssertEqual(RatingHTMLParser.count("1,234"), 1234)
        XCTAssertNil(RatingHTMLParser.number(false))
        XCTAssertNil(RatingHTMLParser.number("Infinity"))
        XCTAssertEqual(RatingHTMLParser.number(NSNumber(value: 1)), 1)
    }
    func testMalformedCountCannotCrashOrMakeZeroLookRated() throws {
        let url = try XCTUnwrap(RatingSite.tomatoes.detailURL(id: "m/a"))
        let input = #"<script type="application/ld+json">{"@type":"Movie","aggregateRating":{"ratingValue":0,"ratingCount":"1e100"}}</script>"#
        XCTAssertNil(RatingHTMLParser.parse(input, site: .tomatoes, expectedURL: url))
    }
    func testRedirectsStayOnSameHTTPSOriginAndNoAPIKeyRedirects() throws {
        let url = try XCTUnwrap(URL(string: "https://movie.douban.com/subject/12345"))
        XCTAssertTrue(LookupRedirectPolicy.allowed(from: url, to: url.appendingPathComponent("detail")))
        for origin in ["http://movie.douban.com", "https://example.org", "https://movie.douban.com:1234", "https://name@movie.douban.com"] {
            XCTAssertFalse(LookupRedirectPolicy.allowed(from: url, to: URL(string: origin)))
        }
        let keyOrigin = URL(string: "https://api.mdblist.com/")
        XCTAssertFalse(LookupRedirectPolicy.allowed(from: keyOrigin, to: keyOrigin))
    }
    func testClearingLocalHistoryAlsoClearsTheMostRecentResult() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let cache = LocalCache(directory: dir)
        try await cache.put("test", key: "last-visible-result.v1")
        try await cache.clear()
        let saved = await cache.get(String.self, key: "last-visible-result.v1")
        XCTAssertNil(saved)
        await cache.closeWhenIdle()
    }
}

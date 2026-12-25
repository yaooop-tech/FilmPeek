import XCTest
@testable import FilmCore

final class DoubanSummaryTests: XCTestCase {
    private let url = RatingSite.douban.detailURL(id: "35779959")!
    private func payload(_ changes: [String: Any] = [:], status: Int = 0) throws -> Data {
        var subject: [String: Any] = ["id": "35779959", "url": url.absoluteString, "rate": "6.4", "duration": "115分钟", "is_tv": false, "types": ["恐怖"]]
        subject.merge(changes) { _, new in new }
        return try JSONSerialization.data(withJSONObject: ["r": status, "subject": subject])
    }
    func testPublicMovieSummaryAndEpisodeRuntime() throws {
        let result = DoubanSummaryClient.parse(try payload(), expectedURL: url)
        XCTAssertEqual(result?.value, 6.4)
        XCTAssertEqual(result?.url, url)
        XCTAssertEqual(result?.details?.runtimeLabel, "115 分钟")
        XCTAssertEqual(result?.details?.genres, ["恐怖"])
        let tv = DoubanSummaryClient.parse(try payload(["is_tv": true, "duration": "50分钟"]), expectedURL: url)
        XCTAssertEqual(tv?.details?.runtimeLabel, "50 分钟 / 集")
    }
    func testDifferentSubjectAndUntrustedURLAreRejected() throws {
        for changes: [String: Any] in [["id": "36151693"], ["url": "https://movie.douban.com/subject/36151693/"], ["url": "https://example.com/subject/35779959/"]] {
            XCTAssertNil(DoubanSummaryClient.parse(try payload(changes), expectedURL: url))
        }
    }
    func testMissingOrInvalidScoresTriggerFallback() throws {
        for score in ["", "0", "-1", "11", "NaN", "Infinity", "暂无评分"] {
            XCTAssertNil(DoubanSummaryClient.parse(try payload(["rate": score]), expectedURL: url), score)
        }
        XCTAssertNil(DoubanSummaryClient.parse(try payload(status: 1), expectedURL: url))
        XCTAssertNil(DoubanSummaryClient.parse(Data("<html>verification</html>".utf8), expectedURL: url))
    }
    func testAmbiguousRuntimeDoesNotReplaceKnownMetadata() throws {
        for duration in ["2小时", "50分钟 × 8集", "0分钟", "9000分钟"] {
            let result = DoubanSummaryClient.parse(try payload(["duration": duration]), expectedURL: url)
            XCTAssertEqual(result?.value, 6.4)
            XCTAssertNil(result?.details?.runtimeMinutes)
        }
    }
}

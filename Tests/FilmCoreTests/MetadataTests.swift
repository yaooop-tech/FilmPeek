import XCTest
@testable import FilmCore

final class MetadataTests: XCTestCase {
    func testOriginalLanguageTitleWinsOverEnglishDistributionTitle() throws {
        func claim(_ value: Any, rank: String = "normal") -> [String: Any] {
            ["rank": rank, "mainsnak": ["datavalue": ["value": value]]]
        }
        var entity: [String: Any] = ["labels": ["zh-cn": ["value": "千与千寻"], "en": ["value": "Spirited Away"]],
            "claims": ["P31": [claim(["id": "Q11424"])],
                "P1476": [claim(["text": "Spirited Away", "language": "en"]), claim(["text": "千と千尋の神隠し", "language": "ja"], rank: "preferred")],
                "P2047": [claim(["amount": "+7500", "unit": "http://www.wikidata.org/entity/Q11574"])]]]
        let item = try XCTUnwrap(CatalogClient.parseEntity(id: "Q155653", entity: entity))
        XCTAssertEqual(item.details?.nativeTitle, "千と千尋の神隠し")
        XCTAssertEqual(item.details?.runtimeMinutes, 125)
        XCTAssertEqual(item.originalTitle, "Spirited Away", "Keep the English search name for international matching")
        var claims = try XCTUnwrap(entity["claims"] as? [String: [[String: Any]]])
        claims["P31"] = [claim(["id": "Q5398426"])]; entity["claims"] = claims
        XCTAssertNil(CatalogClient.parseEntity(id: "Q1", entity: entity)?.details?.runtimeMinutes, "Do not present total series runtime as episode length")
    }
    func testMovieMetadataRejectsOtherSubjectsAndTrailerDuration() throws {
        let url = RatingSite.douban.detailURL(id: "1291561")!
        let html = #"<script type="application/ld+json">{"@type":"Movie","url":"/subject/1291561/","duration":"PT2H5M","genre":["Animation","Adventure","Fantasy"],"trailer":{"@type":"VideoObject","duration":"PT59S"}}</script>"#
        let metadata = try XCTUnwrap(RatingHTMLParser.metadata(html, site: .douban, expectedURL: url))
        XCTAssertEqual(metadata.runtimeMinutes, 125)
        XCTAssertEqual(metadata.genres, ["动画", "冒险", "奇幻"])
        XCTAssertNil(RatingHTMLParser.parse(html, site: .douban, expectedURL: url), "Metadata alone is not a rating")
        XCTAssertNil(RatingHTMLParser.metadata(html.replacingOccurrences(of: "/subject/1291561/", with: "/subject/3541415/"), site: .douban, expectedURL: url))
        XCTAssertNil(RatingHTMLParser.metadata(html.replacingOccurrences(of: "/subject/1291561/", with: "https://example.com/subject/1291561/"), site: .douban, expectedURL: url))
        XCTAssertNil(RatingHTMLParser.metadata(html.replacingOccurrences(of: #""duration":"PT2H5M","# , with: ""), site: .douban, expectedURL: url)?.runtimeMinutes)
        let malformedProviderDuration = #"<script type="application/ld+json">{"@type":"Movie","duration":"PT2M5S","genre":["Animation"]}</script>"#
        XCTAssertNil(RatingHTMLParser.metadata(malformedProviderDuration, site: .metacritic, expectedURL: RatingSite.metacritic.detailURL(id: "movie/spirited-away")!)?.runtimeMinutes)
    }
    func testEpisodeLengthRequiresExplicitScope() {
        let url = RatingSite.douban.detailURL(id: "1393859")!
        let html = #"<script type="application/ld+json">{"@type":"TVSeries","duration":"PT47M","genre":["剧情","犯罪"]}</script>"#
        XCTAssertNil(RatingHTMLParser.metadata(html, site: .douban, expectedURL: url)?.runtimeMinutes)
        let scoped = RatingHTMLParser.metadata(html + "<span>单集片长:</span>47分钟", site: .douban, expectedURL: url)
        XCTAssertEqual(scoped?.runtimeLabel, "47 分钟 / 集")
    }
    func testDurationUnitsAndMissingData() {
        XCTAssertEqual(MediaDetails.minutes(isoDuration: "PT169M"), 169)
        XCTAssertEqual(MediaDetails.minutes(isoDuration: "P0DT2H49M"), 169)
        XCTAssertNil(MediaDetails.minutes(isoDuration: "PT0M"))
        XCTAssertNil(MediaDetails.minutes(isoDuration: "169"))
        XCTAssertNil(MediaDetails.minutes(wikiQuantity: ["amount": "+120", "unit": "1"]))
        XCTAssertEqual(MediaDetails.minutes(wikiQuantity: ["amount": "+2.5", "unit": "http://www.wikidata.org/entity/Q25235"]), 150)
    }
}

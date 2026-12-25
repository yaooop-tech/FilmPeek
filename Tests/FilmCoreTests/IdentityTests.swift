import XCTest
@testable import FilmCore

final class IdentityTests: XCTestCase {
    func testRelativeDoubanStructuredDataKeepsOriginAndSubjectValidation() {
        let url = RatingSite.douban.detailURL(id: "3541415")!
        let html = #"<script type="application/ld+json">{"@type":"Movie","url":"/subject/3541415/","aggregateRating":{"ratingValue":9.4,"bestRating":10}}</script>"#
        XCTAssertEqual(RatingHTMLParser.parse(html, site: .douban, expectedURL: url)?.value, 9.4)
        XCTAssertNil(RatingHTMLParser.parse(html.replacingOccurrences(of: "/subject/3541415/", with: "//attacker.example/subject/3541415/"), site: .douban, expectedURL: url))
        XCTAssertNil(RatingHTMLParser.parse(html.replacingOccurrences(of: "/subject/3541415/", with: "/subject/1292052/"), site: .douban, expectedURL: url))
    }
    func testOriginalTitleYearAndKindJoinWithoutSharedDoubanID() {
        let chinese = MediaItem(id: "douban:10001", title: "中文译名", originalTitle: "Another Mother", year: "2026", kind: "电影", externalIDs: ["douban": "10001"])
        var international = MediaItem(id: "Q100", title: "另一种译名", originalTitle: "Another Mother", year: "2026", kind: "电影", externalIDs: ["imdb": "tt1234567"])
        XCTAssertEqual(IdentityMatcher.wikiMatch(chinese, candidates: [international])?.id, "Q100")
        international.year = "2016"
        XCTAssertNil(IdentityMatcher.wikiMatch(chinese, candidates: [international]))
        international.year = "2026"; international.kind = "电视剧"
        XCTAssertNil(IdentityMatcher.wikiMatch(chinese, candidates: [international]))
        international.kind = "电影"; international.externalIDs["douban"] = "10002"
        XCTAssertNil(IdentityMatcher.wikiMatch(chinese, candidates: [international]))
    }
    func testAmbiguousInternationalTitleIsNotAutoJoined() {
        let item = MediaItem(id: "d", title: "中文名", originalTitle: "The Body", year: "2026", kind: "电影")
        let a = MediaItem(id: "a", title: "The Body", year: "2026", kind: "电影")
        let b = MediaItem(id: "b", title: "The Body", year: "2026", kind: "电影")
        XCTAssertNil(IdentityMatcher.wikiMatch(item, candidates: [a, b]))
        let season = MediaItem(id: "s", title: "中文名 第一季", originalTitle: "The Body", year: "2026", kind: "剧集 · 单季")
        XCTAssertNil(SiteIdentityResolver.match(season, candidates: [SiteSearchMatch(id: "tv/the_body", title: "The Body", year: "2026", kind: "电视剧")]))
    }
    func testNativeLanguageAndMixedOriginalNames() {
        let item = MediaItem(id: "d", title: "午夜规则", originalTitle: "The Rules กฎหลังเที่ยงคืน")
        let variants = IdentityMatcher.searchNames(item)
        XCTAssertTrue(variants.contains("The Rules"))
        XCTAssertTrue(variants.contains("กฎหลังเที่ยงคืน"))
        XCTAssertEqual(IdentityMatcher.searchLanguage("กฤษดา พาราไดซ์"), "th")
        XCTAssertEqual(IdentityMatcher.searchLanguage("星际穿越"), "zh")
        XCTAssertTrue(IdentityMatcher.searchNames(MediaItem(id: "d", title: "中文", originalTitle: "กฤษดา พาราไดซ์")).contains("กฤษดาพาราไดซ์"))
    }
    func testSiteSearchResultsExcludeWrongTypeOrYear() {
        let rows = [
            SiteSearchMatch(id: "tv/the_body", title: "The Body", year: "2026", kind: "电视剧"),
            SiteSearchMatch(id: "movie/the_body", title: "The Body", year: "2026", kind: "电影"),
            SiteSearchMatch(id: "tv/the_body_old", title: "The Body", year: "2010", kind: "电视剧")
        ]
        let item = MediaItem(id: "d", title: "中文名", originalTitle: "The Body", year: "2026", kind: "电视剧")
        XCTAssertEqual(SiteIdentityResolver.match(item, candidates: rows)?.id, "tv/the_body")
    }
    func testSiteSearchParsingValidatesURLAndIdentity() {
        let rt = #"<search-page-media-row release-year="2026"><a href="https://www.rottentomatoes.com/m/another_mother" slot="title">Another &amp; Mother</a></search-page-media-row><search-page-media-row release-year="2026"><a href="https://attacker.example/m/fake" slot="title">Another &amp; Mother</a></search-page-media-row>"#
        let rows = SiteIdentityResolver.parseHTML(rt, site: .tomatoes)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.title, "Another & Mother")
        XCTAssertEqual(rows.first?.year, "2026")
        let tv = #"<search-page-media-row startyear="2026"><a href="https://www.rottentomatoes.com/tv/the_body_2026" slot="title">The Body</a></search-page-media-row>"#
        XCTAssertEqual(SiteIdentityResolver.parseHTML(tv, site: .tomatoes).first?.year, "2026")
        let mc = #"<a href="/movie/another-mother/" class="search-item__content"><img src="https://www.metacritic.com/a/5-tt1234567.jpg"><p class="title">Another Mother</p><span>Oct 9, 2026</span></a>"#
        let results = SiteIdentityResolver.parseHTML(mc, site: .metacritic)
        XCTAssertEqual(results.first?.imdbID, "tt1234567")
        let item = MediaItem(id: "d", title: "中文名", originalTitle: "Another Mother", year: "2026", kind: "电影", externalIDs: ["imdb": "tt9999999"])
        XCTAssertNil(SiteIdentityResolver.match(item, candidates: results))
    }
}

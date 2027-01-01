import XCTest
@testable import Morbus

final class RouteGuardTests: XCTestCase {
    private func decide(_ path: String) -> Route {
        Route.decide(URL(string: path.hasPrefix("/") ? "https://www.tiktok.com" + path : path)!)
    }

    func testAllowsWhatTheAppIsFor() {
        for path in [
            "/messages", "/messages?lang=de-DE&u=123", "/@tiktok", "/@tiktok/video/7106594312292453675",
            "/@tiktok/photo/1", "/search/user?q=anna", "/login", "/login/phone-or-email/email",
            "/de-DE/login", "/setting", "https://vm.tiktok.com/ZGabc/", "https://www.tiktok.com/t/ZTabc/",
            "https://accounts.google.com/o/oauth2/auth", "about:blank",
        ] {
            XCTAssertEqual(decide(path), .allow, path)
        }
    }

    func testBlocksEveryFeed() {
        for path in [
            "/", "", "/foryou", "/de-DE/", "/en/foryou", "/explore", "/following", "/friends", "/live",
            "/@tiktok/live", "/@", "/shortdrama", "/tag/minecraft", "/music/original-sound-1", "/discover",
            "/tiktokstudio/upload", "/search", "/neuer-feed", "https://shop.tiktok.com/us",
            "snssdk1233://feed", "https://m.tiktok.com/foryou",
        ] {
            XCTAssertEqual(path.isEmpty ? Route.decide(Route.base) : decide(path), .block, path)
        }
    }

    func testVideoSearchBecomesUserSearch() {
        XCTAssertEqual(decide("/search?q=anna%20b"), .redirect(Route.userSearch("anna b")))
        XCTAssertEqual(decide("/search/video?q=anna"), .redirect(Route.userSearch("anna")))
    }

    func testForeignLinksOpenInSafari() {
        let target = URL(string: "https://example.com/a")!
        XCTAssertEqual(Route.decide(target), .external(target))
        XCTAssertEqual(decide("/link/v2?aid=1988&target=https%3A%2F%2Fexample.com%2Fa"), .external(target))
        XCTAssertEqual(decide("/link/v2?target=javascript%3Aalert(1)"), .block)
        let lookalike = URL(string: "https://eviltiktok.com/messages")!
        XCTAssertEqual(Route.decide(lookalike), .external(lookalike))
    }

    func testProfileURLIgnoresAtSign() {
        XCTAssertEqual(Route.profile("@anna").absoluteString, "https://www.tiktok.com/@anna")
        XCTAssertEqual(Route.profile("anna"), Route.profile(" @anna "))
    }
}

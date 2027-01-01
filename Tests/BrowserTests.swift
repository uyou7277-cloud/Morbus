import WebKit
import XCTest
@testable import Morbus

@MainActor
final class BrowserTests: XCTestCase {
    private func makeBrowser(_ tab: Tab) -> Browser {
        let browser = Browser(tab: tab)
        browser.webView.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        scene?.windows.first?.addSubview(browser.webView)
        addTeardownBlock { @MainActor in
            browser.webView.stopLoading()
            browser.webView.loadHTMLString("", baseURL: nil)
            browser.webView.removeFromSuperview()
        }
        return browser
    }

    /// Großzügige Frist: Der Simulator auf GitHub braucht zum Laden teils über 15 Sekunden.
    private func wait(_ browser: Browser, until script: String, timeout: TimeInterval = 90) async throws {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if let done = try? await browser.webView.evaluateJavaScript("Boolean(\(script))") as? Bool, done { return }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        let state = try? await browser.webView.evaluateJavaScript("""
            JSON.stringify({ url: location.href, ready: document.readyState, innerWidth,
              clientWidth: document.documentElement.clientWidth, scale: visualViewport.scale,
              classes: document.documentElement.className, loaded: window.__morbusLoaded,
              sizes: [...document.querySelectorAll('[data-e2e]')].slice(0, 30).map((el) =>
                el.dataset.e2e + ':' + Math.round(el.getBoundingClientRect().width)) })
            """)
        XCTFail("Nicht erfüllt: \(script)\nZustand: \(state ?? "-")")
    }

    /// Nachbau der Verschachtelung auf der echten Seite: Die Chatliste steckt in der Seitenleiste.
    private let messagesPage = """
    <html><head><meta name="viewport" content="width=device-width, initial-scale=1"></head><body><div id="app"><div>
      <div><div style="position:fixed;left:0;top:0;width:72px;height:100%">
        <a data-e2e="nav-foryou" href="/foryou">Für dich</a><a data-e2e="nav-profile" href="/@anna">Profil</a>
        <div style="position:fixed;left:72px;width:320px"><div data-e2e="dm-new-conversation-list">
          <div data-e2e="dm-new-conversation-item" style="height:60px">Ben</div></div></div>
      </div></div>
      <div id="main-content-messages"><div data-e2e="dm-new-chatbox" style="width:728px">Hallo</div></div>
    </div></div></body></html>
    """

    func testMessagesSwitchBetweenListAndChat() async throws {
        // Mehrere Durchläufe, weil die Reihenfolge von Laden und Anpassen schwankt.
        for _ in 1...5 { try await checkMessagesSwitch() }
    }

    private func checkMessagesSwitch() async throws {
        let browser = makeBrowser(.messages)
        var user: String?
        browser.onUser = { user = $0 }
        browser.webView.loadHTMLString(messagesPage, baseURL: Route.messages)

        let width = "document.querySelector('[data-e2e=%@]').getBoundingClientRect().width"
        let list = String(format: width, "dm-new-conversation-list")
        let chat = String(format: width, "dm-new-chatbox")
        try await wait(browser, until: "innerWidth === 393 && visualViewport.scale === 1")
        try await wait(browser, until: "\(list) === innerWidth && \(chat) === 0")
        try await wait(browser, until: "getComputedStyle(document.querySelector('[data-e2e=nav-foryou]')).visibility === 'hidden'")
        _ = try await browser.webView.evaluateJavaScript("document.querySelector('[data-e2e=dm-new-conversation-item]').click(); 0")
        try await wait(browser, until: "\(list) === 0 && \(chat) === innerWidth")
        _ = try await browser.webView.evaluateJavaScript("document.getElementById('mb-back').click(); 0")
        try await wait(browser, until: "\(list) === innerWidth && \(chat) === 0")
        XCTAssertEqual(user, "anna")
    }

    func testFeedRulesCompile() async throws {
        let rules = try await WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "test", encodedContentRuleList: FeedBlocker.rules)
        XCTAssertNotNil(rules)
    }

    /// Das Profil muss fertig laden, nicht nur in der Ladeansicht stehen.
    func testLiveProfileFinishesLoading() async throws {
        let browser = makeBrowser(.search)
        browser.webView.configuration.userContentController.addUserScript(WKUserScript(
            source: "window.__errors = []; addEventListener('error', (e) => __errors.push(e.message || e.target?.src), true);"
                + "addEventListener('unhandledrejection', (e) => __errors.push(String(e.reason)));",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        browser.open(Route.profile("tiktok"))
        let start = Date()
        var ready = false
        while !ready, Date().timeIntervalSince(start) < 60 {
            try await Task.sleep(nanoseconds: 1_000_000_000)
            ready = (try? await browser.webView.evaluateJavaScript(
                "!!document.querySelector('[data-e2e=follow-button]')") as? Bool) ?? false
        }
        let info = try? await browser.webView.evaluateJavaScript(
            "JSON.stringify({ platform: navigator.platform, errors: __errors.slice(0, 15), text: document.body.innerText.slice(0, 200) })")
        print("LIVE ready=\(ready) after \(Int(Date().timeIntervalSince(start)))s \(info ?? "-")")
        try await Task.sleep(nanoseconds: 2_000_000_000)
        if let image = try? await browser.webView.takeSnapshot(configuration: nil) {
            let attachment = XCTAttachment(image: image)
            attachment.name = "profile-ready"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        try XCTSkipIf(browser.webView.url?.path != "/@tiktok", "TikTok ist von hier nicht erreichbar")
        XCTAssertTrue(ready)
    }

    /// Läuft gegen das echte TikTok und legt Bildschirmfotos im Testergebnis ab.
    func testLivePages() async throws {
        let pages: [(String, URL)] = [
            ("login", Route.messages),
            ("profile", Route.profile("tiktok")),
            ("video", URL(string: "https://www.tiktok.com/@tiktok/video/7106594312292453675")!),
        ]
        let browsers = pages.map { name, url in
            let browser = makeBrowser(.search)
            browser.open(url)
            return (name, browser)
        }
        try await Task.sleep(nanoseconds: 20_000_000_000)
        for (name, browser) in browsers {
            guard let image = try? await browser.webView.takeSnapshot(configuration: nil) else { continue }
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            print("LIVE \(name): \(browser.webView.url?.absoluteString ?? "-") \(browser.errorMessage ?? "")")
        }

        let profile = browsers[1].1
        try XCTSkipIf(profile.webView.url?.path != "/@tiktok", "TikTok ist von hier nicht erreichbar")

        // Feed-Schnittstelle gesperrt, alles andere nicht. TikTok ersetzt `fetch` auf der Seite durch eine
        // eigene Fassung, die Fehler verschluckt. Die getrennte Skriptwelt hat noch das Original.
        let fetch = "try { const r = await fetch(path); return r.status + ' ' + (await r.text()).slice(0, 200) } "
            + "catch (e) { return 'BLOCKED ' + e }"
        func request(_ path: String, in world: WKContentWorld) async throws -> String {
            let result = try await profile.webView.callAsyncJavaScript(
                fetch, arguments: ["path": path], contentWorld: world) as? String ?? "-"
            print("LIVE fetch \(path) \(world == .page ? "page" : "client"): \(result)")
            return result
        }
        let feedPath = "/api/recommend/item_list/?count=1"
        let robots = try await request("/robots.txt", in: .defaultClient)
        let feed = try await request(feedPath, in: .defaultClient)
        let feedOnPage = try await request(feedPath, in: .page)
        XCTAssertFalse(robots.hasPrefix("BLOCKED"), robots)
        XCTAssertTrue(feed.hasPrefix("BLOCKED"), feed)
        XCTAssertFalse(feedOnPage.contains("itemList"), feedOnPage)

        // Seitenwechsel ohne echte Navigation, so wie TikTok es beim Antippen macht.
        _ = try await profile.webView.evaluateJavaScript("history.pushState({}, '', '/foryou'); 0")
        try await Task.sleep(nanoseconds: 4_000_000_000)
        XCTAssertEqual(profile.webView.url?.path, "/@tiktok")

        // Echte Navigation auf einen Feed.
        _ = try await profile.webView.evaluateJavaScript("location.href = '/explore'; 0")
        try await Task.sleep(nanoseconds: 4_000_000_000)
        XCTAssertEqual(profile.webView.url?.path, "/@tiktok")
    }
}

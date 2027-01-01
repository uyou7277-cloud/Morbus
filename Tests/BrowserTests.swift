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
    private let messagesPage: String = {
        func item(_ name: String, _ text: String, _ time: String, unread: Bool) -> String {
            """
            <div data-e2e="dm-new-conversation-item" style="position:relative;display:flex;align-items:center;width:304px;height:72px">
              <div style="display:flex;align-items:center"><div data-e2e="dm-new-conversation-avatar">
                <span style="display:block;border-radius:50%;background:#58a"></span></div>
                <div><p data-e2e="dm-new-conversation-nickname" style="margin:0"><span>\(name)</span></p>
                  <p class="row" style="margin:0"></p></div></div>
              <div>\(unread ? "<div data-e2e='dm-new-conversation-unread'>1</div>" : "")
                <div role="button"><button data-e2e="conversation-more-action">…</button></div></div></div>
            <script>{ const row = document.currentScript.previousElementSibling.querySelector('.row');
                for (const [tag, text] of [['p', '\(text)'], ['div', ''], ['span', '\(time)']]) {
                  const el = document.createElement(tag); el.textContent = text; row.append(el); } }</script>
            """
        }
        func message(_ text: String, mine: Bool) -> String {
            """
            <div data-index="\(text)"><div data-e2e="dm-new-chat-item" style="display:flex;flex-direction:column">
              <div style="display:flex;flex-direction:column">
              <div data-area="Actions" style="display:flex;width:100%;flex-direction:\(mine ? "row-reverse" : "row")">
                <a><span data-e2e="chat-avatar" style="display:block;border-radius:50%;background:#58a"></span></a>
                <div><div data-e2e="dm-new-message-text" style="width:fit-content;max-width:var(--msg-max-width);margin-left:8px">\(text)</div></div>
              </div></div></div></div>
            """
        }
        return """
        <html data-theme="dark"><head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
        <body style="margin:0;background:#000"><div id="app"><div>
          <div><div style="position:fixed;left:0;top:0;width:72px;height:100%">
            <a data-e2e="nav-foryou" href="/foryou">Für dich</a><a data-e2e="nav-profile" href="/@anna">Profil</a>
            <div style="position:fixed;left:72px;width:320px">
              <div data-e2e="dm-new-conversation-header"><h2 style="margin:0">Nachrichten</h2></div>
              <div data-e2e="dm-new-conversation-list">
              \(item("Ben", "Kommst du Samstag?", "20:41", unread: true))\(item("Mira", "Danke dir", "19:05", unread: false))
            </div></div>
          </div></div>
          <div id="main-content-messages"><div data-e2e="dm-new-chatbox" style="display:flex;flex-direction:column;width:728px">
            <div style="display:flex"><div style="display:flex;align-items:center;gap:12px">
              <span data-e2e="top-chat-avatar" style="display:block;border-radius:50%;background:#58a"></span>
              <div><p data-e2e="dm-new-chat-nickname" style="margin:0">Ben</p><p style="margin:0">@ben</p></div></div></div>
            <div data-e2e="dm-new-message-list" style="flex:1">
              \(message("Hey!", mine: false))\(message("Kommst du Samstag?", mine: false))\(message("Klar, bin dabei", mine: true))
            </div>
            <div data-e2e="dm-new-chat-bottom"><div style="display:flex"><div data-e2e="message-input-area" style="flex:1;padding:9px 14px">
              <div data-e2e="dm-new-input-editor">Nachricht senden …</div></div></div></div>
          </div></div>
        </div></div></body></html>
        """
    }()

    private func attach(_ image: UIImage, _ name: String) {
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Die ganze App: Im offenen Chat verschwindet die Tab-Leiste und der Chat bekommt den Platz.
    func testChatHidesTabBar() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = try XCTUnwrap(scene.windows.first)
        func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
            view as? T ?? view.subviews.lazy.compactMap { find(type, in: $0) }.first
        }
        func screenshot(_ name: String) {
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            attach(image, name)
        }
        let webView = try XCTUnwrap(find(WKWebView.self, in: window))
        webView.stopLoading()
        webView.loadHTMLString(messagesPage, baseURL: Route.messages)

        func waitForHeight(_ condition: (CGFloat) -> Bool) async throws {
            for _ in 0..<300 where !condition(webView.bounds.height) {
                try await Task.sleep(nanoseconds: 200_000_000)
            }
            XCTAssertTrue(condition(webView.bounds.height), "Höhe \(webView.bounds.height)")
        }
        for _ in 0..<300 {
            let ready = try? await webView.evaluateJavaScript("document.documentElement.classList.contains('mb-dm')") as? Bool
            if ready == true { break }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        try await Task.sleep(nanoseconds: 2_000_000_000)
        screenshot("app-liste")
        let listHeight = webView.bounds.height

        _ = try await webView.evaluateJavaScript("document.querySelector('[data-e2e=dm-new-conversation-item]').click(); 0")
        try await waitForHeight { $0 > listHeight + 20 }
        try await Task.sleep(nanoseconds: 2_000_000_000)
        screenshot("app-chat")

        _ = try await webView.evaluateJavaScript("document.getElementById('mb-back').click(); 0")
        try await waitForHeight { $0 == listHeight }

        func findTabs(_ controller: UIViewController?) -> UITabBarController? {
            controller as? UITabBarController ?? controller?.children.lazy.compactMap { findTabs($0) }.first
        }
        if let tabs = findTabs(window.rootViewController) {
            tabs.selectedIndex = 2
            try await Task.sleep(nanoseconds: 2_000_000_000)
            screenshot("app-suche")
            tabs.selectedIndex = 0
        }
    }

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
            attach(image, "profile-ready")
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
            attach(image, name)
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

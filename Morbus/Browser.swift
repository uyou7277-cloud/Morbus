import UIKit
import WebKit

enum Tab: String, CaseIterable {
    case messages, activity, search, profile
}

/// Ein TikTok-Webview mit Sperre für alle Feeds.
@MainActor
final class Browser: NSObject, ObservableObject, Identifiable {
    /// Mit Handy-Kennung leitet TikTok /messages auf die Für-dich-Seite um. Nur die Desktop-Seite hat Chats.
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/18.5 Safari/605.1.15"

    private static let feedRules = Task { @MainActor in
        try await WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "feeds", encodedContentRuleList: FeedBlocker.rules)
    }

    let webView: WKWebView
    var onUser: ((String) -> Void)?

    @Published private(set) var canGoBack = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published var popup: Browser?
    @Published private(set) var isClosed = false

    private(set) var home: URL?
    private var observations: [NSKeyValueObservation] = []

    convenience init(tab: Tab) {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let script = try! String(contentsOf: Bundle.main.url(forResource: "inject", withExtension: "js")!, encoding: .utf8)
        configuration.userContentController.addUserScript(WKUserScript(
            source: "window.__morbusTab = '\(tab.rawValue)';\n" + script,
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        self.init(configuration: configuration)
        configuration.userContentController.add(self, name: "morbus")
    }

    /// Für neue Fenster verlangt WebKit genau die Konfiguration, die es selbst übergibt.
    private init(configuration: WKWebViewConfiguration) {
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.customUserAgent = Self.userAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
        observations = [
            webView.observe(\.canGoBack) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoBack = view.canGoBack }
            },
            webView.observe(\.isLoading) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.isLoading = view.isLoading }
            },
            // TikTok wechselt Seiten meist ohne echte Navigation. Das sieht nur diese Beobachtung.
            webView.observe(\.url) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.urlChanged(to: view.url) }
            },
        ]
    }

    func open(_ url: URL) {
        home = url
        errorMessage = nil
        Task {
            do {
                let rules = try await Self.feedRules.value
                // Erneutes Hinzufügen derselben Liste ersetzt sie nur.
                if let rules { webView.configuration.userContentController.add(rules) }
            } catch {
                assertionFailure("Feed-Regeln ungültig: \(error)")
            }
            webView.load(URLRequest(url: url))
        }
    }

    func reload() {
        errorMessage = nil
        if webView.url == nil, let home { open(home) } else { webView.reload() }
    }

    func pause() {
        webView.pauseAllMediaPlayback(completionHandler: nil)
        popup?.pause()
    }

    private func urlChanged(to url: URL?) {
        guard let url else { return }
        switch Route.decide(url) {
        case .allow, .external:
            break
        case .redirect(let target):
            webView.load(URLRequest(url: target))
        case .block:
            leaveBlockedPage()
        }
    }

    private func leaveBlockedPage() {
        webView.stopLoading()
        webView.pauseAllMediaPlayback(completionHandler: nil)
        // Nach dem Anmelden will TikTok zur Für-dich-Seite. Zurück zum Login wäre dann eine Schleife.
        if let previous = webView.backForwardList.backItem,
           Route.decide(previous.url) == .allow, !Route.isLogin(previous.url) {
            webView.go(to: previous)
        } else if let home {
            webView.load(URLRequest(url: home))
        } else {
            isClosed = true
        }
    }

    private func show(_ error: Error) {
        let error = error as NSError
        // Abgebrochene Ladevorgänge sind normal, auch die, die wir selbst sperren.
        let ignored = error.code == NSURLErrorCancelled || (error.domain == "WebKitErrorDomain" && error.code == 102)
        if !ignored { errorMessage = error.localizedDescription }
    }
}

extension Browser: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        // Captcha und Anmeldung laufen in eingebetteten Rahmen, die bleiben unberührt.
        // Neue Fenster (ohne Zielrahmen) prüft createWebViewWith.
        guard let url = action.request.url, let frame = action.targetFrame, frame.isMainFrame else {
            return decisionHandler(.allow)
        }
        switch Route.decide(url) {
        case .allow:
            decisionHandler(.allow)
        case .redirect(let target):
            decisionHandler(.cancel)
            webView.load(URLRequest(url: target))
        case .external(let target):
            decisionHandler(.cancel)
            UIApplication.shared.open(target)
        case .block:
            decisionHandler(.cancel)
            if webView.url.map(Route.isLogin) ?? true { leaveBlockedPage() }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        show(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension Browser: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let url = action.request.url ?? URL(string: "about:blank")!
        switch Route.decide(url.absoluteString.isEmpty ? URL(string: "about:blank")! : url) {
        case .allow:
            let browser = Browser(configuration: configuration)
            browser.onUser = onUser
            popup = browser
            return browser.webView
        case .redirect(let target):
            webView.load(URLRequest(url: target))
        case .external(let target):
            UIApplication.shared.open(target)
        case .block:
            break
        }
        return nil
    }

    func webViewDidClose(_ webView: WKWebView) {
        isClosed = true
    }
}

extension Browser: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.securityOrigin.host.hasSuffix("tiktok.com"),
              let name = message.body as? String, !name.isEmpty else { return }
        onUser?(name)
    }
}

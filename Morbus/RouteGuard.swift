import Foundation

/// Entscheidet für jede Adresse, ob sie in der App geöffnet werden darf.
/// Es ist eine Positivliste: Was hier nicht steht (Für dich, Entdecken, Gefolgt, LIVE, Shop,
/// Hashtags, Sounds ...), bleibt gesperrt, auch wenn TikTok neue Feeds einführt.
enum Route: Equatable {
    case allow
    case redirect(URL)
    case external(URL)
    case block

    static let base = URL(string: "https://www.tiktok.com")!
    static let messages = URL(string: "https://www.tiktok.com/messages")!

    private static let allowedSections: Set<String> = [
        "messages", "login", "signup", "logout", "setting", "link-phone-or-email",
        "oauth", "oauthLine", "passport", "feedback", "fp-invite",
        "t", "v", // Kurzlinks zu einzelnen Videos
    ]
    private static let shortLinkHosts: Set<String> = ["vm.tiktok.com", "vt.tiktok.com"]
    private static let loginHosts: Set<String> = [
        "accounts.google.com", "appleid.apple.com", "www.facebook.com", "m.facebook.com",
        "access.line.me", "kauth.kakao.com", "api.twitter.com", "x.com", "www.instagram.com",
    ]

    static func profile(_ username: String) -> URL {
        base.appendingPathComponent("@" + username.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")))
    }

    static func userSearch(_ query: String) -> URL {
        var components = URLComponents(url: base.appendingPathComponent("search/user"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        return components.url!
    }

    static func isLogin(_ url: URL) -> Bool {
        ["login", "signup"].contains(sections(of: url).first ?? "") || loginHosts.contains(url.host ?? "")
    }

    static func decide(_ url: URL) -> Route {
        if url.scheme == "about" || url.scheme == "blob" { return .allow }
        guard let scheme = url.scheme, ["http", "https"].contains(scheme),
              let host = url.host?.lowercased() else { return .block }

        if shortLinkHosts.contains(host) || loginHosts.contains(host) { return .allow }
        guard host == "tiktok.com" || host.hasSuffix(".tiktok.com") else { return .external(url) }
        guard ["tiktok.com", "www.tiktok.com", "m.tiktok.com"].contains(host) else { return .block }

        let path = sections(of: url)
        guard let first = path.first else { return .block }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }

        if first.hasPrefix("@") {
            return first.count > 1 && !path.contains("live") ? .allow : .block
        }
        if first == "search" {
            if path.count > 1, path[1] == "user" { return .allow }
            return value("q").map { .redirect(userSearch($0)) } ?? .block
        }
        if first == "link", let target = value("target").flatMap(URL.init(string:)),
           ["http", "https"].contains(target.scheme) {
            return .external(target)
        }
        return allowedSections.contains(first) ? .allow : .block
    }

    /// Pfadteile ohne Sprachkürzel: `/de-DE/login` wird zu `["login"]`.
    private static func sections(of url: URL) -> [String] {
        var parts = url.path.split(separator: "/").map(String.init)
        if let first = parts.first, first.range(of: "^[a-z]{2}(-[A-Za-z]{2,4})?$", options: .regularExpression) != nil {
            parts.removeFirst()
        }
        return parts
    }
}

/// Zweite Sicherung: sperrt die Schnittstellen, über die TikTok Feeds nachlädt.
/// Selbst wenn eine Feed-Seite durchrutscht, bleibt sie dadurch leer.
enum FeedBlocker {
    static let endpoints = [
        "recommend/item_list", "prefetch/recommend", "prefetch/explore", "preload/item_list",
        "explore/", "following/item_list", "friends/item_list", "related/item_list",
        "reflow/recommend", "topic/item_list", "drama/",
    ]

    static var rules: String {
        let list = endpoints.map { endpoint in
            [
                "trigger": ["url-filter": "^https?://[^/]*tiktok[^/]*/api/" + endpoint],
                "action": ["type": "block"],
            ]
        }
        return String(decoding: try! JSONSerialization.data(withJSONObject: list), as: UTF8.self)
    }
}

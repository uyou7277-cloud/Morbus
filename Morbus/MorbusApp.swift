import SwiftUI
import WebKit

@main
struct MorbusApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    @AppStorage("username") private var username = ""
    @State private var selection = Tab.messages
    @StateObject private var messages = Browser(tab: .messages)
    @StateObject private var activity = Browser(tab: .activity)
    @StateObject private var search = Browser(tab: .search)
    @StateObject private var profile = Browser(tab: .profile)

    var body: some View {
        TabView(selection: $selection) {
            BrowserScreen(browser: messages, title: "Nachrichten")
                .tabItem { Label("Nachrichten", systemImage: "paperplane.fill") }
                .tag(Tab.messages)
            OwnPageScreen(browser: activity, title: "Aktivität", username: $username)
                .tabItem { Label("Aktivität", systemImage: "bell.fill") }
                .tag(Tab.activity)
            SearchScreen(browser: search)
                .tabItem { Label("Suche", systemImage: "magnifyingglass") }
                .tag(Tab.search)
            OwnPageScreen(browser: profile, title: "Profil", username: $username)
                .tabItem { Label("Profil", systemImage: "person.fill") }
                .tag(Tab.profile)
        }
        .tint(Color(red: 1, green: 0.17, blue: 0.33))
        .onAppear {
            guard messages.home == nil else { return }
            for browser in [messages, activity, search, profile] {
                browser.onUser = { username = $0 }
            }
            messages.open(Route.messages)
        }
        .onChange(of: selection) { _ in
            [messages, activity, search, profile].forEach { $0.pause() }
        }
    }
}

/// Aktivität und Profil hängen am eigenen Nutzernamen. Den meldet die Seite nach dem Anmelden.
struct OwnPageScreen: View {
    let browser: Browser
    let title: String
    @Binding var username: String
    @State private var input = ""

    var body: some View {
        if username.isEmpty {
            VStack(spacing: 16) {
                Text("Melde dich zuerst im Tab „Nachrichten“ an.")
                Text("Falls hier danach nichts erscheint, gib deinen Nutzernamen ein:")
                    .font(.footnote).foregroundStyle(.secondary)
                TextField("@nutzername", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { username = input.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")) }
            }
            .multilineTextAlignment(.center)
            .padding(32)
        } else {
            BrowserScreen(browser: browser, title: title)
                .onAppear { openOwnPage() }
                .onChange(of: username) { _ in openOwnPage() }
        }
    }

    private func openOwnPage() {
        let url = Route.profile(username)
        if browser.home != url { browser.open(url) }
    }
}

struct SearchScreen: View {
    @ObservedObject var browser: Browser
    @State private var query = ""
    @State private var hasSearched = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Personen suchen oder @nutzername", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(submit)
            }
            .padding(10)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            .padding([.horizontal, .top], 12)
            .padding(.bottom, 4)

            if hasSearched {
                BrowserScreen(browser: browser, title: "Suche")
            } else {
                Spacer()
                Text("Mit @ am Anfang öffnet sich das Profil direkt.")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    private func submit() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        hasSearched = true
        browser.open(text.hasPrefix("@") && text.count > 1 ? Route.profile(text) : Route.userSearch(text))
    }
}

struct BrowserScreen: View {
    @ObservedObject var browser: Browser
    let title: String
    var onClose: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(title).font(.headline)
                HStack {
                    if let onClose {
                        Button(action: onClose) { Image(systemName: "xmark") }
                            .accessibilityLabel("Schließen")
                            .padding(.trailing, 12)
                    }
                    if browser.canGoBack {
                        Button { browser.webView.goBack() } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Zurück")
                    }
                    Spacer()
                    if browser.isLoading {
                        ProgressView()
                    } else {
                        Button { browser.reload() } label: { Image(systemName: "arrow.clockwise") }
                            .accessibilityLabel("Neu laden")
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            Divider()
            ZStack {
                WebView(webView: browser.webView)
                if let message = browser.errorMessage {
                    VStack(spacing: 16) {
                        Text(message).multilineTextAlignment(.center)
                        Button("Erneut versuchen") { browser.reload() }.buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                }
            }
        }
        // Geteilte Links und die Anmeldung über Google/Apple/Facebook öffnen eigene Fenster.
        .fullScreenCover(item: $browser.popup) { popup in
            PopupScreen(browser: popup) { browser.popup = nil }
        }
    }
}

struct PopupScreen: View {
    @ObservedObject var browser: Browser
    let close: () -> Void

    var body: some View {
        BrowserScreen(browser: browser, title: "", onClose: close)
            .onChange(of: browser.isClosed) { if $0 { close() } }
            .onDisappear { browser.pause() }
    }
}

struct WebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

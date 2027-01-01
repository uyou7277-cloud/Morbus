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
        TabView(selection: tabSelection) {
            BrowserScreen(browser: messages)
                .tabItem { Label("Nachrichten", systemImage: "paperplane.fill") }
                .tag(Tab.messages)
            OwnPageScreen(browser: activity, username: $username)
                .tabItem { Label("Aktivität", systemImage: "bell.fill") }
                .tag(Tab.activity)
            SearchScreen(browser: search)
                .tabItem { Label("Suche", systemImage: "magnifyingglass") }
                .tag(Tab.search)
            OwnPageScreen(browser: profile, username: $username)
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
        // TikTok entscheidet selbst über hell oder dunkel. Status- und Tab-Leiste passen sich an.
        .preferredColorScheme(messages.page.dark.map { $0 ? .dark : .light })
    }

    /// Erneutes Antippen des aktiven Tabs führt zu dessen Anfang zurück.
    private var tabSelection: Binding<Tab> {
        Binding {
            selection
        } set: { new in
            if new == selection {
                [Tab.messages: messages, .activity: activity, .search: search, .profile: profile][new]?.goHome()
            }
            selection = new
        }
    }
}

/// Aktivität und Profil hängen am eigenen Nutzernamen. Den meldet die Seite nach dem Anmelden.
struct OwnPageScreen: View {
    let browser: Browser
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
            BrowserScreen(browser: browser)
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
            Text("Suche")
                .font(.system(size: 32, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 12)
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Personen suchen oder @nutzername", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(submit)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Eingabe löschen")
                }
            }
            .font(.system(size: 17))
            .padding(.horizontal, 14)
            .frame(height: 42)
            .background(Color(.secondarySystemBackground), in: Capsule())
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)

            if hasSearched {
                BrowserScreen(browser: browser)
            } else {
                Spacer()
                Text("Finde Personen über ihren Namen")
                    .font(.headline)
                Text("Mit @ am Anfang öffnet sich das Profil direkt.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .padding(.top, 4)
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
    var onClose: (() -> Void)?

    var body: some View {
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
            } else if !browser.hasContent {
                ProgressView()
            }
        }
        .overlay(alignment: .topLeading) {
            if !browser.page.covered {
                HStack(spacing: 8) {
                    if let onClose { FloatingButton(icon: "xmark", label: "Schließen", action: onClose) }
                    if browser.canGoBack {
                        FloatingButton(icon: "chevron.left", label: "Zurück") { browser.webView.goBack() }
                    }
                }
                .padding(.leading, 12)
                .padding(.top, 8)
            }
        }
        .background(Color(.systemBackground))
        .toolbar(browser.page.chat ? .hidden : .visible, for: .tabBar)
        // Geteilte Links und die Anmeldung über Google/Apple/Facebook öffnen eigene Fenster.
        .fullScreenCover(item: $browser.popup) { popup in
            PopupScreen(browser: popup) { browser.popup = nil }
        }
    }
}

struct FloatingButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(.regularMaterial, in: Circle())
        }
        .accessibilityLabel(label)
    }
}

struct PopupScreen: View {
    @ObservedObject var browser: Browser
    let close: () -> Void

    var body: some View {
        BrowserScreen(browser: browser, onClose: close)
            .onChange(of: browser.isClosed) { if $0 { close() } }
            .onDisappear { browser.pause() }
    }
}

struct WebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

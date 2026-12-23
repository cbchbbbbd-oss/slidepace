import SwiftUI
import WebKit
import CryptoKit

/// Forest's own sign-in page (Apple, Google or email), the way the Forest browser extension opens it.
/// SlidePace never sees the password: the page hands back a one-time code that only this sign-in can use.
struct ForestSignIn: Identifiable {
    let id = UUID()
    let verifier: String
    let page: URL

    static let clientID = "3b9313c6-71f4-4830-82f5-3b634f278a0f"
    static let redirect = URL(string: "https://kjacjjdnoddnpbbcjilcajfhhbdhkpgk.chromiumapp.org/")!
    static var base: URL { URL(string: LaunchOptions.value(after: "-forestAuth") ?? "https://auth.seekrtech.com")! }
    /// The servers a sign-in may come back from, and the Forest server that goes with each.
    static var servers: [String: String] {
        var s = ["https://auth.seekrtech.com": "https://c88fef96.forestapp.cc/api/v1",
                 "https://auth.upwardsware.com": "https://forest-china.upwardsware.com/api/v1"]
        if let test = LaunchOptions.value(after: "-forestAuth"), let api = LaunchOptions.value(after: "-forestBase") { s[test] = api }
        return s
    }

    init() {
        let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        var rng = SystemRandomNumberGenerator()
        verifier = String((0..<64).map { _ in letters.randomElement(using: &rng)! })
        var c = URLComponents(url: ForestSignIn.base.appendingPathComponent("entry"), resolvingAgainstBaseURL: false)!
        c.queryItems = [
            .init(name: "scope", value: "/"), .init(name: "audience", value: "seekrtech.forest"),
            .init(name: "code_challenge_method", value: "S256"), .init(name: "code_challenge", value: ForestSignIn.challenge(verifier)),
            .init(name: "response_type", value: "code"), .init(name: "client_id", value: ForestSignIn.clientID),
            .init(name: "redirect_uri", value: ForestSignIn.redirect.absoluteString), .init(name: "platform", value: "web"),
            .init(name: "language", value: Lang.isArabic ? "ar" : "en"), .init(name: "region", value: Locale.current.region?.identifier ?? "Unknown"),
            .init(name: "variant", value: "standalone"),
        ]
        page = c.url!
    }

    /// Forest's server expects the SHA-256 written in hex.
    static func challenge(_ verifier: String) -> String {
        SHA256.hash(data: Data(verifier.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    enum Answer: Equatable {
        case code(String, origin: String)
        /// An account from before the new sign-in: Forest asks for its email and password.
        case older(email: String)
        case failed
    }

    /// What the page answered, or nil while it is still an ordinary page.
    static func answer(from url: URL) -> Answer? {
        guard url.host == redirect.host else { return nil }
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ n: String) -> String? { q.first { $0.name == n }?.value.flatMap { $0.isEmpty ? nil : $0 } }
        if let email = value("sign_in_with_legacy") { return .older(email: email) }
        guard let code = value("code") else { return .failed }
        let origin = value("origin") ?? base.absoluteString
        // the code is only ever sent to Forest's own servers
        return servers[origin] == nil ? .failed : .code(code, origin: origin)
    }
}

struct ForestSignInSheet: View {
    let signIn: ForestSignIn
    let done: (ForestSignIn.Answer) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var host = ""
    @State private var loading = true
    @State private var problem: String? = nil

    var body: some View {
        NavigationStack {
            ForestSignInPage(signIn: signIn, host: $host, loading: $loading, problem: $problem) { a in
                dismiss()
                done(a)
            }
            .ignoresSafeArea(edges: .bottom)
            .overlay { if loading { ProgressView().controlSize(.large) } }
            .safeAreaInset(edge: .bottom) {
                if let t = host == "accounts.google.com" ? Lang.t("Google does not allow signing in inside another app. Go back and choose Apple or email.") : problem {
                    Text(t).font(.footnote).multilineTextAlignment(.center).padding(12).frame(maxWidth: .infinity).background(.regularMaterial)
                        .accessibilityIdentifier("forestPageProblem")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("forestPageCancel") }
                // always shows whose page this is
                ToolbarItem(placement: .principal) { Label(host, systemImage: "lock.fill").labelStyle(.titleAndIcon).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .interactiveDismissDisabled()
        .modifier(PageSized())
    }
}

/// Room enough for the whole page on an iPad.
private struct PageSized: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, *) { content.presentationSizing(.page) } else { content }
    }
}

private struct ForestSignInPage: UIViewRepresentable {
    let signIn: ForestSignIn
    @Binding var host: String
    @Binding var loading: Bool
    @Binding var problem: String?
    let done: (ForestSignIn.Answer) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()      // nothing of the sign-in stays behind
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        w.allowsBackForwardNavigationGestures = true
        w.accessibilityIdentifier = "forestPage"
        w.load(URLRequest(url: signIn.page))
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let page: ForestSignInPage
        private var finished = false
        init(_ p: ForestSignInPage) { page = p }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            if let url = action.request.url, let a = ForestSignIn.answer(from: url) {
                decisionHandler(.cancel)
                if !finished { finished = true; page.done(a) }
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { page.loading = true; page.problem = nil }
        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { page.host = webView.url?.host ?? "" }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { page.loading = false; page.host = webView.url?.host ?? "" }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }

        private func failed(_ error: Error) {
            page.loading = false
            let e = error as NSError
            // 102 and -999: the page was left on purpose
            if !finished, e.code != 102, e.code != NSURLErrorCancelled { page.problem = error.localizedDescription }
        }

        /// A page that wants a new window opens in this one.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if action.targetFrame == nil { webView.load(action.request) }
            return nil
        }
    }
}

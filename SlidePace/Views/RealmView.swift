import Combine
import SwiftUI
import WebKit

/// His kingdom. The valley, its people and its rules are drawn and worked out by the pages in `Resources/Realm` (their source is in `Realm/`), the very same as on the laptop.
/// This screen tells them what he has studied and writes down whatever he does there.
struct RealmScreen: View {
    let onClose: () -> Void
    /// He has seen that it takes some study, and goes to it.
    var onStudy: () -> Void = {}
    @EnvironmentObject private var store: Store
    @Environment(\.scenePhase) private var phase
    @StateObject private var desk = RealmDesk()

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.11, blue: 0.11).ignoresSafeArea()
            RealmPage(desk: desk).id(desk.round).ignoresSafeArea()
            if desk.trouble {
                VStack(spacing: 16) {
                    ArtIcon(name: "castle", size: 84)
                    Text("The kingdom could not be opened").font(.title3.weight(.semibold))
                    HStack(spacing: 12) {
                        Button("Try again") { desk.reload() }.buttonStyle(.borderedProminent).accessibilityIdentifier("realmAgain")
                        Button("Close", action: onClose).buttonStyle(.bordered).accessibilityIdentifier("realmClose")
                    }
                    .controlSize(.large)
                }
                .foregroundStyle(.white)
                .padding(30)
            }
            if LaunchOptions.isUITest {
                VStack { TestProbe(id: "realmState", value: desk.state); TestProbe(id: "realmDeeds", value: String(desk.deeds)); TestProbe(id: "realmShade", value: desk.shadows); TestProbe(id: "realmSaid", value: desk.lastSaid) }.allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // a finger that pulls the valley to the side must not pull the app away
        .defersSystemGestures(on: .all)
        .onAppear {
            desk.store = store; desk.onClose = onClose; desk.onStudy = onStudy
            RealmBell.shared.inside = true
            store.newDeeds = { [weak desk] in desk?.merge($0) }
        }
        .onDisappear {
            store.newDeeds = nil
            RealmBell.shared.inside = false
            store.saveDeeds()
            // the laptop hears of it at once
            RelaySync.shared.nextSay = .distantPast
        }
        .onChange(of: phase) { _, p in if p == .active { desk.wake() } else if p == .background { desk.rest() } }
        .onReceive(store.objectWillChange.debounce(for: .seconds(0.6), scheduler: RunLoop.main)) { _ in desk.learn() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { desk.keyboard($0) }
    }
}

/// What the pages and the app say to each other.
@MainActor
final class RealmDesk: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate, UIScrollViewDelegate {
    /// "loading", "ready", and then "valley" (nothing founded yet), "gate" (closed) or "open"
    @Published private(set) var state = "loading"
    @Published var trouble = false
    /// A new number is a new page, drawn by a new process.
    @Published private(set) var round = 0
    /// How many things he has done, and the last thing that was said: for the tests.
    @Published private(set) var deeds = 0
    @Published private(set) var lastSaid = ""
    /// How this device draws shadows: "hard", "soft", or not at all.
    @Published private(set) var shadows = ""
    weak var store: Store?
    weak var page: WKWebView?
    var onClose: () -> Void = {}
    var onStudy: () -> Void = {}
    /// The days as the pages know them.
    private var said = ""
    private var on = false
    private var starts = 0
    private var againByItself = false

    func reload() { trouble = false; state = "loading"; on = false; round += 1 }

    /// If nothing answers after a while the page is made anew, once. If that doesn't help either, it says so instead of staying dark.
    func watch() {
        starts += 1
        let mine = starts, slow = LaunchOptions.isUITest
        DispatchQueue.main.asyncAfter(deadline: .now() + (slow ? 100 : 12)) { [weak self] in
            guard let self, self.starts == mine, self.state == "loading", !self.trouble, !self.againByItself else { return }
            self.againByItself = true
            print("realm: nothing came, the page is made anew")
            self.round += 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (slow ? 240 : 30)) { [weak self] in if let self, self.starts == mine, self.state == "loading" { self.trouble = true } }
    }

    private func run(_ script: String) { page?.evaluateJavaScript("void (\(script))") { _, _ in } }

    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let m = message.body as? [String: Any], let t = m["t"] as? String else { return }
        switch t {
        case "ready":
            guard let store else { return }
            trouble = false; state = "ready"; againByItself = false; on = true
            let now = Date()
            said = store.realmDaysJSON(now: now)
            run("SPRealm.start({days:\(said),events:\(store.deedsJSON),lang:'\(Lang.isArabic ? "ar" : "en")',art:'./art/',now:\(Int((now.timeIntervalSince1970 * 1000).rounded()))})")
        case "state": state = m["gate"] as? Bool == false ? "gate" : m["founded"] as? Bool == true ? "open" : "valley"
        case "event":
            guard let e = m["e"] as? [String: Any], let id = (e["eid"] ?? e["id"]) as? String, let v = m["v"] as? String else { return }
            if store?.addDeed(RealmEvent(id: id, v: v)) == true { deeds += 1; lastSaid = e["k"] as? String ?? "" }
        case "echo", "touched": PageTouch.note(m)
        case "haptic": UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case "study": onStudy()
        case "close": onClose()
        // the system has taken the pictures away from the page: it is made anew
        case "lost": reload()
        case "say": shadows = m["why"] as? String ?? ""
        case "trouble":
            print("realm:", m["why"] as? String ?? "")
            lastSaid = "trouble \(m["why"] as? String ?? "")"
            if state == "loading" { trouble = true }
        default: break
        }
    }

    /// Something was studied, here or on the laptop.
    func learn() {
        guard on, let store else { return }
        let d = store.realmDaysJSON()
        guard d != said else { return }
        said = d
        run("SPRealm.learn(\(d))")
    }
    /// Something was done in the kingdom on the laptop.
    func merge(_ l: [RealmEvent]) {
        guard on else { return }
        lastSaid = "merged \(l.count)"
        run("SPRealm.merge([\(l.map(\.v).joined(separator: ","))])")
    }
    func rest() { if on { run("SPRealm.rest()") } }
    /// The keyboard lies over the pages: what he writes in moves up until it stands above it. The small keyboard that floats about is left where he has put it.
    func keyboard(_ n: Notification) {
        guard on, let v = page, let w = v.window, let f = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let r = v.convert(w.convert(f, from: w.screen.coordinateSpace), from: w)
        run("SPRealm.keys(\(r.width > v.bounds.width * 0.9 ? Int(max(0, v.bounds.maxY - r.minY)) : 0))")
    }
    /// The pages fill the screen exactly and never move by themselves, not even for the keyboard.
    func scrollViewDidScroll(_ s: UIScrollView) { if s.contentOffset != .zero { s.contentOffset = .zero } }
    func wake() { if on { run("SPRealm.wake()"); learn() } }

    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.request.url?.scheme == RealmFiles.scheme ? .allow : .cancel }
    func webView(_ v: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { trouble = true }
    /// The system took the page's memory away. Everything he did is written down already, so it simply begins again.
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { state = "loading"; on = false; v.reload(); watch() }
}

/// Hands the pages their files: from the app itself, never from the network.
final class RealmFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "sprealm"
    static let home = URL(string: "sprealm://app/index.html")!
    private var running = Set<ObjectIdentifier>()

    func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
        let id = ObjectIdentifier(task), url = task.request.url!, file = Self.file(url.path(percentEncoded: false))
        running.insert(id)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let d = file.flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }
            DispatchQueue.main.async { self?.answer(task, id, url, d, Self.type(file?.pathExtension ?? "")) }
        }
    }
    func webView(_ v: WKWebView, stop task: WKURLSchemeTask) { running.remove(ObjectIdentifier(task)) }

    private func answer(_ task: WKURLSchemeTask, _ id: ObjectIdentifier, _ url: URL, _ d: Data?, _ type: String) {
        guard running.remove(id) != nil else { return }
        let head = ["Content-Type": type, "Content-Length": "\(d?.count ?? 0)", "Access-Control-Allow-Origin": "*", "Cache-Control": "no-store"]
        task.didReceive(HTTPURLResponse(url: url, statusCode: d == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: head)!)
        if let d { task.didReceive(d) }
        task.didFinish()
    }

    static var folder: URL { Bundle.main.bundleURL.appendingPathComponent("Realm", isDirectory: true) }
    /// Only the folder of the kingdom, and nothing outside it.
    static func file(_ path: String) -> URL? {
        let p = path.split(separator: "/").map(String.init)
        guard (1...2).contains(p.count), !p.contains(where: { $0.hasPrefix(".") || $0.contains("\\") }), p.count == 1 || ["pics", "sounds", "fonts", "art"].contains(p[0]) else { return nil }
        let u = folder.appendingPathComponent(p.joined(separator: "/"))
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    static func type(_ ext: String) -> String { ext == "css" ? "text/css; charset=utf-8" : LibraryFiles.type(ext) }
    /// The picture of the kingdom: his own, or the one that comes with the app.
    static let cover: UIImage? = ["art/cover.webp", "cover.webp"].lazy.compactMap { file($0).flatMap { UIImage(contentsOfFile: $0.path) } }.first
}

private struct RealmPage: UIViewRepresentable {
    let desk: RealmDesk

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(RealmFiles(), forURLScheme: RealmFiles.scheme)
        c.userContentController.add(desk, name: "realm")
        PageTouch.follow(c.userContentController, handler: "realm")
        c.websiteDataStore = .default()
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.suppressesIncrementalRendering = true
        let v = WKWebView(frame: .zero, configuration: c)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.scrollView.isScrollEnabled = false
        v.scrollView.bounces = false
        v.scrollView.contentInsetAdjustmentBehavior = .never
        v.scrollView.pinchGestureRecognizer?.isEnabled = false
        v.scrollView.delegate = desk
        v.allowsLinkPreview = false
        v.navigationDelegate = desk
        #if DEBUG
        v.isInspectable = true
        #endif
        v.accessibilityIdentifier = "realmPage"
        desk.page = v
        v.load(URLRequest(url: RealmFiles.home))
        desk.watch()
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {}
    static func dismantleUIView(_ v: WKWebView, coordinator: ()) {
        v.stopLoading()
        v.configuration.userContentController.removeScriptMessageHandler(forName: "realm")
        v.loadHTMLString("", baseURL: nil)
    }
}

// MARK: On the achievements page

/// The way into the kingdom: what it is called, how it stands, and whether the gates are open.
struct KingdomCard: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var bell = RealmBell.shared
    @Environment(\.theme) private var theme

    var body: some View {
        let k = bell.brief, founded = k?.founded == true
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 96)
            Text("Your kingdom").font(.subheadline.weight(.semibold)).foregroundStyle(AchievementToast.gold)
            Text(verbatim: founded ? k?.name.flatMap { $0.isEmpty ? nil : $0 } ?? Lang.t("Your kingdom") : Lang.t("A valley is waiting"))
                .font(theme.titleFont(38)).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("kingdomName")
            if let k { facts(k).padding(.top, 8) }
            if founded { ProgressView(value: min(1, max(0, k?.share ?? 0))).tint(AchievementToast.gold).frame(maxWidth: 420).padding(.top, 14) }
            HStack(spacing: 18) {
                Button { bell.open = true } label: {
                    Label { Text(verbatim: Lang.t(!founded ? "Begin the kingdom" : k?.gate.open == false ? "To the gates" : "Enter the kingdom")) } icon: { Image(systemName: founded && k?.gate.open == false ? "lock.fill" : "arrow.forward") }
                        .font(.headline).padding(.horizontal, 24).frame(height: 50)
                        .background(Capsule().fill(theme.accent)).foregroundStyle(theme.onAccent)
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityIdentifier("kingdomEnter")
                if let k, founded { gate(k.gate) }
            }
            .padding(.top, 18)
        }
        .foregroundStyle(.white)
        .padding(26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { g in
                ZStack {
                    Color(red: 0.10, green: 0.22, blue: 0.16)
                    if let c = RealmFiles.cover { Image(uiImage: c).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height, alignment: .center).clipped() }
                    LinearGradient(stops: [.init(color: .black.opacity(0.02), location: 0), .init(color: .black.opacity(0.62), location: 0.78), .init(color: .black.opacity(0.72), location: 1)], startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: theme.pixel ? 0 : max(12, theme.radius), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("kingdom")
        .task { await bell.look(store) }
        .onReceive(store.objectWillChange.debounce(for: .seconds(0.7), scheduler: RunLoop.main)) { _ in Task { await bell.look(store) } }
        .onChange(of: bell.open) { _, o in if !o { Task { await bell.look(store) } } }
    }

    @ViewBuilder private func facts(_ k: RealmBrief) -> some View {
        FlowLayout(spacing: 18) {
            if k.founded {
                if let r = k.rank, let n = r.count > 1 && Lang.isArabic ? r[1] : r.first { Text(verbatim: n).fontWeight(.bold) }
                Text(verbatim: Lang.f("%@ people", Fmt.num(k.people ?? 0)))
                Text(verbatim: Lang.f("%@ coins", Fmt.num(k.coins ?? 0))).accessibilityIdentifier("kingdomCoins")
                Text(verbatim: Lang.f("Happiness %@", Fmt.num(k.mood ?? 0) + "%"))
                Text(verbatim: (k.sites ?? 0) > 0 ? Lang.f("%@ of %@ builders at work", Fmt.num(min(k.sites ?? 0, k.builders ?? 1)), Fmt.num(k.builders ?? 1)) : Lang.t("The builders have nothing to do"))
            } else {
                Text(verbatim: Lang.f("%@ coins from your study since 1 December", Fmt.num(k.total))).accessibilityIdentifier("kingdomCoins")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.white.opacity(0.92))
    }

    @ViewBuilder private func gate(_ g: RealmBrief.Gate) -> some View {
        if g.open { Text("The gates are open").font(.subheadline).foregroundStyle(.white.opacity(0.9)).accessibilityIdentifier("kingdomGate") } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: Lang.f("%@ to go", Fmt.duration(Double(max(0, g.need - g.have)) * 60))).font(.subheadline.weight(.bold)).accessibilityIdentifier("kingdomGate")
                Text(verbatim: Lang.f(g.exam ? "Exam today: open after %@ of study" : g.uni ? "Lectures today: open after %@ of study" : "No lectures today: open after %@ of study", Fmt.duration(Double(g.need) * 60))).font(.footnote).foregroundStyle(.white.opacity(0.85))
            }
        }
    }
}

/// What a sitting has brought the kingdom, for a few seconds at the top of the screen.
struct RealmToast: View {
    let news: RealmBell.News
    @Environment(\.theme) private var theme
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        let pixel = Art.pixel(settings.artStyle, theme: theme)
        HStack(spacing: 16) {
            ArtIcon(name: "castle", size: pixel ? 48 : 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: news.title).font(pixel ? .custom("Silkscreen-Regular", size: 18) : theme.titleFont(22)).foregroundStyle(AchievementToast.gold).accessibilityIdentifier("realmNews")
                if !news.text.isEmpty { Text(verbatim: news.text).font(.subheadline).foregroundStyle(.white.opacity(0.85)) }
            }
            .lineLimit(2).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: 520)
        .background {
            if pixel { PixelFrame() } else {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(LinearGradient(colors: [Color(red: 0.17, green: 0.12, blue: 0.09), Color(red: 0.08, green: 0.06, blue: 0.06)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LinearGradient(colors: [AchievementToast.gold, AchievementToast.gold.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
            }
        }
        .environment(\.layoutDirection, Lang.direction)
        .accessibilityElement(children: .contain)
    }
}

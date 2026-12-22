import SwiftUI
import WebKit
import Combine

enum WorldMotion: String, CaseIterable, Identifiable {
    case calm, normal, epic
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .calm: return "Calm"
        case .normal: return "Normal"
        case .epic: return "Epic"
        }
    }
    var power: Double { self == .calm ? 0.45 : self == .normal ? 1 : 1.6 }
    var frames: Int { self == .calm ? 30 : 60 }
}

/// The one living world in the app. It draws in a single page that ships inside the app (world.html: no internet, no tracking)
/// and moves to whichever screen shows it. Screens without it show a still picture of the same place.
@MainActor
final class WorldEngine: NSObject, ObservableObject, WKNavigationDelegate {
    static let shared = WorldEngine()

    let web: WKWebView
    /// A still of each world, for quieter screens and for the moment before the page is ready.
    @Published private(set) var stills: [String: UIImage] = [:]
    /// Read by the automated tests.
    @Published private(set) var state = "loading"
    @Published private(set) var frameCount = 0

    private var hosts: [WeakHost] = []
    private var ready = false
    private var wanted = Options()
    private var shown = Options(id: "")
    private var active = true
    private var stillTask: Task<Void, Never>?

    struct Options: Equatable {
        var id = "dark"
        var growth = 0.5
        var power = 1.0
        var frames = 60
        var moving = true
    }

    private struct WeakHost { weak var view: WorldHost? }

    /// Tests take a still frame, unless they are about the movement itself.
    static var frozen: Bool { (LaunchOptions.isUITest && !LaunchOptions.arguments.contains("-liveWorld")) || LaunchOptions.isUnitTest }

    override init() {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        c.suppressesIncrementalRendering = true
        web = WKWebView(frame: CGRect(x: 0, y: 0, width: 1024, height: 768), configuration: c)
        super.init()
        web.navigationDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isUserInteractionEnabled = false
        web.accessibilityElementsHidden = true
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        load()
        let n = NotificationCenter.default
        n.addObserver(self, selector: #selector(refresh), name: .NSProcessInfoPowerStateDidChange, object: nil)
        n.addObserver(self, selector: #selector(refresh), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    private func load() {
        ready = false
        guard let u = Bundle.main.url(forResource: "world", withExtension: "html"), let html = try? String(contentsOf: u, encoding: .utf8) else { state = "missing"; return }
        web.loadHTMLString(html, baseURL: nil)
    }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated {
            ready = true
            shown = Options(id: "")
            push()
        }
    }

    /// Nothing but the page inside the app may load here.
    nonisolated func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = MainActor.assumeIsolated { action.request.url?.absoluteString ?? "" }
        decisionHandler(url.isEmpty || url == "about:blank" ? .allow : .cancel)
    }

    /// iPadOS stopped the drawing process to save memory: start it again.
    nonisolated func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { MainActor.assumeIsolated { load() } }

    // MARK: Which screen has it

    fileprivate func attach(_ h: WorldHost) {
        hosts.removeAll { $0.view == nil || $0.view === h }
        hosts.append(WeakHost(view: h))
        settle()
    }

    fileprivate func detach(_ h: WorldHost) {
        hosts.removeAll { $0.view == nil || $0.view === h }
        settle()
    }

    private func settle() {
        guard let top = hosts.last?.view else { push(); return }
        if web.superview !== top {
            web.frame = top.bounds
            top.addSubview(web)
        }
        push()
    }

    // MARK: What it shows

    func show(_ o: Options) { wanted = o; push() }
    func setActive(_ on: Bool) { active = on; push() }
    @objc private func refresh() { DispatchQueue.main.async { self.push() } }

    /// Something good happened: petals gust, a star falls, embers fly.
    func pulse(_ kind: String) {
        guard ready, !WorldEngine.frozen, hosts.last?.view != nil else { return }
        web.evaluateJavaScript("World.pulse('\(kind)')", completionHandler: nil)
    }

    var allowed: Bool { !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled }

    private func push() {
        guard ready else { return }
        let play = active && wanted.moving && allowed && !WorldEngine.frozen && hosts.last?.view != nil
        var parts = ["freeze:\(WorldEngine.frozen)", "play:\(play)"]
        if shown.id != wanted.id { parts.append("id:'\(wanted.id)'") }
        if shown.growth != wanted.growth || shown.id != wanted.id { parts.append(String(format: "growth:%.3f", wanted.growth)) }
        parts.append(String(format: "power:%.2f", wanted.power))
        parts.append("fps:\(wanted.frames)")
        let changed = shown.id != wanted.id
        shown = wanted
        web.evaluateJavaScript("World.set({\(parts.joined(separator: ","))})") { [weak self] result, error in
            guard let self else { return }
            self.state = error == nil ? "\(result as? String ?? "?")\(play ? " moving" : " still")" : "error: \(error!.localizedDescription)"
        }
        if changed || stills[wanted.id] == nil { takeStill(wanted.id) }
    }

    private func takeStill(_ id: String) {
        stillTask?.cancel()
        stillTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, !Task.isCancelled, self.shown.id == id, self.web.window != nil, self.web.bounds.width > 50 else { return }
            let c = WKSnapshotConfiguration()
            c.snapshotWidth = NSNumber(value: Double(min(900, self.web.bounds.width)))
            if let image = try? await self.web.takeSnapshot(configuration: c) { self.stills[id] = image }
        }
    }

    /// The drawing clock, so a test can see that it runs.
    func readClock() async -> Double { (try? await web.evaluateJavaScript("World.time()") as? Double) ?? -1 }
}

/// Holds the page while its screen is visible.
final class WorldHost: UIView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { WorldEngine.shared.attach(self) } else { WorldEngine.shared.detach(self) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        subviews.first?.frame = bounds
    }
}

private struct LiveWorld: UIViewRepresentable {
    func makeUIView(context: Context) -> WorldHost {
        let v = WorldHost()
        v.isUserInteractionEnabled = false
        v.clipsToBounds = true
        v.accessibilityElementsHidden = true
        return v
    }
    func updateUIView(_ v: WorldHost, context: Context) {}
}

/// The background of a screen: its theme's world, moving on the main screens and still (and softer) behind lists.
struct WorldBackdrop: View {
    enum Style { case live, session, quiet }
    var style: Style = .live
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var engine = WorldEngine.shared
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        let id = theme.worldID(scheme)
        ZStack {
            theme.bg
            if settings.worldOn && (style != .session || settings.worldInSession) {
                if let still = engine.stills[id] {
                    GeometryReader { g in
                        Image(uiImage: still).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    }
                }
                if style != .quiet { LiveWorld() }
                if style == .quiet { theme.bg.opacity(theme.isDark || (theme.scheme == nil && scheme == .dark) ? 0.62 : 0.55) }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Tells the world which theme, how full and how lively it should be.
struct WorldDriver: ViewModifier {
    @ObservedObject var store: Store
    @ObservedObject var settings: AppSettings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .environment(\.worldShown, settings.worldOn)
            .onAppear { update() }
            .onChange(of: settings.themeID) { _, _ in update() }
            .onChange(of: scheme) { _, _ in update() }
            .onChange(of: settings.worldOn) { _, _ in update() }
            .onChange(of: settings.worldMotion) { _, _ in update() }
            .onChange(of: settings.worldGrows) { _, _ in update() }
            .onChange(of: settings.dailyGoalHours) { _, _ in update() }
            .onChange(of: store.sessions.count) { _, _ in update() }
            .onChange(of: phase) { _, p in WorldEngine.shared.setActive(p != .background); if p == .active { update() } }
    }

    private func update() {
        let today = store.seconds(in: StatsRange.today.interval())
        let growth = settings.worldGrows ? 0.12 + 0.88 * min(1, today / settings.dailyGoalSeconds) : 0.75
        WorldEngine.shared.show(.init(id: settings.theme.worldID(scheme), growth: (growth * 50).rounded() / 50,
                                      power: settings.worldMotion.power, frames: settings.worldMotion.frames, moving: settings.worldOn))
    }
}

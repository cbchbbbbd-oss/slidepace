import SwiftUI
import WebKit

/// A resting place of a long journey, alive: fire and smoke, wind in the branches, water, animals. It is drawn by Resources/Roads/camp.js, the same file as on the laptop.
/// It lies over the painted scene and comes in softly once it can draw; if it cannot, the painting underneath simply stays.
struct CampView: View {
    /// "silk3": the pictures are `silk3-camp.webp` and `silk3-life.webp`.
    let name: String
    /// What falls or flies over it: snow, leaves, sand.
    let air: String
    var still = false
    @State private var ready = false
    @State private var tired = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var calm

    private var stops: Bool { still || calm || tired || phase != .active }

    var body: some View {
        ZStack {
            CampPage(name: name, still: stops, ready: $ready)
            if !CampFiles.indoors(name) {
                TimelineView(.animation(minimumInterval: 1.0 / 20, paused: stops)) { t in
                    Canvas { g, size in RoadPaint.air(g, size, air, t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) * 0.6, 0.8) }
                }
            }
        }
        .opacity(ready ? 1 : 0)
        .animation(.easeInOut(duration: 0.8), value: ready)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in tired = ProcessInfo.processInfo.isLowPowerModeEnabled }
    }
}

private struct CampPage: UIViewRepresentable {
    let name: String
    let still: Bool
    @Binding var ready: Bool

    func makeCoordinator() -> Keeper { Keeper(self) }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        c.setURLSchemeHandler(CampFiles(), forURLScheme: CampFiles.scheme)
        c.userContentController.add(Ear(context.coordinator), name: "camp")
        let v = WKWebView(frame: .zero, configuration: c)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.scrollView.backgroundColor = .clear
        v.scrollView.isScrollEnabled = false
        v.scrollView.contentInsetAdjustmentBehavior = .never
        v.isUserInteractionEnabled = false
        v.navigationDelegate = context.coordinator
        context.coordinator.open(v, name)
        return v
    }

    func updateUIView(_ v: WKWebView, context: Context) {
        let k = context.coordinator
        k.page = self
        if k.name != name { k.open(v, name) } else { k.rest(v) }
    }

    static func dismantleUIView(_ v: WKWebView, coordinator: Keeper) {
        v.evaluateJavaScript("window.camp&&camp.stop()")
        v.configuration.userContentController.removeAllScriptMessageHandlers()
        v.navigationDelegate = nil
        v.stopLoading()
        v.loadHTMLString("", baseURL: nil)
    }

    @MainActor final class Keeper: NSObject, WKNavigationDelegate {
        var page: CampPage
        private(set) var name = ""
        private var fell = 0
        init(_ p: CampPage) { page = p }

        func open(_ v: WKWebView, _ n: String) {
            name = n
            if page.ready { DispatchQueue.main.async { self.page.ready = false } }
            v.load(URLRequest(url: CampFiles.home(n)))
        }
        func rest(_ v: WKWebView) { v.evaluateJavaScript("window.camp&&camp.still(\(page.still))") }
        func heard(_ v: WKWebView?) {
            page.ready = true
            if let v { rest(v) }
        }

        func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
            a.request.url?.scheme == CampFiles.scheme || a.request.url?.absoluteString == "about:blank" ? .allow : .cancel
        }
        /// The system took it away: the painting stays, and it is tried once more.
        func webViewWebContentProcessDidTerminate(_ v: WKWebView) {
            page.ready = false
            fell += 1
            if fell < 2 { open(v, name) }
        }
    }

    /// The page holds its listener fast; this one lets the view go.
    private final class Ear: NSObject, WKScriptMessageHandler {
        weak var keeper: Keeper?
        init(_ k: Keeper) { keeper = k }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { keeper?.heard(m.webView) }
    }
}

/// Hands the page its files: from the app itself, never from the network.
final class CampFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "spcamp"
    static func home(_ name: String) -> URL { URL(string: "\(scheme)://app/page-\(name).html")! }
    private var running = Set<ObjectIdentifier>()

    /// What moves where in each camp.
    static let life: [String: Any] = {
        guard let u = file("/camps.json"), let d = try? Data(contentsOf: u), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }
        return o
    }()
    static func indoors(_ name: String) -> Bool { ((life[name] as? [String: Any])?["indoors"] as? NSNumber)?.boolValue ?? false }

    static func page(_ name: String) -> String {
        let l = (life[name] as? [String: Any]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return """
        <!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>html,body{margin:0;height:100%;overflow:hidden;background:transparent}canvas{position:fixed;left:0;top:0;width:100%;height:100%}</style></head>
        <body><canvas id="a"></canvas><canvas id="b"></canvas><script src="camp.js"></script><script>
        const load=n=>new Promise(d=>{const i=new Image();i.onload=()=>d(i);i.onerror=()=>d(null);i.src=n});
        Promise.all([load("\(name)-camp.webp"),load("\(name)-life.webp")]).then(([picture,map])=>{if(!picture)return;window.camp=SlideCamp.start(a,b,{picture,map,life:\(l),air:null});if(camp.ready)requestAnimationFrame(()=>requestAnimationFrame(()=>webkit.messageHandlers.camp.postMessage(1)))});
        </script></body></html>
        """
    }

    /// Only what lies in the folder of the roads.
    static func file(_ path: String) -> URL? {
        let p = path.split(separator: "/").map(String.init)
        guard p.count == 1, let n = p.first, !n.hasPrefix("."), ["js", "json", "webp"].contains((n as NSString).pathExtension) else { return nil }
        let u = Bundle.main.bundleURL.appendingPathComponent("Roads").appendingPathComponent(n)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    static func type(_ ext: String) -> String { ext == "js" ? "text/javascript" : ext == "json" ? "application/json" : ext == "webp" ? "image/webp" : "text/html; charset=utf-8" }

    func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
        let id = ObjectIdentifier(task), url = task.request.url!, path = url.path(percentEncoded: false)
        running.insert(id)
        if path.hasPrefix("/page-"), path.hasSuffix(".html") {
            let name = String(path.dropFirst(6).dropLast(5))
            answer(task, id, url, Self.life[name] == nil ? nil : Data(Self.page(name).utf8), Self.type("html"))
            return
        }
        let file = Self.file(path)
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
}

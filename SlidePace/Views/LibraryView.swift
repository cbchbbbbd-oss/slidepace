import AVFoundation
import os
import PDFKit
import PhotosUI
import SwiftUI
import WebKit

/// The library: a shelf with a book for every month. The shelf, the books and their pages are drawn by `Resources/Library` (its source is in `library/`);
/// this screen gives it what you studied, plays its sounds, and passes on what you share.
struct LibraryScreen: View {
    /// The book to take from the shelf at once.
    var open: String? = nil
    let onClose: () -> Void
    /// He sits down with a book.
    var onReadBook: (Book) -> Void = { _ in }
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var desk = LibraryDesk()
    @State private var picked: PhotosPickerItem?

    var body: some View {
        ZStack {
            Color(red: 0.043, green: 0.027, blue: 0.02).ignoresSafeArea()
            LibraryPage(desk: desk, store: store, settings: settings, open: open).id(desk.round).ignoresSafeArea()
            if desk.trouble {
                VStack(spacing: 16) {
                    ArtIcon(name: "lantern", size: 84)
                    Text("The library could not be opened").font(.title3.weight(.semibold))
                    Text("Your study time is safe, it is only the picture of the shelf that is missing.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
                    HStack(spacing: 12) {
                        Button("Try again") { desk.reload() }.buttonStyle(.borderedProminent).accessibilityIdentifier("libraryAgain")
                        Button("Close", action: onClose).buttonStyle(.bordered).accessibilityIdentifier("libraryClose")
                    }
                    .controlSize(.large)
                }
                .foregroundStyle(.white)
                .padding(30)
            }
            if LaunchOptions.isUITest {
                VStack { TestProbe(id: "libraryState", value: desk.state); TestProbe(id: "libraryBook", value: desk.place); TestProbe(id: "librarySound", value: desk.sounds.last); TestProbe(id: "libraryShared", value: desk.lastShared); TestProbe(id: "librarySaid", value: desk.lastSaid) }.allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onDisappear { RelaySync.shared.placed = { _ in }; RelaySync.shared.arrived = {} }
        .onAppear {
            // what is moved or added on the laptop is seen here at once
            RelaySync.shared.placed = { [weak desk] in desk?.placed($0) }
            RelaySync.shared.arrived = { [weak desk] in desk?.arrived() }
            desk.store = store; desk.settings = settings; desk.onClose = onClose; desk.onReadBook = onReadBook; desk.onRead = { LibraryBell.read($0, chapter: $1, settings: settings) } }
        .photosPicker(isPresented: Binding(get: { desk.cover != nil && picked == nil && desk.choosing }, set: { if !$0 { desk.choosing = false } }), selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item, let book = desk.cover else { return }
            Task {
                if let d = try? await item.loadTransferable(type: Data.self), let i = UIImage(data: d) { desk.putCover(i, on: book) }
                picked = nil
                desk.cover = nil
            }
        }
        .confirmationDialog(Text("The cover"), isPresented: Binding(get: { desk.asking }, set: { desk.asking = $0 }), titleVisibility: .visible) {
            Button("Choose a picture") { desk.choosing = true }.accessibilityIdentifier("coverChoose")
            if desk.hasOwnCover { Button("Back to the first one", role: .destructive) { desk.putCover(nil, on: desk.cover); desk.cover = nil }.accessibilityIdentifier("coverReset") }
            Button("Cancel", role: .cancel) { desk.cover = nil }
        } message: { Text("An upright picture suits a book best.") }
        .sheet(item: $desk.parcel) { p in ShareParcel(files: p.files).presentationDetents([.medium, .large]) }
    }
}

/// What the pages and the app say to each other.
@MainActor
final class LibraryDesk: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    /// "shelf", "closed 2026-12", "open 2026-12 5"
    @Published private(set) var state = "loading"
    @Published var trouble = false
    @Published var parcel: Parcel?
    @Published private(set) var lastShared = ""
    /// Where the newest book stands on the screen, for the tests ("0.33 0.52").
    @Published private(set) var place = ""
    /// The month whose cover is to be changed.
    @Published var cover: MonthBook?
    @Published var asking = false
    @Published var choosing = false
    let sounds = BookSounds()
    var onClose: () -> Void = {}
    var onRead: (String, Int) -> Void = { _, _ in }
    var onReadBook: (Book) -> Void = { _ in }
    weak var store: Store?
    weak var settings: AppSettings?
    /// The last thing about his books that was said, for the tests.
    @Published private(set) var lastSaid = ""
    weak var page: WKWebView?
    nonisolated static let touches = Logger(subsystem: "io.github.mohammedalsaifm4.slidepace", category: "touch")
    private var printing: (name: String, pdf: PDFDocument)?
    private var starts = 0
    /// A new number is a new page, drawn by a new process.
    @Published private(set) var round = 0
    private var againByItself = false
    /// How it is entered this time. It stays so when the page has to be made a second time.
    var gate: String?

    struct Parcel: Identifiable { let id = UUID(); var files: [URL] }

    var hasOwnCover: Bool { cover.map { FileManager.default.fileExists(atPath: LibraryData.coversFolder.appendingPathComponent("\($0.id).jpg").path) } ?? false }

    func reload() { trouble = false; state = "loading"; round += 1 }

    /// If the shelf has not appeared after a while the page is made anew, once. If that doesn't help either, it says so instead of staying dark.
    func watch() {
        starts += 1
        let mine = starts, slow = LaunchOptions.isUITest
        DispatchQueue.main.asyncAfter(deadline: .now() + (slow ? 100 : 12)) { [weak self] in
            guard let self, self.starts == mine, self.state == "loading", !self.trouble, !self.againByItself else { return }
            self.againByItself = true
            print("library: nothing came, the page is made anew")
            self.round += 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (slow ? 240 : 30)) { [weak self] in if let self, self.starts == mine, self.state == "loading" { self.trouble = true } }
    }

    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let m = message.body as? [String: Any], let t = m["t"] as? String else { return }
        let key = m["key"] as? String ?? ""
        switch t {
        case "ready": trouble = false; state = "ready"; againByItself = false; gate = "none"
        case "state":
            state = [m["state"] as? String ?? "", key].filter { !$0.isEmpty }.joined(separator: " ")
            if let p = m["at"] as? [Double], p.count == 2 { place = String(format: "%.4f %.4f", p[0], p[1]) }
        case "page":
            state = "open \(key) \(m["spread"] as? Int ?? 0)"
            onRead(key, m["chapter"] as? Int ?? 0)
        case "sound": sounds.play(m["n"] as? String ?? "", volume: Float(m["v"] as? Double ?? 0.9))
        case "later": state = "later \(key)"
        case "close": onClose()
        case "cover": cover = MonthBook(id: key); asking = cover != nil
        case "share": share(name: m["name"] as? String ?? "", files: m["files"] as? [String] ?? [])
        case "pdf": pdf(m)
        case "read":
            guard let id = UUID(uuidString: m["id"] as? String ?? ""), let b = store?.book(id) else { return }
            lastSaid = "read \(b.title)"
            onReadBook(b)
        case "book": if let b = keepBook(m) { lastSaid = "book \(b.title)" }
        case "places": if let settings, let l = m["places"] as? [String: Any] { settings.place(l); lastSaid = "places \(l.count)" }
        case "bookAway":
            guard let id = UUID(uuidString: m["id"] as? String ?? "") else { return }
            store?.takeOff(id)
            lastSaid = "away"
            sendBooks()
        case "copy":
            UIPasteboard.general.string = String((m["text"] as? String ?? "").prefix(4000))
            lastSaid = "copied"
        case "paste": paste()
        case "echo": Self.touches.notice("pressed for him: \(m["id"] as? String ?? "", privacy: .public)")
        case "touched": Self.touches.notice("page: \(m["w"] as? String ?? "", privacy: .public)")
        case "error":
            print("library:", m["text"] as? String ?? "")
            if LaunchOptions.isUITest { lastSaid = "error \(m["text"] as? String ?? "")" }
            if state == "loading" { trouble = true }
        default: break
        }
    }

    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.request.url?.scheme == LibraryFiles.scheme ? .allow : .cancel }
    func webView(_ v: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { trouble = true }
    /// The system took the pages' memory away: they are drawn again.
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { state = "loading"; v.reload(); watch() }

    // MARK: Giving pages away

    private static func picture(_ s: String) -> Data? { s.firstIndex(of: ",").flatMap { Data(base64Encoded: String(s[s.index(after: $0)...])) } }
    private func file(_ name: String, _ ext: String, _ data: Data) -> URL? {
        let clean = name.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -")).inverted).joined().trimmed
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Library", isDirectory: true), u = folder.appendingPathComponent("\(clean.isEmpty ? "Book" : clean).\(ext)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (try? data.write(to: u, options: .atomic)) == nil ? nil : u
    }
    private func share(name: String, files: [String]) {
        let l = files.prefix(4).enumerated().compactMap { i, s in Self.picture(s).flatMap { file(i == 0 ? name : "\(name) \(i + 1)", "jpg", $0) } }
        guard !l.isEmpty else { return }
        lastShared = l[0].lastPathComponent
        parcel = Parcel(files: l)
    }
    private func pdf(_ m: [String: Any]) {
        switch m["part"] as? String {
        case "begin":
            printing = (m["name"] as? String ?? "Book", PDFDocument())
            if let c = m["cover"] as? String { add(c) }
        case "page": if let j = m["jpg"] as? String { add(j) }
        case "end":
            guard let p = printing, p.pdf.pageCount > 0, let d = p.pdf.dataRepresentation(), let u = file(p.name, "pdf", d) else { printing = nil; return }
            printing = nil
            lastShared = "\(u.lastPathComponent) \(p.pdf.pageCount)"
            parcel = Parcel(files: [u])
        default: break
        }
    }
    private func add(_ jpg: String) { if let p = printing, let d = Self.picture(jpg), let i = UIImage(data: d), let page = PDFPage(image: i) { p.pdf.insert(page, at: p.pdf.pageCount) } }

    // MARK: Books he reads

    /// The card of a book, as it was filled in, with new pictures if there are any.
    @discardableResult
    func keepBook(_ m: [String: Any]) -> Book? {
        guard let store, let d = m["book"] as? [String: Any], let id = UUID(uuidString: d["id"] as? String ?? "") else { return nil }
        let title = String((d["title"] as? String ?? "").trimmed.prefix(200))
        guard !title.isEmpty else { return nil }
        let day = { (k: String) -> Date? in (d[k] as? Double).flatMap { $0 > 0 ? Date(timeIntervalSince1970: ($0 / 1000).rounded()) : nil } }
        var b = store.book(id) ?? Book(id: id, title: title, added: day("added") ?? Date())
        b.title = title
        b.author = String((d["author"] as? String ?? "").trimmed.prefix(200))
        b.pages = (d["pages"] as? Int).flatMap { $0 > 0 ? min(20_000, $0) : nil }
        b.cloth = (d["cloth"] as? String).flatMap { Color(hex: $0) == nil ? nil : $0 }
        b.emblem = d["emblem"] as? String
        b.ratio = (d["ratio"] as? Double).flatMap { $0 > 0.2 && $0 < 3 ? $0 : nil }
        b.done = day("done")
        b.rating = min(5, max(0, d["rating"] as? Int ?? 0))
        b.words = String((d["words"] as? String ?? "").trimmed.prefix(600))
        if m["bare"] as? Bool == true { b.front = nil; b.spine = nil; b.back = nil } else {
            if let p = (m["front"] as? String).flatMap(Self.picture), UIImage(data: p) != nil, BookPictures.write(p, id, .front) { b.front = (store.book(id)?.front ?? 0) + 1 }
            if m["spineless"] as? Bool == true { b.spine = nil } else if let p = (m["spine"] as? String).flatMap(Self.picture), UIImage(data: p) != nil, BookPictures.write(p, id, .spine) { b.spine = (store.book(id)?.spine ?? 0) + 1 }
            if m["backless"] as? Bool ?? true { b.back = nil } else if let p = (m["back"] as? String).flatMap(Self.picture), UIImage(data: p) != nil, BookPictures.write(p, id, .back) { b.back = (store.book(id)?.back ?? 0) + 1 }
        }
        b.gone = nil
        b.changed = Date()
        BookPictures.keep(b)
        store.save(b)
        sendBooks()
        return b
    }
    private func sendBooks() {
        guard let store, !LaunchOptions.isUnitTest else { return }
        Task { await RelaySync.shared.sendBooks(store: store) }
    }

    /// The picture on the clipboard, for the card of a book.
    private func paste() {
        let i = LaunchOptions.isUITest ? Self.sample() : UIPasteboard.general.image
        let answer = i.flatMap { $0.jpegData(compressionQuality: 0.95) }.map { "'data:image/jpeg;base64,\($0.base64EncodedString())'" } ?? "null"
        page?.evaluateJavaScript("SPLibrary.pasted(\(answer))") { _, _ in }
    }
    /// A front and a spine on white, as they come from ChatGPT; only for the tests.
    private static func sample() -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1536, height: 1024), format: f).image { c in
            UIColor.white.setFill(); c.fill(CGRect(x: 0, y: 0, width: 1536, height: 1024))
            // back, spine and front beside each other, as ChatGPT paints them
            let gold = UIColor(red: 0.90, green: 0.70, blue: 0.30, alpha: 1), back = CGRect(x: 60, y: 47, width: 620, height: 930), spine = CGRect(x: 712, y: 47, width: 112, height: 930), front = CGRect(x: 856, y: 47, width: 620, height: 930)
            for r in [back, spine, front] {
                UIColor(red: 0.10, green: 0.24, blue: 0.36, alpha: 1).setFill(); c.fill(r)
                gold.setStroke(); c.cgContext.setLineWidth(6); c.cgContext.stroke(r.insetBy(dx: 16, dy: 16))
            }
            gold.setFill(); c.cgContext.fillEllipse(in: CGRect(x: front.midX - 150, y: 260, width: 300, height: 300))
            for i in 0..<7 { c.fill(CGRect(x: back.minX + 90, y: 240 + CGFloat(i) * 54, width: i == 6 ? 250 : 440, height: 14)) }
        }
    }

    // MARK: What comes from the laptop while the library lies open

    private var moved: [String: ShelfPlace] = [:]
    /// Things that were put somewhere else there. All that come at once go to the pages in one word.
    func placed(_ l: [String: ShelfPlace]) {
        if moved.isEmpty { DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let all = self.moved.mapValues(\.json)
            self.moved = [:]
            guard let d = try? JSONSerialization.data(withJSONObject: all) else { return }
            self.page?.evaluateJavaScript("SPLibrary.places(\(String(decoding: d, as: UTF8.self)))") { _, _ in }
            self.lastSaid = "moved \(all.count)"
        } }
        moved.merge(l) { $1 }
    }
    /// New books, new pictures, new prizes: the pages read their data once more, without closing.
    func arrived() { page?.evaluateJavaScript("SPLibrary.again()") { _, _ in } }

    // MARK: Covers

    func putCover(_ image: UIImage?, on book: MonthBook?) {
        guard let book else { return }
        try? LibraryData.setCover(image, for: book)
        guard let path = LibraryData.pictures()[book.id], let j = try? JSONSerialization.data(withJSONObject: [book.id, path]), let s = String(data: j, encoding: .utf8) else { return }
        page?.evaluateJavaScript("SPLibrary.cover(...\(s))") { _, _ in }
    }
}

/// The recordings of paper and leather.
@MainActor
final class BookSounds {
    private var players: [String: AVAudioPlayer] = [:]
    private(set) var last = ""
    func play(_ name: String, volume: Float) {
        guard name.allSatisfy({ $0.isLetter || $0.isNumber }), !name.isEmpty else { return }
        last = name
        // your music goes on, and the silent switch is respected
        let s = AVAudioSession.sharedInstance()
        if s.category != .ambient && s.category != .playback { try? s.setCategory(.ambient, options: [.mixWithOthers]) }
        if players[name] == nil, let u = Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Library/sounds") { players[name] = try? AVAudioPlayer(contentsOf: u) }
        guard let p = players[name] else { return }
        p.volume = volume
        p.currentTime = 0
        p.play()
    }
}

/// Hands the pages their files: from the app itself, never from the network.
final class LibraryFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "splibrary"
    static let home = URL(string: "splibrary://app/index.html")!
    /// The study data, written when the pages ask for it.
    let data: @MainActor () -> Data
    private var running = Set<ObjectIdentifier>()
    init(data: @escaping @MainActor () -> Data) { self.data = data }

    func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
        let id = ObjectIdentifier(task), url = task.request.url!, path = url.path(percentEncoded: false)
        running.insert(id)
        if path == "/data.json" { answer(task, id, url, MainActor.assumeIsolated { data() }, "application/json"); return }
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

    /// Only the folders the pages know, and nothing outside them.
    static func file(_ path: String) -> URL? {
        let p = path.split(separator: "/").map(String.init), root = Bundle.main.bundleURL
        guard let first = p.first, let name = p.last, !p.contains(".."), !p.contains(where: { $0.hasPrefix(".") }) else { return nil }
        let there = { (u: URL?) -> URL? in u.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil } }
        let library = root.appendingPathComponent("Library")
        switch first {
        case "art" where p.count == 3 && ["painted", "pixel"].contains(p[1]):
            let base = (name as NSString).deletingPathExtension
            return [p[1], p[1] == "pixel" ? "painted" : "pixel"].lazy.flatMap { s in ["webp", "png"].map { ArtFiles.folder?.appendingPathComponent("\(s)/\(base).\($0)") } }.compactMap { there($0) }.first
        case "worlds" where p.count == 2: return there(WorldLibrary.folder?.appendingPathComponent(name))
        case "fonts" where p.count == 2: return there(library.appendingPathComponent("fonts/\(name)")) ?? there(root.appendingPathComponent(name)) ?? there(root.appendingPathComponent("Fonts/\(name)"))
        case "covers" where p.count == 2: return there(LibraryData.coversFolderURL.appendingPathComponent(name)) ?? there(library.appendingPathComponent("covers/\(name)"))
        case "books" where p.count == 2: return there(BookPictures.folder.appendingPathComponent(name))
        case "hall" where p.count == 2: return there(library.appendingPathComponent("hall/\(name)"))
        case "sounds" where p.count == 2: return there(library.appendingPathComponent("sounds/\(name)"))
        default: return p.count == 1 ? there(library.appendingPathComponent(name)) : nil
        }
    }
    static func type(_ ext: String) -> String {
        ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "json": "application/json", "jpg": "image/jpeg", "png": "image/png", "webp": "image/webp", "ttf": "font/ttf", "m4a": "audio/mp4"][ext.lowercased()] ?? "application/octet-stream"
    }
}

private struct LibraryPage: UIViewRepresentable {
    let desk: LibraryDesk
    let store: Store
    let settings: AppSettings
    let open: String?

    /// Every tap of the finger is told to the pages a second time: they press the button themselves if WebKit did not.
    @MainActor final class Finger: NSObject, UIGestureRecognizerDelegate {
        @objc func tapped(_ g: UITapGestureRecognizer) {
            guard let v = g.view as? WKWebView else { return }
            let p = g.location(in: v)
            if LaunchOptions.isUITest { LibraryDesk.touches.notice("finger: \(Int(p.x)) \(Int(p.y))") }
            v.evaluateJavaScript("window.SPLibrary && SPLibrary.tapped && SPLibrary.tapped(\(Int(p.x)), \(Int(p.y)))") { _, _ in }
        }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
    func makeCoordinator() -> Finger { Finger() }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        // the doors open once; if the system had to take the pages away, they come back without them
        if desk.gate == nil { desk.gate = open == nil || open == LibraryBell.addBook ? LibraryGate.next() : LaunchOptions.isUITest ? "none" : "ajar" }
        var gate = desk.gate
        c.setURLSchemeHandler(LibraryFiles { [store, settings, open] in defer { gate = "none" }; return LibraryData.json(store: store, settings: settings, open: open, gate: gate) }, forURLScheme: LibraryFiles.scheme)
        c.userContentController.add(desk, name: "library")
        c.websiteDataStore = .default()
        c.allowsInlineMediaPlayback = true
        c.suppressesIncrementalRendering = true
        if LaunchOptions.isUITest {
            c.userContentController.addUserScript(WKUserScript(source: "for (const n of ['pointerdown', 'pointerup', 'pointercancel', 'mousemove', 'click']) addEventListener(n, e => webkit.messageHandlers.library.postMessage({ t: 'touched', w: n + ' ' + (e.target.id || e.target.localName || 'page') + ' ' + Math.round(performance.now() - e.timeStamp) + ' ms' }), { capture: true, passive: true })", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        let v = WKWebView(frame: .zero, configuration: c)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.scrollView.isScrollEnabled = false
        v.scrollView.bounces = false
        v.scrollView.contentInsetAdjustmentBehavior = .never
        v.scrollView.pinchGestureRecognizer?.isEnabled = false
        v.allowsLinkPreview = false
        v.navigationDelegate = desk
        #if DEBUG
        v.isInspectable = true
        #endif
        v.accessibilityIdentifier = "libraryPage"
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Finger.tapped))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesEnded = false
        tap.delegate = context.coordinator
        v.addGestureRecognizer(tap)
        desk.page = v
        v.load(URLRequest(url: LibraryFiles.home))
        desk.watch()
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {}
    static func dismantleUIView(_ v: WKWebView, coordinator: Finger) {
        v.stopLoading()
        v.configuration.userContentController.removeScriptMessageHandler(forName: "library")
        v.loadHTMLString("", baseURL: nil)
    }
}

private struct ShareParcel: UIViewControllerRepresentable {
    let files: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: files, applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}

// MARK: On the home screen

/// A closed book, small, with the cover that the library prints for it.
struct MiniBook: View {
    let book: MonthBook
    var width: CGFloat = 92
    @State private var cover: UIImage?

    var body: some View {
        let h = width * 1212 / 900, cloth = Color(hex: book.entry?.cloth ?? "#1b2a50") ?? .indigo
        ZStack {
            cloth
            if let cover { Image(uiImage: cover).resizable().frame(width: width, height: h).transition(.opacity) }
        }
        .frame(width: width, height: h)
        // its back, and the fold where the cover opens
        .overlay(alignment: Lang.isArabic ? .trailing : .leading) {
            HStack(spacing: 0) {
                cloth.brightness(-0.05).frame(width: width * 0.034)
                LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: .leading, endPoint: .trailing).frame(width: width * 0.030)
            }
            .environment(\.layoutDirection, .leftToRight)
            .scaleEffect(x: Lang.isArabic ? -1 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 2.5))
        .shadow(color: .black.opacity(0.45), radius: 7, x: 3, y: 6)
        .task(id: book.id) {
            let c = await Self.printed(book, width: width)
            withAnimation(.easeOut(duration: 0.2)) { cover = c }
        }
        .accessibilityHidden(true)
    }

    private static func printed(_ b: MonthBook, width: CGFloat) async -> UIImage? {
        let url = LibraryData.cover(b) ?? LibraryData.world(for: b).flatMap(LibraryData.worldFile), words = MiniCover.Words(b), most = max(420, width * 1.5 * 3)
        return await Task.detached(priority: .utility) {
            let s = url.flatMap { CGImageSourceCreateWithURL($0 as CFURL, nil) }
            let c = s.flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: most, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) }
            return MiniCover.draw(words, picture: c, width: width)
        }.value
    }
}

/// The way into the library: the book of this month, and what has been written in it. Below it, the book you are reading.
struct LibraryCard: View {
    var onRead: (Book) -> Void = { _ in }
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        let now = Date(), book = MonthBook(containing: now)
        if book.volume >= 1 {
            let n = book.chapter(at: now) ?? 1, t = LibraryBell.tale(store: store, book.interval, now: now)
            Card {
                VStack(spacing: 18) {
                Button { LibraryBell.shared.open = "" } label: {
                    HStack(spacing: 20) {
                        MiniBook(book: book, width: 84)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Library").font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                            Text(verbatim: book.name).font(theme.titleFont(24)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                            Text(verbatim: Lang.line([Lang.f("%@ is being written", MonthBook.chapterName(n))] + (t.seconds >= 60 ? [Fmt.duration(t.seconds)] : []))).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityIdentifier("homeLibrary")
                Rectangle().fill(Color.primary.opacity(0.10)).frame(height: 1)
                ReadingRow(onRead: onRead)
                }
            }
        }
    }
}

/// A chapter or a book has just been finished.
struct FreshBookBanner: View {
    let book: MonthBook
    let chapter: Int?
    let line: String
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        Button { LibraryBell.shared.open = book.id } label: {
            HStack(spacing: 20) {
                MiniBook(book: book, width: 70).rotationEffect(.degrees(-4)).padding(.leading, 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: { let t = chapter.map { Lang.f("%@ is written", MonthBook.chapterName($0)) } ?? Lang.f("“%@” is finished", book.name), n = settings.ownerName.trimmed; return n.isEmpty ? t : Lang.f("%@, %@", n, chapter == nil ? t : Lang.lowered(t)) }())
                        .font(theme.titleFont(24)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                    Text(verbatim: line).font(.system(size: 16)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Text("Open it").font(.headline).padding(.horizontal, 22).frame(height: 46).background(Capsule().fill(theme.accent)).foregroundStyle(theme.onAccent)
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
            .background(CardBackground())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityIdentifier("freshBook")
    }
}

/// The covers of all months, also of those that are still to come.
struct CoversScreen: View {
    @Environment(\.theme) private var theme
    @State private var chosen: MonthBook?
    @State private var picking = false
    @State private var item: PhotosPickerItem?
    @State private var stamp = 0

    private var books: [MonthBook] { let have = MonthBook.all(); var l = have, b = have.last?.next ?? .first; while l.count < max(13, have.count + 1) { l.append(b); b = b.next }; return l }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 168), spacing: 26)], spacing: 30) {
                ForEach(books) { b in
                    Menu {
                        Button { chosen = b; picking = true } label: { Label("Choose a picture", systemImage: "photo") }
                        if FileManager.default.fileExists(atPath: LibraryData.coversFolder.appendingPathComponent("\(b.id).jpg").path) {
                            Button(role: .destructive) { try? LibraryData.setCover(nil, for: b); stamp += 1 } label: { Label("Back to the first one", systemImage: "arrow.uturn.backward") }
                        }
                    } label: {
                        VStack(spacing: 12) {
                            MiniBook(book: b, width: 146).id("\(b.id)\(stamp)")
                            Text(verbatim: b.title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(b.name), \(b.title)"))
                    .accessibilityIdentifier("cover-\(b.id)")
                }
            }
            .padding(28)
        }
        .background(theme.bg.ignoresSafeArea())
        .navigationTitle(Text("Covers"))
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $picking, selection: $item, matching: .images)
        .onChange(of: item) { _, i in
            guard let i, let b = chosen else { return }
            Task {
                if let d = try? await i.loadTransferable(type: Data.self), let p = UIImage(data: d) { try? LibraryData.setCover(p, for: b); stamp += 1 }
                item = nil
            }
        }
    }
}

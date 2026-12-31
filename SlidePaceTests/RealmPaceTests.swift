import WebKit
import XCTest
@testable import SlidePace

/// How smoothly the kingdom runs in the engine of the iPad, and whether the picture ever goes dark while he zooms: measured in the page itself.
/// `old-*.json` are the pages of version 5.3, for comparing; without them only the present ones are looked at.
@MainActor
final class RealmPaceTests: XCTestCase {
    private final class Files: NSObject, WKURLSchemeHandler {
        var swap: [String: Data] = [:]
        func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
            let url = task.request.url!, p = url.path(percentEncoded: false), n = String(p.dropFirst())
            let d = swap[n] ?? RealmFiles.file(p).flatMap { try? Data(contentsOf: $0) }
            let head = ["Content-Type": RealmFiles.type((n as NSString).pathExtension), "Content-Length": "\(d?.count ?? 0)", "Access-Control-Allow-Origin": "*"]
            task.didReceive(HTTPURLResponse(url: url, statusCode: d == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: head)!)
            if let d { task.didReceive(d) }
            task.didFinish()
        }
        func webView(_ v: WKWebView, stop task: WKURLSchemeTask) {}
    }

    private func bundled(_ n: String) -> Data? {
        let b = Bundle(for: Self.self)
        return (b.url(forResource: n, withExtension: "json") ?? b.url(forResource: n, withExtension: "json", subdirectory: "Fixtures")).flatMap { try? Data(contentsOf: $0) }
    }

    /// Opens the made-up town and lets the camera rest, go out, come back and move sideways.
    private func measure(_ name: String, swap: [String: Data], story file: String = "pace", script: String? = nil, shots: [String] = []) async throws -> [String: Any] {
        let files = Files(); files.swap = swap
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(files, forURLScheme: "sprealm")
        c.websiteDataStore = .nonPersistent()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene), w = UIWindow(windowScene: scene)
        let v = WKWebView(frame: w.bounds, configuration: c)
        let host = UIViewController(); host.view = v
        w.rootViewController = host; w.windowLevel = .alert + 1; w.makeKeyAndVisible()
        defer { v.stopLoading(); w.isHidden = true }
        v.load(URLRequest(url: RealmFiles.home))
        let story = String(decoding: try XCTUnwrap(bundled(file)), as: UTF8.self)
        for _ in 0..<200 { if (try? await v.evaluateJavaScript("!!window.SPRealm")) as? Bool == true { break }; try await Task.sleep(for: .milliseconds(200)) }
        let out = try await v.callAsyncJavaScript(script ?? Self.script, arguments: ["story": story], contentWorld: .page)
        try await keep(v, "pace-\(name)")
        for (i, step) in shots.enumerated() {
            let said = try await v.callAsyncJavaScript(step, arguments: [:], contentWorld: .page)
            print("STEP \(name) \(i): \(said ?? "-")")
            try await keep(v, "\(name)-\(i)")
        }
        return try XCTUnwrap(out as? [String: Any])
    }

    private func keep(_ v: WKWebView, _ name: String) async throws {
        let a = XCTAttachment(image: try await v.takeSnapshot(configuration: nil)); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    /// The other side of the sea: his fleet lies before Samar, the capital is besieged, and he goes there and home again.
    func testOverTheSea() async throws {
        let open = """
        const o = JSON.parse(story), wait = ms => new Promise(r => setTimeout(r, ms)); o.days.at(-1).s = Math.max(o.days.at(-1).s, 11e3);
        SPRealm.start({ days: o.days, events: o.events, lang: 'en', now: o.now + 60e3, hour: 10.5 });
        const end = Date.now() + 120000; while (!(SPRealm.now && SPRealm.now.alive)) { if (Date.now() > end) return { trouble: 'it did not open' }; await wait(100); }
        await wait(2500); const R = SPRealm.now; R.ui.queue = []; R.ui.shut(true); R.ui.seaBook(); await wait(1500); return { ships: R.S.sea.ships.size };
        """
        func to(_ k: String, _ more: String) -> String { "const R = SPRealm.now, a = performance.now(); R.ui.shut(true); await R.cross(\(k)); const t = Math.round(performance.now() - a); \(more) await new Promise(r => setTimeout(r, 2500)); return JSON.stringify({ isle: R.isle ?? 'home', ms: t, alive: R.alive, ships: R.world.fleet.ships.length })" }
        let r = try await measure("sea", swap: [:], story: "sea", script: open, shots: [
            to("'samar'", ""),
            to("'samar'", "R.front(R.S.trips.find(q => q.siege).id);"),
            to("'samar'", "R.ui.siegePage(R.S.trips.find(q => q.siege).id);"),
            to("null", "R.map();"),
            to("null", "R.ui.book('decrees'); R.ui.p_decrees(); if (document.querySelectorAll('.lw').length !== 9) throw new Error('nine decrees');"),
            to("'ash'", "R.world.view.jump(620, -1050, 420, 0.4);"),
        ])
        XCTAssertNil(r["trouble"]); XCTAssertEqual(r["ships"] as? Int, 6)
    }

    /// Which part of a picture costs how much, near and far: only told, nothing is demanded.
    func testWhatAPictureCosts() async throws {
        let r = try await measure("parts", swap: [:], script: """
        const o = JSON.parse(story), wait = ms => new Promise(r => setTimeout(r, ms)); SPRealm.start({ days: o.days, events: o.events, lang: 'en', now: o.now, hour: 10.5 });
        const end = Date.now() + 120000; while (!(SPRealm.now && SPRealm.now.alive)) { if (Date.now() > end) return { trouble: 'it did not open' }; await wait(100); }
        await wait(3000); const R = SPRealm.now, w = R.world, g = w.gl, px = new Uint8Array(4), out = {}; R.ui.queue = []; R.ui.shut(true); R.alive = false; cancelAnimationFrame(R.raf); w.pace.hold(0.6); let n = 0;
        const one = () => { w.step(0.016, 10.5); w.draw(); g.bindFramebuffer(g.FRAMEBUFFER, null); g.readPixels(3, 3, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); }, mid = a => a.sort((x, y) => x - y)[a.length >> 1];
        const time = async (k = 16) => { for (let i = 0; i < 4; i++) one(); const l = []; for (let i = 0; i < k; i++) { const a = performance.now(); one(); l.push(performance.now() - a); if (++n % 8 === 0) await wait(1); } return +mid(l).toFixed(1); };
        const kids = w.scene.children, off = (l, f) => async () => { l = l.filter(Boolean); l.forEach(c => Object.defineProperty(c, 'visible', { get: () => false, set() {}, configurable: true })); const t = await time(); l.forEach(c => Object.defineProperty(c, 'visible', { value: true, writable: true, configurable: true, enumerable: true })); return t; }, L = w.lens, show = L.show, sh = w.shadows;
        const V = { all: () => time(), ground: off([kids[0]]), water: off([kids[1]]), grass: off([kids[2]]), town: off([kids[3]]), crops: off([kids[4]]), woods: off([w.woods.group]), plants: off([w.flora.group]), rest: off(kids.slice(6).filter(c => c !== w.woods.group && c !== w.flora.group)),
          noShadows: async () => { w.shadows = () => {}; const t = await time(); delete w.shadows; return t; }, noLens: async () => { L.show = (s, c) => { w.r.setRenderTarget(null); w.r.render(s, c); }; const t = await time(); delete L.show; return t; },
          noSoft: async () => { const { width: a, height: b } = L.rt; L.size(a, b, 0); const t = await time(); L.size(a, b, 4); return t; }, sheet100: async () => { w.pace.hold(1); const t = await time(); w.pace.hold(0.6); return t; }, again: () => time() };
        for (const far of [45, 110, 420, 1200]) { w.view.jump(0, 0, far, 0.3); const r = out['at' + far] = {}; for (const [k, f] of Object.entries(V)) r[k] = await f(); } return out;
        """)
        print("PARTS \(String(decoding: try JSONSerialization.data(withJSONObject: r, options: .sortedKeys), as: UTF8.self))")
        XCTAssertNil(r["trouble"])
    }

    func testHowSmoothItRuns() async throws {
        var said: [String] = []
        if let js = bundled("old-realm-js"), let css = bundled("old-realm-css"), let brain = bundled("old-brain-js") {
            let r = try await measure("old", swap: ["realm.js": js, "realm.css": css, "brain.js": brain])
            said.append("PACE old \(String(decoding: try JSONSerialization.data(withJSONObject: r, options: .sortedKeys), as: UTF8.self))")
        }
        var r = try await measure("new", swap: [:])
        // the system ended its own drawing process (a slow Mac at the first opening): the app makes the page anew then, and so does this
        for i in 1...2 where r["lost"] as? Bool == true { said.append("PACE lost \(i)"); r = try await measure("new-again-\(i)", swap: [:]) }
        said.append("PACE new \(String(decoding: try JSONSerialization.data(withJSONObject: r, options: .sortedKeys), as: UTF8.self))")
        for s in said { print(s) }
        XCTAssertEqual(r["lost"] as? Bool, false, "the drawing was taken away three times")
        XCTAssertEqual(r["blank"] as? Int, 0, "a dark picture while zooming")
        XCTAssertEqual(r["sizes"] as? Int, 0, "the picture was made anew while zooming")
    }

    private static let script = """
    const o = JSON.parse(story), wait = ms => new Promise(r => setTimeout(r, ms));
    SPRealm.start({ days: o.days, events: o.events, lang: 'en', now: o.now, hour: 10.5 });
    const end = Date.now() + 120000; while (!(SPRealm.now && SPRealm.now.alive)) { if (Date.now() > end) return { trouble: 'it did not open' }; await wait(100); }
    await wait(4000); const R = SPRealm.now, w = R.world, g = w.gl, c = g.canvas, px = new Uint8Array(4), out = { blank: 0, pictures: 0, sizes: 0 }; R.ui.queue = []; R.ui.shut(true);
    let was = c.width; const mid = a => a.length ? a.slice().sort((x, y) => x - y)[a.length >> 1] : 0;
    const run = (name, secs, move, sync) => new Promise(done => { const t0 = performance.now(), gaps = [], work = []; let last = 0, plants = [1e9, 0]; const f = now => { const t = (now - t0) / 1000; if (last) gaps.push(now - last); last = now; g.bindFramebuffer(g.FRAMEBUFFER, null); if (sync) { const a = performance.now(); g.readPixels(c.width >> 1, c.height >> 1, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); work.push(performance.now() - a); if (w.fresh_ !== false && px[0] + px[1] + px[2] === 0) out.blank++; out.pictures++; } if (c.width !== was) { out.sizes++; was = c.width; } let n = 0; for (const l of Object.values(w.flora.stock.sets)) for (const s of l) n += s.k; if (w.woods) for (const q of w.woods.squares.values()) if (q.m && q.m.visible) n += q.n; plants = [Math.min(plants[0], n), Math.max(plants[1], n)]; R.touchAt = performance.now(); move(t); if (t < secs) requestAnimationFrame(f); else { gaps.sort((x, y) => x - y); out[name] = { n: gaps.length, mid: +mid(gaps).toFixed(1), p95: +gaps[Math.floor(gaps.length * 0.95)].toFixed(1), worst: +gaps.at(-1).toFixed(1), slow: gaps.filter(x => x > 34).length, wait: work.length ? +mid(work).toFixed(1) : null, plants, scale: +(w.scale ?? w.pace.scale).toFixed(2) }; done(); } }; requestAnimationFrame(f); });
    const go = far => w.view.go(w.view.to.x, w.view.to.z, far);
    await run('rest', 3, () => {}); await run('out', 5, t => go(60 * 25 ** (t / 5))); await run('in', 5, t => go(1500 / 25 ** (t / 5))); await run('pan', 4, t => w.view.go(60 * Math.sin(t * 1.5), 40 * Math.cos(t * 1.5), 90));
    await run('outSeen', 5, t => go(60 * 25 ** (t / 5)), true); await run('inSeen', 5, t => go(1500 / 25 ** (t / 5)), true); out.canvas = [c.width, c.height]; out.lost = !!R.lostNow || g.isContextLost(); w.view.jump(0, 0, 90); await wait(1200); const x = g.getExtension('WEBGL_debug_renderer_info'); out.gpu = x ? g.getParameter(x.UNMASKED_RENDERER_WEBGL) : ''; return out;
    """
}

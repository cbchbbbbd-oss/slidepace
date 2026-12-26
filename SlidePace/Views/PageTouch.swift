import os
import WebKit

/// What becomes of a finger on the library and in the kingdom. While the tests run, every step that reaches a page is written into the system's log;
/// a tap that WebKit lost, and that the page answered by itself (`tap.js`), is always written down.
@MainActor
enum PageTouch {
    private static let log = Logger(subsystem: "io.github.mohammedalsaifm4.slidepace", category: "touch")

    static func follow(_ c: WKUserContentController, handler: String) {
        guard LaunchOptions.isUITest else { return }
        let source = "for (const n of ['pointerdown', 'pointerup', 'pointercancel', 'mousemove', 'click']) addEventListener(n, e => webkit.messageHandlers.\(handler).postMessage({ t: 'touched', w: n + ' ' + (e.target.id || e.target.localName || 'page') + ' ' + Math.round(performance.now() - e.timeStamp) + ' ms' }), { capture: true, passive: true })"
        c.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    static func note(_ m: [String: Any]) {
        let what = m["w"] as? String ?? ""
        if m["t"] as? String == "echo" { log.notice("a lost tap, answered: \(what, privacy: .public)") } else { log.notice("page: \(what, privacy: .public)") }
    }
}

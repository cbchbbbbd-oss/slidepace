import SwiftUI
import MetalKit
import AVFoundation
import UIKit.UIGestureRecognizerSubclass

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
    /// How far the camera wanders, and how much is in the air.
    var power: Double { self == .calm ? 0.35 : self == .normal ? 1 : 1.7 }
    var speed: Double { self == .calm ? 0.6 : self == .normal ? 1 : 1.35 }
    var frames: Int { self == .calm ? 24 : self == .normal ? 30 : 60 }
    /// Pixels drawn for each point. Nobody can tell in a moving picture, and it is most of the work.
    var sharpness: Double { self == .calm ? 1.2 : self == .normal ? 1.5 : 2 }
}

/// The one living world in the app. It draws in a single Metal view that moves to whichever screen shows it.
/// Screens without it show a still picture of the same place. It costs nothing while it rests: after a moment
/// without a touch the movement glides to a halt, and the last frame simply stays on the glass.
@MainActor
final class WorldEngine: NSObject, ObservableObject, MTKViewDelegate {
    static let shared = WorldEngine()

    /// Holds the drawing (or a film of yours) and is handed from screen to screen.
    let stage = UIView(frame: CGRect(x: 0, y: 0, width: 1024, height: 768))
    /// A still of each world, for quieter screens and for the moment before the first frame.
    @Published private(set) var stills: [String: UIImage] = [:]
    /// Read by the automated tests.
    @Published private(set) var state = "loading"

    private var metal: MTKView?
    private var film: FilmView?
    private var renderer: WorldRenderer?
    private var loaded: WorldRenderer.Loaded?
    private var loading: Task<Void, Never>?

    private var hosts: [WeakHost] = []
    private var wanted = Options()
    private var shown = ""
    private var active = true

    // the drawing clock
    private var clock = 9.0
    private var last = 0.0
    private var pace = 0.0
    private var growth = 0.75
    private var fade = 1.0
    private var beat = 99.0, beatGain = 1.0
    private(set) var frameCount = 0

    // resting
    private var touched = ProcessInfo.processInfo.systemUptime
    private var restCheck: Timer?
    private(set) var resting = false
    /// Nobody has touched the study screen for a while: its background turns down the light. The screen itself is the hungriest part of an iPad.
    @Published private(set) var dim = false
    /// Someone is looking, or was a moment ago: small movements are worth it.
    var lively: Bool { ProcessInfo.processInfo.systemUptime - touched < WorldEngine.studyRest }

    struct Options: Equatable {
        var id = "dark"
        var growth = 0.5
        var motion = WorldMotion.normal
        var moving = true
        /// Let the movement stop when nobody touches the screen.
        var rests = true
    }

    private struct WeakHost { weak var view: WorldHost? }

    /// Tests take a still frame, unless they are about the movement itself.
    static var frozen: Bool { (LaunchOptions.isUITest && !LaunchOptions.arguments.contains("-liveWorld")) || LaunchOptions.isUnitTest }
    /// Seconds without a touch until the movement stops: soon while studying, later on the other screens.
    static let studyRest = LaunchOptions.value(after: "-worldRest").flatMap(Double.init) ?? 25
    static let homeRest = LaunchOptions.value(after: "-worldRest").flatMap(Double.init) ?? 90

    override init() {
        super.init()
        stage.backgroundColor = .clear
        stage.clipsToBounds = true
        stage.isUserInteractionEnabled = false
        stage.accessibilityElementsHidden = true
        let n = NotificationCenter.default
        for name in [Notification.Name.NSProcessInfoPowerStateDidChange, UIAccessibility.reduceMotionStatusDidChangeNotification, ProcessInfo.thermalStateDidChangeNotification] {
            n.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        Task { await prepare() }
    }

    private func prepare() async {
        guard let u = WorldLibrary.folder?.appendingPathComponent("world.shader"), let source = try? String(contentsOf: u, encoding: .utf8) else { state = "missing"; return }
        do {
            var made: WorldRenderer?
            for wait in [0.0, 1, 5] where made == nil {
                try await Task.sleep(for: .seconds(wait))
                do { made = try await WorldRenderer.make(source: source) } catch WorldRenderer.Failure.slow { continue }
            }
            guard let r = made else { throw WorldRenderer.Failure.slow }
            renderer = r
            let v = MTKView(frame: stage.bounds, device: r.device)
            v.colorPixelFormat = WorldRenderer.format
            (v.layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
            v.framebufferOnly = true
            v.autoResizeDrawable = true
            v.isPaused = true
            v.enableSetNeedsDisplay = false
            v.isOpaque = true
            v.isHidden = true
            v.delegate = self
            v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            stage.addSubview(v)
            metal = v
            // the screen has asked for its world long before the renderer was ready: it is loaded now
            if film == nil { shown = "" }
            push()
        } catch {
            // no graphics chip to draw with (some test machines): the postcard of the world stays
            state = "\(wanted.id) picture"
        }
    }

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
        if stage.superview !== top {
            stage.frame = top.bounds
            top.addSubview(stage)
            awake()
        }
        push()
    }

    // MARK: What it shows

    func show(_ o: Options) { wanted = o; push() }
    func setActive(_ on: Bool) { guard active != on else { return }; active = on; if on { awake() }; push() }
    /// Your own background was changed: load it again.
    func reload(_ id: String) { stills[id] = nil; if shown == id { shown = ""; push() } }
    @objc private func refresh() { DispatchQueue.main.async { self.push() } }

    /// Something good happened: a wave of light runs through the world.
    func pulse(_ kind: String) {
        guard !WorldEngine.frozen, playing || resting else { return }
        beat = 0
        beatGain = kind == "slide" ? 0.45 : 1
        touch()
    }

    /// A finger on the screen, or something happening: move again.
    func touch() {
        let was = resting
        awake()
        if was { push() }
    }
    private func awake() { touched = ProcessInfo.processInfo.systemUptime; resting = false; if dim { dim = false } }
    private func say(_ s: String) { if state != s { state = s } }

    var allowed: Bool {
        !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled
            && ProcessInfo.processInfo.thermalState != .serious && ProcessInfo.processInfo.thermalState != .critical
    }

    /// Whether it should be moving, apart from resting.
    private var playing: Bool { active && wanted.moving && allowed && !WorldEngine.frozen && hosts.last?.view != nil }

    private func push() {
        let id = wanted.id
        if shown != id { shown = id; begin(id) }
        guard loaded != nil || film != nil else { return }
        let play = playing && !resting
        film?.play(play)
        if let v = metal, loaded != nil {
            v.isHidden = film != nil
            v.contentScaleFactor = min(v.window?.screen.scale ?? 2, wanted.motion.sharpness)
            v.preferredFramesPerSecond = wanted.motion.frames
            if play, v.isPaused { last = 0; v.isPaused = false }
            if !play, !resting { v.isPaused = true; if active, hosts.last?.view != nil { still() } }
        }
        watch(play)
        say("\(id) \(play ? "moving" : resting && playing ? "resting" : "still")")
    }

    /// One frame, for when nothing moves.
    private func still() {
        guard let v = metal, v.isPaused else { return }
        growth = wanted.growth
        fade = 1
        v.draw()
    }

    private func begin(_ id: String) {
        loading?.cancel()
        awake()
        film?.removeFromSuperview()
        film = nil
        loaded = nil
        metal?.isHidden = true
        if let url = WorldLibrary.shared.film(id) {
            let f = FilmView(url: url)
            f.frame = stage.bounds
            f.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            stage.addSubview(f)
            film = f
            return
        }
        guard let r = renderer, let scene = WorldLibrary.shared.scene(id) else { return }
        loading = Task { [weak self] in
            var l = try? await r.load(scene)
            if l == nil, !Task.isCancelled {
                // the chip was busy with something else: once more, and otherwise the postcard stays
                try? await Task.sleep(for: .seconds(1))
                l = try? await r.load(scene)
            }
            guard let self, !Task.isCancelled, self.shown == id else { return }
            guard let l else { self.say("\(id) picture"); return }
            self.loaded = l
            self.growth = self.wanted.growth
            self.fade = WorldEngine.frozen ? 1 : 0
            self.metal?.isHidden = false
            self.push()
            if self.stills[id] == nil, let i = await r.still(l, .init(time: 9, growth: 0.8), width: 1120, height: 840) {
                if self.stills.count > 3 { self.stills.removeAll() }
                self.stills[id] = i
            }
        }
    }

    // MARK: Resting

    private func watch(_ on: Bool) {
        guard on || (resting && !dim && hosts.last?.view?.calm == true), wanted.rests, hosts.last?.view != nil else { restCheck?.invalidate(); restCheck = nil; return }
        guard restCheck == nil else { return }
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.restIfIdle() } }
        t.tolerance = 2
        RunLoop.main.add(t, forMode: .common)
        restCheck = t
    }

    private func restIfIdle() {
        let calm = hosts.last?.view?.calm ?? false
        let idle = ProcessInfo.processInfo.systemUptime - touched
        guard playing, wanted.rests else { return }
        if resting {
            if calm, idle > WorldEngine.studyRest * 2.4 { dim = true; watch(false) }
            return
        }
        guard idle > (calm ? WorldEngine.studyRest : WorldEngine.homeRest) else { return }
        resting = true          // draw() glides to a halt and then pauses the view
        film?.play(false)
        watch(false)
        say("\(shown) resting")
    }

    // MARK: Drawing

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        MainActor.assumeIsolated { if view.isPaused { DispatchQueue.main.async { self.still() } } }
    }

    nonisolated func draw(in view: MTKView) { MainActor.assumeIsolated { frame(view) } }

    private func frame(_ view: MTKView) {
        guard let r = renderer, let l = loaded, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable, let buffer = r.queue.makeCommandBuffer() else { return }
        let now = CACurrentMediaTime()
        let dt = last == 0 || view.isPaused ? 0 : min(0.1, now - last)
        last = now
        let goal = resting || !playing ? 0.0 : 1.0
        pace += (goal - pace) * min(1, dt * (goal > 0 ? 2.2 : 0.9))
        clock += dt * pace * wanted.motion.speed
        if clock > 7200 { clock = 9 }
        growth += (wanted.growth - growth) * min(1, dt * 0.8)
        fade = min(1, fade + dt * 1.4)
        beat = min(99, beat + dt)
        frameCount += 1
        let m = WorldRenderer.Moment(time: Float(WorldEngine.frozen ? 9 : clock), growth: Float(growth), shade: Float(fade * fade * (3 - 2 * fade)), beat: Float(beat),
                                     beatGain: Float(beatGain), power: Float(wanted.motion.power))
        r.draw(l, m, size: view.drawableSize, pass: pass, into: buffer)
        buffer.present(drawable)
        buffer.commit()
        if resting, pace < 0.02, beat > 3 { view.isPaused = true }
    }

    /// The drawing clock, so a test can see that it runs (and that it stops).
    var time: Double { film?.time ?? clock }
}

/// Holds the drawing while its screen is visible.
final class WorldHost: UIView {
    /// The study screen: movement stops sooner there.
    var calm = false
    private static let watcher = TouchWatcher()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window {
            if WorldHost.watcher.view !== window { window.addGestureRecognizer(WorldHost.watcher) }
            WorldEngine.shared.attach(self)
        } else {
            WorldEngine.shared.detach(self)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        subviews.first?.frame = bounds
    }
}

/// Sees every touch and takes none.
private final class TouchWatcher: UIGestureRecognizer {
    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        WorldEngine.shared.touch()
        state = .failed
    }
    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}

/// A film of yours, over and over, without sound (the sound is taken out when it is added, so it never stops your music).
final class FilmView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?

    init(url: URL) {
        super.init(frame: .zero)
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.allowsExternalPlayback = false
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        (layer as? AVPlayerLayer)?.player = player
        (layer as? AVPlayerLayer)?.videoGravity = .resizeAspectFill
    }
    required init?(coder: NSCoder) { nil }

    func play(_ on: Bool) { if on { player.play() } else { player.pause() } }
    var time: Double { player.currentTime().seconds }
}

private struct LiveWorld: UIViewRepresentable {
    var calm = false
    func makeUIView(context: Context) -> WorldHost {
        let v = WorldHost()
        v.calm = calm
        v.isUserInteractionEnabled = false
        v.clipsToBounds = true
        v.accessibilityElementsHidden = true
        return v
    }
    func updateUIView(_ v: WorldHost, context: Context) { v.calm = calm }
}

/// The background of a screen: its theme's world, moving on the main screens and still (and softer) behind lists.
struct WorldBackdrop: View {
    /// `page`: headings and small print lie on the picture itself there, so it is only a tint of it. `list`: the same, and the picture stands still.
    enum Style { case live, session, quiet, page, list }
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
                if let still = engine.stills[id] ?? WorldLibrary.shared.postcard(id) {
                    GeometryReader { g in
                        Image(uiImage: still).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    }
                }
                if style != .quiet && style != .list { LiveWorld(calm: style == .session) }
                if style == .page || style == .list { theme.bg.opacity(0.82) }
                if style == .quiet { theme.bg.opacity(theme.isDark || (theme.scheme == nil && scheme == .dark) ? 0.66 : 0.58) }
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
            .onChange(of: settings.worldRests) { _, _ in update() }
            .onChange(of: settings.dailyGoalHours) { _, _ in update() }
            .onChange(of: store.sessions.count) { _, _ in update() }
            .onChange(of: phase) { _, p in WorldEngine.shared.setActive(p != .background); if p == .active { update() } }
    }

    private func update() {
        let today = store.seconds(in: StatsRange.today.interval())
        let growth = settings.worldGrows ? 0.12 + 0.88 * min(1, today / settings.dailyGoalSeconds) : 0.75
        WorldEngine.shared.show(.init(id: settings.theme.worldID(scheme), growth: (growth * 50).rounded() / 50,
                                      motion: settings.worldMotion, moving: settings.worldOn, rests: settings.worldRests))
    }
}

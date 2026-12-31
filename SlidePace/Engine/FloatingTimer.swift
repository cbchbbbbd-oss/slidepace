import AVKit
import SwiftUI
import UIKit
import CoreMedia
import ImageIO
import Combine

/// What the floating (Picture in Picture) window shows. A plain value so it can be rendered and tested anywhere.
struct FrameState: Equatable {
    var subjectName: String
    /// "Slide 12", "Round 2 of 4", "Countdown".
    var slideText: String
    var timeText: String
    var statusText: String
    var isOver: Bool
    var isPaused: Bool
    var isRest = false
    /// The time is up, or he is beyond what was expected: that is fine, and golden.
    var isPast = false
    var progress: Double
    var colorIndex: Int
    /// The cloth of a book, which is not in the palette.
    var tint: String?
    /// The subject's picture in the ring, and the place behind the clock.
    var icon = "books"
    var pixel = false
    var world = ""

    @MainActor init(engine e: SessionEngine) { self.init(SessionStage(engine: e)) }

    @MainActor init(_ stage: SessionStage, settings: AppSettings = .shared) {
        let e = stage.engine
        subjectName = stage.subject
        slideText = stage.placeInWindow
        // the time is up: what was reached stands there, in gold, and not a zero
        timeText = e.isComplete ? Fmt.clock(e.activeSeconds) : e.displayTime
        isOver = e.isOver
        isPaused = e.isPaused
        progress = (e.progress * 100).rounded() / 100
        colorIndex = e.subject.colorIndex
        tint = e.subject.tint
        icon = Art.subject(e.subject)
        pixel = Art.pixel(settings.artStyle, theme: settings.theme)
        isPast = e.isPast || e.isComplete
        world = settings.worldOn ? settings.theme.worldID(UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light) : ""
        if let r = stage.rest {
            isRest = true
            icon = "coffee"
            isPaused = r.over
            subjectName = Lang.t(r.over ? "The break is over" : "Break")
            timeText = Fmt.countdown(stage.restLeft)
            statusText = r.over ? Lang.t("Go on") : Lang.f("Back at %@", Fmt.time(r.endsAt))
            progress = r.length > 0 ? ((1 - stage.restLeft / r.length) * 100).rounded() / 100 : 1
        } else if e.isCountdown {
            statusText = e.isComplete ? Lang.t("Complete")
                : e.isPaused ? Self.paused(e)
                : e.isPast ? Lang.f("%@ expected", Fmt.duration(e.target))
                : stage.ringLine ?? Lang.t("Paused")
        } else if e.isStopwatch {
            statusText = e.isPaused ? Self.paused(e)
                : e.expectedFinish.map { Lang.f("Done around %@", Fmt.time($0)) } ?? Lang.t(e.subject.isBook ? "Reading" : "Studying")
        } else {
            statusText = e.isPaused ? Self.paused(e)
                : e.isOver ? Lang.t("Flip the slide")
                : Lang.f("Limit %@", Fmt.clock(e.target))
        }
    }

    /// "Paused 3:12": the stop is counted too.
    @MainActor private static func paused(_ e: SessionEngine) -> String {
        e.pausedAt == nil ? Lang.t("Paused") : Lang.f("Paused for %@", Fmt.clock(e.standing))
    }
}

@MainActor
enum FrameRenderer {
    nonisolated static let size = CGSize(width: 640, height: 360)
    private static let ink = UIColor(red: 0.024, green: 0.027, blue: 0.047, alpha: 1)
    static let gold = UIColor(red: 1, green: 0.82, blue: 0.48, alpha: 1)
    static let red = UIColor(red: 1, green: 0.62, blue: 0.58, alpha: 1)

    static func pixelBuffer(_ state: FrameState, size: CGSize = FrameRenderer.size) -> CVPixelBuffer? {
        buffer(size) { draw(state, in: CGRect(origin: .zero, size: size)) }
    }

    /// The frames of one size, used again as soon as the window has let go of them.
    private static var pool: (size: CGSize, frames: CVPixelBufferPool)?

    private static func frames(_ size: CGSize) -> CVPixelBufferPool? {
        if let p = pool, p.size == size { return p.frames }
        let attrs: [String: Any] = [
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height),
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        ]
        var new: CVPixelBufferPool?
        guard CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attrs as CFDictionary, &new) == kCVReturnSuccess, let made = new else { return nil }
        pool = (size: size, frames: made)
        return made
    }

    /// A frame for the window. `paint` has to cover all of it: the frame can be an old one.
    static func buffer(_ size: CGSize, _ paint: () -> Void) -> CVPixelBuffer? {
        let w = Int(size.width), h = Int(size.height)
        var pb: CVPixelBuffer?
        guard let ready = frames(size), CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, ready, &pb) == kCVReturnSuccess,
              let buffer = pb else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(ctx)
        paint()
        UIGraphicsPopContext()
        return buffer
    }

    static func image(_ state: FrameState, size: CGSize = FrameRenderer.size) -> UIImage {
        canvas(size).image { _ in draw(state, in: CGRect(origin: .zero, size: size)) }
    }

    private static func canvas(_ size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    // MARK: The place behind the clock, drawn once

    private static var place: (key: String, image: UIImage)?

    /// The world's picture, darkened where the words are.
    private static func ink(_ colorIndex: Int, _ tint: String?) -> UIColor { tint.flatMap(Palette.cloth) ?? Palette.uiColor(colorIndex) }
    static func backdrop(_ world: String, colorIndex: Int, tint: String? = nil, size: CGSize) -> UIImage {
        let key = "\(world)|\(tint ?? String(colorIndex))|\(size)"
        if let p = place, p.key == key { return p.image }
        let r = CGRect(origin: .zero, size: size)
        let i = canvas(size).image { c in
            ink.setFill()
            c.fill(r)
            let light = CGColorSpaceCreateDeviceRGB()
            if let (picture, focus) = still(world, width: size.width) {
                let k = max(size.width / picture.size.width, size.height / picture.size.height)
                let w = picture.size.width * k, h = picture.size.height * k
                if k > 1.5 { c.cgContext.interpolationQuality = .none }   // squares stay squares
                picture.draw(in: CGRect(x: -(w - size.width) * focus.x, y: -(h - size.height) * focus.y, width: w, height: h))
            } else if let g = CGGradient(colorsSpace: light, colors: [ink(colorIndex, tint).withAlphaComponent(0.75).cgColor, ink(colorIndex, tint).withAlphaComponent(0.08).cgColor] as CFArray, locations: [0, 1]) {
                c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: r.maxX, y: 0), startRadius: 0, endCenter: CGPoint(x: r.maxX, y: 0), endRadius: r.width * 0.9, options: .drawsAfterEndLocation)
            }
            if let g = CGGradient(colorsSpace: light, colors: [ink.withAlphaComponent(0.64).cgColor, ink.withAlphaComponent(0.36).cgColor, ink.withAlphaComponent(0.88).cgColor] as CFArray, locations: [0, 0.46, 1]) {
                c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: r.maxY), options: [])
            }
        }
        place = (key, i)
        return i
    }

    /// A picture of a world at about this width, and the part of it that must stay in view.
    static func still(_ world: String, width: CGFloat) -> (UIImage, CGPoint)? {
        guard !world.isEmpty else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: Int(width * 1.3), kCGImageSourceCreateThumbnailWithTransform: true]
        if let scene = WorldLibrary.shared.scene(world), let src = CGImageSourceCreateWithURL(scene.image as CFURL, nil),
           let i = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
            let f = scene.values["focus"] ?? [0.5, 0.5]
            return (UIImage(cgImage: i), CGPoint(x: CGFloat(f.first ?? 0.5), y: CGFloat(f.last ?? 0.5)))
        }
        return WorldLibrary.shared.postcard(world).map { ($0, CGPoint(x: 0.5, y: 0.5)) }
    }

    // MARK: Lettering

    private static func sans(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont { .systemFont(ofSize: size, weight: weight) }

    /// The clock's figures: the iPad's own serif, all of one width so nothing jumps.
    private static func serif(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let d = (base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor)
            .addingAttributes([.featureSettings: [[UIFontDescriptor.FeatureKey.type: kNumberSpacingType, UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector]]])
        return UIFont(descriptor: d, size: size)
    }

    static func draw(_ s: FrameState, in r: CGRect) {
        backdrop(s.world, colorIndex: s.colorIndex, tint: s.tint, size: r.size).draw(in: r)
        if s.isOver {
            UIColor(red: 0.42, green: 0.03, blue: 0.05, alpha: 0.42).setFill()
            UIRectFillUsingBlendMode(r, .normal)
        }
        let accent = s.isOver ? red : s.isRest || s.isPast ? gold : lit(ink(s.colorIndex, s.tint))
        let pad = r.width * 0.055, arabic = Lang.isArabic

        // what it is, and where you are in it
        func line(_ text: String, _ font: UIFont, _ color: UIColor, spaced: Bool = false) -> NSAttributedString {
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byTruncatingTail
            return NSAttributedString(string: spaced && !arabic ? text.uppercased() : text, attributes: [.font: font, .foregroundColor: color, .kern: spaced && !arabic ? font.pointSize * 0.09 : 0, .paragraphStyle: para])
        }
        let head = sans(r.height * 0.062, .bold)
        let place = line(s.isRest ? Lang.f("Then: %@", s.slideText) : s.slideText, head, UIColor.white.withAlphaComponent(0.80), spaced: true), placeSize = place.size()
        let name = line(s.subjectName, head, s.isRest ? gold : .white, spaced: true)
        let nameWidth = min(ceil(name.size().width), r.width - pad * 3 - placeSize.width), top = pad * 0.95
        name.draw(with: CGRect(x: arabic ? r.maxX - pad - nameWidth : pad, y: top, width: nameWidth, height: head.lineHeight + 2), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        place.draw(at: CGPoint(x: arabic ? pad : r.maxX - pad - placeSize.width, y: top))

        // the clock, and beside it the subject's picture in a ring that fills with time
        let ring = r.height * 0.40, gap = r.height * 0.065, room = r.width - pad * 1.5 - ring - gap
        let color: UIColor = s.isOver ? red : s.isPast ? gold : s.isPaused && !s.isRest ? UIColor.white.withAlphaComponent(0.55) : .white
        var size = r.height * 0.42
        var clock = line(s.timeText, serif(size, .medium), color)
        while clock.size().width > room && size > 20 {
            size *= 0.95
            clock = line(s.timeText, serif(size, .medium), color)
        }
        let box = clock.size(), left = r.midX - (ring + gap + box.width) / 2, middle = r.midY + r.height * 0.015
        clock.draw(at: CGPoint(x: arabic ? left : left + ring + gap, y: middle - box.height / 2))
        let disc = CGRect(x: arabic ? left + box.width + gap : left, y: middle - ring / 2, width: ring, height: ring)
        ink.withAlphaComponent(0.50).setFill()
        UIBezierPath(ovalIn: disc).fill()
        let width = r.height * 0.021
        func arc(_ share: Double, _ color: UIColor) {
            let p = UIBezierPath(arcCenter: CGPoint(x: disc.midX, y: disc.midY), radius: ring / 2 - width / 2, startAngle: -.pi / 2, endAngle: -.pi / 2 + 2 * .pi * CGFloat(share), clockwise: true)
            p.lineWidth = width
            p.lineCapStyle = share < 1 ? .round : .butt
            color.setStroke()
            p.stroke()
        }
        arc(1, UIColor.white.withAlphaComponent(0.20))
        let share = s.isOver || s.isPast ? 1 : min(1, max(0, s.progress))
        if share > 0 { arc(share, accent) }
        if let i = Art.image(s.icon, pixel: s.pixel) {
            let side = ring * 0.60, k = min(side / i.size.width, side / i.size.height)
            let ctx = UIGraphicsGetCurrentContext()
            ctx?.interpolationQuality = s.pixel && k * i.scale > 1 ? .none : .high
            i.draw(in: CGRect(x: disc.midX - i.size.width * k / 2, y: disc.midY - i.size.height * k / 2, width: i.size.width * k, height: i.size.height * k))
        }

        // when it rings
        let foot = plain(s.statusText, sans(r.height * 0.070, .semibold), s.isOver ? red : UIColor.white.withAlphaComponent(0.92)), footSize = foot.size()
        foot.draw(at: CGPoint(x: arabic ? r.maxX - pad - footSize.width : pad, y: r.maxY - pad * 0.95 - footSize.height))
    }

    private static func plain(_ text: String, _ font: UIFont, _ color: UIColor) -> NSAttributedString { NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color]) }

    /// Nearer to white, so that a dark subject colour still shines on the dark picture.
    private static func lit(_ c: UIColor) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r + (1 - r) * 0.28, green: g + (1 - g) * 0.28, blue: b + (1 - b) * 0.28, alpha: 1)
    }
}

/// What the window shows: the ring, or the thing he chose for it.
enum FloatingScene: Equatable {
    case ring(FrameState), thing(FaceState)
}

/// Floating timer in a Picture in Picture window: stays on top of every app.
/// The window's play/pause button means "next slide" (or "resume" while paused).
@MainActor
final class FloatingTimer: NSObject, ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var isPossible = false
    @Published private(set) var isSupported = false
    @Published private(set) var lastError: String?
    @Published private(set) var windowButtonPresses = 0
    @Published private(set) var startCount = 0

    let displayLayer = AVSampleBufferDisplayLayer()
    private var controller: AVPictureInPictureController?
    private var possibleObservation: NSKeyValueObservation?
    /// Tells what to show, and what the window's one button does.
    var stage: (() -> SessionStage?)?
    var onPress: (() -> Void)?
    /// What the window shows now, and its picture.
    private var last: (scene: FloatingScene, picture: CVPixelBuffer)?
    private var lastEnqueue = Date.distantPast
    private var brush = Brush()
    private var mover: Timer?
    private var choice: AnyCancellable?
    private var timebase: CMTimebase?
    nonisolated(unsafe) private var pausedMirror = false

    var autoFloat = true {
        didSet { controller?.canStartPictureInPictureAutomaticallyFromInline = autoFloat }
    }

    /// For one engine on its own.
    func attach(_ engine: SessionEngine) {
        stage = { [weak engine] in engine.map { SessionStage(engine: $0) } }
        onPress = { [weak engine] in
            guard let e = engine else { return }
            if e.isPaused { e.resume() } else if e.hasSlides { e.nextSlide() } else { e.pause() }
        }
        attach()
    }

    func attach() {
        displayLayer.videoGravity = .resizeAspect
        // A clock for the layer, so every frame is shown the moment it arrives (also inside the floating window).
        var tb: CMTimebase?
        CMTimebaseCreateWithSourceClock(allocator: kCFAllocatorDefault, sourceClock: CMClockGetHostTimeClock(), timebaseOut: &tb)
        if let tb {
            CMTimebaseSetTime(tb, time: .zero)
            CMTimebaseSetRate(tb, rate: 1.0)
            displayLayer.controlTimebase = tb
            timebase = tb
        }
        refresh(force: true)
        choice = FloatingLook.shared.$face.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in
            self?.brush = Brush()   // what was kept for the last thing goes
            self?.refresh(force: true)
        }
        isSupported = AVPictureInPictureController.isPictureInPictureSupported()
        guard isSupported else { return }
        let source = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: displayLayer, playbackDelegate: self)
        let c = AVPictureInPictureController(contentSource: source)
        c.delegate = self
        c.canStartPictureInPictureAutomaticallyFromInline = autoFloat
        c.requiresLinearPlayback = true   // no skip buttons: the window only has play/pause (= next slide)
        possibleObservation = c.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] ctrl, _ in
            guard let self else { return }
            let possible = ctrl.isPictureInPicturePossible
            Task { @MainActor in self.isPossible = possible }
        }
        controller = c
    }

    func toggle() { isActive ? stop() : start() }

    func start() {
        guard let c = controller, !c.isPictureInPictureActive else { return }
        refresh(force: true)
        c.startPictureInPicture()
    }

    func stop() {
        guard let c = controller, c.isPictureInPictureActive else { return }
        c.stopPictureInPicture()
    }

    func detach() {
        stop()
        mover?.invalidate()
        mover = nil
        choice = nil
        possibleObservation = nil
        controller?.delegate = nil
        controller = nil
        stage = nil
        onPress = nil
    }

    /// Pushes a new frame when what the window shows has changed. While nothing changes the last picture goes out again
    /// (at least twice a second, so the window never starves), but it is not drawn again.
    func refresh(force: Bool = false) {
        guard let now = stage?() else { return }
        let face = FloatingLook.shared.face
        let scene: FloatingScene = face == .ring ? .ring(FrameState(now)) : .thing(FaceState(now, face: face, moving: isActive))
        let paused = now.rest.map(\.over) ?? now.engine.isPaused, pausedChanged = pausedMirror != paused
        pausedMirror = paused
        moveLater(scene)
        if scene != last?.scene {
            last = picture(of: scene).map { (scene: scene, picture: $0) }
        } else if !force && Date().timeIntervalSince(lastEnqueue) < 0.5 {
            return
        }
        lastEnqueue = Date()
        if let last { enqueue(last.picture) }
        if pausedChanged || force { controller?.invalidatePlaybackState() }
    }

    private func picture(of scene: FloatingScene) -> CVPixelBuffer? {
        switch scene {
        case .ring(let state):
            return FrameRenderer.pixelBuffer(state)
        case .thing(let state):
            return FrameRenderer.buffer(Brush.window) { brush.draw(state) }
        }
    }

    /// Something in the window moves between two seconds: then this comes back for the next picture. Only while the window is out.
    private func moveLater(_ scene: FloatingScene) {
        mover?.invalidate()
        mover = nil
        guard isActive, case .thing(let state) = scene, let wait = state.next else { return }
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        mover = t
    }

    func handleWindowPlayPause() {
        guard stage?() != nil else { return }
        windowButtonPresses += 1
        onPress?()
        refresh(force: true)
    }

    private func enqueue(_ pb: CVPixelBuffer) {
        var format: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pb, formatDescriptionOut: &format)
        guard let format else { return }
        let now = timebase.map { CMTimebaseGetTime($0) } ?? CMClockGetTime(CMClockGetHostTimeClock())
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 2), presentationTimeStamp: now, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pb, formatDescription: format,
                                                 sampleTiming: &timing, sampleBufferOut: &sample)
        guard let sample else { return }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        let renderer = displayLayer.sampleBufferRenderer
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding { renderer.flush() }
        renderer.enqueue(sample)
    }
}

extension FloatingTimer: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            self.isActive = true
            self.lastError = nil
            self.startCount += 1
            self.refresh(force: true)
        }
    }
    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            self.isActive = false
            self.refresh(force: true)
        }
    }
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                failedToStartPictureInPictureWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in self.isActive = false; self.lastError = message }
    }
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        completionHandler(true)
    }
}

extension FloatingTimer: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {
        Task { @MainActor in self.handleWindowPlayPause() }
    }
    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        // A long finite range: an infinite "live" range makes AVKit busy-loop on some iOS versions.
        CMTimeRange(start: .zero, duration: CMTime(value: 24 * 3600, timescale: 1))
    }
    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool {
        pausedMirror
    }
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                                skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}

/// Hosts the floating window's video layer; shown as a small live preview in the session screen.
struct FloatingPreview: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer

    final class HostView: UIView {
        var hosted: CALayer?
        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            hosted?.frame = bounds
            CATransaction.commit()
        }
    }

    func makeUIView(context: Context) -> HostView {
        let v = HostView()
        v.isUserInteractionEnabled = false   // taps go to the SwiftUI button around it
        v.backgroundColor = .black
        v.layer.cornerRadius = 8
        v.clipsToBounds = true
        v.layer.addSublayer(layer)
        v.hosted = layer
        return v
    }

    func updateUIView(_ uiView: HostView, context: Context) {}
}

import AVKit
import SwiftUI
import UIKit
import CoreMedia
import Combine

/// What the floating (Picture in Picture) window shows. A plain value so it can be rendered and tested anywhere.
struct FrameState: Equatable {
    var subjectName: String
    var slideText: String
    var timeText: String
    var statusText: String
    var isOver: Bool
    var isPaused: Bool
    var progress: Double
    var colorIndex: Int

    @MainActor init(engine e: SessionEngine) {
        subjectName = e.subject.name
        timeText = e.displayTime
        if e.isCountdown {
            slideText = Lang.f("of %@", Fmt.duration(e.target))
            statusText = e.isComplete ? Lang.t("Done")
                : e.ringsAt.map { Lang.f("Rings at %@", Fmt.time($0)) } ?? Lang.t("Paused")
        } else if e.isStopwatch {
            slideText = e.pagesPlanned.map { Lang.f("%@ pages", Fmt.num($0)) } ?? Lang.t("Stopwatch")
            statusText = e.isPaused ? Lang.t("Paused")
                : e.expectedFinish.map { Lang.f("Done around %@", Fmt.time($0)) } ?? Lang.t("Studying")
        } else {
            slideText = Lang.f("Slide %@", Fmt.num(e.slideNumber))
            statusText = e.isPaused ? Lang.t("Paused")
                : e.isOver ? Lang.t("Flip the slide")
                : Lang.f("Limit %@", Fmt.clock(e.target))
        }
        isOver = e.isOver
        isPaused = e.isPaused
        progress = (e.progress * 100).rounded() / 100
        colorIndex = e.subject.colorIndex
    }
}

@MainActor
enum FrameRenderer {
    nonisolated static let size = CGSize(width: 640, height: 360)

    static func pixelBuffer(_ state: FrameState, size: CGSize = FrameRenderer.size) -> CVPixelBuffer? {
        let w = Int(size.width), h = Int(size.height)
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        ]
        var pb: CVPixelBuffer?
        guard CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pb) == kCVReturnSuccess,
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
        draw(state, in: CGRect(origin: .zero, size: size))
        UIGraphicsPopContext()
        return buffer
    }

    static func image(_ state: FrameState, size: CGSize = FrameRenderer.size) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(state, in: CGRect(origin: .zero, size: size)) }
    }

    static func roundedFont(_ size: CGFloat, _ weight: UIFont.Weight, mono: Bool = false) -> UIFont {
        let base = mono ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : UIFont.systemFont(ofSize: size, weight: weight)
        guard let d = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: d, size: size)
    }

    static func draw(_ s: FrameState, in r: CGRect) {
        let accent = Palette.uiColor(s.colorIndex)
        let bg = s.isOver ? UIColor(red: 0.20, green: 0.05, blue: 0.06, alpha: 1) : UIColor(red: 0.06, green: 0.07, blue: 0.09, alpha: 1)
        bg.setFill()
        UIRectFill(r)

        let pad = r.width * 0.06
        // accent bar on the leading edge
        accent.setFill()
        UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: r.width * 0.018, height: r.height), cornerRadius: 0).fill()

        // header
        let head = roundedFont(r.height * 0.085, .semibold)
        let headAttrs: [NSAttributedString.Key: Any] = [.font: head, .foregroundColor: UIColor.white.withAlphaComponent(0.82)]
        let name = s.subjectName as NSString
        let slide = s.slideText as NSString
        let slideSize = slide.size(withAttributes: headAttrs)
        slide.draw(at: CGPoint(x: r.maxX - pad - slideSize.width, y: pad * 0.8), withAttributes: headAttrs)
        let nameRect = CGRect(x: pad, y: pad * 0.8, width: r.width - pad * 3 - slideSize.width, height: head.lineHeight + 2)
        let para = NSMutableParagraphStyle(); para.lineBreakMode = .byTruncatingTail
        name.draw(with: nameRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                  attributes: headAttrs.merging([.paragraphStyle: para]) { $1 }, context: nil)

        // big time
        let timeColor: UIColor = s.isOver ? Palette.overUI.withAlphaComponent(1) : (s.isPaused ? UIColor.white.withAlphaComponent(0.45) : .white)
        let time = s.timeText as NSString
        var fontSize = r.height * 0.40
        var tAttrs: [NSAttributedString.Key: Any] = [.font: roundedFont(fontSize, .semibold, mono: true), .foregroundColor: timeColor]
        while time.size(withAttributes: tAttrs).width > r.width - pad * 2 && fontSize > 20 {
            fontSize *= 0.92
            tAttrs[.font] = roundedFont(fontSize, .semibold, mono: true)
        }
        let tSize = time.size(withAttributes: tAttrs)
        time.draw(at: CGPoint(x: r.midX - tSize.width / 2, y: r.midY - tSize.height / 2 - r.height * 0.02), withAttributes: tAttrs)

        // status line
        let sFont = roundedFont(r.height * 0.07, .medium)
        let sAttrs: [NSAttributedString.Key: Any] = [.font: sFont, .foregroundColor: (s.isOver ? Palette.overUI : UIColor.white).withAlphaComponent(0.75)]
        let status = s.statusText as NSString
        let sSize = status.size(withAttributes: sAttrs)
        status.draw(at: CGPoint(x: r.midX - sSize.width / 2, y: r.maxY - pad * 1.2 - r.height * 0.035 - sSize.height - 6), withAttributes: sAttrs)

        // progress bar
        let barH = r.height * 0.035
        let track = CGRect(x: pad, y: r.maxY - pad * 1.0 - barH, width: r.width - pad * 2, height: barH)
        UIColor.white.withAlphaComponent(0.14).setFill()
        UIBezierPath(roundedRect: track, cornerRadius: barH / 2).fill()
        let fillW = max(barH, track.width * CGFloat(s.isOver ? 1 : s.progress))
        (s.isOver ? Palette.overUI : accent).setFill()
        UIBezierPath(roundedRect: CGRect(x: track.minX, y: track.minY, width: fillW, height: barH), cornerRadius: barH / 2).fill()
    }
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
    private weak var engine: SessionEngine?
    private var lastState: FrameState?
    private var lastEnqueue = Date.distantPast
    private var timebase: CMTimebase?
    nonisolated(unsafe) private var pausedMirror = false

    var autoFloat = true {
        didSet { controller?.canStartPictureInPictureAutomaticallyFromInline = autoFloat }
    }

    func attach(_ engine: SessionEngine) {
        self.engine = engine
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
        possibleObservation = nil
        controller?.delegate = nil
        controller = nil
    }

    /// Pushes a new frame when what the window shows has changed (and at least twice a second, so the window never starves).
    func refresh(force: Bool = false) {
        guard let e = engine else { return }
        let state = FrameState(engine: e)
        let pausedChanged = pausedMirror != state.isPaused
        pausedMirror = state.isPaused
        if !force && state == lastState && Date().timeIntervalSince(lastEnqueue) < 0.5 { return }
        lastState = state
        lastEnqueue = Date()
        if let pb = FrameRenderer.pixelBuffer(state) { enqueue(pb) }
        if pausedChanged || force { controller?.invalidatePlaybackState() }
    }

    func handleWindowPlayPause() {
        guard let e = engine else { return }
        windowButtonPresses += 1
        if e.isPaused { e.resume() } else if e.hasSlides { e.nextSlide() } else { e.pause() }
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

import AVFoundation
import CoreTransferable
import ImageIO
import UIKit
import UniformTypeIdentifiers
import Vision

/// Turns a picture, a GIF or a film of yours into a background: the right size, without sound, with its own colours,
/// and (for pictures) with what stands in front cut out, so it can move against what is behind.
enum MyWorldMaker {
    enum Problem: LocalizedError {
        case unreadable, film
        var errorDescription: String? { self == .film ? Lang.t("This film could not be read.") : Lang.t("This picture could not be read.") }
    }

    /// Pictures never need more than this many pixels across, films this many seconds.
    static let widest = 3000
    static let longest = 90.0

    // MARK: Pictures

    static func picture(_ data: Data, name: String = "") async throws -> (MyWorld, [String: URL]) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else { throw Problem.unreadable }
        if CGImageSourceGetCount(source) > 1, let type = CGImageSourceGetType(source) as String?, UTType(type)?.conforms(to: .gif) == true || type == "public.webp" || type == "public.png" {
            return try await moving(source, name: name)
        }
        guard let image = thumbnail(source, 0, widest) else { throw Problem.unreadable }
        return try finish(image, name: name)
    }

    static func thumbnail(_ s: CGImageSource, _ index: Int, _ size: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(s, index, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                                       kCGImageSourceThumbnailMaxPixelSize: size, kCGImageSourceShouldCacheImmediately: true] as [CFString: Any] as CFDictionary)
    }

    private static func finish(_ image: CGImage, name: String) throws -> (MyWorld, [String: URL]) {
        var w = MyWorld()
        w.name = name
        let folder = try temporary()
        var files = try cards(image, in: folder, world: &w)
        let picture = folder.appendingPathComponent("picture.jpg")
        guard let flat = draw(image, image.width, image.height), let d = UIImage(cgImage: flat).jpegData(compressionQuality: 0.88) else { throw Problem.unreadable }
        try d.write(to: picture)
        files["picture.jpg"] = picture
        if let near = near(image) {
            let u = folder.appendingPathComponent("near.png")
            try near.write(to: u)
            files["near.png"] = u
        }
        return (w, files)
    }

    /// The postcard and the colours.
    private static func cards(_ image: CGImage, in folder: URL, world w: inout MyWorld) throws -> [String: URL] {
        let c = Colours(of: image)
        w.dark = c.dark; w.background = c.background; w.card = c.card; w.accent = c.accents.first ?? w.accent
        let card = folder.appendingPathComponent("card.jpg")
        let k = max(480.0 / Double(image.width), 360.0 / Double(image.height)), a = Double(image.width) * k, b = Double(image.height) * k
        let small = UIGraphicsImageRenderer(size: CGSize(width: 480, height: 360), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; return f }())
            .jpegData(withCompressionQuality: 0.85) { _ in UIImage(cgImage: image).draw(in: CGRect(x: (480 - a) / 2, y: (360 - b) / 2, width: a, height: b)) }
        try small.write(to: card)
        return ["card.jpg": card]
    }

    /// Plain sRGB, whatever the camera used.
    static func draw(_ image: CGImage, _ width: Int, _ height: Int, crisp: Bool = false) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = crisp ? .none : .high
        c.setFillColor(gray: 0, alpha: 1)
        c.fill(CGRect(x: 0, y: 0, width: width, height: height))
        c.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage()
    }

    private static func temporary() throws -> URL {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("world-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        return f
    }

    // MARK: What stands in front

    /// How near each part of the picture is (the red of a small picture): the ground comes nearer towards the bottom,
    /// and people or things in front are found by the iPad itself.
    static func near(_ image: CGImage) -> Data? {
        let w = 512, h = max(2, Int((Double(w) * Double(image.height) / Double(image.width)).rounded()))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var front = [UInt8](repeating: 0, count: w * h)
        if let mask = subjects(image) {
            front.withUnsafeMutableBytes { raw in
                if let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) {
                    c.interpolationQuality = .high
                    c.draw(mask, in: CGRect(x: 0, y: 0, width: w, height: h))
                }
            }
        }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            let t = Double(y) / Double(h - 1), ground = 0.04 + 0.42 * pow(t, 1.6)
            for x in 0..<w {
                let f = Double(front[y * w + x]) / 255
                bytes[(y * w + x) * 4] = UInt8(min(1, max(ground, f * (0.62 + 0.2 * t))) * 255)
                bytes[(y * w + x) * 4 + 3] = 255
            }
        }
        return bytes.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage().flatMap { UIImage(cgImage: $0).pngData() }
        }
    }

    private static func subjects(_ image: CGImage) -> CGImage? {
        guard let small = draw(image, 1024, max(2, 1024 * image.height / image.width)) else { return nil }
        let request = VNGenerateForegroundInstanceMaskRequest(), handler = VNImageRequestHandler(cgImage: small)
        guard (try? handler.perform([request])) != nil, let r = request.results?.first, !r.allInstances.isEmpty,
              let buffer = try? r.generateScaledMaskForImage(forInstances: r.allInstances, from: handler) else { return nil }
        let i = CIImage(cvPixelBuffer: buffer).applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 2.5]).cropped(to: CGRect(x: 0, y: 0, width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer)))
        return CIContext().createCGImage(i, from: i.extent, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
    }

    // MARK: Films

    static func film(_ url: URL, name: String = "") async throws -> (MyWorld, [String: URL]) {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first, let length = try? await asset.load(.duration), length.seconds > 0.2 else { throw Problem.film }
        let folder = try temporary(), out = folder.appendingPathComponent("film.mp4")
        // only the pictures: without a sound track it can never silence your music
        let silent = AVMutableComposition()
        guard let t = silent.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw Problem.film }
        do {
            try t.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(length, CMTime(seconds: longest, preferredTimescale: 600))), of: track, at: .zero)
            t.preferredTransform = try await track.load(.preferredTransform)
        } catch { throw Problem.film }
        guard let export = AVAssetExportSession(asset: silent, presetName: AVAssetExportPreset1920x1080) else { throw Problem.film }
        export.outputURL = out
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = false
        if let rate = try? await track.load(.nominalFrameRate), rate > 31, let c = try? await AVMutableVideoComposition.videoComposition(withPropertiesOf: silent) {
            c.frameDuration = CMTime(value: 1, timescale: 30)       // nobody sees more in a background, and it saves power
            export.videoComposition = c
        }
        await export.export()
        guard export.status == .completed else { throw Problem.film }
        return try await finishFilm(out, in: folder, name: name)
    }

    private static func finishFilm(_ film: URL, in folder: URL, name: String) async throws -> (MyWorld, [String: URL]) {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: film))
        g.appliesPreferredTrackTransform = true
        guard let first = try? await g.image(at: .zero).image else { throw Problem.film }
        var w = MyWorld()
        w.name = name
        w.film = true
        var files = try cards(first, in: folder, world: &w)
        files["film.mp4"] = film
        return (w, files)
    }

    /// A GIF (or another picture with several frames) becomes a film, which costs a tenth of the power.
    private static func moving(_ s: CGImageSource, name: String) async throws -> (MyWorld, [String: URL]) {
        let n = CGImageSourceGetCount(s)
        guard let first = CGImageSourceCreateImageAtIndex(s, 0, nil) else { throw Problem.unreadable }
        // small pixel pictures grow by whole steps and stay crisp
        let long = max(first.width, first.height), up = long < 1000 ? max(1, 1600 / long) : 1
        let shrink = min(1, 1920 / Double(long * up))
        let width = Int(Double(first.width * up) * shrink) / 2 * 2, height = Int(Double(first.height * up) * shrink) / 2 * 2
        let folder = try temporary(), out = folder.appendingPathComponent("film.mp4")
        let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
                                                                           AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: max(2_000_000, width * height * 6)]])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                                                                                                                 kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
        guard writer.canAdd(input) else { throw Problem.film }
        writer.add(input)
        guard writer.startWriting() else { throw Problem.film }
        writer.startSession(atSourceTime: .zero)
        let delays = (0..<n).map { delay(s, $0) }, once = delays.reduce(0, +)
        // very short loops are written several times over, so the player has less to wind back
        let rounds = max(1, Int((6 / max(0.1, once)).rounded(.up)))
        var time = 0.0
        for k in 0..<(n * rounds) {
            guard let image = CGImageSourceCreateImageAtIndex(s, k % n, nil), let pool = adaptor.pixelBufferPool else { continue }
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(4)) }
            var b: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &b)
            guard let buffer = b else { throw Problem.film }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let c = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                c.interpolationQuality = up > 1 ? .none : .high
                c.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(seconds: time, preferredTimescale: 600))
            time += delays[k % n]
        }
        writer.endSession(atSourceTime: CMTime(seconds: time, preferredTimescale: 600))
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw Problem.film }
        return try await finishFilm(out, in: folder, name: name)
    }

    /// Seconds one frame of a GIF stays. Browsers read "no delay" as a tenth of a second.
    private static func delay(_ s: CGImageSource, _ i: Int) -> Double {
        let p = CGImageSourceCopyPropertiesAtIndex(s, i, nil) as? [CFString: Any]
        for (d, a, b) in [(kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime, kCGImagePropertyGIFDelayTime),
                          (kCGImagePropertyWebPDictionary, kCGImagePropertyWebPUnclampedDelayTime, kCGImagePropertyWebPDelayTime),
                          (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime, kCGImagePropertyAPNGDelayTime)] {
            guard let m = p?[d] as? [CFString: Any] else { continue }
            let t = (m[a] as? NSNumber)?.doubleValue ?? (m[b] as? NSNumber)?.doubleValue ?? 0
            return t < 0.011 ? 0.1 : t
        }
        return 0.1
    }

    // MARK: Colours

    /// What a picture's colours suggest: light or dark, a background, and a few accents that can be read on it.
    struct Colours: Equatable {
        var dark: Bool
        var background: String
        var card: String
        var accents: [String]

        /// `dark`: you chose light words (true) or dark ones, whatever the picture suggests; the cards under them follow.
        init(of image: CGImage, dark wanted: Bool? = nil) {
            let n = 40
            var px = [UInt8](repeating: 0, count: n * n * 4)
            px.withUnsafeMutableBytes { raw in
                if let c = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
                    c.interpolationQuality = .medium
                    c.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
                }
            }
            var sum = (0.0, 0.0, 0.0), light = 0.0
            var hues = [(weight: Double, h: Double, s: Double, b: Double)](repeating: (0, 0, 0, 0), count: 12)
            for i in stride(from: 0, to: px.count, by: 4) {
                let r = Double(px[i]) / 255, g = Double(px[i + 1]) / 255, b = Double(px[i + 2]) / 255
                sum.0 += r; sum.1 += g; sum.2 += b
                light += 0.299 * r + 0.587 * g + 0.114 * b
                var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0
                UIColor(red: r, green: g, blue: b, alpha: 1).getHue(&h, saturation: &s, brightness: &v, alpha: nil)
                let w = Double(s * s * v), k = min(11, Int(h * 12))
                hues[k].weight += w; hues[k].h += Double(h) * w; hues[k].s += Double(s) * w; hues[k].b += Double(v) * w
            }
            let count = Double(n * n)
            dark = wanted ?? (light / count < 0.62)
            var h: CGFloat = 0, s: CGFloat = 0
            UIColor(red: sum.0 / count, green: sum.1 / count, blue: sum.2 / count, alpha: 1).getHue(&h, saturation: &s, brightness: nil, alpha: nil)
            let night = dark
            background = night ? Colours.hex(h, min(s * 1.1, 0.62), 0.09) : Colours.hex(h, min(s, 0.14), 0.94)
            card = night ? Colours.hex(h, min(s, 0.45), 0.17) : Colours.hex(h, min(s, 0.03), 1)
            var out: [String] = []
            for c in hues.sorted(by: { $0.weight > $1.weight }) where c.weight > 0.5 && out.count < 5 {
                out.append(Colours.hex(c.h / c.weight, night ? min(0.62, max(0.34, c.s / c.weight)) : max(0.62, c.s / c.weight), night ? 0.98 : 0.56))
            }
            for spare in night ? ["#FFB454", "#8FC7FF", "#F2F2F7"] : ["#2F6FB2", "#B93A62", "#1C1C1E"] where out.count < 6 && !out.contains(spare) { out.append(spare) }
            accents = out
        }

        private static func hex(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat) -> String {
            var r: CGFloat = 0, g: CGFloat = 0, l: CGFloat = 0
            UIColor(hue: h, saturation: s, brightness: b, alpha: 1).getRed(&r, green: &g, blue: &l, alpha: nil)
            return String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((l * 255).rounded()))
        }
    }
}

/// A film from the photo library, copied while the library still holds it open.
struct PickedFilm: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { r in
            let to = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString).\(r.file.pathExtension.isEmpty ? "mov" : r.file.pathExtension)")
            try FileManager.default.copyItem(at: r.file, to: to)
            return PickedFilm(url: to)
        }
    }
}

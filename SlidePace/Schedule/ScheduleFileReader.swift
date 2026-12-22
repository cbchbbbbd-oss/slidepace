import UIKit
import PDFKit
import Vision
import UniformTypeIdentifiers

/// Opens a timetable in any format he gets it in: Word, Excel, PDF, a photo or screenshot, CSV, text or JSON.
enum ScheduleFileReader {
    static let types: [UTType] = [.pdf, .image, .json, .commaSeparatedText, .plainText, .spreadsheet,
                                  UTType("org.openxmlformats.wordprocessingml.document"), UTType("org.openxmlformats.spreadsheetml.sheet")].compactMap { $0 }

    enum Failure: LocalizedError {
        case unreadable, oldWord, nothing
        var errorDescription: String? {
            switch self {
            case .unreadable: return Lang.t("This file could not be opened.")
            case .oldWord: return Lang.t("This is an old Word file (.doc). Save it as .docx or PDF and try again.")
            case .nothing: return Lang.t("No timetable was found in this file. Try the PDF or Word version, or use “Read it with ChatGPT” below.")
            }
        }
    }

    static func read(data: Data, fileName: String, today: String, lecturers: [String: String]) async throws -> ScheduleDraft {
        try await Task.detached(priority: .userInitiated) {
            if data.prefix(4) == Data([0xD0, 0xCF, 0x11, 0xE0]) { throw Failure.oldWord }
            do {
                if data.prefix(5) == Data("%PDF-".utf8) {
                    guard let pdf = PDFDocument(data: data) else { throw Failure.unreadable }
                    return try pages(of: pdf, fileName: fileName, today: today, lecturers: lecturers)
                }
                if let image = UIImage(data: data) { return try picture(image, fileName: fileName, today: today, lecturers: lecturers) }
                return try ScheduleReader.read(data: data, fileName: fileName, today: today, lecturers: lecturers)
            } catch is ScheduleReader.ReadError { throw Failure.nothing }
        }.value
    }

    // MARK: PDF

    static func pages(of pdf: PDFDocument, fileName: String, today: String, lecturers: [String: String]) throws -> ScheduleDraft {
        var grids: [Grid] = [], text = ""
        for i in 0..<min(pdf.pageCount, 40) {
            guard let page = pdf.page(at: i) else { continue }
            let box = page.bounds(for: .cropBox), t = page.transform(for: .cropBox)
            let size = CGRect(origin: .zero, size: box.size).applying(t).standardized.size
            guard size.width > 50, size.height > 50 else { continue }
            var words = words(on: page, transform: t, height: size.height)
            let scale = min(3, 2000 / max(size.width, size.height))
            var gray: GrayImage?
            if words.count < 12 {
                // a scan: read the picture instead
                if let cg = render(page, size: size, scale: scale, gray: false) {
                    words = recognise(cg, scale: scale)
                    gray = grayscale(cg, scale: scale)
                }
            } else if let cg = render(page, size: size, scale: scale, gray: true) {
                gray = grayscale(cg, scale: scale)
                if let g = gray { words = PageGrid.tighten(words, to: g) }
            }
            grids += PageGrid.grids(words: words, image: gray, pageHeight: Double(size.height), firstID: i * 100_000)
            text += PageGrid.lines(words) + "\n"
        }
        var r = ScheduleReader(today: today, fileName: fileName, lecturers: lecturers)
        return try r.read(grids: grids, text: text)
    }

    static func words(on page: PDFPage, transform t: CGAffineTransform, height: CGFloat) -> [PageWord] {
        guard let s = page.string else { return [] }
        let ns = s as NSString
        var out: [PageWord] = [], start = -1
        func flush(_ end: Int) {
            guard start >= 0 else { return }
            let range = NSRange(location: start, length: end - start)
            start = -1
            guard let sel = page.selection(for: range) else { return }
            let r = sel.bounds(for: page).applying(t).standardized
            guard r.width > 0.5, r.height > 0.5 else { return }
            out.append(PageWord(text: ns.substring(with: range), x0: Double(r.minX), y0: Double(height - r.maxY), x1: Double(r.maxX), y1: Double(height - r.minY)))
        }
        for i in 0..<ns.length {
            let c = ns.character(at: i)
            let space = c == 32 || c == 9 || c == 10 || c == 13 || c == 0xA0 || c == 0x2028 || c == 0x2029
            if space { flush(i) } else if start < 0 { start = i }
        }
        flush(ns.length)
        return out
    }

    private static func render(_ page: PDFPage, size: CGSize, scale: CGFloat, gray: Bool) -> CGImage? {
        let w = Int(size.width * scale), h = Int(size.height * scale)
        let space = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB()
        let info = gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info) else { return nil }
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: scale, y: scale)
        page.draw(with: .cropBox, to: ctx)
        return ctx.makeImage()
    }

    // MARK: Pictures

    static func picture(_ image: UIImage, fileName: String, today: String, lecturers: [String: String]) throws -> ScheduleDraft {
        // upright, and not larger than needed
        let longest = max(image.size.width, image.size.height) * image.scale
        let k = min(1, 2600 / max(1, longest))
        let size = CGSize(width: image.size.width * image.scale * k, height: image.size.height * image.scale * k)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let up = UIGraphicsImageRenderer(size: size, format: format).image { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cg = up.cgImage else { throw Failure.unreadable }
        let scale: CGFloat = max(1.2, CGFloat(cg.width) / 900)
        let words = recognise(cg, scale: scale)
        let grids = PageGrid.grids(words: words, image: grayscale(cg, scale: scale), pageHeight: Double(CGFloat(cg.height) / scale))
        var r = ScheduleReader(today: today, fileName: fileName, lecturers: lecturers)
        return try r.read(grids: grids, text: PageGrid.lines(words))
    }

    /// Text in a picture, word by word (Apple's on-device reader; nothing leaves the iPad).
    static func recognise(_ cg: CGImage, scale: CGFloat) -> [PageWord] {
        let q = VNRecognizeTextRequest()
        q.recognitionLevel = .accurate
        q.usesLanguageCorrection = true
        q.recognitionLanguages = ["en-US", "tr-TR"]
        if #available(iOS 16.0, *) { q.revision = VNRecognizeTextRequestRevision3 }
        if let known = try? q.supportedRecognitionLanguages(), !known.contains("tr-TR") { q.recognitionLanguages = ["en-US"] }
        try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([q])
        let w = CGFloat(cg.width) / scale, h = CGFloat(cg.height) / scale
        var out: [PageWord] = []
        for o in q.results ?? [] {
            guard let c = o.topCandidates(1).first else { continue }
            let s = c.string
            var i = s.startIndex
            while i < s.endIndex {
                if s[i] == " " { i = s.index(after: i); continue }
                let end = s[i...].firstIndex(of: " ") ?? s.endIndex
                let box = ((try? c.boundingBox(for: i..<end))?.boundingBox) ?? o.boundingBox
                out.append(PageWord(text: String(s[i..<end]), x0: Double(box.minX * w), y0: Double((1 - box.maxY) * h), x1: Double(box.maxX * w), y1: Double((1 - box.minY) * h)))
                i = end
            }
        }
        return out
    }

    static func grayscale(_ cg: CGImage, scale: CGFloat) -> GrayImage? {
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 255, count: w * h)
        let ok = px.withUnsafeMutableBytes { b -> Bool in
            guard let ctx = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? GrayImage(width: w, height: h, pixels: px, scale: Double(scale)) : nil
    }
}

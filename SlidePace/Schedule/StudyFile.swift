import Foundation
import PDFKit
import UniformTypeIdentifiers

/// A lecture as a file on the iPad: its name, and how many slides are in it. Nothing of it is kept or sent anywhere.
struct StudyFile {
    var name: String
    var pages: Int?

    static var types: [UTType] { [.pdf, .presentation] + ["pptx", "ppt"].compactMap { UTType(filenameExtension: $0) } }

    static func read(_ url: URL) -> StudyFile? {
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        let name = url.deletingPathExtension().lastPathComponent.trimmed
        guard !name.isEmpty else { return nil }
        return StudyFile(name: name, pages: count(url))
    }

    static func count(_ url: URL) -> Int? {
        let n: Int
        switch url.pathExtension.lowercased() {
        case "pdf": n = PDFDocument(url: url)?.pageCount ?? 0
        case "pptx":
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 250_000_000, let d = try? Data(contentsOf: url), let zip = ZipArchive(d) else { return nil }
            n = zip.names.filter { $0.range(of: #"^ppt/slides/slide\d+\.xml$"#, options: .regularExpression) != nil }.count
        default: return nil
        }
        return n > 0 ? n : nil
    }
}

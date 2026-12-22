import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// One cell of a table. Merged cells share the same id, so a two-hour lecture is read once.
struct GridCell: Equatable {
    var text: String
    var id: Int
}

/// A table taken from a document, plus the text written above it.
struct Grid {
    var rows: [[GridCell]]
    var before = ""
    var columns: Int { rows.map(\.count).max() ?? 0 }
    func cell(_ r: Int, _ c: Int) -> GridCell { r < rows.count && c < rows[r].count ? rows[r][c] : GridCell(text: "", id: -1) }
}

enum DocumentGrids {
    /// Word (.docx)
    static func docx(_ data: Data) -> (grids: [Grid], text: String)? {
        guard let zip = ZipArchive(data), let xml = zip.file("word/document.xml") else { return nil }
        let d = WordReader()
        let p = XMLParser(data: xml)
        p.delegate = d
        guard p.parse() || !d.grids.isEmpty else { return nil }
        var header = ""
        for n in zip.names where n.hasPrefix("word/header") {
            if let h = zip.file(n) { let r = WordReader(); let q = XMLParser(data: h); q.delegate = r; _ = q.parse(); header += r.allText + "\n" }
        }
        return (d.grids, header + d.allText)
    }

    /// Excel (.xlsx): one table per sheet.
    static func xlsx(_ data: Data) -> (grids: [Grid], text: String)? {
        guard let zip = ZipArchive(data) else { return nil }
        var shared: [String] = []
        if let s = zip.file("xl/sharedStrings.xml") {
            let r = SharedStrings(); let p = XMLParser(data: s); p.delegate = r; _ = p.parse(); shared = r.items
        }
        var dateStyles = Set<Int>()
        if let s = zip.file("xl/styles.xml") {
            let r = StyleReader(); let p = XMLParser(data: s); p.delegate = r; _ = p.parse(); dateStyles = r.dateStyles
        }
        let sheets = zip.names.filter { $0.hasPrefix("xl/worksheets/sheet") && $0.hasSuffix(".xml") }
            .sorted { (Int($0.filter(\.isNumber)) ?? 0) < (Int($1.filter(\.isNumber)) ?? 0) }
        guard !sheets.isEmpty else { return nil }
        var grids: [Grid] = [], text = ""
        for n in sheets {
            guard let s = zip.file(n) else { continue }
            let r = SheetReader(shared: shared, dateStyles: dateStyles)
            let p = XMLParser(data: s); p.delegate = r; _ = p.parse()
            let g = r.grid()
            grids.append(g)
            var seen = Set<Int>()
            text += g.rows.map { $0.filter { !$0.text.isEmpty && seen.insert($0.id).inserted }.map(\.text).joined(separator: " | ") }.joined(separator: "\n") + "\n"
        }
        return (grids, text)
    }

    static func csv(_ text: String) -> Grid {
        let delimiter: Character = {
            let head = text.prefix(2000)
            return [",", ";", "\t"].max { a, b in head.filter { $0 == a }.count < head.filter { $0 == b }.count } ?? ","
        }()
        var rows: [[GridCell]] = [], row: [GridCell] = [], cur = "", quoted = false, id = 0
        func endCell() { row.append(GridCell(text: cur.trimmingCharacters(in: .whitespacesAndNewlines), id: id)); id += 1; cur = "" }
        var it = Array(text)[...]
        while let ch = it.popFirst() {
            if quoted {
                if ch == "\"" { if it.first == "\"" { cur.append("\""); it.removeFirst() } else { quoted = false } } else { cur.append(ch) }
            } else if ch == "\"" { quoted = true } else if ch == delimiter { endCell() } else if ch == "\n" || ch == "\r\n" || ch == "\r" { endCell(); rows.append(row); row = [] } else { cur.append(ch) }
        }
        if !cur.isEmpty || !row.isEmpty { endCell(); rows.append(row) }
        return Grid(rows: rows.filter { $0.contains { !$0.text.isEmpty } })
    }
}

/// Reads tables out of word/document.xml, keeping merged cells merged.
private final class WordReader: NSObject, XMLParserDelegate {
    private struct Table {
        var rows: [[GridCell]] = []
        var row: [GridCell] = []
        var text = ""
        var span = 1
        var continues = false
        var before = ""
    }
    var grids: [Grid] = []
    var allText = ""
    private var stack: [Table] = []
    private var inText = false, skip = 0, nextID = 0, para = ""
    private var recent = ""

    private func add(_ s: String) { if stack.isEmpty { para += s } else { stack[stack.count - 1].text += s } }

    func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String]) {
        switch e {
        case "mc:Fallback": skip += 1
        case _ where skip > 0: break
        case "w:tbl": var t = Table(); t.before = recent; recent = ""; stack.append(t)
        case "w:tr": if !stack.isEmpty { stack[stack.count - 1].row = [] }
        case "w:gridBefore": if !stack.isEmpty, let n = Int(a["w:val"] ?? "") { for _ in 0..<min(n, 40) { stack[stack.count - 1].row.append(GridCell(text: "", id: -1)) } }
        case "w:tc": if !stack.isEmpty { stack[stack.count - 1].text = ""; stack[stack.count - 1].span = 1; stack[stack.count - 1].continues = false }
        case "w:gridSpan": if !stack.isEmpty { stack[stack.count - 1].span = max(1, min(40, Int(a["w:val"] ?? "") ?? 1)) }
        case "w:vMerge": if !stack.isEmpty { stack[stack.count - 1].continues = (a["w:val"] ?? "continue") != "restart" }
        case "w:t": inText = true
        case "w:tab": add(" ")
        case "w:br", "w:cr": add("\n")
        case "w:noBreakHyphen": add("-")
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters s: String) { if inText && skip == 0 { add(s) } }

    func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName q: String?) {
        if e == "mc:Fallback" { skip -= 1; return }
        guard skip == 0 else { return }
        switch e {
        case "w:t": inText = false
        case "w:p":
            if stack.isEmpty { allText += para + "\n"; if !para.trimmingCharacters(in: .whitespaces).isEmpty { recent += para + "\n" }; para = "" } else { stack[stack.count - 1].text += "\n" }
        case "w:tc":
            guard !stack.isEmpty else { return }
            let i = stack.count - 1
            let col = stack[i].row.count
            var cell = GridCell(text: WordReader.clean(stack[i].text), id: nextID)
            nextID += 1
            if stack[i].continues, let above = stack[i].rows.last, col < above.count { cell = above[col] }
            for _ in 0..<stack[i].span { stack[i].row.append(cell) }
        case "w:tr": if !stack.isEmpty { stack[stack.count - 1].rows.append(stack[stack.count - 1].row) }
        case "w:tbl":
            guard let t = stack.popLast() else { return }
            let g = Grid(rows: t.rows, before: t.before)
            grids.append(g)
            let flat = t.rows.map { r in var seen = Set<Int>(); return r.filter { seen.insert($0.id).inserted }.map(\.text).joined(separator: " | ") }.joined(separator: "\n")
            if stack.isEmpty { allText += flat + "\n" } else { stack[stack.count - 1].text += flat }
        default: break
        }
    }

    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{00A0}", with: " ").components(separatedBy: "\n")
            .map { $0.split(separator: " ").joined(separator: " ") }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

private final class SharedStrings: NSObject, XMLParserDelegate {
    var items: [String] = []
    private var cur = "", inT = false, phonetic = false
    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String]) {
        if e == "si" { cur = "" } else if e == "t" { inT = true } else if e == "rPh" { phonetic = true }
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { if inT && !phonetic { cur += s } }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName q: String?) {
        if e == "si" { items.append(cur) } else if e == "t" { inT = false } else if e == "rPh" { phonetic = false }
    }
}

private final class StyleReader: NSObject, XMLParserDelegate {
    var dateStyles = Set<Int>()
    private var formats: [Int: String] = [:], inXfs = false, index = 0
    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String]) {
        if e == "numFmt", let id = Int(a["numFmtId"] ?? "") { formats[id] = a["formatCode"] ?? "" }
        if e == "cellXfs" { inXfs = true }
        if e == "xf" && inXfs {
            let id = Int(a["numFmtId"] ?? "") ?? 0
            let f = (formats[id] ?? "").lowercased()
            if (14...17).contains(id) || id == 22 || (f.contains("d") && f.contains("m")) || f.contains("yy") { dateStyles.insert(index) }
            index += 1
        }
    }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName q: String?) { if e == "cellXfs" { inXfs = false } }
}

private final class SheetReader: NSObject, XMLParserDelegate {
    private let shared: [String], dateStyles: Set<Int>
    private var cells: [Int: [Int: String]] = [:], merges: [(Int, Int, Int, Int)] = []
    private var ref = (0, 0), type = "", style = 0, value = "", inV = false
    init(shared: [String], dateStyles: Set<Int>) { self.shared = shared; self.dateStyles = dateStyles }

    static func position(_ s: String) -> (Int, Int) {
        var c = 0, r = 0
        for ch in s.unicodeScalars { if ch.value >= 65 && ch.value <= 90 { c = c * 26 + Int(ch.value) - 64 } else if ch.value >= 48 && ch.value <= 57 { r = r * 10 + Int(ch.value) - 48 } }
        return (max(0, r - 1), max(0, c - 1))
    }
    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String]) {
        switch e {
        case "c": ref = SheetReader.position(a["r"] ?? "A1"); type = a["t"] ?? ""; style = Int(a["s"] ?? "") ?? 0; value = ""
        case "v", "t": inV = true
        case "mergeCell":
            let parts = (a["ref"] ?? "").split(separator: ":").map { SheetReader.position(String($0)) }
            if parts.count == 2 { merges.append((parts[0].0, parts[0].1, parts[1].0, parts[1].1)) }
        default: break
        }
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { if inV { value += s } }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName q: String?) {
        if e == "v" || e == "t" { inV = false }
        guard e == "c", ref.0 < 3000, ref.1 < 200 else { return }
        var s = value
        if type == "s" { s = Int(value).flatMap { $0 >= 0 && $0 < shared.count ? shared[$0] : nil } ?? "" } else if type.isEmpty || type == "n", dateStyles.contains(style), let n = Double(value), n > 20000, n < 80000 {
            s = ScheduleDates.stamp(Date(timeIntervalSince1970: (n.rounded(.down) - 25569) * 86400 + 43200), utc: true)
        }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.isEmpty { cells[ref.0, default: [:]][ref.1] = s }
    }
    func grid() -> Grid {
        let maxR = cells.keys.max() ?? -1, maxC = cells.values.compactMap { $0.keys.max() }.max() ?? -1
        guard maxR >= 0, maxC >= 0 else { return Grid(rows: []) }
        var rows = (0...maxR).map { r in (0...maxC).map { c in GridCell(text: cells[r]?[c] ?? "", id: r * 1000 + c) } }
        for m in merges where m.0 <= maxR && m.1 <= maxC {
            let top = rows[m.0][m.1]
            for r in m.0...min(m.2, maxR) { for c in m.1...min(m.3, maxC) { rows[r][c] = top } }
        }
        return Grid(rows: rows)
    }
}

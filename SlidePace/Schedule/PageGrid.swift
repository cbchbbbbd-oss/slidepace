import Foundation

/// A piece of text on a page. Origin at the top left, in points or pixels.
struct PageWord: Equatable {
    var text: String
    var x0: Double, y0: Double, x1: Double, y1: Double
    var cx: Double { (x0 + x1) / 2 }
    var cy: Double { (y0 + y1) / 2 }
    var height: Double { y1 - y0 }
}

/// The page as a grey picture, used to see where a table's lines are.
struct GrayImage {
    let width: Int, height: Int
    let pixels: [UInt8]
    /// Pixels per page unit.
    var scale: Double = 1

    private func v(_ x: Int, _ y: Int) -> Int { x >= 0 && y >= 0 && x < width && y < height ? Int(pixels[y * width + x]) : 255 }

    /// How much of the stretch x0…x1 has a thin horizontal line at height y (0…1).
    func horizontal(_ y: Double, _ x0: Double, _ x1: Double) -> Double {
        let py = Int((y * scale).rounded()), a = Int(x0 * scale), b = Int(x1 * scale)
        guard b > a + 4 else { return 0 }
        var hit = 0, n = 0
        for x in stride(from: a, through: b, by: max(1, (b - a) / 160)) {
            n += 1
            let c = v(x, py), d = max(3, Int(2.2 * scale))
            if (v(x, py - d) - c > 14 && v(x, py + d) - c > 14) || (c < 90 && v(x, py - d) > 130 && v(x, py + d) > 130) { hit += 1 }
        }
        return Double(hit) / Double(n)
    }

    func vertical(_ x: Double, _ y0: Double, _ y1: Double) -> Double {
        let px = Int((x * scale).rounded()), a = Int(y0 * scale), b = Int(y1 * scale)
        guard b > a + 4 else { return 0 }
        var hit = 0, n = 0
        for y in stride(from: a, through: b, by: max(1, (b - a) / 160)) {
            n += 1
            let c = v(px, y), d = max(3, Int(2.2 * scale))
            if (v(px - d, y) - c > 14 && v(px + d, y) - c > 14) || (c < 90 && v(px - d, y) > 130 && v(px + d, y) > 130) { hit += 1 }
        }
        return Double(hit) / Double(n)
    }

    /// Top and bottom of the writing around the middle of a box.
    func ink(x0: Double, x1: Double, y0: Double, y1: Double) -> (Double, Double)? {
        let a = Int(x0 * scale), b = Int(x1 * scale), top = Int(y0 * scale), bottom = Int(y1 * scale), mid = (top + bottom) / 2
        guard b > a + 2, bottom > top + 4 else { return nil }
        let paper = v(a - 1, mid)
        func written(_ y: Int) -> Bool {
            var n = 0
            for x in a...b where abs(v(x, y) - paper) > 40 { n += 1 }
            return n > 0 && n * 10 < (b - a + 1) * 9      // a full row is a line of the table, not writing
        }
        let gap = max(1, (bottom - top) / 12)               // the dot of an i
        guard let start = (0...(bottom - top) / 3).lazy.flatMap({ [mid - $0, mid + $0] }).first(where: written) else { return nil }
        var up = start, down = start
        while let y = (1...gap).lazy.map({ up - $0 }).first(where: { $0 >= top && written($0) }) { up = y }
        while let y = (1...gap).lazy.map({ down + $0 }).first(where: { $0 <= bottom && written($0) }) { down = y }
        return (Double(up) / scale, Double(down + 1) / scale)
    }

    /// Heights of the horizontal lines crossing x0…x1 between y0 and y1.
    func lines(from y0: Double, to y1: Double, x0: Double, x1: Double, minimum: Double = 0.8) -> [Double] {
        cluster(rows(y0, y1).filter { horizontal($0, x0, x1) >= minimum }, gap: 3 / scale)
    }
    func columns(from x0: Double, to x1: Double, y0: Double, y1: Double, minimum: Double = 0.8) -> [Double] {
        cluster(rows(x0, x1).filter { vertical($0, y0, y1) >= minimum }, gap: 3 / scale)
    }
    /// Every pixel row (or column) between two places, none skipped by rounding.
    func rows(_ a: Double, _ b: Double) -> [Double] {
        let i = Int((a * scale).rounded()), j = Int((b * scale).rounded())
        return i <= j ? (i...j).map { Double($0) / scale } : []
    }
    private func cluster(_ v: [Double], gap: Double) -> [Double] {
        var out: [Double] = [], cur: [Double] = []
        for x in v { if let l = cur.last, x - l > gap { out.append(cur.reduce(0, +) / Double(cur.count)); cur = [] }; cur.append(x) }
        if !cur.isEmpty { out.append(cur.reduce(0, +) / Double(cur.count)) }
        return out
    }
}

/// Rebuilds a timetable from where the words sit on the page (PDF text, or text read from a photo).
enum PageGrid {
    /// Words on one line that belong together.
    static func runs(_ words: [PageWord]) -> [PageWord] {
        var out: [PageWord] = []
        for w in words.sorted(by: { abs($0.cy - $1.cy) > min($0.height, $1.height) * 0.5 ? $0.cy < $1.cy : $0.x0 < $1.x0 }) {
            if var l = out.last, abs(l.cy - w.cy) < max(l.height, w.height) * 0.5, w.x0 - l.x1 < max(l.height, w.height) * 0.75, w.x0 >= l.x0 {
                l.text += " " + w.text; l.x1 = max(l.x1, w.x1); l.y0 = min(l.y0, w.y0); l.y1 = max(l.y1, w.y1)
                out[out.count - 1] = l
            } else { out.append(w) }
        }
        return out
    }

    /// The iPad reports a word's box with room above and below it, enough to touch the table's lines.
    /// This pulls each box in to the ink that is really on the page.
    static func tighten(_ words: [PageWord], to image: GrayImage) -> [PageWord] {
        words.map { w in
            guard let (y0, y1) = image.ink(x0: w.x0, x1: w.x1, y0: w.y0, y1: w.y1), y1 - y0 > w.height * 0.3 else { return w }
            var t = w
            t.y0 = y0; t.y1 = y1
            return t
        }
    }

    static func grids(words: [PageWord], image: GrayImage?, pageHeight: Double, firstID: Int = 0) -> [Grid] {
        let all = runs(words)
        let folded = all.map { ScheduleDates.fold($0.text) }
        let isTime = folded.map { f in f.count < 26 && !ScheduleDates.times(in: f).isEmpty }
        let isDay = folded.map { f in f.count < 40 && (!ScheduleDates.dates(in: f).isEmpty || !ScheduleDates.weekday(in: f).isEmpty) && ScheduleDates.times(in: f).isEmpty }
        // header rows: two or more days side by side, with hours underneath on the left
        var headers: [(y0: Double, y1: Double, items: [PageWord])] = []
        for i in all.indices where isDay[i] {
            let w = all[i]
            if let k = headers.firstIndex(where: { abs(($0.y0 + $0.y1) / 2 - w.cy) < max(w.height, 6) * 2.4 }) {
                headers[k].items.append(w); headers[k].y0 = min(headers[k].y0, w.y0); headers[k].y1 = max(headers[k].y1, w.y1)
            } else { headers.append((w.y0, w.y1, [w])) }
        }
        headers = headers.filter { h in columnCentres(h.items).count >= 3 }.sorted { $0.y0 < $1.y0 }
        var out: [Grid] = [], id = firstID
        for (n, h) in headers.enumerated() {
            let limit = n + 1 < headers.count ? headers[n + 1].y0 - 2 : pageHeight
            var centres = columnCentres(h.items)
            let left = centres[0] - (centres[1] - centres[0]) * 0.5
            var times = all.indices.filter { isTime[$0] && all[$0].cx < left && all[$0].y0 > h.y0 && all[$0].y1 < limit }.map { all[$0] }.sorted { $0.cy < $1.cy }
            // "08.30-09.20" may be written on two lines
            var merged: [PageWord] = []
            for t in times { if let l = merged.last, t.y0 - l.y1 < t.height * 0.7, ScheduleDates.times(in: ScheduleDates.fold(l.text)).first?.end == nil { merged[merged.count - 1] = PageWord(text: l.text.trimmingCharacters(in: CharacterSet(charactersIn: " -–")) + " - " + t.text, x0: min(l.x0, t.x0), y0: l.y0, x1: max(l.x1, t.x1), y1: t.y1) } else { merged.append(t) } }
            times = merged
            guard times.count >= 2 else { continue }
            let tx0 = times.map(\.x0).min()!, tx1 = times.map(\.x1).max()!
            let step = (centres.last! - centres[0]) / Double(centres.count - 1)
            // column edges: a drawn line between two headings, or half way
            var edges: [Double] = []
            let headY0 = h.y0 - 1, headY1 = times[0].y0 - 1
            func columnLine(_ a: Double, _ b: Double) -> Double? { image?.columns(from: a, to: b, y0: headY0, y1: max(headY1, headY0 + 8), minimum: 0.75).min { abs($0 - (a + b) / 2) < abs($1 - (a + b) / 2) } }
            edges.append(columnLine(tx1, centres[0] - step * 0.15) ?? max(tx1 + 1, centres[0] - step * 0.5))
            for i in 1..<centres.count { edges.append(columnLine(centres[i - 1] + step * 0.12, centres[i] - step * 0.12) ?? (centres[i - 1] + centres[i]) / 2) }
            edges.append(columnLine(centres.last! + step * 0.12, centres.last! + step * 0.85) ?? centres.last! + step * 0.52)
            let nColumns = centres.count
            // text pushed to the left with no lines drawn: columns start where their headings start
            let starts = columnStarts(h.items)
            if image == nil, starts.count == nColumns,
               starts.filter({ s in words.filter { $0.cy > h.y1 && $0.cy < limit && abs($0.x0 - s) < 2 }.count >= 3 }).count * 5 >= nColumns * 4 {
                edges = starts.map { $0 - 3 } + [starts.last! + step - 3]
            }
            centres = (0..<centres.count).map { (edges[$0] + edges[$0 + 1]) / 2 }
            // row edges from the lines in the hours column
            let rowH = times.count > 1 ? (times.last!.cy - times[0].cy) / Double(times.count - 1) : 40
            var ys: [Double] = [], drawn = false
            if let image {
                ys = image.lines(from: max(0, h.y0 - 4), to: min(limit, pageHeight), x0: tx0 + 1, x1: tx1 - 1, minimum: 0.85).filter { y in !times.contains { abs(y - $0.cy) < $0.height * 0.3 } }
                // every pair of hours needs a line between them, otherwise the lines are not the table's
                let between = zip(times, times.dropFirst()).filter { a, b in ys.contains { $0 > a.cy && $0 < b.cy } }.count
                drawn = between >= times.count - 1 - (times.count / 3)
                // a low row can hide its line behind the hours: look for it across the page, else split half way
                if drawn {
                    for (a, b) in zip(times, times.dropFirst()) where !ys.contains(where: { $0 > a.cy && $0 < b.cy }) {
                        let inside = image.rows(a.cy + a.height * 0.3, b.cy - b.height * 0.3)
                        let best = inside.map { y in (y, (0..<nColumns).map { image.horizontal(y, edges[$0] + step * 0.06, edges[$0 + 1] - step * 0.06) }.reduce(0, +) / Double(nColumns)) }.max { $0.1 < $1.1 }
                        if let best, best.1 >= 0.4 { ys.append(best.0) } else { ys.append((a.cy + b.cy) / 2) }
                    }
                    ys.sort()
                }
            }
            if !drawn {
                // no lines: are the hours written at the top of their row, or in the middle?
                let body = words.filter { $0.cx > edges[0] && $0.cx < edges[nColumns] }
                let top = body.filter { $0.y0 > h.y1 - 1 }.map(\.y0).min() ?? 0
                if abs(top - times[0].y0) < times[0].height * 0.6 {
                    ys = times.map { $0.y0 - $0.height * 0.25 } + [times.last!.y0 + rowH]
                } else {
                    ys = [times[0].cy - (times[1].cy - times[0].cy) / 2]
                    for (a, b) in zip(times, times.dropFirst()) { ys.append((a.cy + b.cy) / 2) }
                    ys.append(times.last!.cy + rowH / 2)
                }
            } else {
                ys = ys.filter { $0 > h.y1 - 2 }
                if let f = ys.first, f > times[0].cy { ys.insert((h.y1 + times[0].y0) / 2, at: 0) }
                if ys.last! < times.last!.cy { ys.append(times.last!.cy + rowH / 2) }
                // a gap below the table ends it
                if let i = ys.indices.dropFirst().first(where: { ys[$0] - ys[$0 - 1] > rowH * 2.6 && ys[$0 - 1] > times.last!.cy }) { ys = Array(ys[..<i]) }
            }
            guard ys.count >= 3 else { continue }
            let nR = ys.count - 1, nC = centres.count
            // cells without a line between them are one cell
            var ids = (0..<nR).map { r in (0..<nC).map { c in id + r * nC + c } }
            id += nR * nC + 1
            if drawn, let image {
                func line(_ y: Double, _ c: Int) -> Bool {
                    // the line can sit a pixel or two off where the hours column has it
                    for k in -4...4 where image.horizontal(y + Double(k) / image.scale, edges[c] + step * 0.06, edges[c + 1] - step * 0.06) >= 0.45 { return true }
                    return false
                }
                func text(_ r: Int, _ c: Int) -> String { lines(words.filter { $0.cy > ys[r] && $0.cy < ys[r + 1] && $0.cx > edges[c] && $0.cx < edges[c + 1] }) }
                for c in 0..<nC { for r in 1..<nR where !line(ys[r], c) && !ScheduleReader.isBreak(text(r - 1, c)) { ids[r][c] = ids[r - 1][c] } }
            }
            var texts: [Int: [PageWord]] = [:]
            for w in words where w.cy > ys[0] && w.cy < ys[nR] && w.cx > edges[0] && w.cx < edges[nC] {
                guard let r = (0..<nR).first(where: { w.cy < ys[$0 + 1] }), let c = (0..<nC).first(where: { w.cx < edges[$0 + 1] }) else { continue }
                texts[ids[r][c], default: []].append(w)
            }
            var rows: [[GridCell]] = []
            rows.append([GridCell(text: "", id: -1)] + (0..<nC).map { c in
                id += 1
                return GridCell(text: h.items.filter { $0.cx > edges[c] && $0.cx < edges[c + 1] }.sorted { $0.cy < $1.cy }.map(\.text).joined(separator: "\n"), id: id)
            })
            for r in 0..<nR {
                id += 1
                let hours = times.filter { $0.cy > ys[r] && $0.cy < ys[r + 1] }.map(\.text).joined(separator: " ")
                rows.append([GridCell(text: hours, id: id)] + (0..<nC).map { c in GridCell(text: lines(texts[ids[r][c]] ?? []), id: ids[r][c]) })
            }
            let above = all.filter { $0.y1 <= h.y0 + 1 && (n == 0 || $0.y0 > headers[n - 1].y1) }.map(\.text).joined(separator: "\n")
            out.append(Grid(rows: rows, before: above))
        }
        return out
    }

    private static func columnCentres(_ items: [PageWord]) -> [Double] {
        var groups: [[PageWord]] = []
        for w in items.sorted(by: { $0.cx < $1.cx }) {
            if let l = groups.last, let a = l.last, w.x0 < a.x1 + 3 || abs(w.cx - a.cx) < 12 { groups[groups.count - 1].append(w) } else { groups.append([w]) }
        }
        return groups.map { g in g.map(\.cx).reduce(0, +) / Double(g.count) }
    }

    private static func columnStarts(_ items: [PageWord]) -> [Double] {
        var out: [Double] = []
        for w in items.sorted(by: { $0.x0 < $1.x0 }) { if let l = out.last, w.x0 - l < 14 { continue }; out.append(w.x0) }
        return out
    }

    /// Words of one cell put back into lines, top to bottom.
    static func lines(_ words: [PageWord]) -> String {
        var rows: [[PageWord]] = []
        for w in words.sorted(by: { $0.cy < $1.cy }) {
            if let l = rows.last, let ref = l.first, abs(ref.cy - w.cy) < max(ref.height, w.height) * 0.5 { rows[rows.count - 1].append(w) } else { rows.append([w]) }
        }
        return rows.map { $0.sorted { $0.x0 < $1.x0 }.map(\.text).joined(separator: " ") }.joined(separator: "\n")
    }
}

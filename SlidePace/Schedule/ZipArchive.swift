import Foundation

/// A small reader for zip files (Word and Excel files are zips). Written here so nothing outside the app is needed.
struct ZipArchive {
    private let bytes: [UInt8]
    private var entries: [String: (offset: Int, packed: Int, size: Int, method: Int)] = [:]
    var names: [String] { entries.keys.sorted() }

    init?(_ data: Data) {
        bytes = [UInt8](data)
        guard bytes.count > 22, bytes[0] == 0x50, bytes[1] == 0x4B else { return nil }
        // the directory is at the end of the file
        var end = bytes.count - 22
        let stop = max(0, bytes.count - 66_000)
        while end >= stop, !(bytes[end] == 0x50 && bytes[end + 1] == 0x4B && bytes[end + 2] == 5 && bytes[end + 3] == 6) { end -= 1 }
        guard end >= stop else { return nil }
        let count = u16(end + 10)
        var p = u32(end + 16)
        for _ in 0..<count {
            guard p + 46 <= bytes.count, u32(p) == 0x0201_4B50 else { break }
            let method = u16(p + 10), packed = u32(p + 20), size = u32(p + 24)
            let n = u16(p + 28), extra = u16(p + 30), comment = u16(p + 32), local = u32(p + 42)
            guard p + 46 + n <= bytes.count else { break }
            let name = String(decoding: bytes[(p + 46)..<(p + 46 + n)], as: UTF8.self)
            entries[name] = (local, packed, size, method)
            p += 46 + n + extra + comment
        }
        if entries.isEmpty { return nil }
    }

    func file(_ name: String) -> Data? {
        guard let e = entries[name], e.offset + 30 <= bytes.count, u32(e.offset) == 0x0403_4B50, e.size < 200_000_000 else { return nil }
        let start = e.offset + 30 + u16(e.offset + 26) + u16(e.offset + 28)
        guard start + e.packed <= bytes.count else { return nil }
        if e.method == 0 { return Data(bytes[start..<(start + e.packed)]) }
        guard e.method == 8 else { return nil }
        return Inflate(bytes, start, start + e.packed).run(limit: e.size).map { Data($0) }
    }

    private func u16(_ i: Int) -> Int { i + 1 < bytes.count ? Int(bytes[i]) | Int(bytes[i + 1]) << 8 : 0 }
    private func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
}

/// Raw DEFLATE (RFC 1951).
private struct Inflate {
    let src: [UInt8]
    var pos: Int
    let end: Int
    var bitBuffer: UInt32 = 0
    var bitCount = 0

    init(_ s: [UInt8], _ from: Int, _ to: Int) { src = s; pos = from; end = to }

    private struct Tree {
        var counts = [Int](repeating: 0, count: 16)
        var symbols: [Int] = []
        init(_ lengths: [Int]) {
            for l in lengths { counts[l] += 1 }
            counts[0] = 0
            var offsets = [Int](repeating: 0, count: 16)
            for i in 1..<16 { offsets[i] = offsets[i - 1] + counts[i - 1] }
            symbols = [Int](repeating: 0, count: lengths.count)
            for (s, l) in lengths.enumerated() where l > 0 { symbols[offsets[l]] = s; offsets[l] += 1 }
        }
    }

    private static let lenBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    private static let lenExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    private static let distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    private static let distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    private static let fixedLit = Tree((0..<288).map { $0 < 144 ? 8 : $0 < 256 ? 9 : $0 < 280 ? 7 : 8 })
    private static let fixedDist = Tree([Int](repeating: 5, count: 30))

    private mutating func bits(_ n: Int) -> Int? {
        while bitCount < n {
            guard pos < end else { return nil }
            bitBuffer |= UInt32(src[pos]) << UInt32(bitCount)
            pos += 1
            bitCount += 8
        }
        let v = Int(bitBuffer & ((1 << UInt32(n)) - 1))
        bitBuffer >>= UInt32(n)
        bitCount -= n
        return v
    }

    private mutating func symbol(_ t: Tree) -> Int? {
        var code = 0, first = 0, index = 0
        for len in 1..<16 {
            guard let b = bits(1) else { return nil }
            code |= b
            let c = t.counts[len]
            if code - c < first { return t.symbols[index + (code - first)] }
            index += c
            first = (first + c) << 1
            code <<= 1
        }
        return nil
    }

    func run(limit: Int) -> [UInt8]? { var me = self; return me.decode(limit) }

    private mutating func decode(_ limit: Int) -> [UInt8]? {
        var out: [UInt8] = []
        out.reserveCapacity(limit)
        while true {
            guard let last = bits(1), let type = bits(2) else { return nil }
            if type == 0 {
                bitBuffer = 0; bitCount = 0
                guard pos + 4 <= end else { return nil }
                let n = Int(src[pos]) | Int(src[pos + 1]) << 8
                pos += 4
                guard pos + n <= end else { return nil }
                out.append(contentsOf: src[pos..<(pos + n)])
                pos += n
            } else if type == 1 || type == 2 {
                var lit = Inflate.fixedLit, dist = Inflate.fixedDist
                if type == 2 {
                    guard let hl = bits(5), let hd = bits(5), let hc = bits(4) else { return nil }
                    let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
                    var cl = [Int](repeating: 0, count: 19)
                    for i in 0..<(hc + 4) { guard let v = bits(3) else { return nil }; cl[order[i]] = v }
                    let ct = Tree(cl)
                    var lengths: [Int] = []
                    while lengths.count < hl + 257 + hd + 1 {
                        guard let s = symbol(ct) else { return nil }
                        switch s {
                        case 0..<16: lengths.append(s)
                        case 16:
                            guard let l = lengths.last, let n = bits(2) else { return nil }
                            lengths += [Int](repeating: l, count: n + 3)
                        case 17: guard let n = bits(3) else { return nil }; lengths += [Int](repeating: 0, count: n + 3)
                        default: guard let n = bits(7) else { return nil }; lengths += [Int](repeating: 0, count: n + 11)
                        }
                    }
                    lit = Tree(Array(lengths[0..<(hl + 257)]))
                    dist = Tree(Array(lengths[(hl + 257)..<(hl + 257 + hd + 1)]))
                }
                while true {
                    guard let s = symbol(lit) else { return nil }
                    if s < 256 { out.append(UInt8(s)); continue }
                    if s == 256 { break }
                    guard s - 257 < 29, let e = bits(Inflate.lenExtra[s - 257]), let d = symbol(dist), d < 30, let de = bits(Inflate.distExtra[d]) else { return nil }
                    let len = Inflate.lenBase[s - 257] + e, back = Inflate.distBase[d] + de
                    guard back <= out.count else { return nil }
                    for _ in 0..<len { out.append(out[out.count - back]) }
                }
            } else { return nil }
            if out.count > limit + 1024 { return nil }
            if last == 1 { return out }
        }
    }
}

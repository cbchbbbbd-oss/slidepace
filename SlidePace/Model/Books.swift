import Foundation
import SwiftUI

/// A book you read beside your lectures: what stands on its card, and how it looks on the shelf.
struct Book: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var author = ""
    var pages: Int? = nil
    /// The colour of its cloth ("#1f3a5f") and the picture stamped on it, for a book without a picture of its own.
    var cloth: String? = nil
    var emblem: String? = nil
    /// Width by height of its front, so that it stands on the shelf before its picture is read.
    var ratio: Double? = nil
    var added = Date()
    var done: Date? = nil
    var rating = 0
    /// One sentence about it, once it is finished.
    var words = ""
    /// Which picture of its front, of its spine and of its back is meant. A new one gets the next number. nil: none.
    var front: Int? = nil
    var spine: Int? = nil
    var back: Int? = nil
    /// Taken off the shelf. What was read in it stays written down.
    var gone: Bool? = nil
    /// When the card was filled in last: the newer card counts.
    var changed = Date()

    var onShelf: Bool { gone != true }

    init(id: UUID = UUID(), title: String, author: String = "", pages: Int? = nil, added: Date = Date()) {
        self.id = id; self.title = title; self.author = author; self.pages = pages; self.added = added; changed = added
    }

    /// A field that a later version leaves out never makes the whole file unreadable.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        pages = try c.decodeIfPresent(Int.self, forKey: .pages)
        cloth = try c.decodeIfPresent(String.self, forKey: .cloth)
        emblem = try c.decodeIfPresent(String.self, forKey: .emblem)
        ratio = try c.decodeIfPresent(Double.self, forKey: .ratio)
        added = try c.decodeIfPresent(Date.self, forKey: .added) ?? Date()
        done = try c.decodeIfPresent(Date.self, forKey: .done)
        rating = min(5, max(0, try c.decodeIfPresent(Int.self, forKey: .rating) ?? 0))
        words = try c.decodeIfPresent(String.self, forKey: .words) ?? ""
        front = try c.decodeIfPresent(Int.self, forKey: .front)
        spine = try c.decodeIfPresent(Int.self, forKey: .spine)
        back = try c.decodeIfPresent(Int.self, forKey: .back)
        gone = try c.decodeIfPresent(Bool.self, forKey: .gone)
        changed = try c.decodeIfPresent(Date.self, forKey: .changed) ?? added
    }

    /// While you read, the clock needs a subject. This one stands for the book and is never kept among your subjects.
    var subject: Subject {
        var s = Subject(id: id, name: title, colorIndex: 7, secondsPerSlide: 300, preferredMode: .stopwatch)
        s.icon = "books"
        s.tint = cloth ?? "#7a3b1e"
        return s
    }
}

/// One time you sat down with a book. Written once, never changed and never deleted. It is kept apart from your study time.
struct Reading: Codable, Identifiable, Hashable {
    var id = UUID()
    var book: UUID
    /// The title as it was, in case the book is not there any more.
    var title: String
    var startedAt: Date
    var endedAt: Date
    var seconds: Double
    var from: Int? = nil
    var to: Int? = nil
    var note = ""
    var mode: StudyMode = .stopwatch
    var target: Int? = nil
    var pauses: [StudyPause]? = nil
}

/// What is known about a book from all the times you sat down with it.
struct BookRecord: Equatable {
    var seconds = 0.0
    var sittings = 0
    var days = 0
    /// The page you got to.
    var at: Int? = nil
    /// Pages in an hour.
    var pace: Double? = nil
    var last: Date? = nil

    init(_ l: [Reading], calendar: Calendar = AppCalendar.current) {
        seconds = l.reduce(0) { $0 + $1.seconds }
        sittings = l.count
        days = Set(l.map { calendar.startOfDay(for: $0.startedAt) }).count
        at = l.compactMap(\.to).max()
        last = l.map(\.endedAt).max()
        let known = l.compactMap { r -> (Int, Double)? in guard let a = r.from, let b = r.to, b > a, r.seconds >= 60 else { return nil }; return (b - a, r.seconds) }
        let time = known.reduce(0) { $0 + $1.1 }
        if time >= 600 { pace = Double(known.reduce(0) { $0 + $1.0 }) / (time / 3600) }
    }
    /// How long the rest of the book will take.
    func left(of pages: Int?) -> Double? {
        guard let pages, let pace, pace > 0, let at, at < pages else { return nil }
        return Double(pages - at) / pace * 3600
    }
}

extension Store {
    /// The books on the shelf, the one you read last first.
    var shelf: [Book] {
        let last = Dictionary(grouping: readings, by: \.book).mapValues { $0.map(\.endedAt).max() ?? .distantPast }
        return books.filter(\.onShelf).sorted { max(last[$0.id] ?? .distantPast, $0.added) > max(last[$1.id] ?? .distantPast, $1.added) }
    }
    /// The book you are in the middle of.
    var readingNow: Book? { shelf.first { $0.done == nil } }
    func book(_ id: UUID) -> Book? { books.first { $0.id == id } }
    func readings(of id: UUID) -> [Reading] { readings.filter { $0.book == id } }
    func record(of id: UUID) -> BookRecord { BookRecord(readings(of: id)) }

    /// Writes the card of a book: a new one, or the newer version of one that is there.
    func save(_ b: Book) {
        var b = b
        b.title = b.title.trimmed
        b.author = b.author.trimmed
        guard !b.title.isEmpty else { return }
        if let i = books.firstIndex(where: { $0.id == b.id }) { guard books[i] != b else { return }; books[i] = b } else { books.append(b) }
        books.sort { $0.added < $1.added }
        appendLines([LedgerLine(book: b)])
        save()
    }
    /// Takes it off the shelf. Its card and its hours stay in the records.
    func takeOff(_ id: UUID, now: Date = Date()) {
        guard var b = book(id), b.onShelf else { return }
        b.gone = true
        b.changed = now
        save(b)
    }

    func addReading(_ r: Reading) { addReadings([r]) }
    func addReadings(_ list: [Reading]) {
        let known = Set(readings.map(\.id))
        let fresh = list.filter { !known.contains($0.id) }
        guard !fresh.isEmpty else { return }
        readings.append(contentsOf: fresh)
        readings.sort { $0.startedAt < $1.startedAt }
        appendLines(fresh.map { LedgerLine(reading: $0) })
        save()
    }

    /// How long you read between two moments, shared out over the hours like study time.
    func readingSeconds(in i: DateInterval) -> Double {
        readings.reduce(0) { sum, r in
            let end = max(r.endedAt, r.startedAt.addingTimeInterval(1)), a = max(r.startedAt, i.start), b = min(end, i.end)
            return b > a ? sum + r.seconds * b.timeIntervalSince(a) / end.timeIntervalSince(r.startedAt) : sum
        }
    }
    func readingToday(now: Date = Date()) -> Double { readingSeconds(in: AppCalendar.current.dateInterval(of: .day, for: now)!) }

    /// Books from a backup, the laptop or Google Drive: what isn't here is added, and the newer card counts.
    func adopt(books l: [Book]) -> Int {
        var fresh: [Book] = []
        for b in l {
            if let mine = book(b.id) { if b.changed > mine.changed { fresh.append(b) } } else { fresh.append(b) }
        }
        guard !fresh.isEmpty else { return 0 }
        for b in fresh { if let i = books.firstIndex(where: { $0.id == b.id }) { books[i] = b } else { books.append(b) } }
        books.sort { $0.added < $1.added }
        appendLines(fresh.map { LedgerLine(book: $0) })
        save()
        return fresh.count
    }
}

extension Book {
    /// The number of the picture on this side; nil: there is none.
    func number(_ s: BookPictures.Side) -> Int? { switch s { case .front: return front; case .spine: return spine; case .back: return back } }
    var hasPictures: Bool { BookPictures.Side.allCases.contains { number($0) != nil } }
}

/// The pictures of your books: front, spine and back, as you cut them out.
enum BookPictures {
    static var folder: URL { URL.applicationSupportDirectory.appendingPathComponent("Books", isDirectory: true) }
    enum Side: String, CaseIterable { case front, spine, back }

    static func file(_ id: UUID, _ s: Side) -> URL { folder.appendingPathComponent("\(id.uuidString)-\(s.rawValue).jpg") }
    static func has(_ id: UUID, _ s: Side) -> Bool { FileManager.default.fileExists(atPath: file(id, s).path) }
    static func data(_ id: UUID, _ s: Side) -> Data? { try? Data(contentsOf: file(id, s)) }
    @discardableResult
    static func write(_ d: Data, _ id: UUID, _ s: Side) -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (try? d.write(to: file(id, s), options: .atomic)) != nil
    }
    static func mark(_ b: Book) -> String { "\(b.front ?? 0).\(b.spine ?? 0)" + (b.back.map { ".\($0)" } ?? "") }
    private static let key = "bookPictures"
    /// The pictures of this card are here now.
    static func keep(_ b: Book, defaults: UserDefaults = .standard) {
        var l = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        l[b.id.uuidString] = mark(b)
        defaults.set(l, forKey: key)
    }
    /// The card speaks of pictures that are not here, or of newer ones.
    static func lacks(_ b: Book, defaults: UserDefaults = .standard) -> Bool {
        guard b.hasPictures else { return false }
        return Side.allCases.contains { b.number($0) != nil && !has(b.id, $0) } || (defaults.dictionary(forKey: key) as? [String: String])?[b.id.uuidString] != mark(b)
    }
    /// Where the pages of the library find it. The number changes with the picture.
    static func path(_ b: Book, _ s: Side) -> String? {
        guard let n = b.number(s), has(b.id, s) else { return nil }
        return "books/\(b.id.uuidString)-\(s.rawValue).jpg?\(n)"
    }
}

/// A book as one file in Google Drive: its card and its pictures. The big backup only holds the cards.
struct BookParcel: Codable {
    var app = "SlidePace"
    var book: Book
    var front: Data?
    var spine: Data?
    var back: Data?

    static func name(_ id: UUID) -> String { "SlidePace-book-\(id.uuidString).json" }
    init(_ b: Book) {
        book = b
        front = b.front == nil ? nil : BookPictures.data(b.id, .front)
        spine = b.spine == nil ? nil : BookPictures.data(b.id, .spine)
        back = b.back == nil ? nil : BookPictures.data(b.id, .back)
    }
    var pictures: [(BookPictures.Side, Data)] { [(.front, front), (.spine, spine), (.back, back)].compactMap { s, d in d.map { (s, $0) } } }
    /// Which pictures it holds. Nothing is sent twice.
    var mark: String { BookPictures.mark(book) }
}

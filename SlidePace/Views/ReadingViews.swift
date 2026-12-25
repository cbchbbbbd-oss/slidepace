import ImageIO
import SwiftUI

// Books beside the lectures: how one looks when it is small, how you sit down with it, and how you close it.

/// The front of a book: your picture, or its cloth with the title in gold.
struct BookCover: View {
    let book: Book
    var width: CGFloat = 64
    @State private var picture: UIImage?

    /// Narrow and wide books, within reason.
    static func ratio(_ b: Book) -> CGFloat { CGFloat(min(0.83, max(0.60, b.ratio ?? 0.668))) }
    private static let gold = LinearGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), Color(red: 0.85, green: 0.66, blue: 0.33)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        let h = width / Self.ratio(book), cloth = Color(hex: book.cloth ?? "#7a3b1e") ?? .brown, arabic = book.title.unicodeScalars.contains { (0x600...0x6FF).contains($0.value) }
        ZStack {
            cloth
            if let picture {
                Image(uiImage: picture).resizable().scaledToFill().frame(width: width, height: h).clipped()
            } else {
                Rectangle().strokeBorder(Self.gold, lineWidth: max(0.8, width * 0.014)).padding(width * 0.075)
                Text(verbatim: arabic ? book.title : book.title.uppercased())
                    .font(.custom(arabic ? "SPReemKufi-SemiBold" : "SPCinzel-Bold", size: width * 0.135)).multilineTextAlignment(.center).lineLimit(5).minimumScaleFactor(0.45)
                    .foregroundStyle(Self.gold).padding(.horizontal, width * 0.14).padding(.vertical, width * 0.16)
            }
            // the joint beside the spine
            LinearGradient(stops: [.init(color: .black.opacity(0.34), location: 0), .init(color: .white.opacity(0.14), location: 0.035), .init(color: .black.opacity(0.20), location: 0.075), .init(color: .clear, location: 0.12)],
                           startPoint: arabic ? .trailing : .leading, endPoint: arabic ? .leading : .trailing)
        }
        .frame(width: width, height: h)
        .clipShape(RoundedRectangle(cornerRadius: max(1.5, width * 0.022)))
        .shadow(color: .black.opacity(0.42), radius: width * 0.07, x: width * 0.03, y: width * 0.06)
        .environment(\.layoutDirection, .leftToRight)
        .task(id: "\(book.id)\(book.front ?? 0)") { picture = await Self.load(book, width: width) }
        .accessibilityHidden(true)
    }

    private static func load(_ b: Book, width: CGFloat) async -> UIImage? {
        guard b.front != nil else { return nil }
        let u = BookPictures.file(b.id, .front), most = width * 1.6 * 3
        return await Task.detached(priority: .utility) {
            guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let c = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: most, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
            return UIImage(cgImage: c)
        }.value
    }
}

/// What the sheet before reading was closed with.
struct ReadingRequest {
    var book: Book
    var page: Int?
    /// nil: the clock counts up.
    var minutes: Int?
}

/// Before you read: up or down, and the page you open it at.
struct StartReadingSheet: View {
    let book: Book
    let onStart: (ReadingRequest) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @AppStorage("readingDown") private var down = false
    @AppStorage("readingMinutes") private var minutes = 30
    @State private var page = ""
    @FocusState private var typing: Bool

    private var tint: Color { book.subject.color }

    var body: some View {
        let r = store.record(of: book.id)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(alignment: .center, spacing: 24) {
                        BookCover(book: book, width: 118)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(verbatim: book.title).font(theme.titleFont(27)).lineLimit(3).minimumScaleFactor(0.7).accessibilityIdentifier("readingTitle")
                            if !book.author.isEmpty { Text(verbatim: book.author).font(.title3).foregroundStyle(.secondary) }
                            if r.sittings > 0 {
                                Text(verbatim: Lang.line([Lang.f("%@ read so far", Fmt.duration(r.seconds))] + (r.left(of: book.pages).map { [Lang.f("about %@ to the end", Fmt.duration($0))] } ?? [])))
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).padding(.top, 4)
                            }
                        }
                    }
                    Picker("The clock", selection: $down) {
                        Text("Count up").tag(false)
                        Text("Count down").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("readingClock")

                    if down {
                        VStack(alignment: .leading, spacing: 10) {
                            LengthPicker(minutes: $minutes, tint: tint)
                            if let pace = r.pace, pace * Double(minutes) / 60 >= 2 {
                                Label(Lang.f("About %@ pages at your pace", Fmt.num(Int((pace * Double(minutes) / 60).rounded()))), systemImage: "book.pages").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Label("The clock counts up until you close the book.", systemImage: "stopwatch").font(.subheadline).foregroundStyle(.secondary)
                    }

                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open at page").font(.headline)
                            Text("So the library knows how far you are.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        TextField("–", text: $page)
                            .keyboardType(.numberPad).multilineTextAlignment(.center).focused($typing)
                            .font(theme.numberFont(24)).frame(width: 92, height: 46)
                            .background(RoundedRectangle(cornerRadius: theme.pixel ? 0 : 12, style: .continuous).fill(Color.primary.opacity(0.07)))
                            .accessibilityIdentifier("readingFrom")
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button {
                    onStart(ReadingRequest(book: book, page: Int(page.trimmed).flatMap { $0 > 0 ? $0 : nil }, minutes: down ? minutes : nil))
                    dismiss()
                } label: {
                    Label("Start reading", systemImage: "book.fill").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).tint(tint)
                .accessibilityIdentifier("readingStart")
                .padding(20)
                .background(SheetFade())
            }
            .navigationTitle(Text("Reading"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("readingCancel") } }
        }
        .onAppear { page = (store.record(of: book.id).at).map(String.init) ?? "" }
    }
}

/// Under the clock while you read: the book itself, and where you opened it.
struct ReadingBar: View {
    @ObservedObject var controller: SessionController
    @ObservedObject var engine: SessionEngine
    let compact: Bool
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        if let book = controller.book {
            HStack(spacing: 16) {
                BookCover(book: book, width: compact ? 40 : 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: book.author.isEmpty ? book.title : book.author).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    Text(verbatim: line(book)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).accessibilityIdentifier("readingWhere")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .frame(maxWidth: 560)
            .background(CardBackground(radius: min(24, theme.radius)))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("readingBar")
        }
    }

    private func line(_ b: Book) -> String {
        let r = store.record(of: b.id)
        var l: [String] = []
        if let p = controller.fromPage { l.append(b.pages.map { Lang.f("From page %@ of %@", Fmt.num(p), Fmt.num($0)) } ?? Lang.f("From page %@", Fmt.num(p))) }
        if let pace = r.pace, engine.activeSeconds * pace / 3600 >= 1.5 { l.append(Lang.f("about %@ pages so far", Fmt.num(Int((engine.activeSeconds * pace / 3600).rounded())))) }
        if l.isEmpty { l.append(r.sittings == 0 ? Lang.t("The first time you open it") : Lang.f("%@ read before today", Fmt.duration(r.seconds))) }
        return Lang.line(l)
    }
}

/// The book is closed: which page, a line worth keeping, and whether it is finished.
struct EndReadingSheet: View {
    let controller: SessionController
    @ObservedObject var engine: SessionEngine
    let book: Book
    /// Read to the end: the library shows it among the finished ones.
    let onSave: (_ finished: Bool) -> Void
    let onDiscard: (() -> Void)?
    let onGoOn: () -> Void

    @Environment(\.theme) private var theme
    @State private var page: Int
    @State private var said = false
    @State private var text: String
    @State private var note = ""
    @State private var finished = false
    @State private var rating = 0
    @State private var words = ""
    @FocusState private var typing: Bool

    init(controller: SessionController, book: Book, onSave: @escaping (Bool) -> Void, onDiscard: (() -> Void)?, onGoOn: @escaping () -> Void) {
        self.controller = controller
        self.engine = controller.engine
        self.book = book
        self.onSave = onSave
        self.onDiscard = onDiscard
        self.onGoOn = onGoOn
        let start = controller.fromPage ?? 0
        _page = State(initialValue: start)
        _text = State(initialValue: start > 0 ? String(start) : "")
        _rating = State(initialValue: book.rating)
        _words = State(initialValue: book.words)
    }

    private var tint: Color { book.subject.color }
    private var typed: Int? { Int(text.trimmed).flatMap { $0 > 0 ? $0 : nil } }
    /// The page counts when something was said about it, or when it is another one than at the start.
    private var reached: Int? { said || typed != controller.fromPage ? typed.map { min($0, book.pages ?? $0) } : nil }

    private func set(_ n: Int) { let v = min(max(1, n), book.pages ?? 99_999); said = true; page = v; text = String(v); if let all = book.pages, v == all { withAnimation(.snappy) { finished = true } } }
    private func step(_ d: Int) {
        let next = (typed ?? page) + d
        if typing { typing = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { set(next) } } else { set(next) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 18) {
                        BookCover(book: book, width: 62)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Fmt.clock(engine.activeSeconds)).font(theme.numberFont(34)).accessibilityIdentifier("readingTime")
                            Text(verbatim: book.title).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    HStack(spacing: 14) {
                        Text("You got to page")
                        Spacer()
                        Button { step(-1) } label: { RoundIcon(symbol: "minus", size: 38, fill: tint.opacity(0.16), ink: tint) }.buttonStyle(.borderless).accessibilityLabel(Text("One page less")).accessibilityIdentifier("pageMinus")
                        TextField("–", text: $text)
                            .keyboardType(.numberPad).multilineTextAlignment(.center).focused($typing).font(theme.numberFont(24)).frame(width: 84)
                            .onChange(of: text) { _, t in if typing { said = true; if let n = Int(t.trimmed), n > 0 { page = n; if n == book.pages { withAnimation(.snappy) { finished = true } } } } }
                            .accessibilityIdentifier("pageField")
                        Button { step(1) } label: { RoundIcon(symbol: "plus", size: 38, fill: tint.opacity(0.16), ink: tint) }.buttonStyle(.borderless).accessibilityLabel(Text("One page more")).accessibilityIdentifier("pagePlus")
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    if let all = book.pages, all > 1 {
                        VStack(spacing: 4) {
                            Slider(value: Binding(get: { Double(min(max(1, page), all)) }, set: { typing = false; set(Int($0.rounded())) }), in: 1...Double(all)).tint(tint).accessibilityIdentifier("pageSlider")
                            HStack { Text(verbatim: "1"); Spacer(); Text(verbatim: Fmt.num(all)) }.font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    Toggle(isOn: $finished.animation(.snappy)) { Label("I finished the book", systemImage: "checkmark.seal") }.tint(tint).accessibilityIdentifier("readingFinished")
                    if finished {
                        HStack(spacing: 10) {
                            ForEach(1...5, id: \.self) { n in
                                Button { UISelectionFeedbackGenerator().selectionChanged(); rating = rating == n ? 0 : n } label: {
                                    Image(systemName: n <= rating ? "star.fill" : "star").font(.system(size: 26)).foregroundStyle(ChallengesPanel.gold).frame(width: 44, height: 44)
                                }
                                .buttonStyle(.borderless).accessibilityLabel(Text(Lang.f("%@ of 5", Fmt.num(n)))).accessibilityIdentifier("star-\(n)")
                            }
                        }
                        TextField("One sentence about it", text: $words, axis: .vertical).lineLimit(1...4).accessibilityIdentifier("readingWords")
                    }
                }
                Section {
                    ForEach(controller.jots) { j in Label { Text(verbatim: j.line).font(.subheadline) } icon: { Image(systemName: "pin.fill").foregroundStyle(tint) } }
                    TextField("A line worth keeping (optional)", text: $note, axis: .vertical).lineLimit(1...5).accessibilityIdentifier("readingNote")
                } footer: { Text("It is written into the book in your library. The time goes to your books, not to your study hours.") }
                if let onDiscard {
                    Section { Button("Started by mistake: don't save", action: onDiscard).foregroundStyle(Palette.over).accessibilityIdentifier("discardReading") } footer: { Text("Only in the first minute.") }
                }
            }
            .navigationTitle(Text("Close the book"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Keep reading", action: onGoOn).accessibilityIdentifier("keepReading") } }
            .safeAreaInset(edge: .bottom) {
                Button {
                    controller.endReading(page: reached, note: note, finished: finished, rating: finished ? rating : 0, words: finished ? words : "")
                    onSave(finished)
                } label: { Label("Save", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                    .buttonStyle(.borderedProminent).controlSize(.large).tint(tint)
                    .accessibilityIdentifier("saveReading")
                    .padding(20)
                    .background(SheetFade())
            }
        }
    }
}

/// On the home screen, below the book of the month: the book you are in the middle of.
struct ReadingRow: View {
    let onRead: (Book) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme

    var body: some View {
        if let b = store.readingNow {
            let r = store.record(of: b.id), today = store.readingToday()
            HStack(spacing: 20) {
                Button { LibraryBell.shared.open = b.id.uuidString } label: {
                    HStack(spacing: 20) {
                        BookCover(book: b, width: 58).frame(width: 84)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Reading now").font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                            Text(verbatim: b.title).font(theme.titleFont(20)).foregroundStyle(.primary).multilineTextAlignment(.leading).lineLimit(2)
                            Text(verbatim: Lang.line([r.at.map { p in b.pages.map { Lang.f("page %@ of %@", Fmt.num(p), Fmt.num($0)) } ?? Lang.f("page %@", Fmt.num(p)) }, today >= 60 ? Lang.f("%@ today", Fmt.duration(today)) : r.seconds >= 60 ? Fmt.duration(r.seconds) : nil].compactMap { $0 }))
                                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityIdentifier("homeBook")
                Button { onRead(b) } label: {
                    Text(r.sittings == 0 ? "Read now" : "Go on reading").font(.headline).padding(.horizontal, 20).frame(height: 44).background(Capsule().fill(theme.accent)).foregroundStyle(theme.onAccent)
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityIdentifier("homeReadNow")
            }
        } else {
            Button { LibraryBell.shared.open = LibraryBell.addBook } label: {
                HStack(spacing: 20) {
                    ArtIcon(name: "books", size: 44).frame(width: 84)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What are you reading?").font(theme.titleFont(20)).foregroundStyle(.primary)
                        Text("Put a book on the shelf, and the library counts your hours with it.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "plus").font(.headline).foregroundStyle(theme.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityIdentifier("homeAddBook")
        }
    }
}

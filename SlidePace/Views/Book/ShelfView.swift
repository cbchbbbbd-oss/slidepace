import SwiftUI

/// Small covers for the shelf and the home screen, printed once.
@MainActor
enum Thumbs {
    private static var cache: [String: UIImage] = [:]
    static func cover(_ p: ReviewPeriod, settings: AppSettings) -> UIImage {
        let w = Covers.theme(for: p, settings: settings), key = "\(p.id)|\(w.id)|\(settings.ownerName)|\(Lang.code)"
        if let i = cache[key] { return i }
        let i = BookPrinter.cover(p, name: settings.ownerName.trimmed, world: w, scale: 0.85, small: true)
        if cache.count > 60 { cache.removeAll() }
        cache[key] = i
        return i
    }
}

/// A closed book as it stands on the shelf.
struct ClosedBook: View {
    let period: ReviewPeriod
    var width: CGFloat = 132
    /// Not read yet.
    var fresh = false
    @EnvironmentObject private var settings: AppSettings
    @State private var picture: UIImage?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let picture { Image(uiImage: picture).resizable() } else { RoundedRectangle(cornerRadius: 4).fill(Print.cloth(Covers.theme(for: period, settings: settings))) }
            }
            .frame(width: width, height: width / 0.75)
            // the pages show at the open side
            .background(alignment: Lang.isArabic ? .leading : .trailing) {
                UnevenRoundedRectangle(topLeadingRadius: 1, bottomLeadingRadius: 1, bottomTrailingRadius: 3, topTrailingRadius: 3).fill(Color(red: 0.90, green: 0.86, blue: 0.77)).frame(width: 14, height: width / 0.75 - 7).offset(x: Lang.isArabic ? -3.5 : 3.5, y: 1)
            }
            if fresh {
                Ribbon().fill(LinearGradient(colors: [Color(red: 0.86, green: 0.20, blue: 0.18), Color(red: 0.62, green: 0.10, blue: 0.10)], startPoint: .top, endPoint: .bottom)).frame(width: width * 0.12, height: width * 0.36).padding(.trailing, width * 0.10).shadow(color: .black.opacity(0.4), radius: 2, y: 1)
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 8, x: 3, y: 7)
        .task(id: "\(period.id)\(settings.bookCovers[period.id] ?? "")\(settings.ownerName)") {
            try? await Task.sleep(for: .milliseconds(20))
            picture = Thumbs.cover(period, settings: settings)
        }
    }
}

/// The end of a bookmark.
struct Ribbon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: r.origin); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.width * 0.5)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath()
        return p
    }
}

extension Store {
    /// The newest book that is finished and that you haven't opened.
    func freshBook(settings: AppSettings, now: Date = Date()) -> ReviewPeriod? {
        // of a week, a month and a year that ended together, the longest first
        for kind in [ReviewPeriod.Kind.year, .month, .week] {
            let p = ReviewPeriod(kind, containing: now).previous
            // for a while after it came out; the shelf keeps all of them
            guard now.timeIntervalSince(p.end) < (kind == .week ? 5 : 12) * 86400, !settings.readBooks.contains(p.id) else { continue }
            if seconds(in: p.interval) >= 600 { return p }
        }
        return nil
    }
}

/// Every book there is, standing on three shelves.
struct ShelfScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme
    @State private var books: [ReviewPeriod.Kind: [ReviewPeriod]] = [:]
    @State private var ready = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Every Monday, on the first of each month and on New Year's Day a new book is finished. The ones that are still being written can be opened too.")
                        .font(.system(size: 16)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 720, alignment: .leading)
                if ready, books.values.allSatisfy(\.isEmpty) {
                    Card { HStack(spacing: 16) { ArtIcon(name: "quill", size: 50); Text("Nothing is written yet. Study a little, and the first book begins.").font(.headline).fixedSize(horizontal: false, vertical: true) } }.accessibilityIdentifier("shelfEmpty")
                }
                ForEach([ReviewPeriod.Kind.week, .month, .year]) { k in if let l = books[k], !l.isEmpty { row(k, l) } }
            }
            .padding(.horizontal, 28).padding(.vertical, 20)
        }
        .background(WorldBackdrop(style: .quiet).ignoresSafeArea())
        .navigationTitle(Text("The shelf"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: store.sessions.count) {
            books = Dictionary(uniqueKeysWithValues: ReviewPeriod.Kind.allCases.map { ($0, ReviewPeriod.all($0, store: store)) })
            ready = true
        }
    }

    private func row(_ k: ReviewPeriod.Kind, _ l: [ReviewPeriod]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(k == .week ? "Weeks" : k == .month ? "Months" : "Years").font(theme.titleFont(24))
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .bottom, spacing: 26) {
                        ForEach(l) { p in
                            Button { ReviewBell.shared.open = p } label: { ClosedBook(period: p, width: k == .week ? 124 : k == .month ? 144 : 160, fresh: p.isOver() && !settings.readBooks.contains(p.id)) }
                                .buttonStyle(PressScaleStyle())
                                .accessibilityLabel(Text(verbatim: Lang.line([p.title, p.dates])))
                                .accessibilityIdentifier("book-\(p.id)")
                        }
                    }
                    .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 2)
                }
                .frame(height: (k == .week ? 124 : k == .month ? 144 : 160) / 0.75 + 18)
                // the board they stand on
                ZStack(alignment: .top) {
                    UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 3).fill(LinearGradient(colors: [Color(red: 0.55, green: 0.38, blue: 0.23), Color(red: 0.30, green: 0.19, blue: 0.11)], startPoint: .top, endPoint: .bottom))
                    Rectangle().fill(.white.opacity(0.28)).frame(height: 1.2)
                }
                .frame(height: 17).shadow(color: .black.opacity(0.42), radius: 9, y: 8)
            }
            if let first = l.first {
                Text(verbatim: Lang.line([first.isOver() ? Lang.f("Newest: %@", first.title) : Lang.f("Still being written: %@", first.title), Fmt.duration(store.seconds(in: first.interval))])).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

/// On the home screen: the newest books, fanned out, and the way to the shelf.
struct BooksCard: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        let now = Date(), week = ReviewPeriod(.week, containing: now), l = [ReviewPeriod(.month, containing: now), week.previous, week].filter { store.seconds(in: $0.interval) >= 60 }
        if !l.isEmpty {
            NavigationLink { ShelfScreen() } label: {
                Card {
                    HStack(spacing: 18) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Your books").font(theme.titleFont(21)).foregroundStyle(.primary)
                            Text("Your weeks, months and years, printed and bound: the best day, the best hour, a newspaper about you.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                            Text(verbatim: Lang.line([Lang.t("This week so far"), Fmt.duration(store.seconds(in: week.interval))])).font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent).padding(.top, 3)
                        }
                        Spacer(minLength: 8)
                        ZStack {
                            ForEach(Array(l.enumerated()), id: \.element.id) { i, p in
                                let k = Double(i) - Double(l.count - 1) / 2
                                ClosedBook(period: p, width: 74).rotationEffect(.degrees(k * 9), anchor: .bottom).offset(x: k * 34, y: abs(k) * 5)
                            }
                        }
                        .frame(width: 170, height: 108)
                        .environment(\.layoutDirection, .leftToRight)
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("homeBooks")
        }
    }
}

/// A new book has come out.
struct FreshBookBanner: View {
    let period: ReviewPeriod
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.theme) private var theme

    var body: some View {
        Button { ReviewBell.shared.open = period } label: {
            HStack(spacing: 20) {
                ClosedBook(period: period, width: 84, fresh: true).rotationEffect(.degrees(-4)).padding(.leading, 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: { let t = period.kind == .week ? Lang.t("Your week is ready to read") : Lang.f("Your %@ is ready to read", period.title), n = settings.ownerName.trimmed; return n.isEmpty ? t : Lang.f("%@, %@", n, Lang.lowered(t)) }())
                        .font(theme.titleFont(24)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                    Text(verbatim: ReviewBell.line(store.review(period))).font(.system(size: 16)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Text("Open it").font(.headline).padding(.horizontal, 22).frame(height: 46).background(Capsule().fill(theme.accent)).foregroundStyle(theme.onAccent)
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
            .background(CardBackground())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityIdentifier("freshBook")
    }
}

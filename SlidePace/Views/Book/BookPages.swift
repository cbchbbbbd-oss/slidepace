import SwiftUI

/// Everything one book is printed from.
@MainActor
struct BookContent {
    enum Page: String, Hashable { case plate, number, frontPage, secondPage, days, calendar, pencils, yearMap, bestDay, subject, shelf, hours, staying, coffee, recipe, stamps, crossed, words, ahead, colophon }

    let review: Review
    let name: String
    /// The world on the cover. The colours of the book come from it.
    let world: Theme
    /// The how-manieth week (month, year) of yours it is.
    let volume: Int
    let store: Store
    let settings: AppSettings
    let feats: [Feat]
    let coffee: CoffeeInsight?
    let stories: [Story]
    let pages: [Page]

    init(period: ReviewPeriod, store: Store, settings: AppSettings, now: Date = Date()) {
        let r = store.review(period, now: now)
        review = r
        self.store = store
        self.settings = settings
        name = settings.ownerName.trimmed
        world = Covers.theme(for: period, settings: settings)
        volume = max(1, ReviewPeriod.all(period.kind, store: store, now: now).filter { $0.start <= period.start }.count)
        feats = store.feats(now: now).filter { $0.value < $0.target && $0.share > 0 }.sorted { $0.share > $1.share }
        coffee = store.coffeeInsight(now: now)
        stories = r.stories
        // spreads that belong together, then what this period has to show, two by two
        var l: [Page] = [.plate, .number]
        if !r.isEmpty {
            l += [.frontPage, .secondPage]
            switch period.kind {
            case .week: l += [.days, .bestDay]
            case .month: l += [.calendar, .pencils]
            case .year: l += [.yearMap, .pencils]
            }
            l += [.subject, .shelf, .hours, .staying]
            var more: [Page] = period.kind == .week ? [] : [.bestDay]
            if r.cups > 0 { more.append(.coffee) }
            if !r.awards.isEmpty || !feats.isEmpty { more.append(.stamps) }
            if !r.finished.isEmpty { more.append(.crossed) }
            if !r.ways.isEmpty { more.append(.recipe) }
            if !r.words.isEmpty { more.append(.words) }
            // an even number, so that the last spread stays together
            if more.count % 2 == 1 { if more.count > 1, let i = more.lastIndex(where: { $0 == .recipe || $0 == .words }) { more.remove(at: i) } else { more.append(r.words.isEmpty ? .recipe : .words) } }
            l += Set(more).count == more.count ? more : Array(more.dropLast(2))
        }
        l += [.ahead, .colophon]
        pages = l
    }

    /// Where a page lies in the open book. An Arabic book opens the other way round.
    func isLeft(_ i: Int) -> Bool { (i % 2 == 0) != Lang.isArabic }
}

/// One printed page.
struct BookPageView: View {
    let content: BookContent
    let index: Int

    private var r: Review { content.review }
    private var spot: Color { Print.spot(content.world) }
    private var kind: ReviewPeriod.Kind { r.period.kind }
    private var span: String { r.span }

    var body: some View {
        let page = content.pages[index], side: PageSheet<AnyView>.Side = content.isLeft(index) ? .left : .right
        switch page {
        case .plate: PageSheet(side: side, colour: endpaper, bare: true) { AnyView(plate) }
        case .frontPage: PageSheet(side: side, colour: Print.news) { AnyView(frontPage) }
        case .secondPage: PageSheet(side: side, colour: Print.news) { AnyView(secondPage) }
        default: PageSheet(side: side, number: index + 1, run: head(page)) { AnyView(inside(page)) }
        }
    }

    private func head(_ p: BookContent.Page) -> String {
        switch p {
        case .days, .calendar, .yearMap: return Lang.t("The days")
        case .pencils: return Lang.t(kind == .year ? "The months" : "The weeks")
        case .bestDay: return Lang.t("The best day")
        case .subject: return Lang.f("Subject of the %@", span)
        case .shelf: return Lang.t("The shelf")
        case .hours: return Lang.t("The hours")
        case .staying: return Lang.t("Staying, and stopping")
        case .coffee: return Lang.t("The coffee house")
        case .recipe: return Lang.t("The recipe")
        case .stamps: return Lang.t("Stamps")
        case .crossed: return Lang.t("Crossed off")
        case .words: return Lang.t("In your own words")
        case .ahead: return Lang.t("What comes next")
        case .number: return r.period.title
        default: return ""
        }
    }

    @ViewBuilder private func inside(_ p: BookContent.Page) -> some View {
        switch p {
        case .number: number
        case .days: days
        case .calendar: calendar
        case .yearMap: yearMap
        case .pencils: pencils
        case .bestDay: bestDay
        case .subject: subject
        case .shelf: shelf
        case .hours: hours
        case .staying: staying
        case .coffee: coffee
        case .recipe: recipe
        case .stamps: stamps
        case .crossed: crossed
        case .words: words
        case .ahead: ahead
        case .colophon: colophon
        default: EmptyView()
        }
    }

    // MARK: Pieces

    private func title(_ t: String, _ note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(verbatim: t).font(Print.title(50)).lineSpacing(-4).lineLimit(2).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
            if let note { Text(verbatim: note).font(Print.italic(16)).lineSpacing(5).foregroundStyle(Print.soft).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.top, 38)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func label(_ t: String) -> some View { Text(verbatim: Lang.isArabic ? t : t.uppercased()).font(Print.caps(12)).tracking(Print.spread(2.4)).foregroundStyle(spot) }
    private var hair: some View { Rectangle().fill(Print.faint).frame(height: 1) }
    private var dash: some View { Rectangle().fill(spot).frame(width: 60, height: 2) }
    private func dur(_ s: Double) -> String { Fmt.duration(s > 0 && s < 60 ? 60 : s) }
    /// The colour of a subject in this book.
    private func dye(_ id: UUID?) -> Color { id.map { Print.dye(content.store.colorIndex(for: $0)) } ?? Print.soft }
    private func picture(_ id: UUID) -> String { content.store.subject(id).map { Art.subject($0) } ?? "books" }
    private func weekday(_ d: Date) -> String { Lang.date("EEEE", d) }

    // MARK: The plate inside the cover

    private var endpaper: Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Print.cloth(content.world)).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: Double(h), saturation: Double(min(0.34, s * 0.5)), brightness: 0.87)
    }

    private var plate: some View {
        let own = r.subjects.map { picture($0.id) }, motif = Array((own + ["skull", "pills", "bacteria", "heart", "lungs", "dna", "brain", "microscope", "stethoscope", "flask"]).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(10))
        return ZStack {
            Canvas { c, _ in
                for y in 0..<11 { for x in 0..<9 {
                    guard let i = c.resolveSymbol(id: motif[(x * 3 + y * 7) % motif.count]) else { continue }
                    c.draw(i, at: CGPoint(x: CGFloat(x) * 80 - 8 + (y % 2 == 1 ? 40 : 0), y: CGFloat(y) * 76 + 8))
                } }
            } symbols: { ForEach(motif, id: \.self) { n in ArtIcon(name: n, size: 40).grayscale(1).opacity(0.20).tag(n) } }
            .blendMode(.multiply)
            VStack(spacing: 0) {
                Text(verbatim: "EX LIBRIS").font(.custom("SPCinzel-Bold", fixedSize: 14)).tracking(5)
                ArtIcon(name: own.first ?? "books", size: 118).padding(.top, 12).padding(.bottom, 8)
                Text(verbatim: content.name.isEmpty ? r.period.title : content.name).font(Print.title(33)).lineLimit(1).minimumScaleFactor(0.5)
                Text(verbatim: content.name.isEmpty ? r.period.dates : Lang.f("%@, volume %@ of my studies", r.period.title, Fmt.num(content.volume))).font(Print.italic(15)).foregroundStyle(Print.soft).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 7)
            }
            .padding(.horizontal, 30)
            .frame(width: 360, height: 318)
            .background(Color(red: 0.985, green: 0.962, blue: 0.915))
            .overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 1.5).padding(9))
            .overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 0.6).padding(14))
            .shadow(color: Color(red: 0.2, green: 0.12, blue: 0.04).opacity(0.38), radius: 5, y: 3)
        }
    }

    // MARK: The number

    private var number: some View {
        let h = Int(r.seconds / 3600), m = Int(r.seconds / 60) % 60, big = h > 0 ? h : m
        let few = Lang.isArabic && (3...10).contains(big % 100)
        let rest = few ? Lang.f("hours.few and %@ minutes", Fmt.num(m)) : h == 1 ? Lang.f("hour.one and %@ minutes", Fmt.num(m)) : Lang.f("hours.many and %@ minutes", Fmt.num(m))
        let below = h == 0 ? Lang.t(few ? "minutes.few" : m == 1 ? "minute.one" : "minutes.many") : m == 0 ? Lang.t(few ? "hours.few" : h == 1 ? "hour.one" : "hours.many") : rest
        let when = kind == .week ? (r.soFar ? Lang.t("So far this week you studied") : Lang.t("In seven days you studied")) : Lang.f(r.soFar ? "So far in %@ you studied" : "In %@ you studied", r.period.title)
        return ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                label(when)
                Text(verbatim: Fmt.num(big)).font(Print.numeral(big > 999 ? 150 : big > 99 ? 186 : 232)).tracking(-7).lineLimit(1).minimumScaleFactor(0.5).frame(height: big > 99 ? 210 : 246).padding(.top, 18)
                Text(verbatim: below).font(Print.italic(32)).lineLimit(1).minimumScaleFactor(0.6)
                dash.padding(.top, 24).padding(.bottom, 22)
                VStack(spacing: 6) {
                    if r.before >= 60 {
                        Text(verbatim: abs(r.change) < 300 ? Lang.f("As much as the %@ before.", span) : Lang.f(r.change > 0 ? "%@ more than the %@ before." : "%@ less than the %@ before.", dur(abs(r.change)), span)).font(Print.text(18))
                    }
                    if !r.isEmpty { Text(verbatim: r.picture).font(Print.text(18)).foregroundStyle(Print.soft) }
                }
                .multilineTextAlignment(.center)
            }
            .padding(.top, 84)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            VStack(spacing: 0) {
                hair
                HStack(spacing: 0) {
                    fact(Fmt.num(r.sessions), Lang.t("sittings"))
                    Rectangle().fill(Print.faint).frame(width: 1)
                    fact(r.slides > 0 ? Lang.grouped(r.slides) : "–", Lang.t("slides"))
                    Rectangle().fill(Print.faint).frame(width: 1)
                    fact(Lang.f("%@ of %@", Fmt.num(r.studied), Fmt.num(r.past)), Lang.t("days"))
                    Rectangle().fill(Print.faint).frame(width: 1)
                    fact(dur(r.perDay), Lang.t("a day"))
                }
                .frame(height: 82)
                hair
            }
            .padding(.bottom, 44)
        }
    }
    private func fact(_ v: String, _ t: String) -> some View {
        VStack(spacing: 3) {
            Text(verbatim: v).font(Print.figure(25)).lineLimit(1).minimumScaleFactor(0.6)
            Text(verbatim: t).font(Print.italic(14)).foregroundStyle(Print.soft)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: The newspaper

    private func strip(_ a: String, _ b: String, _ c: String) -> some View {
        VStack(spacing: 4) {
            HStack { Text(verbatim: a); Spacer(); Text(verbatim: b); Spacer(); Text(verbatim: c) }.font(Print.italic(12)).lineLimit(1)
            Rectangle().fill(Print.ink).frame(height: 1)
        }
    }
    private var twin: some View { VStack(spacing: 2) { Rectangle().fill(Print.ink).frame(height: 1); Rectangle().fill(Print.ink).frame(height: 1) } }
    private var printed: Date { r.soFar ? r.now : r.period.end.addingTimeInterval(9 * 3600) }
    private func story(_ i: Int) -> Story? { content.stories.indices.contains(i) ? content.stories[i] : nil }

    /// The sentences of a story: the first goes under the headline.
    private func cut(_ s: Story) -> (first: String, rest: String) {
        guard let end = s.text.range(of: ". ") else { return (s.text.hasSuffix(".") ? String(s.text.dropLast()) : s.text, "") }
        return (String(s.text[..<end.lowerBound]), String(s.text[end.upperBound...]))
    }
    /// More about the period, so the front page is never half empty.
    private var chronicle: String {
        var t: [String] = []
        if let b = r.best, let first = content.store.sessions(overlapping: DateInterval(start: b.date, duration: 86400)).first(where: { $0.startedAt >= b.date }) {
            let last = content.store.sessions(overlapping: DateInterval(start: b.date, duration: 86400)).map(\.endedAt).max() ?? first.endedAt
            t.append(Lang.f("The day began at %@ with %@ and ended at %@.", Fmt.time(first.startedAt), first.fileName.isEmpty ? first.shownSubject : first.fileNames[0], Fmt.time(last)))
        }
        t.append(Lang.f("In all, %@ were studied in %@ sittings, on %@ of %@ days.", dur(r.seconds), Fmt.num(r.sessions), Fmt.num(r.studied), Fmt.num(r.past)))
        if r.slides > 0 { t.append(Lang.f("%@ slides passed under the lamp.", Lang.grouped(r.slides))) }
        t.append(Lang.t("The editors wish their reader a good night's sleep."))
        return t.joined(separator: " ")
    }

    private var frontPage: some View {
        let lead = story(0) ?? Story(head: r.period.title, text: "", picture: "books", weight: 1), text = cut(lead)
        return VStack(alignment: .leading, spacing: 0) {
            strip(Lang.f("No. %@, volume %@", Fmt.num(r.period.number), Fmt.num(content.volume)), Lang.date("EEEE, d MMMM yyyy", printed), Lang.t("Price: one coffee"))
            Text(verbatim: Lang.t("The Study Times")).font(Print.mast(61)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).frame(height: 70).padding(.top, 2)
            Rectangle().fill(Print.ink).frame(height: 1)
            Text(verbatim: Lang.t("All the hours that are fit to count")).font(Print.italic(12.5)).frame(maxWidth: .infinity).padding(.vertical, 4)
            twin
            Text(verbatim: lead.head).font(Print.head(lead.head.count > 34 ? 38 : 45)).tracking(-0.5).lineSpacing(-7).lineLimit(2).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true).padding(.top, 11)
            Text(verbatim: text.first).font(Print.sub(17.5)).lineSpacing(1).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
            Engraved(world: content.world, focus: 0.52).frame(width: 500, height: 178).clipped().overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 1)).padding(.top, 10)
            Columns(text: [text.rest, chronicle].filter { !$0.isEmpty }.joined(separator: " "), width: 500, columns: 2, dropCap: true, most: 108).padding(.top, 12)
            Spacer(minLength: 0)
            outlook
        }
    }

    /// Lectures as weather. Without a timetable: how the days went.
    private var outlook: some View {
        let cal = ReviewPeriod.calendar, start = r.soFar ? cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: r.now))! : r.period.end
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let due = Dictionary(r.ahead.map { ($0.day, $0.count) }, uniquingKeysWith: +)
        let some = days.contains { (due[$0] ?? 0) > 0 }
        return VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(Print.ink).frame(height: 2)
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: Lang.t(some ? "The weather" : "How it went")).font(Print.head(20))
                Spacer()
                Text(verbatim: Lang.t(some ? "lectures expected in the coming days" : "hours of study, one bar for each")).font(Print.italic(13))
            }
            if some {
                HStack(spacing: 0) {
                    ForEach(Array(days.prefix(6).enumerated()), id: \.offset) { i, d in
                        let n = due[d] ?? 0
                        if i > 0 { Rectangle().fill(Print.faint).frame(width: 1, height: 94) }
                        VStack(spacing: 4) {
                            Text(verbatim: Lang.date("EEE", d)).font(Print.bold(14))
                            ArtIcon(name: n == 0 ? "sun" : n >= 4 ? "lightning" : "notebook", size: 46).modifier(Engraving())
                            Text(verbatim: n == 0 ? Lang.t("clear") : Fmt.num(n)).font(Print.text(14))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                let bars: [(String, Double)] = r.parts.isEmpty ? r.days.map { (Lang.date("EEE", $0.date), $0.seconds) } : r.parts.map { ($0.title, $0.seconds) }, top = max(1, bars.map(\.1).max() ?? 1)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { _, b in
                        VStack(spacing: 4) {
                            Rectangle().fill(Print.ink).frame(height: max(1.5, 66 * b.1 / top))
                            Text(verbatim: b.0).font(Print.text(bars.count > 7 ? 10.5 : 13)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 94, alignment: .bottom)
            }
        }
    }

    private func article(_ s: Story, width: CGFloat, head: CGFloat, most: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(verbatim: s.head).font(Print.head(head)).lineSpacing(-4).lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            Columns(text: s.text, width: width, most: most)
        }
        .frame(width: width, alignment: .leading)
    }

    private var secondPage: some View {
        let lead = story(0)
        let others = content.stories.filter { $0 != lead }, first = others.first, second = others.dropFirst().first { $0.picture != "medal" } ?? others.dropFirst().first
        let rest = others.filter { $0 != first && $0 != second }
        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                strip(Lang.t("The Study Times"), Lang.date("d MMMM yyyy", printed), Lang.t("Page 2"))
                HStack(alignment: .top, spacing: 17) {
                    VStack(alignment: .leading, spacing: 12) {
                        if let first { article(first, width: 262, head: 29, most: 86) }
                        table
                    }
                    .frame(width: 262)
                    Rectangle().fill(Print.faint).frame(width: 1)
                    if let second {
                        VStack(spacing: 7) {
                            ArtIcon(name: second.picture, size: 118).modifier(Engraving())
                            article(second, width: 203, head: 26, most: 150)
                        }
                        .frame(width: 203)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 13)
                if !rest.isEmpty {
                    twin.padding(.vertical, 13)
                    HStack(alignment: .top, spacing: 17) {
                        article(rest[0], width: rest.count > 1 ? 232 : 500, head: 25, most: 86)
                        if rest.count > 1 {
                            Rectangle().fill(Print.faint).frame(width: 1)
                            article(rest[1], width: 232, head: 25, most: 86)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            ads
        }
    }

    private var table: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Print.ink).frame(height: 2)
            Text(verbatim: Lang.t("The table")).font(Print.caps(12)).tracking(Print.spread(2)).padding(.vertical, 6)
            ForEach(Array(r.subjects.prefix(5).enumerated()), id: \.element.id) { i, s in
                hair
                HStack(spacing: 0) {
                    Text(verbatim: Fmt.num(i + 1)).frame(width: 20, alignment: .leading)
                    Text(verbatim: s.name).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 6)
                    Text(verbatim: dur(s.seconds)).fixedSize()
                }
                .font(Print.text(15)).frame(height: 26)
            }
            Rectangle().fill(Print.ink).frame(height: 1)
        }
    }

    private var ads: some View {
        let l = r.ads
        return VStack(spacing: 8) {
            Text(verbatim: Lang.t("Small ads")).font(Print.caps(12)).tracking(Print.spread(3))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 24, alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)], spacing: 9) {
                ForEach(Array(l.enumerated()), id: \.offset) { _, a in
                    (Text(verbatim: a.head + (Lang.isArabic ? ": " : ". ")).font(Print.bold(14)) + Text(verbatim: a.text).font(Print.text(14))).lineSpacing(3).lineLimit(3).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 11).padding(.bottom, 14)
        .background(Print.news)
        .overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 1))
    }

    // MARK: The days

    private var days: some View {
        let cut = DayStrips.days(r.period.interval, sessions: content.store.sessions(overlapping: r.period.interval), store: content.store)
        let known = r.stops.count > 0
        return ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 0) {
                title(Lang.t("Seven days, hour by hour"), Lang.t(known ? "Every block is a time you sat down. The colours are your subjects, the thin bridges between them your stops." : "Every block is a time you sat down. The colours are your subjects."))
                VStack(spacing: 13) {
                    ForEach(Array(zip(cut.days, r.days).enumerated()), id: \.offset) { _, x in
                        let top = x.1.id == r.best?.id
                        HStack(spacing: 0) {
                            Text(verbatim: weekday(x.0.date)).font(top ? Print.bold(16) : Print.text(16)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 90, alignment: .leading)
                            Canvas { c, size in Self.line(x.0, cut.hours, &c, size) }.frame(height: 30)
                            Text(verbatim: x.1.seconds >= 60 ? dur(x.1.seconds) : "–").font(Print.figure(15.5)).foregroundStyle(top ? spot : Print.ink).lineLimit(1).minimumScaleFactor(0.7).frame(width: 70, alignment: .trailing)
                        }
                    }
                }
                .padding(.top, 30)
                GeometryReader { g in
                    let step = cut.hours.count > 13 ? 4 : 2
                    ForEach(Array(stride(from: cut.hours.lowerBound, through: cut.hours.upperBound, by: step)), id: \.self) { h in
                        Text(verbatim: h == 24 ? "0" : "\(h)").font(Print.numeral(12)).foregroundStyle(Print.soft).fixedSize()
                            .position(x: CGFloat(h - cut.hours.lowerBound) / CGFloat(max(1, cut.hours.upperBound - cut.hours.lowerBound)) * g.size.width, y: 9)
                    }
                }
                .frame(width: 340, height: 18).padding(.leading, 90).padding(.top, 5)
                .environment(\.layoutDirection, .leftToRight)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            FlowLayout(spacing: 16) { ForEach(r.subjects.prefix(8)) { s in HStack(spacing: 7) { RoundedRectangle(cornerRadius: 3).fill(dye(s.id)).frame(width: 11, height: 11); Text(verbatim: s.name).font(Print.text(14)) } } }
                .padding(.bottom, 38)
        }
    }

    /// A day as one line of ink.
    private static func line(_ d: DayStrips.Day, _ hours: ClosedRange<Int>, _ c: inout GraphicsContext, _ size: CGSize) {
        let x = { (h: Double) in CGFloat((h - Double(hours.lowerBound)) / Double(max(1, hours.upperBound - hours.lowerBound))) * size.width }
        c.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 4), with: .color(Print.ink.opacity(0.075)))
        for p in d.pieces {
            let a = x(p.from), w = max(1.6, x(p.to) - a)
            switch p.kind {
            case .study: c.fill(Path(roundedRect: CGRect(x: a, y: 0, width: w, height: size.height), cornerRadius: min(3, w / 2)), with: .color(p.dye))
            case .lost, .needed, .unsaid:
                c.fill(Path(roundedRect: CGRect(x: a, y: size.height * 0.36, width: w, height: size.height * 0.28), cornerRadius: min(2, w / 2)), with: .color(p.kind == .lost ? Print.lost : p.kind == .needed ? Print.needed : Print.ink.opacity(0.35)))
            }
        }
    }

    // MARK: The month as a calendar

    private var calendar: some View {
        let cal = ReviewPeriod.calendar, first = r.period.start, lead = (cal.component(.weekday, from: first) + 5) % 7, top = max(1, r.best?.seconds ?? 1)
        let cells: [Review.Day?] = Array(repeating: nil, count: lead) + r.days.map(Optional.some), rows = Int((Double(cells.count) / 7).rounded(.up))
        return ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 0) {
                title(r.period.title, r.studied == r.past ? Lang.t("Not one day without study.") : Lang.f("Study on %@ of %@ days. The darker, the longer.", Fmt.num(r.studied), Fmt.num(r.past)))
                HStack(spacing: 0) { ForEach(0..<7, id: \.self) { i in Text(verbatim: Lang.date("EEE", cal.date(byAdding: .day, value: i - lead, to: first)!)).font(Print.italic(14)).foregroundStyle(Print.soft).frame(maxWidth: .infinity) } }.padding(.top, 26)
                VStack(spacing: 5) {
                    ForEach(0..<rows, id: \.self) { y in
                        HStack(spacing: 5) {
                            ForEach(0..<7, id: \.self) { x in
                                let i = y * 7 + x
                                if cells.indices.contains(i), let d = cells[i] {
                                    let share = d.seconds / top, best = d.id == r.best?.id
                                    ZStack(alignment: .topLeading) {
                                        Rectangle().fill(d.seconds >= 60 ? spot.opacity(0.14 + 0.78 * share) : Print.ink.opacity(0.05))
                                        Text(verbatim: Fmt.num(cal.component(.day, from: d.date))).font(Print.numeral(13)).foregroundStyle(share > 0.55 ? Print.paper : Print.ink).padding(6)
                                        if d.seconds >= 60 { Text(verbatim: dur(d.seconds)).font(Print.figure(11.5)).foregroundStyle(share > 0.55 ? Print.paper : Print.ink).lineLimit(1).minimumScaleFactor(0.6).padding(5).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
                                    }
                                    .overlay { if best { Loop().stroke(Print.ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).padding(-6) } }
                                } else { Color.clear }
                            }
                        }
                        .frame(height: 62)
                    }
                }
                .padding(.top, 8)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            if let b = r.best { Text(verbatim: Lang.f("Circled: %@, with %@.", r.day(b.date), dur(b.seconds))).font(Print.italic(15)).foregroundStyle(Print.soft).padding(.bottom, 38) }
        }
    }

    private var yearMap: some View {
        let cal = ReviewPeriod.calendar, top = max(3600, Store.percentile(r.days.map(\.seconds).filter { $0 >= 60 }.sorted(), 0.92)), half = cal.date(byAdding: .month, value: 6, to: r.period.start)!
        return VStack(alignment: .leading, spacing: 0) {
            title(Lang.f("%@ days", Fmt.num(r.studied)), Lang.f("So many days of %@ had study in them. Each square is one of them, Monday on top.", r.period.title))
            ForEach(0..<2, id: \.self) { n in
                let days = r.days.filter { n == 0 ? $0.date < half : $0.date >= half }, lead = days.first.map { (cal.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
                VStack(alignment: .leading, spacing: 5) {
                    Canvas { c, size in
                        let step = size.width / 27
                        for (i, d) in days.enumerated() {
                            let k = i + lead, box = CGRect(x: CGFloat(k / 7) * step, y: CGFloat(k % 7) * step, width: step - 2.6, height: step - 2.6), share = min(1, d.seconds / top)
                            c.fill(Path(roundedRect: box, cornerRadius: 2.4), with: .color(d.seconds >= 60 ? spot.opacity(0.18 + 0.82 * share) : Print.ink.opacity(d.date < r.now ? 0.08 : 0.04)))
                            if d.id == r.best?.id { c.stroke(Path(roundedRect: box.insetBy(dx: -1.6, dy: -1.6), cornerRadius: 3), with: .color(Print.ink), lineWidth: 1.8) }
                        }
                    }
                    .frame(width: 500, height: 130)
                    HStack(spacing: 0) { ForEach(0..<6, id: \.self) { m in Text(verbatim: Lang.date("LLL", cal.date(byAdding: .month, value: m + n * 6, to: r.period.start)!)).font(Print.italic(14)).foregroundStyle(Print.soft).frame(maxWidth: .infinity, alignment: .leading) } }
                }
                .environment(\.layoutDirection, .leftToRight)
                .padding(.top, 30)
            }
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                fact(Lang.f("%@ days", Fmt.num(r.streak)), Lang.t("longest run"))
                fact(Fmt.num(r.goalDays), Lang.t("times at the goal"))
                fact(r.best.map { dur($0.seconds) } ?? "–", Lang.t("the best day"))
            }
            .padding(.bottom, 44)
        }
    }

    // MARK: Weeks or months as pencils

    private var pencils: some View {
        let top = max(1, r.parts.map(\.seconds).max() ?? 1), n = max(1, r.parts.count), row = min(74, 470 / CGFloat(n)), best = r.parts.indices.max { r.parts[$0].seconds < r.parts[$1].seconds }
        let inks: [Color] = [Color(red: 0.83, green: 0.62, blue: 0.20), Color(red: 0.70, green: 0.28, blue: 0.22), Color(red: 0.24, green: 0.45, blue: 0.42), Color(red: 0.25, green: 0.35, blue: 0.56), Color(red: 0.45, green: 0.31, blue: 0.50), Color(red: 0.42, green: 0.50, blue: 0.26)]
        return VStack(alignment: .leading, spacing: 0) {
            title(Lang.t(kind == .year ? "Month by month" : "Week by week"), Lang.t("The longer the pencil, the longer you worked."))
            VStack(spacing: 0) {
                ForEach(Array(r.parts.enumerated()), id: \.offset) { i, p in
                    HStack(spacing: 12) {
                        Text(verbatim: p.title).font(i == best ? Print.bold(16) : Print.text(16)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 78, alignment: .leading)
                        Pencil(colour: inks[i % inks.count]).frame(width: max(row * 0.9, 312 * p.seconds / top), height: min(26, row * 0.52)).opacity(p.seconds >= 60 ? 1 : 0)
                        Spacer(minLength: 0)
                        Text(verbatim: p.seconds >= 60 ? dur(p.seconds) : "–").font(Print.figure(16)).foregroundStyle(i == best ? spot : Print.ink).fixedSize()
                    }
                    .frame(height: row)
                    .overlay(alignment: .bottom) { hair }
                }
            }
            .padding(.top, 22)
            Spacer(minLength: 0)
        }
    }

    // MARK: The best day

    private var bestDay: some View {
        let b = r.best ?? Review.Day(date: r.period.start, seconds: 0), cal = ReviewPeriod.calendar, day = DateInterval(start: b.date, duration: 86400)
        let l = content.store.sessions.filter { day.contains($0.startedAt) }
        var files: [(name: String, subject: UUID, title: String, seconds: Double)] = []
        for s in l { for x in s.shares {
            let n = x.name.isEmpty ? s.shownSubject : x.name
            if let i = files.firstIndex(where: { $0.name == n && $0.subject == s.subjectID }) { files[i].seconds += x.seconds } else { files.append((n, s.subjectID, x.name.isEmpty ? "" : s.shownSubject, x.seconds)) }
        } }
        files.sort { $0.seconds > $1.seconds }
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(verbatim: { let m = Lang.date("LLLL", b.date); return Lang.isArabic ? m : m.uppercased() }()).font(Print.caps(23)).tracking(Print.spread(5)).foregroundStyle(Color(red: 0.985, green: 0.955, blue: 0.90))
                    .frame(maxWidth: .infinity).frame(height: 62).background(spot)
                    .overlay(alignment: .top) { HStack(spacing: 0) { ForEach(0..<5, id: \.self) { _ in Circle().fill(.black.opacity(0.42)).frame(width: 9, height: 9).frame(maxWidth: .infinity) } }.padding(.top, 8) }
                Text(verbatim: Fmt.num(cal.component(.day, from: b.date))).font(Print.numeral(188)).tracking(-6).frame(height: 208)
                Text(verbatim: weekday(b.date)).font(Print.italic(23)).padding(.bottom, 18)
            }
            .frame(width: 312)
            .background(Color(red: 0.995, green: 0.982, blue: 0.95))
            .compositingGroup()
            .shadow(color: Color(red: 0.24, green: 0.14, blue: 0.05).opacity(0.34), radius: 9, y: 7)
            .rotationEffect(.degrees(-1.6))
            .padding(.top, 50)
            Text(verbatim: dur(b.seconds)).font(Print.figure(54)).foregroundStyle(spot).padding(.top, 22)
            if let first = l.map(\.startedAt).min(), let last = l.map(\.endedAt).max() {
                Text(verbatim: Lang.f("from %@ until %@, in %@ sittings", Fmt.time(first), Fmt.time(last), Fmt.num(Set(l.map { $0.sitting?.id ?? $0.id }).count))).font(Print.italic(16)).foregroundStyle(Print.soft)
            }
            VStack(spacing: 0) {
                ForEach(Array(files.prefix(4).enumerated()), id: \.offset) { _, f in
                    hair
                    HStack(spacing: 13) {
                        ArtIcon(name: picture(f.subject), size: 29)
                        (Text(verbatim: f.name).font(Print.text(16)) + Text(verbatim: f.title.isEmpty ? "" : (Lang.isArabic ? "، " : ", ") + f.title).font(Print.italic(15)).foregroundStyle(Print.soft)).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 6)
                        Text(verbatim: dur(f.seconds)).font(Print.figure(16)).fixedSize()
                    }
                    .frame(height: 42)
                }
            }
            .padding(.top, 18).padding(.horizontal, 10)
            Spacer(minLength: 0)
        }
    }

    // MARK: Subjects

    @ViewBuilder private var subject: some View {
        if let m = r.subjects.first {
            let mine = content.store.sessions.filter { $0.subjectID == m.id && r.period.interval.contains($0.startedAt) }, long = mine.max { $0.activeSeconds < $1.activeSeconds }
            let done = r.finished.filter { $0.subjectID == m.id }.map(\.name), share = Int((m.seconds / max(1, r.seconds) * 100).rounded())
            let paged = mine.flatMap(\.shares).filter { ($0.pages ?? 0) > 0 }, n = paged.reduce(0) { $0 + ($1.pages ?? 0) }
            let each = n > 0 ? paged.reduce(0) { $0 + $1.seconds } / Double(n) : nil
            VStack(spacing: 0) {
                Text(verbatim: m.name).font(Print.caps(50)).lineLimit(1).minimumScaleFactor(0.4).padding(.top, 36)
                Text(verbatim: Lang.f("%@ in %@ sittings, %@ of the %@", dur(m.seconds), Fmt.num(m.sessions), "\(share)%", span)).font(Print.italic(16)).foregroundStyle(Print.soft).padding(.top, 3)
                ZStack {
                    Rectangle().fill(Color(red: 1, green: 0.99, blue: 0.965).opacity(0.62))
                    ArtIcon(name: picture(m.id), size: 252)
                    VStack { Spacer(); HStack { Text(verbatim: Lang.t("Fig. 1")); Spacer(); Text(verbatim: Lang.t("after nature")) } }.font(Print.italic(13)).padding(.horizontal, 20).padding(.bottom, 14)
                }
                .frame(width: 428, height: 336)
                .overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 1)).overlay(Rectangle().strokeBorder(Print.faint, lineWidth: 0.7).padding(6))
                .padding(.top, 26)
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    row(Lang.t("Before"), m.before >= 60 ? dur(m.before) + " " + Lang.f("in the %@ before", span) : Lang.f("nothing in the %@ before", span))
                    if n > 0 { row(Lang.t("Slides"), Lang.grouped(n)) }
                    if let each { row(Lang.t("One slide"), Fmt.clock(each) + (r.pace.map { abs($0) >= 0.03 ? ", " + Lang.f($0 < 0 ? "%@ faster than before" : "%@ slower than before", "\(Int((abs($0) * 100).rounded()))%") : "" } ?? "")) }
                    if let long { row(Lang.t("Longest"), Lang.f("%@ on %@", dur(long.activeSeconds), r.day(long.startedAt))) }
                    if !done.isEmpty { row(Lang.t("Finished"), Lang.list(done)) }
                }
                .padding(.bottom, 34)
            }
        }
    }
    private func row(_ t: String, _ v: String) -> some View {
        VStack(spacing: 0) {
            hair
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: t).font(Print.italic(16)).foregroundStyle(Print.soft).frame(width: 128, alignment: .leading)
                Text(verbatim: v).font(Print.text(16)).lineLimit(2).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
        }
    }

    private var shelf: some View {
        let l = Array(r.subjects.prefix(7)), top = max(1, l.first?.seconds ?? 1)
        return VStack(alignment: .leading, spacing: 0) {
            title(l.count == 1 ? Lang.t("One subject") : Lang.f("%@ subjects", Fmt.num(r.subjects.count)), Lang.t("The thicker the book, the longer you were in it."))
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(l) { s in
                    let k = s.seconds / top, w = 38 + 40 * k, h = 238 + 130 * k.squareRoot()
                    Spine(name: s.name, foot: s.seconds >= 3600 ? "\(Int((s.seconds / 3600).rounded()))" + Lang.t("unit.hours") : dur(s.seconds), colour: dye(s.id)).frame(width: w, height: h)
                }
                if l.count < 6 { Spine(name: "", foot: "", colour: Color(red: 0.42, green: 0.36, blue: 0.29)).frame(width: 38, height: 226).rotationEffect(.degrees(8.5), anchor: .bottomLeading).padding(.leading, 34) }
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: 500, height: 378, alignment: .bottom)
            .padding(.top, 6)
            LinearGradient(colors: [Color(red: 0.68, green: 0.49, blue: 0.31), Color(red: 0.49, green: 0.33, blue: 0.19)], startPoint: .top, endPoint: .bottom)
                .frame(width: 640, height: 16).shadow(color: Color(red: 0.24, green: 0.14, blue: 0.05).opacity(0.35), radius: 7, y: 6).padding(.leading, -60)
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                ForEach(l.prefix(3)) { s in
                    let d = s.seconds - s.before
                    hair
                    HStack(spacing: 0) {
                        Text(verbatim: s.name).font(Print.text(16)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 8)
                        Text(verbatim: s.before < 60 ? Lang.t("new") : (d >= 0 ? "+" : "−") + dur(abs(d))).font(Print.italic(15)).foregroundStyle(Print.soft).frame(width: 110, alignment: .leading)
                        Text(verbatim: dur(s.seconds)).font(Print.figure(16)).frame(width: 90, alignment: .trailing)
                    }
                    .frame(height: 36)
                }
            }
            .padding(.bottom, 34)
        }
    }

    // MARK: Hours

    private var hours: some View {
        let top = max(1, r.hours.max() ?? 1), peak = r.peak, on = Set((0..<3).map { (peak + $0) % 24 })
        let name = r.bird == .owl ? "A night owl" : r.bird == .rooster ? "Up with the rooster" : r.bird == .sun ? "A child of the day" : "An evening worker"
        return VStack(spacing: 0) {
            Text(verbatim: Lang.t(name)).font(Print.title(50)).lineLimit(1).minimumScaleFactor(0.5).padding(.top, 38)
            ZStack {
                Canvas { c, size in
                    let m = CGPoint(x: size.width / 2, y: size.height / 2), inner = 108.0
                    c.stroke(Path(ellipseIn: CGRect(x: m.x - inner, y: m.y - inner, width: inner * 2, height: inner * 2)), with: .color(Print.ink), lineWidth: 1.2)
                    for h in 0..<24 {
                        let a = (Double(h) + 0.5) / 24 * 2 * .pi - .pi / 2, some = r.hours[h] >= 60, long = some ? 10 + r.hours[h] / top * 98 : 9
                        var p = Path()
                        p.move(to: CGPoint(x: m.x + cos(a) * (inner + 1), y: m.y + sin(a) * (inner + 1)))
                        p.addLine(to: CGPoint(x: m.x + cos(a) * (inner + long), y: m.y + sin(a) * (inner + long)))
                        c.stroke(p, with: .color(!some ? Print.ink.opacity(0.22) : on.contains(h) ? spot : Print.ink), lineWidth: some ? 15 : 1.8)
                        if h % 3 == 0 {
                            let b = Double(h) / 24 * 2 * .pi - .pi / 2
                            c.draw(Text(verbatim: "\(h)").font(Print.numeral(15)).foregroundStyle(Print.ink), at: CGPoint(x: m.x + cos(b) * (inner - 17), y: m.y + sin(b) * (inner - 17)))
                        }
                    }
                }
                ArtIcon(name: r.bird.rawValue, size: 116)
            }
            .frame(width: 470, height: 470)
            .environment(\.layoutDirection, .leftToRight)
            Spacer(minLength: 0)
            Text(verbatim: Lang.f("%@ to %@", "\(peak):00", "\((peak + 3) % 24):00")).font(Print.figure(25))
            Text(verbatim: Lang.f("Three hours of the day that hold %@ of the whole %@.", "\(Int((r.peakShare * 100).rounded()))%", span)).font(Print.italic(16)).foregroundStyle(Print.soft).multilineTextAlignment(.center).padding(.top, 4).padding(.bottom, 44)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Staying and stopping

    private var staying: some View {
        let s = r.stops
        return VStack(alignment: .leading, spacing: 0) {
            label(Lang.t("The longest sitting")).padding(.top, 44)
            if let l = r.longest {
                HStack(alignment: .center, spacing: 18) {
                    Text(verbatim: dur(l.seconds)).font(Print.figure(72)).lineLimit(1).minimumScaleFactor(0.5).layoutPriority(1)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: Lang.f("%@, with %@.", r.day(l.date), l.subject)).font(Print.text(16)).lineSpacing(3)
                        if s.longestRun >= 300, s.count > 0 { Text(verbatim: Lang.f("Without a single stop: %@.", dur(s.longestRun))).font(Print.text(16)).foregroundStyle(Print.soft) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 2)
            }
            hair.padding(.top, 24).padding(.bottom, 24)
            if s.count > 0 {
                label(Lang.t("The clock stood still"))
                Text(verbatim: dur(s.stopped)).font(Print.figure(58)).padding(.top, 2)
                Text(verbatim: Lang.f("in %@ stops, %@ for each hour studied", Fmt.num(s.count), dur(max(60, s.perHour * 60)))).font(Print.italic(16)).foregroundStyle(Print.soft)
                GeometryReader { g in
                    let all = max(1, s.stopped), w = g.size.width - 8
                    HStack(spacing: 4) {
                        ForEach(Array([(s.lost, Print.lost), (s.needed, Print.needed), (s.unsaid, Print.ink.opacity(0.28))].enumerated()), id: \.offset) { _, x in if x.0 / all > 0.004 { Rectangle().fill(x.1).frame(width: max(3, w * x.0 / all)) } }
                    }
                }
                .frame(height: 24).padding(.top, 22).padding(.bottom, 10)
                ForEach(s.groups.prefix(6)) { g in
                    let c = g.reason == nil ? Print.ink.opacity(0.4) : g.reason!.lost ? Print.lost : Print.needed
                    VStack(spacing: 0) {
                        hair
                        HStack(spacing: 12) {
                            Circle().fill(c).frame(width: 10, height: 10)
                            (Text(verbatim: g.reason?.title ?? Lang.t("Not said")).font(Print.text(16)) + Text(verbatim: g.reason == nil ? "" : "  " + Lang.t(g.reason!.lost ? "slipped away" : "needed")).font(Print.italic(15)).foregroundStyle(Print.soft)).lineLimit(1)
                            Spacer(minLength: 6)
                            Text(verbatim: dur(g.seconds)).font(Print.figure(16))
                        }
                        .frame(height: 37)
                    }
                }
            } else {
                // from before the stops were counted: how long the sittings were
                let l = Dictionary(grouping: content.store.sessions.filter { r.period.interval.contains($0.startedAt) }) { $0.sitting?.id ?? $0.id }.values.compactMap { $0.first?.sittingSeconds }
                let bins: [(String, Int)] = [(Lang.t("Up to half an hour"), l.filter { $0 <= 1800 }.count), (Lang.t("Up to an hour"), l.filter { $0 > 1800 && $0 <= 3600 }.count), (Lang.t("Up to an hour and a half"), l.filter { $0 > 3600 && $0 <= 5400 }.count),
                                             (Lang.t("Up to two hours"), l.filter { $0 > 5400 && $0 <= 7200 }.count), (Lang.t("More than two hours"), l.filter { $0 > 7200 }.count)], top = max(1, bins.map(\.1).max() ?? 1)
                label(Lang.t("How long you stayed"))
                Text(verbatim: dur(r.seconds / Double(max(1, r.sessions)))).font(Print.figure(58)).padding(.top, 2)
                Text(verbatim: Lang.t("on average, each time you sat down")).font(Print.italic(16)).foregroundStyle(Print.soft).padding(.bottom, 18)
                ForEach(Array(bins.enumerated()), id: \.offset) { _, b in
                    VStack(spacing: 0) {
                        hair
                        HStack(spacing: 12) {
                            Text(verbatim: b.0).font(Print.text(16)).frame(width: 206, alignment: .leading)
                            Rectangle().fill(spot).frame(width: 200 * CGFloat(b.1) / CGFloat(top), height: 12)
                            Spacer(minLength: 0)
                            Text(verbatim: Fmt.num(b.1)).font(Print.numeral(16))
                        }
                        .frame(height: 42)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Coffee

    private var coffee: some View {
        let n = r.cups, shown = min(n, 80), across = n <= 12 ? 5 : n <= 30 ? 7 : n <= 48 ? 8 : 10, size = 500 / CGFloat(across), top = r.cupDays.max { ($0.value, $1.key) < ($1.value, $0.key) }
        return ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 0) {
                title(n == 1 ? Lang.t("One cup") : Lang.f("%@ cups", Fmt.num(n)), top.map { $0.value > 1 ? Lang.f("%@ of them on %@.", Fmt.num($0.value), r.day($0.key)) : Lang.f("On %@ days.", Fmt.num(r.cupDays.count)) })
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(size), spacing: 0), count: across), spacing: 0) {
                    ForEach(0..<shown, id: \.self) { i in ArtIcon(name: "coffee", size: size * 0.82).rotationEffect(.degrees([-4, 3, -2, 5, -3, 2, 4, -5, 1, -1][i * 7 % 10])).frame(width: size, height: size) }
                }
                .padding(.top, 20)
                if n > shown { Text(verbatim: Lang.f("and %@ more", Fmt.num(n - shown))).font(Print.italic(15)).foregroundStyle(Print.soft).padding(.top, 6) }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            VStack(alignment: .leading, spacing: 16) {
                hair
                if let i = content.coffee, let c = i.change, abs(c) >= 0.05 {
                    HStack(spacing: 18) {
                        Text(verbatim: "\(c > 0 ? "+" : "−")\(Int((abs(c) * 100).rounded()))%").font(Print.numeral(44)).foregroundStyle(spot).fixedSize()
                        Text(verbatim: Lang.f(c > 0 ? "In the three hours after a cup you study %@, more than at the same time without one." : "In the three hours after a cup you study %@, less than at the same time without one.", dur(i.after))).font(Print.text(16)).lineSpacing(4)
                    }
                } else {
                    Text(verbatim: Lang.f("One cup for every %@ of study.", dur(r.seconds / Double(max(1, n))))).font(Print.text(17))
                }
            }
            .padding(.bottom, 44)
        }
    }

    // MARK: How you studied

    private var recipe: some View {
        let all = r.ways.reduce(0) { $0 + $1.seconds }, l = Array(r.ways.prefix(6))
        return VStack(alignment: .leading, spacing: 0) {
            title(Lang.t(l.isEmpty ? "A blank card" : "How to make it"), Lang.t(l.isEmpty ? "Choose how you study when you start, and the recipe writes itself." : "One session at a time, served at a desk."))
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(verbatim: Lang.t("Take")).font(Print.sub(22))
                    Spacer()
                    ArtIcon(name: "quill", size: 44)
                }
                .padding(.bottom, 6)
                ForEach(Array(l.enumerated()), id: \.offset) { i, w in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(verbatim: w.seconds < 900 ? Lang.t("a pinch") : dur(w.seconds)).font(Print.figure(17)).foregroundStyle(spot).frame(width: 104, alignment: .leading)
                        Text(verbatim: Lang.f("of %@", w.way.title)).font(Print.text(18)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        Text(verbatim: "\(Int((w.seconds / max(1, all) * 100).rounded()))%").font(Print.italic(15)).foregroundStyle(Print.soft)
                    }
                    .frame(height: 44)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color(red: 0.42, green: 0.56, blue: 0.70).opacity(0.42)).frame(height: 1) }
                }
                Text(verbatim: Lang.t("Stir every day. Do not leave the phone in the pot. Let it rest overnight, it tastes better in the morning.")).font(Print.italic(17)).lineSpacing(6).padding(.top, 22)
            }
            .padding(26)
            .background(Color(red: 0.995, green: 0.982, blue: 0.95))
            .overlay(alignment: .top) { Rectangle().fill(Print.lost.opacity(0.6)).frame(height: 1.5).padding(.top, 78) }
            .compositingGroup()
            .shadow(color: Color(red: 0.24, green: 0.14, blue: 0.05).opacity(0.28), radius: 7, y: 5)
            .rotationEffect(.degrees(0.8))
            .padding(.top, 30)
            Spacer(minLength: 0)
        }
    }

    // MARK: Achievements

    private var stamps: some View {
        let won = r.awards.compactMap { a in AchievementInfo.info(a.key).map { ($0, a.date) } }, many = won.count > 4, shown = Array(won.prefix(many ? 9 : 4)), w: CGFloat = many ? 146 : 204
        let washes: [Color] = [Color(red: 0.81, green: 0.88, blue: 0.81), Color(red: 0.91, green: 0.81, blue: 0.65), Color(red: 0.79, green: 0.81, blue: 0.89), Color(red: 0.93, green: 0.82, blue: 0.77), Color(red: 0.85, green: 0.80, blue: 0.88), Color(red: 0.76, green: 0.86, blue: 0.88)]
        let near = content.feats.prefix(won.isEmpty ? 4 : 1)
        return ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 0) {
                title(Lang.t(won.isEmpty ? "Not issued yet" : "Collected"), won.isEmpty ? Lang.t("These are the closest. They are waiting for you to finish them.") : nil)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(w), spacing: many ? 26 : 40), count: many ? 3 : 2), spacing: many ? 18 : 24) {
                    if won.isEmpty {
                        ForEach(Array(near.enumerated()), id: \.offset) { i, f in Stamp(picture: f.info.image ?? "medal", name: Lang.t(f.info.title), note: f.progress, wash: Print.ink.opacity(0.05), width: w, issued: false).rotationEffect(.degrees([-1.6, 1.3, 1.1, -1.2][i % 4])) }
                    } else {
                        ForEach(Array(shown.enumerated()), id: \.offset) { i, x in Stamp(picture: x.0.image ?? "medal", name: Lang.t(x.0.title), note: r.day(x.1), wash: washes[i % washes.count], width: w).rotationEffect(.degrees([-2, 1.6, 1.2, -1.4, 0.8, -1, 1.5, -0.7, 1][i % 9])) }
                    }
                }
                .frame(width: 500).padding(.top, 24)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            if !won.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    if won.count > shown.count { Text(verbatim: Lang.f("and %@ more", Fmt.num(won.count - shown.count))) }
                    if let f = near.first { Text(verbatim: Lang.f("The next one is close: %@, %@.", Lang.t(f.info.title), f.progress)) }
                }
                .font(Print.italic(15)).foregroundStyle(Print.soft).padding(.bottom, 32).padding(.trailing, 40)
            }
        }
    }

    // MARK: Finished lectures and records

    private var crossed: some View {
        let l = r.finished, most = r.records.isEmpty ? 14 : 11, shown = Array(l.suffix(most))
        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                title(l.count == 1 ? Lang.t("One lecture") : Lang.f("%@ lectures", Fmt.num(l.count)))
                VStack(spacing: 0) {
                    ForEach(shown) { p in
                        HStack(spacing: 12) {
                            Tick().stroke(spot, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)).frame(width: 20, height: 16)
                            Text(verbatim: p.name).font(Print.text(17)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 8)
                            Text(verbatim: content.store.displayName(p.subjectID)).font(Print.italic(15)).foregroundStyle(Print.soft).lineLimit(1).fixedSize()
                        }
                        .frame(height: 37)
                        .overlay(alignment: .bottom) { hair }
                    }
                }
                .padding(.top, 18)
                if l.count > shown.count { Text(verbatim: Lang.f("and %@ more", Fmt.num(l.count - shown.count))).font(Print.italic(15)).foregroundStyle(Print.soft).padding(.top, 8) }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            records.padding(.bottom, 36)
        }
    }

    @ViewBuilder private var records: some View {
        if !r.records.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 12) {
                ForEach(r.records.prefix(4)) { x in
                    HStack(spacing: 11) {
                        ArtIcon(name: x.picture, size: 44)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: x.title).font(Print.italic(14)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(verbatim: x.value).font(Print.figure(21))
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(11)
                    .overlay(Rectangle().strokeBorder(Print.ink, lineWidth: 1))
                }
            }
            .background(Print.paper.opacity(0.6))
        }
    }

    // MARK: Notes

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            title(Lang.t("You wrote"))
            VStack(alignment: .leading, spacing: 22) {
                ForEach(Array(r.words.suffix(4).enumerated()), id: \.offset) { _, w in
                    HStack(alignment: .top, spacing: 14) {
                        Rectangle().fill(spot).frame(width: 2)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: w.text).font(Print.italic(19)).lineSpacing(6).lineLimit(4)
                            Text(verbatim: r.day(w.date)).font(Print.text(14)).foregroundStyle(Print.soft)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 28)
            Spacer(minLength: 0)
        }
    }

    // MARK: What comes next

    private var ahead: some View {
        let next = r.period.next, need = r.seconds / Double(max(1, next.days))
        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                title(kind == .week ? Lang.t("The week ahead") : next.title)
                if r.ahead.isEmpty {
                    HStack(spacing: 16) {
                        ArtIcon(name: "compass", size: 74)
                        Text(verbatim: Lang.t("No lectures are planned for the coming days. Bring in your timetable, and this page tells you what waits.")).font(Print.text(17)).lineSpacing(5)
                    }
                    .padding(.top, 28)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(r.ahead.prefix(6).enumerated()), id: \.offset) { _, x in
                            HStack(spacing: 0) {
                                Text(verbatim: weekday(x.day)).font(Print.text(17)).frame(width: 118, alignment: .leading)
                                HStack(spacing: 6) {
                                    ForEach(0..<min(8, x.count), id: \.self) { _ in
                                        RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.995, green: 0.982, blue: 0.95)).frame(width: 21, height: 27)
                                            .overlay(alignment: .bottom) { spot.opacity(0.55).frame(height: 7) }
                                            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Print.ink, lineWidth: 1.2))
                                    }
                                }
                                Spacer(minLength: 0)
                                Text(verbatim: Lang.f("%@ lectures", Fmt.num(x.count))).font(Print.italic(16)).foregroundStyle(Print.soft)
                            }
                            .frame(height: 47)
                            .overlay(alignment: .bottom) { hair }
                        }
                    }
                    .padding(.top, 20)
                }
                VStack(alignment: .leading, spacing: 8) {
                    if let e = r.exam { Text(verbatim: e.days == 0 ? Lang.f("The exam of committee %@ is today.", e.name) : Lang.f("The exam of committee %@ is in %@ days.", e.name, Fmt.num(e.days))) }
                    if r.seconds >= 3600 { Text(verbatim: Lang.f("To beat this %@ you need more than %@. That is %@ a day.", span, dur(r.seconds), dur(need))) }
                }
                .font(Print.text(17)).lineSpacing(5).fixedSize(horizontal: false, vertical: true).padding(.top, 26)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            VStack(spacing: 18) {
                Rectangle().fill(spot).frame(width: 44, height: 2)
                Text(verbatim: Lang.t(Motivation.line(for: r.period.start))).font(Print.sub(24)).lineSpacing(6).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20).padding(.bottom, 50)
        }
    }

    // MARK: How it was made

    private var colophon: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ArtIcon(name: r.isEmpty ? "candle" : r.subjects.first.map { picture($0.id) } ?? "books", size: 74).modifier(Engraving())
            Text(verbatim: Lang.f("This is volume %@ of your %@.", Fmt.num(content.volume), Lang.t(kind == .week ? "weeks" : kind == .month ? "months" : "years"))).font(Print.sub(21)).padding(.top, 20)
            Text(verbatim: Lang.t("Every number in it comes from your own clock. Nothing was rounded in your favour.")).font(Print.text(16)).lineSpacing(5).multilineTextAlignment(.center).padding(.top, 12)
            Text(verbatim: Lang.f("Printed on %@ in an edition of one.", Lang.date("EEEE, d MMMM yyyy", printed))).font(Print.italic(15)).foregroundStyle(Print.soft).multilineTextAlignment(.center).padding(.top, 12)
            dash.padding(.vertical, 28)
            VStack(spacing: 6) {
                Canvas { c, size in
                    // every hour of the period, black where you studied
                    let l = content.store.hourSeconds(), cal = ReviewPeriod.calendar, n = 96
                    let unit = r.period.interval.duration / Double(n), w = size.width / CGFloat(n)
                    for i in 0..<n {
                        let from = r.period.start.addingTimeInterval(Double(i) * unit), to = from.addingTimeInterval(unit)
                        var sum = 0.0, h = cal.dateInterval(of: .hour, for: from)?.start ?? from
                        while h < to { sum += l[h] ?? 0; h = h.addingTimeInterval(3600) }
                        let k = min(1, sum / max(600, unit * 0.5))
                        c.fill(Path(CGRect(x: CGFloat(i) * w, y: 0, width: max(0.7, w * (0.18 + 0.82 * k)), height: size.height)), with: .color(Print.ink))
                    }
                }
                .frame(width: 236, height: 62)
                Text(verbatim: r.period.id.uppercased()).font(.custom("SPChakra-SemiBold", fixedSize: 12)).tracking(2.6)
            }
            .environment(\.layoutDirection, .leftToRight)
            Text(verbatim: Lang.t("Set in Caslon, Fraunces, Playfair and Cinzel.")).font(Print.italic(13)).foregroundStyle(Print.soft).padding(.top, 26)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 40)
    }
}

private extension DayStrips.Piece {
    /// The study colours were chosen for a screen. On paper they are deeper.
    var dye: Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        let grey = (r + g + b) / 3
        func f(_ v: CGFloat) -> Double { Double((v * 0.82 + grey * 0.18) * 0.80) }
        return Color(red: f(r), green: f(g), blue: f(b))
    }
}

// MARK: Things drawn on the pages

/// A world as an engraving in the newspaper.
struct Engraved: View {
    let world: Theme
    var focus: CGFloat = 0.5
    var body: some View {
        GeometryReader { g in
            if let (i, f) = Covers.picture(world, width: 1100) {
                let k = max(g.size.width / i.size.width, g.size.height / i.size.height), w = i.size.width * k, h = i.size.height * k
                Image(uiImage: i).resizable().frame(width: w, height: h).offset(x: -(w - g.size.width) * f.x, y: -(h - g.size.height) * min(0.86, f.y + 0.10))
            }
        }
        .modifier(Engraving())
    }
}

/// The back of a book on the shelf: cloth, gold lines, the title from top to bottom.
struct Spine: View {
    let name: String
    let foot: String
    let colour: Color

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, letters = CGFloat(max(4, name.count)), size = min(w * 0.36, (h - 104) / (letters * 0.70))
            ZStack {
                colour
                LinearGradient(stops: [.init(color: .black.opacity(0.36), location: 0), .init(color: .white.opacity(0.20), location: 0.22), .init(color: .white.opacity(0.05), location: 0.55), .init(color: .black.opacity(0.30), location: 1)], startPoint: .leading, endPoint: .trailing)
                VStack(spacing: 0) {
                    lines.padding(.top, 15)
                    Spacer(minLength: 0)
                    lines.padding(.bottom, foot.isEmpty ? 15 : 40)
                }
                Text(verbatim: name).font(Print.caps(max(8, size))).tracking(Print.spread(0.8)).foregroundStyle(Color(red: 0.985, green: 0.945, blue: 0.86)).lineLimit(1).fixedSize().rotationEffect(.degrees(Lang.isArabic ? -90 : 90)).offset(y: -9)
                VStack { Spacer(); Text(verbatim: foot).font(Print.figure(min(14, w * 0.32))).foregroundStyle(Color(red: 0.985, green: 0.945, blue: 0.86)).lineLimit(1).minimumScaleFactor(0.6).padding(.bottom, 12) }
            }
            .frame(width: w, height: h)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1, bottomTrailingRadius: 1, topTrailingRadius: 3))
        }
    }
    private var lines: some View {
        VStack(spacing: 3.4) { Rectangle().fill(Print.goldLine).frame(height: 1.5); Rectangle().fill(Print.goldLine).frame(height: 0.7) }
    }
}

/// A postage stamp for something you won.
struct Stamp: View {
    let picture: String
    let name: String
    let note: String
    var wash: Color
    var width: CGFloat = 204
    /// Not won yet: only its outline is there.
    var issued = true

    var body: some View {
        let k = width / 204
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                wash
                ArtIcon(name: picture, size: 126 * k).grayscale(issued ? 0 : 1).opacity(issued ? 1 : 0.32)
            }
            .frame(height: 170 * k)
            Text(verbatim: name).font(Print.title(max(12, 16 * k))).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 8 * k)
            Text(verbatim: note).font(Print.italic(max(10.5, 12.5 * k))).foregroundStyle(Print.soft).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 1)
        }
        .padding(14 * k)
        .frame(width: width, height: 242 * k, alignment: .top)
        .background {
            if issued { Perforated(hole: 4 * k, pitch: 11.4 * k).fill(Color(red: 0.99, green: 0.972, blue: 0.93)).shadow(color: Color(red: 0.24, green: 0.14, blue: 0.05).opacity(0.36), radius: 2.5, y: 2) }
            else { Perforated(hole: 4 * k, pitch: 11.4 * k).stroke(Print.ink.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 3])) }
        }
    }
}

/// A rectangle with teeth.
struct Perforated: Shape {
    var hole: CGFloat
    var pitch: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: r.origin)
        func edge(_ a: CGPoint, _ b: CGPoint, inward n: CGVector) {
            let dx = b.x - a.x, dy = b.y - a.y, long = hypot(dx, dy), count = max(1, Int(long / pitch)), step = long / CGFloat(count), d = CGVector(dx: dx / long, dy: dy / long)
            for i in 0..<count {
                let c = CGPoint(x: a.x + d.dx * step * (CGFloat(i) + 0.5), y: a.y + d.dy * step * (CGFloat(i) + 0.5))
                for k in 0...8 {
                    let t = CGFloat.pi * (1 - CGFloat(k) / 8)
                    p.addLine(to: CGPoint(x: c.x + hole * (cos(t) * d.dx + sin(t) * n.dx), y: c.y + hole * (cos(t) * d.dy + sin(t) * n.dy)))
                }
            }
            p.addLine(to: b)
        }
        let a = CGPoint(x: r.minX, y: r.minY), b = CGPoint(x: r.maxX, y: r.minY), c = CGPoint(x: r.maxX, y: r.maxY), d = CGPoint(x: r.minX, y: r.maxY)
        edge(a, b, inward: CGVector(dx: 0, dy: 1)); edge(b, c, inward: CGVector(dx: -1, dy: 0)); edge(c, d, inward: CGVector(dx: 0, dy: -1)); edge(d, a, inward: CGVector(dx: 1, dy: 0))
        p.closeSubpath()
        return p
    }
}

/// A pencil lying on its side.
struct Pencil: View {
    let colour: Color
    var body: some View {
        Canvas { c, s in
            let h = s.height, tip = min(s.width * 0.45, h * 1.35), end = min(s.width * 0.2, h * 0.62), body = max(0, s.width - tip - end * 1.9)
            func band(_ x: CGFloat, _ w: CGFloat, _ y: CGFloat, _ t: CGFloat, _ col: Color) { c.fill(Path(CGRect(x: x, y: h * y, width: w, height: h * t)), with: .color(col)) }
            // rubber and its ring
            c.fill(Path(roundedRect: CGRect(x: 0, y: h * 0.04, width: end * 1.4, height: h * 0.92), cornerRadius: h * 0.24), with: .color(Color(red: 0.86, green: 0.53, blue: 0.50)))
            band(end, end * 0.9, 0, 1, Color(red: 0.76, green: 0.66, blue: 0.44))
            for i in 0..<3 { band(end + end * (0.16 + 0.26 * CGFloat(i)), 1.2, 0, 1, .black.opacity(0.28)) }
            // the painted wood, with light along its edges
            let x = end * 1.9
            band(x, body, 0, 1, colour)
            band(x, body, 0, 0.30, .white.opacity(0.22))
            band(x, body, 0.68, 0.32, .black.opacity(0.22))
            var cone = Path()
            cone.move(to: CGPoint(x: x + body, y: 0)); cone.addLine(to: CGPoint(x: s.width, y: h / 2)); cone.addLine(to: CGPoint(x: x + body, y: h)); cone.closeSubpath()
            c.fill(cone, with: .color(Color(red: 0.90, green: 0.76, blue: 0.56)))
            var lead = Path()
            let k = 0.68
            lead.move(to: CGPoint(x: x + body + tip * k, y: h * k / 2)); lead.addLine(to: CGPoint(x: s.width, y: h / 2)); lead.addLine(to: CGPoint(x: x + body + tip * k, y: h * (1 - k / 2))); lead.closeSubpath()
            c.fill(lead, with: .color(Print.ink))
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A tick made with a pen.
struct Tick: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.58))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.33, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.minX + r.width * 0.52, y: r.minY + r.height * 0.34))
        return p
    }
}

/// A ring drawn by hand round a day.
struct Loop: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.62, y: r.minY))
        p.addCurve(to: CGPoint(x: r.minX, y: r.midY), control1: CGPoint(x: r.minX + r.width * 0.20, y: r.minY - 2), control2: CGPoint(x: r.minX, y: r.minY + r.height * 0.18))
        p.addCurve(to: CGPoint(x: r.midX, y: r.maxY), control1: CGPoint(x: r.minX, y: r.minY + r.height * 0.88), control2: CGPoint(x: r.minX + r.width * 0.22, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.midY), control1: CGPoint(x: r.minX + r.width * 0.84, y: r.maxY), control2: CGPoint(x: r.maxX, y: r.minY + r.height * 0.84))
        p.addCurve(to: CGPoint(x: r.minX + r.width * 0.42, y: r.minY + 3), control1: CGPoint(x: r.maxX, y: r.minY + r.height * 0.16), control2: CGPoint(x: r.minX + r.width * 0.80, y: r.minY + 1))
        return p
    }
}

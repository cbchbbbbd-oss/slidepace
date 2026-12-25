import SwiftUI

/// The worlds as pictures for covers.
@MainActor
enum Covers {
    private static var cache: [(key: String, value: (UIImage, CGPoint))] = []

    static func picture(_ t: Theme, width: CGFloat) -> (UIImage, CGPoint)? {
        let id = t.worldID(.dark), key = "\(id)|\(Int(width))"
        if let i = cache.firstIndex(where: { $0.key == key }) { let x = cache.remove(at: i); cache.append(x); return x.value }
        guard let p = FrameRenderer.still(id, width: width) else { return nil }
        cache.append((key, p))
        // about 60 MB at most: big pictures are not kept for long
        while cache.count > 1, cache.reduce(0, { $0 + $1.value.0.size.width * $1.value.0.size.height }) > 15_000_000 { cache.removeFirst() }
        return p
    }

    /// The colours of a world without its shapes, to lie behind a book. (A handful of dots, drawn large: no blur to work out for every frame.)
    static func haze(_ t: Theme) -> UIImage? {
        guard let i = WorldLibrary.shared.postcard(t.worldID(.dark)) else { return nil }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 20, height: 15), format: f).image { c in
            c.cgContext.interpolationQuality = .high
            i.draw(in: CGRect(x: 0, y: 0, width: 20, height: 15))
        }
    }

    /// Worlds that can be on a cover. Your own come first.
    static func choice(settings: AppSettings) -> [Theme] {
        let there = Theme.all.filter { $0.id != "system" && (WorldLibrary.shared.ids.contains($0.id) || WorldLibrary.shared.my($0.id) != nil) && (!$0.pixel || settings.theme.pixel) }
        let mine = there.filter { $0.group == .mine }
        return mine.count >= 6 ? mine : mine + there.filter { $0.group != .mine }
    }

    /// The cover of a book. Each gets another world, and keeps it.
    static func theme(for p: ReviewPeriod, settings: AppSettings) -> Theme {
        if let id = settings.bookCovers[p.id], let t = Theme.all.first(where: { $0.id == id }) { return t }
        let l = choice(settings: settings)
        guard !l.isEmpty else { return settings.theme }
        // neighbours on the shelf never look the same
        let taken = Set([p.previous.id, p.next.id].compactMap { settings.bookCovers[$0] })
        var i = p.kind == .week ? p.number * 7 + p.year : p.kind == .month ? p.number * 5 + p.year + 3 : p.year + 11
        while l.count > 2, taken.contains(l[abs(i) % l.count].id) { i += 1 }
        return l[abs(i) % l.count]
    }

    /// Writes the choice down, so a new background never changes the books that are on the shelf already.
    static func keep(_ p: ReviewPeriod, settings: AppSettings) { if settings.bookCovers[p.id] == nil { settings.bookCovers[p.id] = theme(for: p, settings: settings).id } }
}

/// The front of a book: the painting of a world, a cloth spine, and a label in gold.
struct BookCover: View {
    let period: ReviewPeriod
    let name: String
    let world: Theme
    /// A small one for the shelf needs a smaller picture.
    var small = false

    private var over: String { period.kind == .week ? Lang.t("Week") : period.kind == .month ? Lang.t("The month of") : Lang.t("The year") }
    private var big: String { period.kind == .week ? Fmt.num(period.number) : period.title }

    var body: some View {
        // an Arabic book has its back on the right
        let cloth = Print.cloth(world), right = Lang.isArabic
        ZStack(alignment: .topLeading) {
            cloth
            if let (i, f) = Covers.picture(world, width: small ? 700 : 1500) {
                let k = max(600 / i.size.width, 800 / i.size.height), w = i.size.width * k, h = i.size.height * k
                Image(uiImage: i).resizable().interpolation(world.pixel ? .none : .high).frame(width: w, height: h).offset(x: -(w - 600) * f.x, y: -(h - 800) * f.y)
            }
            RadialGradient(stops: [.init(color: .black.opacity(0), location: 0.52), .init(color: Color(red: 0.04, green: 0.024, blue: 0.016).opacity(0.58), location: 1)], center: .init(x: 0.55, y: 0.45), startRadius: 0, endRadius: 640)
            LinearGradient(colors: [.clear, Color(red: 0.03, green: 0.02, blue: 0.012).opacity(0.84)], startPoint: .top, endPoint: .bottom).frame(height: 160).offset(y: 640)
            spine(cloth).scaleEffect(x: right ? -1 : 1).offset(x: right ? 530 : 0)
            label(cloth).offset(x: right ? 92 : 138, y: 58)
            if !name.isEmpty {
                Text(verbatim: Lang.isArabic ? name : name.uppercased()).font(Print.caps(27)).tracking(Print.spread(5)).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(Print.gold)
                    .frame(width: 480).offset(x: right ? 37 : 83, y: 722)
            }
        }
        .frame(width: 600, height: 800, alignment: .topLeading)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: right ? 12 : 5, bottomLeadingRadius: right ? 12 : 5, bottomTrailingRadius: right ? 5 : 12, topTrailingRadius: right ? 5 : 12, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Lang.locale)
    }

    private func spine(_ cloth: Color) -> some View {
        ZStack(alignment: .topLeading) {
            cloth.overlay { Grain(name: "cloth", width: 96) }.frame(width: 46, height: 800).compositingGroup()
            LinearGradient(stops: [.init(color: .black.opacity(0.40), location: 0), .init(color: .white.opacity(0.16), location: 0.18), .init(color: .black.opacity(0.08), location: 0.48), .init(color: .black.opacity(0), location: 0.62),
                                   .init(color: .black.opacity(0.55), location: 0.67), .init(color: .black.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing).frame(width: 70, height: 800)
            ForEach([70, 96, 702, 728], id: \.self) { y in
                LinearGradient(colors: [Color(red: 0.55, green: 0.41, blue: 0.21), Color(red: 0.953, green: 0.863, blue: 0.627), Color(red: 0.66, green: 0.50, blue: 0.26)], startPoint: .leading, endPoint: .trailing).frame(width: 46, height: 2).offset(y: CGFloat(y))
            }
        }
    }

    private func label(_ cloth: Color) -> some View {
        ZStack {
            cloth.brightness(-0.05)
            Grain(name: "cloth", width: 96)
            RadialGradient(colors: [.clear, .black.opacity(0.34)], center: .center, startRadius: 70, endRadius: 230)
            Rectangle().strokeBorder(Print.goldLine, lineWidth: 2).padding(9)
            Rectangle().strokeBorder(Print.goldLine, lineWidth: 0.8).padding(15)
            VStack(spacing: 0) {
                Text(verbatim: Lang.isArabic ? over : over.uppercased()).font(Print.caps(15)).tracking(Print.spread(6))
                Text(verbatim: big).font(period.kind == .month ? Print.caps(56) : .custom("SPCinzel-Bold", fixedSize: 90)).tracking(1).lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, 26).frame(height: period.kind == .month ? 78 : 104)
                Text(verbatim: Lang.isArabic ? period.dates : period.dates.uppercased()).font(Print.caps(14)).tracking(Print.spread(2.3)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 26)
            }
            .foregroundStyle(Print.gold)
        }
        .frame(width: 370, height: 226)
        .compositingGroup()
        .shadow(color: .black.opacity(0.5), radius: 9, y: 6)
    }
}

/// One picture that tells the whole period, tall enough for a story.
struct BookStory: View {
    let content: BookContent

    var body: some View {
        let r = content.review, cloth = Print.cloth(content.world)
        ZStack {
            cloth
            if let (i, f) = Covers.picture(content.world, width: 2200) {
                let k = max(540 / i.size.width, 960 / i.size.height), w = i.size.width * k, h = i.size.height * k
                Image(uiImage: i).resizable().frame(width: w, height: h).offset(x: (0.5 - f.x) * (w - 540), y: (0.5 - f.y) * (h - 960))
            }
            LinearGradient(stops: [.init(color: .black.opacity(0.62), location: 0), .init(color: .black.opacity(0.18), location: 0.34), .init(color: .black.opacity(0.30), location: 0.52), .init(color: .black.opacity(0.86), location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Text(verbatim: Lang.isArabic ? r.period.title : r.period.title.uppercased()).font(Print.caps(30)).tracking(Print.spread(6)).foregroundStyle(Print.gold)
                Text(verbatim: r.period.dates).font(Print.italic(17)).foregroundStyle(.white.opacity(0.86)).padding(.top, 5)
                Spacer(minLength: 0)
                Text(verbatim: Fmt.duration(r.seconds)).font(Print.figure(84)).tracking(-2).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(.white)
                Text(verbatim: Lang.t("of study")).font(Print.italic(24)).foregroundStyle(.white.opacity(0.9))
                VStack(spacing: 0) {
                    ForEach(r.subjects.prefix(3)) { s in
                        Rectangle().fill(.white.opacity(0.26)).frame(height: 1)
                        HStack(spacing: 13) {
                            ArtIcon(name: content.store.subject(s.id).map { Art.subject($0) } ?? "books", size: 36)
                            Text(verbatim: s.name).font(Print.text(20)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 6)
                            Text(verbatim: Fmt.duration(s.seconds)).font(Print.figure(20)).fixedSize()
                        }
                        .frame(height: 54)
                    }
                    Rectangle().fill(.white.opacity(0.26)).frame(height: 1)
                }
                .foregroundStyle(.white).padding(.top, 26)
                HStack(spacing: 0) {
                    fact(r.best.map { r.period.kind == .week ? Lang.date("EEEE", $0.date) : Lang.date("d MMM", $0.date) } ?? "–", Lang.t("the best day"))
                    fact("\(r.peak):00", Lang.t("the best hour"))
                    if r.cups > 0 { fact(Fmt.num(r.cups), Lang.t("cups")) } else { fact(Fmt.num(r.studied), Lang.t("days")) }
                }
                .padding(.top, 20)
                if !content.name.isEmpty { Text(verbatim: Lang.isArabic ? content.name : content.name.uppercased()).font(Print.caps(17)).tracking(Print.spread(5)).foregroundStyle(Print.gold).padding(.top, 30) }
            }
            .padding(.horizontal, 44).padding(.top, 74).padding(.bottom, 62)
            .environment(\.layoutDirection, Lang.direction)
        }
        .frame(width: 540, height: 960)
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Lang.locale)
        .environment(\.colorScheme, .dark)
    }

    private func fact(_ v: String, _ t: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: v).font(Print.figure(21)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(.white)
            Text(verbatim: t).font(Print.italic(14)).foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity)
    }
}

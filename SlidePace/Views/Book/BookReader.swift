import SwiftUI
import UIKit

/// Prints pages as pictures: turning them is then as light as turning a photograph, and what you share looks exactly like what you read.
@MainActor
final class BookPrinter: ObservableObject {
    let content: BookContent
    private var pages: [Int: UIImage] = [:]
    private var front: UIImage?
    /// Pixels across a page.
    var pixels: CGFloat = 1100 { didSet { if abs(pixels - oldValue) > 2 { pages = [:]; front = nil } } }

    init(_ content: BookContent) { self.content = content }

    static func picture(_ v: some View, size: CGSize, scale: CGFloat, clear: Bool = false) -> UIImage {
        let r = ImageRenderer(content: v.environment(\.theme, AppSettings.shared.theme).environmentObject(Store.shared))
        r.proposedSize = ProposedViewSize(size)
        r.scale = scale
        r.isOpaque = !clear
        return r.uiImage ?? UIImage()
    }

    func print(_ i: Int, scale: CGFloat) -> UIImage { Self.picture(BookPageView(content: content, index: i), size: Print.size, scale: scale) }

    func page(_ i: Int) -> UIImage {
        guard content.pages.indices.contains(i) else { return UIImage() }
        if let p = pages[i] { return p }
        let p = print(i, scale: pixels / Print.size.width)
        // what is far away can be printed again
        if pages.count > 9, let far = pages.keys.max(by: { abs($0 - i) < abs($1 - i) }) { pages[far] = nil }
        pages[i] = p
        return p
    }

    var cover: UIImage {
        if let f = front { return f }
        let f = Self.cover(content.review.period, name: content.name, world: content.world, scale: pixels / Print.size.width)
        front = f
        return f
    }

    static func cover(_ p: ReviewPeriod, name: String, world: Theme, scale: CGFloat, small: Bool = false) -> UIImage {
        picture(BookCover(period: p, name: name, world: world, small: small), size: Print.size, scale: scale, clear: true)
    }

    /// The next pages are printed while you read, one at a time.
    func ahead(of i: Int) async {
        for n in [i + 2, i + 3, i - 1, i - 2] where content.pages.indices.contains(n) && pages[n] == nil {
            try? await Task.sleep(for: .milliseconds(60))
            if Task.isCancelled { return }
            _ = page(n)
        }
    }

    // MARK: Files to share

    private var title: String { "SlidePace \(content.review.period.id)" }
    private func write(_ d: Data?, _ name: String) -> URL? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Books", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent(name)
        guard let d, (try? d.write(to: u, options: .atomic)) != nil else { return nil }
        return u
    }

    func file(page i: Int) -> URL? { write(print(i, scale: 3).jpegData(compressionQuality: 0.92), "\(title) page \(i + 1).jpg") }

    func file(spread i: Int) -> URL? {
        let left = Lang.isArabic ? i + 1 : i, right = Lang.isArabic ? i : i + 1, f = UIGraphicsImageRendererFormat()
        f.scale = 2.4; f.opaque = true
        let both = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 800), format: f).image { _ in
            print(left, scale: 2.4).draw(in: CGRect(x: 0, y: 0, width: 600, height: 800))
            print(right, scale: 2.4).draw(in: CGRect(x: 600, y: 0, width: 600, height: 800))
        }
        return write(both.jpegData(compressionQuality: 0.92), "\(title) pages \(i + 1)-\(i + 2).jpg")
    }

    func story() -> UIImage { Self.picture(BookStory(content: content), size: CGSize(width: 540, height: 960), scale: 2) }
    func fileOfStory() -> URL? { write(story().jpegData(compressionQuality: 0.92), "\(title) story.jpg") }

    /// Cover and pages as one PDF.
    func fileOfAll(_ step: @escaping (Double) -> Void) async -> URL? {
        let box = CGRect(origin: .zero, size: Print.size), all = content.pages.count + 1
        var sheets: [Data] = []
        for i in 0..<all {
            autoreleasepool { if let d = (i == 0 ? Self.cover(content.review.period, name: content.name, world: content.world, scale: 2.2) : print(i - 1, scale: 2.2)).jpegData(compressionQuality: 0.88) { sheets.append(d) } }
            step(Double(i + 1) / Double(all))
            await Task.yield()
        }
        let d = UIGraphicsPDFRenderer(bounds: box).pdfData { c in for s in sheets { c.beginPage(); UIImage(data: s)?.draw(in: box) } }
        return write(d, "\(title).pdf")
    }
}

/// The pages, turned with a finger like real paper.
struct PageCurl: UIViewControllerRepresentable {
    let printer: BookPrinter
    /// Two pages side by side.
    let double: Bool
    /// The first page of the open spread.
    @Binding var index: Int

    private var count: Int { printer.content.pages.count }
    /// Pages lie on the table from left to right; an Arabic book begins on the right.
    static func place(_ i: Int, of n: Int) -> Int { Lang.isArabic ? n - 1 - i : i }

    func makeCoordinator() -> Guide { Guide(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let v = UIPageViewController(transitionStyle: .pageCurl, navigationOrientation: .horizontal,
                                     options: [.spineLocation: NSNumber(value: (double ? UIPageViewController.SpineLocation.mid : .min).rawValue)])
        v.isDoubleSided = double
        v.dataSource = context.coordinator
        v.delegate = context.coordinator
        v.view.backgroundColor = .clear
        context.coordinator.show(index, in: v, animated: false)
        return v
    }

    func updateUIViewController(_ v: UIPageViewController, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.shown != index { context.coordinator.show(index, in: v, animated: !UIAccessibility.isReduceMotionEnabled) }
    }

    @MainActor
    final class Guide: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageCurl
        private(set) var shown = -1
        private var turning = false
        init(_ p: PageCurl) { parent = p }

        private func sheet(_ place: Int) -> Sheet? {
            guard (0..<parent.count).contains(place) else { return nil }
            let i = PageCurl.place(place, of: parent.count)
            return Sheet(place: place, page: i, picture: parent.printer.page(i), outer: parent.double ? (place % 2 == 0 ? .left : .right) : .right)
        }

        func show(_ index: Int, in v: UIPageViewController, animated: Bool) {
            guard !turning else { return }
            let old = shown, step = parent.double ? 2 : 1
            shown = index
            let place = PageCurl.place(index, of: parent.count), first = parent.double ? place - place % 2 : place
            let sheets = (0..<step).compactMap { sheet(first + $0) }
            guard sheets.count == step else { return }
            let forward = (index > old) != Lang.isArabic
            turning = animated
            v.setViewControllers(sheets, direction: forward ? .forward : .reverse, animated: animated) { [weak self] _ in DispatchQueue.main.async { self?.turning = false } }
        }

        func pageViewController(_ v: UIPageViewController, viewControllerBefore c: UIViewController) -> UIViewController? { (c as? Sheet).flatMap { sheet($0.place - 1) } }
        func pageViewController(_ v: UIPageViewController, viewControllerAfter c: UIViewController) -> UIViewController? { (c as? Sheet).flatMap { sheet($0.place + 1) } }

        func pageViewController(_ v: UIPageViewController, didFinishAnimating finished: Bool, previousViewControllers: [UIViewController], transitionCompleted done: Bool) {
            guard done, let pages = v.viewControllers?.compactMap({ ($0 as? Sheet)?.page }), let first = pages.min() else { return }
            shown = first
            parent.index = first
        }
    }

    final class Sheet: UIViewController {
        enum Edge { case left, right }
        let place: Int, page: Int
        private let picture: UIImage, outer: Edge
        init(place: Int, page: Int, picture: UIImage, outer: Edge) { self.place = place; self.page = page; self.picture = picture; self.outer = outer; super.init(nibName: nil, bundle: nil) }
        required init?(coder: NSCoder) { nil }
        override func loadView() {
            let v = UIImageView(image: picture)
            v.contentMode = .scaleToFill
            v.isUserInteractionEnabled = true
            v.backgroundColor = UIColor(Print.paper)
            v.clipsToBounds = true
            v.layer.cornerRadius = 4
            v.layer.maskedCorners = outer == .left ? [.layerMinXMinYCorner, .layerMinXMaxYCorner] : [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            v.isAccessibilityElement = true
            v.accessibilityIdentifier = "bookPage-\(page + 1)"
            v.accessibilityLabel = Lang.f("Page %@", Fmt.num(page + 1))
            view = v
        }
    }
}

/// The cover turning round the back of the book, and the two pages that come to light.
private struct Turning: View, Animatable {
    /// 0 closed, 1 open.
    var open: Double
    let cover: UIImage
    /// The two pages of the spread, as they lie from left to right.
    let left: UIImage, right: UIImage
    let page: CGSize
    var animatableData: Double { get { open } set { open = newValue } }

    var body: some View {
        let arabic = Lang.isArabic, angle = open * 180, side: CGFloat = arabic ? -1 : 1
        ZStack {
            // under the closed cover it would show at the rounded corners
            sheet(arabic ? left : right).opacity(open > 0 ? 1 : 0)
            Group {
                if angle < 90 { Image(uiImage: cover).resizable().frame(width: page.width, height: page.height) } else { sheet(arabic ? right : left).scaleEffect(x: -1) }
            }
            .shadow(color: .black.opacity(0.35 * sin(open * .pi)), radius: 24)
            .rotation3DEffect(.degrees(-angle * side), axis: (x: 0, y: 1, z: 0), anchor: arabic ? .trailing : .leading, perspective: 0.32)
        }
        .offset(x: open * page.width / 2 * side)
    }
    private func sheet(_ i: UIImage) -> some View { Image(uiImage: i).resizable().frame(width: page.width, height: page.height) }
}

/// The edges of all the pages under the open one: more on the right at the beginning, more on the left at the end.
private struct Stack: View {
    let read: Double
    let page: CGSize
    var body: some View {
        let most: CGFloat = 11, l = 2 + (most - 2) * read, r = 2 + (most - 2) * (1 - read)
        HStack(spacing: 0) {
            edges(l).frame(width: l)
            Color.clear.frame(width: page.width * 2)
            edges(r).frame(width: r)
        }
        .frame(height: page.height - 5)
        .offset(x: (r - l) / 2, y: 1)
        .environment(\.layoutDirection, .leftToRight)
    }
    private func edges(_ w: CGFloat) -> some View {
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(red: 0.90, green: 0.85, blue: 0.75)))
            for x in stride(from: 0.8, to: s.width, by: 1.6) { c.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: s.height)), with: .color(Color(red: 0.45, green: 0.34, blue: 0.22).opacity(0.55))) }
        }
    }
}

/// A book, opened.
struct BookReader: View {
    let period: ReviewPeriod
    let onClose: () -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var settings: AppSettings
    @State private var printer: BookPrinter?
    @State private var index = 0
    @State private var open = 0.0
    @State private var settled = false
    /// The first two pages are printed.
    @State private var ready = false
    @State private var haze: UIImage?
    @State private var files: Shared?
    @State private var printing: Double?
    @State private var choosing = false
    @Environment(\.displayScale) private var pixel

    struct Shared: Identifiable { let id = UUID(); let urls: [URL] }

    var body: some View {
        GeometryReader { geo in
            let double = geo.size.width > geo.size.height && geo.size.width >= 820
            let wide = double ? (geo.size.width - 84) / 2 : geo.size.width - 44, w = min(wide, (geo.size.height - 128) * 0.75), page = CGSize(width: w, height: w / 0.75)
            ZStack {
                table
                if let printer {
                    book(printer, page: page, double: double).position(x: geo.size.width / 2, y: geo.size.height / 2 + 4)
                } else { ProgressView().controlSize(.large).tint(.white) }
                controls(double: double, size: geo.size)
            }
            .task(id: "\(Int(w))-\(double)") { await start(width: w, double: double) }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .sheet(item: $files) { f in ShareFiles(urls: f.urls).presentationDetents([.medium, .large]).ignoresSafeArea() }
        .sheet(isPresented: $choosing) { CoverPicker(period: period) { repaint() }.environmentObject(settings).appEnvironment(settings) }
        .overlay(alignment: .bottomLeading) {
            if LaunchOptions.isUITest {
                VStack(spacing: 0) {
                    TestProbe(id: "bookIndex", value: Fmt.num(index))
                    TestProbe(id: "bookState", value: settled ? "open" : open > 0 ? "opening" : "closed")
                    TestProbe(id: "bookCount", value: Fmt.num(printer?.content.pages.count ?? 0))
                    TestProbe(id: "bookFiles", value: files.map { $0.urls.map(\.lastPathComponent).joined(separator: ",") } ?? "-")
                }
            }
        }
    }

    // MARK: Opening and closing

    private func start(width: CGFloat, double: Bool) async {
        let first = printer == nil
        let p = printer ?? BookPrinter(BookContent(period: period, store: store, settings: settings))
        p.pixels = (width * pixel).rounded()
        // the page on top stays on top when the iPad is turned
        if double { index -= index % 2 }
        guard first else { return }
        // the screen has slid in; the closed book lies on the table; the first pages are printed while you look at it
        try? await Task.sleep(for: .milliseconds(250))
        haze = Covers.haze(p.content.world)
        _ = p.cover
        withAnimation(.easeOut(duration: 0.3)) { printer = p }
        Covers.keep(period, settings: settings)
        if !p.content.review.soFar { settings.readBooks.insert(period.id) }
        try? await Task.sleep(for: .milliseconds(350))
        _ = p.page(index); _ = p.page(index + 1)
        ready = true
        try? await Task.sleep(for: .milliseconds(300))
        if open == 0 { turn(open: true) }
    }

    private func turn(open on: Bool, then: (() -> Void)? = nil) {
        let long = UIAccessibility.isReduceMotionEnabled ? 0.25 : 1.15
        settled = false
        // one moment later, so the turning pages are already where the still ones were
        DispatchQueue.main.async {
            withAnimation(.timingCurve(0.45, 0.05, 0.25, 1, duration: long)) { open = on ? 1 : 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + long + 0.05) { if on { settled = true }; then?() }
        }
    }

    private func close() { turn(open: false) { onClose() } }

    private func repaint() {
        guard let old = printer else { return }
        let p = BookPrinter(BookContent(period: period, store: store, settings: settings))
        p.pixels = old.pixels
        haze = Covers.haze(p.content.world)
        // closed for a moment, so you see the new cover
        turn(open: false) {
            printer = p
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { turn(open: true) }
        }
    }

    // MARK: What lies on the table

    private var table: some View {
        ZStack {
            Color(red: 0.07, green: 0.055, blue: 0.045)
            if let haze {
                GeometryReader { g in Image(uiImage: haze).resizable().interpolation(.high).scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }
                Color.black.opacity(0.46)
            }
            RadialGradient(colors: [.clear, .black.opacity(0.6)], center: .center, startRadius: 260, endRadius: 900)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    @ViewBuilder private func book(_ p: BookPrinter, page: CGSize, double: Bool) -> some View {
        let blank = UIImage(), left = !ready ? blank : double ? p.page(Lang.isArabic ? index + 1 : index) : p.page(index), right = !ready ? blank : double ? p.page(Lang.isArabic ? index : index + 1) : p.page(index)
        ZStack {
            if double {
                // the boards of the cover under the pages
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Print.cloth(p.content.world)).overlay { Grain(name: "cloth", width: 60).clipShape(RoundedRectangle(cornerRadius: 9)) }.compositingGroup()
                    .frame(width: page.width * 2 + 34, height: page.height + 18).opacity(settled ? 1 : 0)
                    .shadow(color: .black.opacity(0.6), radius: 30, y: 18)
                Stack(read: Double(index) / Double(max(1, p.content.pages.count - 2)), page: page).scaleEffect(x: Lang.isArabic ? -1 : 1).opacity(settled ? 1 : 0)
            }
            if settled {
                PageCurl(printer: p, double: double, index: $index).id(double)
                    .frame(width: double ? page.width * 2 : page.width, height: page.height)
                    .task(id: index) { await p.ahead(of: index) }
            } else if double {
                Turning(open: open, cover: p.cover, left: left, right: right, page: page)
                    .shadow(color: .black.opacity(0.55), radius: 26, y: 18)
                    .onTapGesture { if open == 0, ready { turn(open: true) } }
                    .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: period.title)).accessibilityAddTraits(.isButton).accessibilityIdentifier("bookClosed")
            } else {
                // one page at a time: the cover swings away
                ZStack {
                    Image(uiImage: left).resizable()
                    Image(uiImage: p.cover).resizable().rotation3DEffect(.degrees(open * (Lang.isArabic ? 100 : -100)), axis: (x: 0, y: 1, z: 0), anchor: Lang.isArabic ? .trailing : .leading, perspective: 0.4).opacity(open > 0.96 ? 0 : 1)
                }
                .frame(width: page.width, height: page.height)
                .accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: period.title)).accessibilityIdentifier("bookClosed")
            }
        }
    }

    // MARK: Buttons

    private func controls(double: Bool, size: CGSize) -> some View {
        let count = printer?.content.pages.count ?? 0, step = double ? 2 : 1
        return VStack {
            HStack(spacing: 12) {
                round("xmark", "Close") { close() }.accessibilityIdentifier("bookClose")
                Spacer()
                VStack(spacing: 1) {
                    Text(verbatim: period.title).font(.system(size: 16, weight: .semibold))
                    Text(verbatim: printer?.content.review.soFar == true ? Lang.t("so far, still being written") : period.dates).font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                }
                .foregroundStyle(.white)
                Spacer()
                Menu {
                    Button { share { [$0.file(page: index)] } } label: { Label("This page", systemImage: "doc") }.accessibilityIdentifier("sharePage")
                    if double { Button { share { [$0.file(spread: index)] } } label: { Label("Both pages", systemImage: "book") }.accessibilityIdentifier("shareSpread") }
                    Button { share { [$0.fileOfStory()] } } label: { Label("One picture for a story", systemImage: "rectangle.portrait") }.accessibilityIdentifier("shareStory")
                    Button { shareAll() } label: { Label("The whole book (PDF)", systemImage: "books.vertical") }.accessibilityIdentifier("shareBook")
                    Divider()
                    Button { choosing = true } label: { Label("Another cover", systemImage: "photo") }.accessibilityIdentifier("bookCover")
                } label: { icon("square.and.arrow.up") }
                    .accessibilityLabel(Text("Share")).accessibilityIdentifier("bookShare")
            }
            .padding(.horizontal, 20).padding(.top, 10)
            Spacer()
            if settled, count > 0 {
                HStack(spacing: 16) {
                    round("chevron.backward", "Back a page") { index = max(0, index - step) }.disabled(index == 0).opacity(index == 0 ? 0.35 : 1).accessibilityIdentifier("bookBack")
                    HStack(spacing: 5) {
                        ForEach(Array(stride(from: 0, to: count, by: step)), id: \.self) { i in
                            Capsule().fill(.white.opacity(i == index ? 0.95 : 0.32)).frame(width: i == index ? 20 : 6, height: 6)
                                .frame(width: i == index ? 20 : 12, height: 34).contentShape(Rectangle()).onTapGesture { index = i }
                        }
                    }
                    .animation(.snappy(duration: 0.25), value: index)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Text(Lang.f("Page %@ of %@", Fmt.num(index + 1), Fmt.num(count))))
                    round("chevron.forward", "On to the next page") { index = min(count - step, index + step) }.disabled(index >= count - step).opacity(index >= count - step ? 0.35 : 1).accessibilityIdentifier("bookNext")
                }
                .padding(.bottom, 6)
                .transition(.opacity)
            }
        }
        .overlay {
            if let printing {
                VStack(spacing: 14) {
                    ProgressView(value: printing).tint(.white).frame(width: 180)
                    Text("Printing the book").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                }
                .padding(26).background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.black.opacity(0.78)))
            }
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 42, height: 42)
            .background(Circle().fill(.black.opacity(0.42))).overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1)).contentShape(Circle())
    }
    private func round(_ symbol: String, _ label: LocalizedStringKey, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { icon(symbol) }.buttonStyle(.plain).accessibilityLabel(Text(label))
    }

    private func share(_ make: @escaping (BookPrinter) -> [URL?]) {
        guard let printer else { return }
        let urls = make(printer).compactMap { $0 }
        if !urls.isEmpty { files = Shared(urls: urls) }
    }

    private func shareAll() {
        guard let printer, printing == nil else { return }
        printing = 0
        Task {
            let u = await printer.fileOfAll { printing = $0 }
            printing = nil
            if let u { files = Shared(urls: [u]) }
        }
    }
}

/// The system's share sheet.
struct ShareFiles: UIViewControllerRepresentable {
    let urls: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: urls, applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}

/// Another world for the cover.
struct CoverPicker: View {
    let period: ReviewPeriod
    let done: () -> Void
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let on = Covers.theme(for: period, settings: settings).id
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 16)], spacing: 18) {
                    ForEach(Covers.choice(settings: settings)) { t in
                        Button {
                            settings.bookCovers[period.id] = t.id
                            dismiss()
                            done()
                        } label: {
                            VStack(spacing: 7) {
                                Group { if let i = WorldLibrary.shared.postcard(t.worldID(.dark)) { Image(uiImage: i).resizable().scaledToFill() } else { t.bg } }
                                    .frame(width: 126, height: 168).clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 3, bottomTrailingRadius: 8, topTrailingRadius: 8))
                                    .overlay(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 3, bottomTrailingRadius: 8, topTrailingRadius: 8).strokeBorder(on == t.id ? Color.accentColor : .clear, lineWidth: 3))
                                Text(verbatim: t.title).font(.footnote.weight(.medium)).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("cover-\(t.id)")
                    }
                }
                .padding(20)
            }
            .navigationTitle(Text("Another cover")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

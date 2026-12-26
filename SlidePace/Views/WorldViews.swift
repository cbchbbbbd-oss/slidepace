import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Full-screen view of the living worlds: choose one, add your own, or turn them off.
struct WorldsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var library = WorldLibrary.shared
    @Environment(\.theme) private var theme
    @State private var shelf: Theme.Shelf?
    @State private var editing = false
    @State private var hidden = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if !hidden { panel.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { hidden.toggle() } }
        .background(WorldBackdrop(style: .live))
        .overlay(alignment: .topLeading) {
            if LaunchOptions.isUITest { WorldProbe() }
        }
        .navigationTitle(Text("Worlds"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { if shelf == nil { shelf = theme.group } }
        .onChange(of: settings.themeID) { _, id in if library.my(id) == nil { editing = false } }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: theme.title.isEmpty ? Lang.t("My background") : theme.title).font(theme.titleFont(30)).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("worldName")
                    Text(verbatim: theme.place).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                if library.my(settings.themeID) != nil {
                    Button { withAnimation(.snappy) { editing.toggle() } } label: { Label(editing ? "Done" : "Adjust", systemImage: editing ? "checkmark" : "slider.horizontal.3") }
                        .buttonStyle(.borderedProminent).accessibilityIdentifier("worldEdit")
                }
                Picker("Movement", selection: $settings.worldMotion) { ForEach(WorldMotion.allCases) { Text($0.title).tag($0) } }
                    .pickerStyle(.segmented).frame(maxWidth: 240).disabled(!settings.worldOn)
                    .accessibilityIdentifier("worldMotion")
                Toggle("Living world", isOn: $settings.worldOn).fixedSize().accessibilityIdentifier("worldToggle")
            }
            if editing, let w = library.my(settings.themeID) {
                MyWorldEditor(world: w, onDelete: { editing = false; settings.themeID = "system"; library.delete(w) })
            } else {
                ShelfPicker(shelf: Binding(get: { shelf ?? theme.group }, set: { shelf = $0 }))
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            if (shelf ?? theme.group) == .mine { AddWorldTile { settings.themeID = $0; editing = true }.frame(width: 168) }
                            ForEach(Theme.all.filter { $0.group == shelf ?? theme.group }) { t in
                                ThemeSwatch(theme: t, selected: settings.themeID == t.id, prefix: "world") { settings.themeID = t.id }.frame(width: 168).id(t.id)
                            }
                        }
                        .padding(4)
                    }
                    .onAppear { proxy.scrollTo(settings.themeID, anchor: .center) }
                    .onChange(of: shelf) { _, _ in proxy.scrollTo(settings.themeID, anchor: .center) }
                }
            }
        }
        .padding(20)
        .background(CardBackground())
        .contentShape(Rectangle())
        .onTapGesture {}
        .padding(20)
    }
}

/// Cinema, moods, or your own.
struct ShelfPicker: View {
    @Binding var shelf: Theme.Shelf
    var body: some View {
        Picker("Worlds", selection: $shelf) {
            Text("Cinema").tag(Theme.Shelf.cinema)
            Text("Moods").tag(Theme.Shelf.mood)
            Text("My backgrounds").tag(Theme.Shelf.mine)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("worldShelf")
    }
}

/// Adds a picture, a GIF or a film of yours.
struct AddWorldTile: View {
    /// The new background, ready to be used.
    let onAdded: (String) -> Void
    @State private var photos = false
    @State private var files = false
    @State private var picked: PhotosPickerItem?
    @State private var busy = false
    @State private var problem: String?
    @Environment(\.theme) private var theme

    var body: some View {
        Menu {
            Button { photos = true } label: { Label("From Photos", systemImage: "photo.on.rectangle.angled") }.accessibilityIdentifier("addFromPhotos")
            Button { files = true } label: { Label("From Files", systemImage: "folder") }.accessibilityIdentifier("addFromFiles")
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: min(14, theme.radius), style: .continuous).fill(Color.primary.opacity(0.07))
                    RoundedRectangle(cornerRadius: min(14, theme.radius), style: .continuous).strokeBorder(Color.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    if busy { ProgressView() } else { Image(systemName: "plus").font(.title2.weight(.semibold)) }
                }
                .frame(height: 96)
                Text(busy ? "Getting it ready…" : "Add your own").font(theme.titleFont(15)).lineLimit(1).minimumScaleFactor(0.7)
                Text(verbatim: problem ?? Lang.t("Photo, GIF or video")).font(.caption).foregroundStyle(problem == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(Palette.over)).lineLimit(2)
                    .accessibilityIdentifier("addWorldStatus")
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .disabled(busy)
        .accessibilityIdentifier("addWorld")
        .photosPicker(isPresented: $photos, selection: $picked, matching: .any(of: [.images, .videos]), preferredItemEncoding: .current)
        .fileImporter(isPresented: $files, allowedContentTypes: [.image, .gif, .movie, .video]) { r in if case .success(let url) = r { Task { await add(url) } } }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task { await add(item) }
        }
    }

    private func add(_ item: PhotosPickerItem) async {
        await work {
            if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                guard let f = try await item.loadTransferable(type: PickedFilm.self) else { throw MyWorldMaker.Problem.film }
                defer { try? FileManager.default.removeItem(at: f.url) }
                return try await MyWorldMaker.film(f.url)
            }
            guard let d = try await item.loadTransferable(type: Data.self) else { throw MyWorldMaker.Problem.unreadable }
            return try await MyWorldMaker.picture(d)
        }
    }

    private func add(_ url: URL) async {
        await work {
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            let name = url.deletingPathExtension().lastPathComponent
            if UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) == true { return try await MyWorldMaker.film(url, name: name) }
            return try await MyWorldMaker.picture(Data(contentsOf: url), name: name)
        }
    }

    private func work(_ make: @escaping @Sendable () async throws -> (MyWorld, [String: URL])) async {
        busy = true
        problem = nil
        defer { busy = false }
        do {
            var (w, files) = try await Task.detached(priority: .userInitiated) { try await make() }.value
            if w.name.isEmpty { w.name = Lang.f("Background %@", Fmt.num(WorldLibrary.shared.mine.count + 1)) }
            try WorldLibrary.shared.save(w, files: files)
            onAdded(w.id)
        } catch {
            problem = error.localizedDescription
        }
    }
}

/// How one of your backgrounds moves and looks. Every change shows at once behind the panel.
struct MyWorldEditor: View {
    let world: MyWorld
    let onDelete: () -> Void
    @State private var name = ""
    @State private var brightness = 0.9
    @State private var accents: [String] = []
    @State private var asking = false
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                TextField("Name", text: $name).autocorrectionDisabled().textFieldStyle(.roundedBorder).frame(maxWidth: 300).submitLabel(.done)
                    .onSubmit { change { $0.name = name.trimmed } }.accessibilityIdentifier("myWorldName")
                Spacer(minLength: 0)
                Text("Colour").font(.subheadline).foregroundStyle(.secondary)
                ForEach(accents, id: \.self) { a in
                    Button { change { $0.accent = a } } label: {
                        Circle().fill(Color(hex: a) ?? .gray).frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(Color.primary, lineWidth: world.accent == a ? 3 : 0))
                            .frame(width: 40, height: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel(Text(verbatim: a)).accessibilityAddTraits(world.accent == a ? .isSelected : []).accessibilityIdentifier("accent-\(a)")
                }
                Picker("Words", selection: words) { Text("Light words").tag(true); Text("Dark words").tag(false) }
                    .pickerStyle(.segmented).frame(maxWidth: 230).accessibilityIdentifier("myWorldDark")
            }
            HStack(spacing: 20) {
                if !world.film {
                    row("Movement") {
                        Picker("Movement", selection: value(\.motion)) { ForEach(MyWorld.Motion.allCases) { Text(LocalizedStringKey($0.title)).tag($0) } }.pickerStyle(.segmented).frame(width: 230)
                            .accessibilityIdentifier("myWorldMotion")
                    }
                    row("In the air") {
                        Picker("In the air", selection: value(\.air)) { ForEach(MyWorld.Air.allCases) { Text(LocalizedStringKey($0.title)).tag($0) } }.accessibilityIdentifier("myWorldAir")
                    }
                    row("Light") {
                        Picker("Light", selection: value(\.light)) { ForEach(MyWorld.Light.allCases) { Text(LocalizedStringKey($0.title)).tag($0) } }.accessibilityIdentifier("myWorldLight")
                    }
                    row("Brightness") {
                        Slider(value: $brightness, in: 0.35...1) { on in if !on { change { $0.brightness = brightness } } }.frame(minWidth: 120, maxWidth: 240).accessibilityIdentifier("myWorldBrightness")
                    }
                }
                Spacer(minLength: 0)
                Button(role: .destructive) { asking = true } label: { Label("Delete", systemImage: "trash") }.accessibilityIdentifier("myWorldDelete")
            }
        }
        .onAppear { load() }
        .onChange(of: world.id) { _, _ in load() }
        .onChange(of: world.dark) { _, _ in load() }   // the colours to choose from follow the words
        .confirmationDialog(Text("Delete this background?"), isPresented: $asking, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete).accessibilityIdentifier("myWorldDeleteConfirm")
            Button("Cancel", role: .cancel) {}
        } message: { Text("Only the copy inside SlidePace goes. Your photo or video stays where it is.") }
    }

    private func row(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content().labelsHidden()
        }
    }

    private func load() {
        name = world.name
        brightness = world.brightness
        let card = WorldLibrary.shared.postcard(world.id)?.cgImage
        var list = card.map { MyWorldMaker.Colours(of: $0, dark: world.dark).accents } ?? []
        if !list.contains(world.accent) { list.insert(world.accent, at: 0) }
        accents = Array(list.prefix(6))
    }

    private func change(_ edit: (inout MyWorld) -> Void) {
        var w = world
        edit(&w)
        guard w != world else { return }
        try? WorldLibrary.shared.save(w)
    }

    /// Light words need dark cards under them, and dark words light ones: the colours are taken from the picture once more.
    private var words: Binding<Bool> {
        Binding(get: { world.dark }, set: { v in
            guard v != world.dark else { return }
            change { $0.wear(dark: v, card: WorldLibrary.shared.postcard($0.id)?.cgImage) }
        })
    }

    private func value<V: Equatable>(_ path: WritableKeyPath<MyWorld, V>) -> Binding<V> {
        Binding(get: { world[keyPath: path] }, set: { v in change { $0[keyPath: path] = v } })
    }
}

/// Lets the automated tests see that a world is drawn and moving.
struct WorldProbe: View {
    @ObservedObject private var engine = WorldEngine.shared
    @State private var clock = 0.0
    var body: some View {
        VStack {
            TestProbe(id: "worldState", value: engine.state)
            TestProbe(id: "worldClock", value: String(format: "%.2f", clock))
        }
        .task { while !Task.isCancelled { clock = engine.time; try? await Task.sleep(for: .milliseconds(400)) } }
    }
}

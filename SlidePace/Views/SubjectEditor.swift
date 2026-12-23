import SwiftUI

struct SubjectEditor: View {
    @Environment(\.dismiss) private var dismiss
    let isNew: Bool
    @State var name: String
    @State var colorIndex: Int
    @State var seconds: Int
    let onSave: (String, Int, Int) -> Void

    static let presets = [60, 120, 180, 240, 300, 360, 480, 600]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("e.g. Pathology", text: $name)
                        .font(.title3)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .accessibilityIdentifier("subjectNameField")
                } header: { Text("Name") }

                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: Palette.count), spacing: 10) {
                        ForEach(0..<Palette.count, id: \.self) { i in
                            Button { colorIndex = i } label: {
                                Circle()
                                    .fill(Palette.color(i))
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: colorIndex == i ? 3 : 0))
                                    .overlay(Circle().strokeBorder(Palette.color(i), lineWidth: colorIndex == i ? 1.5 : 0).padding(-3))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("Color \(Fmt.num(i + 1))"))
                            .accessibilityAddTraits(colorIndex == i ? .isSelected : [])
                            .accessibilityIdentifier("color-\(i)")
                        }
                    }
                    .padding(.vertical, 6)
                } header: { Text("Color") }

                Section {
                    HStack {
                        Text("Time per slide")
                        Spacer()
                        PaceAdjuster(seconds: $seconds, idPrefix: "seconds", tint: Palette.color(colorIndex))
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                        ForEach(Self.presets, id: \.self) { p in
                            Button { withAnimation(.snappy(duration: 0.2)) { seconds = p } } label: {
                                Text(Fmt.clock(p))
                                    .font(.callout.weight(.semibold).monospacedDigit())
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(Capsule().fill(seconds == p ? Palette.color(colorIndex) : Color.primary.opacity(0.06)))
                                    .foregroundStyle(seconds == p ? Color.white : Color.primary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("preset-\(p)")
                        }
                    }
                    .padding(.vertical, 4)
                    .environment(\.layoutDirection, .leftToRight)
                } header: {
                    Text("Pace")
                } footer: {
                    Text("When the time is up you hear a sound — flip the slide. If you need longer, the extra time keeps counting so you learn your real pace.")
                }
            }
            .navigationTitle(isNew ? Text("New subject") : Text("Edit subject"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("editorCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard !name.trimmed.isEmpty else { return }
                        onSave(name.trimmed, colorIndex, seconds)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmed.isEmpty)
                    .accessibilityIdentifier("editorSave")
                }
            }
        }
    }
}

struct StartSessionSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let subject: Subject
    let onStart: (StartRequest) -> Void

    @State private var fileName = ""
    @State private var seconds: Int
    @State private var mode: StudyMode
    @State private var minutes = AppSettings.shared.countdownMinutes
    @State private var method: StudyMethod?
    @State private var pagesText = ""

    init(subject: Subject, file: String = "", pages: Int? = nil, onStart: @escaping (StartRequest) -> Void) {
        self.subject = subject
        self.onStart = onStart
        _seconds = State(initialValue: subject.secondsPerSlide)
        _mode = State(initialValue: subject.preferredMode)
        _fileName = State(initialValue: file)
        _pagesText = State(initialValue: pages.map(String.init) ?? "")
    }

    private var pages: Int? { Int(pagesText.trimmed).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(subject.color.gradient)
                            .frame(width: 48, height: 48)
                            .overlay(Image(systemName: "book.pages").font(.title3.weight(.semibold)).foregroundStyle(.white))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(subject.name).font(.title2.weight(.bold))
                            Text("Ready when you are").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    Picker("Mode", selection: $mode) {
                        ForEach(StudyMode.allCases) { m in Text(m.title).tag(m) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("modePicker")

                    if mode == .countdown {
                        VStack(alignment: .leading, spacing: 10) {
                            LengthPicker(minutes: $minutes, tint: subject.color)
                            Label("Runs down to zero, then the bell rings. If you stop before it, the time counts but the awards don't.", systemImage: "bell")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Lesson or file").font(.headline)
                        TextField("Optional — e.g. Lecture 5 – Inflammation.pdf", text: $fileName)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("startFileField")
                        let planned = store.plannedLessons(subjectID: subject.id, committeeID: store.currentCommitteeID).filter { !$0.isDone }
                        if !planned.isEmpty {
                            Text("Left in \(store.currentCommittee?.name ?? "")").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(planned) { p in
                                        Button {
                                            fileName = p.name
                                            if let pg = p.pages, pagesText.isEmpty { pagesText = String(pg) }
                                        } label: {
                                            Label(p.name, systemImage: "doc.badge.clock")
                                                .font(.footnote.weight(.semibold))
                                                .lineLimit(1)
                                                .padding(.horizontal, 12).padding(.vertical, 7)
                                                .background(Capsule().fill(fileName == p.name ? subject.color.opacity(0.28) : subject.color.opacity(0.1)))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("plannedFile-\(p.name)")
                                    }
                                }
                            }
                        }
                        let recent = store.recentFiles(for: subject.id).filter { f in !planned.contains { $0.name == f } }
                        if !recent.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(recent, id: \.self) { f in
                                        Button { fileName = f } label: {
                                            Label(f, systemImage: "doc.text")
                                                .font(.footnote.weight(.medium))
                                                .lineLimit(1)
                                                .padding(.horizontal, 12).padding(.vertical, 7)
                                                .background(Capsule().fill(fileName == f ? subject.color.opacity(0.22) : Color.primary.opacity(0.06)))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("recentFile-\(f)")
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Pages to study").font(.headline)
                        HStack(spacing: 12) {
                            TextField("Optional — e.g. 30", text: $pagesText)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 220)
                                .accessibilityIdentifier("pagesField")
                            if let pages, let est = store.estimate(pages: pages, subjectID: subject.id, file: fileName.trimmed) {
                                Label("About \(Fmt.duration(est)) at your pace", systemImage: "hourglass")
                                    .font(.subheadline)
                                    .foregroundStyle(subject.color)
                                    .accessibilityIdentifier("estimateLabel")
                                if mode == .countdown {
                                    Button { withAnimation(.snappy) { minutes = Countdown.covering(est) } } label: { Text("Use it").font(.subheadline.weight(.semibold)) }
                                        .buttonStyle(.bordered).tint(subject.color)
                                        .accessibilityIdentifier("useEstimate")
                                }
                            }
                        }
                        if let r = store.secondsPerPage(subjectID: subject.id, file: fileName.trimmed) {
                            Text("Your pace here: \(Fmt.clock(r)) per page").font(.footnote).foregroundStyle(.secondary)
                                .accessibilityIdentifier("paceLabel")
                        }
                    }

                    if mode == .slides {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Time per slide").font(.headline)
                            HStack {
                                PaceAdjuster(seconds: $seconds, idPrefix: "start", tint: subject.color, large: true)
                                Spacer()
                            }
                        }
                    } else if mode == .stopwatch {
                        Label("The clock counts up until you stop. Pause any time.", systemImage: "stopwatch")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Study method").font(.headline)
                        FlowLayout(spacing: 8) {
                            ForEach(StudyMethod.allCases) { m in
                                Button { method = method == m ? nil : m } label: {
                                    Label(Lang.t(m.title), systemImage: m.symbol).font(.footnote.weight(.semibold)).lineLimit(1)
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background(Capsule().fill(method == m ? subject.color.opacity(0.28) : Color.primary.opacity(0.06)))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(method == m ? .isSelected : [])
                                .accessibilityIdentifier("method-\(m.rawValue)")
                            }
                        }
                    }
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    if mode == .countdown { AppSettings.shared.countdownMinutes = minutes }
                    onStart(StartRequest(subject: subject, file: fileName.trimmed, mode: mode, seconds: seconds, pages: pages, minutes: minutes, method: method))
                    dismiss()
                } label: {
                    Label("Start studying", systemImage: mode == .stopwatch ? "stopwatch.fill" : mode == .countdown ? "hourglass" : "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(subject.color)
                .padding(20)
                .background(SheetFade())
                .accessibilityIdentifier("startButton")
            }
            .navigationTitle(Text("New session"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("startCancel")
                }
            }
        }
    }
}

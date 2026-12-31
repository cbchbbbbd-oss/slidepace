import Foundation

extension AppSettings {
    /// Settings that are the same on the iPad and on the laptop. What belongs to one device alone (sounds, the floating window, passwords, Forest) stays there.
    static let common = [Key.theme, Key.heatColor, Key.artStyle, Key.worldOn, Key.worldMotion, Key.worldInSession, Key.worldGrows, Key.worldRests, Key.language, Key.weekStart, Key.ownerName,
                         Key.dailyGoalHours, Key.weeklyGoalHours, Key.lessonHours, Key.countdownMinutes, Key.quickMode, Key.sheetKind, Key.pomodoroOn, Key.restMinutes, Key.rounds, Key.roundsGoOn,
                         Key.paceGoesPast, Key.askAfterMinutes, Key.callBackMinutes, Key.reviewOn, Key.reviewHour, Key.readBooks, Key.revisionSpeed, Key.scheduleOn, Key.realmNews, Key.ownWays, Key.ownReasons] + later

    var commonValues: [String: TwinValue] {
        let v = backupValues()
        var out = Dictionary(uniqueKeysWithValues: Self.common.map { ($0, v[$0].map { TwinValue.text($0) } ?? .none) })
        out[Key.plannedHours] = plannedOverride.map { TwinValue.text("\(Self.dayStamp())|\($0)") } ?? TwinValue.none
        return out
    }

    /// Takes over settings that were changed on the other device. Returns those that have to wait.
    func adopt(common fields: [String: TwinValue]) -> Set<String> {
        var wait = Set<String>()
        // the theme first: it brings its own colour for the heatmap
        for (k, v) in fields.sorted(by: { a, b in a.key == Key.theme || (b.key != Key.theme && a.key < b.key) }) {
            guard let s = v.string else { continue }
            switch k {
            case Key.theme: if Theme.all.contains(where: { $0.id == s }) { themeID = s } else { wait.insert(k) }
            // lists are taken as they are: what was thrown away there is thrown away here
            case Key.ownWays: if let l = try? JSONDecoder().decode([StudyWay].self, from: Data(s.utf8)) { ownWays = l }
            case Key.ownReasons: if let l = try? JSONDecoder().decode([PauseReason].self, from: Data(s.utf8)) { ownReasons = l }
            case Key.plannedHours: let p = s.split(separator: "|"); if p.count == 2, p[0] == Self.dayStamp(), let h = Double(p[1]), h > 0, h <= 24 { plannedHoursToday = h }
            case let k where Self.common.contains(k): apply(backup: [k: s])
            default: break
            }
        }
        return wait
    }
}

/// What the twin sees of this iPad: subjects, committees, lectures, settings, the day's challenges, the shelves of the library, and his own pictures.
@MainActor
struct TwinHome {
    let store: Store
    let settings: AppSettings
    var pictures = OwnPictures()
    /// The library lies open and is told at once.
    var placed: ([String: ShelfPlace]) -> Void = { _ in }

    static let fields: [String: [String]] = [
        "subject": ["name", "colorIndex", "secondsPerSlide", "archived", "preferredMode", "icon"],
        "committee": ["name", "examDate", "revisionStartedAt"],
        "lesson": ["name", "pages", "doneAt", "dropped", "day", "start", "end", "lecturer", "online", "cancelled", "scheduled", "revisedAt"],
    ]

    private func dictionary<T: Encodable>(_ x: T) -> [String: Any] {
        (try? Store.makeEncoder().encode(x)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
    }
    private func seen<T: Encodable>(_ x: T, _ kind: String) -> [String: TwinValue] {
        let d = dictionary(x)
        return Dictionary(uniqueKeysWithValues: Self.fields[kind]!.map { ($0, TwinValue(json: d[$0])) })
    }
    /// The same record with other fields; nil if that would not make sense.
    private func changed<T: Codable>(_ x: T, _ f: [String: TwinValue], _ kind: String) -> T? {
        var d = dictionary(x)
        for (k, v) in f where Self.fields[kind]!.contains(k) { d[k] = v.json }
        return (try? JSONSerialization.data(withJSONObject: d)).flatMap { try? Store.makeDecoder().decode(T.self, from: $0) }
    }

    func state() -> TwinState {
        var out: TwinState = [:]
        for s in store.subjects { out["subject:\(s.id.uuidString)"] = seen(s, "subject") }
        for c in store.committees { out["committee:\(c.id.uuidString)"] = seen(c, "committee") }
        for l in store.lessons { out["lesson:\(l.id.uuidString)"] = seen(l, "lesson") }
        if let c = store.currentCommitteeID { out["current"] = ["committee": .text(c.uuidString)] }
        out["settings"] = settings.commonValues
        for (id, l) in store.filePages where !l.isEmpty { out["pages:" + id] = l.mapValues { .number(Double($0)) } }
        for (id, p) in settings.shelf { out["place:" + id] = ["v": .text(p.text)] }
        let recent = AppSettings.dayStamp(Date().addingTimeInterval(-2 * 86400))
        for d in store.dailyChallenges where d.span != .day || d.day >= recent { out["challenge:" + d.day] = ["v": TwinValue(json: dictionary(d))] }
        for (name, mark) in pictures.marks { out["picture:" + name] = ["mark": .text(mark)] }
        return out
    }

    func apply(_ what: String, _ f: [String: TwinValue]) -> Set<String> {
        let kind = what.prefix { $0 != ":" }, rest = String(what.dropFirst(kind.count + 1)), id = UUID(uuidString: rest), all = Set(f.keys)
        switch kind {
        case "subject":
            guard let id, let s = store.subject(id) else { return all }
            if let n = changed(s, f, "subject"), n != s { store.updateSubject(n) }
        case "committee":
            guard let id, let c = store.committee(id) else { return all }
            if let n = changed(c, f, "committee"), n != c { store.updateCommittee(n) }
        case "lesson":
            guard let id, let l = store.lesson(id) else { return all }
            if let n = changed(l, f, "lesson"), n != l { store.updateLesson(n) }
        case "current":
            guard let c = f["committee"]?.string.flatMap(UUID.init(uuidString:)), store.committee(c) != nil else { return all }
            if store.currentCommitteeID != c { store.setCurrentCommittee(c) }
        case "settings": return settings.adopt(common: f)
        case "pages": store.takePages(rest, f.mapValues { if case .number(let n) = $0 { return Int(n) }; return 0 })
        case "place":
            guard ShelfPlace.isName(rest), let p = f["v"]?.string.flatMap({ ShelfPlace(text: $0, at: (Date().timeIntervalSince1970 * 1000).rounded()) }) else { return [] }
            settings.shelf[rest] = p
            placed([rest: p])
        case "challenge":
            guard let j = f["v"]?.json, let d = (try? JSONSerialization.data(withJSONObject: j)).flatMap({ try? Store.makeDecoder().decode(DailyChallenge.self, from: $0) }), d.day == rest else { return [] }
            store.adopt(d)
        case "picture":
            // thrown away there: thrown away here. A new one has to be fetched first.
            guard f["mark"] == TwinValue.none else { return all }
            pictures.drop(rest)
            if rest.hasPrefix("my-"), settings.themeID == rest { settings.themeID = "system" }
        default: break
        }
        return []
    }

    /// This version knows things the one before it did not. What the laptop has said about them already is waiting among the words;
    /// and what nobody has chosen yet is nobody's word, so it can never win over a choice made over there.
    func catchUp(_ twin: Twin) {
        twin.catchUp("settings", AppSettings.later.filter(settings.isUntouched), side)
        for (what, f) in twin.known where what.hasPrefix("pages:") {
            let id = String(what.dropFirst(6)), have = store.filePages[id] ?? [:]
            let l = f.compactMapValues { w -> Int? in if case .number(let n) = w.value, n > 0 { return Int(n) }; return nil }.filter { have[$0.key] == nil }
            if !l.isEmpty { store.takePages(id, l) }
        }
    }

    /// Both together, for the twin.
    var side: Twin.Side { Twin.Side(state: { state() }, apply: { apply($0, $1) }) }
}

extension Store {
    /// Of two versions of a day's challenges the other device's is the newer one.
    func adopt(_ d: DailyChallenge) {
        if let i = dailyChallenges.firstIndex(where: { $0.day == d.day }) { guard dailyChallenges[i] != d else { return }; dailyChallenges[i] = d } else { dailyChallenges.append(d) }
        dailyChallenges.sort { $0.day < $1.day }
        trimChallenges()
        save()
    }
}

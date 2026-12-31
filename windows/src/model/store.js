// Everything he has studied. Records are only ever added; a line in the ledger is written before anything else.
import { clock, ms, iso, dayOf, hourOf, day, week, stamp, fromStamp, inside, uuid, DAY } from './time.js';
import { wake, start, end, spread, shares, share, withWords, fileNames, same, low, sum, has, slides, clampTarget, clean, newSubject, GENERAL, GENERAL_NAME, knowsStops, isAgain } from './records.js';
import { PaceModel } from './pace.js';
import { t, f, Fmt } from './lang.js'; import { thoughts } from './thoughts.js'; import { isHardEvent } from './hard.js';

export class Store {
  /** disk: { append(text), save(text), live(text|null) } */
  constructor(disk = {}, settings = {}) { this.disk = disk; this.settings = settings; Object.assign(this, { subjects: [], sessions: [], notes: [], committees: [], currentCommitteeID: null, lessons: [], coffee: [], achievements: [], dailyChallenges: [], books: [], readings: [], realm: [], goalEvents: [], hardEvents: [], edits: new Map(), mine: new Set(), celebrations: [], notice: null, resumable: null, quietly: false, content: null, filePages: {} }); this.ids = new Set(); this.rev = 0; this.memo = new Map(); this.listeners = new Set(); }
  on(f) { this.listeners.add(f); return () => this.listeners.delete(f); }
  /** Something is remembered until the records change. */
  once(k, make) { const m = this.memo.get(k); if (m && m.rev === this.rev) return m.v; const v = make(); this.memo.set(k, { rev: this.rev, v }); return v; }

  // MARK: keeping it

  load({ data = null, ledger = null, live = null } = {}) {
    const snap = data ? parse(data) ?? {} : {}, j = { sessions: [], notes: [], coffee: [], achievements: [], committees: new Map(), lessons: new Map(), books: new Map(), readings: [], realm: [], goalEvents: [], hardEvents: [] };
    for (const l of String(ledger ?? '').split('\n')) { if (!l) continue; const x = parse(l); if (!x) continue; if (x.session) j.sessions.push(x.session); if (x.note) j.notes.push(x.note); if (x.coffee) j.coffee.push(x.coffee); if (x.achievement) j.achievements.push(x.achievement); if (x.committee) j.committees.set(x.committee.id, x.committee); if (x.lesson) j.lessons.set(x.lesson.id, x.lesson); if (x.book) { const o = j.books.get(x.book.id); if (!o || (o.changed ?? '') <= (x.book.changed ?? '')) j.books.set(x.book.id, x.book); } if (x.reading) j.readings.push(x.reading); if (x.realm) j.realm.push(x.realm); if (x.goalEvent) j.goalEvents.push(x.goalEvent); if (x.hard) j.hardEvents.push(x.hard); if (x.pages?.subject && x.pages.name) (j.pages ??= []).push(x.pages); if (x.mine) for (const i of x.mine) this.mine.add(i); if (x.edit) this.edits.set(editKey(x.edit), x.edit); }
    this.subjects = snap.subjects ?? []; this.currentCommitteeID = snap.currentCommitteeID ?? null; this.dailyChallenges = snap.dailyChallenges ?? []; this.content = snap.content ?? null; for (const i of snap.mine ?? []) this.mine.add(i); for (const e of snap.edits ?? []) { const k = editKey(e), o = this.edits.get(k); if (!o || o.at < e.at) this.edits.set(k, e); } this.filePages = snap.filePages ?? {}; for (const { subject: q, name, n } of j.pages ?? []) { const l = this.filePages[q] ??= {}; if (n > 0) l[name] = n; else delete l[name]; } this.settled = snap.settled ?? 0; this.pad = snap.pad ?? null; for (const [k, e] of this.edits) if (e.at <= this.settled) this.edits.delete(k);
    // the ledger holds every record ever saved; what is missing from data.json comes back from it
    const join = (a, b) => { const seen = new Set(), out = []; for (const x of [...(a ?? []), ...b]) if (!seen.has(x.id)) { seen.add(x.id); out.push(x); } return out; };
    this.sessions = join(snap.sessions, j.sessions).map(wake).sort((a, b) => b._s - a._s); this.notes = join(snap.notes, j.notes).sort(by('createdAt')); this.coffee = join(snap.coffee, j.coffee).sort(by('date')); this.achievements = join(snap.achievements, j.achievements).sort(by('date'));
    // plans: the ledger has the newest version of each
    const newest = (a, m) => { const l = (a ?? []).map(x => m.get(x.id) ?? x), have = new Set(l.map(x => x.id)); for (const x of m.values()) if (!have.has(x.id)) l.push(x); return l.sort(by('createdAt')); };
    this.committees = newest(snap.committees, j.committees); this.lessons = newest(snap.lessons, j.lessons); if (!this.committees.some(c => c.id === this.currentCommitteeID)) this.currentCommitteeID = this.committees.at(-1)?.id ?? null;
    this.books = newest(snap.books, j.books).sort(by('added')); this.readings = join(snap.readings, j.readings).sort(by('startedAt')); this.realm = join(snap.realm, j.realm); this.goalEvents = join(snap.goalEvents, j.goalEvents); this.hardEvents = join(snap.hardEvents, j.hardEvents);
    this.ids = new Set(this.sessions.map(s => s.id)); this.noteIDs = new Set(this.notes.map(n => n.id)); const l = live ? parse(live) : null; if (l) this.resumable = l; this.touch(false); this.quietly = true; this.evaluate(false); this.quietly = false; return this;
  }
  snapshot() { return { version: 3, subjects: this.subjects, sessions: this.sessions, notes: this.notes, committees: this.committees, currentCommitteeID: this.currentCommitteeID, lessons: this.lessons, coffee: this.coffee, achievements: this.achievements, dailyChallenges: this.dailyChallenges, books: this.books, readings: this.readings, realm: this.realm, goalEvents: this.goalEvents, hardEvents: this.hardEvents, mine: [...this.mine], edits: [...this.edits.values()], settled: this.settled ?? 0, pad: this.pad ?? null, content: this.content, filePages: this.filePages }; }
  touch(tell = true) { this.rev++; if (tell) for (const f of this.listeners) f(); }
  save() { this.touch(); if (this.pending) return; this.pending = true; queueMicrotask(() => { this.pending = false; this.disk.save?.(JSON.stringify(this.snapshot())); }); }
  /** lines: the ledger's, one record each; what was made here goes into the laptop's own file for the iPad. */
  write(lines, here = true) { if (!lines.length) return; if (here) { const ids = lines.map(l => (l.session ?? l.note ?? l.coffee ?? l.achievement ?? l.committee ?? l.lesson ?? l.book ?? l.reading ?? l.realm ?? l.goalEvent ?? l.hard)?.id).filter(i => i && !this.mine.has(i)); if (ids.length) { for (const i of ids) this.mine.add(i); lines = [...lines, { mine: ids }]; } } this.disk.append?.(lines.map(l => JSON.stringify(l)).join('\n') + '\n'); }
  saveLive(s) { this.disk.live?.(JSON.stringify(s)); }
  clearLive() { this.resumable = null; this.disk.live?.(null); }

  // MARK: the two devices

  /** Everything, in the form of the iPad's backup. */
  backup(settings = {}) { return { app: 'SlidePace', version: 3, savedAt: iso(clock.now()), subjects: this.subjects, sessions: this.sessions, notes: this.notes, committees: this.committees, ...(this.currentCommitteeID ? { currentCommitteeID: this.currentCommitteeID } : {}), lessons: this.lessons, coffee: this.coffee, achievements: this.achievements, dailyChallenges: this.dailyChallenges, ...(this.books.length ? { books: this.books } : {}), ...(this.readings.length ? { readings: this.readings } : {}), ...(this.realm.length ? { realm: this.realm } : {}), ...(this.goalEvents.length ? { goalEvents: this.goalEvents } : {}), ...(this.hardEvents.length ? { hardEvents: this.hardEvents } : {}), settings }; }
  /** What was made on this laptop: the iPad adds it to its own. */
  laptopFile() { const m = x => this.mine.has(x.id), used = new Set(this.sessions.filter(m).map(s => s.subjectID)); return { ...this.backup(), subjects: this.subjects.filter(s => m(s) || used.has(s.id)), sessions: this.sessions.filter(m), notes: this.notes.filter(m), committees: this.committees.filter(m), currentCommitteeID: undefined, lessons: this.lessons.filter(m), coffee: this.coffee.filter(m), achievements: this.achievements.filter(m), dailyChallenges: [], books: this.books.filter(m), readings: this.readings.filter(m), realm: this.realm.filter(m), goalEvents: this.goalEvents.filter(m), ...(this.hardEvents.length ? { hardEvents: this.hardEvents.filter(m) } : {}), changes: [...this.edits.values()].sort((a, b) => a.at - b.at) }; }
  /** Changes a lecture, a committee or a subject, and remembers which of its fields: the iPad takes over just those. */
  edit(kind, id, patch) {
    const list = this[LISTS[kind]], i = list.findIndex(x => x.id === id); if (i < 0) return null; const old = list[i], fields = Object.keys(patch).filter(k => !equal([old[k] ?? null], [patch[k] ?? null])); if (!fields.length) return old;
    const n = list[i] = clean({ ...old, ...patch }), e = { at: Math.round(clock.now()) / 1000, fields: [...new Set([...(this.edits.get(kind + id)?.fields ?? []), ...fields])], [kind]: n }; this.edits.set(kind + id, e); this.write([...(kind === 'subject' ? [] : [{ [kind]: n }]), { edit: e }]); this.save(); return n;
  }
  /** Adds everything from the iPad's backup that is not here yet. Records are never removed or overwritten; plans follow the iPad, except for what was changed here since it last looked. `mine`: this laptop's own file, after a new installation. */
  merge(b, { mine = false, twin = false } = {}) {
    const r = { sessions: 0, notes: 0, subjects: 0, committees: 0, lessons: 0, coffee: 0, achievements: 0, books: 0, readings: 0, realm: 0, goals: 0, moved: 0 }, was = this.quietly, lines = [], fresh = (have, l) => { const s = new Set(have.map(x => x.id)); return (l ?? []).filter(x => x && x.id && !s.has(x.id)); }; this.quietly = true;
    // what the iPad has taken over by now needs no more telling
    const seen = +(b.settings?.laptopSeen ?? 0) || 0; if (!mine && seen > (this.settled ?? 0)) { this.settled = seen; for (const [k, e] of this.edits) if (e.at <= seen) this.edits.delete(k); }
    if (mine) for (const e of b.changes ?? []) { const k = editKey(e), o = this.edits.get(k); if (e.at > (this.settled ?? 0) && (!o || o.at < e.at)) { this.edits.set(k, e); lines.push({ edit: e }); } }
    for (const [kind, name] of [['subject', 'subjects'], ['committee', 'committees'], ['lesson', 'lessons']]) {
      const list = this[name], add = fresh(list, b[name]); list.push(...add); r[name] = add.length; if (kind !== 'subject') lines.push(...add.map(x => ({ [kind]: x })));
      // an iPad that knows about the pair says field by field what was changed (see ui/pair.js); from its files only new plans are taken
      if (twin && !mine) { /* nothing more here */ } else if (!mine) { const theirs = new Map((b[name] ?? []).map(x => [x.id, x])); list.forEach((x, i) => { const n = theirs.get(x.id); if (!n) return; const e = this.edits.get(kind + x.id), v = e ? clean({ ...n, ...Object.fromEntries(e.fields.map(k => [k, e[kind][k]])) }) : n; if (equal(v, x)) return; list[i] = v; if (kind !== 'subject') lines.push({ [kind]: v }); r.moved++; }); } else for (const e of this.edits.values()) if (e[kind]) { const i = list.findIndex(x => x.id === e[kind].id); if (i >= 0) list[i] = clean({ ...list[i], ...Object.fromEntries(e.fields.map(k => [k, e[kind][k]])) }); }
      if (kind !== 'subject') list.sort(by('createdAt'));
    }
    const at = twin && !mine && this.currentCommitteeID ? null : this.edits.get('current')?.current ?? b.currentCommitteeID; if (at && this.committees.some(c => c.id === at) && (!mine || !this.currentCommitteeID)) this.currentCommitteeID = at; else if (!this.currentCommitteeID) this.currentCommitteeID = this.committees.at(-1)?.id ?? null;
    const cof = fresh(this.coffee, b.coffee); this.coffee.push(...cof); this.coffee.sort(by('date')); lines.push(...cof.map(coffee => ({ coffee }))); r.coffee = cof.length;
    const ach = fresh(this.achievements, b.achievements).filter(a => !this.achievements.some(x => x.key === a.key && (x.detail ?? '') === (a.detail ?? ''))); this.achievements.push(...ach); this.achievements.sort(by('date')); lines.push(...ach.map(achievement => ({ achievement }))); r.achievements = ach.length;
    // of two cards of a book the newer one counts
    for (const n of b.books ?? []) { if (!n?.id) continue; const i = this.books.findIndex(x => x.id === n.id); if (i < 0) this.books.push(n); else if ((n.changed ?? '') > (this.books[i].changed ?? '')) this.books[i] = n; else continue; lines.push({ book: n }); r.books++; } this.books.sort(by('added'));
    const rds = fresh(this.readings, b.readings); this.readings.push(...rds); this.readings.sort(by('startedAt')); lines.push(...rds.map(reading => ({ reading }))); r.readings = rds.length;
    // what he did in his kingdom on the other device: added, never changed
    const deeds = fresh(this.realm, b.realm).filter(isDeed); this.realm.push(...deeds); lines.push(...deeds.map(realm => ({ realm }))); r.realm = deeds.length; if (deeds.length) this.newDeeds?.(deeds);
    // what he said about his goals on the other device: added, never changed
    const said = fresh(this.goalEvents, b.goalEvents).filter(isGoalEvent); this.goalEvents.push(...said); lines.push(...said.map(goalEvent => ({ goalEvent }))); r.goals = said.length;
    // the slides he marked on the other device, and those he has seen again there
    const slides = fresh(this.hardEvents, b.hardEvents).filter(isHardEvent); this.hardEvents.push(...slides); lines.push(...slides.map(hard => ({ hard }))); r.hard = slides.length;
    // of two versions of a day's challenges the later one counts
    const days = new Map(this.dailyChallenges.map(d => [d.day, d])); for (const d of b.dailyChallenges ?? []) { const o = days.get(d.day); if (!o || (o.createdAt ?? '') < (d.createdAt ?? '')) days.set(d.day, d); } this.dailyChallenges = [...days.values()].sort(by('day')); if (b.content && JSON.stringify(b.content) !== JSON.stringify(this.content)) { this.content = b.content; r.moved = (r.moved ?? 0) + 1; }
    const ses = (b.sessions ?? []).filter(s => s && s.id && !this.ids.has(s.id)).map(wake); for (const s of ses) this.ids.add(s.id); this.sessions.push(...ses); this.sessions.sort((a, c) => c._s - a._s); lines.push(...ses.map(session => ({ session }))); r.sessions = ses.length;
    const nts = (b.notes ?? []).filter(n => n && n.id && !this.noteIDs.has(n.id)); for (const n of nts) this.noteIDs.add(n.id); this.notes.push(...nts); this.notes.sort(by('createdAt')); lines.push(...nts.map(note => ({ note }))); r.notes = nts.length;
    this.write(lines, mine); r.total = r.sessions + r.notes + r.subjects + r.committees + r.lessons + r.coffee + r.achievements + r.books + r.readings + r.realm + r.goals + r.hard; if (r.total || r.moved || lines.length) { this.save(); this.evaluate(false); } else this.touch(); this.quietly = was; return r;
  }

  /** Changed on the iPad: these fields and no others, and nothing about it is told back. false: it is not here yet. */
  takeOver(kind, id, patch) { const list = this[LISTS[kind]], i = list.findIndex(x => x.id === id); if (i < 0) return false; const n = clean({ ...list[i], ...patch }); if (!equal(n, list[i])) { list[i] = n; if (kind !== 'subject') this.write([{ [kind]: n }], false); this.save(); } return true; }
  /** The old way of telling changes is not needed any more. */
  forgetEdits() { if (!this.edits.size) return; this.settled = Math.max(this.settled ?? 0, ...[...this.edits.values()].map(e => e.at)); this.edits.clear(); this.save(); }

  // MARK: the kingdom

  /** One thing he did in his kingdom. The journal has it at once; the big file follows when he pauses. */
  addDeed(e) { const x = { id: String(e?.eid ?? e?.id ?? ''), v: JSON.stringify(e) }; if (!isDeed(x) || this.realm.some(q => q.id === x.id)) return false; this.realm.push(x); this.write([{ realm: x }]); clearTimeout(this.later); this.later = setTimeout(() => this.save(), 4000); return true; }
  /** What he says about his goals is only ever added (model/goals.js makes the goals out of it). */
  addHardEvents(l) { const have = new Set(this.hardEvents.map(x => x.id)), fresh = (l ?? []).filter(x => isHardEvent(x) && !have.has(x.id) && have.add(x.id)); if (!fresh.length) return 0; this.hardEvents.push(...fresh); this.write(fresh.map(hard => ({ hard }))); this.save(); this.touch(); return fresh.length; }
  addGoalEvents(l) { const have = new Set(this.goalEvents.map(x => x.id)), fresh = (l ?? []).filter(x => isGoalEvent(x) && !have.has(x.id) && have.add(x.id)); if (!fresh.length) return 0; this.goalEvents.push(...fresh); this.write(fresh.map(goalEvent => ({ goalEvent }))); this.save(); this.touch(); return fresh.length; }
  get deeds() { return this.realm.map(x => parse(x.v)).filter(Boolean); }

  // MARK: subjects

  subject(id) { return id ? this.subjects.find(s => s.id === id) ?? null : null; }
  get activeSubjects() { return this.subjects.filter(s => !s.archived && s.id !== GENERAL); }
  displayName(id, or = '') { return id === GENERAL ? t(GENERAL_NAME) : this.subject(id)?.name ?? or; }
  colorIndex(id) { return this.subject(id)?.colorIndex ?? 0; }
  addSubject(name, colorIndex, secondsPerSlide = 300, o = {}) { const s = newSubject(name, colorIndex, secondsPerSlide, o); this.subjects.push(s); this.mine.add(s.id); this.save(); return s; }
  /** Name, colour, picture and pace can change; what was studied never does. */
  updateSubject(id, patch) { const p = { ...patch }; if ('name' in p) { p.name = p.name.trim(); if (!p.name) delete p.name; } if ('secondsPerSlide' in p) p.secondsPerSlide = clampTarget(p.secondsPerSlide); return this.edit('subject', id, p); }
  setTarget(seconds, id) { this.updateSubject(id, { secondsPerSlide: seconds }); }
  setMode(mode, id) { this.updateSubject(id, { preferredMode: mode }); }
  /** Where study time goes when no subject was chosen. */
  general() { const g = this.subject(GENERAL); if (g) return g; const s = newSubject(GENERAL_NAME, 7, 300, { id: GENERAL, preferredMode: 'countdown' }); this.subjects.push(s); this.save(); return s; }

  // MARK: sessions and notes

  addSessions(l) { const fresh = l.filter(s => !this.ids.has(s.id)); if (!fresh.length) return; for (const s of fresh) { wake(s); this.ids.add(s.id); } this.sessions.push(...fresh); this.sessions.sort((a, b) => b._s - a._s); this.write(fresh.map(session => ({ session }))); this.save(); this.evaluate(!this.quietly && fresh.some(s => s.source === 'app')); }
  addNote(text, sessionID) { const x = text.trim(); if (!x || !this.ids.has(sessionID)) return; const n = { id: uuid(), sessionID, text: x, createdAt: iso(clock.now()) }; this.noteIDs.add(n.id); this.notes.push(n); this.write([{ note: n }]); this.save(); }
  notesFor(id) { return this.notes.filter(n => n.sessionID === id); }
  recentFiles(id, limit = 6) { const seen = new Set(), out = []; for (const s of this.sessions) { if (s.subjectID !== id) continue; for (const n of fileNames(s)) if (!seen.has(n)) { seen.add(n); out.push(n); } if (out.length >= limit) break; } return out; }

  // MARK: counting

  /** How many lectures the days to come bring: day -> number. */
  coming(now, id = null) { return this.once(`coming${dayOf(now)}${id ?? ''}`, () => { const m = new Map(), today = dayOf(now); for (const p of this.lessons) { if (!p.day || p.dropped || p.cancelled || p.doneAt || (id && p.subjectID !== id)) continue; const d = fromStamp(p.day); if (d > today) m.set(d, (m.get(d) ?? 0) + 1); } return m; }); }
  /** What he wrote down while studying, to look after later. */
  thoughts(now) { return this.once('thoughts' + dayOf(now), () => thoughts(this.sittings, now)); }
  /** The sittings, each with what he said about it later. A remark is no sitting of its own. */
  get sittings() { return this.once('sittings', () => withWords(this.sessions)); }
  within(r) { return r ? this.sittings.filter(s => inside(r, s._s)) : this.sittings; }
  seconds(r = null, id = null) { return sum(this.within(r).filter(s => !id || s.subjectID === id), s => s.activeSeconds); }
  /** Study seconds by hour and subject. */
  get hours() { return this.once('hours', () => { const m = new Map(); for (const s of this.sessions) spread(s, (h, x) => { let o = m.get(h); if (!o) m.set(h, o = new Map()); o.set(s.subjectID, (o.get(s.subjectID) ?? 0) + x); }); return m; }); }
  hourSeconds(keep) { const m = new Map(); for (const s of this.sessions) if (keep(s)) spread(s, (h, x) => m.set(h, (m.get(h) ?? 0) + x)); return m; }
  byDay(hours) { const m = new Map(); for (const [h, v] of hours) { const d = dayOf(h); m.set(d, (m.get(d) ?? 0) + v); } return m; }
  daySeconds(id = null) { return this.once('days' + (id ?? ''), () => { const m = new Map(); for (const [h, o] of this.hours) { const v = id ? o.get(id) ?? 0 : sum([...o.values()]); if (v > 0) { const d = dayOf(h); m.set(d, (m.get(d) ?? 0) + v); } } return m; }); }
  todaySeconds(id = null, now = clock.now()) { return this.daySeconds(id).get(dayOf(now)) ?? 0; }
  /** Each subject's share of a day, biggest first. */
  sharesOf(d) { const r = day(d), m = new Map(); for (const [h, o] of this.hours) if (inside(r, h)) for (const [i, v] of o) m.set(i, (m.get(i) ?? 0) + v); return [...m].filter(x => x[1] >= 1).map(([id, seconds]) => ({ id, seconds, name: this.displayName(id, this.sessions.find(s => s.subjectID === id)?.subjectName ?? '?'), colorIndex: this.colorIndex(id) })).sort((a, b) => b.seconds - a.seconds || (a.name < b.name ? -1 : 1)); }
  totals(r = null) { const m = new Map(); for (const s of this.within(r)) { let o = m.get(s.subjectID); if (!o) m.set(s.subjectID, o = { id: s.subjectID, name: this.displayName(s.subjectID, s.subjectName), colorIndex: this.colorIndex(s.subjectID), seconds: 0, slides: 0, sessions: 0 }); o.seconds += s.activeSeconds; o.slides += slides(s); o.sessions++; } return [...m.values()].sort((a, b) => b.seconds - a.seconds); }
  files(id) {
    const m = new Map(); for (const s of this.sittings) { if (s.subjectID !== id) continue; const l = shares(s); for (const p of l) { const k = p.name || t('Untitled'); let a = m.get(k); if (!a) m.set(k, a = { name: k, seconds: 0, slides: 0, laps: 0, last: 0, pages: 0, paged: 0, sessions: 0 }); a.seconds += p.seconds; a.last = Math.max(a.last, s._s); if (l.length === 1) { a.slides += slides(s); a.laps += sum(s.laps); } a.sessions++; if (p.pages > 0) { a.pages += p.pages; a.paged += p.seconds; } } } return [...m.values()].sort((a, b) => b.last - a.last);
  }
  get paceModel() { return this.once('pace' + dayOf(clock.now()), () => PaceModel.of(this.sessions, clock.now(), (subject, file) => this.teacherOf(subject, file))); }
  /** Who gives this lecture, by the timetables of every committee so far. */
  teacherOf(subject, file) { const m = this.once('teachers', () => { const m = new Map(); for (const p of this.lessons) if (p.lecturer && !p.dropped) m.set(p.subjectID + low(p.name), low(p.lecturer)); return m; }); return m.get(subject + low(file)) ?? ''; }
  /** Seconds per page from recent sessions that recorded pages (this lesson first, then the subject). */
  secondsPerPage(id, file = null) {
    const l = this.once('shares' + id, () => this.sittings.filter(s => s.subjectID === id)), first = l.filter(s => !isAgain(s)).flatMap(shares), rate = l => { const p = l.filter(x => x.pages > 0 && x.seconds > 0).slice(0, 40), n = sum(p, x => x.pages); return n >= 3 ? sum(p, x => x.seconds) / n : null; }; return (file ? rate(first.filter(x => x.name === file)) : null) ?? rate(first) ?? rate(l.flatMap(shares));
  }
  /** Going over it again takes less: what he said, what his own revisions show, or half. */
  get revisionSpeed() { return this.settings.revisionSpeed > 0 ? this.settings.revisionSpeed : this.once('revisionSpeed', () => this.learnedRevision()) ?? 0.5; }
  estimatePages(pages, id, file) { const r = pages > 0 ? this.secondsPerPage(id, file) : null; return r ? r * pages : null; }
  estimateParts(l, id) { const e = l.map(p => { const n = p.pages ? this.estimatePages(p.pages, p.subject ?? id, p.name) : null; return n && p.again ? n * this.revisionSpeed : n; }).filter(has); return e.length ? sum(e) : null; }
  /** `first`: without what was only gone over again. */
  pagesDone(name, id, first = false) { return sum(this.sessions.filter(s => s.subjectID === id && s.source !== 'forest' && !(first && isAgain(s))), s => !s.parts ? (same(s.fileName, name) ? s.pagesDone ?? 0 : 0) : s.about ? sum(s.parts.filter(p => same(p.name, name)), p => p.done ?? 0) : share(s, name)?.pages ?? 0); }
  overlapping(r) { return this.sittings.filter(s => s._s < r.end && Math.max(s._e, s._s + 1000) > r.start).sort((a, b) => a._s - b._s); }
  /** Suggests a time per slide: the one that covers 3 out of 4 of the last slides. */
  calibration(id) { const l = this.sessions.filter(s => s.subjectID === id && s.mode === 'slides').slice(0, 30).flatMap(s => s.laps).filter(x => x >= 3 && x <= 3600).sort((a, b) => a - b); if (l.length < 8) return null; const suggested = clampTarget(Math.round(percentile(l, 0.75) / 15) * 15), now = this.subject(id)?.secondsPerSlide ?? suggested; return { median: percentile(l, 0.5), suggested, size: l.length, within: l.filter(x => x <= now).length / l.length }; }
  weekSeconds(now = clock.now()) { return this.seconds(week(now)); }
  /** How far off the last forecasts were, on average. */
  forecastMiss(id = null) { const l = this.sessions.filter(s => s.expectedSeconds > 0 && s.mode === 'countdown' && s.activeSeconds >= s.targetSeconds - 1 && (!id || s.subjectID === id)).slice(0, 8); return l.length < 3 ? null : { share: sum(l, s => Math.abs(s.activeSeconds - s.expectedSeconds) / s.expectedSeconds) / l.length, count: l.length }; }
}
export const percentile = (l, p) => { if (!l.length) return 0; const x = p * (l.length - 1), a = Math.floor(x), b = Math.ceil(x); return l[a] + (l[b] - l[a]) * (x - a); };
const isGoalEvent = x => typeof x?.id === 'string' && x.id.length > 0 && x.id.length < 60 && typeof x.kind === 'string' && typeof x.at === 'string' && JSON.stringify(x).length < 20000;
const isDeed = x => typeof x?.id === 'string' && x.id.length > 0 && x.id.length < 60 && typeof x.v === 'string' && x.v.length < 60000;
const LISTS = { subject: 'subjects', committee: 'committees', lesson: 'lessons' }, editKey = e => e.current ? 'current' : e.lesson ? 'lesson' + e.lesson.id : e.committee ? 'committee' + e.committee.id : 'subject' + e.subject?.id;
const parse = s => { try { return JSON.parse(s); } catch { return null; } }, by = k => (a, b) => (a[k] ?? '') < (b[k] ?? '') ? -1 : (a[k] ?? '') > (b[k] ?? '') ? 1 : 0;
const equal = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b)), sorted = o => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== null && v !== undefined).sort((a, b) => a[0] < b[0] ? -1 : 1));
export { stamp, week, low, end, start, knowsStops, Fmt, f, hourOf, DAY };

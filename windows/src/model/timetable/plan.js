// Puts a timetable, or what the group said about it, into the plan. (The iPad's: SlidePace/Model/Store+Schedule.swift)
import { Store } from '../store.js'; import { clock, iso, fromStamp, uuid, ms } from '../time.js'; import { clean, same, isDone } from '../records.js'; import { t } from '../lang.js'; import { keyFor, minutes } from './words.js';
const OTHER = 'Other lectures', counts = p => !p.dropped && !p.cancelled, when = (day, hm) => iso(+fromStamp(day) + minutes(hm ?? '00:00') * 60e3), KEYS = ['day', 'start', 'end', 'lecturer', 'online', 'cancelled', 'pages', 'scheduled', 'dropped'];
const more = {
  /** Who teaches what, from the lectures that are here already; it helps with the next file. */
  get knownLecturers() { const out = {}; for (const p of this.lessons) { const s = p.lecturer && this.subject(p.subjectID); if (s) out[p.lecturer] = s.name; } return out; },
  /** The subject this name means: "Medical Pathology" goes to his "Patho", if he has it. */
  subjectMatching(name) { const k = keyFor(name); return this.activeSubjects.find(s => keyFor(s.name) === k) ?? this.subjects.find(s => keyFor(s.name) === k) ?? null; },
  subjectFor(name) { const n = name || t(OTHER), have = this.subjectMatching(n); if (have) { if (have.archived) this.updateSubject(have.id, { archived: false }); return [have, false]; } const used = this.subjects.map(s => s.colorIndex); return [this.addSubject(n, [0, 1, 2, 3, 4, 5, 6, 7].find(i => !used.includes(i)) ?? this.subjects.length % 8, 300), true]; },
  /** Adds the lectures of a timetable. A newer version of the same file moves what changed and never doubles a lecture. */
  importSchedule(d, committeeID = null) {
    const r = { added: 0, moved: 0, unchanged: 0, subjects: 0, committee: '' }, exam = d.examDay ? when(d.examDay, d.examStart) : null; let c = committeeID ? this.committee(committeeID) : null; if (c) { if (exam && exam !== c.examDate) this.updateCommittee(c.id, { examDate: exam }); this.setCurrentCommittee(c.id); c = this.committee(c.id); } else c = this.addCommittee(d.name, exam); r.committee = c.name; const lines = []; let order = 0;
    for (const l of d.lectures) {
      const title = l.title.trim(); if (!l.include || !title) continue; const [s, made] = this.subjectFor(l.subject); if (made) r.subjects++; const old = this.lessons.find(p => p.committeeID === c.id && p.subjectID === s.id && same(p.name, title));
      if (old) { const p = clean({ ...old, day: l.day ?? old.day, start: l.start ?? old.start, end: l.end ?? old.end, lecturer: l.lecturer ?? old.lecturer, online: !!l.online, cancelled: !!l.cancelled, pages: old.pages ?? l.pages, scheduled: true, dropped: false }); if (KEYS.some(k => (p[k] ?? null) !== (old[k] ?? null))) { this.edit('lesson', old.id, Object.fromEntries(KEYS.map(k => [k, p[k] ?? null]))); r.moved++; } else r.unchanged++; continue; }
      const p = clean({ id: uuid(), subjectID: s.id, committeeID: c.id, name: title, pages: l.pages, createdAt: iso(clock.now() + ++order * 1000), dropped: false, online: !!l.online, cancelled: !!l.cancelled, scheduled: true, revisedAt: [], day: l.day, start: l.start, end: l.end, lecturer: l.lecturer }); this.lessons.push(p); lines.push({ lesson: p }); r.added++;
    } if (lines.length) this.write(lines); this.save(); return r;
  },
  /** The lectures as the reader of messages sees them. */
  get scheduledItems() { return this.timetable.filter(counts).map(p => ({ id: p.id, title: p.name, subject: this.subject(p.subjectID)?.name ?? '', lecturer: p.lecturer ?? null, day: p.day ?? null, start: p.start ?? null, end: p.end ?? null, done: isDone(p) })); },
  /** Does the changes that were accepted, and gives back how it was, for “Undo”. */
  applyChanges(list) {
    const undo = { lessons: [], added: [], committee: null }, change = (id, patch) => { const p = this.lesson(id); if (!p) return; if (!undo.lessons.some(x => x.id === id)) undo.lessons.push({ ...p }); this.updateLesson(id, patch); };
    for (const c of list) {
      if (c.kind === 'cancel') for (const id of c.items) change(id, { cancelled: true }); else if (c.kind === 'online') for (const id of c.items) change(id, { online: c.on }); else if (c.kind === 'move') for (const id of c.items) change(id, { day: c.day ?? null, ...(c.start ? { start: c.start, end: c.end } : {}) });
      else if (c.kind === 'add') { const at = this.currentCommitteeID; if (!at) continue; const [s] = this.subjectFor(c.subject); let name = c.title, n = 2; while (this.lessons.some(p => p.committeeID === at && p.subjectID === s.id && counts(p) && same(p.name, name))) name = `${c.title} ${n++}`; const p = this.addLesson(s.id, name, null, at, { day: c.day, start: c.start, end: c.end, lecturer: c.lecturer, scheduled: true }); if (p) undo.added.push(p.id); }
      else if (c.kind === 'exam') { const k = this.currentCommittee; if (!k) continue; undo.committee ??= { ...k }; const old = k.examDate ? new Date(ms(k.examDate)) : null; this.updateCommittee(k.id, { examDate: when(c.day, c.start ?? (old ? `${old.getHours()}:${old.getMinutes()}` : null)) }); }
    } return undo;
  },
  revertChanges(u) { for (const p of u.lessons) this.updateLesson(p.id, Object.fromEntries(KEYS.map(k => [k, p[k] ?? null]))); for (const id of u.added) this.dropLesson(id); if (u.committee) this.updateCommittee(u.committee.id, { examDate: u.committee.examDate ?? null }); },
};
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

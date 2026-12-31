// Three quiet views of his time: a day in cells of ten minutes, the year of study on one line, and the days to come by the work that stands on them.
// Records are only read here. No clock is looked at and nothing is kept: the same records give the same on both devices (SlidePace/Model/Ledger.swift).
import { MIN, ms, dayOf, addDays, daysBetween, stamp, fromStamp } from './time.js';
import { spans, start, end, share, sum, counts, isDone } from './records.js';

const CELL = 10 * MIN, SMALL = 60, LECTURE = 50 * MIN;
const ordered = (a, b) => (a ?? '') < (b ?? '') ? -1 : (a ?? '') > (b ?? '') ? 1 : 0;

// MARK: a day in cells

/** Which of the 144 cells of its day a moment lies in, by the clock on the wall. */
const cellOf = t => { const d = new Date(t); return d.getHours() * 6 + Math.floor(d.getMinutes() / 10); };
/** Cuts what lies in the day at every ten minutes: [cell, seconds]. */
function cut(a, b, d) {
  const till = Math.min(b, addDays(d, 1)), out = [];
  for (let q = Math.max(a, d); q < till;) { const z = new Date(q), e = Math.min(till, q + CELL - (z.getMinutes() % 10) * MIN - z.getSeconds() * 1000 - z.getMilliseconds()); out.push([cellOf(q), (e - q) / 1000]); q = e; }
  return out;
}
/** Lays pieces [subject, cell, seconds] into the day: { cells, seconds, subjects }. A cell is { id, seconds } or null: of two subjects in it the larger wins, and less than a minute leaves it empty. */
function lay(pieces) {
  const cells = Array.from({ length: 144 }, () => new Map()), by = new Map(), most = m => [...m].sort((a, b) => b[1] - a[1] || ordered(a[0], b[0]));
  for (const [id, i, x] of pieces) for (const m of [cells[i], by]) m.set(id, (m.get(id) ?? 0) + x);
  return { cells: cells.map(m => { const seconds = sum([...m.values()]); return seconds < SMALL ? null : { id: most(m)[0][0], seconds }; }), seconds: sum([...by.values()]), subjects: most(by).map(([id, seconds]) => ({ id, seconds })) };
}

/** What he really studied on the day that begins at `d`. The stops are left out, and the hours come to what the statistics say. */
export function studiedOn(sessions, d) {
  const till = addDays(d, 1), out = [];
  for (const s of sessions) {
    if (!(s.activeSeconds > 0) || start(s) >= till || Math.max(start(s), end(s)) < d) continue; const l = spans(s), wall = sum(l, ([a, b]) => b - a) / 1000;
    if (!(wall > 0)) { if (start(s) >= d) out.push([s.subjectID, cellOf(start(s)), s.activeSeconds]); continue; }
    const k = Math.min(s.activeSeconds, wall) / wall; for (const [a, b] of l) for (const [i, x] of cut(a, b, d)) out.push([s.subjectID, i, x * k]);
  }
  return lay(out);
}

/** What was planned for that day: { from, blocks, cells, seconds, subjects }.
 *  'day': what he took on for it, one after the other from the moment he said so, with ten minutes between them, as it goes into the calendar. `total` says how long a lecture takes in all.
 *  'timetable': he took on nothing, so its lectures stand where the timetable has them. null: there is no plan. */
export function plannedOn(d, { challenges, lessons, sessions, total }) {
  const day = stamp(d), c = challenges.find(x => x.day === day), blocks = c ? taken(c, lessons, sessions, total) : taught(d, lessons.filter(p => p.day === day && p.scheduled && counts(p)));
  return { from: !blocks.length ? null : c ? 'day' : 'timetable', blocks, ...lay(blocks.flatMap(b => cut(b.start, b.end, d).map(([i, x]) => [b.id, i, x]))) };
}
function taken(c, lessons, sessions, total) {
  const made = ms(c.createdAt), out = [], l = c.lessonIDs.map(id => lessons.find(p => p.id === id)).filter(p => p && counts(p) && !(ms(p.doneAt) <= made)); let at = Math.ceil(Math.floor(made / MIN) / 15) * 15 * MIN;
  if (!l.length) return [{ id: null, lesson: null, start: at, end: at + Math.max(0.5, c.hours) * 3600e3 }];
  for (const p of l) { const e = at + Math.max(15, Math.ceil((total(p) - studiedBefore(sessions, p, made)) / 900) * 15) * MIN; out.push({ id: p.subjectID, lesson: p.id, start: at, end: e }); at = e + 10 * MIN; }
  return out;
}
/** What had been studied of a lecture before a moment. */
const studiedBefore = (sessions, p, t) => sum(sessions, s => start(s) < t && s.subjectID === p.subjectID && (!s.committeeID || s.committeeID === p.committeeID) ? share(s, p.name)?.seconds ?? 0 : 0);
const taught = (d, l) => l.filter(p => p.start).map(p => { const at = clock => { const [h, m] = clock.split(':').map(Number); return +new Date(d).setHours(h, m); }, a = at(p.start), b = p.end ? at(p.end) : 0; return { id: p.subjectID, lesson: p.id, start: a, end: b > a ? b : a + LECTURE }; }).sort((a, b) => a.start - b.start || ordered(a.lesson, b.lesson));

/** The hours of the day worth a row: from eight to ten in the evening, and further where anything lies. */
export function hoursOf(...sides) { const l = sides.flatMap(x => x.cells.flatMap((c, i) => c ? [Math.floor(i / 6)] : [])); return { from: Math.min(8, ...l), to: Math.max(22, ...l.map(h => h + 1)) }; }

// MARK: the year on one line

/** The year of a student begins with September. */
export const yearOf = now => { const d = new Date(now), y = d.getFullYear() - (d.getMonth() < 8 ? 1 : 0); return { start: +new Date(y, 8, 1), end: +new Date(y + 1, 8, 1) }; };

/** Every committee as a bar, counted in days from the first of September: { start, days, today, lanes, bars: [{ id, from, to, exam, done, total, lane }] }, `to` being the day after its last one.
 *  It begins with its first lecture, otherwise with its first session, and ends with the exam. Without a date of the exam it goes as far as anything is known of it, and the one he is in (`current`) at least to today. */
export function yearLine(now, { committees, lessons, sessions, current }) {
  const y = yearOf(now), days = daysBetween(y.start, y.end), today = daysBetween(y.start, now), at = t => daysBetween(y.start, t), bars = [], ends = [];
  for (const c of committees) {
    const mine = lessons.filter(p => p.committeeID === c.id && counts(p)), taught = mine.map(p => fromStamp(p.day)).filter(d => d !== null).map(at), studied = sessions.filter(s => s.committeeID === c.id).map(s => at(start(s))), known = taught.length ? taught : studied.length ? studied : [at(ms(c.createdAt))];
    const exam = c.examDate ? at(ms(c.examDate)) : null, last = exam ?? Math.max(...taught, ...studied, ...known, ...(c.id === current ? [today] : [])), from = Math.min(last, ...known), to = last + 1;
    if (to > 0 && from < days) bars.push({ id: c.id, from, to, exam: exam < days ? exam : null, done: mine.filter(isDone).length, total: mine.length, lane: 0 });
  }
  bars.sort((a, b) => a.to - b.to || a.from - b.from || ordered(a.id, b.id));
  for (const b of bars) {
    // what was begun before the last exam was over starts after it, unless most of it would be lost: then it stands below
    const over = ends[0] ?? b.from; if (over > b.from && (b.to - over) * 2 >= b.to - b.from) b.from = over;
    const free = ends.findIndex(e => e <= b.from); b.lane = free < 0 ? ends.length : free; ends[b.lane] = b.to; b.from = Math.max(0, b.from); b.to = Math.min(days, b.to);
  }
  return { start: y.start, days, today, lanes: ends.length, bars };
}
/** The names as they stand under their bars: of "Committee 303" and "Committee 304" the numbers are enough. */
export const brief = names => names.map((n, i) => { const m = /^(.+) (\d\S*)$/.exec(n); return m && names.some((o, k) => k !== i && /^\d\S*$/.test(o.slice(m[1].length + 1)) && o.startsWith(m[1] + ' ')) ? m[2] : n; });

// MARK: what is coming

/** The days after today: { days: [{ day, seconds, lessons, exams }], seconds, lessons, heaviest, waiting: { seconds, lessons } }. Four weeks of them, or up to the last lecture or exam that is known, but no more than eight weeks.
 *  On a day stand the lectures that the timetable has there and that are not done yet; `left` says how long one of them still takes. What has no such day (left over from before, or never given one) is `waiting`. With an exam its lectures are over too. */
export function ahead(now, { lessons, committees, left }) {
  const at = t => daysBetween(now, t), exams = new Map(committees.filter(c => c.examDate).map(c => [c.id, at(ms(c.examDate))])), open = lessons.filter(p => counts(p) && !isDone(p) && !(exams.get(p.committeeID) < 0)).map(p => { const d = fromStamp(p.day); return { p, on: d === null ? null : at(d) }; }).sort((a, b) => ordered(a.p.start, b.p.start));
  const n = Math.min(56, Math.max(28, ...exams.values(), ...open.map(x => x.on ?? 0))), work = l => ({ seconds: sum(l, x => left(x.p)), lessons: l.map(x => x.p) });
  const days = Array.from({ length: n }, (_, i) => ({ day: addDays(dayOf(now), i + 1), ...work(open.filter(x => x.on === i + 1)), exams: committees.filter(c => exams.get(c.id) === i + 1).map(c => c.id) })), top = days.reduce((a, b) => b.seconds > a.seconds ? b : a);
  return { days, seconds: sum(days, d => d.seconds), lessons: days.flatMap(d => d.lessons), heaviest: top.seconds >= SMALL ? top.day : null, waiting: work(open.filter(x => x.on === null || x.on < 0)) };
}
/** How dark a day is: all of it with a full day's work, nothing under a minute. */
export const shade = (seconds, full) => seconds < SMALL ? 0 : Math.min(1, seconds / full);

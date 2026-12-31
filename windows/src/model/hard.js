// The slides he marked as hard, to be seen once more before the exam, and the thoughts he wrote down while he studied.
// Nothing here keeps anything or looks at a clock. The events go in; what to show, and the one event to add, come out. The iPad follows the same rules (SlidePace/Model/HardSlides.swift).
// Events are only ever added, and the same ones in any order, also twice, give the same on every device:
//
//   hard     { id, lesson, slide, at }   the slide was hard, in the lecture with this id
//   seen     { of, at }                  he has seen the slide of that mark again; with on: false he has not after all
//   jotdone  { of, at }                  the thought is done; with on: false it is not after all
//
// What is written here has an id of its own in each of them, because the store tells its lines apart by it. The rules need it only for a mark.
import { ms, iso, daysBetween } from './time.js'; import { counts, same, start } from './records.js';

const MOST = 9999, named = x => typeof x === 'string' && x !== '', order = (a, b) => a < b ? -1 : a > b ? 1 : 0;

// MARK: what was said

/** The last word about each thing: Map of → { at, on }. */
function words(events, kind) {
  const m = new Map();
  for (const e of events) { const at = momentOf(e); if (e?.k !== kind || at === null || !named(e.of)) continue; const on = e.on !== false, o = m.get(e.of); if (!o || at > o.at || (at === o.at && on)) m.set(e.of, { at, on }); }
  return m;
}
const momentOf = e => { const at = named(e?.at) ? ms(e.at) : NaN; return Number.isFinite(at) ? at : null; };

/** Every slide that was ever marked, once: { id, lesson, slide, at, seen, said }. `id` is its newest mark, `at` when that was, `said` the last word about it.
 *  A slide is seen when he said so after its newest mark: marked again later, it is hard again. */
export function slidesOf(events) {
  const marks = new Map(), seen = words(events, 'seen'), out = new Map();
  for (const e of events) {
    const at = momentOf(e); if (e?.k !== 'hard' || at === null || !named(e.id) || !named(e.lesson) || !Number.isInteger(e.slide) || e.slide < 1 || e.slide > MOST) continue;
    // of two marks with one id the earlier one counts, whichever came in first
    const o = marks.get(e.id); if (!o || (at - o.at || order(e.lesson, o.lesson) || e.slide - o.slide) < 0) marks.set(e.id, { id: e.id, lesson: e.lesson, slide: e.slide, at });
  }
  for (const m of marks.values()) { const k = m.slide + ' ' + m.lesson; if (!out.has(k)) out.set(k, []); out.get(k).push(m); }
  return [...out.values()].map(l => {
    const last = l.reduce((a, b) => (b.at - a.at || order(b.id, a.id)) > 0 ? b : a); let word = null, said = last.at;
    // a word about a mark came after it, also when the clock of the other device was behind
    for (const m of l) { const w = seen.get(m.id); if (!w) continue; const at = Math.max(w.at, m.at); said = Math.max(said, at); if (at >= last.at && (!word || at > word.at || (at === word.at && w.on))) word = { at, on: w.on }; }
    return { ...last, seen: !!word?.on, said };
  });
}

// MARK: the list before the exam

/** Committee by committee, the one with the nearest exam first, then those without a date, then those whose exam is over: [{ committee, days, open, lessons: [{ lesson, open, slides }] }], with ids for `committee` and `lesson`.
 *  A lecture has its name from the plan, so a new name changes nothing here. One that was taken off the plan is not in the list, and is there again if it comes back. */
export function hardList(events, { lessons, committees }, now) {
  const by = new Map(), out = new Map(); for (const s of slidesOf(events)) { if (!by.has(s.lesson)) by.set(s.lesson, []); by.get(s.lesson).push(s); }
  const place = c => !c || c.days === null ? 1 : c.days >= 0 ? 0 : 2, taught = p => [p.day ?? '', p.start ?? '', ms(p.createdAt), p.id];
  for (const p of lessons) {
    const slides = by.get(p.id); if (!slides || !counts(p)) continue; const c = committees.find(c => c.id === p.committeeID), k = c?.id ?? null;
    if (!out.has(k)) out.set(k, { committee: k, days: c?.examDate ? daysBetween(now, ms(c.examDate)) : null, made: c ? ms(c.createdAt) : Infinity, open: 0, lessons: [] });
    out.get(k).lessons.push({ lesson: p.id, taught: taught(p), open: slides.filter(s => !s.seen).length, slides: slides.sort((a, b) => a.slide - b.slide) });
  }
  return [...out.values()].sort((a, b) => place(a) - place(b) || Math.abs(a.days) - Math.abs(b.days) || order(a.made, b.made) || order(a.committee, b.committee))
    .map(({ made, ...c }) => ({ ...c, open: c.lessons.reduce((n, l) => n + l.open, 0), lessons: c.lessons.sort((a, b) => a.taught.reduce((n, x, i) => n || order(x, b.taught[i]), 0)).map(({ taught, ...l }) => l) }));
}

// MARK: while he studies

/** The slide of the lecture he is at. before: done of it in earlier sessions, done: in this one, pages: how many it has, if that is known. Gone through once, it begins again. */
export function slideNow({ before = 0, done = 0, pages = null }) { const n = pages > 0 ? before % pages + done + 1 : before + done + 1; return Math.max(1, Math.min(pages > 0 ? pages : MOST, n)); }
/** How many slides the slide timer has counted for the file that is on now. Its marks and the legs of the session both stand in seconds of study. */
export function flipped(marks, legs) { const on = legs.at(-1); return marks.filter(m => { const l = legs.findLast(l => l.from < m); return l && l.subject === on.subject && same(l.file, on.file); }).length; }

// MARK: thoughts

const LINE = /^(([01]\d|2[0-3]):[0-5]\d) (.*\S.*)$/;
/** The thoughts he wrote down while studying, the newest sitting first and within it as they came: [{ id, text, clock, at, subject, done, said }]. `at` is when the sitting began.
 *  They stand in the note of the session, or in one that was added after the bell, each with the hour in front ("14:05 look up the dose"). Records never change, so the place of the line is its name. What follows without an hour belongs to the thought above it. */
export function jotsOf(events, { sessions, notes }) {
  const done = words(events, 'jotdone'), out = [], by = new Map(sessions.map(s => [s.id, s]));
  const read = (text, source, place, o) => { let on = null; String(text ?? '').split('\n').forEach((l, i) => { const m = LINE.exec(l); if (m) { const id = source + ':' + i, w = done.get(id); on = { id, text: m[3].trim(), clock: m[1], ...o, done: !!w?.on, said: w?.at ?? 0 }; out.push({ on, place: [...place, i] }); } else if (on && l.trim()) on.text += '\n' + l.trim(); }); };
  for (const s of sessions) read(s.note, s.id, [s.id, 0, ''], { at: start(s), subject: s.subjectID });
  for (const n of notes) { const s = by.get(n.sessionID); read(n.text, n.id, [n.sessionID, ms(n.createdAt), n.id], { at: s ? start(s) : ms(n.createdAt), subject: s?.subjectID ?? null }); }
  return out.sort((a, b) => b.on.at - a.on.at || a.place.reduce((n, x, i) => n || order(x, b.place[i]), 0)).map(x => x.on);
}

// MARK: what he does becomes an event

/** Later than all that was said about it before, also on a device whose clock is a little behind. */
const write = (e, now, said, id) => ({ ...e, id, at: iso(Math.max(now, said + 1000)) });
/** The key or the button while he studies: the slide is hard, or, once it is on the list, it is not after all. `slides`: what slidesOf gave. */
export function press(slides, lesson, slide, now, id) { const s = slides.find(s => s.lesson === lesson && s.slide === slide); return s && !s.seen ? tick(s, now, id) : write({ k: 'hard', lesson, slide }, now, s?.said ?? 0, id); }
/** A tick in the list, and the second one that takes it back. */
export const tick = (s, now, id) => write({ k: 'seen', of: s.id, ...(s.seen ? { on: false } : {}) }, now, s.said, id);
export const tickJot = (j, now, id) => write({ k: 'jotdone', of: j.id, ...(j.done ? { on: false } : {}) }, now, j.said, id);

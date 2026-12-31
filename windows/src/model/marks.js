// Which files are finished, how many slides a file has, how many slides a day had, and which day counts for the streak.
// The iPad follows the same rules (SlidePace/Model/Marks.swift); test/golden.mjs keeps the two equal.
import { clock, ms, dayOf, addDays, week, month, fromStamp } from './time.js';
import { isDone, counts, same, low, part, isAgain, fileNames } from './records.js';
import { Store } from './store.js';

// MARK: names

/** What is written around the name of a lecture in the name of its file. */
const NOISE = new Set('and the of its with in for from to a an ii iii iv vi lecture lectures lec slide slides note notes pdf ppt pptx med dr prof doc copy final new updated update edited handout part week committee com ders sunum hoca pathology pharmacology medicine surgery diseases disease'.split(' '));
const ROMAN = { i: 1, ii: 2, iii: 3, iv: 4, v: 5, vi: 6 };
/** British and American letters, accents and plurals are all one. */
const stem = w => { const x = w.replace(/oe/g, 'e').replace(/ae/g, 'e').replace(/our$/, 'or').replace(/ours$/, 'or'); return x.length > 3 && x.endsWith('s') && !x.endsWith('ss') && !x.endsWith('is') && !x.endsWith('us') ? x.slice(0, -1) : x; };
export function wordsOf(name) {
  const all = low(name).normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/ı/g, 'i').split(/[^\p{L}\p{N}]+/u).filter(Boolean), at = all.findLastIndex((w, i) => w in ROMAN || (i > 0 && /^[1-6]$/.test(w)));
  const strong = all.filter(w => w.length > 1 && !NOISE.has(w) && !/\d/.test(w)), weak = all.filter(w => w.length > 1 && NOISE.has(w) && !(w in ROMAN));
  return { words: new Set((strong.length ? strong : weak).map(stem)), part: at < 0 ? null : ROMAN[all[at]] ?? +all[at] };
}
/** How well the name of a file fits a lecture: 0 not at all, 2 completely. */
export function fits(file, lecture, lecturer = '') {
  const f = wordsOf(file), l = wordsOf(lecture), who = wordsOf(lecturer).words; for (const w of who) if (!l.words.has(w)) f.words.delete(w); if (!f.words.size || !l.words.size) return 0; if (l.part !== null && f.part !== l.part) return 0;
  const both = [...l.words].filter(w => f.words.has(w)).length, a = both / l.words.size, b = both / f.words.size; return (a === 1 && b >= 0.6) || (b === 1 && a >= 0.6) ? a + b : 0;
}

const more = {
  // MARK: finished or not

  /** The lecture with this very name: of the committee that is on, otherwise the newest one. */
  lectureOf(name, subjectID) { const l = this.lessons.filter(p => p.subjectID === subjectID && counts(p) && same(p.name, name)); return l.find(p => p.committeeID === this.currentCommitteeID) ?? l.at(-1) ?? null; },
  /** A file from outside: which lecture of this committee it is, if there is only one it can be. */
  lectureLike(file, subjectID = null) {
    const l = this.lessons.filter(p => p.committeeID === this.currentCommitteeID && counts(p) && (!subjectID || p.subjectID === subjectID)), one = l.filter(p => same(p.name, file)); if (one.length) return one.length === 1 ? one[0] : one.find(p => !isDone(p)) ?? one[0];
    const m = l.map(p => [fits(file, p.name, p.lecturer ?? ''), p]).filter(x => x[0] > 0).sort((a, b) => b[0] - a[0]); return m.length && (m.length === 1 || m[0][0] > m[1][0] + 0.01) ? m[0][1] : subjectID ? this.lectureLike(file) : null;
  },
  /** All there is to know about a file: { name, done, at, pages, before, left }. A lecture of the plan says itself whether it is finished; any other file is finished when he said so, or when all its slides were done. */
  fileMark(name, subjectID) {
    return this.once(`mark${subjectID}|${low(name)}`, () => {
      const p = this.lectureOf(name, subjectID), before = this.pagesDone(name, subjectID), pages = this.knownPages(name, subjectID); let done = false, at = null;
      if (p) { done = isDone(p); at = done ? ms(p.doneAt) : null; }
      else for (const s of this.sessions) { if (s.subjectID !== subjectID) continue; const q = s.parts ? s.parts.find(x => same(x.name, name)) : same(s.fileName, name) ? {} : null; if (!q) continue; if (q.finished || (pages > 0 && before >= pages)) { done = true; at = s._e; } else if (isAgain(s)) continue; break; }
      return { name, done, at, pages, before, left: leftOf(pages, before) };
    });
  },
  /** Every file of a subject he may want now: first what is open, in the order of the timetable, then what is finished, the last one first. */
  filesFor(subjectID) {
    return this.once('filesFor' + subjectID, () => {
      const plan = this.planned(subjectID), seen = new Set(plan.map(p => low(p.name))), out = plan.map(p => ({ ...this.fileMark(p.name, subjectID), name: p.name, lesson: p.id, day: p.day ?? null }));
      for (const n of this.recentFiles(subjectID, 40)) if (!seen.has(low(n))) { seen.add(low(n)); out.push({ ...this.fileMark(n, subjectID), name: n, lesson: null, day: null }); }
      return [...out.filter(x => !x.done), ...out.filter(x => x.done).sort((a, b) => b.at - a.at)];
    });
  },

  /** How often a file was gone through again, and when last: { times, at }. A day counts once, however it was said. */
  revisions(name, subjectID) {
    return this.once(`again${subjectID}|${low(name)}`, () => {
      const p = this.lectureOf(name, subjectID), first = p?.doneAt ? ms(p.doneAt) : null, l = (p?.revisedAt ?? []).map(ms); for (const s of this.sessions) if (s.subjectID === subjectID && isAgain(s) && (first === null || s._e > first) && (s.parts ? s.parts.some(x => same(x.name, name)) : same(s.fileName, name))) l.push(s._e);
      return { times: new Set(l.map(dayOf)).size, at: l.length ? l.reduce((a, b) => Math.max(a, b)) : null };
    });
  },
  /** Everything of a subject he has finished, in this committee and the ones before it: the one he has not seen for the longest time first. { ...fileMark, times, seen, now } */
  finishedOf(subjectID) {
    return this.once('finishedOf' + subjectID, () => {
      const seen = new Set(), out = [], take = (name, now) => { const k = low(name); if (!k || seen.has(k)) return; seen.add(k); const m = this.fileMark(name, subjectID); if (!m.done) return; const r = this.revisions(name, subjectID); out.push({ ...m, name, times: r.times, last: r.at, seen: Math.max(m.at ?? 0, r.at ?? 0), now }); };
      for (const p of this.planned(subjectID)) take(p.name, true); const here = new Set(this.sessions.filter(s => s.subjectID === subjectID && !isAgain(s) && (s.committeeID ?? null) === (this.currentCommitteeID ?? null)).flatMap(fileNames).map(low));
      for (const n of this.recentFiles(subjectID, 1e4)) take(n, here.has(low(n))); for (const p of this.lessons) if (p.subjectID === subjectID && counts(p)) take(p.name, false);
      return out.sort((a, b) => b.now - a.now || a.seen - b.seen);
    });
  },

  // MARK: slides of a file, once and for all

  /** How many slides the whole file has: what he said, or what his sessions show. */
  knownPages(name, subjectID) {
    if (!name) return null; const l = this.lessons.filter(p => p.subjectID === subjectID && counts(p) && p.pages > 0 && same(p.name, name)), p = l.find(x => x.committeeID === this.currentCommitteeID) ?? l.at(-1);
    const n = p?.pages ?? this.filePages[subjectID]?.[low(name)] ?? this.pagesSeen(name, subjectID); if (n) return n;
    // finished, and only what was done of it is known: then that was all of it
    const q = this.lectureOf(name, subjectID); return q && isDone(q) ? this.pagesDone(name, subjectID, true) || this.pagesDone(name, subjectID) || null : null;
  },
  /** From his sessions. The second time a file was on, he may have written all its slides, or only those that were left. */
  pagesSeen(name, subjectID) {
    let all = null, before = 0; for (let i = this.sessions.length - 1; i >= 0; i--) {
      const s = this.sessions[i]; if (s.subjectID !== subjectID || s.source === 'forest') continue; const q = s.parts ? s.parts.find(x => same(x.name, name)) : same(s.fileName, name) ? { pages: s.pagesPlanned, done: s.pagesDone } : null; if (!q) continue;
      if (q.pages > 0 && q.pages !== all && !(all !== null && q.pages === all - before)) all = Math.max(all ?? 0, q.pages); if (q.done > 0) { before += q.done; if (all !== null && q.done > all) all = q.done; }
    } return all;
  },
  /** "This one has 23 slides" is said once. A lecture of the plan keeps it itself, any other file has its line in a list; both go over to the iPad. */
  setPages(name, subjectID, n) {
    const x = String(name ?? '').trim(); if (!x || !subjectID || !(n > 0)) return; const p = this.lectureOf(x, subjectID); if (p) { if (p.pages !== n) this.updateLesson(p.id, { pages: n }); return; } this.takePages(subjectID, { [low(x)]: n });
  },
  takePages(subjectID, list) {
    const now = { ...this.filePages[subjectID] }; let any = false; for (const [k, v] of Object.entries(list)) { if (!k || k.length > 300) continue; if (v > 0 ? now[k] !== v : k in now) { any = true; if (v > 0) now[k] = Math.trunc(v); else delete now[k]; this.disk.append?.(JSON.stringify({ pages: { subject: subjectID, name: k, n: v > 0 ? Math.trunc(v) : 0 } }) + '\n'); } } if (any) { this.filePages = { ...this.filePages, [subjectID]: now }; this.save(); }
  },
  /** A file as it goes onto the clock: `total` for the eye, `pages` what is left of it. */
  partFor(name, subjectID, pages = null) { const total = pages ?? (subjectID ? this.knownPages(name, subjectID) : null); return { ...part(name, { pages: leftOf(total, subjectID ? this.pagesDone(name, subjectID) : 0) }), total }; },

  // MARK: slides of a day

  slidesByDay() { return this.once('slidesByDay', () => { const m = new Map(); for (const s of this.sessions) { const n = slidesOf(s); if (n) { const d = dayOf(s._e); m.set(d, (m.get(d) ?? 0) + n); } } return m; }); },
  slidesOn(at = clock.now()) { return this.slidesByDay().get(dayOf(at)) ?? 0; },

  // MARK: which day counts

  get streakRule() { const s = this.settings, kind = ['time', 'slides', 'both', 'either'].includes(s.streakKind) ? s.streakKind : 'time'; return { kind, seconds: Math.max(1, s.streakMinutes || 15) * 60, slides: Math.max(1, s.streakSlides || 20), rest: restDays(s.streakRest) }; },
  /** One of the days off in his week: without study it neither counts nor breaks the row. */
  offDay(d, rule = this.streakRule) { return !!rule.rest?.includes(new Date(d).getDay()); },
  /** Did this day count? `rule`: another rule, to see what it would do. */
  dayCounts(d, rule = this.streakRule) { const time = (this.daySeconds().get(d) ?? 0) >= rule.seconds, slides = (this.slidesByDay().get(d) ?? 0) >= rule.slides; return rule.kind === 'slides' ? slides : rule.kind === 'both' ? time && slides : rule.kind === 'either' ? time || slides : time; },
  /** Days in a row, ending today, or yesterday as long as today is not there yet. */
  streak(now = clock.now(), rule = this.streakRule) { let x = dayOf(now), n = 0; if (!this.dayCounts(x, rule)) x = addDays(x, -1); for (;; x = addDays(x, -1)) { if (this.dayCounts(x, rule)) n++; else if (!this.offDay(x, rule)) return n; } },
  longestRun(rule = this.streakRule) { const good = [...new Set([...this.daySeconds().keys(), ...this.slidesByDay().keys()])].filter(d => this.dayCounts(d, rule)).sort((a, b) => a - b); let best = 0, n = 0, last = null; for (const d of good) { let x = last === null ? null : addDays(last, 1); while (x !== null && x < d && this.offDay(x, rule)) x = addDays(x, 1); n = x === d ? n + 1 : 1; last = d; best = Math.max(best, n); } return best; },
  /** Where today stands: { seconds, slides, done, share, needsSeconds, needsSlides }. */
  streakToday(now = clock.now(), rule = this.streakRule) {
    const d = dayOf(now), seconds = this.daySeconds().get(d) ?? 0, slides = this.slidesByDay().get(d) ?? 0, a = Math.min(1, seconds / rule.seconds), b = Math.min(1, slides / rule.slides), done = this.dayCounts(d, rule);
    return { seconds, slides, done, share: done ? 1 : rule.kind === 'time' ? a : rule.kind === 'slides' ? b : rule.kind === 'both' ? (a + b) / 2 : Math.max(a, b), needsSeconds: rule.kind === 'slides' ? 0 : Math.max(0, rule.seconds - seconds), needsSlides: rule.kind === 'time' ? 0 : Math.max(0, rule.slides - slides) };
  },

  // MARK: the heatmap

  /** Each day's subject with the most study time in it. */
  dayTops() { return this.once('dayTops', () => { const m = new Map(), out = new Map(); for (const [h, o] of this.hours) { const d = dayOf(h); let x = m.get(d); if (!x) m.set(d, x = new Map()); for (const [id, v] of o) x.set(id, (x.get(id) ?? 0) + v); } for (const [d, x] of m) { const l = [...x].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)); if (l[0]?.[1] > 0) out.set(d, l[0][0]); } return out; }); },
};
/** The days off as they are kept: "5,6", 0 for Sunday. Two at most, so that a row stays a row. */
export const restDays = s => [...new Set(String(s ?? '').split(',').filter(x => /^[0-6]$/.test(x)).map(Number))].slice(0, 2).sort();
export const leftOf = (all, before) => all > 0 && before > 0 && before < all ? all - before : all ?? null;
/** The slides of a session: what he said he did, or what the slide timer has counted. */
export const slidesOf = s => s.pagesDone ?? s.laps?.length ?? 0;
export const SPANS = ['day', 'week', 'month', 'quarter', 'year', 'custom'];
/** The days a heatmap shows. Three months: this one and the two before it; a year: the last twelve months. */
export function heatRange(span, now = clock.now(), from = '', to = '') {
  const d = new Date(now), m = n => +new Date(d.getFullYear(), d.getMonth() + n, 1); if (span === 'day') return { start: dayOf(now), end: addDays(dayOf(now), 1) }; if (span === 'week') return week(now); if (span === 'month') return month(now); if (span === 'quarter') return { start: m(-2), end: m(1) };
  if (span === 'custom') { let a = fromStamp(from) ?? addDays(dayOf(now), -29), b = fromStamp(to) ?? dayOf(now); if (b < a) [a, b] = [b, a]; if ((b - a) / 864e5 > 800) a = addDays(b, -800); return { start: a, end: addDays(b, 1) }; } return { start: m(-11), end: m(1) };
}
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

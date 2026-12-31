// Learns how long a slide takes him, and says how long the next ones will take. The same mathematics as on the iPad.
import { clock, ms, dayOf, DAY } from './time.js';
import { low, sum, shares, start, partID, has, withWords, AGAIN } from './records.js';

/** What he did long ago counts less than last week, but it is never forgotten: after a year away from a lecturer a quarter of it still speaks. */
const worth = age => 0.25 + 0.75 * Math.pow(0.5, Math.max(0, age) / (45 * DAY));

export const levelOf = s => s >= 20 * 3600 ? 'sharp' : s >= 10 * 3600 ? 'good' : 'rough';
const mean = (l, prior, strength) => l.reduce((n, [x, w]) => n + x * w, prior * strength) / l.reduce((n, [, w]) => n + w, strength);

export class PaceModel {
  /** seen: { subject, file, ways:Set, date, pages, seconds } */
  constructor(seen, now = clock.now(), teacher = null) { this.teacher = teacher ?? (() => ''); this.seen = seen.filter(s => s.pages > 0 && s.seconds > 0 && s.seconds / s.pages >= 4 && s.seconds / s.pages <= 3600); for (const s of this.seen) { s.log = Math.log(s.seconds / s.pages); s.w = Math.min(60, s.pages) * worth(now - s.date); s.who = this.teacher(s.subject, s.file); } this.by = new Map(); for (const s of this.seen) { if (!this.by.has(s.subject)) this.by.set(s.subject, []); this.by.get(s.subject).push(s); } this.general = new Map(); }
  /** `teacher(subject, file)`: who gave that lecture, as the timetables say. */
  static of(sessions, now = clock.now(), teacher = null) {
    const seen = []; for (const s of withWords(sessions)) { if (s.source === 'forest') continue; const w = new Set(String(s.method ?? '').split(',').map(x => x.trim())); for (const p of shares(s)) if (has(p.pages)) seen.push({ subject: s.subjectID, file: low(p.name), ways: w, date: start(s), pages: p.pages, seconds: p.seconds }); }
    return new PaceModel(seen, now, teacher);
  }
  learned(subject) { return sum(this.by.get(subject) ?? [], s => s.seconds); }
  /** Log-seconds a slide takes, and how much that varies from one sitting to the next. */
  pace(subject, file = '', ways = new Set(), fallback = 300) {
    const first = Math.log(Math.max(4, fallback)); if (!this.general.has(first)) this.general.set(first, mean(this.seen.map(s => [s.log, s.w]), first, 4)); const general = this.general.get(first);
    const all = this.by.get(subject) ?? [], again = ways.has(AGAIN), here = all.filter(s => !s.ways.has(AGAIN)); /* what is new sets the pace; how much faster it goes the second time is measured against it */ let mine = mean(here.map(s => [s.log, s.w]), general, 12);
    // one odd evening must not bend everything: what lies far off counts as if it lay at the edge
    const held = (s, m) => Math.min(m + 1.1, Math.max(m - 1.1, s.log)), m0 = mine; mine = mean(here.map(s => [held(s, m0), s.w]), general, 12);
    const w = sum(here, s => s.w), m1 = mine, variance = here.reduce((n, s) => n + s.w * Math.pow(held(s, m1) - m1, 2), 0.32 * 0.32 * 25) / (w + 25);
    // each lecturer has slides of his own kind, in every committee
    const who = file ? this.teacher(subject, low(file)) : ''; if (who) { const m = mine; mine += mean(here.filter(s => s.who === who).map(s => [held(s, m) - m, s.w]), 0, 10); }
    // questions take longer than reading: how far this way of studying lies from the rest
    const plain = mine; if (ways.size) { const m = mine; mine += mean((again ? all.filter(s => s.ways.has(AGAIN)) : here.filter(s => [...s.ways].some(x => ways.has(x)))).map(s => [held(s, m) - m, s.w]), again ? Math.log(0.5) : 0, 30); }
    // and what it already knows about this very file. A slow lecture is slow the second time too: its first reading is held against first readings, not against revisions
    if (file) { const now = mine, q = low(file); mine += mean((again ? all : here).filter(s => s.file === q).map(s => { const m = again && !s.ways.has(AGAIN) ? plain : now; return [held(s, m) - m, s.w]; }), 0, 8); }
    return { log: mine, spread: Math.sqrt(variance * (1 + 14 / (w + 14))) };
  }
  /** How long these files will take. Files without a number of slides can't be foreseen. */
  forecast(subject, parts, { loose = null, ways = [], fallback = 300 } = {}) {
    const files = parts.length ? parts : [{ name: '', pages: loose }], set = new Set(ways.map(w => w.name)); let seconds = 0, lo = 0, hi = 0, slides = 0;
    for (const f of files) { const n = f.pages; if (!(n > 0)) continue; const p = this.pace(f.subject ?? subject, f.name, f.again ? new Set([...set, AGAIN]) : set, fallback), typical = n * Math.exp(p.log); seconds += typical * Math.exp(p.spread * p.spread / 2); lo += typical * Math.exp(-0.84 * p.spread); hi += typical * Math.exp(0.84 * p.spread); slides += n; }
    if (!slides) return null; const here = this.by.get(subject) ?? [], learned = sum(here, s => s.seconds);
    return { seconds, low: lo, high: hi, slides, perSlide: seconds / slides, learned, seen: Math.trunc(sum(here, s => s.pages)), level: levelOf(learned), minutes: Math.max(1, Math.ceil(seconds / 60)) };
  }
  /** While he studies: the time still needed, from what was expected and how it is going today. */
  static left(perSlide, done, slides, active) { if (slides <= done) return 0; if (!(done > 0 && active > 0)) return (slides - done) * perSlide; const today = Math.max(4, active / done); return (slides - done) * Math.exp((8 * Math.log(Math.max(4, perSlide)) + done * Math.log(today)) / (8 + done)); }
  /** His pace over time in one subject, oldest first. */
  history(subject, n = 14) { const d = new Map(); for (const s of this.by.get(subject) ?? []) { const k = dayOf(s.date), o = d.get(k) ?? [0, 0]; d.set(k, [o[0] + s.seconds, o[1] + s.pages]); } return [...d].sort((a, b) => a[0] - b[0]).slice(-n).map(([date, [s, p]]) => ({ date, perSlide: s / p })); }
}
export { partID };

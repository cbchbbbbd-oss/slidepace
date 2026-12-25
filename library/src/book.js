// Puts a book together: which chapters it has, which pages, and in which order.
import { tally, volumes, weeksOf, monthKey, DAY } from './tally.js';
import { words } from './words.js';
import * as Pg from './pages.js';
import { dice } from './paint.js';
import { readIn, readWeek, readMonth } from './reading.js';

const SEALS = { owl: 'owl', rooster: 'rooster', one: 'crown', all: 'shield', many: 'books', cups: 'moka', up: 'rocket', down: 'peak', run: 'hourglass', done: 'quill', lost: 'bell', few: 'cat', plain1: 'campfire', plain2: 'lantern', plain3: 'compass', empty: 'moon' };

/** One shelf's worth: everything a spine needs, without the pages. */
export function shelfOf(data, names) {
  const w = words(data.lang);
  return volumes(data).map(v => {
    const n = names.find(x => x.key === v.key) || later(names, v), r = tally(data, v.start, v.end);
    return { ...v, ...dress(n, w, v), r, over: data.now >= +v.end, now: data.now, thick: Math.min(1, r.sec / (170 * 3600)) };
  });
}
/** Months beyond the list take the name of the same month, with its number. */
function later(names, v) { const l = names.filter(x => x.key.endsWith(v.key.slice(4))), n = l[v.y % l.length] || names[0], k = v.y - 2027; return { ...n, key: v.key, en: `${n.en}, ${['', '', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'][k] || k}`, ar: `${n.ar} (${k})` }; }
function dress(n, w, v) {
  return { name: w.ar ? n.ar : n.en, other: w.ar ? n.en : n.ar, en: n.en, arabic: n.ar, line: n.line[w.lang] || n.line.en, cloth: n.cloth, spot: n.spot, seal: n.seal, monthOnly: w.monthName(v.start), month: `${w.monthName(v.start)} ${v.y}` };
}

/** The whole book: its chapters and its pages. `load` fetches a picture by its path. */
export function bind(data, volume, { load, picture = null, scenes = [], fine = true, weave = null } = {}) {
  const w = words(data.lang), B = { ...volume, picture, weave, read: readIn(data, +volume.start, +volume.end) }, now = data.now, all = weeksOf(B.y, B.m), used = new Set();
  const before = B.volume > 1 ? weeksOf(B.m === 1 ? B.y - 1 : B.y, B.m === 1 ? 12 : B.m - 1).at(-1) : null;
  let prev = before ? tally(data, before.start, before.end) : null, best = 0;
  // the best day of all until this book
  for (const s of volumes(data)) if (+s.start < +B.start) for (const d of tally(data, s.start, s.end).days) best = Math.max(best, d.sec);
  const weeksBefore = Math.round((+B.start - +new Date(2026, 10, 30)) / (7 * DAY));
  B.chapters = all.map(c => {
    const open = +c.start <= now, r = open ? tally(data, c.start, c.end) : null, o = { ...c, open, r, prev, read: readIn(data, +c.start, +c.end) };
    if (open) {
      const h = w.heading(r, prev, B.key + c.n, used); o.title = h.t; o.seal = h.key === 'subject' ? r.subjects[0].icon : SEALS[h.key] || 'compass';
      o.record = !r.empty && best > 0 && r.best.sec > best * 1.02; if (!r.empty) best = Math.max(best, r.best.sec);
      o.issue = weeksBefore + c.n; prev = r;
    }
    return o;
  });
  // every chapter has a view of its own
  const d = dice(B.key + 'scenes'), views = scenes.map(s => [d(), s]).sort((a, b) => a[0] - b[0]).map(x => x[1]);
  const P = new Pg.Print({ words: w, spot: B.spot, data, load, scene: views.length ? c => views[(c.n - 1) % views.length] : null });
  P.fine = fine;
  const pages = [Pg.endpaper(P, B, true), Pg.endpaper(P, B, false), Pg.frontispiece(P, B), Pg.title(P, B), Pg.contents(P, B), Pg.almanac(P, B), Pg.sky(P, B), null];
  if (B.read.any) pages.push(readMonth(P, B), null);
  // how long one slide of a subject took before this week, within the books
  const pace = (until, id) => { let s = 0, n = 0; for (const x of data.sessions) if (x.s === id && x.a < until) for (const f of x.f || []) if (f[2] > 0) { s += f[1]; n += f[2]; } return n >= 10 ? s / n : null; };
  for (const c of B.chapters) {
    if (!c.open) continue;
    const r = c.r; c.first = pages.length;
    pages.push(Pg.opener(P, B, c), Pg.story(P, B, c));
    if (r.empty) { pages.push(Pg.white(P, B, c), null); if (c.read.any) pages.push(readWeek(P, B, c), Pg.tail(P, B, c)); continue; }
    pages.push(Pg.range(P, B, c), null);
    const l = [], full = r.sec >= 7200 && r.sittings.length > 2;
    if (full) { const press = w.press(r, c.prev, { seed: B.key + c.n, record: c.record, issue: c.issue }); l.push(Pg.news(P, B, c, press), Pg.news2(P, B, c, press)); }
    l.push(Pg.figure(P, B, c), Pg.bestDay(P, B, c));
    if (full) { l.push(Pg.plate(P, B, c, id => pace(+c.start, id))); if (r.subjects.length > 1) l.push(Pg.shelf(P, B, c)); l.push(Pg.dial(P, B, c), Pg.stay(P, B, c)); }
    if (r.cups >= 3) l.push(Pg.coffee(P, B, c));
    if (r.awards.length) l.push(Pg.stamps(P, B, c));
    if (r.finished.length >= 2) l.push(Pg.crossed(P, B, c));
    if (r.notes.length) l.push(Pg.margin(P, B, c));
    if (c.read.any) l.push(readWeek(P, B, c));
    if (l.length % 2) l.push(Pg.tail(P, B, c));
    pages.push(...l);
  }
  if (B.over) { B.lastPage = pages.length; pages.push(Pg.records(P, B), Pg.epilogue(P, B)); } else pages.push(Pg.next(P, B), Pg.blank(P, B));
  pages.push(Pg.endpaper(P, B, false), Pg.endpaper(P, B, false));
  // which page stands where
  const at = new Map(); pages.forEach((p, i) => { if (p && !at.has(p.id)) at.set(p.id, i); });
  B.folio = id => at.get(id) || ''; for (const c of B.chapters) if (c.open) c.page = c.first;
  B.pages = pages; B.words = w; B.print = P;
  // each spread, in the order it is read
  B.spreads = pages.length / 2;
  return B;
}
export { monthKey };

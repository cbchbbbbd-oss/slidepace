// The other two faces of the study page: a painted road that a thread of light walks along with his time, and a night sky in which a constellation is lit star by star.
// The iPad reads the same two files and follows the same rules (SlidePace/Model/Roads.swift).
import roads from '../../../SlidePace/Resources/Roads/roads.json' with { type: 'json' }; import sky from '../../../SlidePace/Resources/Roads/sky.json' with { type: 'json' };
import { sittingID } from './records.js'; import { Store } from './store.js'; import { luck } from './quests.js';

export const ROADS = roads.roads, SKIES = sky.skies, LOOKS = ['road', 'sky', 'dial'];
const HOUR_ = 3600, MOST = 8, far = (a, b) => { const r = Math.PI / 180, x = Math.sin(a.dec * r) * Math.sin(b.dec * r) + Math.cos(a.dec * r) * Math.cos(b.dec * r) * Math.cos((a.ra - b.ra) * 15 * r); return Math.acos(Math.min(1, Math.max(-1, x))); };
// when each star of a constellation is lit: the light walks from star to star, longer for the far ones
for (const s of SKIES) { const l = s.lines.map(([a, b]) => 0.04 + far(s.stars[a], s.stars[b])), all = l.reduce((n, x) => n + x, 0); let at = 0; s.steps = s.lines.map(([a, b], i) => { const from = at / all; at += l[i]; return { a, b, from, to: at / all }; }); s.steps.at(-1).to = 1; const lit = new Map([[s.lines[0][0], 0]]); for (const x of s.steps) { if (!lit.has(x.a)) lit.set(x.a, x.from); if (!lit.has(x.b)) lit.set(x.b, x.to); } s.places = [...lit].sort((a, b) => a[1] - b[1]).map(([i, at]) => ({ at, star: i, en: s.stars[i].en, ar: s.stars[i].ar, ly: s.stars[i].ly })); }
const known = new Map([...ROADS, ...SKIES].map(x => [x.id, x])); export const roadOf = id => known.get(id) ?? null; export const isSky = id => !!known.get(id)?.stars; export const nameIn = (x, arabic) => arabic ? x.ar : x.en;

/** How long the whole way is, or nothing when the clock has no end. */
const lengthOf = e => e.waiting ? e.active + e.remaining : e.countdown ? e.target : e.hasSlides ? (e.pages > 0 ? e.pages * e.target : null) : e.estimate > 0 ? e.estimate : null;
/** One road up to an hour and a half; after that about one for every hour. Without an end, one for every hour. */
export function stage(e) {
  const l = e.road ?? [], all = lengthOf(e), n = all === null ? Infinity : all <= 1.5 * HOUR_ ? 1 : Math.round(all / HOUR_), each = all === null ? HOUR_ : Math.max(1, all / n), a = Math.max(0, e.active), i = e.complete ? n - 1 : Math.min(n - 1, Math.floor(a / each + 1e-9)), share = e.complete ? 1 : Math.min(1, a / each - i);
  return { id: l[i % Math.max(1, l.length)] ?? null, i, n, share };
}
/** What stands in the record: every road he was on and how much of it, "fjord:1,abyss:0.42". */
export function travelled(e) { if (!e.road?.length) return null; const s = stage(e), l = []; for (let i = 0; i <= Math.min(s.i, 40); i++) { const x = i < s.i ? 1 : Math.round(s.share * 100) / 100; if (x >= 0.02) l.push(`${e.road[i % e.road.length]}:${x}`); } return l.join(',') || null; }
const read = t => String(t ?? '').split(',').map(x => x.split(':')).filter(x => known.has(x[0])).map(([id, x]) => [id, Math.min(1, Math.max(0, Number(x) || 0))]);

const more = {
  /** Every road and constellation he was on: how often, how often to its end, and for how long. */
  travels() { return this.once('travels', () => { const m = new Map(), seen = new Set(); for (const s of this.sessions) { if (!s.road) continue; const l = read(s.road), key = sittingID(s) + s.road, all = l.reduce((n, x) => n + x[1], 0); for (const [id, x] of l) { const o = m.get(id) ?? { times: 0, whole: 0, seconds: 0 }; if (!seen.has(key)) { o.times++; if (x >= 0.995) o.whole++; } o.seconds += all ? s.activeSeconds * x / all : 0; m.set(id, o); } seen.add(key); } return m; }); },
  /** The way for a session: the one he picked first, then those he has seen the least. */
  roadsFor(look, startedAt, pick = '') { const l = look === 'sky' ? SKIES : ROADS, T = this.travels(), seed = Math.floor(startedAt / 1000) | 0; return l.map((x, i) => [x.id === pick ? -1 : T.get(x.id)?.times ?? 0, luck(seed, i), x.id]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).slice(0, MOST).map(x => x[2]); },
};
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

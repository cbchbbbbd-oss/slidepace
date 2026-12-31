// The long journeys he has made, read from the records and from nothing else: what he studied on the way, how long it took him with the rests, how fast he was, and how that compares with the
// journeys before. The iPad follows the same rules (SlidePace/Model/Trips.swift).
import { Store } from './store.js'; import { sittingID, shares, isAgain, low, GENERAL } from './records.js'; import { longOf, stagesIn } from './roads.js';

const APART = 2 * 3600e3, add = (l, f) => l.reduce((n, x) => n + f(x), 0);
/** One way of going through slides is only measured against the same way: new slides against new ones, revision against revision. */
const rateOf = (n, seconds) => n >= 10 && seconds >= 600 ? n / (seconds / 3600) : null;

/** A journey: from the day he set off until he arrived, or until he set off again. */
export function measure(id, rounds, done) {
  const active = add(rounds, r => r.active), runs = [], files = new Map(), stops = rounds.flatMap(r => r.pauses).filter(p => p >= 60), rests = []; let last = null;
  for (const r of rounds) { if (!last || r.from - last[1] > APART) runs.push(last = [r.from, r.to]); else { if (r.from - last[1] >= 20e3) rests.push((r.from - last[1]) / 1000); last[1] = Math.max(last[1], r.to); } for (const x of r.files) { const k = (x.subject ?? '') + '|' + low(x.name ?? '') + (x.again ? '|again' : ''), o = files.get(k) ?? { name: x.name, subject: x.subject, subjectName: x.subjectName, again: x.again, seconds: 0, slides: 0 }; o.seconds += x.seconds; o.slides += x.slides; files.set(k, o); } }
  const l = [...files.values()].sort((a, b) => b.seconds - a.seconds), of = again => { const x = l.filter(f => !!f.again === again && f.slides > 0); return [add(x, f => f.slides), add(x, f => f.seconds)]; }, fresh = rateOf(...of(false)), over = rateOf(...of(true)), wall = Math.max(active, add(runs, r => (r[1] - r[0]) / 1000)), j = longOf(id), stages = rounds.flatMap(r => r.stages.map(([n, x]) => ({ n, x, seconds: r.active * x / r.all, slides: r.slides * x / r.all })));
  return { id, key: rounds[0].id, done, from: rounds[0].from, to: rounds.at(-1).to, active, wall, days: runs.length, rounds, files: l, slides: add(l, f => f.slides), rests: { n: rests.length, seconds: add(rests, x => x) }, stops: { n: stops.length, seconds: add(stops, x => x) }, rate: fresh ?? over, kind: fresh !== null ? 'new' : over !== null ? 'again' : null, last: stages.at(-1)?.n ?? 0, whole: stages.filter(s => s.x >= 0.995).length, stages,
    speed: active > 0 ? (j.to - j.from) * add(stages, s => s.x) / j.stages.length / (active / 3600) : 0 };
}
/** What there is to say when two journeys are held against each other. Percent and seconds only; the page finds the words. */
export function weigh(trip, before) {
  const o = { facts: [] }, was = before.filter(t => t.done), last = was.at(-1) ?? null, like = was.filter(t => t.kind && t.kind === trip.kind), near = like.at(-1) ?? null, off = t => (t.wall - t.active) / Math.max(1, t.active); o.last = last;
  if (near && trip.rate) { const p = Math.round((trip.rate / near.rate - 1) * 100); o.facts.push({ what: Math.abs(p) < 3 ? 'even' : p > 0 ? 'faster' : 'slower', percent: Math.abs(p), than: near }); if (like.length > 1 && trip.rate > Math.max(...like.map(t => t.rate))) o.facts.push({ what: 'best', of: like.length + 1 }); else if (like.length > 1 && trip.rate > near.rate && near.rate > like.at(-2).rate) o.facts.push({ what: 'rising', n: 3 }); }
  if (last) { const d = Math.round((off(trip) - off(last)) * 60); if (Math.abs(d) >= 1) o.facts.push({ what: d > 0 ? 'moreRest' : 'lessRest', minutes: Math.abs(d), now: Math.round(off(trip) * 60) }); }
  const r = trip.rounds.map(x => ({ n: x.stages.at(-1)[0], rate: rateOf(x.slides, x.active) })).filter(x => x.rate !== null); if (r.length > 2) { const top = r.reduce((a, b) => b.rate > a.rate ? b : a), end = r.at(-1); o.facts.push({ what: 'peak', stage: top.n, rate: Math.round(top.rate) }); if (end.rate < r[0].rate * 0.75) o.facts.push({ what: 'tired', percent: Math.round((1 - end.rate / r[0].rate) * 100) }); }
  if (trip.stops.seconds >= 600) o.facts.push({ what: 'stops', n: trip.stops.n, seconds: trip.stops.seconds }); return o;
}
const more = {
  /** All long journeys in the order in which he set off. The one he is on is the last that is not done. */
  trips() { return this.once('trips', () => {
    const m = new Map(); for (const s of this.sittings) { const way = s.road ? stagesIn(s.road) : null; if (!way?.length) continue; const k = sittingID(s) + s.road, o = m.get(k) ?? { id: sittingID(s), way, from: Infinity, to: 0, active: 0, slides: 0, files: [], pauses: [] }; m.set(k, o); o.from = Math.min(o.from, s._s); o.to = Math.max(o.to, s._e); o.active += s.activeSeconds; for (const p of s.pauses ?? []) if (!o.pauses.some(q => q[0] === p.start)) o.pauses.push([p.start, p.seconds]);
      for (const x of shares(s)) { const n = x.pages ?? 0; o.slides += n; if (x.name || n || s.subjectID) o.files.push({ name: x.name, subject: s.subjectID, subjectName: s.subjectID === GENERAL ? null : s.subjectName, again: isAgain(s), seconds: x.seconds, slides: n }); } }
    const l = [], open = new Map(), close = (id, done) => { const o = open.get(id); if (o) { l.push(measure(id, o.rounds, done)); open.delete(id); } };
    for (const r of [...m.values()].sort((a, b) => a.from - b.from)) { const id = r.way[0][0], round = { id: r.id, from: r.from, to: r.to, active: r.active, slides: r.slides, files: r.files, pauses: r.pauses.map(p => p[1]), stages: r.way.map(x => [x[1], x[2]]), all: r.way.reduce((n, x) => n + x[2], 0) }; let o = open.get(id); if (o && (round.stages[0][0] < o.next || (o.next === 1 && round.stages[0][0] === 1))) { close(id, false); o = null; } if (!o) open.set(id, o = { rounds: [], next: 1 }); o.rounds.push(round); for (const [n, x] of round.stages) if (x >= 0.995) o.next = n + 1; if (o.next > longOf(id).stages.length) close(id, true); }
    for (const id of [...open.keys()]) close(id, false); return l.sort((a, b) => a.from - b.from); }); },
};
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

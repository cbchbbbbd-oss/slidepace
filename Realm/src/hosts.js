// Armies in the field. He sends them wherever he likes, they put up their tents there, and they stay until he says where to next. They walk only while he studies: the clock on the wall takes nobody a step further.
// Every order is a deed of a new kind, and the road stands in the deed itself: another device never has to find it again, and an older version passes over it.
import { REGIONS, TROOPS } from './catalog.js'; import { fx } from './wide.js';
import { clamp, note, camp, take, strength, rank, swift, lackWay, discover, recount } from './rules.js'; import { hasty } from './army.js'; import { meetings, enemies, route, nearest } from './bands.js'; import { boon } from './tribes.js'; import { blockade } from './shores.js';

const hyp = Math.hypot, EDGE = 2040;
/** Metres of road in an hour of study, how close two camps have to be to become one, and how far from a town its ring lies. */
export const PACE = 300, NEAR = 45, RING = 130;
export const lengthOf = way => { let n = 0; for (let k = 1; k < way.length; k++) n += hyp(way[k][0] - way[k - 1][0], way[k][1] - way[k - 1][1]); return n; };
/** So long, in minutes of study, these men need for that road. The way back is known: it takes half. */
export const walk = (S, m, men, back = false) => Math.max(10, Math.round(m / PACE * 60 * swift(S) * (men.length && men.every(p => TROOPS[p.trade]?.ride) ? 0.65 : 1) * hasty(S) * (boon(S, 'rih') ? 5 / 6 : 1) * fx(S, 'march') * (back ? 0.5 : 1)));
/** What came as a road, made safe: numbers only, inside the map, never without an end. */
export function road(way, from, to = null) { const l = (Array.isArray(way) ? way : []).filter(p => Array.isArray(p) && Number.isFinite(p[0]) && Number.isFinite(p[1])).slice(0, 90).map(p => [clamp(p[0], -EDGE, EDGE), clamp(p[1], -EDGE, EDGE)]); if (to) l.push(to); return [from, ...l.slice(l.length > 1 && hyp(l[0][0] - from[0], l[0][1] - from[1]) < 60 ? 1 : 0)]; }
/** A point on a road, k from 0 to 1. */
export function along(way, k) { let d = lengthOf(way) * clamp(k, 0, 1); for (let i = 1; i < way.length; i++) { const [a, b] = [way[i - 1], way[i]], n = hyp(b[0] - a[0], b[1] - a[1]); if (d <= n) return n ? [a[0] + (b[0] - a[0]) * d / n, a[1] + (b[1] - a[1]) * d / n] : a; d -= n; } return way.at(-1); }
export const where = h => h.way ? along(h.way, h.done / h.need) : [h.x, h.z];
export const palace = S => { for (const t of S.things.values()) if (t.kind === 'palace') return [t.x, t.z]; return [0, 0]; };
export const troop = (S, h) => h.men.map(id => S.people.get(id)).filter(p => p && p.trip === h.id);
/** So many armies at once: two in the first village, six in an empire. */
export const hostRoom = S => 2 + Math.min(4, Math.floor(rank(S) / 2));
/** Is this place within the ring that an army lying there draws? */
export const rings = (id, x, z) => { const [a, b, R] = REGIONS[id].site; return hyp(a - x, b - z) <= R + RING; };
export const resting = S => [...S.hosts.values()].filter(h => !h.way);
/** Everybody who lies around that town. */
export const around = (S, id) => resting(S).filter(h => h.ring === id);
/** Camps that watch over a place of his, or over a friend's. */
export const guards = (S, id) => resting(S).filter(h => rings(id, h.x, h.z));
/** Study in front of the wall until a town gives up by itself, and how much stronger than they one has to be for that. */
export const patience = id => 6 + 3 * REGIONS[id].v.lv, awe = id => REGIONS[id].fort ? 1 : 1.25;
/** A ring has to be closed: so many men it takes to watch every path out of that town. */
export const watchers = id => 4 + 4 * REGIONS[id].v.lv, closed = (S, id) => clamp(around(S, id).reduce((n, h) => n + troop(S, h).length, around(S, id).length ? blockade(S, id) : 0) / watchers(id));
/** What an army near the capital adds to its defence when somebody comes: two thirds of what it could do in the open. And a castle that is ringed cannot send everybody. */
export const posted = S => { if (!S.hosts.size) return 0; const [x, z] = palace(S), l = resting(S).filter(h => hyp(h.x - x, h.z - z) < 420).flatMap(h => troop(S, h)); return l.length ? Math.round(strength(S, l) * 0.66) : 0; };
export const pinned = (S, who) => S.hosts.size && resting(S).some(h => h.ring && REGIONS[h.ring].v.foe === who) ? 0.75 : 1;

const settleAt = (h, x, z) => { h.x = x; h.z = z; h.way = null; h.need = h.done = h.h = 0; };
function free(S, h) { for (const p of troop(S, h)) p.trip = null; S.hosts.delete(h.id); recount(S); }
function set(S, h, way, { back = false, ring = null } = {}) { const at = where(h); h.way = road(way, at, back ? palace(S) : null); if (h.way.length < 2) h.way.push(at); h.need = walk(S, lengthOf(h.way), troop(S, h), back); h.done = 0; h.h = 0; h.back = back; h.ring = null; h.want = !back && REGIONS[ring] && !REGIONS[ring].isle ? ring : null; }
/** Some of them, or all: whoever is named goes, the others stay where they are. */
function part(S, e) { const h = S.hosts.get(e.host); if (!h) return null; const all = troop(S, h), some = Array.isArray(e.men) ? all.filter(p => e.men.includes(p.id)) : all; if (!some.length) return null; if (some.length === all.length) return h; const [x, z] = where(h), q = { id: e.id, nr: ++S.hostNr, men: some.map(p => p.id), way: null, x, z, need: 0, done: 0, h: 0, back: false, ring: null, want: null }; for (const p of some) p.trip = q.id; h.men = h.men.filter(id => !q.men.includes(id)); S.hosts.set(q.id, q); return q; }
/** They are there. Tents up, or home; whoever finds friends lies down beside them. */
function arrive(S, h) {
  const [x, z] = h.way.at(-1); if (h.back) { const n = h.men.length; free(S, h); note(S, 'returned', n); return; } settleAt(h, x, z); if (!S.been.some(q => hyp(q[0] - x, q[1] - z) < 90) && S.been.length < 90) S.been.push([Math.round(x), Math.round(z)]);
  for (const [id, r] of Object.entries(REGIONS)) if (!r.isle && !S.regions.has(id) && (hyp(r.at[0] - x, r.at[1] - z) < r.r * 0.9 || rings(id, x, z)) && !lackWay(S, id)) discover(S, id);
  const L = h.want && S.regions.get(h.want); h.ring = L && !L.own && !L.bond && rings(h.want, x, z) ? h.want : null; h.want = null;
  const o = resting(S).find(q => q !== h && hyp(q.x - x, q.z - z) < NEAR); if (o) { for (const p of troop(S, h)) { p.trip = o.id; o.men.push(p.id); } S.hosts.delete(h.id); o.ring ??= h.ring; note(S, 'merged', o.nr, o.men.length); return; }
  note(S, h.ring ? 'ringed' : 'camped', h.nr, h.ring); }
/** Beaten: back to the capital, on the road they came or on the next one there is. */
export function retreat(S, h) { const [x, z] = where(h), k = h.way ? h.done / h.need : 0, L = h.way ? lengthOf(h.way) * k : 0; let way = []; if (h.way) { let d = 0; for (let i = 1; i < h.way.length; i++) { d += hyp(h.way[i][0] - h.way[i - 1][0], h.way[i][1] - h.way[i - 1][1]); if (d < L) way.unshift(h.way[i]); } } else way = (route(nearest(x, z), 'home') ?? []).slice(0, -1); h.men = troop(S, h).map(p => p.id); if (!h.men.length) { S.hosts.delete(h.id); return; } set(S, h, way, { back: true }); }
/** So many minutes of study reach those in the field. While an enemy is on the road they are looked at every quarter of an hour, so that nobody walks through anybody. */
export function field(S, m) { if (!S.hosts.size || !enemies(S).length) { march(S, m); return meetings(S, m); } for (let left = m; left > 0.001; left -= 15) { march(S, Math.min(15, left)); meetings(S, left === m ? m : 15); } }
function march(S, m) {
  if (!S.hosts.size) return; for (const h of [...S.hosts.values()]) {
    if (!S.hosts.has(h.id)) continue; h.men = troop(S, h).map(p => p.id); if (!h.men.length) { S.hosts.delete(h.id); continue; } let t = m; if (h.way) { h.done += m; if (h.done < h.need) continue; t = h.done - h.need; arrive(S, h); if (!S.hosts.has(h.id)) continue; }
    h.h += t / 60; const id = h.ring; if (!id) continue; const L = S.regions.get(id); if (!L || L.own || L.bond) { h.ring = null; continue; }
    // nothing goes in or out: they grow weaker, and one day somebody comes out with the keys
    const l = around(S, id), tight = closed(S, id); L.p = Math.max(Math.min(L.p, 0.6 * L.full), L.p - 0.012 * L.full * tight * t / 60 / l.length); const foe = camp(S, id); if (tight < 1 || Math.max(...l.map(q => q.h)) < patience(id) || strength(S, l.flatMap(q => troop(S, q)), id) < foe.power * awe(id)) continue;
    const q = l[0]; take(S, { id: q.id + 'k' + id, kind: 'march', region: id, men: q.men.slice(), host: { ...q } }, L, { yielded: 1 }); for (const x of S.hosts.values()) if (x.ring === id) x.ring = null; } }
/** After a battle, or after the keys: whoever is still there goes back to the tents. */
export function regroup(S, t) { const k = S.trips.indexOf(t); if (k >= 0) S.trips.splice(k, 1); const men = t.men.filter(id => S.people.has(id)); S.sum = null; if (!men.length) { S.hosts.delete(t.host.id); return; } for (const id of men) S.people.get(id).trip = t.host.id; S.hosts.set(t.host.id, { ...t.host, men, way: null, need: 0, done: 0, h: 0, ring: null, want: null, back: false }); }

/** Men who come over the water: their tents stand on the beach at once. */
export function landHost(S, id, men, x, z, ring = null) { if (!men.length || S.hosts.has(id)) return; const h = { id, nr: ++S.hostNr, men: men.map(p => p.id), way: [[x, z], [x, z]], x, z, need: 1, done: 1, h: 0, back: false, ring: null, want: ring }; for (const p of men) p.trip = id; S.hosts.set(id, h); S.sum = null; arrive(S, h); }

export const HOSTS = {
  /** An army leaves the capital. */
  host(S, e) { const men = (Array.isArray(e.men) ? e.men : []).map(id => S.people.get(id)).filter(p => p && TROOPS[p.trade] && !p.trip && !p.isle); if (!men.length || S.hosts.has(e.id)) return; const [x, z] = palace(S), h = { id: e.id, nr: ++S.hostNr, men: men.map(p => p.id), way: null, x, z, need: 0, done: 0, h: 0, back: false, ring: null, want: null }; for (const p of men) p.trip = h.id; S.hosts.set(h.id, h); set(S, h, e.way, { ring: e.ring }); S.sum = null; note(S, 'setout', h.nr, men.length); },
  /** On to somewhere else, all of them or some. */
  hostgo(S, e) { const h = part(S, e); if (h) set(S, h, e.way, { ring: e.ring }); },
  hostback(S, e) { const h = part(S, e); if (h) { set(S, h, e.way, { back: true }); note(S, 'hostback', h.nr); } },
  /** All of them to one place, each by its own road. */
  hostcall(S, e) { let n = 0; for (const [id, way] of Object.entries(e.ways ?? {})) { const h = S.hosts.get(id); if (h) { set(S, h, way); n++; } } if (n) note(S, 'called', n); },
  /** What they do when an enemy comes by: stand in his way, or let him pass. */
  hostpass(S, e) { const h = S.hosts.get(e.host); if (h) h.pass = e.pass ? 1 : 0; },
  hostname(S, e) { const h = S.hosts.get(e.host); if (h) h.name = String(e.name ?? '').slice(0, 24); },
  /** Out of the tents and against the wall. The camp stays, and whoever lives comes back to it. */
  hostfight(S, e) { const h = S.hosts.get(e.host), men = h ? troop(S, h) : []; if (!h || h.way || !men.length || !REGIONS[e.region] || !rings(e.region, h.x, h.z) || !camp(S, e.region)) return; S.hosts.delete(h.id); for (const p of men) p.trip = e.id; S.trips.push({ kind: 'march', id: e.id, region: e.region, men: men.map(p => p.id), at: e.at, need: 10, done: 10, there: S.h, study: 1, host: { ...h, men: [] } }); S.sum = null; note(S, 'arrived', e.region, e.id, 1); },
};

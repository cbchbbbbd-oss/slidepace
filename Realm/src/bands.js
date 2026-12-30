// Enemies on the road, and armies that meet there. Whoever marches against the capital takes a real road and needs real hours for it; whoever stands in his way fights him, wherever that is, and the stronger side goes on. Afterwards the book says why it ended as it did.
// Nothing of this exists before his first army has left the capital: older kingdoms read exactly as before.
import { REGIONS, TROOPS, BARRED } from './catalog.js'; import { PLACES, ROADS } from './roads.js';
import { clamp, note, camp, rank, FOES, luck, knows, threat, worth, stars, fall, home, settle } from './rules.js';
import { scene, judge, known, tread, armOf, kit, lead, raidWay, foeMen, leave, fought, careful, room } from './army.js';
import { lengthOf, along, palace, troop, where, resting, pinned, retreat, around } from './hosts.js';

const hyp = Math.hypot, HOUR = 3600e3, sum = (l, f) => l.reduce((n, x) => n + f(x), 0);
/** Metres between two armies at which neither can pass the other, metres an enemy walks in an hour, and hours he lies before the capital before he attacks. */
export const MEET = 140, STRIDE = 38, LIES = 24;
const links = new Map(), routes = new Map(); function weave() { for (const [a, b, ...way] of ROADS) { const l = [PLACES[a], ...way, PLACES[b]], n = lengthOf(l); for (const [p, q, w] of [[a, b, l], [b, a, l.slice().reverse()]]) { if (!links.has(p)) links.set(p, []); links.get(p).push([q, n, w]); } } }
/** The road from one place to another, by way of the places between them. */
export function route(from, to) { const key = from + '>' + to; if (routes.has(key)) return routes.get(key); if (!links.size) weave(); const far = { [from]: 0 }, by = {}, open = new Set([from]); while (open.size) { const a = [...open].sort((x, y) => far[x] - far[y] || (x < y ? -1 : 1))[0]; open.delete(a); if (a === to) break; for (const [b, n, w] of links.get(a) ?? []) if (far[a] + n < (far[b] ?? 1e9)) { far[b] = far[a] + n; by[b] = [a, w]; open.add(b); } } let l = null; if (far[to] !== undefined) { l = [PLACES[to]]; for (let k = to; k !== from; k = by[k][0]) l = [...by[k][1].slice(0, -1), ...l]; } routes.set(key, l); return l; }
/** The place on the net of roads that is nearest. */
export const nearest = (x, z) => Object.entries(PLACES).reduce((m, [k, p]) => { const d = hyp(p[0] - x, p[1] - z); return d < m[1] ? [k, d] : m; }, ['home', 1e9])[0];
/** Where somebody comes from: his castle, or the shore, or somewhere out of the fog. */
export const origin = b => b.from ?? (PLACES[FOES[b.who]] ? FOES[b.who] : b.who === 'later' ? 'shore' : ['fogwest', 'fogeast', 'fognorth'][Math.floor(luck(b.id, 'fog') * 3)]);
/** The whole road of an enemy; those who want the capital end at the palace. */
export function roadOf(S, b) { const l = route(origin(b), b.to ?? 'home') ?? [PLACES[origin(b)], PLACES[b.to ?? 'home']]; return b.to ? l : [...l.slice(0, -1), palace(S)]; }
/** How far he has come, 0 to 1, and where that is. */
export const gone = (S, b, h = S.h) => b.stop && h < b.stop[0] ? b.stop[1] : clamp((h - b.h0) / Math.max(1, b.h1 - b.h0));
export const at = (S, b, h = S.h) => along(roadOf(S, b), gone(S, b, h));
/** Everybody who is on the road against him now. Whoever already lies before the wall is no longer on the road. */
export const enemies = S => [...(S.raid?.h1 !== undefined && S.h < S.raid.h1 ? [S.raid] : []), ...S.bands];
export const foeOf = b => b.who ?? b.from;
const quiet = S => S.truce > S.h * HOUR - (S.tz ?? 0) * 60e3;
/** What the ground is like there. */
export const groundAt = (x, z) => { let g = 'steppe', n = 1e9; for (const r of Object.values(REGIONS)) { const d = hyp(r.at[0] - x, r.at[1] - z); if (!r.isle && d < r.r * 1.15 && d < n) { n = d; g = r.kind; } } return g; };
/** A town of his, or of friends, close enough to come out and help. */
const helpersAt = (S, x, z) => [...S.regions].filter(([id, L]) => (L.own || L.bond) && !REGIONS[id].isle && hyp(REGIONS[id].site[0] - x, REGIONS[id].site[1] - z) < 320).sort((a, b) => b[1].folk - a[1].folk)[0] ?? null;
const pct = k => Math.round((k - 1) * 100), saying = why => (k, w, ...a) => { if (Math.abs(pct(k)) >= 2) why.push([k > 1 ? 1 : 0, w, Math.abs(pct(k)), ...a]); return k; }, inOrder = why => why.sort((u, v) => v[0] - u[0] || v[2] - u[2]);
/** What these men are worth on that ground, and what makes them so: their stars, who leads them, the ground, the mood at home. */
export function weigh(S, men, ground, why = []) { const say = saying(why), hit = p => TROOPS[p.trade] ? kit(p).p[1] : 0, full = sum(men, p => hit(p) * worth(S, p)), star = p => [1, 1.15, 1.35, 1.6][stars(p)], bare = Math.max(0.01, sum(men, p => hit(p) * worth(S, p) / star(p) / lead(S, p)));
let a = bare; a *= say(sum(men, p => hit(p) * worth(S, p) / lead(S, p)) / bare, 'stars'); a *= say(full / Math.max(0.01, sum(men, p => hit(p) * worth(S, p) / lead(S, p))), 'lead'); a *= say(sum(men, p => hit(p) * worth(S, p) * tread(S, p, armOf(p), ground)) / Math.max(0.01, full), 'ground', ground); a *= say(0.85 + 0.3 * S.mood / 100, 'mood'); return a; }
/** What decides it, before or after: how much both sides are worth, and why. why: [[good for him or bad, what, …numbers]…] */
export function odds(S, b, men, { x, z, tents = false }) {
  const why = [], say = saying(why), ground = groundAt(x, z), way = raidWay(b); let a = weigh(S, men, ground, why); a *= say(tents ? 1.15 : 0.92, tents ? 'tents' : 'road');
  const t = S.war.stand.field, c = scene(S, men, { ground, way }), X = t && known(S, t) ? judge(S, t, c) : null; if (X) a *= say(X.k, 'plan', X.t); const near = helpersAt(S, x, z); if (near) { const n = Math.min(a * 0.2, near[1].folk * 0.4); if (n >= 1) { why.push([1, 'folk', Math.round(n), near[0]]); a += n; } }
  let p = b.power; for (const f of b.forts ?? []) why.push([1, 'fort', 15, f]); if (b.worn) why.push([1, 'worn', b.worn]); const pin = b.who ? pinned(S, b.who) : 1; if (pin < 1) why.push([1, 'pinned', pct(1 / pin), FOES[b.who]]); p *= pin; inOrder(why);
  return { mine: Math.round(a), theirs: Math.round(p), k: a / Math.max(1, p), foes: foeMen(p), ground, way, scene: c, X, near, why }; }
/** The same for a wall he has run against, and for his own when somebody runs against it. */
export function whyTook(S, t, men, X, day) { const why = [], r = REGIONS[t.region]; weigh(S, men, r.kind, why); const say = saying(why); if (X) say(X.k, 'plan', X.t); if (r.v.lv >= 4) why.push([0, 'walls', r.v.lv]); say(day, 'day'); return inOrder(why); }
export function whyHeld(S, X, d) { const why = [], say = saying(why), n = (k, w) => { if (k > 0) why.push([1, w, Math.round(k)]); }; n(d.towers, 'towers'); n(d.men, 'guards'); n(d.camp, 'camp'); say(0.85 + 0.3 * S.mood / 100, 'mood'); say(d.walls, 'archers'); if (X) say(X.k, 'plan', X.t); if (d.pin < 1) why.push([1, 'pinned', pct(1 / d.pin), d.who]); if (d.worn) why.push([1, 'worn', d.worn]); return inOrder(why); }
const onRoad = t => t.kind === 'march' && t.way && !t.back && t.there === undefined;
/** Who of his stands in the way of that enemy now. `m`: minutes of study in which those on the march have just come here. */
function facing(S, b, m) { const [x, z] = at(S, b), near = p => hyp(p[0] - x, p[1] - z) <= MEET, on = (way, done, need) => { for (let k = 0; k <= 6; k++) if (near(along(way, clamp((done - m * k / 6) / need)))) return true; return false; }; return [...S.hosts.values()].filter(h => !h.back && !h.pass && (h.way ? on(h.way, h.done, h.need) : near([h.x, h.z]))).concat(S.trips.filter(t => onRoad(t) && on(t.way, t.done, t.need))); }
export function meetings(S, m = 0) { if (!S.hosts.size && !S.trips.some(onRoad)) return; const l = enemies(S); if (!l.length || quiet(S)) return; for (const b of l) { if (b.stop && S.h < b.stop[0]) continue; const us = facing(S, b, m); if (us.length) clash(S, b, us); } }
/** They have met. */
function clash(S, b, us) {
  const of = u => S.hosts.has(u.id) ? troop(S, u) : u.men.map(i => S.people.get(i)).filter(Boolean), men = us.flatMap(of); if (!men.length) return; const [x, z] = at(S, b); if (!S.been.some(q => hyp(q[0] - x, q[1] - z) < 90) && S.been.length < 90) S.been.push([Math.round(x), Math.round(z)]); const tents = us.every(u => S.hosts.has(u.id) && !u.way), o = odds(S, b, men, { x, z, tents }), won = o.k >= 1, id = b.id + '-m' + (b.fights = (b.fights ?? 0) + 1), miss = clamp(1 - o.k), less = (o.X?.loss ?? 1) * careful(S);
  const r = { id, field: 1, band: b.id, kind: b.kind ?? 'raid', who: b.who ?? null, from: b.from ?? null, to: b.to ?? null, at: [Math.round(x), Math.round(z)], turn: heading(S, b), tents, power: o.theirs, def: o.mine, foes: o.foes, won, h: S.h, coins: 0, goods: {}, herd: {}, hit: [], way: o.way, ground: o.ground, plan: o.X && { t: o.X.t, ok: o.X.ok }, why: o.why, had: men.length, men: men.map(p => p.id), hosts: us.filter(u => S.hosts.has(u.id)).map(u => u.nr) };
  Object.assign(r, fall(S, men, id, won ? 0.2 / o.k ** 1.5 * less : (0.2 + 0.4 * miss) * less)); fought(S, o.X, won, men);
  if (won) { S.wins++; r.coins = Math.max(2, Math.round(o.theirs * 0.12)); S.purse += r.coins; S.mood = clamp(S.mood + 5, 5, 100); leave(S, id, { kind: 'raid', from: b.who ?? 'fog', power: o.theirs, way: o.way, lv: rank(S) }); r.taken = S.war.loot.get(id)?.men.length ?? 0; off(S, b); join(S, r, us, o.near); }
  else { S.losses++; S.mood = clamp(S.mood - 3 - 5 * miss, 5, 100); const was = b.was ??= b.power, left = Math.round(b.power * (1 - 0.72 * o.k ** 1.3)); r.cost = Math.round((1 - left / Math.max(1, b.power)) * 100); b.power = left; b.worn = Math.round((1 - left / was) * 100); r.left = left; if (left < was * 0.3) { r.turned = 1; off(S, b); } else { const k = gone(S, b); b.h0 += 3; b.h1 += 3; if (b.h !== undefined) b.h += 3; b.stop = [S.h + 3, k]; } for (const u of us) if (S.hosts.has(u.id)) retreat(S, u); else home(S, u); }
  S.sum = null; S.last = r; S.raids.push(r); if (S.raids.length > 40) S.raids.shift(); note(S, 'met', b.who ?? b.from, won ? 1 : r.turned ? 2 : 0, id); }
const heading = (S, b) => { const l = roadOf(S, b), k = gone(S, b), [x, z] = along(l, k), [u, w] = along(l, Math.min(1, k + 0.02)); return Math.atan2(u - x, w - z); };
const off = (S, b) => { if (S.raid === b) S.raid = null; else S.bands = S.bands.filter(q => q !== b); };
/** Young people of a village that has seen it want to come along. */
function join(S, r, us, near) { const h = us.find(u => S.hosts.has(u.id)); if (!h || !near || near[1].folk < 12) return; const n = 1 + Math.floor(luck(r.id, 'join') * 3); for (let i = 0; i < n && room(S) && near[1].folk > 8; i++) { const p = settle(S, r.id + '-j' + i, luck(r.id, 'arm', i) < 0.5 ? 'spear' : 'archer', S.h * HOUR - (S.tz ?? 0) * 60e3); p.trip = h.id; p.from = near[0]; h.men.push(p.id); near[1].folk--; r.joined = (r.joined ?? 0) + 1; r.joinedFrom = near[0]; } }
/** Every hour: forts of his shoot at whoever passes under them, and whoever has arrived does what he came for. */
export function roam(S) {
  if (!S.hostNr) return; for (const b of enemies(S)) { if (quiet(S)) { if (b.kind) { b.h0++; b.h1++; } continue; } const [x, z] = at(S, b); for (const f of new Set(Object.values(BARRED))) { const L = S.regions.get(f), [a, c] = REGIONS[f].site; if (L && (L.own || L.bond) && f !== b.to && !(b.forts ??= []).includes(f) && hyp(a - x, c - z) < 170) { b.forts.push(f); b.was ??= b.power; b.power = Math.round(b.power * 0.85); note(S, 'fortshot', f, foeOf(b)); } } }
  meetings(S); for (const b of S.bands.slice()) { if (S.h < b.h1 || !S.bands.includes(b)) continue; off(S, b); const L = S.regions.get(b.to); if (!L) continue;
    if (b.kind === 'relief') { const l = around(S, b.to); if (!l.length) continue; for (const h of l) h.h = 0; L.p = Math.min(L.full, Math.round(L.p + 0.3 * L.full)); note(S, 'relieved', b.to, foeOf(b)); continue; }
    if (!L.own) continue; if (L.p >= b.power) { L.loyal = Math.min(100, L.loyal + 6); note(S, 'townheld', b.to, foeOf(b)); continue; }
    const c = Math.floor(L.c); L.c = 0; L.loyal = Math.max(5, L.loyal - 18); L.folk = Math.max(6, Math.round(L.folk * 0.92)); for (const k of Object.keys(L.herd ?? {})) L.herd[k] = Math.ceil(L.herd[k] * 0.6); S.mood = clamp(S.mood - 4, 5, 100); S.sum = null; note(S, 'robbed', b.to, foeOf(b), c); } }
/** At dawn: neighbours march to a town he has ringed, and raiders to a village of his that nobody watches. */
export function stir(S, W, n, who) {
  if (!S.hostNr || S.bands.length > 1 || quiet(S) || W.days.get(n)?.x) return; const key = (...l) => luck(S.founded, n, 'band', ...l), send = (kind, from, to, name, power) => { const l = route(from, to); if (!l) return; const need = Math.max(14, Math.round(lengthOf(l) / STRIDE)), b = { id: 'b' + n + kind[0], kind, who: name, from, to, power: Math.max(6, Math.round(power)), h0: n * 24 + 6, h1: n * 24 + 6 + need }; S.bands.push(b); S.lastBand = n; note(S, 'foray', foeOf(b), kind, to, need); };
  const rung = resting(S).filter(h => h.ring && h.h >= 1 && !S.bands.some(b => b.to === h.ring)).map(h => h.ring)[0]; if (rung && key('relief') < 0.4) { const l = Object.keys(PLACES).filter(k => k !== rung && REGIONS[k] && camp(S, k) && route(k, rung)).sort((a, b) => lengthOf(route(a, rung)) - lengthOf(route(b, rung))), from = l[0]; if (from) return send('relief', from, rung, REGIONS[from].v.foe ?? null, camp(S, from).power * (0.35 + 0.35 * key('men'))); }
  const mine = [...S.regions].filter(([k, L]) => L.own && PLACES[k]).map(([k]) => k); if (!mine.length || S.raid || n - (S.lastBand ?? -9) < 4 || key('sack') >= 0.12 + 0.02 * rank(S)) return; const to = mine[Math.floor(key('town') * mine.length)], q = { id: 'b' + n + 's', who }; send('sack', origin(q), to, who, threat(rank(S), S.wins + S.losses) * (0.3 + 0.25 * key('power')) * (knows(S, 'watch') ? 0.8 : 1)); }

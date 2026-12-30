// The rules of the sea: the yard, voyages, the states over there, letters and treaties, landings and sieges. Only study moves anything here: a way of ten hours is ten hours of study.
// Every event is a new kind, so that an older version of the kingdom on the other device passes over it and goes on as before.
import * as SW from './seaworks.js'; import { statesOf, near, locked, fx, ended, soldIn, cravings, isWide, CRAVE } from './wide.js'; import { SHIPS, REFIT, REFITC, PORTS, STATES, FIRST3, KIN, TALKS, WORKS, STORES, RATION, ISLES, capitalOf } from './seas.js';
import { GOODS, CITIES, REGIONS, TROOPS } from './catalog.js';
import { HOUR, weather, clamp, sum, luck, knows, totals, rank, threat, coins, note, spend, settle, fall, strength, chance, hoursOf, worth, camp, take, stock, foodIn } from './rules.js'; import { kit, orders, stance, sailWay, leave, fought, pioneers, schemes, screened } from './army.js'; import { boon } from './tribes.js'; import { wives, FOUR } from './house.js'; import { isNew, pressed, shooting, wordKept } from './parley.js'; import * as B from './boats.js'; import * as T from './tide.js'; import { patrol } from './shores.js'; import { tend } from './colony.js';

const STATE = FIRST3, per = m => m / 60;
/** How the sea begins: nothing built, three neighbours who do not like him much. */
export const freshState = k => ({ open: null, need: STATES[k].open * 60, done: 0, on: false, mood: STATES[k].mood, pact: STATES[k].pact ?? 'war', truce: 0, navy: STATES[k].navy, talk: null, kin: null, fallen: false, oaths: 0, raids: 0 });
export const freshSea = () => ({ ships: new Map(), trips: [], camps: {}, states: Object.fromEntries(STATE.map(k => [k, freshState(k)])), wed: {}, raid: null, letters: new Map(), won: 0, lost: 0, traded: 0, talks: 0, oaths: 0, last: null, results: [] });

// MARK: the yard and its ships
export const yard = S => { let n = 0; for (const t of S.things.values()) if (t.kind === 'shipyard') n = Math.max(n, t.site ? t.whole ? 0 : t.level - 1 : t.level); return n; };
/** So many ships can be worked on at once: one in a small yard, three in a large one. */
export const slips = S => { let n = 0; for (const t of S.things.values()) if (t.kind === 'shipyard') n += t.site ? t.whole ? 0 : t.level - 1 : t.level; return n; };
export const inYard = S => [...S.sea.ships.values()].filter(q => q.site);
/** Room for ships: the harbour is as large as the yard. */
export const berths = S => 3 + 5 * slips(S) + (T.tided(S) ? T.havenOf(S).berths : 0);
const plain = v => Math.max(1, v < 100 ? Math.round(v) : v < 1000 ? Math.round(v / 5) * 5 : Math.round(v / 10) * 10);
export const shipPrice = (S, kind) => { const c = SHIPS[kind], n = sum(S.sea.ships.values(), q => q.kind === kind ? 1 : 0); return { coins: plain(c.c * 1.06 ** n * fx(S, 'hull')), goods: c.g, minutes: Math.round(c.m * (knows(S, 'masters') ? 0.75 : 1)) }; };
export const refitPrice = (S, q) => { const c = SHIPS[q.kind], k = REFITC[q.lv + 1]; return k ? { coins: plain(c.c * k), goods: Object.fromEntries(Object.entries(c.g).map(([g, n]) => [g, Math.ceil(n * k)])), minutes: Math.round(c.m * k) } : null; };
export const mendPrice = (S, q) => { const c = SHIPS[q.kind]; return { coins: plain(c.c * 0.35 * q.hurt), goods: { planks: Math.max(1, Math.ceil((c.g.planks ?? 10) * 0.4 * q.hurt)) }, minutes: Math.max(15, Math.round(c.m * 0.35 * q.hurt)) }; };
/** Why a ship cannot be laid down: null, or [reason, what]. */
export function lackShip(S, kind) { const c = SHIPS[kind]; if (yard(S) < 1) return ['build', 'shipyard']; if (c.s && !knows(S, c.s)) return ['skill', c.s]; if (yard(S) < c.yard) return ['yard', c.yard]; if (B.isSmall(kind)) { if (B.smallOnes(S).length >= B.moorings(S)) return ['moorings', B.moorings(S)]; } else if (S.sea.ships.size - B.smallOnes(S).length >= berths(S)) return ['berths', berths(S)]; if (inYard(S).length >= slips(S)) return ['slips', slips(S)]; return null; }
/** What one ship can do now, and what several can do together: they sail as fast as the slowest. */
export const of = q => { const c = SHIPS[q.kind], k = REFIT[q.lv], w = 1 - 0.7 * q.hurt; return { hold: Math.round(c.hold * k), men: Math.round(c.men * k), power: c.power * k * w, speed: c.speed * (1 + 0.05 * (q.lv - 1)) }; };
export function fleet(S, l, men = []) { const o = { n: l.length, hold: 0, men: 0, power: 0, speed: 9, ride: false }; for (const q of l) { const x = of(q); o.hold += x.hold; o.men += x.men; o.power += x.power * (q.kind === 'fire' && boon(S, 'nar') ? 1.2 : 1); o.speed = Math.min(o.speed, x.speed); if (SHIPS[q.kind].ride) o.ride = true; } if (!l.length) o.speed = 1; o.speed *= (knows(S, 'fleet') ? 1.15 : 1) * (boon(S, 'lulu') ? 1.15 : 1); o.power += sum(men, p => (TROOPS[p.trade] ? kit(p).p[1] : 0) * worth(S, p) * (p.trade === 'marine' ? 0.8 : 0.22) * (kit(p)?.sea ?? 1)); o.power = Math.round(o.power * (knows(S, 'marines') ? 1.1 : 1) * fx(S, 'navy')); return o; }
/** Ships that lie at home, or before an island, and can put to sea. */
export const moored = (S, isle = null) => [...S.sea.ships.values()].filter(q => !q.site && !q.trip && (q.isle ?? null) === isle);
export const guardAtSea = S => fleet(S, T.tided(S) ? T.ready(S) : moored(S)).power;
/** Soldiers over there who have nothing to do. */
export const landed = (S, isle) => [...S.people.values()].filter(p => p.isle === isle && !p.trip && (p.sore ?? 0) <= S.h);

// MARK: ways
/** Minutes of study to a port or a state, one way. */
export const sailing = (S, to, l) => SW.shine(S, Math.round((STATES[to] ? STATES[to].way : PORTS[to]) * 60 * fx(S, 'sail') / fleet(S, l).speed));
/** Which way is charted now, and which one could be next: they are found one after the other, the nearest first. */
export const nextRoute = S => statesOf(S).find(k => S.sea.states[k].open === null) ?? null;
export const routeOn = S => statesOf(S).find(k => S.sea.states[k].on && S.sea.states[k].open === null) ?? null;
export function lackRoute(S, k, W = null) { const x = S.sea.states[k]; if (x.open !== null) return ['open']; if (x.on) return ['runs']; if (nextRoute(S) !== k) return ['first', nextRoute(S)]; if (!knows(S, 'boats')) return ['skill', 'boats']; if (!S.sea.ships.size || ![...S.sea.ships.values()].some(q => !q.site && SHIPS[q.kind].cls !== 'fish')) return ['ship']; const g = W && locked(S, W, k); if (g) return ['gate', g.w, g.have, g.need]; return null; }
/** What a cargo brings in a port over the sea: the further away the more, and less for every further piece. */
export function cargoWorth(S, to, load, crave = cravings(S, to)) { const h = PORTS[to]; let v = 0; if (!h) return 0; const k = 1.5 + 0.045 * h; for (const [g, n] of Object.entries(load)) { const cut = 90; v += GOODS[g][1] * cut * Math.log(1 + n / cut) * k * (soldIn(S, to).includes(g) ? 0.6 : crave.includes(g) ? CRAVE : 1); } return Math.floor(v * fx(S, 'price') * (1 + 0.06 * sum(statesOf(S), s => ['trade', 'kin', 'ally'].includes(S.sea.states[s].pact) ? 1 : 0))); }
/** What a piece costs over there, when his captain buys. */
export const buyThere = (to, g) => GOODS[g][1] * 1.25;
/** How likely pirates or hostile sails are on that way. */
export const danger = (S, to, l) => { const h = STATES[to] ? STATES[to].way : PORTS[to], foes = Math.min(4, near(S).filter(k => S.sea.states[k].pact === 'war' && !truced(S, k)).length), guard = fleet(S, l).power; return clamp((0.06 + 0.012 * h + 0.05 * foes) * 60 / (60 + guard * 1.6) * (boon(S, 'lulu') ? 0.7 : 1) * (l.some(q => SHIPS[q.kind].cls === 'scout') ? 0.6 : 1) * patrol(S) * SW.calmer(S), 0.01, 0.5); };

// MARK: how they stand to each other
const now = S => S.h * HOUR - (S.tz ?? 0) * 60e3;
export const truced = (S, k) => S.sea.states[k].truce > now(S);
export const hostile = (S, k) => { const x = S.sea.states[k]; return !x.fallen && x.pact === 'war' && !truced(S, k); };
/** The sea looks at him from the day he has a yard, or once the kingdom is worth looking at. */
export const awake = S => !!S.founded && (yard(S) > 0 || S.sea.ships.size > 0 || (rank(S) >= 5 && hoursOf(S) >= 100));
export const might = S => totals(S).def + guardAtSea(S);
/** How willing they are to sign: 0..1, and why: [[what, how much]…]. */
export function favour(S, k, kind) {
  const x = S.sea.states[k], c = STATES[k], T = TALKS[kind]; if (kind === 'gift') return { p: 1, why: [] }; const why = [], put = (n, v) => { if (Math.abs(v) > 0.004) why.push([n, v]); return v; }; let p = put('kind', T.base);
  p += put('mood', x.mood / 100 * (kind === 'vassal' ? 0.15 : 0.62)); const r = might(S) / Math.max(1, c.army * 0.5 + x.navy); p += put('might', clamp((r - 0.55) * (kind === 'vassal' ? 0.55 : 0.28), -0.2, kind === 'vassal' ? 0.8 : 0.3)); const mine = Object.keys(ISLES[k]).filter(id => S.regions.get(id)?.own).length; p += put('lands', mine * (kind === 'vassal' ? 0.13 : 0.05)); const s = siegeAt(S, capitalOf(k)); if (s) p += put('siege', 0.12 + 0.45 * (1 - s.food / s.food0)); p += put('oaths', -0.22 * S.sea.oaths); if (ended(S, k)) p += put('tale', 0.22); if (x.pact === 'trade') p += put('friends', 0.08); if (x.pact === 'peace') p += put('friends', 0.12); if (x.pact === 'kin') p += put('family', 0.2); if (knows(S, 'dynasty')) p += put('house', 0.06); return { p: clamp(p, 0.02, 0.97), why };
}
export const talkCost = (S, k, kind) => plain(TALKS[kind].c * STATES[k].rich), talkTime = (S, k, kind) => Math.round((STATES[k].way * (knows(S, 'pigeons') ? 0.6 : 1) + TALKS[kind].h) * 60);
/** Who of his house could still marry, and whom. The king himself marries once, a queen or a princess. */
export const suitors = (S, k) => STATES[k].match.flatMap(m => (m.to === 'king' ? (S.sea.wed.king || wives(S).length >= FOUR ? [] : [{ id: 'king', n: null }]) : KIN.filter(p => p.sex === m.to && !S.sea.wed[p.id] && !S.house.kinwed[p.id])).map(p => ({ mine: p, theirs: m })));
export function lackTalk(S, k, kind) { const x = S.sea.states[k], T = TALKS[kind]; if (x.fallen) return ['fallen']; if (x.talk) return ['runs']; if (T.s && !knows(S, T.s)) return ['skill', T.s]; const p = x.pact; if (kind === 'truce' && (p !== 'war' || truced(S, k))) return ['calm']; if (kind === 'trade' && p !== 'war') return ['has']; if (kind === 'peace' && !['war', 'trade'].includes(p)) return ['has']; if (kind === 'marry' && (x.kin || p === 'vassal')) return ['has']; if (kind === 'marry' && !suitors(S, k).length) return ['nobody']; if (kind === 'ally' && !['peace', 'trade', 'kin'].includes(p)) return ['peacefirst']; if (kind === 'vassal' && p === 'vassal') return ['has']; if (kind === 'union' && !(x.kin && x.mood >= 60)) return ['kinfirst']; return null; }
export const feel = (S, k, n) => { const x = S.sea.states[k]; x.mood = clamp(x.mood + n, -100, 100); };
/** The word is broken. Everybody hears of it. */
function betray(S, k) { const x = S.sea.states[k]; if (x.pact === 'war' && !truced(S, k)) return; x.oaths++; S.sea.oaths++; x.truce = 0; x.pact = 'war'; feel(S, k, -45); for (const o of statesOf(S)) if (o !== k) feel(S, o, -12); S.mood = clamp(S.mood - 8, 5, 100); S.sum = null; note(S, 'oath', k); }
/** The whole island is his: by the sword, by hunger or by a wedding. */
export function kneel(S, k, how) { const x = S.sea.states[k]; x.fallen = true; x.pact = 'mine'; x.talk = null; for (const id of Object.keys(ISLES[k])) { const L = S.regions.get(id); if (!L || L.own) continue; Object.assign(L, { own: how === 'union' ? 2 : 1, bond: 0, task: null, loyal: how === 'union' ? 90 : 45 }); S.taken.set(id, S.h); } S.mood = clamp(S.mood + 15, 5, 100); S.sum = null; note(S, how === 'union' ? 'crowned' : 'statefell', k); }

// MARK: sieges
/** The siege of a place, or null. It hangs on the army that lies before it. */
export const siegeOf = q => q?.siege ?? null, siegeAt = (S, id) => S.trips.find(q => q.region === id && q.siege && !q.back)?.siege ?? null;
export const menOf = (S, q) => q.men.map(i => S.people.get(i)).filter(Boolean);
/** Is the harbour of that place closed by his ships? A place without a harbour needs none. */
export const blocked = (S, id) => { const r = REGIONS[id]; if (!r.port) return true; return fleet(S, moored(S, r.isle)).power >= S.sea.states[r.isle].navy * 0.5 && moored(S, r.isle).some(q => SHIPS[q.kind].cls === 'war'); };
/** How tight the ring is: 1 = not a loaf gets in. */
export const grip = (S, q) => { const r = REGIONS[q.region], s = q.siege; let k = s.works.ring === true ? 1 : 0.4; if (!blocked(S, q.region)) k *= 0.45; if (r.capital) k *= 1 + sum(Object.entries(ISLES[r.isle]), ([id, x]) => S.regions.get(id)?.own ? x.food ?? 0 : 0); return k; };
/** What stands between him and the gate on the day of the storm: 0 = nothing. */
export const cover = s => clamp((s?.walls ?? 100) / 100 - (s?.works.ram === true ? 0.15 : 0) - (s?.works.tower === true ? 0.25 : 0) - (s?.plans?.path === true ? 0.2 : 0), 0, 1);
/** A storm, thought through before anybody runs: strength against strength, how likely, and which part of the men will not get up again. */
export function storm(S, q) { const B = shooting(q), f = camp(S, q.region), r = REGIONS[q.region], men = menOf(S, q), X = orders(S, q, men), a = strength(S, men, q.region) * (q.isle && hungry(S, q.isle) ? 0.7 : 1) * (X?.k ?? 1), w = (q.siege ? cover(q.siege) : r.v.lv >= 4 ? 1 : 0) * (X?.half ? 0.5 : 1), p = Math.round((f?.power ?? 0) * (1 + (r.v.lv >= 6 ? 1.1 : r.v.lv >= 4 ? 0.8 : 0) * w) * (1 + 0.18 * B)), won = a / Math.max(1, p); return { a: Math.round(a), p, c: chance(a, p), loss: clamp(0.42 * won ** -1.3 * (0.75 + 0.9 * w) * (X?.loss ?? 1) * (1 + 0.35 * B), 0.04, 0.95), wall: w, bows: B }; }
/** Soldiers eat so much in an hour of study. */
export const ration = S => RATION * (boon(S, 'ramla') ? 0.75 : 1) * fx(S, 'ration');
export const hungry = (S, isle) => (S.sea.camps[isle]?.food ?? 0) <= 0;
/** Hours of study until they have nothing left to eat, as things stand. */
export const starveIn = (S, q) => q.siege.food / Math.max(0.05, grip(S, q));
/** Hours the men over there can still eat. */
export const lasts = (S, isle) => { const n = sum(S.people.values(), p => p.isle === isle ? 1 : 0); return n ? (S.sea.camps[isle]?.food ?? 0) / (n * ration(S)) : Infinity; };
export const loseSome = (S, men, key, share) => { const l = men.filter(p => luck(key, p.id) < share); return l.length ? fall(S, l, key + 'x', 1) : { dead: [], sore: 0 }; };
/** A quarter of an hour of study: the newer kind of siege goes on in whole steps of this, so that it comes out the same however the study was counted. */
const STEP = 0.25;
function steps(S, q, h) { const s = q.siege; if (!isNew(s)) return besiege(S, q, h); s.rest = (s.rest ?? 0) + h; while (s.rest > STEP - 1e-6 && q.siege === s && !q.back) { s.rest -= STEP; besiege(S, q, STEP); } }
function besiege(S, q, h) {
  const s = q.siege, r = REGIONS[q.region], L = S.regions.get(q.region), men = menOf(S, q); if (!men.length || !camp(S, q.region)) { q.siege = null; return; } const was = s.h, quick = pioneers(S, men), screen = screened(S, q, men); s.h += h; if (s.plans) schemes(S, q, h);
  for (const [k, w] of Object.entries(s.works)) { if (w === true || typeof w !== 'object') continue; w.done += h * 60 * (knows(S, 'siegecraft') ? 1.3 : 1) * quick; if (w.done >= w.need) { if (k === 'treb') { s.engines++; delete s.works.treb; } else s.works[k] = true; if (k === 'mine') s.walls = Math.max(0, s.walls - 38); note(S, 'work', k, q.region); } }
  const throwers = s.engines + 0.6 * sum(men, p => p.trade === 'catapult' ? 1 : 0); s.walls = Math.max(0, s.walls - 0.55 * throwers * h); const had = s.food; s.food = Math.max(0, s.food - h * grip(S, q)); if (s.food < s.food0 * 0.3) L.p = Math.max(L.full * 0.45, L.p * (1 - 0.006 * h));
  // every day and night something happens: they come out, or a sickness goes through the tents
  for (let d = Math.floor(was / 24) + 1; d <= Math.floor(s.h / 24); d++) { const key = q.id + 's' + d; if (luck(key, 'out') < 0.42 && s.food > 0) { const a = strength(S, menOf(S, q), q.region), won = a * (0.8 + 0.4 * luck(key, 'day')) > L.p * 0.6, x = loseSome(S, menOf(S, q), key, (won ? 0.04 : 0.13) * (screen ? 0.6 : 1)); if (won) L.p = Math.round(L.p * 0.94); else if (!screen) { const w = Object.keys(s.works).find(k => typeof s.works[k] === 'object'); if (w) s.works[w].done *= 0.4; else if (s.engines) s.engines--; } note(S, won ? 'sortieheld' : 'sortie', q.region, x.dead.length); } else if (!boon(S, 'qasab') && luck(key, 'ill') < (knows(S, 'healing') ? 0.12 : 0.3)) { const x = loseSome(S, menOf(S, q), key + 'i', 0.07); if (x.dead.length + x.sore) note(S, 'ill', q.region, x.dead.length); } }
  if (r.capital && !s.relief && s.h > 40 && !blocked(S, q.region) && r.port) { s.relief = 1; s.food = Math.min(s.food0, s.food + s.food0 * 0.25); note(S, 'relief', q.region); }
  if (had > s.food0 * 0.3 && s.food <= s.food0 * 0.3) note(S, 'thin', q.region);
  if (isNew(s)) pressed(S, q, h, was);
  if (s.food <= 0) { take(S, q, L, { yielded: 1 }); }
}

// MARK: everything that moves while he studies
/** m minutes of study: ships grow in the yard, sails come nearer, envoys speak, a ring tightens. */
export function voyage(S, m, W) {
  const E = S.sea; T.drink(S, per(m)); if (E.works) SW.build(S, m); if (E.colonies) tend(S, per(m), W); if (!E.ships.size && !statesOf(S).some(k => E.states[k].on || E.states[k].talk) && !S.trips.some(q => isNew(q.siege))) return; const h = per(m);
  const l = inYard(S).slice(0, Math.max(0, slips(S))); for (const q of l) { q.site.done += m; if (q.site.done >= q.site.need - 1e-6) { const s = q.site; q.site = null; if (s.up) q.lv++; if (s.mend) q.hurt = 0; note(S, s.up ? 'refitted' : s.mend ? 'mended' : 'launched', q.kind, q.id); } }
  const k = routeOn(S); if (k) { const x = E.states[k]; x.done += m * B.quicker(S); if (x.done >= x.need - 1e-6) { x.open = S.h; x.on = false; for (const id of Object.keys(ISLES[k])) S.regions.set(id, found(S, id)); S.sum = null; note(S, 'charted', k); } }
  B.water(S, h);
  for (const k of statesOf(S)) { const x = E.states[k], q = x.talk; if (!q) continue; q.done += m; if (q.done >= q.need - 1e-6) { x.talk = null; answered(S, k, q); } }
  // armies on an island: food first, then the ways and the sieges
  const over = {}; if (statesOf(S).some(k => E.camps[k])) for (const p of S.people.values()) if (p.isle) over[p.isle] = (over[p.isle] ?? 0) + 1;
  for (const isle of statesOf(S)) { const n = over[isle]; if (!n) continue; const c = E.camps[isle] ??= { food: 0, h: 0 }, own = sum(Object.keys(ISLES[isle]), id => S.regions.get(id)?.own ? 0.5 + (ISLES[isle][id].food ?? 0) * 4 : 0); c.food = Math.max(0, c.food + (own - n * ration(S)) * h); if (c.food <= 0) { c.h += h; while (c.h >= 12) { c.h -= 12; const men = [...S.people.values()].filter(p => p.isle === isle), x = loseSome(S, men, isle + S.h + 'hunger' + Math.round(c.h * 10), 0.09); note(S, 'starving', isle, x.dead.length); } } else c.h = 0; }
  for (const q of S.trips.slice()) if (q.siege && !q.back) steps(S, q, h);
  for (const t of E.trips.slice()) { t.done += m; if (t.done < t.need) continue; const over = t.done - t.need; if (t.back) { E.trips.splice(E.trips.indexOf(t), 1); landAt(S, t); } else { arrive(S, t, W); if (t.back) t.done = Math.min(over, t.need - 1); } }
}
/** A land over there as it is found: like `place` at home. */
const found = (S, id) => { const v = REGIONS[id].v, p = Math.round(v.p * (0.92 + 0.16 * luck(S.founded, id, 'p'))); return { h: S.h, bond: 0, own: 0, lv: v.lv, folk: [0, 9, 14, 22, 36, 54, 80, 110, 140][v.lv], herd: { ...v.herd }, c: v.c, p, full: p, loyal: 0, task: null, up: null }; };
const turn = (S, t, k = 1) => { t.back = true; t.done = 0; t.need = Math.max(1, Math.round(t.way * k)); };
/** Ships, men and goods are home again, or stay over there. */
function landAt(S, t, isle = null) { for (const id of t.ships) { const q = S.sea.ships.get(id); if (q) { q.trip = null; q.isle = isle; } } for (const id of t.men ?? []) { const p = S.people.get(id); if (p) { p.trip = null; p.isle = isle; } } S.sum = null; if (isle) return; if (t.kind === 'peek') return B.told(S, t); if (t.coins) S.purse += t.coins; for (const [g, n] of Object.entries(t.brings ?? {})) { S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } if (t.kind === 'trade') { S.sea.traded++; note(S, 'sailedhome', t.to, t.coins ?? 0, t.brings ? Object.keys(t.brings)[0] : null, t.brings ? Object.values(t.brings)[0] : 0); } else note(S, 'fleethome', t.ships.length); }
const sink = (S, l, key, share) => { const gone = []; for (const q of l) { const r = luck(key, q.id); if (r < share) { gone.push(q); S.sea.ships.delete(q.id); } else if (r < share * 2.4) q.hurt = clamp(q.hurt + 0.25 + 0.5 * luck(key, q.id, 'hurt'), 0, 0.9); } return gone; };
/** Two fleets meet. Gives what came of it; ships that sink take a part of their men with them. */
function clash(S, t, power, key, mild = 1) { const l = t.ships.map(i => S.sea.ships.get(i)).filter(Boolean), men = (t.men ?? []).map(i => S.people.get(i)).filter(Boolean), a = fleet(S, l, men).power * (0.86 + 0.28 * luck(key, 'wind')), won = a >= power, k = a / Math.max(1, power), gone = sink(S, l, key, mild * (won ? clamp(0.22 / k ** 1.6, 0, 0.3) : clamp(0.75 - 0.3 * k, 0.35, 0.9))); t.ships = t.ships.filter(i => S.sea.ships.has(i)); const share = l.length ? gone.length / l.length : 0, x = men.length ? loseSome(S, men, key + 'm', won ? 0.05 + share * 0.5 : 0.25 + share * 0.6) : { dead: [], sore: 0 }; t.men = (t.men ?? []).filter(i => S.people.has(i)); if (won) S.sea.won++; else S.sea.lost++; return { sea: 1, won, power: Math.round(power), def: Math.round(a), gone: gone.map(q => ({ kind: q.kind, name: q.name })), dead: x.dead, sore: x.sore, h: S.h, id: key }; }
/** No ship is left: whoever is still alive comes home on planks and in fishing boats, and rests for two days. */
function wrecked(S, t) { S.sea.trips.splice(S.sea.trips.indexOf(t), 1); for (const i of t.men ?? []) { const p = S.people.get(i); if (p) { p.trip = null; p.isle = null; p.sore = Math.max(p.sore ?? 0, S.h + 48); } } S.sum = null; }
export const tell = (S, x) => { S.sea.last = x; S.sea.results.push(x); if (S.sea.results.length > 30) S.sea.results.shift(); };
/** The sails are there. */
function arrive(S, t, W) {
  const l = t.ships.map(i => S.sea.ships.get(i)).filter(Boolean);
  if (t.kind === 'trade') { if (luck(t.id, 'pirates') < danger(S, t.to, l)) { const p = 10 + 1.6 * PORTS[t.to] + 30 * luck(t.id, 'how many') + 0.12 * Math.max(...near(S).map(k => S.sea.states[k].navy)), x = T.tided(S) ? T.underway(S, t, { who: 'pirates', power: p, key: t.id, mild: 0.25, sky: weather(S) }) : clash(S, t, p, t.id, 0.25); tell(S, { ...x, pirates: 1, to: t.to }); note(S, x.won ? 'piratesbeat' : 'pirates', t.to, x.gone.length); if (!t.ships.length) return wrecked(S, t); if (!x.won) { for (const g of Object.keys(t.load)) t.load[g] = Math.floor(t.load[g] * 0.4); t.purse = Math.floor((t.purse ?? 0) * 0.5); } }
    t.coins = cargoWorth(S, t.to, t.load, t.crave ?? []) + (t.purse ?? 0); if (t.want && t.purse) { const p = buyThere(t.to, t.want), hold = fleet(S, t.ships.map(i => S.sea.ships.get(i)).filter(Boolean)).hold, n = Math.min(hold, Math.floor((t.purse + t.coins - t.purse) / p)); if (n > 0) { t.brings = { [t.want]: n }; t.coins = Math.max(0, Math.round(t.coins - n * p)); } } t.load = {}; note(S, 'inport', t.to, t.coins); if (t.pay !== undefined && T.delayed(S, t.id)) { if (!t.spare) t.coins = Math.floor(t.coins * 0.85); note(S, t.spare ? 'calmspare' : 'calm', t.to); return turn(S, t, t.spare ? 1.1 : 1.35); } return turn(S, t); }
  const k = t.to, x = S.sea.states[k]; if (t.kind === 'home') return; if (t.kind === 'peek') return B.look(S, t) ? turn(S, t) : void S.sea.trips.splice(S.sea.trips.indexOf(t), 1);
  // a landing: whoever is at war has to get past their ships first
  if (hostile(S, k) && x.navy > 4) { const p = x.navy * (0.75 + 0.5 * luck(t.id, 'out')) * (moored(S, k).some(q => SHIPS[q.kind].cls === 'war') ? 0.6 : 1), r = T.tided(S) ? T.underway(S, t, { who: k, power: p, key: t.id, caught: B.surprise(S, k), sky: weather(S) }) : clash(S, t, p * B.surprise(S, k), t.id); tell(S, { ...r, state: k }); if (r.won) { x.navy = Math.round(x.navy * 0.45); feel(S, k, -4); note(S, 'seawon', k, r.gone.length); } else { x.navy = Math.round(x.navy * 0.85); note(S, 'sealost', k, r.gone.length); if (!t.ships.length) return wrecked(S, t); return turn(S, t); } }
  S.sea.trips.splice(S.sea.trips.indexOf(t), 1); const c = S.sea.camps[k] ??= { food: 0, h: 0 }; c.food += t.food ?? 0; landAt(S, t, k); note(S, 'ashore', k, t.men.length);
}
/** Two houses are one family now. The war is over, and a guard of honour stays with him. */
export function kinship(S, k, q) { const x = S.sea.states[k]; x.pact = 'kin'; x.kin = { mine: q.mine, theirs: q.theirs, h: S.h, s: S.studied - Math.max(0, q.done - q.need) }; if (q.mine !== 'sultan') S.sea.wed[q.mine] = k; feel(S, k, 45); S.mood = clamp(S.mood + 10, 5, 100); S.feast = Math.max(S.feast, now(S) + 24 * HOUR); for (let i = 0; i < 6 + 3 * Math.max(0, STATE.indexOf(k) < 0 ? Math.round(STATES[k].rich) - 1 : STATE.indexOf(k)); i++) { const p = settle(S, q.id + '-g' + i, ['sword', 'spear', 'archer'][i % 3], now(S)); p.from = k; p.xp = 3; } S.purse += Math.round(150 * STATES[k].rich); }
/** The envoy is back with an answer. */
function answered(S, k, q) {
  const x = S.sea.states[k], c = STATES[k], T = q.kind; S.sea.talks++; if (T === 'gift') { feel(S, k, (6 + 10 * Math.min(3, (q.c ?? 40) / (40 * c.rich))) * fx(S, 'present')); note(S, 'thanked', k); return; }
  const f = favour(S, k, T), yes = luck(q.id, 'yes') < f.p && !(T === 'marry' && (q.mine === 'king' ? wives(S).length >= FOUR : S.house.kinwed[q.mine])); if (!yes) { feel(S, k, T === 'vassal' ? -14 : -3); S.purse += Math.round((q.c ?? 0) * 0.5); note(S, 'refused', k, T); return; }
  if (T === 'truce') { x.truce = now(S) + 30 * 24 * HOUR; feel(S, k, 5); } else if (T === 'trade') { x.pact = 'trade'; feel(S, k, 14); } else if (T === 'peace') { x.pact = 'peace'; feel(S, k, 18); } else if (T === 'ally') { x.pact = 'ally'; feel(S, k, 16); } else if (T === 'vassal') { x.pact = 'vassal'; feel(S, k, -10); }
  else if (T === 'marry') kinship(S, k, q); else if (T === 'union') return kneel(S, k, 'union'); S.sum = null; note(S, 'agreed', k, T);
}

// MARK: hour by hour and day by day
export function seaHour(S, W) { const q = S.sea.raid; if (q && S.h >= q.h) raided(S, W, q); }
/** Their ships before his shore. His own ships and half of his walls stand against them. */
function raided(S, W, q) { S.sea.raid = null; const x = S.sea.states[q.state]; if (!hostile(S, q.state)) return; if (T.tided(S)) return T.raid(S, W, q, weather(S)); const way = sailWay(q), X = stance(S, 'shore', way), l = moored(S).filter(q => SHIPS[q.kind].cls !== 'fish'), eyes = B.lookouts(S).length ? 1 : 0, d = (fleet(S, l).power + totals(S).def * 0.3) * (0.9 + 0.2 * luck(q.id, 'wind')) * (X?.k ?? 1) * (eyes ? 1.08 : 1), won = d >= q.power, k = d / Math.max(1, q.power), r = { sea: 1, home: 1, state: q.state, won, power: q.power, def: Math.round(d), h: S.h, id: q.id, dead: [], sore: 0, coins: 0, goods: {}, way, plan: X && { t: X.t, ok: X.ok }, eyes }; r.gone = sink(S, l, q.id, won ? 0.06 / k : 0.22 * (1 - k) + 0.05).map(s => ({ kind: s.kind, name: s.name }));
  if (won) { S.sea.won++; x.navy = Math.round(x.navy * 0.72); r.coins = Math.round(8 + q.power * 0.12); S.mood = clamp(S.mood + 6, 5, 100); feel(S, q.state, -2); leave(S, q.id, { kind: 'shore', from: q.state, power: q.power, way }); } else { S.sea.lost++; r.coins = -Math.floor(Math.max(0, coins(S, W)) * clamp(0.35 * (1 - k), 0.05, 0.3) * (knows(S, 'vault') ? 0.5 : 1)); for (const g of ['fish', 'smoked', 'cloth', 'planks', 'silk', 'spice']) { const n = Math.floor(stock(S, g) * 0.25 * (1 - k)); if (n > 0) { S.goods[g] -= n; r.goods[g] = n; } } for (const t of S.things.values()) if (['pier', 'shipyard'].includes(t.kind) && !t.site && !t.hurt && luck(q.id, t.id) < 0.5) t.hurt = 0.4; S.mood = clamp(S.mood - 6, 5, 100); } S.purse += r.coins; fought(S, X, won); S.sum = null; tell(S, r); note(S, won ? 'shoreheld' : 'shorelost', q.state, r.coins); }
export function seaDawn(S, W, n) {
  T.grow(S); if (!awake(S)) return; const E = S.sea, key = (...k) => luck(S.founded, n, 'sea', ...k);
  for (const k of statesOf(S)) { const x = E.states[k], c = STATES[k]; if (x.fallen) continue; x.navy = Math.min(T.mostNavy(S, k), x.navy + c.navy * 0.012 * (1 + 0.25 * T.tier(S, k))); x.mood += (c.mood + (x.pact === 'kin' ? 70 : x.pact === 'ally' ? 55 : x.pact === 'peace' ? 30 : x.pact === 'trade' ? 25 : 0) - x.mood) * 0.015; const pay = { trade: 2, ally: 2, kin: 3, vassal: 6 }[x.pact] ?? 0; if (pay) S.purse += pay * c.rich; }
  // a letter lies on the table now and then
  for (const [id, a] of E.letters) if (!a.done && n - a.day >= 4) { a.done = 'late'; if (a.k === 'tribute') feel(S, a.state, -4); } if (E.letters.size > 24) for (const [id, a] of E.letters) if (a.done && a.day < n - 12) E.letters.delete(id);
  if (![...E.letters.values()].some(a => !a.done) && key('letter') < 0.16) { const l = near(S).filter(k => !E.states[k].fallen && !E.states[k].talk), k = l[Math.floor(key('who') * l.length)]; if (k) { const x = E.states[k], kinds = x.pact === 'war' && !truced(S, k) ? x.mood < -20 ? ['tribute'] : ['tribute', 'offer'] : ['present', 'help']; const kind = kinds[Math.floor(key('what') * kinds.length)], r = rank(S); E.letters.set('l' + n, { id: 'l' + n, state: k, k: kind, day: n, c: plain((kind === 'tribute' ? 12 : kind === 'help' ? 15 : 10) * 1.35 ** r * STATES[k].rich) }); note(S, 'letter', k); } }
  if (!E.raid && n - (E.lastRaid ?? -9) >= 6) { const l = near(S).filter(k => hostile(S, k)); if (l.length && key('raid') < 0.10 + 0.02 * Math.min(5, l.length)) { const k = l[Math.floor(key('raider') * l.length)], x = E.states[k], early = (knows(S, 'spies') ? 3 : 2) + fx(S, 'watch', 0) + (B.lookouts(S).length ? 1 : 0) + (T.tided(S) && T.haven(S) >= 2 ? 1 : 0), own = threat(rank(S), S.wins + S.losses) * 0.45 + 12 + guardAtSea(S) * 0.45; E.raid = { id: 'w' + n, state: k, h: (n + early) * 24 + 6 + Math.floor(key('hour') * 5) + SW.warning(S), power: Math.round(Math.min(x.navy * 0.8, own * (0.6 + 0.7 * key('power')))) }; E.lastRaid = n + early; x.raids++; note(S, 'sails', k, E.raid.power); } }
}

// MARK: what he orders
const ships = (S, ids) => (ids ?? []).map(i => S.sea.ships.get(i)).filter(q => q && !q.site && !q.trip);
export const SEA = {
  ship(S, e) { if (S.sea.ships.has(e.id) || !SHIPS[e.kind]) return; spend(S, e); S.sea.ships.set(e.id, { id: e.id, kind: e.kind, lv: 1, name: e.name ?? '', at: e.at, paid: e.c ?? 0, hurt: 0, trip: null, isle: null, site: { need: Math.max(1, e.m ?? 1), done: 0 } }); note(S, 'keel', e.kind); },
  refit(S, e) { const q = S.sea.ships.get(e.id); if (!q || q.site || q.trip || q.isle) return; if (e.up && q.lv >= 3) return; spend(S, e); q.paid += e.c ?? 0; q.site = { need: Math.max(1, e.m ?? 1), done: 0, ...(e.up ? { up: 1 } : { mend: 1 }) }; },
  shipname(S, e) { const q = S.sea.ships.get(e.id); if (q) q.name = String(e.name ?? '').slice(0, 28); },
  scrap(S, e) { const q = S.sea.ships.get(e.id); if (!q || q.trip || q.isle) return; const back = Math.round(q.paid * (e.at - q.at < HOUR ? 1 : 0.4)); S.purse += back; S.spent -= back; S.sea.ships.delete(e.id); },
  chart(S, e, W) { const x = S.sea.states[e.state]; if (!x || x.open !== null || nextRoute(S) !== e.state || locked(S, W, e.state)) return; x.on = true; note(S, 'chart', e.state); },
  /** Sails up: to trade, to land, to bring bread, or back home. */
  sail(S, e) {
    const isle = e.kind === 'home' ? e.to : null, l = ships(S, e.ships).filter(q => (q.isle ?? null) === isle); if (!l.length || S.sea.trips.some(t => t.id === e.id) || (e.kind !== 'home' && T.shut(S, l))) return; if (e.kind === 'trade' ? !PORTS[e.to] : !S.sea.states[e.to] || S.sea.states[e.to].open === null) return;
    const room = fleet(S, l), men = (e.men ?? []).map(i => S.people.get(i)).filter(p => p && TROOPS[p.trade] && !p.trip && (p.isle ?? null) === isle).slice(0, room.men), t = { id: e.id, kind: e.kind, to: e.to, ships: l.map(q => q.id), men: men.map(p => p.id), at: e.at, done: 0, load: {}, ...(e.form ? { form: e.form } : {}) }; spend(S, { c: e.c, g: e.g }); if (e.kind === 'trade') { S.spent -= e.c ?? 0; t.load = { ...(e.load ?? {}) }; for (const [g, n] of Object.entries(t.load)) { t.load[g] = Math.min(n, stock(S, g)); S.goods[g] = stock(S, g) - t.load[g]; } t.want = e.want ?? null; t.purse = e.c ?? 0; if (isWide(S)) t.crave = cravings(S, e.to); }
    else if (e.kind !== 'home') { t.food = 0; for (const [g, n] of Object.entries(e.food ?? {})) { const k = Math.min(n, stock(S, g)); S.goods[g] = stock(S, g) - k; t.food += k * GOODS[g][2]; } } t.way = t.need = sailing(S, e.to, l); if (e.kind === 'home') t.back = true; for (const q of l) { q.trip = e.id; q.isle = null; } for (const p of men) { p.trip = e.id; p.isle = null; } S.sea.trips.push(t); S.sum = null; note(S, 'sail', e.kind, e.to, l.length); },
  /** A scout boat slips into a foreign harbour and counts. */
  peek(S, e) { const q = ships(S, [e.ship]).find(q => SHIPS[q.kind].cls === 'scout' && !q.isle); if (!q || B.lackPeek(S, e.state) || S.sea.trips.some(t => t.id === e.id)) return; const n = B.slipIn(S, e.state, q); q.trip = e.id; S.sea.trips.push({ id: e.id, kind: 'peek', to: e.state, ships: [q.id], men: [], at: e.at, done: 0, load: {}, way: n, need: n }); S.sum = null; note(S, 'peek', e.state); },
  /** An envoy with a letter, a gift, or a name for a wedding. */
  talk(S, e) { const x = S.sea.states[e.state]; if (!x || x.talk || x.fallen || !TALKS[e.kind]) return; if (e.kind === 'marry' && (!STATES[e.state].match.some(m => m.id === e.theirs) || S.sea.wed[e.mine] || S.house.kinwed[e.mine] || (e.mine === 'king' && wives(S).length >= FOUR))) return; spend(S, e); x.talk = { id: e.id, kind: e.kind, c: e.c ?? 0, mine: e.mine, theirs: e.theirs, need: Math.max(1, e.m ?? 60), done: 0, at: e.at }; note(S, 'talk', e.state, e.kind); },
  /** His word, taken back. */
  breaks(S, e) { if (S.sea.states[e.state] && !S.sea.states[e.state].fallen) betray(S, e.state); },
  reply(S, e) { const a = S.sea.letters.get(e.id); if (!a || a.done) return; a.done = e.how; const x = S.sea.states[a.state], yes = e.how === 'yes'; if (a.k === 'tribute') { if (yes) { spend(S, { c: a.c }); S.spent -= a.c; x.truce = Math.max(x.truce, now(S) + 12 * 24 * HOUR); feel(S, a.state, 4); } else { feel(S, a.state, -6); S.mood = clamp(S.mood + 2, 5, 100); } } else if (a.k === 'offer') { if (yes) { x.truce = Math.max(x.truce, now(S) + 20 * 24 * HOUR); feel(S, a.state, 10); } else feel(S, a.state, -5); } else if (a.k === 'present') { S.purse += a.c; feel(S, a.state, 3); } else if (yes) { spend(S, { c: a.c }); S.spent -= a.c; feel(S, a.state, 16); } else feel(S, a.state, -9); },
  /** The army that lies before a place digs in instead of running at it. */
  siege(S, e) { const q = S.trips.find(x => x.id === e.trip && x.there !== undefined && !x.back); if (!q || q.siege || !camp(S, q.region)) return; const n = STORES[Math.min(7, S.regions.get(q.region).lv)] * (0.9 + 0.2 * luck(q.id, 'stores')); q.siege = { h: 0, food: n, food0: n, walls: 100, engines: 0, works: {}, relief: 0, ...(e.v === 2 ? { v: 2, bows: 1, burnt: 0, env: 0, next: 8 } : {}) }; wordKept(S, q.region); note(S, 'siege', q.region); },
  works(S, e) { const q = S.trips.find(x => x.id === e.trip && x.siege && !x.back), w = WORKS[e.kind]; if (!q || !w || q.siege.works[e.kind] || (w.v === 2 && !isNew(q.siege))) return; if (w.many && q.siege.engines >= w.many) return; spend(S, e); q.siege.works[e.kind] = { need: w.h * 60, done: 0 }; },
  /** The gate is open: the hand of a king, or of a robber. Said once, within two days, and heard on every island. */
  treat(S, e) { const L = S.regions.get(e.region), r = REGIONS[e.region]; if (!canTreat(S, e.region)) return; L.treat = e.how; if (e.how === 'spare') { spend(S, e); S.spent -= e.c ?? 0; L.loyal = Math.max(L.loyal, 80); S.mood = clamp(S.mood + 4, 5, 100); for (const k of statesOf(S)) if (!S.sea.states[k].fallen) feel(S, k, k === r.isle ? 12 : 6); } else { S.purse += spoils(S, e.region); L.loyal = Math.min(L.loyal, 16); L.folk = Math.max(3, Math.round(L.folk * 0.7)); S.mood = clamp(S.mood - 6, 5, 100); for (const k of statesOf(S)) if (!S.sea.states[k].fallen) feel(S, k, k === r.isle ? -20 : -10); } note(S, e.how === 'spare' ? 'spared' : 'sacked', e.region); },
  /** Come out with your swords and your flag, and nobody is harmed. Whoever is hungry says yes. */
  terms(S, e) { const q = S.trips.find(x => x.id === e.trip && x.siege && !x.back); if (!q || q.siege.asked > q.siege.h) return; q.siege.asked = q.siege.h + 12; if (luck(q.id, Math.floor(q.siege.h), 'terms') < termsFor(S, q)) take(S, q, S.regions.get(q.region), { yielded: 1, terms: 1 }); else note(S, 'noterms', q.region); },
};
/** May he still say what happens to a place over the sea that has just fallen, what it costs to be kind, and what lies in its chests. */
export const canTreat = (S, id) => { const L = S.regions.get(id); return !!L && L.own === 1 && !L.treat && !!REGIONS[id].isle && S.h - (S.taken.get(id) ?? -1e9) <= 48; };
export const mercy = (S, id) => plain(18 * 1.35 ** S.regions.get(id).lv), spoils = (S, id) => plain(45 * 1.35 ** S.regions.get(id).lv);
/** Would they open the gate for a good word? */
export const termsFor = (S, q) => { const s = q.siege, a = strength(S, menOf(S, q), q.region), f = camp(S, q.region); return clamp(0.95 * (1 - s.food / s.food0) ** 1.5 + 0.25 * (1 - s.walls / 100) + clamp((a / Math.max(1, f?.power ?? 1) - 1) * 0.2, -0.15, 0.2) - (REGIONS[q.region].capital ? 0.12 : 0) + (s.plans?.friend === true ? 0.2 : 0), 0.01, 0.95); };

// MARK: the adviser
/** What Tariq thinks before an order goes out: [[how serious 1..3, what, …numbers]…]. An empty list means: go on. */
export function counsel(S, W, k, o = {}) {
  const l = [], T = totals(S), th = Math.max(S.raid?.power ?? 0, threat(rank(S), S.wins + S.losses)), bare = men => { const left = (T.def - sum(men, p => kit(p).p[0] * worth(S, p))); if (left < th * 0.7 && th > 8) l.push([S.raid ? 3 : 2, S.raid ? 'raidnow' : 'bare', Math.max(0, Math.round(left)), Math.round(th)]); }, odds = (c, a, p) => { if (c < 0.15) l.push([3, 'hopeless', Math.round(a), Math.round(p)]); else if (c < 0.6) l.push([2, 'odds', Math.round(c * 100)]); };
  if (k === 'march') { const f = camp(S, o.region); if (f) { const a = strength(S, o.men, o.region); if (REGIONS[o.region].v.lv >= 4) l.push([1, 'siegefirst']); odds(chance(a, f.power), a, f.power); } if (!REGIONS[o.region].isle) bare(o.men); }
  if (k === 'charge' || k === 'storm') { const x = storm(S, o.trip), n = o.trip.men.length; odds(x.c, x.a, x.p); if (x.wall > 0.45) l.push([3, 'walls', Math.round(x.wall * 100)]); if (x.loss > 0.3) l.push([x.loss > 0.55 ? 3 : 2, 'loss', Math.round(x.loss * n), n]); if (o.trip.siege) { const h = starveIn(S, o.trip); if (h < 60) l.push([2, 'wait', Math.ceil(h)]); } }
  if (k === 'siege') { const a = strength(S, menOf(S, o.trip), o.trip.region), f = camp(S, o.trip.region); if (a < f.power * 0.7) l.push([3, 'few', Math.round(a), f.power]); if (!knows(S, 'healing')) l.push([1, 'sick']); if (!blocked(S, o.trip.region)) l.push([2, 'port']); if (o.trip.isle) { const h = lasts(S, o.trip.isle), n = STORES[Math.min(7, S.regions.get(o.trip.region).lv)]; if (h < n) l.push([h < n * 0.4 ? 3 : 2, 'supply', Math.round(h), n]); } }
  if (k === 'land') { const x = S.sea.states[o.to], f = fleet(S, o.ships, o.men); if (hostile(S, o.to)) { const n = x.navy * B.surprise(S, o.to); if (f.power < n * 0.75) l.push([3, 'navy', f.power, Math.round(n)]); else if (f.power < n * 1.15) l.push([2, 'navyeven', f.power, Math.round(n)]); if (!B.report(S, o.to) && B.lookouts(S).length) l.push([1, 'lookfirst']); } else if (o.men.length) l.push([2, 'guests']); if (o.men.length) { const h = o.food / (o.men.length * ration(S)); if (h < 40) l.push([h < 12 ? 3 : 2, 'supply', Math.round(h), 60]); const weak = Math.min(...Object.keys(ISLES[o.to]).map(id => camp(S, id)?.power ?? 1e9)); if (strength(S, o.men, null) < weak * 0.7) l.push([2, 'few', Math.round(strength(S, o.men, null)), weak]); bare(o.men); } if (['storm', 'fog'].includes(o.sky)) l.push([1, 'weather']); if (S.sea.raid) l.push([2, 'shorebare', S.sea.raid.power]); }
  if (k === 'trade') { const d = danger(S, o.to, o.ships), v = cargoWorth(S, o.to, o.load) + (o.c ?? 0); if (d > 0.16 && v > 15) l.push([d > 0.28 ? 3 : 2, 'pirates', Math.round(d * 100)]); if (v < 4) l.push([1, 'empty']); if (S.sea.raid && o.ships.some(q => SHIPS[q.kind].cls === 'war')) l.push([2, 'shorebare', S.sea.raid.power]); }
  if (k === 'breaks') { l.push([3, 'oath']); const n = near(S).filter(s => s !== o.state && hostile(S, s)).length; if (n) l.push([2, 'manywars', n + 1]); }
  if (k === 'talk') { const f = favour(S, o.state, o.kind); if (f.p < 0.3 && o.kind !== 'gift') l.push([f.p < 0.12 ? 3 : 2, 'cold', Math.round(f.p * 100)]); if (o.kind === 'marry' && o.mine === 'king') l.push([1, 'once']); if (o.kind === 'vassal' && f.p < 0.5) l.push([2, 'insult']); }
  if (k === 'treat' && o.how === 'sack') { l.push([3, 'sack']); const n = statesOf(S).filter(x => !S.sea.states[x].fallen).length; if (n) l.push([2, 'hear', n]); }
  if (k === 'law') { const m = Math.round(S.mood); if (o.of === 'bread' && o.to < 0) l.push([m < 55 ? 3 : 2, 'thin', m]); if (o.of === 'bread' && o.to > 0 && foodIn(S) < S.people.size * 3) l.push([3, 'waste', Math.max(0, Math.round(foodIn(S) / Math.max(1, S.people.size)))]); if (o.of === 'tax' && o.to > 0) l.push([m < 55 ? 3 : 2, 'squeeze', m]); if (o.of === 'watch' && o.to < 0 && (S.raid || S.sea.raid)) l.push([3, 'asleep', (S.raid ?? S.sea.raid).power]); if (o.of === 'watch' && o.to > 0 && !S.raid && !S.sea.raid) l.push([1, 'tired']); }
  if (k === 'lift') { const s = o.trip.siege; if (s && s.food < s.food0 * 0.5) l.push([2, 'wait', Math.ceil(starveIn(S, o.trip))]); }
  if (k === 'spend') { const c = coins(S, W); if (o.c > c * 0.7 && (S.raid || S.sea.raid)) l.push([1, 'purse', Math.round(c - o.c)]); }
  return l.sort((a, b) => b[0] - a[0]);
}

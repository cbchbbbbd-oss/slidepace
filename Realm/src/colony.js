// A quarter of an hour of study at a time, both at sea and ashore.
import { GOODS, FOOD, TROOPS } from './catalog.js'; import { SHIPS, PORTS } from './seas.js';
import { clamp, luck, sum, stock, foodIn, coins, spend, note, knows, strength, recount, settle } from './rules.js'; import { fleet, hostile } from './sea.js'; import { tided, haven, skins } from './tide.js';
import { COLONYWORDS as W } from './colonywords.js';

const STEP = 0.25;
// way is one way, wind the mean time between attacks, both in hours of study.
const spot = (id, at, coast, way, gives, folk, wind, near, isle = null) => ({ id, n: W['c' + id], d: W['c' + id + 'D'], at, coast, way, gives, folk, wind, near, isle });
export const SPOTS = Object.fromEntries([
  spot('Reef', [-726, 620], 'home', 3, ['pearls'], 24, 72, ['Tunis']),
  spot('Flats', [-1670, 32], 'home', 4, ['salt'], 28, 64, ['Fas', 'Qurtuba']),
  spot('Grove', [1739, 1217], 'home', 5, ['fruit', 'spice'], 36, 60, ['Damas']),
  spot('Gull', [-1565, 1049], 'islet', 7, ['pearls', 'salt'], 20, 54, ['Venezia']),
  spot('Red', [243, 1012], 'islet', 9, ['iron'], 24, 48, ['Basra']),
  spot('Lamp', [1079, -1809], 'beach', 10, ['spice'], 40, 44, ['Damas', 'Venezia'], 'samar'),
  spot('Hush', [-1519, -1646], 'beach', 16, ['marble', 'iron'], 32, 40, ['Basra'], 'bells'),
  spot('Ember', [1660, -642], 'beach', 24, ['gold'], 28, 36, ['Zanzibar'], 'ash'),
].map(p => [p.id, p]));

const works = { well: [7, 'stone', 6], field: [8, 'wood', 8], wall: [15, 'stone', 18], quay: [12, 'planks', 10], market: [14, 'cloth', 5] };
const here = (S, e) => S.sea.colonies?.get(e.colony), shore = c => SPOTS[c.spot], count = n => Number.isSafeInteger(n) && n >= 0;
const ashore = c => !c ? ['cGone'] : !c.folk ? ['cWay'] : null;
export const homes = c => Math.floor(shore(c).folk * c.lv / 4);
export const settlePrice = () => ({ coins: 58, goods: { planks: 10, cloth: 3 } });
export function workPrice(S, c, kind) {
  if (typeof kind !== 'string' || !Object.hasOwn(works, kind) || !c || c.works[kind] >= 3) return null;
  const [v, g, n] = works[kind], lv = c.works[kind] + 1;
  return { coins: v * lv, goods: { [g]: n * lv }, minutes: (v < 10 ? 60 : 120) * lv * (knows(S, 'masters') ? 0.75 : 1) };
}
const money = (S, w) => w ? coins(S, w) : S.purse;
function lackPrice(S, e, p, w) {
  // A second order may reach him after the price or the level has changed.
  if ((e.c !== undefined && e.c !== p.coins) || (e.m !== undefined && e.m !== p.minutes)) return ['cPrice'];
  if (e.g !== undefined && (!e.g || Object.keys(e.g).length !== Object.keys(p.goods).length || Object.entries(p.goods).some(([g, n]) => e.g[g] !== n))) return ['cPrice'];
  if (money(S, w) < p.coins) return ['cCoins', p.coins];
  for (const [g, n] of Object.entries(p.goods)) if (stock(S, g) < n) return ['cGoods', g, n];
  return null;
}
export function lackBuild(S, e, w) {
  const c = here(S, e), p = workPrice(S, c, e.kind);
  return ashore(c) ?? (c.site ? ['cSite'] : !p ? ['cWork'] : lackPrice(S, e, p, w));
}

// A number means so many rations. He can also pack particular foods, as on a landing.
// Fresh water is drawn on the shore. It takes up room in the hold.
export function pack(S, food) {
  const load = {}; let n = 0;
  if (Number.isFinite(food) && food >= 0) {
    for (const g of FOOD) { const k = Math.min(stock(S, g), (food - n) / GOODS[g][2]); if (k > 0) { load[g] = k; n += k * GOODS[g][2]; } }
    if (n + 1e-9 < food) return null;
  } else {
    if (!food || typeof food !== 'object' || Array.isArray(food)) return null;
    for (const [g, k] of Object.entries(food)) { if (!FOOD.includes(g) || !Number.isFinite(k) || k < 0 || k > stock(S, g)) return null; load[g] = k; n += k * GOODS[g][2]; }
  }
  return { load, food: n };
}
const ready = q => q && SHIPS[q.kind] && !q.site && !q.trip && !q.isle;
const list = a => Array.isArray(a) && new Set(a).size === a.length;
const free = p => p && !p.isle && !p.trip;
export const villagers = S => [...S.people.values()].filter(p => free(p) && !p.work && !TROOPS[p.trade] && !['builder', 'scout', 'player'].includes(p.trade));
export const way = (c, f) => Math.ceil(shore(c).way / f.speed / STEP) * STEP;
function lackPassage(S, e, c) {
  const { ships, men = [], folk = 0, water = 0 } = e;
  if (!list(ships) || !ships.length || !ships.every(id => ready(S.sea.ships.get(id)))) return ['cShip'];
  if (!list(men) || !men.every(id => { const p = S.people.get(id); return free(p) && TROOPS[p.trade] && (p.sore ?? 0) <= S.h; })) return ['cMen'];
  if (!count(folk) || (!c && !folk) || folk > villagers(S).length) return ['cFolk'];
  const beds = c ? homes(c) : Math.floor(SPOTS[e.spot].folk / 4);
  if (folk + (c?.folk ?? 0) > beds) return ['cRoom', beds];
  if (Number.isFinite(water) && water > skins(S) + 1e-6) return ['cSkins', Math.floor(skins(S))];
  const a = pack(S, e.food ?? 0), f = fleet(S, ships.map(id => S.sea.ships.get(id)));
  if (!a || !Number.isFinite(water) || water < 0 || !(folk || men.length || water || a.food)) return ['cLoad'];
  return folk + men.length > f.men || (men.some(id => TROOPS[S.people.get(id).trade].ride) && !f.ride) || water + sum(Object.values(a.load)) > f.hold + 1e-9 ? ['cDeck'] : null;
}
export function lackSettle(S, e, w) {
  if (!tided(S) || !haven(S)) return ['cHaven'];
  const p = typeof e.spot === 'string' && Object.hasOwn(SPOTS, e.spot) && SPOTS[e.spot];
  if (!p || [...S.sea.colonies?.values() ?? []].some(c => c.spot === e.spot)) return ['cSpot'];
  if (p.isle && S.sea.states[p.isle].open === null) return ['cChart'];
  return lackPassage(S, e, null) ?? lackPrice(S, e, settlePrice(), w);
}
export function lackSend(S, e) { const c = here(S, e); return ashore(c) ?? (c.send ? ['cWay'] : lackPassage(S, e, c)); }
const guards = (S, c) => c.men.map(id => S.people.get(id)).filter(p => p && p.trip === c.id);
export function lackCall(S, e) {
  const c = here(S, e); if (ashore(c)) return ashore(c);
  const a = e.men ?? c.men;
  return list(a) && a.length && a.every(id => c.men.includes(id) && S.people.get(id)?.trip === c.id) ? null : ['cMen'];
}
export const lackName = (S, e) => !here(S, e) ? ['cGone'] : typeof e.name !== 'string' || !e.name.trim() ? ['cName'] : null;
export const lackLeave = (S, e) => here(S, e) ? null : ['cGone'];

// MARK: life ashore
const ration = c => 0.05 * c.folk + 0.06 * c.men.length;
const harvest = (c, k) => Math.min(c.folk * 0.25, c.works[k] * 0.8);
export const shortfall = (c, k) => Math.max(0, ration(c) - harvest(c, k));
function produce(c) {
  const hands = c.folk - (harvest(c, 'well') + harvest(c, 'field')) / 0.5;
  // At most 1.8 coins of goods per study hour, before the crew take their share.
  const v = Math.min(1.8, hands * (0.6 + c.works.market * 0.08)) * (0.5 + c.mood / 200);
  const l = shore(c).gives;
  return Object.fromEntries(l.map(g => [g, v / l.length / GOODS[g][1]]));
}
function live(S, c) {
  const need = ration(c) * STEP;
  c.food += harvest(c, 'field') * STEP; c.water += harvest(c, 'well') * STEP;
  const short = Math.min(c.food, c.water) + 1e-9 < need;
  c.food = Math.max(0, c.food - need); c.water = Math.max(0, c.water - need);
  if (short && !c.hungry) note(S, 'cHungry', c.id);
  c.hungry = short; c.mood = clamp(c.mood + (short ? -4 : 2) * STEP, 0, 100);
  if (short) {
    if (c.mood < 40 && c.folk > 1 && c.h % 6 === 0) { c.folk--; if (c.people.length > c.folk) c.people.pop(); note(S, 'cLeft', c.id); }
    return;
  }
  const coming = c.send && c.send.done < c.send.way ? c.send.people.length : 0;
  if (c.h % 8 === 0 && c.mood >= 70 && c.folk + coming < homes(c) && Math.min(c.food, c.water) >= need * 4) { c.folk++; note(S, 'cGrew', c.id); }
  for (const [g, n] of Object.entries(produce(c))) c.goods[g] = (c.goods[g] ?? 0) + n * STEP;
}
function build(S, c) {
  const a = c.site; if (!a) return;
  a.done += 15; if (a.done < a.need) return;
  c.site = null; c.works[a.kind]++;
  c.lv = 1 + Math.min(3, Math.floor(sum(Object.values(c.works)) / 3));
  note(S, 'cBuilt', c.id, a.kind, c.works[a.kind]);
}

// MARK: the line
/** Round trip wages in coins, one coin per four hours at sea in foreign service. */
export const seaWages = hours => hours / 4;
/** Factor on the usual sailing time. Two quays on one way do not shorten it twice. */
export function shortcut(S, to) {
  if (PORTS[to]) for (const c of S.sea.colonies?.values() ?? []) if (c.line && !c.line.end && c.works.quay >= 2 && shore(c).near.includes(to) && S.sea.ships.get(c.line.ship)?.trip === c.id) return 0.8;
  return 1;
}
export function lackLine(S, e) {
  const c = here(S, e); if (ashore(c)) return ashore(c);
  if (e.ship === null) return null;
  if (c.line) return ['cLine'];
  if (!haven(S)) return ['cHaven'];
  if (!ready(S.sea.ships.get(e.ship))) return ['cShip'];
  return (e.out != null && !FOOD.includes(e.out)) || (e.want != null && !shore(c).gives.includes(e.want)) ? ['cLoad'] : null;
}
// Carry enough to see them through the next visit. Divide a small hold between the two needs.
function supplies(S, c, t, hold, out) {
  const food = Math.max(0, shortfall(c, 'field') * (3 * t + 2) - c.food), water = Math.max(0, shortfall(c, 'well') * (3 * t + 2) - c.water);
  const a = pack(S, out ? { [out]: Math.min(stock(S, out), food / GOODS[out][2]) } : Math.min(food, foodIn(S)));
  const k = Math.min(1, hold / Math.max(1, water + sum(Object.values(a.load))));
  for (const g of Object.keys(a.load)) a.load[g] *= k;
  return { load: a.load, food: a.food * k, water: water * k };
}
function cargo(c, want, hold, h = 0) {
  const l = want ? [want] : shore(c).gives, rate = h ? produce(c) : null, brings = {};
  for (const g of l) { const n = Math.min(hold, (c.goods[g] ?? 0) + (rate ? h * rate[g] : 0)); if (n > 0) { brings[g] = n; hold -= n; } }
  return brings;
}
function crossing(S, c, q, out) {
  const f = fleet(S, [q]), t = way(c, f);
  return { way: t, hours: 2 * t, hold: f.hold, coins: seaWages(2 * t) / 2, ...supplies(S, c, t, f.hold, out) };
}
/** Next round at today's rate. out chooses the food, want the return cargo. Either may be left to the crew. */
export function line(S, c, l = c?.line) {
  if (!l) return null;
  const q = S.sea.ships.get(l.ship);
  if (!c || !q || (l.want && !shore(c).gives.includes(l.want)) || (l.out && !FOOD.includes(l.out))) return null;
  const a = crossing(S, c, q, l.out), lasts = (n, k) => shortfall(c, k) ? n / shortfall(c, k) : a.way;
  const h = Math.min(a.way, lasts(c.food, 'field'), lasts(c.water, 'well')), brings = cargo(c, l.want, a.hold, h);
  return { ...a, brings, worth: sum(Object.entries(brings), ([g, n]) => n * GOODS[g][1]) };
}
function unload(S, brings) {
  for (const [g, n] of Object.entries(brings)) { S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; }
}
function release(S, c, ships) { for (const id of ships) { const q = S.sea.ships.get(id); if (q?.trip === c.id) q.trip = null; } S.sum = null; }
function depart(S, c, w) {
  const l = c.line; if (!l) return;
  const q = S.sea.ships.get(l.ship); if (!q || q.trip !== c.id) { c.line = null; return; }
  if (l.done) return;
  const a = crossing(S, c, q, l.out); if (money(S, w) < a.coins) return;
  a.water = Math.min(a.water, skins(S)); S.sea.skins = Math.max(0, skins(S) - a.water);
  S.purse -= a.coins; spend(S, { g: a.load });
  Object.assign(l, { way: a.way, hold: a.hold, food: a.food, water: a.water });
}
function sail(S, c) {
  const l = c.line; if (!l?.way) return;
  l.done += STEP;
  if (l.done === l.way) {
    c.food += l.food; c.water += l.water; l.food = l.water = 0;
    l.brings = cargo(c, l.want, l.hold);
    for (const [g, n] of Object.entries(l.brings)) c.goods[g] -= n;
  }
  if (l.done === 2 * l.way) {
    unload(S, l.brings); l.done = l.way = 0; l.brings = {};
    if (l.end) { release(S, c, [l.ship]); c.line = null; }
  }
}

// MARK: the crossing
function send(S, c, e) {
  const { ships, folk = 0, men = [], water = 0 } = e, a = pack(S, e.food ?? 0), people = villagers(S).slice(0, folk), l = ships.map(id => S.sea.ships.get(id));
  spend(S, { g: a.load }); S.sea.skins = Math.max(0, skins(S) - water);
  for (const p of people) S.people.delete(p.id);
  for (const id of men) S.people.get(id).trip = c.id;
  for (const q of l) q.trip = c.id;
  c.send = { ships: ships.slice(), men: men.slice(), people, food: a.food, water, done: 0, way: way(c, fleet(S, l)) }; recount(S);
}
function cross(S, c) {
  const t = c.send; if (!t) return;
  t.done += STEP;
  if (t.done === t.way) {
    note(S, c.folk ? 'cSent' : 'cLanded', c.id);
    c.people.push(...t.people); c.folk += t.people.length; c.men.push(...t.men);
    c.food += t.food; c.water += t.water;
  }
  if (t.done === 2 * t.way) { release(S, c, t.ships); c.send = null; }
}
// The settlers keep boats for the way home, even when the last ship has gone.
function recall(S, c, men, all = false) {
  const t = { id: c.id, men, people: [], folk: 0, ships: [], way: shore(c).way, done: 0 };
  if (all) {
    const a = c.send, out = a && a.done < a.way;
    t.people = c.people.concat(out ? a.people : []); t.folk = c.folk + (out ? a.people.length : 0);
    if (out) t.men.push(...a.men);
    if (a) t.ships.push(...a.ships);
    if (c.line) { t.ships.push(c.line.ship); t.brings = c.line.brings; }
    S.sea.colonies.delete(c.id);
  } else c.men = c.men.filter(id => !men.includes(id));
  (S.sea.returning ??= []).push(t);
}
function home(S, t) {
  release(S, t, t.ships); unload(S, t.brings ?? {});
  for (const id of t.men) { const p = S.people.get(id); if (p?.trip === t.id) p.trip = null; }
  for (const p of t.people) if (!S.people.has(p.id)) S.people.set(p.id, p);
  for (let i = t.people.length; i < t.folk; i++) settle(S, t.id + '-born' + i, 'villager', S.founded);
  recount(S); note(S, 'cHome', t.id);
}

// MARK: strange sails
export function defence(S, c) {
  const wall = c.works.wall * 14, men = strength(S, guards(S, c)), mood = Math.round(c.mood / 10);
  return { wall, men, mood, def: wall + men + mood };
}
const next = c => c.h + Math.round(shore(c).wind * (0.8 + 0.4 * luck(c.id, c.h, 'wind')) / STEP) * STEP;
function watch(S, c) {
  if (c.h === c.next - 6) {
    const k = shore(c).isle, state = k && hostile(S, k) ? k : null;
    c.raid = { state, h: c.next, power: Math.round(12 + (state ? 12 : 0) + luck(c.id, c.next, 'sails') * 18) };
    note(S, 'cSails', c.id, state);
  }
  if (!c.raid || c.h < c.raid.h) return;
  const { power, state } = c.raid, { wall, men, mood, def } = defence(S, c);
  const why = [['cWall', wall, 'good'], ['cMen', men, 'good'], ['cMood', mood, 'good'], [state ? 'cState' : 'cPirates', power, 'bad']];
  const r = S.sea.lastColony = { ...c.raid, id: c.id, def, won: def >= power, why, goods: {}, folk: 0 };
  c.raid = null; c.next = next(c); c.lost = r.won ? 0 : c.lost + 1;
  if (!r.won) {
    for (const [g, n] of Object.entries(c.goods)) { r.goods[g] = n / 3; c.goods[g] -= r.goods[g]; }
    c.food *= 0.8; c.water *= 0.8;
    r.folk = Math.min(c.folk - 1, Math.ceil(c.folk / 6)); c.folk -= r.folk;
    c.people.length = Math.min(c.people.length, c.folk);
    if (c.lost === 2) { r.taken = true; recall(S, c, c.men, true); }
  }
  note(S, r.won ? 'cHeld' : r.taken ? 'cTaken' : 'cLost', c.id);
}
/** Pass the same wage book as voyage when the purse is an offset against study earnings. */
export function tend(S, h, w) {
  const E = S.sea; if ((!E.colonies?.size && !E.returning?.length) || !Number.isFinite(h) || h <= 0) return;
  const all = (E.colonyRest ?? 0) + h, n = Math.floor((all + 1e-9) / STEP);
  E.colonyRest = all - n * STEP < 1e-9 ? 0 : all - n * STEP;
  for (let i = 0; i < n; i++) {
    if (E.returning?.length) E.returning = E.returning.filter(t => { t.done += STEP; if (t.done < t.way) return true; home(S, t); return false; });
    for (const c of E.colonies.values()) {
      if (!c.folk) { cross(S, c); continue; }
      c.h += STEP; c.men = guards(S, c).map(p => p.id);
      depart(S, c, w); live(S, c); build(S, c); cross(S, c); sail(S, c); watch(S, c);
    }
    if (!E.colonies.size && !E.returning?.length) { E.colonyRest = 0; break; }
  }
}

// Each deed has its own id. After the first crossing, colony names the settlement.
export const COLONY = {
  settle(S, e, w) {
    if (!e.id || typeof e.id !== 'string' || S.sea.colonies?.has(e.id) || lackSettle(S, e, w)) return;
    const c = { id: e.id, spot: e.spot, name: '', h: 0, folk: 0, people: [], men: [], food: 0, water: 0, goods: {}, lv: 1, works: { well: 0, field: 0, wall: 0, quay: 0, market: 0 }, site: null, line: null, mood: 75, raid: null, lost: 0 };
    const p = settlePrice(); spend(S, { c: p.coins, g: p.goods });
    c.next = next(c); (S.sea.colonies ??= new Map()).set(e.id, c); send(S, c, e); note(S, 'cSailed', c.id);
  },
  cbuild(S, e, w) {
    if (lackBuild(S, e, w)) return;
    const c = here(S, e), p = workPrice(S, c, e.kind); spend(S, { c: p.coins, g: p.goods });
    c.site = { kind: e.kind, need: p.minutes, done: 0 };
  },
  csend(S, e) { if (!lackSend(S, e)) send(S, here(S, e), e); },
  ccall(S, e) { if (!lackCall(S, e)) { const c = here(S, e); recall(S, c, (e.men ?? c.men).slice()); } },
  cline(S, e) {
    if (lackLine(S, e)) return;
    const c = here(S, e);
    if (e.ship === null) {
      if (c.line?.done) c.line.end = true;
      else if (c.line) { release(S, c, [c.line.ship]); c.line = null; }
      return;
    }
    S.sea.ships.get(e.ship).trip = c.id; S.sum = null;
    c.line = { ship: e.ship, out: e.out ?? null, want: e.want ?? null, done: 0, brings: {} };
  },
  cname(S, e) { if (!lackName(S, e)) here(S, e).name = e.name.trim().slice(0, 24); },
  cleave(S, e) { if (!lackLeave(S, e)) { const c = here(S, e); recall(S, c, c.men, true); note(S, 'cLeave', c.id); } },
};

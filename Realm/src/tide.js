// The war at sea since there are harbours. Without a harbour no large ship leaves the beach, and whoever comes finds an open shore. Fleets keep an order that has been learned, a battle says what decided it, the states over the sea grow while he does, and nobody sails without wages, bread and water.
// All of it begins with one deed, `tide`: what had happened before stays as it was, on this device and on the other.
import { statesOf, fx } from './wide.js'; import { STATES2 } from './states2.js'; import { SHIPS, STATES, ISLES, PORTS } from './seas.js'; import { CITIES, FOOD, GOODS, TROOPS } from './catalog.js';
import { ACT, clamp, sum, luck, knows, totals, coins, note, spend, worth, stock, foodIn, swift, free as standing } from './rules.js';
import { SEA, of, fleet, moored, loseSome, tell, feel, sailing } from './sea.js'; import { kit, armOf, branchOf, stance, sailWay, leave, fought } from './army.js';
import { boon } from './tribes.js'; import { scholars } from './house.js'; import * as B from './boats.js'; import * as SW from './seaworks.js'; import { nearby } from './shores.js'; import { FORMS, foeForm, engage, judgeForm } from './seafight.js';

export const small = q => ['fish', 'scout'].includes(SHIPS[q.kind].cls);
/** Has the new sea begun here? */
export const tided = S => S.sea.since !== undefined;

// MARK: the harbour
/** How far his harbour has come: 0 is a bare beach. A building site counts as what stands there already. */
export function haven(S) { let n = S.sea.old ? 1 : 0; for (const t of S.things.values()) if (t.kind === 'harbour') n = Math.max(n, t.site ? t.whole ? 0 : t.level - 1 : t.level); return n; }
/** Places that a harbour adds, and what its towers do to somebody who comes too near. */
export const HAVEN = [{ berths: 0, towers: 0, wall: 1 }, { berths: 3, towers: 0, wall: 1 }, { berths: 7, towers: 2, wall: 1.15 }, { berths: 15, towers: 5, wall: 1.3 }];
export const havenOf = S => HAVEN[haven(S)];
/** May these ships put to sea? Small boats leave from any beach. */
export const shut = (S, l) => tided(S) && !haven(S) && l.some(q => !small(q));
/** The large ships that can row out when somebody comes. */
export const ready = S => tided(S) && !haven(S) ? [] : [...moored(S).filter(q => !small(q)), ...nearby(S)];

// MARK: the order they keep
const L = t => 'sea.' + t;
export const formKnown = (S, t) => t === 'line' || S.war.lore[L(t)]?.h !== undefined;
export const lackForm = (S, t) => formKnown(S, t) ? ['known'] : !knows(S, FORMS[t].s) ? ['skill', FORMS[t].s] : S.war.lesson === L(t) ? ['runs'] : null;
export const formTime = (S, t) => Math.round(FORMS[t].h * 60 * (1 - 0.15 * Math.min(2, scholars(S))));
export const formLore = (S, t) => S.war.lore[L(t)] ?? null;
/** Every second battle won in an order makes the crews surer of it, three times. */
export const practice = (S, t) => Math.min(3, Math.floor((S.war.used[L(t)] ?? 0) / 2));
export const homeForm = S => S.sea.form && formKnown(S, S.sea.form) ? S.sea.form : 'line';

// MARK: who is on board
/** Soldiers counted as archers and as boarders: each by what he is worth, landsmen little. */
function hands(S, men) { let bows = 0, blades = 0; for (const p of men) { if (!TROOPS[p.trade]) continue; const u = kit(p), v = u.p[1] * worth(S, p) * (branchOf(p) === 'sea' ? 0.8 : 0.22) * (u.sea ?? 1); if (armOf(p) === 1) bows += v / 0.66; else blades += v / 5.6; } return { archers: Math.round(bows * 100) / 100, marines: Math.round(blades * 100) / 100 }; }
/** Who runs aboard when the bell rings at home: marines first, then archers, as many as the decks hold. */
export function aboard(S, l) { const n = fleet(S, l).men, k = p => branchOf(p) === 'sea' ? 0 : armOf(p) === 1 ? 1 : 2; return standing(S).filter(p => k(p) < 2).sort((a, b) => k(a) - k(b) || (a.id < b.id ? -1 : 1)).slice(0, n); }
/** His side of a battle, as `engage` wants it. */
export function ours(S, l, men, form, key, { home = false } = {}) {
  const X = [], put = (k, v) => { if (v !== 1) X.push([k, v]); }; put('craft', knows(S, 'marines') ? 1.1 : 1); put('hunger', S.hungry > 2 ? 0.9 : 1);
  return { form, ships: l.map(q => ({ id: q.id, kind: q.kind, lv: q.lv, hurt: q.hurt })), ...hands(S, men), oil: Math.floor(stock(S, 'oil') / 3), soap: Math.floor(stock(S, 'soap') / 3), drill: practice(S, form), towers: home ? havenOf(S).towers : 0, shore: home, wind: key ? Math.round((luck(key, 'breeze') * 2 - 1) * 100) / 100 : 0, more: X };
}
const FLEETS = { ...Object.fromEntries(Object.entries(STATES2).map(([k, s]) => [k, s.fleet])), samar: ['galley', 'patrol', 'dhow'], bells: ['royal', 'galley', 'patrol', 'dhow'], ash: ['royal', 'fire', 'galley', 'patrol', 'dhow'], pirates: ['patrol', 'dhow'] };
/** Ships out of a number, the same on every device: large ones first, what is left over stands on their decks. `was`: so strong they set out; the same ships then, without those that lie in his traps. */
export function theirs(S, who, power, key, { form, caught = 1, was = 0 } = {}) {
  const lv = 1 + Math.floor(tier(S, who) / 2), size = k => of({ kind: k, lv, hurt: 0 }).power, l = []; let left = Math.max(was, power) * 0.8;
  while (l.length < 14 && left >= size('dhow')) { const fit = FLEETS[who].filter(k => size(k) <= left && (k !== 'dhow' || !l.length || left < size('patrol'))), k = fit[Math.floor(luck(key, l.length, 'hull') ** 1.5 * fit.length)]; if (!k) break; l.push({ id: 'f' + l.length, kind: k, lv, hurt: 0 }); left -= size(k); }
  if (!l.length) { l.push({ id: 'f0', kind: 'dhow', lv: 1, hurt: 0 }); left = 0; } let crew = Math.max(was, power) * 0.2 + Math.max(0, left); if (was > power) { let gone = was - power; for (let i = 0; i < l.length && l.length > 1;) { const n = size(l[i].kind); if (n <= gone) { gone -= n; l.splice(i, 1); } else i++; } crew = Math.max(crew * 0.4, crew - gone); }
  return { form: form ?? (who === 'pirates' ? ['line', 'feint'][Math.floor(luck(key, 'way') * 2)] : foeForm(who, key)), ships: l, archers: Math.round(crew * 0.4 / 0.66), marines: Math.round(crew * 0.6 / 5.6 * 10) / 10, oil: who === 'ash' ? 2 : 0, soap: 0, drill: who === 'pirates' ? 0 : Math.min(3, tier(S, who)), towers: 0, shore: false, wind: 0, more: caught !== 1 ? [['caught', caught]] : [] };
}

// MARK: a battle
const spent = { firefirst: ['oil', 3], soap: ['soap', 3] };
/** Two fleets meet. Sinks what sinks, buries the dead, keeps the first prize and sells the others, and gives a report that can say why. */
export function meet(S, { l, men, form, key, who, power, was = 0, home = false, caught = 1, mild = 1, sky }) {
  const own = ours(S, l, men, form, key, { home }), foe = theirs(S, who, power, key, { caught, was }), X = judgeForm(form, own, foe, sky), r = engage(own, foe, key, { sky }), gone = [];
  if (mild < 1) { r.sunk.mine = r.sunk.mine.filter(id => luck(key, id, 'let go') < mild || (r.hurt.mine[id] = 0.55 + 0.3 * luck(key, id, 'torn'), false)); r.fallen *= 0.6; }
  for (const id of r.sunk.mine) { const q = S.sea.ships.get(id); if (q) { gone.push({ kind: q.kind, name: q.name }); S.sea.ships.delete(id); } } for (const [id, v] of Object.entries(r.hurt.mine)) { const q = S.sea.ships.get(id); if (q) q.hurt = v; }
  const x = men.length ? loseSome(S, men, key + 'm', r.fallen) : { dead: [], sore: 0 }, prizes = [], sold = []; let gain = 0;
  r.prizes.forEach((kind, i) => { if (!prizes.length && S.sea.ships.size < 60 && haven(S)) { const id = key + '-p' + i; S.sea.ships.set(id, { id, kind, lv: 1, name: '', at: 0, paid: 0, hurt: 0.6, trip: null, isle: null, site: null, prize: who }); prizes.push(kind); } else { sold.push(kind); gain += Math.round(SHIPS[kind].c * 0.12); } });
  if (spent[form] && X.ok) { const [g, n] = spent[form]; S.goods[g] = Math.max(0, stock(S, g) - n); } if (r.won) { S.sea.won++; if (X.ok) S.war.used[L(form)] = (S.war.used[L(form)] ?? 0) + 1; } else S.sea.lost++; S.purse += gain; S.sum = null;
  return { v: 2, sea: 1, won: r.won, power: Math.round(r.b), def: Math.round(r.a), gone, dead: x.dead, sore: x.sore, h: S.h, id: key, form, foe: foe.form, who, phases: r.phases, why: r.why, judged: X.why, mine: own.ships.map(q => [q.kind, q.lv, r.sunk.mine.includes(q.id) ? 1 : 0]), theirs: foe.ships.map(q => [q.kind, q.lv, r.sunk.theirs.includes(q.id) ? 1 : prizesOf(r, foe, q) ? 2 : 0]), prizes, sold, gain, sky, boarders: men.length, archers: Math.round(own.archers) };
}
/** Which of their ships are the ones that were taken: the first of each kind that did not go down. */
function prizesOf(r, foe, q) { const n = r.prizes.filter(k => k === q.kind).length; if (!n) return false; const l = foe.ships.filter(x => x.kind === q.kind && !r.sunk.theirs.includes(x.id)); return l.indexOf(q) >= 0 && l.indexOf(q) < n; }
/** On the way: pirates, or their fleet before the island. Takes what is lost out of the trip. */
export function underway(S, t, { who, power, key, caught = 1, mild = 1, sky }) { const l = t.ships.map(i => S.sea.ships.get(i)).filter(Boolean), men = (t.men ?? []).map(i => S.people.get(i)).filter(Boolean), r = meet(S, { l, men, form: t.form && formKnown(S, t.form) ? t.form : 'line', key, who, power, caught, mild, sky }); t.ships = t.ships.filter(i => S.sea.ships.has(i)); t.men = (t.men ?? []).filter(i => S.people.has(i)); return r; }
/** They are before his shore. His ships row out if there is a harbour to row out of; whoever gets past them has to come up the beach. */
export function raid(S, W, q, sky) {
  const x = S.sea.states[q.state], kept = SW.gateMode(S) === 'shut' && !!SW.gate(S), l = kept ? [] : ready(S), lv = haven(S), eyes = B.lookouts(S).length ? 1 : 0, hod = S.h % 24, G = S.sea.works?.size ? SW.gauntlet(S, q, { way: sailWay(q), night: hod < 5 || hod >= 19, fog: sky === 'fog' || sky === 'storm' }) : null; let left = q.power, sea = null; if (G?.steps.length) { SW.spring(S, G); left = Math.max(1, G.power); } const met = left;
  if (l.length) { const men = aboard(S, l); sea = meet(S, { l, men, form: homeForm(S), key: q.id, who: q.state, power: met, was: met < q.power ? q.power : 0, home: true, sky }); left = sea.won ? 0 : Math.max(1, Math.round(met * clamp(1 - 0.5 * sea.def / Math.max(1, sea.power), 0.5, 1))); }
  const way = sailWay(q), X = left ? stance(S, 'shore', way) : null, d = left ? totals(S).def * 0.3 * (0.9 + 0.2 * luck(q.id, 'wind')) * (X?.k ?? 1) * (eyes ? 1.08 : 1) * havenOf(S).wall : 0, won = !left || d >= left, k = left ? d / Math.max(1, left) : 1;
  const r = { v: 2, sea: 1, home: 1, state: q.state, won, power: left || q.power, def: Math.round(left ? d : sea.def), h: S.h, id: q.id, dead: sea?.dead ?? [], sore: sea?.sore ?? 0, gone: sea?.gone ?? [], coins: 0, goods: {}, way, plan: X && { t: X.t, ok: X.ok }, eyes, fleet: sea, beach: left ? 1 : 0, none: l.length ? null : kept ? 'gateshut' : !lv ? 'noharbour' : 'noships', came: q.power }; if (G?.steps.length) { const n = p => theirs(S, q.state, p, q.id, { was: q.power }).ships.length; r.traps = { ...SW.toll(q, G, n(q.power), n(met)), power: met }; }
  if (won) { if (!sea) S.sea.won++; x.navy = Math.round(x.navy * 0.72); r.coins = Math.round(8 + q.power * 0.12); S.mood = clamp(S.mood + 6, 5, 100); feel(S, q.state, -2); leave(S, q.id, { kind: 'shore', from: q.state, power: q.power, way }); }
  else { if (!sea) S.sea.lost++; r.coins = -Math.floor(Math.max(0, coins(S, W)) * clamp(0.35 * (1 - k), 0.05, 0.3) * (knows(S, 'vault') ? 0.5 : 1)); for (const g of ['fish', 'smoked', 'cloth', 'planks', 'silk', 'spice']) { const n = Math.floor(stock(S, g) * 0.25 * (1 - k)); if (n > 0) { S.goods[g] -= n; r.goods[g] = n; } } for (const t of S.things.values()) if (['pier', 'shipyard', 'harbour'].includes(t.kind) && !t.site && !t.hurt && luck(q.id, t.id) < 0.5) t.hurt = 0.4; S.mood = clamp(S.mood - 6, 5, 100); }
  S.purse += r.coins; if (X) fought(S, X, won); S.sum = null; tell(S, r); note(S, won ? 'shoreheld' : r.none ? 'shorebare' : 'shorelost', q.state, r.coins);
}

// MARK: the states grow as well
const STEPS = [60, 150, 270, 420];
/** 0 to 4: how much a state has built since the new sea began. Study is their time as well. */
export const tier = (S, k) => S.sea.states[k]?.tier ?? 0;
/** Where they lie at anchor: their first harbour, and every second step another one. */
export const HARBOURS = { ...Object.fromEntries(Object.entries(STATES2).map(([k, s]) => [k, s.ports])), samar: ['sm_crown', 'sm_lamps', 'sm_fort'], bells: ['bl_quay', 'bl_pass', 'bl_pines'], ash: ['as_crown', 'as_shore', 'as_gate'] };
export const harboursOf = (S, k) => HARBOURS[k].slice(0, 1 + Math.floor(tier(S, k) / 2)).filter(id => !S.regions.get(id)?.own);
/** So many warships a navy of that strength is, for the eye and for the scouts. */
export const shipsOf = (S, k) => { const c = { patrol: 0, galley: 0, fire: 0, royal: 0 }; for (const q of theirs(S, k, S.sea.states[k].navy, 'navy' + k + tier(S, k)).ships) if (q.kind in c) c[q.kind]++; return Object.entries(c).filter(x => x[1]); };
export const mostNavy = (S, k) => STATES[k].navy * (1.4 + 0.3 * tier(S, k));
export function grow(S) { if (!tided(S)) return; const h = (S.studied - S.sea.since0) / 60; for (const k of statesOf(S)) { const x = S.sea.states[k], n = STEPS.filter(s => h >= s * ({ samar: 0.85, bells: 1, ash: 1.15 }[k] ?? 1)).length; if (x.fallen || n <= (x.tier ?? 0)) continue; x.tier = (x.tier ?? 0) + 1; x.navy = Math.min(mostNavy(S, k), x.navy + STATES[k].navy * 0.3); for (const id of Object.keys(ISLES[k])) { const r = S.regions.get(id); if (r && !r.own) { r.full = Math.round(r.full * 1.05); r.p = Math.round(r.p * 1.05); } } if (x.open !== null || x.seen) note(S, x.tier % 2 ? 'theirfleet' : 'theirport', k); } }

// MARK: wages, bread and water
/** Water skins fill at the wells while he studies: so many at most, and so many in an hour. */
export const skinsMost = S => Math.round(20 + 0.5 * totals(S).water), skinsRate = S => 2 + 0.06 * totals(S).water, skins = S => S.sea.skins ?? 0;
export const crewOf = q => 2 + Math.ceil(SHIPS[q.kind].men * 0.1);
export const kit4 = (n, h, spare, pay) => { const k = spare ? 1.4 : 1; return { crew: n, hours: h, food: Math.max(1, Math.ceil(n * h * 0.05 * k)), water: Math.max(1, Math.ceil(n * h * 0.07 * k)), coins: Math.max(1, Math.round(pay)) }; };
/** What a voyage has to carry, there and back. spare: a little more, for a calm or a storm. */
export const seaKit = (S, to, l, spare) => { const h = 2 * sailing(S, to, l) / 60; return kit4(sum(l, crewOf), h, spare, sum(l, q => h * (SHIPS[q.kind].cls === 'war' ? 0.3 : 0.18))); };
/** What a caravan over land has to carry: camels for the goods, and people who lead them. */
export const camels = n => 2 + Math.ceil(n / 15), roadHours = (S, to) => (CITIES[to]?.h ?? 4) * swift(S), roadKit = (S, to, n, spare) => { const h = 2 * roadHours(S, to), c = camels(n); return { ...kit4(1 + Math.ceil(c / 2), h, spare, 0.22 * h * (1 + c / 4)), camels: c }; };
/** Why it cannot leave: null, or [reason, how much there is, how much it takes]. */
export const lackKit = (S, W, K, more = 0) => coins(S, W) < K.coins + more ? ['kcoins', Math.floor(coins(S, W)), Math.ceil(K.coins + more)] : foodIn(S) < K.food ? ['kfood', Math.floor(foodIn(S)), K.food] : skins(S) < K.water ? ['kwater', Math.floor(skins(S)), K.water] : null;
/** Food for the road, from what there is most of: {bread: 12, …}. */
export function rations(S, n) { const o = {}; for (const [g] of FOOD.map(g => [g, stock(S, g) * GOODS[g][2]]).sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1))) { if (n <= 1e-6) break; const k = Math.min(stock(S, g), n / GOODS[g][2]); if (k > 0) { o[g] = Math.round(k * 100) / 100; n -= k * GOODS[g][2]; } } return o; }
/** The order carries what it takes; whoever sends less than the way needs has miscounted, and stays. */
export const carries = (S, e, K) => { let food = 0; for (const [g, n] of Object.entries(e.food ?? {})) if (GOODS[g]?.[2] && Number.isFinite(n) && n > 0) food += Math.min(n, stock(S, g)) * GOODS[g][2]; return food + 0.5 >= K.food && (e.water ?? 0) >= K.water && skins(S) + 1e-6 >= (e.water ?? 0) && (e.pay ?? 0) >= K.coins; };
export const load = (S, e) => { spend(S, { c: e.pay, g: Object.fromEntries(Object.entries(e.food ?? {}).filter(([g, n]) => GOODS[g]?.[2] && n > 0)) }); S.spent -= e.pay ?? 0; S.sea.skins = Math.max(0, skins(S) - (e.water ?? 0)); };
/** A calm, or a storm: one voyage in four. Whoever has nothing to spare sells of his cargo for bread. */
export const delayed = (S, id) => luck(id, 'calm') < 0.26 * fx(S, 'storm');
/** What happens while h hours are studied. */
export function drink(S, h) { if (tided(S)) S.sea.skins = Math.min(skinsMost(S), skins(S) + skinsRate(S) * h); }

export const TIDE = {
  /** The new sea begins. Whoever has large ships already has had a landing place for them. */
  tide(S) { if (!S.founded || tided(S)) return; S.sea.since = S.h; S.sea.since0 = S.studied; S.sea.old = [...S.sea.ships.values()].some(q => !small(q)) ? 1 : 0; S.sea.skins = skinsMost(S) / 2; if (S.sea.old) note(S, 'oldport'); },
  /** One lesson at a time, for the sea as for the land. */
  form(S, e) { if (!FORMS[e.t] || lackForm(S, e.t)) return; S.war.lore[L(e.t)] ??= { need: formTime(S, e.t), done: 0 }; S.war.lesson = L(e.t); },
  /** The order his ships keep when somebody comes to his shore. */
  keepform(S, e) { if (FORMS[e.t] && formKnown(S, e.t)) S.sea.form = e.t; },
  /** Merchants over the sea, with everything they need for the way. */
  sail2(S, e) {
    const l = (Array.isArray(e.ships) ? e.ships : []).map(i => S.sea.ships.get(i)).filter(q => q && !q.site && !q.trip && !q.isle); if (!tided(S) || !l.length || !PORTS[e.to] || S.sea.trips.some(t => t.id === e.id) || shut(S, l) || !carries(S, e, seaKit(S, e.to, l, e.spare))) return;
    load(S, e); SEA.sail(S, { ...e, kind: 'trade', food: undefined }); const t = S.sea.trips.find(t => t.id === e.id); if (t) { t.pay = e.pay; t.spare = e.spare ? 1 : 0; t.form = e.form ?? null; }
  },
  /** A caravan over land, with wages, bread and water. */
  trade2(S, e) { const n = Math.floor(e.n); if (!tided(S) || !CITIES[e.to] || !GOODS[e.good] || !(n > 0) || !carries(S, e, roadKit(S, e.to, n, e.spare))) return; load(S, e); ACT.trade(S, { ...e, n }); const t = S.trips.at(-1); if (t?.id === e.id) { t.camels = camels(n); t.spare = e.spare ? 1 : 0; if (delayed(S, e.id)) t.need = Math.round(t.need * (e.spare ? 1.1 : 1.35)); } },
};
export { FORMS, judgeForm, foeForm };

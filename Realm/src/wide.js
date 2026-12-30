// The wide world: ten states beyond the sea and thirty tribes, found one after the other. Each has a gate (hours of study, an army, something that stands), a story of its own, and a gift that grows when the story has ended.
// All of it begins with one deed, `wide`: what had happened before stays as it was, on this device and on the other. Whatever names one of the new places travels inside one deed, `far`, so that an older version passes over it.
import { STATES } from './seas.js'; import { STATES2, ISLES2 } from './states2.js'; import { TRIBES2 } from './tribes2.js'; import { TALES, BY } from './tales.js'; import { WARE, ALSO, TOWNS2, SHELF, SHELVES } from './wares.js'; import { TROOPS, GOODS, CITIES } from './catalog.js';
import { ACT, clamp, sum, luck, note, worth, stock, knows, today } from './rules.js'; import { TRIBES, freshTribe, met } from './tribes.js'; import { freshState, feel, landed } from './sea.js'; import { kit } from './army.js'; import { GOAL } from './story.js';

/** The order in which the ten are found, and how many hours of study each chart takes. */
export const ORDER10 = ['kilima', 'samar', 'norvik', 'thalassa', 'bells', 'malabar', 'kemt', 'orda', 'longjing', 'ash'], CHART = { samar: 90, bells: 110, ash: 140 };
const G = (k, n = 1, o = {}) => ({ k, n, ...o });
/** What has to be true before anybody looks for the way there. The seven new ones carry theirs with them. */
const GATE3 = { samar: [G('hulls', 2), G('force', 80)], bells: [G('force', 380), G('know', 1, { skill: 'siegecraft' })], ash: [G('force', 950), G('crowns', 2)] };
export const gateOf = k => GATE3[k] ?? STATES2[k].gate;
/** When a tribe lets him come near: hours of study since the founding, and the strength of his army. */
export const NEAR = { nahr: [25, 40], sunbul: [45, 70], qamar: [75, 100], nakhl: [110, 140], drums: [130, 150], saqr: [160, 200], herds: [180, 190], thalj: [220, 260], zahr: [240, 260], suhail: [290, 330], bear: [300, 320], raven: [360, 370], chisel: [420, 420], wool: [470, 470], pepper: [540, 540], elephants: [610, 600], reedpen: [680, 660], stonewards: [740, 720], bluewind: [820, 800], tea: [890, 870], moonsilk: [950, 930], mist: [1000, 1000] };
export const isWide = S => S.wide !== undefined;
export const statesOf = S => Object.keys(S.sea.states), tribesOf = S => Object.keys(S.tribes);
/** Those who take any notice of him: whoever he has found, and the three who come next. */
export const near = S => { const l = statesOf(S); if (!isWide(S)) return l; let n = 3; return l.filter(k => S.sea.states[k].open !== null || n-- > 0); };
/** Everything his soldiers are worth together when they attack, wherever they are. */
export const force = S => Math.round(sum(S.people.values(), p => TROOPS[p.trade] ? kit(p).p[1] * worth(S, p) : 0));
/** What still stands between him and that state: the goals that are not reached. */
export const gate = (S, W, k) => isWide(S) ? gateOf(k).map(g => ({ g, have: GOAL[g.k].n(S, g, W), need: g.n, w: GOAL[g.k].w(g), go: GOAL[g.k].go(g) })) : [];
export const locked = (S, W, k) => gate(S, W, k).find(x => x.have < x.need) ?? null;
/** What still keeps a tribe away: null, or [hours that are missing, strength they want to see]. */
export function shy(S, id) { const l = NEAR[id]; if (!l) return null; const h = Math.max(0, Math.ceil(l[0] - S.studied / 60 - 1e-6)), f = force(S) < l[1] ? l[1] : 0; return h || f ? [h, f] : null; }
/** On which island they live; null at home. */
export const isleOf = id => TRIBES[id].isle ?? null;
/** How far the envoys go beyond the sea, in minutes of study. */
export const farWay = (S, id) => isleOf(id) ? Math.round(STATES[isleOf(id)].way * 60 * (knows(S, 'pigeons') ? 0.6 : 1)) : 0;
/** The men who can ride there: those at home, or those on that island. */
export const ridersFor = (S, id, home) => isleOf(id) ? landed(S, isleOf(id)) : home;

// MARK: gifts
/** What a state gives once its story has been heard to the end. */
export const HEART = {
  kilima: { fx: { price: 1.05 }, n: ['Everything you sell brings 5% more', 'كل شي تبيعه يجيب 5% أكثر'] }, samar: { fx: { joy: 1.06 }, n: ['Everything beautiful counts 6% more', 'كل شي جميل يحسب أكثر 6%'] }, norvik: { fx: { navy: 1.08 }, n: ['Every ship fights 8% stronger', 'كل سفينة تحارب أقوى 8%'] }, thalassa: { fx: { learn: 1.05 }, n: ['Everything is learned 5% sooner', 'كل شي ينتعلم أسرع 5%'] }, bells: { fx: { calm: 3 }, n: ['The town is calmer', 'المدينة أهدأ'] },
  malabar: { fx: { price: 1.08 }, n: ['Everything you sell brings 8% more', 'كل شي تبيعه يجيب 8% أكثر'] }, kemt: { fx: { wisdom: 1.15, learn: 1.03 }, n: ['Books +15%, and learning is 3% quicker', 'الكتب +15%، والتعلم أسرع 3%'] }, orda: { fx: { march: 0.93 }, n: ['Every march 7% shorter', 'كل مسير أقصر 7%'] }, longjing: { fx: { build: 1.06 }, n: ['Everything is built 6% quicker', 'كل شي ينبني أسرع 6%'] }, ash: { fx: { health: 1.1, eat: 0.96 }, n: ['Healing +10%, and everybody eats 4% less', 'الشفاء +10%، والكل ياكل أقل 4%'] },
};
/** What the first eight add to their old gift when their story has ended. */
const MORE = { sanobar: { lumber: 1.1, lodge: 1.1 }, jabal: { forge: 1.1 }, rih: { march: 0.95 }, qasab: { health: 1.1 }, lulu: { pier: 1.15 }, ramla: { price: 1.05 }, sakhr: { quarry: 1.12 }, nar: { mine: 1.12 } };
export const MOREN = { sanobar: ['Woodcutters and hunters +10% more', 'الحطابين والصيادين +10% زيادة'], jabal: ['The smithy +10% more', 'الحدادة +10% زيادة'], rih: ['Every march another 5% shorter', 'كل مسير أقصر 5% زيادة'], qasab: ['Houses of healing +10%', 'دور الشفاء +10%'], lulu: ['Fishing piers +15%', 'مراسي الصيد +15%'], ramla: ['Everything you sell brings 5% more', 'كل شي تبيعه يجيب 5% أكثر'], sakhr: ['Quarries +12%', 'المحاجر +12%'], nar: ['Mines +12%', 'المناجم +12%'] };
const PLUS = new Set(['calm', 'stalls', 'watch']);
/** All gifts together, worked out once after each change. Factors are multiplied, a few things are counted. */
export function refx(S) {
  const F = S.fx = {}, put = (fx, k = 1) => { for (const [n, v] of Object.entries(fx ?? {})) if (n === 'day') { F.day ??= {}; for (const [g, q] of Object.entries(v)) F.day[g] = (F.day[g] ?? 0) + q * k; } else if (PLUS.has(n)) F[n] = (F[n] ?? 0) + Math.round(v * k); else F[n] = (F[n] ?? 1) * (1 + (v - 1) * k); };
  for (const id of tribesOf(S)) if (S.tribes[id].bond >= 2) { const end = ended(S, id); put(TRIBES[id].fx, end ? 1.5 : 1); if (end) put(MORE[id]); }
  for (const k of statesOf(S)) if (ended(S, k)) put(HEART[k].fx); for (const k of S.shelves) put(SHELVES[k].fx); S.sum = null; return F; }
/** One of them: the factor, or how many; `none` when nobody gives it. */
export const fx = (S, k, none = 1) => S.fx?.[k] ?? none;

// MARK: stories
export const isTribe = id => id in TRIBES;
export const taleOf = id => TALES[id] ?? TRIBES2[id]?.tale ?? STATES2[id]?.tale ?? [], teller = id => BY[id] ?? STATES2[id]?.by ?? 'nura';
/** What is counted from the moment the scene was heard; the rest is simply there or not. */
/** Study is read from what the kingdom has been given so far, not from the calendar: when everything is played through again the calendar already knows the days to come. */
const reached = (S, g, W) => g.k === 'study' ? Math.floor(S.studied / 60 + 1e-6) : GOAL[g.k].n(S, g, W);
const COUNTED = new Set(['goods', 'voyages', 'study', 'wins', 'seawins', 'trades', 'letters']);
/** The scene that comes next: { i, n, title, text, goal, on, have, need, ok, why }. why: what has to happen before it can begin. Null after the last. */
export function scene(S, W, id) {
  if (!isWide(S)) return null; const l = taleOf(id), q = S.tales.get(id), i = q?.i ?? 0; if (i >= l.length) return null; const [title, text, g] = l[i], T = GOAL[g.k], on = q?.from !== undefined && q?.from !== null, now = reached(S, g, W), have = Math.max(0, now - (on ? q.from : COUNTED.has(g.k) ? now : 0));
  const why = isTribe(id) ? !met(S, id) || shy(S, id) ? 'far' : i === l.length - 1 && S.tribes[id].bond < 2 ? 'oath' : null : S.sea.states[id].open === null ? 'far' : null; return { i, n: l.length, title, text, goal: g, on, have, need: g.n, ok: on && have >= g.n, why, w: T.w(g), go: T.go(g) }; }
export const ended = (S, id) => (S.tales?.get(id)?.i ?? 0) >= taleOf(id).length && taleOf(id).length > 0;
/** What a scene brings when it is done. */
export function thanks(id, i) { const last = i === taleOf(id).length - 1; return isTribe(id) ? { c: Math.round(TRIBES[id].present.c * (last ? 2.5 : 0.6 + 0.3 * i)), trust: last ? 0 : 12, mood: last ? 6 : 2 } : { c: Math.round(STATES[id].rich * (last ? 260 : 50 * (i + 1))), feel: last ? 25 : 10, mood: last ? 6 : 2 }; }

// MARK: trade
/** What a town has on its shelves, and which towns there are. */
export const soldIn = (S, to) => isWide(S) ? [...CITIES[to].g, ...(ALSO[to] ?? [])] : CITIES[to].g;
export const townsOf = (S, l) => Object.keys(l).filter(k => isWide(S) || !TOWNS2[k]);
/** Two things a harbour is craving just now, and for how many days still. What a captain was told when he left is what he is paid. */
export const CRAVE = 1.65, FOR = 9; const HUNGRY = ['cloth', 'pottery', 'oil', 'tools', 'leather', 'medicine', 'books', 'saddles', 'arms', 'smoked', 'planks', 'iron', ...WARE];
export function cravings(S, to) { if (!isWide(S)) return []; const n = Math.floor((today(S) + 3 * to.length) / FOR), has = new Set(soldIn(S, to)), l = HUNGRY.filter(g => !has.has(g)), a = l[Math.floor(luck(S.founded, 'crave', to, n) * l.length)], b = l.filter(g => g !== a); return [a, b[Math.floor(luck(S.founded, 'crave2', to, n) * b.length)]]; }
export const craveLeft = (S, to) => FOR - (today(S) + 3 * to.length) % FOR;
/** Small pleasures: how many of the thirty goods are there for everybody, and how much happier that makes them. */
export const treats = S => isWide(S) ? WARE.filter(g => stock(S, g) >= Math.max(1, S.people.size * 0.04)).length : 0, delight = S => Math.min(6, treats(S) * 0.4);
/** Every day a little of each is used up. */
export function savour(S) { if (isWide(S)) for (const g of WARE) if (stock(S, g) >= Math.max(1, S.people.size * 0.04)) S.goods[g] = Math.max(0, stock(S, g) - S.people.size * 0.004); }
/** A caravan of the wide world has all of it on its camels. */
export const CARAVAN = [...WARE], CAMPFIRES = Object.keys(TOWNS2);
export const lackShelf = (S, k) => { const l = SHELVES[k]; if (!l || !isWide(S)) return ['none']; if (S.shelves.has(k)) return ['has']; const g = l.g.find(g => stock(S, g) < SHELF); return g ? ['goods', g, SHELF - Math.floor(stock(S, g))] : null; };

const setOf = o => Object.values(o).flatMap(l => Object.keys(l));
/** Every name an older version has never heard. */
export const NEWS = new Set([...WARE, ...Object.keys(TOWNS2), ...Object.keys(STATES2), ...Object.keys(TRIBES2), ...setOf(ISLES2)]);
export const alien = v => typeof v === 'string' ? NEWS.has(v) : Array.isArray(v) ? v.length < 40 && v.some(alien) : v && typeof v === 'object' ? Object.entries(v).some(([k, x]) => NEWS.has(k) || alien(x)) : false;

export const WIDE = {
  /** The map is larger than he thought. */
  wide(S) {
    if (isWide(S)) return; S.wide = S.h; const old = S.sea.states; S.sea.states = Object.fromEntries(ORDER10.map(k => [k, old[k] ?? freshState(k)])); for (const [k, h] of Object.entries(CHART)) { const x = old[k]; if (x.open === null && !x.done) x.need = h * 60; }
    for (const id of Object.keys(TRIBES2)) S.tribes[id] = freshTribe(); S.tales = new Map(); S.shelves = new Set(); refx(S); note(S, 'wide');
  },
  /** Something that names one of the new places. */
  far(S, e, W) { if (!isWide(S) || e.d === 'far' || !ACT[e.d]) return; ACT[e.d](S, { ...e, k: e.d }, W); },
  /** Five of each go behind glass. */
  shelf(S, e) { if (lackShelf(S, e.of)) return; for (const g of SHELVES[e.of].g) S.goods[g] = stock(S, g) - SHELF; S.shelves.add(e.of); S.mood = clamp(S.mood + 4, 5, 100); refx(S); note(S, 'shelf', e.of); },
  /** He has listened: from now on it counts. */
  hear(S, e, W) { const x = scene(S, W, e.who); if (!x || x.on || x.why) return; S.tales.set(e.who, { i: x.i, from: COUNTED.has(x.goal.k) ? reached(S, x.goal, W) : 0, h: S.h }); },
  /** And he has done it. */
  told(S, e, W) {
    const x = scene(S, W, e.who); if (!x?.ok || x.i !== e.i) return; const p = thanks(e.who, x.i); S.tales.set(e.who, { i: x.i + 1, from: null, h: S.h }); S.purse += p.c; S.mood = clamp(S.mood + p.mood, 5, 100); if (p.trust) S.tribes[e.who].trust = clamp(S.tribes[e.who].trust + p.trust, 0, 100); if (p.feel) feel(S, e.who, p.feel);
    if (ended(S, e.who) && isTribe(e.who)) Object.assign(S.tribes[e.who], { bond: 3, plea: null }); refx(S); note(S, x.i === x.n - 1 ? 'taleend' : 'tale', e.who, x.i, p.c);
  },
};

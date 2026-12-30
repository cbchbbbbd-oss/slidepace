// The peoples in the lands of the world (peoples.js tells who they are): what they give, ask and fear, and how they become one with the kingdom. Only study moves anything here.
// Every event is a new kind, so that an older version of the kingdom on the other device passes over it and goes on as before.
import { TROOPS, REGIONS } from './catalog.js'; import { SHIPS, OVERSEAS } from './seas.js'; import { EIGHT } from './peoples.js'; import { TRIBES2 } from './peoples2.js'; import { shy, farWay, ridersFor, isleOf, refx, isWide } from './wide.js';
import { clamp, sum, luck, knows, totals, note, spend, settle, recount, fall, foodIn, marchOf, free, HOUR, rank, threat } from './rules.js'; import { UNITS, scene, judge, fought, inField, leave, known, careful, mourn } from './army.js'; import { wives } from './house.js';

const now = S => S.h * HOUR - (S.tz ?? 0) * 60e3;
/** sign: which emblem, in which colour. lands: where one meets them, the first is their own. gift: what the kingdom gets while they are with it. present, guard, ask: the friendly ways, h in hours of study. oath: hours until an alliance is sworn. power, way, calm: how they fight, and the hours until they forgive. fear: what keeps them away, and what drives an ally away. send: who comes when he calls. match: grown men and women who may be asked; to: whom, wish: what has to be there first. */
export const TRIBES = Object.assign({}, EIGHT, TRIBES2);
/** In the village of a people its own chief rules, and nobody from anywhere else. */
for (const [k, t] of Object.entries(TRIBES)) if (k !== 'lulu') for (const l of t.lands) if (REGIONS[l]?.v.who) REGIONS[l].v.who = t.chief;
/** What each people really lives from. Lands over the sea have it from the start, those of the first island since the wide world is open. */
const MAKES = {
  westwood: [{ wood: 9, fish: 4 }, { wood: 80, fish: 40 }, { dog: 4 }], riverhead: [{ fruit: 7, herbs: 2 }, { fruit: 70, herbs: 20 }, { hen2: 4, dog: 2 }], eastfields: [{ grain: 12 }, { grain: 110, honey: 10 }, { hen: 9, cock: 1, dog: 2 }], bay: [{ fish: 7.5 }, { fish: 60, stone: 60 }, { hen: 8, cock: 1 }], oldforest: [{ wood: 13, hides: 2 }, { wood: 160, hides: 25, herbs: 15 }, { hen: 6, dog: 3 }],
  mirror: [{ grain: 8, fish: 4 }, { grain: 80, pottery: 14, pearls: 2 }, { hen: 6, duck: 7, dog: 2 }], wadi: [{ hides: 3, meat: 5 }, { hides: 60, saddles: 6 }, { horse: 8, horse2: 6, dog: 4 }], southisle: [{ fruit: 7.5, fish: 3 }, { pearls: 4, fruit: 45 }, { hen3: 6, cock: 1 }], snowpass: [{ iron: 3, wool: 1 }, { iron: 35, arms: 12 }, { goat: 6, sheep: 4, dog: 2 }], highlake: [{ wool: 3, silver: 0.4 }, { silver: 14, wool: 60 }, { sheep: 12 }],
  marsh: [{ grain: 9, herbs: 2 }, { grain: 90, herbs: 40 }, { duck: 9, cow: 5 }], harbour: [{ spice: 0.6, fish: 5 }, { gold: 8, spice: 15, silk: 8 }, { cat: 4, hen2: 6 }], oasis: [{ salt: 3, gold: 0.35 }, { gold: 9, salt: 50 }, { camel: 10, goat2: 6 }], redrocks: [{ hides: 2.5, herbs: 1.5 }, { hides: 50, herbs: 25, gold: 6 }, { horse2: 7, dog: 4 }], northcoast: [{ furs: 0.7, fish: 9, iron: 1.5 }, { furs: 40, fish: 90, oil: 25 }, { dog: 14 }],
  blackland: [{ iron: 3.5, fish: 7, wood: 6 }, { iron: 80, wood: 120, gold: 6 }, { dog: 5, hen: 5 }], lastoasis: [{ gold: 0.6, books: 0.6 }, { gold: 25, books: 25, salt: 40 }, { camel: 10, goat: 8, donkey: 4 }],
  ki_mouth: [{ cloth: 1.6, fish: 7 }, { cloth: 60, fish: 100 }, { hen: 8, goat2: 5 }], ki_copper: [{ copper: 2.5, milk: 6 }, { copper: 60, hides: 50 }, { cow: 12, bull: 2 }], sm_lamps: [{ tools: 1, saddles: 0.3 }, { tools: 24, saddles: 8, copper: 20 }, { horse: 6, dog: 3 }], sm_fort: [{ leather: 1.6, books: 0.4 }, { leather: 40, books: 16, armour: 8 }, { horse: 4 }], sm_dunes: [{ salt: 3, carpets: 0.2 }, { salt: 60, carpets: 8 }, { goat2: 8, donkey: 4, horse2: 2 }],
  nv_iron: [{ furs: 1, hides: 3 }, { furs: 50, hides: 60 }, { dog: 10 }], nv_hall: [{ furs: 0.9, honey: 0.7 }, { furs: 60, honey: 30 }, { horse: 6, dog: 6, hen: 6 }], bl_quay: [{ milk: 12, paper: 0.8 }, { milk: 160, fish: 90, paper: 20 }, { cow: 8, duck: 6 }], bl_barley: [{ wool: 6, grain: 6 }, { wool: 140, grain: 90 }, { sheep: 18, cow: 5, dog: 3 }], bl_mines: [{ iron: 3, carpets: 0.25, turquoise: 0.2 }, { iron: 90, carpets: 10, turquoise: 8 }, { donkey: 6, sheep: 10 }],
  bl_pines: [{ wood: 9, gold: 0.3 }, { wood: 200, hides: 40, gold: 6 }, { horse: 4, sheep: 8, dog: 4 }], th_school: [{ grain: 8, honey: 0.8 }, { grain: 120, honey: 24, arms: 10 }, { cow: 6, hen: 8, dog: 3 }], nv_skerry: [{ wool: 4, fish: 8 }, { wool: 90, fish: 100 }, { sheep: 16, cow: 4, goose: 6 }], mb_port: [{ fish: 13, pearls: 0.25 }, { fish: 200, pearls: 10 }, { duck: 8, cat: 3 }], mb_lagoon: [{ fish: 7, spice: 0.5 }, { fish: 110, spice: 14, planks: 50 }, { duck: 14, hen3: 6 }],
  mb_ghats: [{ wood: 8, ginger: 1.4 }, { wood: 260, ginger: 40, cinnamon: 14 }, { cow: 10, bull: 2 }], mb_fort: [{ grain: 14, silk: 0.4 }, { grain: 220, silk: 20, arms: 20 }, { cow: 8, hen3: 8 }], km_mouth: [{ sugar: 1.4, fruit: 7 }, { sugar: 50, fruit: 120 }, { hen: 10, goat: 6 }], km_field: [{ coffee: 1.4, grain: 10 }, { coffee: 50, grain: 180 }, { cow: 12, donkey: 6 }], km_fort: [{ gold: 0.5, ebony: 0.4 }, { gold: 20, ebony: 16, bows: 30 }, { cow: 10, camel: 4 }],
  or_shore: [{ gold: 0.35, hides: 3 }, { gold: 14, hides: 60, bows: 20 }, { horse: 14, sheep: 10 }], or_fort: [{ leather: 1.6, honey: 0.8 }, { leather: 50, honey: 30 }, { horse: 12, horse2: 10, cow: 4 }], lj_port: [{ fish: 13, pearls: 0.25 }, { fish: 180, pearls: 9 }, { hen: 8, dog: 2 }], lj_wall: [{ iron: 3, paper: 0.8, grain: 7 }, { armour: 30, arms: 40, paper: 24 }, { horse: 10 }], as_glass: [{ gold: 0.5, herbs: 3 }, { gold: 24, herbs: 60, honey: 20 }, { dog: 7 }],
  as_shore: [{ grain: 14, coffee: 0.6 }, { grain: 200, coffee: 20 }, { duck: 16, cow: 4 }], as_fields: [{ meat: 9, hides: 3 }, { meat: 160, leather: 40, saddles: 8 }, { cow: 20, bull: 3, horse: 8 }], as_gate: [{ tools: 1.2, planks: 4 }, { tools: 40, planks: 90, honey: 16 }, { cow: 6, hen: 6, dog: 2 }], or_wool: [{ carpets: 0.4, coffee: 0.8 }, { carpets: 16, coffee: 30, wool: 80 }, { sheep: 18, horse: 4 }],
};
for (const [l, [more, gift, herd]] of Object.entries(MAKES)) if (REGIONS[l].isle) { Object.assign(REGIONS[l], { more, gift }); REGIONS[l].v.herd = herd; } else REGIONS[l].late = { more, gift, herd };
/** The wide world opens: every village on the first island that is still its own lives from now on as its people do. */
export const settleIn = S => { for (const [l, L] of S.regions) if (!L.own && !L.bond && REGIONS[l].late) L.herd = { ...REGIONS[l].late.herd }; };
for (const T of Object.values(TRIBES)) { const isle = OVERSEAS[T.lands[0]]?.isle; if (isle) T.isle = isle; }
/** The eight who were there from the beginning. */
export const TRIBE = Object.keys(TRIBES).slice(0, 8);
/** How it begins: nobody knows the other. */
export const freshTribe = () => ({ trust: 20, bond: 0, hello: false, gifts: 0, asked: false, guarded: false, talk: null, calm: null, beat: false, h: null, how: null, levies: [], quiet: 0, afraid: 0, plea: null, pleas: 0, no: null }), freshTribes = () => Object.fromEntries(TRIBE.map(k => [k, freshTribe()]));

// MARK: how they stand to him
/** One meets them where he has been: when a land is entered, or his. */
export const met = (S, id) => TRIBES[id].lands.some(l => S.regions.has(l)), landOf = (S, id) => TRIBES[id].lands.find(l => S.regions.has(l)) ?? TRIBES[id].lands[0];
/** While they are with him their gift is his. */
export const boon = (S, id) => S.tribes[id].bond >= 2, tribesOf = S => Object.keys(S.tribes), banners = S => tribesOf(S).filter(id => S.tribes[id].bond >= 2);
/** What they think of him, 0..100: his own doing, and how the villages of their land fare with him. */
export const trustOf = (S, id) => Math.round(clamp(S.tribes[id].trust + sum(TRIBES[id].lands, l => { const L = S.regions.get(l); return !L ? 0 : L.own === 2 ? 30 : L.own ? (L.treat === 'spare' ? 10 : -5) : 10 * L.bond; }), 0, 100));
const TREES = ['oak', 'cypress', 'palm', 'almond', 'orange', 'pine'], many = (S, l) => sum(l, k => S.count[k] ?? 0);
export const OATH = 60, KINSHIP = 45;
/** What each of them cannot live beside. Whoever wants them has to see to it first. */
export const FEARS = {
  dark: { n: ['the dark: four lanterns in the streets', 'الظلام: أربعة فوانيس في الشوارع'], on: S => (S.count.lantern ?? 0) < 4 }, bare: { n: ['bare streets: twelve trees in the town', 'الشوارع الناشفة: اثنعشر شجرة في المدينة'], on: S => many(S, TREES) < 12 }, cruelty: { n: ['a hard hand: no village that has been plundered in the last days', 'القسوة: ولا قرية منهوبة في الأيام الأخيرة'], on: S => { for (const L of S.regions.values()) if (L.own && L.treat === 'sack' && L.loyal < 40) return true; return false; } }, gloom: { n: ['gloom: your people at 55% happiness', 'الكآبة: رضا شعبك 55%'], on: S => S.mood < 55 }, unarmed: { n: ['an unguarded house: the defence the times ask for', 'بيت بلا حراسة: دفاع يناسب الخطر'], on: S => totals(S).def < threat(rank(S), S.wins + S.losses) }, alone: { n: ['loneliness: five tribes under your flag', 'الوحدة: خمس قبايل تحت رايتك'], on: S => banners(S).length < 5 }, idle: { n: ['idle hands: at most a tenth of the people without work', 'اليد الفاضية: عُشر الناس بالكثير بلا شغل'], on: S => totals(S).idle.length > Math.max(3, S.people.size * 0.1) },
  axe: { n: ['the axe: three trees for every woodcutters’ yard', 'الفأس: ثلاث شجرات مقابل كل ساحة حطابين'], on: S => (S.count.lumber ?? 0) > 1 && many(S, TREES) < 3 * S.count.lumber - 3 }, hunger: { n: ['hunger: food for two days in the stores', 'الجوع: أكل يومين في المخازن'], on: S => foodIn(S) < 2 * S.people.size }, tax: { n: ['heavy taxes', 'الضرايب الثقيلة'], on: S => S.law.tax === 1 }, fever: { n: ['fever: physicians, and room for half of the people', 'الحمى: أطباء ومكان يكفي نص الناس'], on: S => !knows(S, 'healing') || totals(S).health < S.people.size * 0.5 },
  pirates: { n: ['pirates: one warship that watches the shore', 'القراصنة: سفينة حربية وحدة تحرس الساحل'], on: S => ![...S.sea.ships.values()].some(q => !q.site && SHIPS[q.kind].cls === 'war') }, thirst: { n: ['thirst: water for everybody', 'العطش: ماء يكفي الكل'], on: S => totals(S).water < S.people.size }, ruins: { n: ['broken walls: nothing in the town may lie in ruins', 'الأسوار المكسورة: ما يبقى شي مهدوم في المدينة'], on: S => { let n = 0; for (const t of S.things.values()) if (t.hurt) n++; return n > 2; } }, night: { n: ['the Queen of the Sleepless Night, so long as she sits in her castle', 'ملكة السهر، طول ما هي في قصرها'], on: S => !S.regions.get('blackland')?.own },
};
export const fears = (S, id) => FEARS[TRIBES[id].fear].on(S);
/** Why they would refuse an oath today: null, or [reason, …]. */
export const doubts = (S, id) => { const v = trustOf(S, id); return v < OATH ? ['trust', v, OATH] : fears(S, id) ? ['fear', TRIBES[id].fear] : null; };
/** So many envoys can be on the way to them at once. */
export const envoys = S => 1 + (knows(S, 'envoys') ? 1 : 0) + (knows(S, 'alliance') ? 1 : 0) + (S.house.open && wives(S).length ? 1 : 0), underway = S => sum(tribesOf(S), id => S.tribes[id].talk ? 1 : 0);
/** Why nobody can go there now. */
export function lackEnvoy(S, id, kind) { const t = S.tribes[id]; if (!met(S, id)) return ['far']; if (t.bond >= 2) return ['ours']; const away = shy(S, id); if (away) return ['shy', ...away]; if (t.calm) return ['calm']; if (t.talk) return ['runs']; if (kind !== 'greet' && !t.hello) return ['greet']; if (kind === 'greet' && t.hello) return ['has']; if (kind === 'quest' && t.asked) return ['has']; if (S.war.rides.some(q => q.tribe === id && q.why === 'fight')) return ['war']; if (underway(S) >= envoys(S)) return ['envoys', envoys(S)]; return null; }
/** What a way costs and how long it takes: { coins, goods, minutes, gain }. */
export function tribePrice(S, id, kind) { const T = TRIBES[id], t = S.tribes[id], w = farWay(S, id); return kind === 'greet' ? { coins: 0, goods: {}, minutes: 120 + w, gain: 5 } : kind === 'present' ? { coins: T.present.c, goods: T.present.g, minutes: T.present.h * 60 + w, gain: [25, 15, 8, 4][Math.min(3, t.gifts)] } : kind === 'quest' ? { coins: 0, goods: T.ask.g, minutes: T.ask.h * 60 + w, gain: 30 } : { coins: 0, goods: {}, minutes: T.oath * 60 + w, gain: 0 }; }
/** How strong they are, and those from whom one would protect them. */
export const tribePower = (S, id, why) => Math.round(TRIBES[id].power * (0.94 + 0.12 * luck(S.founded, id, 'power')) * (why === 'guard' ? TRIBES[id].guard.k : 1));
export const tribeWay = (id, why) => why === 'guard' ? TRIBES[id].guard.way : TRIBES[id].way, tribeScene = (S, id, why, men) => scene(S, men, { ground: TRIBES[id].kind, way: tribeWay(id, why) });
/** Minutes of study to them, one way: no clock moves these. */
export const rideTime = (S, id, men) => Math.round(marchOf(S, landOf(S, id), men) / 2);
export function lackRide(S, id, why) { const t = S.tribes[id]; if (!met(S, id)) return ['far']; if (t.bond >= 2) return ['ours']; const away = shy(S, id); if (away) return ['shy', ...away]; if (isleOf(id) && !ridersFor(S, id, []).length) return ['ashore', isleOf(id)]; if (t.calm) return ['calm']; if (why === 'guard' && t.guarded) return ['has']; if (why === 'guard' && !t.hello) return ['greet']; if (S.war.rides.some(q => q.tribe === id)) return ['runs']; return null; }
/** Their soldiers: bread for the way, six hours, and never more than two parties at a time. */
export const LEVY = 360, levyPrice = id => ({ coins: 0, goods: { grain: 6 * TRIBES[id].send.n, bread: 2 * TRIBES[id].send.n }, minutes: LEVY });
const fromThem = (S, id) => sum(S.people.values(), p => p.from === id && TROOPS[p.trade] && !p.taken ? 1 : 0), party = id => TRIBES[id].send.n + (TRIBES[id].send.more?.[1] ?? 0);
export function lackLevy(S, id) { const t = S.tribes[id], T = totals(S), n = party(id), coming = sum(tribesOf(S), k => sum(S.tribes[k].levies, q => q.left)); if (t.bond < 2) return ['oath']; if (fromThem(S, id) + sum(t.levies, q => q.left) + n > 2 * n) return ['enough']; if (S.men + coming + n > T.menRoom) return ['menRoom']; if (S.people.size + coming + n > T.beds) return ['beds']; return null; }

// MARK: while he studies
const QUIET = 120 * 60, WARN = 40 * 60, LEAVE = 80 * 60;
/** They are with him from now on. When the eighth has come, there is one kingdom. */
export function join(S, id, how) { const t = S.tribes[id]; Object.assign(t, { bond: 2, hello: true, talk: null, calm: null, h: S.h, how, quiet: 0, afraid: 0, plea: null, no: null }); S.mood = clamp(S.mood + 4, 5, 100); S.sum = null; if (isWide(S)) refx(S); note(S, 'tribejoin', id, how); if (S.one === null && TRIBE.every(k => S.tribes[k].bond >= 2)) { S.one = S.h; for (const k of TRIBE) Object.assign(S.tribes[k], { bond: 3, plea: null }); S.mood = clamp(S.mood + 15, 5, 100); note(S, 'onekingdom'); } }
/** They have waited long enough. Their flag comes down, and those of their men who are at home go with it. */
function part(S, id) { const t = S.tribes[id]; const gone = [...S.people.values()].filter(p => p.from === id && p.unit && !p.taken && !p.trip && !p.isle), n = gone.length; for (const p of gone) S.people.delete(p.id); mourn(S, gone); Object.assign(t, { bond: 0, trust: 25, plea: null, levies: [], quiet: 0, afraid: 0 }); recount(S); if (isWide(S)) refx(S); note(S, 'tribeleft', id, n); }
/** What an ally needs now: a part of what they once asked for. Or that something stops which frightens them. */
export const need = (S, id) => { const t = S.tribes[id], [g, n] = pick(Object.entries(TRIBES[id].ask.g), S.founded, id, 'plea', t.pleas), k = Math.max(2, Math.ceil(n * 0.6)); return { [g]: k }; };
const pick = (l, ...k) => l[Math.floor(luck(...k) * l.length)];
/** m minutes of study: envoys, warriors on the road, and whether his friends are content. */
export function tribal(S, m) {
  for (const q of S.war.rides.slice()) { q.done += m; while (q.done >= q.need - 1e-6) { q.done -= q.need; if (!onward(S, q)) break; } }
  for (const id of tribesOf(S)) { const t = S.tribes[id]; if (!t.talk && !t.calm && t.bond !== 2 && !t.levies.length) continue;
    if (t.calm) { t.calm.done += m; if (t.calm.done >= t.calm.need - 1e-6) { t.trust = 35; join(S, id, 'sword'); } }
    if (t.talk) { const q = t.talk; q.done += m; if (q.done >= q.need - 1e-6) { t.talk = null; heard(S, id, q); } }
    for (const q of t.levies.slice()) { q.done = Math.min(q.need, q.done + m); if (q.done < q.need - 1e-6) continue; const T = TRIBES[id].send; while (q.left && S.men < totals(S).menRoom && S.people.size < totals(S).beds) { const i = party(id) - q.left--, own = i < T.n, p = settle(S, q.id + '-' + i, own ? UNITS[T.unit].trade : T.more[0], now(S)); p.from = id; p.xp = 1; if (own) p.unit = T.unit; S.sum = null; } if (!q.left) { t.levies.splice(t.levies.indexOf(q), 1); note(S, 'levy', id, party(id)); } }
    if (t.bond !== 2) continue; const afraid = fears(S, id); t.afraid = afraid ? t.afraid + m : 0; if (t.plea?.k === 'fear' && !afraid) { t.plea = null; t.quiet = 0; } if (!t.plea) { t.quiet += m; if (t.afraid >= 1200) t.plea = { k: 'fear', wait: 0 }; else if (t.quiet >= QUIET) t.plea = { k: 'goods', g: need(S, id), wait: t.quiet - QUIET }; if (t.plea) { t.pleas++; note(S, 'plea', id, t.plea.k); } continue; }
    t.plea.wait += m; if (!t.plea.warned && t.plea.wait >= WARN) { t.plea.warned = 1; t.trust = clamp(t.trust - 10, 0, 100); note(S, 'tribewarn', id); } if (t.plea.wait >= LEAVE) part(S, id); } }
/** So many hours of study are left until they go, once they have been let down. */
export const patience = t => t.plea ? Math.max(0, LEAVE - t.plea.wait) / 60 : null;
/** The envoy has come back. */
function heard(S, id, q) { const t = S.tribes[id]; if (q.kind === 'pact') { const no = doubts(S, id); if (no) { t.no = no; return note(S, 'tribeno', id, ...no); } return join(S, id, 'oath'); } t.trust = clamp(t.trust + q.gain, 0, 100); if (q.kind === 'greet') t.hello = true; if (q.kind === 'present') t.gifts++; if (q.kind === 'quest') t.asked = true; t.no = null; note(S, q.kind === 'greet' ? 'greeted' : q.kind === 'present' ? 'pleased' : 'helped', id); }
/** One stage of the way is behind them: there, on guard, and home. Gives false when it is over. */
function onward(S, q) {
  const P = S.war, men = q.men.map(i => S.people.get(i)).filter(Boolean), T = TRIBES[q.tribe], t = S.tribes[q.tribe]; if (q.at === 'home' || !men.length) { P.rides.splice(P.rides.indexOf(q), 1); for (const p of men) p.trip = null; S.sum = null; if (men.length) note(S, 'returned', men.length); return false; }
  const back = () => { q.at = 'home'; q.need = Math.max(1, Math.round(q.way / 2)); q.men = q.men.filter(i => S.people.has(i)); return true; }; if (q.at === 'guard') { t.guarded = true; t.trust = clamp(t.trust + 35, 0, 100); note(S, 'guarded', q.tribe); return back(); } if (t.bond >= 2 || t.calm) return back();
  const fight = q.why === 'fight', p = tribePower(S, q.tribe, q.why), X = q.plan && known(S, q.plan) ? judge(S, q.plan, tribeScene(S, q.tribe, q.why, men)) : null, a = inField(S, men, T.kind) * (X?.k ?? 1) * (0.88 + 0.24 * luck(q.id, 'day')), won = a >= p, r = { id: q.id, tribe: q.tribe, why: q.why, power: p, def: Math.round(a), won, h: S.h, plan: X && { t: X.t, ok: X.ok }, way: tribeWay(q.tribe, q.why) };
  Object.assign(r, fall(S, men, q.id, (won ? 0.45 * (p / Math.max(1, a)) ** 1.4 : 0.5) * (X?.loss ?? 1) * careful(S))); fought(S, X, won, men); P.fights.push(r); if (P.fights.length > 20) P.fights.shift(); P.last = r; q.men = q.men.filter(i => S.people.has(i));
  if (won) { leave(S, q.id, { kind: fight ? 'tribe' : 'band', from: q.tribe, power: p, way: r.way, take: X?.take ?? 0 }); if (!fight) { note(S, 'bandbeat', q.tribe, p, r.def); q.at = 'guard'; q.need = T.guard.h * 60; return true; } t.beat = true; t.talk = null; t.calm = { need: T.calm * 60, done: 0 }; for (const k of tribesOf(S)) if (k !== q.tribe) S.tribes[k].trust = clamp(S.tribes[k].trust - 6, 0, 100); note(S, 'tribewon', q.tribe, p, r.def); } else { t.trust = clamp(t.trust + (fight ? -15 : 5), 0, 100); note(S, fight ? 'tribelost' : 'bandlost', q.tribe, p, r.def); }
  return back(); }

// MARK: what he orders
const send = (S, e, kind) => { if (!S.tribes[e.tribe] || lackEnvoy(S, e.tribe, kind)) return; const p = tribePrice(S, e.tribe, kind); spend(S, e); S.tribes[e.tribe].talk = { kind, need: p.minutes, done: 0, gain: p.gain }; };
export const CLANS = {
  greet: (S, e) => send(S, e, 'greet'), present: (S, e) => send(S, e, 'present'), quest: (S, e) => send(S, e, 'quest'), pact: (S, e) => send(S, e, 'pact'),
  /** Warriors ride there: against them, or against those who trouble them. */
  ride(S, e) { if (!S.tribes[e.tribe] || !['fight', 'guard'].includes(e.why) || lackRide(S, e.tribe, e.why)) return; const l = new Set(e.men ?? []), men = ridersFor(S, e.tribe, free(S)).filter(p => l.has(p.id)); if (!men.length) return; const need = Math.max(1, Math.round(rideTime(S, e.tribe, men))); for (const p of men) p.trip = e.id; S.war.rides.push({ id: e.id, tribe: e.tribe, why: e.why, men: men.map(p => p.id), plan: known(S, e.t) ? e.t : null, at: 'out', way: need, need, done: 0 }); S.sum = null; note(S, 'ride', e.tribe, e.why); },
  levy(S, e) { if (!S.tribes[e.tribe] || lackLevy(S, e.tribe)) return; spend(S, e); S.tribes[e.tribe].levies.push({ id: e.id, left: party(e.tribe), need: LEVY, done: 0 }); },
  /** What an ally has asked for. */
  plea(S, e) { const t = S.tribes[e.tribe]; if (t?.plea?.k !== 'goods') return; spend(S, e); t.plea = null; t.quiet = 0; t.trust = clamp(t.trust + 8, 0, 100); note(S, 'pleaded', e.tribe); },
};

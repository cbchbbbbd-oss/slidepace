// Words, arrows and fire before a wall. A ring around a town is more than waiting: they shoot from the wall, they send somebody out under a white flag, and he may do the same.
// All of it belongs to sieges that began with this version (v: 2), so that an older story stays word for word the same. What was put to him, and how likely an answer was, stands in the deed itself: it can never turn out differently on the other device.
import { GOODS, REGIONS, TROOPS } from './catalog.js';
import { makes, clamp, sum, luck, knows, totals, note, spend, stock, camp, take, home, fall } from './rules.js'; import { menOf, termsFor } from './sea.js'; import { UNITS, screened } from './army.js'; import { boon } from './tribes.js';

const plain = v => { const k = v < 40 ? 1 : v < 200 ? 5 : 10; return Math.max(1, Math.round(v / k) * k); }, lvOf = q => REGIONS[q.region].v.lv, per = lv => 1.35 ** lv;
export const isNew = s => s?.v === 2;

// MARK: the bowmen on the wall
/** How many bows a place of this size has on its wall. */
export const wallBows = lv => [0, 0, 2, 5, 9, 14, 20, 20][Math.min(7, lv)];
export const bowmen = men => sum(men, p => ['archer', 'marksman', 'ridebow'].includes(p.trade) ? 1 : 0);
/** How much their wall still shoots: 1 = as on the first day. */
export const shooting = q => isNew(q.siege) ? wallBows(lvOf(q)) ? q.siege.bows : 0 : 0;

// MARK: fire
export const FIRES = [null, ['Burning oil', 'زيت مشتعل'], ['Naphtha', 'نفط'], ['Greek fire', 'النار الإغريقية']];
/** How far his fire has come: oil from his own presses, the art of the siege, and men who know naphtha or the tribe that lives with fire. */
export const fireLevel = (S, men) => !knows(S, 'olives') ? 0 : 1 + (knows(S, 'siegecraft') ? 1 : 0) + (boon(S, 'nar') || men.some(p => p.from === 'nar') || sum(men, p => p.unit === 'naphtha' ? 1 : 0) >= 2 ? 1 : 0);
export const throwersOf = (s, men) => s.engines + 0.6 * sum(men, p => p.trade === 'catapult' ? 1 : 0);
/** The fire that flies just now, 0 when he throws stones. */
export const burning = (S, q, men = menOf(S, q)) => q.siege?.works.fire === true && q.siege.shot !== 'stone' && throwersOf(q.siege, men) > 0 ? fireLevel(S, men) : 0;

// MARK: how badly they need peace
/** 0..1: hunger, holes in the wall, what stands before it, who still dares to look over it. */
export const press = (S, q) => { const s = q.siege; return clamp(termsFor(S, q) + 0.10 * (1 - (s.bows ?? 1)) + 0.08 * (s.shame ?? 0) + 0.14 * (s.burnt ?? 0), 0.01, 0.96); };
/** Would they say yes to what he asks? */
export const willing = (S, q, ask) => { const p = press(S, q); return ask === 'keys' ? p : ask === 'tribute' ? clamp(p * 1.25 + 0.06, 0.03, 0.96) : clamp(p * 1.5 + 0.14, 0.06, 0.97); };
/** What a word is worth: the keys of the town, so much a day for two weeks, or a chest at once and everybody goes home. */
export function offerOf(S, q, kind) {
  const r = REGIONS[q.region], lv = r.v.lv, L = S.regions.get(q.region), less = 0.6 ** (L.paid ?? 0), o = { kind }; if (kind === 'tribute') { o.c = Math.max(1, Math.round(3 * per(lv) * less)); o.d = 14; }
  if (kind === 'ransom') { o.c = plain(28 * per(lv) * (0.7 + press(S, q)) * less); const l = Object.keys({ ...makes(S, q.region).gift, ...makes(S, q.region).more }).filter(g => GOODS[g]).slice(0, 2); o.g = Object.fromEntries(l.map(g => [g, Math.max(2, Math.round(5 * lv * less))])); } return o; }
export const LADDER = ['ransom', 'tribute', 'keys'];

/** What an hour of study does to the wall and to those behind it. */
export function pressed(S, q, h, was) {
  const s = q.siege, L = S.regions.get(q.region), men = menOf(S, q), W = wallBows(lvOf(q)), throwers = throwersOf(s, men), fire = burning(S, q, men), screen = screened(S, q, men);
  if (W) { const push = (bowmen(men) + 3 * throwers + (s.works.tower === true ? 5 : 0)) / (W * 1.6) * (fire ? 1.5 : 1); s.bows = clamp(s.bows + h * (0.008 * s.walls / 100 - 0.020 * push), 0, 1); }
  if (fire) { s.food = Math.max(0, s.food - s.food0 * 0.0016 * throwers * fire * h); s.burnt = clamp(s.burnt + 0.004 * throwers * fire * h, 0, 1); }
  for (let d = Math.floor(was / 24) + 1; d <= Math.floor(s.h / 24); d++) { const key = q.id + 'w' + d, now = menOf(S, q); if (W && s.bows > 0.15 && now.length) { const share = 0.06 * s.bows * Math.min(1, W / Math.max(6, now.length)) * (screen ? 0.4 : 1) * (s.works.ring === true ? 0.7 : 1), l = now.filter(p => luck(key, p.id) < share); if (l.length) { const x = fall(S, l, key + 'x', 1); note(S, 'arrows', q.region, x.dead.length, x.sore); } } if (fire && luck(key, 'blaze') < 0.16 * fire) { s.food *= 0.88; s.burnt = clamp(s.burnt + 0.08, 0, 1); note(S, 'blaze', q.region); } }
  // the white flag: they come out when they need it, not when it suits him
  if (s.offer && s.h >= s.offer.till) { s.offer = null; s.next = s.h + 10; note(S, 'envoygone', q.region); }
  if (!s.offer && s.h >= s.next) { s.next = s.h + 12; const p = press(S, q); if (luck(q.id, 'env', s.env) < 0.22 + p * 0.9) { s.offer = { ...offerOf(S, q, p > 0.6 ? 'keys' : p > 0.32 ? 'tribute' : 'ransom'), n: s.env, till: s.h + 14 }; note(S, 'envoy', q.region, s.offer.kind); } s.env++; }
  void L;
}
/** Both have given their hand. */
function agreed(S, q, o) {
  const L = S.regions.get(q.region), burnt = q.siege.burnt ?? 0; if (o.kind === 'keys') { take(S, q, L, { yielded: 1, terms: 1 }); L.loyal = Math.max(L.loyal, Math.round(70 - 26 * burnt)); return; }
  if (o.kind === 'ransom') { S.purse += o.c; for (const [g, n] of Object.entries(o.g ?? {})) if (GOODS[g]) { S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } } else L.trib = { c: o.c, d: o.d ?? 14 };
  L.paid = (L.paid ?? 0) + 1; L.word = S.h + 7 * 24; S.mood = clamp(S.mood + 4, 5, 100); S.sum = null; note(S, o.kind === 'ransom' ? 'ransomed' : 'tributed', q.region, o.c); q.siege = null; home(S, q); }
/** He gave his word to leave a place alone, and stands before it again. */
export function wordKept(S, id) { const L = S.regions.get(id); if (!L || !(L.word > S.h)) return true; L.word = 0; L.trib = null; S.mood = clamp(S.mood - 8, 5, 100); note(S, 'wordbroken', id); return false; }
/** Every morning: what they promised. */
export function tributes(S) { for (const [id, L] of S.regions) if (L.trib) { if (L.own) { L.trib = null; continue; } S.purse += L.trib.c; if (--L.trib.d <= 0) { L.trib = null; note(S, 'tribend', id); } } }

// MARK: one against one
/** Who steps forward: whoever has stood most battles, a knight before anybody else. */
export const champion = (S, men) => men.slice().sort((a, b) => (b.xp ?? 0) + (b.trade === 'knight' ? 3 : 0) - (a.xp ?? 0) - (a.trade === 'knight' ? 3 : 0) || (a.id < b.id ? -1 : 1)).find(p => TROOPS[p.trade] && p.trade !== 'catapult' && !['archer', 'marksman'].includes(p.trade) && !(p.unit && UNITS[p.unit]?.br === 'eng')) ?? null;
export const duelFor = (S, q, p) => clamp(0.46 + 0.06 * Math.min(6, p.xp ?? 0) + (p.trade === 'knight' ? 0.14 : p.trade === 'sword' ? 0.05 : p.trade === 'club' ? -0.08 : 0) - 0.03 * (lvOf(q) - 2), 0.12, 0.9);

// MARK: when they lie before his own town
/** What the leader outside wants: money when he is sure of himself, a quiet way home when he is not. The camp has to stand first. */
export function theirWord(S) { const q = S.raid; if (!q || q.heard) return null; const T = totals(S), k = q.power / Math.max(1, T.def); return k > 0.8 ? { kind: 'pay', c: plain(q.power * 0.55) } : { kind: 'leave', c: plain(q.power * 0.16) }; }
/** Would he pack his tents for a good word? */
export const leaves = S => { const q = S.raid, T = totals(S); return q ? clamp(0.62 * (T.def * (1 + 0.012 * (q.arch ?? 0)) / Math.max(1, q.power) - 0.55), 0.03, 0.88) : 0; };
/** Archers at home who can stand on a wall or a tower, and whether there is one. */
export const ready = S => { const l = [...S.things.values()].filter(t => !t.site && ['wall', 'ironwall', 'gate', 'tower', 'palisade'].includes(t.kind)); return { walls: l.length, men: Math.min(14, sum(S.people.values(), p => ['archer', 'marksman'].includes(p.trade) && !p.trip && !(p.isle) && !(p.sore > S.h) ? 1 : 0)) }; };
/** How much stronger the town is with them up there. */
export const onWalls = q => 1 + 0.014 * Math.min(14, q.arch ?? 0);

const lying = (S, id) => S.trips.find(x => x.id === id && x.siege && !x.back && isNew(x.siege));
export const PARLEY = {
  /** He answers their envoy. e.o: what lay on the table. */
  parley(S, e) { const q = lying(S, e.trip), o = e.o; if (!q || !o || !LADDER.includes(o.kind)) return; const s = q.siege; if (s.done?.includes(o.n)) return; s.env = Math.max(s.env, (o.n ?? 0) + 1); s.next = Math.max(s.next, s.h + 16); s.offer = null;
    if (e.say === 'yes') { (s.done ??= []).push(o.n); agreed(S, q, o); } else if (e.say === 'more' && !o.more && luck(q.id, 'more', o.n) < (e.p ?? 0)) { const up = o.kind === 'ransom' ? { ...o, c: Math.round(o.c * 1.5) } : o.kind === 'tribute' ? { ...o, c: Math.round(o.c * 1.4) } : o; s.offer = { ...up, more: 1, till: s.h + 14 }; note(S, 'envoymore', q.region); } else { (s.done ??= []).push(o.n); note(S, e.say === 'more' ? 'envoyhurt' : 'envoysent', q.region); } },
  /** He sends somebody to the gate. e.p: how likely it was, as it stood on the page. */
  demand(S, e) { const q = lying(S, e.trip); if (!q || !LADDER.includes(e.ask)) return; const s = q.siege, n = s.told = (s.told ?? 0) + 1, o = { ...offerOf(S, q, e.ask), ...(e.o ?? {}), kind: e.ask }; s.asked = s.h + 12; if (luck(q.id, 'ask', n) < (e.p ?? 0)) return agreed(S, q, o); const i = LADDER.indexOf(e.ask); if (i > 0 && luck(q.id, 'less', n) < 0.55) { s.offer = { ...offerOf(S, q, LADDER[i - 1]), n: s.env++, till: s.h + 14 }; note(S, 'counter', q.region, s.offer.kind); } else note(S, 'noterms', q.region); },
  /** Stones or fire. Fire is quicker, and he will rule over what it leaves. */
  shot(S, e) { const q = lying(S, e.trip); if (q) q.siege.shot = e.how === 'stone' ? 'stone' : 'fire'; },
  /** One of his and one of theirs, between the lines. Once. */
  duel(S, e) { const q = lying(S, e.trip), p = S.people.get(e.id), L = q && S.regions.get(q.region); if (!q || !p || q.siege.duel || !q.men.includes(p.id)) return; const s = q.siege, won = luck(q.id, 'duel') < (e.p ?? 0); s.duel = won ? 'won' : 'lost'; s.shame = won ? 1 : -1; if (won) { p.xp = (p.xp ?? 0) + 2; L.p = Math.round(L.p * 0.95); s.bows = (s.bows ?? 0) * 0.75; S.mood = clamp(S.mood + 2, 5, 100); note(S, 'duelwon', q.region, p.id); } else { S.mood = clamp(S.mood - 2, 5, 100); note(S, 'duellost', q.region, p.id); fall(S, [p], q.id + 'duelx', 1); } S.sum = null; },
  /** The leader before his own gate. */
  raidtalk(S, e) { const q = S.raid; if (!q || q.id !== e.id) return; const go = () => { S.raid = null; S.sum = null; }; if (e.how === 'ask') { if (q.asked) return; q.asked = true; if (luck(q.id, 'ask') < (e.p ?? 0)) { S.mood = clamp(S.mood + 4, 5, 100); note(S, 'raidgone', q.who); go(); } else note(S, 'raidstays', q.who); return; }
    if (q.heard) return; if (e.how === 'no') { q.heard = true; return; } if (e.kind === 'pay') { spend(S, { c: e.c }); S.spent -= e.c ?? 0; S.mood = clamp(S.mood - 3, 5, 100); note(S, 'raidpaid', q.who, e.c); } else { S.purse += e.c ?? 0; S.mood = clamp(S.mood + 2, 5, 100); note(S, 'raidleft', q.who, e.c); } go(); },
  /** The bowmen go up. */
  archers(S, e) { const q = S.raid; if (q && q.id === e.id) { q.arch = clamp(Math.round(e.n ?? 0), 0, 14); S.sum = null; } },
};

// What the people of the kingdom earn while he studies. Since the day of this reform nobody is paid for waiting: every minute at the desk is a minute in the workshops, and each trade brings in what it is worth.
// A deed of its own (`earn`) begins it, so a kingdom of before is paid to the last coin as it was. No clock, no chance: only recorded study, the people and their houses.
import * as Q from './rules.js';
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

/** Coins for an hour of study, by the weight of the work. */
export const CLASSES = { odd: 0.025, simple: 0.07, craft: 0.115, skilled: 0.165, high: 0.24 };
const OF = { odd: ['villager', 'builder', 'player'], simple: ['farmer', 'gardener', 'herder', 'fisher'], craft: ['hunter', 'woodcutter', 'mason', 'miner', 'carpenter', 'baker', 'potter', 'tanner', 'weaver', 'smoker'], skilled: ['smith', 'bowyer', 'saddler', 'presser', 'merchant'], high: ['healer', 'scholar'] };
export const classOf = Object.fromEntries(Object.entries(OF).flatMap(([c, l]) => l.map(k => [k, c])));
/** Hours at work, counted in his study, after which somebody is worth more: apprentice, journeyman, master, old hand. */
export const CRAFT = [[0, 1], [25, 1.15], [90, 1.3], [250, 1.5]];
export const craftOf = p => { let n = 0; while (n + 1 < CRAFT.length && (p.worked ?? 0) >= CRAFT[n + 1][0] * 60) n++; return n; };
export const reformed = S => S.earn !== undefined;

/** His own usual day, in hours: the two weeks before, whatever he did in them. Before there are three days to go by, four hours. */
export function usual(W, n) { let s = 0, k = 0, had = false; for (let i = 14; i > 0; i--) { const d = W.days.get(n - i); if (d) had = true; if (had) { k++; s += d?.s ?? 0; } } return k < 3 ? 4 : clamp(s / 3600 / k, 1.25, 8); }
/** Whoever has little time gets more out of an hour, and whoever sits all day does not finish in two months. More study always brings more. */
export const suit = u => (4 / u) ** 0.7;
/** The part of the minutes from `a` to `b` of a day that counts in full: up to one and a half of his usual days, afterwards half. */
export const fullOf = (a, b, u) => { const top = u * 90, cut = (x, y) => Math.max(0, y - x); return cut(Math.min(a, top), Math.min(b, top)) + 0.5 * cut(Math.max(a, top), Math.max(b, top)); };

/** Who works where, worked out once after every change: [person, house or null, worth without skill]. */
const crew = (S, T) => T.crew7 ??= (() => { const l = [], job = new Map(); for (const j of T.jobs) if (j.k >= 0.3) for (let i = 0; i < Math.min(j.n, j.who.length); i++) job.set(j.who[i].id, j); for (const p of S.people.values()) { const c = classOf[p.trade], j = job.get(p.id); if (c && !p.trip && !p.isle) l.push([p, j ? j.t.id : null, j ? CLASSES[c] * (1 + 0.22 * ((j.t.site ? j.t.level - 1 : j.t.level) - 1)) * j.k : CLASSES.odd]); } l.k = (60 / Math.max(8, job.size)) ** 0.4; return l; })();
/** What lies on everybody's pay alike: content people, the mint, the taxes; and in a small place every hand counts for more than in a large one. */
const worth = (S, l) => (0.55 + 0.55 * S.mood / 100) * (Q.knows(S, 'mint') ? 1.25 : 1) * (1 + 0.1 * Q.grade(S, 'gold')) * Q.law(S, 'tax', 'pay') * Q.law(S, 'watch', 'pay') * l.k;
/** What everybody brings in for an hour of study: { all, by: trade -> [people, coins], at: house -> coins, each: person -> coins }. */
export function harvest(S, T = Q.totals(S)) { const l = crew(S, T), k = worth(S, l), by = {}, at = {}, each = new Map(); let all = 0; for (const [p, w, c] of l) { const v = c * k * (w ? CRAFT[craftOf(p)][1] : 1), b = by[p.trade] ??= [0, 0]; all += v; each.set(p.id, v); b[0]++; b[1] += v; if (w) at[w] = (at[w] ?? 0) + v; } return { all, by, at, each }; }
/** Minutes of study on day n, of which `had` lay before: the workshops run as long, and what they made is his at once. */
export function toil(S, m, W, n, had) {
  if (!reformed(S) || !(m > 0)) return; const u = usual(W, n), l = crew(S, Q.totals(S)), h = fullOf(had, had + m, u) / 60 * suit(u) * worth(S, l), E = S.earn; let d = E.days.at(-1); if (d?.n !== n) { d = { n, m: 0, all: 0, by: {}, at: {} }; E.days.push(d); if (E.days.length > 15) E.days.shift(); }
  let all = 0; for (const [p, w, c] of l) { const v = c * h * (w ? CRAFT[craftOf(p)][1] : 1); all += v; d.by[p.trade] = (d.by[p.trade] ?? 0) + v; if (w) { d.at[w] = (d.at[w] ?? 0) + v; p.worked = (p.worked ?? 0) + m; } } d.m += m; d.all += all; E.all += all; S.purse += all;
}
/** What a usual day of his brings, for the pages: coins a day for so many coins an hour. */
export const perDay = (W, n, v) => { const u = usual(W, n); return v * u * suit(u); };

/** Large things have become cheaper: above a thousand coins the price climbs more gently. */
export const gentle = (S, c) => reformed(S) && c > 1000 ? 1000 * (c / 1000) ** 0.8 : c;

export const EARN = { earn(S) { if (!S.founded || reformed(S)) return; S.earn = { h: S.h, all: 0, days: [] }; Q.note(S, 'earn'); } };

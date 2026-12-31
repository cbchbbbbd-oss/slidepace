// One party on the road. The first accepted departure opens the treasure house.
// Add EXPEDITION to ACT and call expedition(S, m) with the same study minutes as field.
import { TROOPS } from './catalog.js';
import { clamp, keyOf, luck, note, spend, stock, totals } from './rules.js';
import { EXPEDITIONS, TREASURES, SETS } from './expeditionwords.js';

const route = id => EXPEDITIONS.find(x => x.id === id);
const tradeOf = p => TROOPS[p.trade] ? 'soldier' : p.trade;
const withoutWorkplace = new Set(['builder', 'scout', 'player']);
export const available = S => [...S.people.values()].filter(p => !p.trip && !p.isle && (p.sore ?? 0) <= S.h);
export const gift = (S, k) => S.expedition?.fx[k] ?? 1;
/** One extra bundle may go with them. It helps all the way, even when the stores at home run out. */
export const supplies = x => [...new Set(x.letters.flatMap(l => l.choices.map(c => c.good)))];
export function provisions(S, x, n, good) {
  const c = (x.need / 15 + n * 2) * gift(S, 'coins'), g = { grain: n * x.need / 60 * gift(S, 'grain') };
  if (good) g[good] = 1; return { c, g };
}
/** They can go back for a second look, or try again after turning back. */
export function locked(S, id) {
  const x = route(id); if (!x) return ['none'];
  const prev = EXPEDITIONS[EXPEDITIONS.indexOf(x) - 1];
  if (prev && !S.expedition?.done.has(prev.id)) return ['first', prev.id];
  if (S.studied < x.hours * 60 - 1e-6) return ['study', x.hours];
  if (![...S.people.values()].some(p => tradeOf(p) === x.trade)) return ['trade', x.trade];
  return null;
}
export function lackExpedition(S, id, men, good) {
  const why = locked(S, id); if (why) return why;
  const x = route(id); if (S.expedition?.away) return ['away'];
  if (!Array.isArray(men) || men.length < 4 || men.length > 10 || new Set(men).size !== men.length) return ['men'];
  const l = available(S).filter(p => men.includes(p.id)); if (l.length !== men.length) return ['men'];
  if (!l.some(p => tradeOf(p) === x.trade)) return ['trade', x.trade];
  if (good != null && !supplies(x).includes(good)) return ['goods', good];
  const { c, g } = provisions(S, x, men.length, good); if (S.purse < c) return ['coins', c];
  for (const [k, n] of Object.entries(g)) if (stock(S, k) < n) return ['goods', k, n];
  return null;
}

// MARK: letters
/** A third, two thirds, and at landfall. Study while they wait does not count towards the next leg. */
export function expedition(S, m) {
  const t = S.expedition?.away; if (!t || t.wait || !(m > 0)) return;
  const stop = t.need * (t.i + 1) / 3; t.done += m;
  if (t.done >= stop - 1e-6) { t.done = stop; t.wait = true; note(S, 'expLetter', t.to, t.i); }
}
/** The number on the letter is the very number used when he answers. */
export function letter(S) {
  const t = S.expedition?.away; if (!t?.wait) return null;
  const x = route(t.to), l = x.letters[t.i];
  const choices = l.choices.map(c => {
    const hands = t.crew.filter(p => p.trade === c.trade).length, packed = t.good === c.good;
    const chance = Math.round(clamp((25 + t.morale / 4 + 22 * Math.min(2, hands) + (packed ? 18 : 0)) * gift(S, x.family), 5, 98));
    return { ...c, hands, packed, chance };
  });
  return { trip: t.id, i: t.i, d: l.d, choices };
}
function home(S, t) {
  const E = S.expedition, x = route(t.to), back = !t.morale;
  const finds = back ? x.finds.slice(0, 1) : x.finds.slice();
  for (const id of finds) E.found.add(id);
  if (!back) E.done.add(t.to);
  const ill = [], sick = t.answers.filter(a => !a.ok).length;
  for (const q of t.crew) {
    const p = S.people.get(q.id); if (!p || p.trip !== t.id) continue;
    p.trip = null;
    if (withoutWorkplace.has(q.trade) && p.trade === 'villager') p.trade = q.trade;
    if (q.work && !p.work && p.trade === q.trade && totals(S).jobs.some(j => j.t.id === q.work && j.who.length < j.n)) { p.work = q.work; S.sum = null; }
    if (ill.length < Math.min(2, sick)) { p.sore = S.h + 6; ill.push(p.id); }
  }
  E.last = { id: t.id, to: t.to, answers: t.answers, morale: t.morale, back, finds, ill };
  E.away = null; S.sum = null; note(S, back ? 'expBack' : 'expHome', t.to, finds, ill);
}

export const EXPEDITION = {
  embark(S, e) {
    const id = keyOf(e); if (!id || lackExpedition(S, e.to, e.men, e.good)) return;
    const E = S.expedition ??= { away: null, last: null, done: new Set(), found: new Set(), shown: new Set(), fx: {} };
    const x = route(e.to); spend(S, provisions(S, x, e.men.length, e.good));
    const crew = e.men.map(k => {
      const p = S.people.get(k), q = { id: k, trade: tradeOf(p), work: p.work };
      // These three work without a workplace. Keep their jobs on the roll until they return.
      if (withoutWorkplace.has(p.trade)) p.trade = 'villager';
      p.trip = id; p.work = null; return q;
    });
    E.away = { id, to: e.to, crew, good: e.good ?? null, need: x.need, done: 0, morale: 70, i: 0, wait: false, answers: [] };
    S.sum = null; note(S, 'embark', e.to);
  },
  replyExpedition(S, e) {
    const l = letter(S); if (!l || e.trip !== l.trip || e.i !== l.i || !Number.isInteger(e.choice)) return;
    const c = l.choices[e.choice]; if (!c) return;
    const t = S.expedition.away, ok = luck('expedition', t.id, t.to, t.i, e.choice) * 100 < c.chance;
    t.answers.push({ choice: e.choice, chance: c.chance, ok }); t.morale = clamp(t.morale + (ok ? 15 : -35), 0, 100);
    t.i++; t.wait = false; note(S, 'expReply', t.to, e.i, ok, t.morale);
    if (!t.morale || t.i === route(t.to).letters.length) home(S, t);
  },
  exhibit(S, e) {
    const E = S.expedition; if (!E?.found.has(e.item) || E.shown.has(e.item)) return;
    const x = TREASURES.find(q => q.id === e.item); E.shown.add(x.id); note(S, 'exhibit', x.id);
    if (TREASURES.every(q => q.set !== x.set || E.shown.has(q.id))) { Object.assign(E.fx, SETS[x.set].fx); note(S, 'expSet', x.set); }
  },
};

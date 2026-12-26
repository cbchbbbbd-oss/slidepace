// How studying goes in the hours after a coffee, compared with the same hours on days without one. (The iPad's: SlidePace/Model/CoffeeInsights.swift)
import { Store } from './store.js'; import { clock, ms, dayOf, addDays, hour, HOUR, MIN } from './time.js'; import { sum } from './records.js';
const WINDOW = 3 * HOUR, LEAST = 5, slotOf = h => h >= 5 && h < 12 ? 'morning' : h >= 12 && h < 17 ? 'afternoon' : h >= 17 && h < 21 ? 'evening' : 'night', change = (after, base) => base > 60 ? (after - base) / base : null;
const more = {
  /** Study seconds between two moments; the time of a session is spread evenly over it. */
  studyBetween(a, b) { let n = 0; for (const s of this.sessions) { if (s._s >= b) continue; const e = Math.max(s._e, s._s + 1000); if (e <= a) continue; const wall = (e - s._s) / 1000; n += Math.min(s.activeSeconds, wall) * (Math.min(e, b) - Math.max(s._s, a)) / 1000 / wall; } return n; },
  /** The cups that still count: one taken back takes the last one of its day. */
  get countedCups() { return this.once('countedCups', () => { const days = new Map(); for (const c of this.coffee) { const d = dayOf(ms(c.date)); if (!days.has(d)) days.set(d, []); days.get(d).push(c); } const out = []; for (const l of days.values()) { const plus = l.filter(c => c.delta > 0).map(c => ms(c.date)).sort((a, b) => a - b); out.push(...plus.slice(0, Math.max(0, plus.length - l.filter(c => c.delta < 0).length))); } return out.sort((a, b) => a - b); }); },
  coffeeInsight(now = clock.now(), days = 180) {
    return this.once('coffee' + Math.floor(now / HOUR), () => {
      const since = addDays(dayOf(now), -days), cups = this.countedCups.filter(c => c >= since && c + WINDOW <= now); if (cups.length < LEAST) return null; const wet = new Set(this.countedCups.map(dayOf)), plain = []; for (let d = dayOf(cups[0]); d < dayOf(now); d = addDays(d, 1)) if (!wet.has(d)) plain.push(d);
      const cache = new Map(), base = c => { if (!plain.length) return null; const d = new Date(c), m = d.getHours() * 60 + Math.floor(d.getMinutes() / 30) * 30; if (!cache.has(m)) cache.set(m, sum(plain, p => this.studyBetween(p + m * MIN, p + m * MIN + WINDOW)) / plain.length); return cache.get(m); }, slots = new Map(), afters = [], bases = [], late = [];
      for (const c of cups) { const a = this.studyBetween(c, c + WINDOW), b = base(c), h = hour(c), k = slotOf(h), e = slots.get(k) ?? { n: 0, after: 0, base: 0, baseN: 0 }; afters.push(a); e.n++; e.after += a; if (b !== null) { bases.push(b); e.base += b; e.baseN++; } slots.set(k, e); if (h >= 21 || h < 4) late.push(Math.max(0, (Math.max(c, ...this.sessions.filter(s => s._s >= c - 30 * MIN && s._s < c + 6 * HOUR).map(s => s._e)) - c) / 1000)); }
      const after = sum(afters) / afters.length, baseline = bases.length ? sum(bases) / bases.length : null, list = ['morning', 'afternoon', 'evening', 'night'].filter(k => slots.has(k)).map(k => { const e = slots.get(k), a = e.after / e.n, b = e.baseN ? e.base / e.baseN : null; return { id: k, cups: e.n, after: a, baseline: b, change: change(a, b) }; }), best = list.filter(s => s.cups >= 2 && s.change !== null).sort((a, b) => b.change - a.change)[0] ?? null;
      return { cups: cups.length, after, baseline, change: change(after, baseline), slots: list, best, lateCups: late.length, lateKeepsGoing: late.length ? sum(late) / late.length : null };
    });
  },
  /** A time for each slide that three of four of his slides fit into. */
  calibration(id, least = 8) { const laps = this.sessions.filter(s => s.subjectID === id && s.mode === 'slides').slice(0, 30).flatMap(s => s.laps).filter(x => x >= 3 && x <= 3600).sort((a, b) => a - b); if (laps.length < least) return null; const at = p => { const q = p * (laps.length - 1), a = Math.floor(q), b = Math.ceil(q); return laps[a] + (laps[b] - laps[a]) * (q - a); }; return { typical: at(0.5), suggested: Math.min(3600, Math.max(15, Math.round(at(0.75) / 15) * 15)), slides: laps.length }; },
};
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

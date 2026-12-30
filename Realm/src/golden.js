// The golden week: seven good days, and the whole town lights its lamps. Taken once a day at dawn from the day before, so live and told again it is the same.
import { note, today as day } from './rules.js';
export const WEEK = 7, GIFT = w => Math.min(60, 20 + 2 * w);
/** A good day: everything on its list done, or two hours at the desk. */
export const good = d => !!d && (d.s >= 7200 || (d.s >= 900 && d.q?.[1] > 0 && d.q[0] >= d.q[1]));
/** One day without study only pauses the week, the second one ends it. A day that was begun and not finished leaves it where it is. */
export function goldenDawn(S, W, n) {
  const G = S.gold; if (!G) return; const y = W.days.get(n - 1); if (!y || y.s < 900) { if (++G.idle > 1) G.run = 0; return; }
  G.idle = 0; if (!good(y) || ++G.run < WEEK) return; G.run = 0; G.weeks++; G.day = n; const c = GIFT(G.weeks); S.purse += c; note(S, 'golden', G.weeks, c); }
/** Is the town lit today? */
export const isGolden = S => S.gold?.day !== undefined && S.gold.day === day(S);
/** Good days of the running week, the one that is not over yet with them. */
export const goldenRun = (S, W) => Math.min(WEEK, (S.gold?.run ?? 0) + (good(W.days.get(day(S))) ? 1 : 0));

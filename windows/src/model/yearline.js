// The committees of the year on one line, from the first lecture of each to its exam: where he is in it, and what comes next.
import { dayOf, fromStamp, ms, DAY } from './time.js';
const BACK = 240, AHEAD = 330, MOST = 8, USUAL = 35;
/** [{ id, name, from, to, days (to the exam), share (how much of it is over), now (he studies for it) }], the earliest first. Nothing when there is only one. */
export function yearLine(committees, lessons, current, now) {
  const today = dayOf(now), first = new Map(); for (const p of lessons) if (p.day && !p.dropped) { const d = +fromStamp(p.day); if (!(first.get(p.committeeID) <= d)) first.set(p.committeeID, d); }
  let l = committees.filter(c => c.examDate).map(c => ({ c, to: dayOf(ms(c.examDate)) })).filter(x => x.to >= today - BACK * DAY && x.to <= today + AHEAD * DAY).sort((a, b) => a.to - b.to || (a.c.name < b.c.name ? -1 : 1));
  while (l.length > MOST) { if (l[0].to < today) l.shift(); else l.pop(); } if (l.length < 2) return [];
  let last = null; return l.map(({ c, to }) => { let from = first.get(c.id) ?? last ?? to - USUAL * DAY; if (last !== null && from < last) from = last; if (from >= to) from = to - 7 * DAY; last = to; return { id: c.id, name: c.name, from, to, days: Math.round((to - today) / DAY), share: Math.min(1, Math.max(0, (today - from) / (to - from))), now: c.id === current }; });
}
/** How wide each stands: by its days, but never so narrow that its name is lost. */
export const widths = l => { const w = l.map(x => Math.max(21, (x.to - x.from) / DAY)), all = w.reduce((a, b) => a + b, 0); return w.map(x => x / all); };

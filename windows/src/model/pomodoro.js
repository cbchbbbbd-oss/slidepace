// Study and rest by turns. Only the study counts.
export const Rounds = { rests: [5, 10, 15, 20, 30], most: 12, clampRest: m => Math.min(60, Math.max(1, m)), clampRounds: n => Math.min(12, Math.max(0, n)) };
export const isLast = (p, round) => p.rounds > 0 && round >= p.rounds;
export const whole = p => p.rounds > 0 ? p.focus * p.rounds + p.rest * (p.rounds - 1) : null;
/** The bells ahead (ms), from a round that ends at `studyEnds` or a break that ends at `restEnds`. After `alone` no round begins by itself. */
export function bells(p, { round, studyEnds = null, restEnds = null, alone = Infinity }) {
  const out = []; let r = round, e = studyEnds, o = restEnds;
  while (out.length < 24) {
    if (e !== null) { const d = e; e = null; if (isLast(p, r)) { out.push({ date: d, kind: 'end', round: r }); break; } out.push({ date: d, kind: 'rest', round: r }); o = d + p.rest * 1000; }
    else if (o !== null) { const d = o; o = null; r++; const go = p.goesOn && d < alone; out.push({ date: d, kind: go ? 'study' : 'ready', round: r }); if (!go) break; e = d + p.focus * 1000; } else break;
  }
  return out;
}

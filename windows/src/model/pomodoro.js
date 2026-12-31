// Study and rest by turns. Only the study counts.
export const Rounds = { rests: [5, 10, 15, 20, 30], longs: [15, 20, 30, 45, 60], every: [0, 2, 3, 4, 5, 6], most: 12, clampRest: m => Math.min(60, Math.max(1, m)), clampRounds: n => Math.min(12, Math.max(0, n)) };
export const isLast = (p, round) => p.rounds > 0 && round >= p.rounds;
/** Seconds of rest after this round: every so many rounds a longer one, when he wants that. */
export const restAfter = (p, round) => p.every > 1 && p.longRest > 0 && round % p.every === 0 ? p.longRest : p.rest;
/** How long he studies in this round. Rounds of his own are all alike; on a long journey they follow the places where one can rest (`legs`). */
export const focusOf = (p, round) => p.legs?.[round - 1] ?? p.focus;
/** How many stages of the journey this round goes over: one, unless the plan says more. */
export const stagesOf = (p, round) => p.steps?.[round - 1] ?? 1;
/** The plan as his settings have it. */
export const planOf = (S, minutes) => ({ focus: minutes * 60, rest: S.restMinutes * 60, rounds: S.pomodoroRounds, goesOn: S.pomodoroGoesOn, ...(S.longRestEvery > 1 ? { longRest: (S.longRestMinutes || 30) * 60, every: S.longRestEvery } : {}) });
export const whole = p => { if (!(p.rounds > 0)) return null; let n = focusOf(p, p.rounds); for (let r = 1; r < p.rounds; r++) n += focusOf(p, r) + restAfter(p, r); return n; };
/** The bells ahead (ms), from a round that ends at `studyEnds` or a break that ends at `restEnds`. After `alone` no round begins by itself. */
export function bells(p, { round, studyEnds = null, restEnds = null, alone = Infinity }) {
  const out = []; let r = round, e = studyEnds, o = restEnds;
  while (out.length < 24) {
    if (e !== null) { const d = e; e = null; if (isLast(p, r)) { out.push({ date: d, kind: 'end', round: r }); break; } out.push({ date: d, kind: 'rest', round: r }); o = d + restAfter(p, r) * 1000; }
    else if (o !== null) { const d = o; o = null; r++; const go = p.goesOn && d < alone; out.push({ date: d, kind: go ? 'study' : 'ready', round: r }); if (!go) break; e = d + focusOf(p, r) * 1000; } else break;
  }
  return out;
}

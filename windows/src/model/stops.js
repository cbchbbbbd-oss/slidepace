// Where the time goes when the clock stands still.
import { ms, hour, hourOf, nextHour, clock, DAY } from './time.js';
import { knowsStops, stretches, shownSubject, pauseEnd, readReason, reasons, low, sum } from './records.js';

export function insight(sessions, own) {
  const r = { studied: 0, stopped: 0, stops: [], groups: [], hours: Array(24).fill(0), subjects: [], lost: 0, needed: 0, longestRun: 0, usualRun: null }, by = new Map(), rows = new Map(), runs = [];
  for (const s of sessions) {
    if (!knowsStops(s)) continue; r.studied += s.activeSeconds; if (!rows.has(s.subjectID)) rows.set(s.subjectID, { id: s.subjectID, name: shownSubject(s), studied: 0, stopped: 0, count: 0 }); const row = rows.get(s.subjectID); row.studied += s.activeSeconds;
    for (const p of s.pauses ?? []) {
      r.stops.push({ pause: p, subject: s.subjectID, subjectName: shownSubject(s), file: s.fileName }); r.stopped += p.seconds; row.stopped += p.seconds; row.count++; const q = readReason(p.reason, own), k = q?.id ?? ''; if (!by.has(k)) by.set(k, { reason: q, id: k, seconds: 0, count: 0 }); by.get(k).seconds += p.seconds; by.get(k).count++; if (q) r[q.lost ? 'lost' : 'needed'] += p.seconds;
      for (let t = ms(p.start), e = pauseEnd(p); t < e;) { const n = Math.min(nextHour(t), e); r.hours[hour(t)] += (n - t) / 1000; t = n; }
    }
    for (const x of stretches(s)) { r.longestRun = Math.max(r.longestRun, x.seconds); if (x.stopped && x.seconds >= 60) runs.push(x.seconds); }
  }
  r.stops.sort((a, b) => ms(b.pause.start) - ms(a.pause.start)); r.groups = [...by.values()].sort((a, b) => (!a.reason - !b.reason) || b.seconds - a.seconds); r.subjects = [...rows.values()].sort((a, b) => b.stopped - a.stopped); for (const q of r.subjects) q.perHour = q.studied > 0 ? q.stopped / q.studied * 60 : 0;
  if (runs.length >= 5) { runs.sort((a, b) => a - b); r.usualRun = runs[Math.floor(runs.length / 2)]; }
  r.count = r.stops.length; r.unsaid = Math.max(0, r.stopped - r.lost - r.needed); r.average = r.count ? r.stopped / r.count : 0; r.longest = r.stops.reduce((m, x) => !m || x.pause.seconds > m.pause.seconds ? x : m, null); r.perHour = r.studied > 0 ? r.stopped / r.studied * 60 : 0;
  r.worst = null; if (r.count >= 5 && r.stopped > 0) { let b = [0, -1]; for (let h = 0; h < 24; h++) { const v = r.hours[h] + r.hours[(h + 1) % 24] + r.hours[(h + 2) % 24]; if (v > b[1]) b = [h, v]; } if (b[1] / r.stopped >= 0.4) r.worst = { from: b[0], share: b[1] / r.stopped }; }
  r.goodRound = r.usualRun ? Math.min(90, Math.max(15, Math.floor(r.usualRun / 300) * 5)) : null; return r;
}

/** Minutes such a stop usually takes, until his own are known. */
const TYPICAL = { messages: 3, scrolling: 9, talk: 10, food: 25, coffee: 7, prayer: 12, bathroom: 4, rest: 15, search: 4, ai: 5, errand: 20 }, near = (a, b) => Math.exp(-Math.abs(Math.log(a / Math.max(0.3, b))));
/** All reasons, the likeliest first: what he said before about stops as long as this one, at this time of the day. */
export function likely(seconds, sessions, own, { at = clock.now(), limit } = {}) {
  const m = Math.max(0.3, seconds / 60), h = hour(at), all = reasons(own), score = {}; for (const r of all) score[r.id] = 0.8 * near(m, TYPICAL[r.name] ?? 10);
  for (const s of sessions.slice(0, 300)) for (const p of s.pauses ?? []) { if (!p.reason) continue; const d = Math.abs(hour(ms(p.start)) - h), a = Math.min(d, 24 - d), k = low(p.reason); score[k] = (score[k] ?? 0) + near(m, p.seconds / 60) * (a <= 2 ? 1.4 : 0.6) * Math.pow(0.5, Math.max(0, at - ms(p.start)) / (21 * DAY)); }
  const l = all.map((r, i) => [r, i]).sort((a, b) => (score[b[0].id] ?? 0) - (score[a[0].id] ?? 0) || a[1] - b[1]).map(x => x[0]); return limit ? l.slice(0, limit) : l;
}
/** How long he usually stops for this (null until he did it a few times). */
export function usual(reason, sessions) { const l = []; for (const s of sessions.slice(0, 400)) for (const p of s.pauses ?? []) if (low(p.reason) === reason.id) l.push(p.seconds); if (l.length < 3) return null; l.sort((a, b) => a - b); return l[Math.floor(l.length / 2)]; }
export { sum, hourOf };

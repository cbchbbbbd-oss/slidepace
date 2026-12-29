// What goes to Forest and how: the same trees, to the second, that the iPad would plant for the same study (Engine/ForestSync.swift). So whichever device comes second finds them standing there and plants nothing.
import { sum, low } from './records.js'; import { ms, stamp } from './time.js';

export const MARK = '[SlidePace]', LONGEST = 120 * 60, LEAST = 10;
const shared = (a, b) => Math.max(0, Math.min(a[1], b[1]) - Math.max(a[0], b[0])) / 1000, one = l => [...new Set(l.filter(Boolean))];
/** The studied time as one stretch that ends when the session ended. */
export const spanOf = s => [ms(s.endedAt) - s.activeSeconds * 1000, ms(s.endedAt)];
/** Forest's trees last two hours at most. */
export function chunks(end, seconds) { const out = []; let left = seconds, at = end - seconds * 1000; while (left > 1) { const n = Math.min(LONGEST, left); out.push([at, at + n * 1000]); at += n * 1000; left -= n; } return out; }
const when = x => { const t = Date.parse(x); return Number.isFinite(t) && /(Z|[+-]\d\d:?\d\d)$/.test(x) ? t : Date.parse(String(x).slice(0, 19) + 'Z'); };
export const readPlants = l => (Array.isArray(l) ? l : l?.plants ?? []).map(p => ({ id: p.id, start: when(p.start_time), end: when(p.end_time), ours: String(p.note ?? '').includes(MARK), gone: p.deleted === true })).filter(p => Number.isInteger(p.id) && !p.gone && p.end > p.start);
export const readTags = l => Object.fromEntries((Array.isArray(l) ? l : l?.tags ?? []).filter(x => Number.isInteger(x?.tag_id) && x.deleted !== true).map(x => [x.tag_id, String(x.title ?? '')]));

/** What is still to be planted: every sitting of ten minutes or more, and a day's short ones of a subject once together they are enough. l: sessions of this laptop. */
export function jobsOf(l, { since, planted, least = LEAST, short = true }) {
  const mine = l.filter(s => s.source !== 'forest' && s.source !== 'manual' && !s.withered && ms(s.endedAt) >= since && !planted[s.id] && s.activeSeconds > 0), jobs = [], at = new Map(), long = s => (s.sitting?.seconds ?? s.activeSeconds) >= least * 60;
  for (const s of mine.filter(long).sort((a, b) => ms(a.startedAt) - ms(b.startedAt))) { const id = s.sitting?.id; if (id && at.has(id)) at.get(id).push(s); else { const j = [s]; if (id) at.set(id, j); jobs.push(j); } }
  if (short) { const days = new Map(); for (const s of mine.filter(s => !s.sitting && !long(s)).sort((a, b) => ms(a.endedAt) - ms(b.endedAt))) { const k = low(s.subjectName) + '|' + stamp(ms(s.endedAt)); days.set(k, [...(days.get(k) ?? []), s]); } for (const j of days.values()) if (sum(j, s => s.activeSeconds) >= least * 60) jobs.push(j); }
  return jobs.sort((a, b) => ms(a[0].startedAt) - ms(b[0].startedAt));
}
/** Where to look in Forest before anything is planted. */
export const lookFrom = jobs => Math.min(...jobs.flat().map(s => spanOf(s)[0])) - 3 * 36e5;
/** For one job: the trees that stand there for it already, and the ones to plant. */
export function plan(job, plants, tags) {
  const last = job.at(-1), seconds = sum(job, s => s.activeSeconds), end = ms(last.endedAt);
  // he had Forest itself running at the same time: that is the same hour of study
  if (job.length === 1 || last.sitting) { const me = [end - seconds * 1000, end], grown = plants.filter(p => !p.ours && shared([p.start, p.end], me) > 0); if (sum(grown, p => shared([p.start, p.end], me)) >= seconds * 0.5) return { have: grown.map(p => p.id), send: [] }; }
  const by = new Map(); for (const s of job) by.set(s.subjectName, (by.get(s.subjectName) ?? 0) + s.activeSeconds); const main = [...by].reduce((a, b) => b[1] > a[1] ? b : a)[0], tag = +(Object.entries(tags).find(([, n]) => low(n) === low(main))?.[0] ?? 0), files = one(job.map(s => s.fileName)), note = `${MARK} ${one(job.map(s => s.subjectName)).join(' + ')}${files.length ? ' – ' + files.join(', ') : ''}`;
  const have = [], send = []; for (const [a, b] of chunks(end, seconds)) { const old = plants.find(p => p.ours && Math.abs(p.start - a) < 2000); if (old) have.push(old.id); else send.push({ start_time: new Date(a).toISOString(), end_time: new Date(b).toISOString(), updated_at: new Date(b + 1000).toISOString(), note, tag, tree_type_gid: 114, is_success: true, trees: [{ is_dead: false, phase: 4, tree_type: 114 }] }); }
  return { have, send };
}

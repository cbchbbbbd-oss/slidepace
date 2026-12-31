// The records, exactly as the iPad app keeps them. A session is never changed once it is saved.
import { ms, iso, hourOf, nextHour, dayOf, addDays, uuid, hhmm } from './time.js';
import { t, f, line, Fmt } from './lang.js';

export const GENERAL = '5C1DE9AC-0000-4000-8000-000000000001', GENERAL_NAME = 'General study';
export const same = (a, b) => String(a ?? '').localeCompare(String(b ?? ''), 'en', { sensitivity: 'accent' }) === 0;
const low = s => String(s ?? '').toLowerCase(), sum = (l, k = x => x) => l.reduce((n, x) => n + k(x), 0);
const add = l => l.length ? sum(l) : null, has = x => x !== null && x !== undefined;

export const PALETTE = ['#5C6BF2', '#0DA399', '#F27059', '#ED9E1A', '#9961EB', '#38AD57', '#EB528C', '#2994ED', '#A8714A', '#8A9E26', '#7486A8', '#C250CC'], MANY = PALETTE.length;
export const color = i => PALETTE[(((i ?? 0) % MANY) + MANY) % MANY];
/** For a new subject: the colour that is worn least. */
export const freeColor = subjects => { const n = PALETTE.map(() => 0); for (const s of subjects) if (s.id !== GENERAL) n[(((s.colorIndex ?? 0) % MANY) + MANY) % MANY] += s.archived ? 1 : 100; return n.indexOf(Math.min(...n)); };
export const HEAT = ['#2EA043', '#E5484D', '#3E63DD', '#8E4EC6', '#F76B15', '#12A594', '#D6409F', '#0090FF'];

export const Countdown = { step: 5, min: 5, max: 180, presets: [25, 45, 60, 90, 120, 180], clamp: m => Math.min(180, Math.max(5, Math.round(m / 5) * 5)), covering: s => Countdown.clamp(Math.ceil(s / 300) * 5) };
export const clampTarget = s => Math.min(3600, Math.max(15, Math.trunc(s / 15) * 15));

export const newSubject = (name, colorIndex, secondsPerSlide = 300, o = {}) => ({ id: uuid(), name: name.trim(), colorIndex, secondsPerSlide: clampTarget(secondsPerSlide), createdAt: iso(Date.now()), archived: false, preferredMode: 'slides', ...o });

// MARK: files of a session

/** One file: { name, pages?, done?, finished, subject?, subjectName?, seconds? } */
export const part = (name, o = {}) => { const p = { name, finished: false }; for (const k of ['pages', 'done', 'finished', 'subject', 'subjectName', 'seconds', 'again']) if (has(o[k])) p[k] = o[k]; return p; };
/** A file that is gone through once more stands beside its first time: finishing it and going over it are two things. */
export const partID = p => (p.subject ?? '') + low(p.name) + (p.again ? '|again' : '');
/** The method that says "this was revision". It is written on the record by itself. */
export const AGAIN = 'revision';
export const isAgain = s => !!s.method && String(s.method).split(',').some(x => x.trim() === AGAIN);
const asAgain = s => { if (!isAgain(s)) s.method = s.method ? s.method + ',' + AGAIN : AGAIN; return s; };
export const partsTitle = l => l.map(p => p.name).filter(Boolean).join(' + ');
export const partsPages = l => add(l.map(p => p.pages).filter(has));
export const partsDone = l => add(l.map(p => p.done).filter(has));

// MARK: a session

export const start = s => s._s ?? ms(s.startedAt), end = s => s._e ?? ms(s.endedAt ?? s.startedAt);
/** Remembers the moments as numbers, unseen by JSON. */
export function wake(s) { for (const [k, v] of [['_s', ms(s.startedAt)], ['_e', ms(s.endedAt ?? s.startedAt)]]) Object.defineProperty(s, k, { value: v, enumerable: false, configurable: true, writable: true }); s.laps = s.laps || []; s.mode = ['slides', 'stopwatch', 'countdown'].includes(s.mode) ? s.mode : 'slides'; s.fileName = s.fileName || ''; s.subjectName = s.subjectName || ''; s.source = s.source || 'app'; s.targetSeconds = s.targetSeconds ?? 300; s.activeSeconds = s.activeSeconds || 0; s.note = s.note || ''; return s; }

export const finishedCountdown = s => s.mode === 'countdown' && s.activeSeconds >= s.targetSeconds - 1;
/** A countdown stopped before the bell: its time counts everywhere, but it earns no awards. */
export const stoppedEarly = s => s.mode === 'countdown' && !finishedCountdown(s);
export const earns = s => !stoppedEarly(s);
export const finishedLength = s => finishedCountdown(s) ? s.sitting?.target ?? s.targetSeconds : null;
export const sittingID = s => s.sitting?.id ?? s.id;
export const slides = s => s.laps.length;
export const pagesForPace = s => s.pagesDone ?? (s.mode === 'slides' && s.laps.length ? s.laps.length : null);
export const shownSubject = s => s.subjectID === GENERAL ? t(GENERAL_NAME) : s.subjectName;
export const fileNames = s => s.parts ? s.parts.map(p => p.name).filter(Boolean) : s.fileName ? [s.fileName] : [];
export const pausedSeconds = s => sum(s.pauses ?? [], p => p.seconds);
export const pauseEnd = p => ms(p.start) + p.seconds * 1000;

/** A session file by file. Measured by the clock, or shared out by the slides, or evenly. */
export function shares(s) {
  const l = s.parts; if (!l || !l.length) return [{ name: s.fileName, seconds: s.activeSeconds, pages: pagesForPace(s) }];
  if (l.every(p => has(p.seconds))) { const all = sum(l, p => p.seconds), k = all > 0 ? s.activeSeconds / all : 0; return l.map(p => ({ name: p.name, seconds: p.seconds * k, pages: p.done > 0 ? p.done : null })); }
  if (l.length === 1) return [{ name: l[0].name, seconds: s.activeSeconds, pages: l[0].done ?? pagesForPace(s) }];
  const known = l.map(p => p.done).filter(d => d > 0), usual = known.length ? sum(known) / known.length : 1, w = l.map(p => p.done ?? usual), all = sum(w);
  return l.map((p, i) => ({ name: p.name, seconds: s.activeSeconds * (all > 0 ? w[i] / all : 1 / l.length), pages: p.done > 0 ? p.done : null }));
}
export const share = (s, name) => !s.parts ? (same(s.fileName, name) ? { name: s.fileName, seconds: s.activeSeconds, pages: pagesForPace(s) } : null) : shares(s).find(x => same(x.name, name)) ?? null;

/** What he said about a record after it was written down stands beside it: `about` names the record, and its slides are the ones that came on top. */
export function withWords(sessions) {
  const words = new Map(); for (const s of sessions) if (s.about) { if (!words.has(s.about)) words.set(s.about, []); words.get(s.about).push(s); } if (!words.size) return sessions;
  return sessions.filter(s => !s.about).map(s => { const l = words.get(s.id); if (!l) return s; const q = Object.create(s, { pagesDone: { value: Math.max(0, (s.pagesDone ?? 0) + sum(l, w => w.pagesDone ?? 0)), enumerable: true } }); if (s.parts) Object.defineProperty(q, 'parts', { value: s.parts.map(p => { const n = sum(l, w => sum((w.parts ?? []).filter(x => same(x.name, p.name)), x => x.done ?? 0)); return n ? { ...p, done: Math.max(0, (p.done ?? 0) + n) } : p; }), enumerable: true }); return q; });
}

/** The hours it really was on: from start to end, without the stops. */
export function spans(s) {
  const a = start(s), b = end(s); if (!(b > a)) return []; const out = []; let at = a;
  for (const p of [...(s.pauses ?? [])].sort((x, y) => ms(x.start) - ms(y.start))) { const p0 = ms(p.start), p1 = pauseEnd(p); if (!(p1 > at && p0 < b)) continue; const from = Math.max(at, p0); if (from > at) out.push([at, from]); at = Math.min(b, Math.max(at, p1)); }
  if (b > at) out.push([at, b]); return out.length ? out : [[a, b]];
}
/** Hands its study time out over the hours of the clock. */
export function spread(s, take) {
  const l = spans(s), wall = sum(l, x => x[1] - x[0]) / 1000; if (!(wall > 0)) { if (s.activeSeconds > 0) take(hourOf(start(s)), s.activeSeconds); return; }
  const k = Math.min(s.activeSeconds, wall) / wall; let n = 0;
  for (const [a, b] of l) for (let q = a; q < b && n < 3000; n++) { const e = Math.min(nextHour(q), b); take(hourOf(q), (e - q) / 1000 * k); q = e; }
}
export const knowsStops = s => s.source !== 'forest' && s.source !== 'manual' && (has(s.pauses) || (end(s) - start(s)) / 1000 - s.activeSeconds < 15);
/** Study time from one stop to the next, and whether a stop ended it. */
export function stretches(s) { const out = []; let before = 0; for (const p of [...(s.pauses ?? [])].sort((a, b) => a.after - b.after)) { out.push({ seconds: Math.max(0, p.after - before), stopped: true }); before = p.after; } out.push({ seconds: Math.max(0, s.activeSeconds - before), stopped: false }); return out; }

/** Writes down what was said about the files. */
export function fill(s, files) {
  files = files.filter(p => (p.subject ?? s.subjectID) === s.subjectID).map(p => { const q = { ...p }; delete q.subject; delete q.subjectName; return q; }); if (!files.length) return s;
  if (files.every(p => p.again)) asAgain(s); files.forEach(p => delete p.again);
  if (files.length > 1) { s.parts = files; s.fileName = partsTitle(files); s.pagesPlanned = partsPages(files); s.pagesDone = partsDone(files); } else { s.fileName = files[0].name; s.pagesPlanned = files[0].pages ?? s.pagesPlanned ?? null; s.pagesDone = files[0].done ?? s.pagesDone ?? null; }
  return s;
}

/** Cuts a finished sitting into one record for each subject, in the order they were studied. */
export function split(s, legs, said) {
  if (legs.length < 2) { const r = { ...s }; if (legs[0] && !said.length && legs[0].file) r.fileName = legs[0].file; return [fill(r, said)]; }
  let runs = [];
  legs.forEach((l, i) => {
    const last = i === legs.length - 1, to = last ? s.activeSeconds : Math.max(l.from, legs[i + 1].from), fin = last ? s.endedAt : legs[i + 1].startedAt, sec = Math.max(0, to - l.from), r = runs.at(-1);
    if (r && r.subject === l.subject && r.again === !!l.again) { r.to = to; r.end = fin; const q = r.files.find(x => same(x.name, l.file)); if (q) q.seconds += sec; else r.files.push({ name: l.file, seconds: sec }); }
    else runs.push({ subject: l.subject, again: !!l.again, name: l.subjectName, from: l.from, to, start: l.startedAt, end: fin, files: [{ name: l.file, seconds: sec }] });
  });
  // a wrong tap that was put right at once is no study
  const real = runs.filter(r => r.to - r.from >= 5); if (real.length) runs = real;
  const whole = runs.length > 1 ? { id: s.id, seconds: s.activeSeconds, target: s.targetSeconds } : null, bell = finishedCountdown(s);
  return runs.map((r, i) => {
    const x = { ...s, id: i ? uuid() : s.id, subjectID: r.subject, subjectName: r.name, startedAt: r.start, endedAt: r.end, activeSeconds: r.to - r.from }; delete x._s; delete x._e; if (r.again) asAgain(x);
    if (whole) {
      x.sitting = whole; x.targetSeconds = bell ? Math.trunc(x.activeSeconds) : s.mode === 'countdown' ? Math.max(s.targetSeconds, Math.trunc(x.activeSeconds) + 2) : s.targetSeconds; x.expectedSeconds = null;
      let mark = 0; x.laps = s.laps.filter(l => { mark += l; return mark > r.from && mark <= r.to + 0.5; });
    }
    x.note = i === runs.length - 1 ? s.note : '';
    if (s.pauses) x.pauses = s.pauses.filter(p => p.after >= r.from && (p.after < r.to || i === runs.length - 1)).map(p => ({ ...p, after: p.after - r.from }));
    const files = r.files.filter(q => q.seconds >= 1 || r.files.length === 1).map(q => {
      const p = said.find(p => (p.subject ?? s.subjectID) === r.subject && !!p.again === r.again && same(p.name, q.name)), later = runs.slice(i + 1).some(n => n.subject === r.subject && n.again === r.again && n.files.some(z => same(z.name, q.name)));
      return part(q.name, { pages: p?.pages, done: later ? null : p?.done, finished: later ? false : p?.finished ?? false, seconds: q.seconds });
    });
    if (files.length === 1) { delete x.parts; x.fileName = files[0].name; x.pagesPlanned = files[0].pages ?? null; x.pagesDone = files[0].done ?? null; } else { x.parts = files; x.fileName = partsTitle(files); x.pagesPlanned = partsPages(files); x.pagesDone = partsDone(files); }
    return x;
  });
}
/** Ready to be written: nothing empty, whole seconds. */
export const clean = o => { const q = {}; for (const [k, v] of Object.entries(o)) if (v !== null && v !== undefined) q[k] = v; return q; };

// MARK: how, and why not

const METHODS = [['reading', 'Reading', 'book'], ['questions', 'Questions', 'checklist'], ['flashcards', 'Flashcards', 'cards'], ['revision', 'Revision', 'cycle'], ['video', 'Video lecture', 'video'], ['writing', 'Writing notes', 'pencil']];
/** The ways of studying: the app's, and his own (their pictures are named as on the iPad). */
export const ways = own => [...METHODS.map(([name, title, icon]) => ({ name, title: t(title), icon })), ...(own || []).map(w => ({ name: w.name, title: w.name, icon: w.symbol, own: true }))];
export const readWays = (text, own) => String(text ?? '').split(',').map(x => x.trim()).filter(Boolean).map(n => ways(own).find(w => w.name === n) ?? { name: n, title: n, icon: 'tag', own: true });
export const waysText = l => l.length ? l.map(w => w.name).join(',') : null;
export const cleanWay = s => s.replaceAll(',', ' ').trim().slice(0, 32);

const REASONS = [['messages', 'Messages', 'message', true], ['scrolling', 'Scrolling', 'iphone', true], ['talk', 'Talking to someone', 'person.2', true], ['food', 'Eating', 'fork.knife'], ['coffee', 'Coffee or tea', 'cup.and.saucer'], ['prayer', 'Prayer', 'moon.stars'],
  ['bathroom', 'Bathroom', 'shower'], ['rest', 'Tired, a short rest', 'figure.cooldown'], ['search', 'Looking something up', 'magnifyingglass'], ['ai', 'Asking an AI', 'bubble.left.and.text.bubble.right'], ['errand', 'Something at home', 'house']];
export const reasons = own => [...REASONS.map(([name, title, icon, lost]) => ({ name, id: name, title: t(title), icon, lost: !!lost })), ...(own || []).map(r => ({ name: r.name, id: low(r.name), title: r.name, icon: r.symbol, lost: !!r.lost, own: true }))];
export const readReason = (n, own) => !n ? null : reasons(own).find(r => r.name === n) ?? { name: n, id: low(n), title: n, icon: 'tag', lost: false, own: true };

// MARK: plans

export const isDone = p => !!p.doneAt, counts = p => !p.dropped && !p.cancelled;
export const daysToExam = (c, now) => c?.examDate ? Math.round((dayOf(ms(c.examDate)) - dayOf(now)) / 86400e3) : null;
export const jotLine = j => `${hhmm(ms(j.at))} ${j.text}`;
export { low, sum, has, addDays };

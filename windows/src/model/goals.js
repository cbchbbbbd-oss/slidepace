// His goals, and when each of them will really be done.
// Nothing here keeps anything, looks at a clock or asks anybody. The events, the day of today and what is known of his studying go in; what to show, and the events to add, come out.
// Events are only ever added, and the same ones in any order, also twice, give the same on every device. The day that something belongs to stands in it as "2026-12-31": two devices need not live in the same time zone.
//
//   goal    { goal, day, name, unit, target, due, subject, part, why, rest, minutes, most, days, auto }   a new one
//   change  { goal, and any of those fields }
//   time    { week: the hours he is free, from Sunday to Saturday }, { day, hours } for one day only (null: like every such weekday), { keep }: his free time is for everything, and his lectures come first in it
//   step    { goal, step, name, done: the day or null, gone }
//   did     { goal, day, amount }, or { goal, of, amount }: puts right what was said in the event `of`
//   sleep   { goal, day, until }: set aside, with or without a day on which it comes back      wake { goal, day }
//   off     { day, to, on }: days without any goal (on: false takes them back)
//   drop, back   { goal, day }
import { ms, fromStamp } from './time.js'; import { sum, has } from './records.js'; import { small } from './twin.js'; import { t, f, Fmt } from './lang.js';
import { planOf } from './goalplan.js'; import { rx, fold, dates, weekday, plain, keyFor, mentioned } from './timetable/words.js';

export const UNITS = ['pages', 'lectures', 'hours', 'weekly', 'money', 'done'], PARTS = ['study', 'body', 'faith', 'people', 'money', 'self'], SPANS = ['week', 'month', 'quarter', 'year'];
const KINDS = new Set(['goal', 'change', 'time', 'step', 'did', 'sleep', 'wake', 'off', 'drop', 'back']), DAY = 864e5, FAR = 1100;
/** How many minutes one of them takes, as long as he has not said it. */
const MINUTES = { pages: 3, lectures: 120, hours: 60, weekly: 45, money: 0, done: 60 };
/** The smallest amount worth a word. */
const GRAIN = { pages: 1, lectures: 1, hours: 0.25, weekly: 1, money: 1, done: 1 };
/** After so many waking days without anything a goal stands still. Money and single steps come more seldom. */
const QUIET = { money: 35, done: 28 };

// MARK: days, counted without any time zone

const num = s => { const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(s ?? ''), n = m && Date.UTC(+m[1], m[2] - 1, +m[3]) / DAY; return m && text(n) === s ? n : null; }, text = n => new Date(n * DAY).toISOString().slice(0, 10);
/** Sunday is 1, as in the settings. */
const weekdayAt = n => (n + 4) % 7 + 1, weekOf = (n, first = 2) => n - (weekdayAt(n) - first + 7) % 7, monthOf = (n, more = 0) => { const d = new Date(n * DAY); return Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + more, 1) / DAY; };
/** Days that do not count: pieces [from, to) in their order, none touching another. */
const merged = l => { const out = []; for (const [a, b] of l.filter(x => x[1] > x[0]).sort((x, y) => x[0] - y[0])) { const z = out.at(-1); if (z && a <= z[1]) z[1] = Math.max(z[1], b); else out.push([a, b]); } return out; };
const asleep = (naps, d) => naps.some(([a, b]) => a <= d && d < b), awake = (naps, a, b) => b < a ? 0 : b - a + 1 - sum(naps, ([x, y]) => Math.max(0, Math.min(b + 1, y) - Math.max(a, x)));
/** Goes x waking days on from the beginning of a day, over everything that is slept through. null: it sleeps, and nobody knows until when. */
function walk(naps, from, x) { let d = from; for (const [a, b] of naps) { if (b <= d) continue; if (a > d) { if (x <= a - d) return d + x; x -= a - d; } d = b; } return Number.isFinite(d) ? d + x : null; }
const nth = (naps, from, n) => { const x = walk(naps, from, n - 0.5); return x === null ? null : Math.floor(x); };

// MARK: from events to goals

const words = (v, n) => typeof v === 'string' ? v.trim().slice(0, n) : undefined, above = (v, most) => Number.isFinite(v) && v > 0 && v <= most ? v : undefined, or = check => v => v === null ? null : check(v);
const FIELDS = { name: v => words(v, 200) || undefined, unit: v => UNITS.includes(v) ? v : undefined, target: or(v => above(v, 1e9)), due: or(v => num(v) === null ? undefined : v), subject: or(v => words(v, 80) || undefined), part: or(v => PARTS.includes(v) ? v : undefined), why: v => words(v, 600), rest: v => Number.isInteger(v) && v >= 0 && v <= 90 ? v : undefined, minutes: or(v => above(v, 6000)), most: or(v => above(v, 960)), days: or(v => { const l = Array.isArray(v) ? [...new Set(v)].filter(x => Number.isInteger(x) && x >= 1 && x <= 7).sort() : []; return l.length ? l.length === 7 ? null : l : undefined; }), auto: v => typeof v === 'boolean' ? v : undefined };
/** Every event once, in the order in which things were said. Of two with one name the earlier one counts, whichever came in first. */
function inOrder(events) {
  const m = new Map(); for (const e of events ?? []) { if (!e || typeof e.id !== 'string' || !e.id || !KINDS.has(e.kind)) continue; const at = ms(e.at); if (!Number.isFinite(at)) continue; const x = { e, at, s: small(e) }, o = m.get(e.id); if (!o || at < o.at || (at === o.at && x.s < o.s)) m.set(e.id, x); }
  return [...m.values()].sort((a, b) => a.at - b.at || (a.e.id < b.e.id ? -1 : 1)).map(x => x.e);
}
/** What was said about each goal; the last word on a thing counts. */
function gather(events) {
  const goals = new Map(), offs = new Set(), time = { week: null, days: new Map(), keep: null }, hours = v => Number.isFinite(v) && v >= 0 && v <= 24; let last = 0;
  for (const e of inOrder(events)) {
    last = Math.max(last, ms(e.at)); const day = num(e.day);
    if (e.kind === 'off') { const to = Math.min(num(e.to) ?? day, day + 370); if (day !== null) for (let d = day; d <= to; d++) e.on === false ? offs.delete(d) : offs.add(d); continue; }
    if (e.kind === 'time') { if (Array.isArray(e.week) && e.week.length === 7 && e.week.every(hours)) time.week = e.week; if (day !== null && 'hours' in e) hours(e.hours) ? time.days.set(day, e.hours) : time.days.delete(day); if (typeof e.keep === 'boolean') time.keep = e.keep; continue; }
    if (typeof e.goal !== 'string' || !e.goal) continue;
    let g = goals.get(e.goal); if (!g) goals.set(e.goal, g = { id: e.goal, born: null, name: '', unit: 'done', target: null, due: null, subject: null, part: null, why: '', rest: 0, minutes: null, most: null, days: null, auto: false, dids: [], right: new Map(), steps: new Map(), sleeps: [], wakes: [], dropped: null });
    if (e.kind === 'goal' || e.kind === 'change') { for (const [k, check] of Object.entries(FIELDS)) if (k in e) { const v = check(e[k]); if (v !== undefined) g[k] = v; } if (e.kind === 'goal') g.born ??= day; }
    else if (e.kind === 'step' && typeof e.step === 'string' && e.step) { let s = g.steps.get(e.step); if (!s) g.steps.set(e.step, s = { id: e.step, name: '', done: null, gone: false }); if ('name' in e) s.name = words(e.name, 200) || s.name; if ('done' in e) s.done = num(e.done); if ('gone' in e) s.gone = !!e.gone; }
    else if (e.kind === 'did' && Number.isFinite(e.amount)) { if (e.of) g.right.set(e.of, Math.max(0, e.amount)); else if (day !== null && e.amount > 0) g.dids.push({ id: e.id, day, amount: e.amount }); }
    else if (e.kind === 'sleep' && day !== null) g.sleeps.push([day, num(e.until) ?? Infinity]);
    else if (e.kind === 'wake' && day !== null) { for (const s of g.sleeps) if (s[0] <= day && day < s[1]) s[1] = day; g.wakes.push(day); }
    else if (e.kind === 'drop') g.dropped = day; else if (e.kind === 'back') g.dropped = null;
  }
  return { goals: [...goals.values()].filter(g => g.born !== null && g.name), offs: [...offs].sort((a, b) => a - b), time, last };
}

// MARK: where a goal stands

/** What he does on a waking day, lately more than long ago, and how much that varies. */
function paceOf(g, today) {
  const b = g.byDay.has(today) ? today : today - 1, first = Math.min(g.start, ...g.byDay.keys()), l = [];
  for (let d = b; d >= first && l.length < 400; d--) if (g.byDay.has(d) || (d > first && !asleep(g.naps, d))) l.push(g.byDay.get(d) ?? 0);
  const w = l.map((_, i) => Math.pow(0.5, i / 21)), W = sum(w), per = W ? l.reduce((n, x, i) => n + x * w[i], 0) / W : 0, size = W ? W * W / sum(w, x => x * x) : 0, vary = W ? l.reduce((n, x, i) => n + w[i] * (x - per) ** 2, 0) / W * (size / Math.max(1, size - 1)) : 0;
  // three equal days in a row do not make a machine of him
  return { per, size, vary: Math.max(vary, (0.35 * per) ** 2), worked: l.filter(x => x > 0).length };
}
/** The first and the last day on which it will probably be done, four times out of five; or why no day can be named. */
function finishOf(g, today) {
  if (g.whole === null) return { why: 'open' }; if (awake(g.naps, (g.last ?? g.start) + 1, today) >= (QUIET[g.unit] ?? 14)) return { why: 'still', since: g.last ?? g.start }; if (g.pace.worked < 3) return { why: 'little', more: 3 - g.pace.worked };
  const { per, size, vary } = g.pace, n = g.left / per, off = 1.28 * (1 + 2 / size) * Math.sqrt(n * vary + n * n * vary / size) / per / n; if (n > FAR) return { why: 'far' }; if (off > 1.1) return { why: 'uneven' };
  const from = g.byDay.has(today) ? today + 1 : today, low = nth(g.naps, from, Math.max(1, Math.ceil(n / Math.exp(off)))), high = nth(g.naps, from, Math.max(1, Math.ceil(n * Math.exp(off)))); return high === null ? { why: 'asleep' } : { low, high };
}
/** An amount as somebody would say it: 12 pages and not 11.3. */
function round(unit, x, most = Infinity) { const k = unit === 'pages' && x > 30 ? 5 : unit === 'money' && x >= 100 ? 10 ** (Math.floor(Math.log10(x)) - 1) : GRAIN[unit]; return Math.min(most, Math.max(k, Math.ceil(x / k - 1e-6) * k)); }
const tidy = x => Math.round(x * 1e4) / 1e4, middle = l => l.length ? [...l].sort((a, b) => a - b)[Math.floor(l.length / 2)] : null;

function stand(g, { today, offs, exams, study, weekStart, lecture }) {
  const D = new Map(), put = (d, n) => D.set(d, tidy((D.get(d) ?? 0) + n)), steps = [...g.steps.values()].filter(s => s.name && !s.gone); g.start = g.born; g.end = num(g.due); g.steps = steps; g.byDay = D;
  for (const x of g.dids) { x.amount = g.right.get(x.id) ?? x.amount; if (x.amount > 0) put(Math.min(x.day, today), x.amount); }
  if (g.auto && ['hours', 'lectures'].includes(g.unit)) for (const x of study) { const d = num(x.day); if (d !== null && d >= g.start && d <= today && (!g.subject || g.subject === x.subject) && x[g.unit] > 0) put(d, x[g.unit]); }
  // what is split into steps is as far as its steps; saying "done" ends it with all of them
  if (g.unit === 'done') { const over = [...D.keys()].sort((a, b) => a - b)[0]; g.target = Math.max(1, steps.length); D.clear(); if (has(over)) put(over, g.target - (steps.filter(s => s.done !== null && s.done <= over).length)); for (const s of steps) if (s.done !== null && !(s.done > over)) put(Math.min(s.done, today), 1); }
  for (const [d, n] of D) if (n <= 0) D.delete(d);

  const calls = g.rest ? exams.map(x => { let to = x.day + 1; for (const w of g.wakes) if (w >= x.day - g.rest && w < to) to = w; return [x.day - g.rest, to, x]; }).filter(x => x[1] > x[0]) : []; g.naps = merged([...offs.map(d => [d, d + 1]), ...g.sleeps, ...calls]);
  const weekly = g.unit === 'weekly', all = g.end === null ? null : awake(g.naps, g.start, g.end); g.done = tidy(sum([...D.values()])); g.today = D.get(today) ?? 0; g.whole = !weekly ? g.target : g.end !== null && g.target ? Math.max(1, Math.round(g.target * all / 7)) : null;
  g.pace = paceOf(g, today); const total = g.whole, left = total === null ? null : Math.max(0, tidy(total - g.done)), grain = g.unit === 'money' && total ? Math.max(1, total / 100) : GRAIN[g.unit], nap = g.sleeps.find(([a, b]) => a <= today && today < b), call = calls.find(([a, b]) => a <= today && today < b);
  if (total !== null && left <= 1e-6) { let n = 0; g.doneOn = [...D].sort((a, b) => a[0] - b[0]).find(x => (n += x[1]) >= total - 1e-6)[0]; } else g.doneOn = weekly && g.end !== null && g.end < today ? g.end : null;
  g.left = left; g.last = D.size ? Math.max(...D.keys()) : null; g.usual = middle([...D].filter(x => x[0] < today).sort((a, b) => b[0] - a[0]).slice(0, 7).map(x => x[1])); g.minutesEach = g.minutes ?? (g.unit === 'lectures' ? lecture * 60 : MINUTES[g.unit]); g.said = g.dids.filter(x => x.day === today && x.amount > 0).at(-1) ?? null;
  g.until = nap ? (Number.isFinite(nap[1]) ? nap[1] : null) : call ? call[1] : null; g.exam = !nap && call ? call[2] : null;
  // the line he set himself: the same amount for every waking day until the day he named
  const at = d => total === null || all === null ? null : d < g.start ? 0 : d >= g.end || !all ? total : total * awake(g.naps, g.start, d) / all; g.should = at(today); g.spot = total === null || !all ? (g.last === null ? g.start : today + 1) : !left ? g.end + 1 : walk(g.naps, g.start, g.done / total * all); const morning = at(today - 1), rest = g.end === null ? 0 : awake(g.naps, today, g.end);
  if (weekly && g.target) {
    const week = d => { const a = Math.max(g.start, weekOf(d, weekStart)), b = Math.min(weekOf(d, weekStart) + 6, g.end ?? Infinity), days = awake(g.naps, a, b); let done = 0; for (let x = weekOf(d, weekStart); x <= b; x++) done += D.get(x) ?? 0; return { from: weekOf(d, weekStart), done, of: Math.round(g.target * days / 7), days, a, b }; }; g.weeks = []; for (let d = weekOf(g.start, weekStart); d <= today; d += 7) g.weeks.push(week(d));
    const w = g.week = g.weeks.at(-1) ?? week(today), days = awake(g.naps, today, w.b), open = Math.max(0, w.of - w.done); w.left = days; g.lag = w.done - w.of >= 0 ? 0 : Math.max(0, open - days, Math.floor(w.of * awake(g.naps, w.a, today - 1) / Math.max(1, w.days)) - w.done); g.lead = 0; g.wants = !open || g.today || asleep(g.naps, today) ? 0 : open >= days || w.done < Math.round(w.of * awake(g.naps, w.a, today) / Math.max(1, w.days)) ? 1 : 0;
  } else {
    const each = rest ? (left + g.today) / rest : g.usual ?? left / 7, want = g.should === null ? 0 : g.should - g.done, least = g.unit === 'money' ? Math.max(grain, (g.usual ?? total / 20) * 0.9) : grain; g.lag = morning === null ? 0 : Math.max(0, morning - g.done); g.lead = g.should === null ? 0 : Math.max(0, g.done - g.should); if (g.lag < grain) g.lag = 0; if (g.lead < grain) g.lead = 0;
    // one day asks for its share and not for all that is missing; what he did today is taken off it
    const share = Math.min(want, Math.min(g.unit === 'money' ? Infinity : each, g.usual ? g.usual * 2 : Infinity) - g.today);
    g.wants = asleep(g.naps, today) ? 0 : g.unit === 'done' && total === 1 ? (g.end !== null && g.end - today <= 2 ? 1 : 0) : want < least || share <= 0 || (g.today && share < least) ? 0 : share;
  }
  g.state = g.dropped !== null ? 'dropped' : g.doneOn !== null ? 'done' : nap ? 'later' : call ? 'exam' : g.end !== null && g.end < today ? 'late' : g.lag ? 'behind' : g.lead ? 'ahead' : g.whole === null && !weekly ? 'open' : 'on';
  g.tap = left === 0 ? 0 : tidy(round(g.unit, g.wants || g.usual || (g.unit === 'pages' ? 10 : g.unit === 'money' ? (total ?? 1000) / 20 : 1), left ?? Infinity)); if (g.wants) g.wants = g.tap; g.finish = g.doneOn === null ? finishOf(g, today) : null;
  const length = g.end === null ? Infinity : g.end - g.start + 1; g.span = length <= 10 ? 'week' : length <= 45 ? 'month' : length <= 135 ? 'quarter' : 'year';
  g.hours = g.doneOn !== null || g.dropped !== null ? 0 : (weekly ? (g.target ?? 0) / 7 : g.end === null ? (g.pace.worked < 3 ? 0 : g.pace.per) : g.end < today ? left / 14 : left / Math.max(1, rest)) * g.minutesEach / 60;
  g.press = weekly ? (g.week ? Math.min(2, (g.week.of - g.week.done) / Math.max(1, g.week.left)) : 0) : (g.state === 'late' ? 2 : g.finish?.low ? Math.min(2, left / g.pace.per / Math.max(1, rest)) : g.lag ? 1.2 : 0.8) + (g.end === null ? 0 : 1 / (1 + Math.max(0, g.end - today)));
  // shortly before an exam studying goes first
  if ((g.subject || g.part === 'study') && exams.some(x => x.day >= today && x.day - today <= 21)) g.press += 2; return g;
}

/**
 * Everything there is to show on one day.
 * @param events the list of all events, in any order
 * @param day today, as "2026-12-31"
 * @param facts { exams: [{ id, name, day }], study: [{ day, subject, hours, lectures }], subjects: [{ id, name }], week: the hours he is free from Sunday to Saturday as long as he has not said it, studyHours: day => hours of it for his lectures, lecture: hours for one, weekStart }
 */
export function goalsOf(events, day, facts = {}) {
  const today = num(day), { goals, offs, time, last } = gather(events), exams = (facts.exams ?? []).map(x => ({ id: x.id, name: x.name, day: num(x.day) })).filter(x => x.day !== null).sort((a, b) => a.day - b.day), box = { today, offs, exams, study: facts.study ?? [], weekStart: facts.weekStart ?? 2, lecture: facts.lecture ?? 2 };
  const all = goals.map(g => stand(g, box)).sort((a, b) => SPANS.indexOf(a.span) - SPANS.indexOf(b.span) || (a.end ?? Infinity) - (b.end ?? Infinity) || a.start - b.start || (a.id < b.id ? -1 : 1)), of = (...l) => all.filter(g => l.includes(g.state)), on = of('late', 'behind', 'ahead', 'on', 'open', 'exam'), up = on.filter(g => g.state !== 'exam');
  const next = exams.find(x => x.day >= today) ?? null, past = exams.filter(x => x.day < today && x.day >= today - 5).at(-1) ?? null, slept = x => on.filter(g => g.rest && g.state !== 'exam' && g.start < x.day);
  const S = { today, day, on, later: of('later'), done: of('done').sort((a, b) => b.doneOn - a.doneOn), dropped: of('dropped'), first: null, exams, exam: next && { ...next, days: next.day - today, asleep: on.filter(g => g.exam?.day === next.day) }, over: past && slept(past).length ? { ...past, woke: slept(past) } : null, offs, time: { said: !!time.week, week: time.week ?? facts.week ?? Array(7).fill(3), days: time.days, keep: time.keep ?? false }, studyHours: facts.studyHours ?? (() => 0), weekStart: box.weekStart, subjects: facts.subjects ?? [], last };
  // what today asks of a goal is its share of the day, and nothing else
  S.plan = planOf(S); for (const g of on) { const p = S.plan.by.get(g.id); g.wants = p?.now ?? 0; if (p?.now) g.tap = tidy(Math.min(p.now, g.left ?? Infinity)); } S.first = asleep(offs.map(d => [d, d + 1]), today) ? null : up.filter(g => g.wants > 0).sort((a, b) => b.press - a.press || (a.end ?? Infinity) - (b.end ?? Infinity) || (a.id < b.id ? -1 : 1))[0] ?? null;
  S.load = loadOf(S); S.back = ['month', 'week'].find(k => { const p = period(k, S); return today >= p.to && today - p.to <= 2 && all.some(g => g.start <= p.to - (k === 'week' ? 2 : 13)); }) ?? null; return S;
}

/**
 * What this week asks of every goal, as it stood on its first morning (or on the day the goal was made), and what of it is done.
 * A missed day does not make the week smaller, and neither does "not today".
 */
export function weekGoals(events, S, facts = {}) {
  const from = weekOf(S.today, S.weekStart), later = d => num(d) !== null && num(d) >= from, at = new Map(), before = (events ?? []).filter(e => e && !(e.kind === 'did' && !e.of && later(e.day)) && !(e.kind === 'sleep' && later(e.day) && num(e.until) !== null && num(e.until) - num(e.day) <= 1)).map(e => { if (e.kind !== 'step' || !later(e.done)) return e; const { done, ...x } = e; return x; }), out = [];
  const stood = d => { let x = at.get(d); if (!x) at.set(d, x = goalsOf(before, new Date(d * DAY).toISOString().slice(0, 10), { ...facts, study: (facts.study ?? []).filter(x => num(x.day) < d) })); return x; };
  for (const g of [...S.on, ...S.later.filter(g => g.until !== null && g.until <= from + 7), ...S.done.filter(g => g.doneOn >= from)]) {
    let done = 0, of = 0; for (let d = from; d <= S.today; d++) done += g.byDay.get(d) ?? 0; done = tidy(done);
    if (g.unit === 'weekly') of = g.week?.of ?? g.target ?? 0; else { const p = stood(Math.max(from, Math.min(g.start, S.today))).plan.by.get(g.id); if (p) for (const [d, n] of p.amounts) if (d >= from && d <= from + 6) of += n; of = tidy(of); }
    if (of > 0 || done > 0) out.push({ g, done, of: of || null, over: of > 0 && done >= of - 1e-6 });
  }
  const order = [...S.plan.by.keys()], place = x => order.indexOf(x.g.id) + 1 || 99; return out.sort((a, b) => a.over - b.over || place(a) - place(b) || (a.g.id < b.g.id ? -1 : 1));
}

/** The way of a goal, for drawing: the line he set himself, and what he has really done, each as [day, amount]. */
export function courseOf(g) {
  const all = g.end === null ? 0 : awake(g.naps, g.start, g.end), edges = !all || g.whole === null ? [] : [g.start, ...g.naps.flat().filter(d => d > g.start && d <= g.end), g.end + 1], done = []; let n = 0; for (const [d, x] of [...g.byDay].sort((a, b) => a[0] - b[0])) { done.push([d, n]); n += x; done.push([d + 1, n]); }
  return { line: edges.map(d => [d, g.whole * awake(g.naps, g.start, d - 1) / all]), done: done.length ? [[Math.min(g.start, done[0][0]), 0], ...done] : [] };
}

// MARK: too much at once

/** The first goal that does not fit into his days, how many minutes are missing, and which other goal would make room if it waited. */
function loadOf(S) {
  const p = S.plan.short.find(p => p.ways) ?? S.plan.short[0]; if (!p) return { plan: null, wait: null };
  // what comes first today never waits, and studying never does. what he does for his faith and for the people he loves waits last; of the rest the one with the most time left that alone makes room, or else the one that makes the most of it
  const never = g => g === S.first || g.subject || g.part === 'study', keep = g => ['faith', 'people'].includes(g.part) ? 1 : 0, till = Math.max(p.g.end ?? S.today + 6, S.today + 6), all = S.on.filter(g => g !== p.g && !never(g)).map(g => ({ g, n: sum(S.plan.days.filter(x => x.day <= till).flatMap(x => x.items).filter(i => i.g === g), i => i.minutes), keep: keep(g) })).filter(x => x.n > 0).sort((a, b) => a.keep - b.keep || (b.g.end ?? Infinity) - (a.g.end ?? Infinity) || b.n - a.n || (a.g.id < b.g.id ? -1 : 1)), some = all.filter(x => x.keep === all[0].keep);
  // if his own limit for it is what stands in the way, no other goal can help
  return { plan: p, wait: !some.length || p.ways?.most ? null : (some.find(x => x.n >= p.short) ?? some.reduce((a, x) => x.n > a.n ? x : a)).g };
}

// MARK: looking back

/** The week or the month that is nearly over, otherwise the one before it. */
function period(kind, S) { const a = kind === 'week' ? weekOf(S.today, S.weekStart) : monthOf(S.today), next = d => kind === 'week' ? d + 7 : monthOf(d, 1), from = S.today - a >= (next(a) - a) * 0.75 ? a : kind === 'week' ? a - 7 : monthOf(a, -1); return { from, to: next(from) - 1 }; }
/** What moved, what stood still, and one suggestion. */
export function lookBack(S, kind) {
  const { from, to } = period(kind, S), all = [...S.on, ...S.done].filter(g => g.start <= to && (g.doneOn ?? Infinity) >= from), moved = [], still = [];
  for (const g of all) { let n = 0; for (const [d, x] of g.byDay) if (d >= from && d <= to) n += x; if (n > 0) moved.push({ g, amount: tidy(n), share: g.whole ? n / g.whole : 0, reached: g.doneOn !== null && g.doneOn >= from && g.doneOn <= to }); else if (g.doneOn === null && awake(g.naps, Math.max(from, g.start), Math.min(to, S.today)) >= (kind === 'week' ? 3 : 10)) still.push(g); }
  moved.sort((a, b) => b.reached - a.reached || b.share - a.share || (a.g.id < b.g.id ? -1 : 1)); still.sort((a, b) => (a.last ?? a.start) - (b.last ?? b.start) || (a.id < b.id ? -1 : 1));
  const old = still.find(g => g.finish?.why === 'still'), late = S.on.find(g => g.finish?.low && g.end !== null && g.finish.low > g.end && g.state !== 'exam'), advice = old ? { kind: 'wait', g: old } : S.load.wait ? { kind: 'full', g: S.load.wait } : late ? { kind: 'move', g: late, to: text(late.finish.high) } : S.later.length && !S.plan.short.length && sum(S.plan.days.slice(0, 7), x => x.left) > 0.4 * sum(S.plan.days.slice(0, 7), x => x.open) ? { kind: 'take', g: S.later[0] } : still.length ? { kind: 'small', g: still[0] } : { kind: 'on', g: null };
  return { kind, from, to, moved, still, advice };
}

// MARK: what he says becomes events

/** What an event is written with: the moment (always after everything that was said before, also when the other device's clock is a little ahead), the day, and what makes a name that nobody else has. */
export const penOf = (S, now, id) => ({ now: S.last < now + DAY ? Math.max(now, S.last + 1) : now, day: S.day, id });
const write = (pen, l) => l.map((e, i) => ({ id: pen.id(), at: new Date(pen.now + i).toISOString(), ...e }));
export const say = {
  goal(fields, steps, pen) { const goal = pen.id(); return write(pen, [{ kind: 'goal', goal, day: pen.day, ...fields }, ...steps.map(name => ({ kind: 'step', goal, step: pen.id(), name }))]); },
  change: (goal, fields, pen) => write(pen, [{ kind: 'change', goal, ...fields }]), week: (hours, pen) => write(pen, [{ kind: 'time', week: hours }]), hours: (day, hours, pen) => write(pen, [{ kind: 'time', day, hours }]), keep: (keep, pen) => write(pen, [{ kind: 'time', keep }]),
  step: (goal, name, pen) => write(pen, [{ kind: 'step', goal, step: pen.id(), name }]), tick: (goal, step, on, pen) => write(pen, [{ kind: 'step', goal, step, done: on ? pen.day : null }]), unstep: (goal, step, pen) => write(pen, [{ kind: 'step', goal, step, gone: true }]),
  did: (goal, amount, pen, day = pen.day) => write(pen, [{ kind: 'did', goal, day, amount }]), undo: (goal, of, pen) => write(pen, [{ kind: 'did', goal, of, amount: 0 }]),
  /** A goal that is done was not done after all: its last amount or its last step is taken back. */
  reopen(g, pen) { const x = g.dids.filter(x => x.amount > 0).at(-1), s = [...g.steps].filter(s => s.done !== null).sort((a, b) => b.done - a.done)[0]; return x ? say.undo(g.id, x.id, pen) : s ? say.tick(g.id, s.id, false, pen) : []; },
  later: (goal, until, pen) => write(pen, [{ kind: 'sleep', goal, day: pen.day, ...(until ? { until } : {}) }]), wake: (goal, pen) => write(pen, [{ kind: 'wake', goal, day: pen.day }]),
  off: (day, to, on, pen) => write(pen, [{ kind: 'off', day, to, on }]), drop: (goal, pen) => write(pen, [{ kind: 'drop', goal, day: pen.day }]), back: (goal, pen) => write(pen, [{ kind: 'back', goal, day: pen.day }]),
};

// MARK: in words

/** A number and its word, a day and its month: never torn apart at the end of a line. */
const whole = s => s.replaceAll(' ', '\u00a0');
/** "14 pages" */
export function amountText(unit, n) { const x = Fmt.num(Number.isInteger(n) ? n : Math.round(n * 10) / 10); return whole(unit === 'pages' ? f('%@ {page|pages}', x) : unit === 'lectures' ? f('%@ {lecture|lectures}', x) : unit === 'hours' ? Fmt.duration(n * 3600) : unit === 'weekly' ? f('%@ {time|times}', x) : unit === 'done' ? f('%@ {step|steps}', x) : x); }
export const moneyText = n => String(Math.round(n)).replace(/\B(?=(\d{3})+$)/g, ',');
/** A name of his inside a sentence keeps its own direction: it may be in the other language. */
const named = s => '\u2068' + s + '\u2069';
const said = (g, n) => g.unit === 'money' ? moneyText(n) : amountText(g.unit, g.unit === 'hours' ? n : Math.ceil(n - 1e-6));
/** "6 Mar", with its year when that is not plain. */
export const dayText = (n, today = n) => whole(Fmt.date(fromStamp(text(n)), { day: 'numeric', month: 'short', ...(Math.abs(n - today) > 330 ? { year: 'numeric' } : {}) }));
/** An amount in a small square of the page: "14", "1:30", "½". The row says what it counts. */
export const shortText = (unit, n) => unit === 'hours' ? clockText(n * 60) : unit === 'money' ? moneyText(n) : Fmt.num(Number.isInteger(n) ? n : Math.round(n * 10) / 10);
/** Minutes as "0:45" or "1:30". */
export const clockText = m => `${Math.floor(Math.round(m) / 60)}:${String(Math.round(m) % 60).padStart(2, '0')}`;

/** What the plan does with a goal, in one or two sentences: so much a day, how long that takes, when it is done, and how much air there is. */
export function planLine(g, S) {
  const p = S.plan.by.get(g.id); if (g.doneOn !== null) return f('Reached on %@.', dayText(g.doneOn, S.today)); if (!p || !p.amounts.size) return g.state === 'exam' ? f('It sleeps until %@.', dayText(g.until, S.today)) : p && !p.fits ? missing(p, S) : t('Say how much it is and by when, and it gets its place in your days.');
  const days = [...p.amounts.keys()].sort((a, b) => a - b), l = days.map(d => p.amounts.get(d)).sort((a, b) => a - b), mid = l[l.length >> 1], low = l[Math.floor(l.length * 0.15)], high = l[Math.floor(l.length * 0.85)], long = n => Fmt.duration(Math.max(1, Math.round(n * g.minutesEach)) * 60), every = days.length >= (days.at(-1) - days[0] + 1) * 0.85;
  const much = g.unit === 'weekly' ? f('%@ a week, %@ each.', amountText('weekly', g.target ?? 1), long(1)) : g.unit === 'money' ? f('%@ a week.', moneyText(mid)) : g.unit === 'done' ? f('It takes about %@.', long(l.reduce((a, b) => a + b, 0))) : g.unit === 'hours' ? high > low * 1.25 ? f(every ? 'Between %@ and %@ a day.' : 'Between %@ and %@ on %@ days.', long(low), long(high), Fmt.num(days.length)) : f(every ? 'About %@ a day.' : 'About %@ on %@ days.', long(mid), Fmt.num(days.length))
    : high > low * 1.25 ? f(every ? 'Between %@ and %@ a day, %@ to %@.' : 'Between %@ and %@ on %@ days, %@ to %@.', ...(every ? [shortText(g.unit, low), amountText(g.unit, high), long(low), long(high)] : [shortText(g.unit, low), amountText(g.unit, high), Fmt.num(days.length), long(low), long(high)])) : f(every ? 'About %@ a day, %@.' : 'About %@ on %@ days, %@ each time.', ...(every ? [amountText(g.unit, mid), long(mid)] : [amountText(g.unit, mid), Fmt.num(days.length), long(mid)]));
  if (!p.fits) return missing(p, S); if (g.unit === 'weekly' || p.ends === null) return much; const air = p.spare ?? 0;
  return much + ' ' + (p.late ? f('It is late, and done on %@ like this.', dayText(p.ends, S.today)) : f('Done on %@.', dayText(p.ends, S.today))) + (air >= 7 ? ' ' + t('A few missed days do no harm.') : air >= 1 ? ' ' + f('There is room for %@ missed {day|days}.', Fmt.num(air)) : g.end !== null && !p.late ? ' ' + t('There is no room for a missed day.') : '');
}
const missing = (p, S) => { const n = Fmt.duration(p.short * 60), g = p.g; return g.unit === 'weekly' ? t('Not every week has room for it.') : g.unit === 'money' ? t('There is no day left for it.') : p.late ? f('It is late, and the next two weeks have no room for all of it. %@ are missing.', n) : f('It does not fit before %@. %@ are missing.', dayText(g.end, S.today), n); };
/** The ways out of a goal that does not fit, each with what it changes in the goal. */
export function waysOut(p, S) {
  const w = p?.ways, g = p?.g; if (!w) return []; const cap = g.most;
  return [w.later && { text: f('Finish on %@ instead', dayText(w.later, S.today)), change: { due: text(w.later) } }, w.most && { text: f('Take up to %@ of it a day instead of %@', Fmt.duration(w.most * 60), Fmt.duration(cap * 60)), change: { most: w.most } }, w.less && { text: f('Make it %@ instead of %@', said(g, w.less), said(g, g.whole)), change: { target: w.less } }].filter(Boolean);
}
/** Today in one sentence. */
export function todayLine(S) {
  const l = S.on.filter(g => g.wants > 0), m = l.reduce((n, g) => n + g.wants * (g.unit === 'money' ? 0 : g.minutesEach), 0), done = S.on.filter(g => g.today > 0).length; if (S.offs.includes(S.today)) return t('Today is a day off.'); if (!l.length) return done ? t('Today is done. The rest can wait until tomorrow.') : S.on.length ? t('Nothing has to be done today.') : '';
  const g = S.first ?? l[0], begin = g.unit === 'done' ? f('Start with “%@”.', named(g.name)) : f('Start with “%@”: %@.', named(g.name), said(g, g.wants)); return begin + (m >= 1 ? ' ' + f('%@ in all today, and you are free for %@.', Fmt.duration(Math.round(m) * 60), Fmt.duration(S.plan.today.open * 60)) : '');
}
/** Where he is. */
export function whereText(g) {
  if (g.unit === 'weekly' && g.week) return !g.week.of ? t('Not this week') : f('%@ of %@ this week', Fmt.num(g.week.done), Fmt.num(g.week.of)); if (g.unit === 'done') return g.steps.length ? f('%@ of %@ {step|steps}', Fmt.num(g.done), Fmt.num(g.target)) : t('Not done yet'); if (g.whole === null) return f('%@ so far', said(g, g.done));
  return f('%@ of %@', g.unit === 'hours' ? Fmt.duration(g.done * 3600) : g.unit === 'money' ? moneyText(g.done) : Fmt.num(Math.floor(g.done + 1e-6)), said(g, g.whole));
}
/** And where he should be by now: it goes on after the text above. */
export function lineText(g, S) {
  if (g.state === 'exam') return f('asleep until %@', dayText(g.until, S.today)); if (g.state === 'late') return f('was due on %@', dayText(g.end, S.today)); if (g.state === 'behind') return f('%@ behind', said(g, g.lag)); if (g.state === 'ahead') return f('%@ ahead', said(g, Math.floor(g.lead / GRAIN[g.unit]) * GRAIN[g.unit]));
  if (g.unit === 'weekly') return g.week && g.week.done >= g.week.of ? '' : t('on time'); return g.state === 'open' || g.end === null ? '' : g.unit === 'done' && g.target === 1 ? f('due on %@', dayText(g.end, S.today)) : t('on time');
}
/** When it will be done, in a few words for the line of time. */
export function finishText(g, S) { const x = g.finish; return !x ? '' : ['little', 'uneven'].includes(x.why) ? t('Too early to say') : x.why === 'still' ? f('Nothing since %@', dayText(x.since, S.today)) : x.why === 'far' ? t('It hardly moves') : x.why ? '' : x.low === x.high ? dayText(x.low, S.today) : f('%@ to %@', dayText(x.low, S.today), dayText(x.high, S.today)); }
/** The same in a sentence. */
export function finishLine(g, S) {
  const x = g.finish; if (!x) return g.doneOn === null ? '' : f('Reached on %@.', dayText(g.doneOn, S.today)); if (x.why === 'little') return f('It is too early to say when it is done: %@ {day|days} more with something done, and the date stands here.', Fmt.num(x.more)); if (x.why === 'uneven') return t('Your days differ too much so far to name a date.'); if (x.why === 'still') return f('Nothing has happened here since %@.', dayText(x.since, S.today)); if (x.why === 'far') return t('At this pace it would take years.'); if (x.why) return '';
  const a = dayText(x.low, S.today), b = dayText(x.high, S.today), late = g.end !== null && x.low > g.end; return a === b ? f(late ? 'At your pace it is done on %@, later than you wanted.' : 'At your pace it is done on %@.', a) : f(late ? 'At your pace it is done between %@ and %@, later than you wanted.' : 'At your pace it is done between %@ and %@.', a, b);
}
/** What comes first today, and why. */
export function firstLine(g, S) {
  const n = said(g, g.wants), next = g.steps.find(s => s.done === null), why = S.over ? f('%@ is behind you, and this comes first now.', named(S.over.name)) : t('This comes first today.');
  return why + ' ' + (g.unit === 'weekly' ? f('%@ of %@ are done this week.', Fmt.num(g.week.done), Fmt.num(g.week.of)) : g.state === 'late' ? f('It was due on %@.', dayText(g.end, S.today)) : g.unit === 'done' ? next ? f('The next step: %@.', named(next.name)) : g.end === S.today ? t('It is due today.') : f('It is due on %@.', dayText(g.end, S.today)) : g.lag ? f('You are %@ behind, and %@ today bring you closer.', said(g, g.lag), n) : f('With %@ today you stay on time.', n));
}
/** The exam that is near, in one sentence. */
export function examLine(S) { const x = S.exam, n = x?.asleep.length; if (!n) return ''; const until = dayText(x.day + 1, S.today); return x.days === 0 ? f('%@ is today. %@ {goal sleeps|goals sleep} until tomorrow.', named(x.name), Fmt.num(n)) : f('%@ is in %@ {day|days}.', named(x.name), Fmt.num(x.days)) + ' ' + f('%@ {goal sleeps|goals sleep} until %@.', Fmt.num(n), until); }
/** Too much, in one sentence. */
export function loadLine(S) { const p = S.load.plan; if (!p) return ''; const n = Fmt.duration(p.short * 60); return p.g.unit === 'weekly' ? f('“%@” does not find a place in every week.', named(p.g.name)) : p.late ? f('“%@” is late, and the next two weeks have no room for all of it. %@ are missing.', named(p.g.name), n) : f('“%@” does not fit before %@. %@ are missing.', named(p.g.name), dayText(p.g.end, S.today), n); }
export function adviceLine(A, S) {
  const g = A.g; return A.kind === 'wait' ? f('“%@” has stood still since %@. Let it wait until you have room for it.', named(g.name), dayText(g.last ?? g.start, S.today)) : A.kind === 'full' ? loadLine(S) + ' ' + f('“%@” could wait.', named(g.name)) : A.kind === 'move' ? f('“%@” will hardly be done by %@. At your pace it needs until %@.', named(g.name), dayText(g.end, S.today), dayText(num(A.to), S.today)) : A.kind === 'take' ? f('There is room in your days. You could take “%@” back.', named(g.name)) : A.kind === 'small' ? f('Begin “%@” with something very small this week.', named(g.name)) : t('Everything moves. Change nothing.');
}

// MARK: a goal in one line

/** The text as it is compared, and for each of its letters where it stood. */
function folded(line) { let s = '', k = 0; const map = []; for (const c of line) { const x = fold(c); for (let i = 0; i < x.length; i++) map.push(k); s += x; k += c.length; } map.push(k); return { s, map }; }
const N = '(\\d{1,3}(?:,\\d{3})+|\\d+(?:\\.\\d+)?)', E = '(?![\\p{L}\\d])', A = '(?<![\\p{L}\\d])', BY = '(?:(?:by|before|until|till|due|on|for|قبل|لين|الي|حتي|بحلول|يوم)\\s+(?:يوم\\s+)?)', worth = s => +s.replaceAll(',', '');
const TIMES = [[rx(`${A}(\\d{1,2})\\s*(?:x|times|days|مرات|مره|ايام|يوم)\\s*(?:a|per|each|every|/|في|كل)?\\s*(?:ب|ال|بال)?(?:week|اسبوع)${E}`), m => +m[1]], [rx(`${A}(?:twice a week|(?:مرتين|يومين)\\s*(?:في|كل)?\\s*(?:بال|ال)?اسبوع)${E}`), () => 2], [rx(`${A}(?:once a week|مره\\s*(?:في|كل)?\\s*(?:بال|ال)?اسبوع)${E}`), () => 1], [rx(`${A}(?:every day|daily|كل يوم|يوميا)${E}`), () => 7]];
/** A number and what is counted, also with one word between them: "40 pathology lectures". */
const count = w => rx(`${A}${N}(\\s*\\p{L}+)?\\s*(${w})${E}`), COUNTS = [['pages', count('pages?|slides?|صفحه|صفحات|سلايد|سلايدات')], ['lectures', count('lectures?|محاضره|محاضرات')], ['hours', count('hours?|hrs?|h|ساعه|ساعات')], ['money', rx(`[$€£₺]\\s*${N}`)], ['money', rx(`${A}${N}\\s*(?:[$€£₺]|(?:tl|lira|usd|eur|sar|dollars?|euros?|riyals?|ريال|ليره|دولار|يورو|درهم|دينار)${E})`)]], PAIRS = [['pages', rx(`${A}صفحتين${E}`)], ['lectures', rx(`${A}محاضرتين${E}`)], ['hours', rx(`${A}ساعتين${E}`)]];
const SOON = rx(`${A}(?:in|within|خلال|بعد)\\s+(\\d+|a|an|one)?\\s*(days?|weeks?|months?|يوم|ايام|يومين|اسبوع|اسابيع|اسبوعين|شهر|اشهر|شهور|شهرين)${E}`), EXAM = rx(`${A}(?:before|by|until|قبل|لين)\\s+(?:the\\s+|my\\s+)?(?:next\\s+)?(?:exam|committee|الاختبار|الامتحان|اختباري|الكوميتي)${E}`), ENDS = rx(`${A}(?:(?:by |before |until )?(?:the )?end of (?:the |this )?|this |(?:قبل |لين )?(?:نهايه |اخر )(?:هذا |هذي |هذه )?|(?:هذا |هذي |هذه )|(?=هال))(?:هال|ال)?(week|month|year|اسبوع|شهر|سنه|عام)${E}`), TOMORROW = rx(`${A}${BY}?(tomorrow|today|بكره|باكر|اليوم)${E}`), MONTH = rx(`${A}((?:(?:by|before|until|قبل|لين|في)\\s+)?(?:the\\s+)?(?:end of|نهايه|اخر)|by|before|until|in|قبل|لين|في)\\s+(\\p{L}+(?: \\p{L}+)?)`), LAST = rx('end of$|^in$|^في$|نهايه$|اخر$');
/** Words that say nothing alone: "Save" is no goal, "Save 5000" is one. */
const VERBS = new Set('read write save finish study do learn solve review watch earn pay اقرا اكتب اوفر وفر اخلص خلص اذاكر ذاكر احل راجع اراجع ادخر اجمع اسوي اتعلم'.split(' ')), UNIT_DAYS = [[/^(day|يوم|ايام)/, 1], [/^(week|اسبوع|اسابيع)/, 7], [/^(month|شهر|اشهر|شهور)/, 30]];
/** The day somebody means, and where that stands in the folded text. What has passed already is meant for next year. */
function dayIn(s, S) {
  const found = (n, m, a = m.index, b = m.index + m[0].length) => ({ day: text(n), range: [a, b] }), ahead = (d, m, y) => { const n = z => num(`${z}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`), now = +S.day.slice(0, 4), one = n(y ?? now); return y || one === null || one >= S.today ? one : n(now + 1); }, before = at => (rx(`${A}${BY}$`).exec(s.slice(0, at)) ?? { index: at }).index; let m;
  for (const d of dates(s)) { const n = ahead(d.day, d.month, d.year); if (n !== null) return found(n, { index: 0, 0: '' }, before(d.range[0]), d.range[1]); }
  if ((m = EXAM.exec(s)) && S.exam) return found(Math.max(S.today, S.exam.day - 1), m);
  if ((m = SOON.exec(s))) return found(S.today + (/ين$/.test(m[2]) ? 2 : +m[1] || 1) * UNIT_DAYS.find(x => x[0].test(m[2]))[1], m);
  if ((m = ENDS.exec(s))) return found(/week|اسبوع/.test(m[1]) ? weekOf(S.today, S.weekStart) + 6 : /month|شهر/.test(m[1]) ? monthOf(S.today, 1) - 1 : num((+text(S.today + 15).slice(0, 4)) + '-12-31'), m);
  if ((m = TOMORROW.exec(s))) return found(S.today + (/today|اليوم/.test(m[1]) ? 0 : 1), m);
  for (const [w, r] of weekday(s)) { const a = before(r[0]); if (a < r[0]) return found(S.today + (w - weekdayAt(S.today) + 7) % 7, m, a, r[1]); }
  if ((m = MONTH.exec(s))) for (const w of [m[2], m[2].split(' ')[0]]) { const d = dates('1 ' + w)[0]; if (d && d.range[1] === w.length + 2) { const n = ahead(1, d.month), end = LAST.test(m[1]), one = end && monthOf(S.today) === num(`${S.day.slice(0, 4)}-${String(d.month).padStart(2, '0')}-01`) ? monthOf(S.today) : n; return found(end ? monthOf(one, 1) - 1 : one - 1, m, m.index, m.index + m[0].length - (m[2].length - w.length)); } }
  return null;
}
const HINTS = { faith: 'quran prayer pray azkar fasting قران صلاه صلاتي اذكار ورد ختمه صيام حفظ سوره', body: 'gym run running walk sleep weight sport swim water جيم نادي رياضه مشي جري نوم وزن سباحه تمرين', people: 'family mother father mom dad friends call visit اهل اهلي امي ابوي اخوي اختي صله زياره', money: 'save saving pay debt وفر توفير ادخر ادخار جمع', study: 'study exam lecture lectures chapter anki questions robbins ذاكر مذاكره محاضرات اختبار شابتر اسئله انكي راجع', self: 'read book books learn language course project اقرا قراءه كتاب كتب اتعلم تعلم لغه دوره مشروع' };
/** Which subject of his is meant, under any of its names. */
export function subjectIn(s, S) { const p = ` ${plain(s)} `, keys = new Set(mentioned(s).map(x => x.key)); return S.subjects.find(x => plain(x.name) && p.includes(` ${plain(x.name)} `)) ?? S.subjects.find(x => keys.has(keyFor(x.name))) ?? null; }
/** Understands "Read Robbins, 600 pages by 1 March": { name, unit, target, due, subject, part }. What it does not find stays out. */
export function readLine(line, S) {
  const { s, map } = folded(line), cut = [], hide = r => { cut.push(r); left = left.slice(0, r[0]) + ' '.repeat(r[1] - r[0]) + left.slice(r[1]); }, at = m => [m.index, m.index + m[0].length], out = {}; let left = s, m;
  for (const [r, n] of TIMES) if (!out.unit && (m = r.exec(left)) && n(m) >= 1 && n(m) <= 14) { out.unit = 'weekly'; out.target = n(m); hide(at(m)); }
  const d = dayIn(left, S); if (d) { out.due = d.day; hide(d.range); }
  const dated = cut.length; if (!out.unit) for (const [u, r] of COUNTS) if (!out.unit && (m = r.exec(left)) && worth(m[1]) > 0) { out.unit = u; out.target = worth(m[1]); const [a, b] = at(m); if (m[2]) { hide([a, a + m[1].length]); hide([b - m[3].length, b]); } else hide([a, b]); } if (!out.unit) for (const [u, r] of PAIRS) if (!out.unit && (m = r.exec(left))) { out.unit = u; out.target = 2; hide(at(m)); }
  const without = l => { let x = line; for (const [a, b] of [...l].sort((x, y) => y[0] - x[0])) x = x.slice(0, map[a]) + '\u0001' + x.slice(map[b]); return x.replace(/\u0001\s+(?:of|من)\s+/gu, ' ').replace(/[\s\u0001]+/g, ' ').replace(/\s+([,،.;])/g, '$1').replace(/([,،;])(?:\s*[,،;])+/g, '$1').replace(/^[\s,،.;:-]+|[\s,،;:-]+$/g, '').replace(/[\s,،]+(by|before|until|in|of|for|قبل|لين|خلال|في|من)$/iu, '').trim(); }; let name = without(cut); if (!name || VERBS.has(plain(name))) name = without(cut.slice(0, dated));
  const about = subjectIn(s, S), w = new Set(plain(s).split(' ').flatMap(x => [x, x.replace(/^(و?ال|[وبل])/, '')])); out.name = name || line.trim(); if (about) { out.subject = about.id; out.part = 'study'; } else { const p = out.unit === 'lectures' ? 'study' : out.unit === 'money' ? 'money' : Object.keys(HINTS).find(k => HINTS[k].split(' ').some(x => w.has(x))); if (p) out.part = p; } return out;
}

// MARK: with ChatGPT's help

/** The name of a weekday; Sunday is 1. */
export const weekdayName = (w, o = { weekday: 'long' }) => Fmt.date(Date.UTC(2023, 0, w, 12), o);

const SHAPE = '{"goals":[{"name":"Read Robbins","unit":"pages","amount":600,"by":"2027-03-01","part":"study","subject":"Pathology","why":"The exam leans on it","minutes":3,"most":60,"rests":false,"steps":["Chapter 1","Chapter 2"]}]}';
/** What he gives to ChatGPT: today, his free time, the exams, what he has already, and the exact form of the answer. */
export function askText(S, wish = '') {
  const l = [t('Help me turn what I want into clear goals. Be honest about what fits into my days.'), '', f('Today is %@.', S.day), f('My free time: %@.', S.time.week.map((h, i) => weekdayName(i + 1) + ' ' + Fmt.duration(h * 3600)).join(', ')), S.plan.days.slice(0, 7).some(x => x.study) ? f('Of the next seven days, %@ belong to my lectures and %@ to the goals I have.', Fmt.duration(sum(S.plan.days.slice(0, 7), x => x.study) * 60), Fmt.duration(sum(S.plan.days.slice(0, 7), x => x.used) * 60)) : null, ...S.exams.filter(x => x.day >= S.today).slice(0, 6).map(x => f('Exam: %@ on %@. The two weeks before it belong to studying.', x.name, text(x.day))), S.offs.some(d => d >= S.today) ? f('Days off: %@.', S.offs.filter(d => d >= S.today).slice(0, 40).map(text).join(', ')) : null, S.subjects.length ? f('My subjects: %@.', S.subjects.map(x => x.name).join(', ')) : null, S.on.length + S.later.length ? f('I have these goals already, do not repeat them: %@.', [...S.on, ...S.later].map(g => g.name).join('; ')) : null, '', t('What I want:'), wish.trim() || t('(I write it here)'), '', t('Ask me first if something important is missing. Then answer with JSON only, exactly in this form:'), SHAPE, '',
    t('unit is one of: pages, lectures, hours, weekly (times a week), money, done (only done or not, without an amount).'), t('by is a date like 2027-03-01, or null. part is one of: study, body, faith, people, money, self. subject is one of my subjects, or null.'), t('minutes is how long one page, lecture or time takes. most is the most minutes a day I should give it, or null. rests is true if the goal can sleep in the two weeks before an exam. steps can be empty. Write name, why and steps in my language.')]; return l.filter(has).join('\n');
}
/** Asked for when an answer was cut off or did not keep to the form. */
export const againText = after => after ? f('Your answer was cut off after “%@”. Give me the goals after it, as JSON in the same form.', after) : t('I could not read your answer. Give me the goals once more, as JSON only and exactly in the form I sent you.');

/** Where the piece that opens at i closes again; -1 if it never does. Brackets inside a text do not count. */
function closes(s, i) { let deep = 0, q = false; for (let k = i; k < s.length; k++) { const c = s[k]; if (q) { if (c === '\\') k++; else if (c === '"') q = false; } else if (c === '"') q = true; else if (c === '{' || c === '[') deep++; else if ((c === '}' || c === ']') && --deep === 0) return k; } return -1; }
const parse = s => { try { return JSON.parse(s); } catch { return null; } };
/** With the small mistakes that such answers have: curved or single marks, a comma too many, names without marks. */
const mend = s => parse(s) ?? parse(s.replace(/,\s*([}\]])/g, '$1')) ?? parse(s.replace(/'((?:[^'\\]|\\.)*)'(?=\s*[:,}\]])/g, (_, x) => JSON.stringify(x)).replace(/([{,]\s*)([A-Za-z_]\w*)\s*:/g, '$1"$2":').replace(/,\s*([}\]])/g, '$1').replace(/:\s*None\b/g, ':null').replace(/:\s*True\b/g, ':true').replace(/:\s*False\b/g, ':false'));
/** The end of an answer that broke off: everything up to the last thing that was complete. */
function rescue(s) { for (let k = s.length; k > 0; k = s.lastIndexOf(',', k - 1)) { const p = s.slice(0, k), open = []; let q = false; for (let i = 0; i < p.length; i++) { const c = p[i]; if (q) { if (c === '\\') i++; else if (c === '"') q = false; } else if (c === '"') q = true; else if (c === '{') open.push('}'); else if (c === '[') open.push(']'); else if (c === '}' || c === ']') open.pop(); } if (q) continue; const o = mend(p + open.reverse().join('')); if (o?.name) return o; } return null; }
const CALLED = { pages: /^(page|slide|صفح|سلايد)/, lectures: /^(lecture|محاضر)/, hours: /^(hour|h$|hr|ساع)/, weekly: /^(week|times|مر|per week|a week|habit)/, money: /^(money|usd|eur|tl|try|sar|مال|فلوس|ريال)/, done: /^(done|yes|check|task|once|انجز|مره وحده)/ };
/** One goal of an answer: its fields, its steps, and what had to be guessed or left out. */
function goalFrom(o, S) {
  const name = words(typeof o.name === 'string' ? o.name : o.title, 200); if (!name) return null; const notes = [], tell = (key, ...args) => notes.push({ key, args }), fields = { name }, read = v => typeof v === 'number' ? v : typeof v === 'string' ? worth((new RegExp(N).exec(fold(v)) ?? [0, 'x'])[1]) : NaN;
  const u = fold(String(o.unit ?? '')).trim(); fields.unit = UNITS.find(k => k === u || CALLED[k].test(u)) ?? null; const n = read(o.amount ?? o.target); if (!fields.unit) { fields.unit = 'done'; if (u) tell('“%@” cannot be counted here, so it is only done or not done.', String(o.unit).slice(0, 40)); }
  if (fields.unit !== 'done') { if (above(n, 1e9)) fields.target = fields.unit === 'weekly' ? Math.min(14, Math.max(1, Math.round(n))) : n; else tell('It does not say how much, so there is no end to it yet.'); }
  if (has(o.by) && o.by !== '') { const d = num(o.by) !== null ? { day: o.by } : dayIn(fold(String(o.by)), S); if (!d) tell('The date “%@” could not be read.', String(o.by).slice(0, 40)); else if (num(d.day) < S.today) tell('%@ has passed already, so it has no date yet.', dayText(num(d.day), S.today)); else fields.due = d.day; }
  if (o.subject) { const x = S.subjects.find(x => plain(x.name) === plain(o.subject) || keyFor(x.name) === keyFor(String(o.subject))); if (x) fields.subject = x.id; } const p = fields.subject ? 'study' : FIELDS.part(fold(String(o.part ?? '')).trim()); if (p) fields.part = p; if (words(o.why, 600)) fields.why = words(o.why, 600); const each = above(read(o.minutes), 6000); if (each && fields.unit !== 'hours' && fields.unit !== 'money') fields.minutes = each; if (o.rests === true) fields.rest = 14;
  const steps = (Array.isArray(o.steps) ? o.steps : []).map(x => words(typeof x === 'string' ? x : x?.name ?? x?.title, 200)).filter(Boolean).slice(0, 60), twin = [...S.on, ...S.later, ...S.done].find(g => plain(g.name) === plain(name)); if (twin) tell('You have this goal already.'); return { fields, steps, notes, include: !twin };
}
/** Reads an answer that he pasted. Nothing is added here: { goals, troubles: [{ key, args, again }] }, and what could not be read is told, never swallowed. */
export function readAnswer(answer, S) {
  const plainMarks = /"(?:name|title)"/.test(answer ?? ''), s = String(answer ?? '').replace(/[\u200E\u200F\uFEFF]/g, '').replace(plainMarks ? /$^/ : /[\u201C\u201D\u201E\u00AB\u00BB]/g, '"'), NEXT = /\{\s*["']?(?:name|title)["']?\s*:/, own = i => /^\{[^{}[\]]*["']?(?:name|title)["']?\s*:/.test(s.slice(i)), goals = [], troubles = [], tell = (key, again, ...args) => troubles.push({ key, args, again });
  const add = o => { const g = goalFrom(o, S); if (g) goals.push(g); else tell('One goal has no name, so it was left out: %@', null, JSON.stringify(o).slice(0, 90)); return g; }, CUT = 'The answer was cut off at the end. What came before is here; ask ChatGPT for the rest.'; let broken = 0;
  if (!s.trim()) return { goals, troubles };
  for (let i = s.indexOf('{'); i >= 0; i = s.indexOf('{', i)) {
    const end = closes(s, i), o = end < 0 ? null : mend(s.slice(i, end + 1)), next = s.slice(i + 1).search(NEXT);
    if (Array.isArray(o?.goals)) { for (const x of o.goals) if (x && typeof x === 'object') add(x); i = end + 1; } else if (o && (o.name || o.title)) { add(o); i = end + 1; } else if (!own(i)) i++;
    else if (end >= 0 || next >= 0) { const to = end >= 0 ? end + 1 : i + 1 + next; broken++; tell('This part could not be read: %@', '', s.slice(i, to).replace(/\s+/g, ' ').slice(0, 90)); i = to; }
    else { const last = goals.at(-1)?.fields.name ?? '', x = rescue(s.slice(i)), g = x && add(x); if (g) { g.include = false; g.notes.push({ key: 'The answer stops in the middle of this goal. Look at it before you add it.', args: [] }); } tell(CUT, last); return { goals, troubles }; }
  }
  if (!goals.length && !broken) tell('There is no goal in this text that can be read. Your text stays here; ask ChatGPT to answer in the form it was given.', ''); else if (!broken && closes(s, s.indexOf('{')) < 0) tell(CUT, goals.at(-1).fields.name); return { goals, troubles };
}

// MARK: the Arabic words

/** Every sentence above and on the page that ar.json does not have yet, written as it stands there. The page adds them; once ar.json has them, that one counts. */
export const arabic = {
  "%@ {time|times}": "%@ {مرة|مرتين|مرات|مرة}",
  "%@ {step|steps}": "%@ {خطوة|خطوتين|خطوات|خطوة}",
  "%@ of %@ {step|steps}": "%@ من %@ {خطوة|خطوتين|خطوات|خطوة}",
  "Not done yet": "ما خلص لحد الآن",
  "Not this week": "مو هالأسبوع",
  "until %@": "لحد %@",
  "asleep until %@": "نايم لحد %@",
  "was due on %@": "موعده كان %@",
  "%@ behind": "متأخر %@",
  "%@ ahead": "متقدم %@",
  "on time": "على الموعد",
  "due on %@": "موعده %@",
  "Too early to say": "بدري نحدد",
  "Nothing since %@": "واقف من %@",
  "It hardly moves": "بالكاد يتحرك",
  "Reached on %@.": "وصلته يوم %@.",
  "It is too early to say when it is done: %@ {day|days} more with something done, and the date stands here.": "بدري نقول متى يخلص: %@ {يوم إنجاز|يومين إنجاز|أيام إنجاز|يوم إنجاز} زيادة ويطلع لك الموعد هنا.",
  "Your days differ too much so far to name a date.": "أيامك متفاوتة كثير لحد الآن، فما ينحدد له موعد.",
  "Nothing has happened here since %@.": "ما صار فيه شي من %@.",
  "At this pace it would take years.": "بهالسرعة ياخذ سنين.",
  "At your pace it is done on %@, later than you wanted.": "على سرعتك يخلص %@، يعني بعد الموعد اللي تبيه.",
  "At your pace it is done on %@.": "على سرعتك يخلص %@.",
  "At your pace it is done between %@ and %@, later than you wanted.": "على سرعتك يخلص بين %@ و%@، يعني بعد الموعد اللي تبيه.",
  "At your pace it is done between %@ and %@.": "على سرعتك يخلص بين %@ و%@.",
  "%@ is behind you, and this comes first now.": "خلصت من %@، والحين هذا أول شي.",
  "This comes first today.": "هذا أول شي اليوم.",
  "%@ of %@ are done this week.": "خلصت %@ من %@ هالأسبوع.",
  "It was due on %@.": "موعده كان %@.",
  "The next step: %@.": "الخطوة الجاية: %@.",
  "It is due today.": "موعده اليوم.",
  "It is due on %@.": "موعده %@.",
  "You are %@ behind, and %@ today bring you closer.": "متأخر %@، و%@ اليوم تقرّبك.",
  "With %@ today you stay on time.": "مع %@ اليوم تبقى على الموعد.",
  "%@ is today. %@ {goal sleeps|goals sleep} until tomorrow.": "%@ اليوم. %@ {هدف نايم|هدفين نايمين|أهداف نايمة|هدف نايم} لحد بكرة.",
  "%@ is in %@ {day|days}.": "%@ بعد %@ {يوم|يومين|أيام|يوم}.",
  "%@ {goal sleeps|goals sleep} until %@.": "%@ {هدف نايم|هدفين نايمين|أهداف نايمة|هدف نايم} لحد %@.",
  "“%@” has stood still since %@. Let it wait until you have room for it.": "«%@» واقف من %@. خلّه ينتظر لحد ما يصير عندك وقت له.",
  "“%@” could wait.": "«%@» يقدر ينتظر.",
  "“%@” will hardly be done by %@. At your pace it needs until %@.": "«%@» صعب يخلص قبل %@. على سرعتك يحتاج لحد %@.",
  "There is room in your days. You could take “%@” back.": "في أيامك وقت فاضي. تقدر ترجّع «%@».",
  "Begin “%@” with something very small this week.": "ابدأ «%@» بشي صغير جدًا هالأسبوع.",
  "Everything moves. Change nothing.": "كل شي ماشي. لا تغيّر شي.",
  "Help me turn what I want into clear goals. Be honest about what fits into my days.": "ساعدني أحوّل اللي أبيه إلى أهداف واضحة، وكن صريح معي في اللي يكفيه وقتي.",
  "Today is %@.": "اليوم %@.",
  "Exam: %@ on %@. The two weeks before it belong to studying.": "اختبار: %@ يوم %@. الأسبوعين اللي قبله للمذاكرة.",
  "Days off: %@.": "أيام الإجازة: %@.",
  "My subjects: %@.": "موادي: %@.",
  "I have these goals already, do not repeat them: %@.": "عندي هذه الأهداف من قبل، لا تكررها: %@.",
  "What I want:": "اللي أبيه:",
  "(I write it here)": "(أكتبه هنا)",
  "Ask me first if something important is missing. Then answer with JSON only, exactly in this form:": "اسألني أول إذا ناقصك شي مهم. بعدها جاوب بـ JSON فقط، وبهذا الشكل بالضبط:",
  "unit is one of: pages, lectures, hours, weekly (times a week), money, done (only done or not, without an amount).": "unit واحد من: pages (صفحات)، lectures (محاضرات)، hours (ساعات)، weekly (مرات في الأسبوع)، money (مال)، done (خلص أو ما خلص، بدون كمية).",
  "by is a date like 2027-03-01, or null. part is one of: study, body, faith, people, money, self. subject is one of my subjects, or null.": "by تاريخ مثل 2027-03-01 أو null. part واحد من: study, body, faith, people, money, self. subject واحدة من موادي أو null.",
  "Your answer was cut off after “%@”. Give me the goals after it, as JSON in the same form.": "جوابك انقطع بعد «%@». أعطني الأهداف اللي بعده بـ JSON وبنفس الشكل.",
  "I could not read your answer. Give me the goals once more, as JSON only and exactly in the form I sent you.": "ما قدرت أقرأ جوابك. أعطني الأهداف مرة ثانية بـ JSON فقط، وبنفس الشكل اللي أرسلته لك بالضبط.",
  "“%@” cannot be counted here, so it is only done or not done.": "«%@» ما ينعدّ هنا، فصار الهدف خلص أو ما خلص فقط.",
  "It does not say how much, so there is no end to it yet.": "ما ذكر الكمية، فما له نهاية لحد الآن.",
  "The date “%@” could not be read.": "ما انفهم التاريخ «%@».",
  "%@ has passed already, so it has no date yet.": "تاريخ %@ فات، فصار بدون موعد.",
  "You have this goal already.": "هذا الهدف عندك من قبل.",
  "One goal has no name, so it was left out: %@": "هدف بدون اسم، فما انضاف: %@",
  "This part could not be read: %@": "هذا الجزء ما انقرأ: %@",
  "There is no goal in this text that can be read. Your text stays here; ask ChatGPT to answer in the form it was given.": "ما في هذا النص هدف ينقرأ. نصك باقي هنا، واطلب من ChatGPT يجاوب بالشكل المطلوب.",
  "The answer was cut off at the end. What came before is here; ask ChatGPT for the rest.": "الجواب مقطوع من آخره. اللي قبله موجود هنا، واطلب الباقي من ChatGPT.",
  "The answer stops in the middle of this goal. Look at it before you add it.": "الجواب انقطع في نص هذا الهدف. شيّك عليه قبل تضيفه.",
  "Money": "المال",
  "Health": "الصحة",
  "Faith": "العبادة",
  "Family and friends": "الأهل والأصحاب",
  "For myself": "لنفسي",
  "This month": "هذا الشهر",
  "Wake it": "صحّه",
  "Take it back": "رجّعه",
  "Let it wait": "خلّه ينتظر",
  "Until I take it back": "لحد ما أرجّعه",
  "For a week": "أسبوع",
  "For a month": "شهر",
  "Until %@ is over": "لحد ما يخلص %@",
  "Let it go": "اتركه",
  "The week of %@": "أسبوع %@",
  "Give it until %@": "أعطه لحد %@",
  "Another step": "خطوة ثانية",
  "Split it into steps": "قسّمه خطوات",
  "In three months": "خلال 3 أشهر",
  "The end of %@": "نهاية %@",
  "Before %@": "قبل %@",
  "How much": "الكمية",
  "Another day": "يوم ثاني",
  "Without a day": "بدون موعد",
  "With ChatGPT": "مع ChatGPT",
  "Sleeps before exams": "ينام قبل الاختبارات",
  "Let “%@” wait": "خلّ «%@» ينتظر",
  "The week is over.": "خلص الأسبوع.",
  "The month is over.": "خلص الشهر.",
  "Look back": "نظرة للوراء",
  "What do you want to reach?": "وش تبي توصل له؟",
  "Comes back on %@": "يرجع %@",
  "Reached": "تحققت",
  "Let go": "تركتها",
  "Days off": "أيام الإجازة",
  "To": "إلى",
  "Looking back": "نظرة للوراء",
  "Leave it as it is": "خلّه مثل ما هو",
  "There was no goal yet at that time.": "ما كان عندك أهداف وقتها.",
  "Goals with ChatGPT": "أهداف مع ChatGPT",
  "Add %@ {goal|goals}": "أضف %@ {هدف|هدفين|أهداف|هدف}",
  "Paste it into ChatGPT, and bring the answer back here.": "الصقه في ChatGPT، وجيب الجواب هنا.",
  "Copy the request": "انسخ الطلب",
  "The answer": "الجواب",
  "Paste it here": "الصقه هنا",
  "Ask for it again": "اطلبه مرة ثانية",
  "%@ a week": "%@ في الأسبوع",
  "It sleeps until %@.": "ينام إلى %@.",
  "Say how much it is and by when, and it gets its place in your days.": "اكتب كم هو وإلى متى، وياخذ مكانه في أيامك.",
  "%@ a week, %@ each.": "%@ في الأسبوع، كل مرة %@.",
  "%@ a week.": "%@ في الأسبوع.",
  "It takes about %@.": "ياخذ منك تقريبًا %@.",
  "Between %@ and %@ a day.": "بين %@ و%@ في اليوم.",
  "Between %@ and %@ on %@ days.": "بين %@ و%@ في اليوم، على %@ من الأيام.",
  "About %@ a day.": "تقريبًا %@ في اليوم.",
  "About %@ on %@ days.": "تقريبًا %@ في اليوم، على %@ من الأيام.",
  "Between %@ and %@ a day, %@ to %@.": "بين %@ و%@ في اليوم، يعني من %@ إلى %@.",
  "Between %@ and %@ on %@ days, %@ to %@.": "بين %@ و%@ في اليوم، على %@ من الأيام، من %@ إلى %@ كل يوم.",
  "About %@ a day, %@.": "تقريبًا %@ في اليوم، يعني %@.",
  "About %@ on %@ days, %@ each time.": "تقريبًا %@ في اليوم، على %@ من الأيام، كل مرة %@.",
  "It is late, and done on %@ like this.": "تأخر، وعلى هذا التوزيع يخلص يوم %@.",
  "Done on %@.": "يخلص يوم %@.",
  "A few missed days do no harm.": "لو فاتتك كم يوم ما يضر.",
  "There is room for %@ missed {day|days}.": "فيه مجال يفوتك %@ {يوم|يومين|أيام|يوم}.",
  "There is no room for a missed day.": "ما فيه مجال يفوتك ولا يوم.",
  "Not every week has room for it.": "مو كل أسبوع فيه وقت له.",
  "There is no day left for it.": "ما بقى له يوم.",
  "It is late, and the next two weeks have no room for all of it. %@ are missing.": "تأخر، والأسبوعين الجايين ما يكفونه كله. ينقصه %@.",
  "It does not fit before %@. %@ are missing.": "ما يلحق قبل %@. ينقصه %@.",
  "Finish on %@ instead": "خلّه يخلص يوم %@",
  "Take up to %@ of it a day instead of %@": "خذ منه إلى %@ في اليوم بدل %@",
  "Make it %@ instead of %@": "خلّه %@ بدل %@",
  "Today is a day off.": "اليوم إجازة.",
  "Today is done. The rest can wait until tomorrow.": "خلصت شغل اليوم. الباقي ينتظر لبكرة.",
  "Nothing has to be done today.": "ما عليك شي اليوم.",
  "Start with “%@”.": "ابدأ بـ«%@».",
  "Start with “%@”: %@.": "ابدأ بـ«%@»: %@.",
  "%@ in all today, and you are free for %@.": "كل شغل اليوم %@، وأنت فاضي %@.",
  "“%@” does not find a place in every week.": "«%@» ما يلقى وقت في كل أسبوع.",
  "“%@” is late, and the next two weeks have no room for all of it. %@ are missing.": "«%@» تأخر، والأسبوعين الجايين ما يكفونه كله. ينقصه %@.",
  "“%@” does not fit before %@. %@ are missing.": "«%@» ما يلحق قبل %@. ينقصه %@.",
  "My free time: %@.": "وقتي الفاضي: %@.",
  "Of the next seven days, %@ belong to my lectures and %@ to the goals I have.": "من السبعة أيام الجاية، %@ لمحاضراتي و%@ لأهدافي الحالية.",
  "minutes is how long one page, lecture or time takes. most is the most minutes a day I should give it, or null. rests is true if the goal can sleep in the two weeks before an exam. steps can be empty. Write name, why and steps in my language.": "minutes كم دقيقة تاخذ الصفحة أو المحاضرة أو المرة الوحدة. most أكثر دقايق أعطيها له في اليوم، أو null. rests تكون true إذا الهدف يقدر ينام في الأسبوعين اللي قبل الاختبار. steps ممكن تكون فاضية. اكتب name و why و steps بالعربي.",
  "Free time on %@": "وقتي الفاضي يوم %@",
  "off": "إجازة",
  "I am free for": "أنا فاضي",
  "%@ of it are planned.": "منها %@ موزعة على أهدافك.",
  "Only this day": "هذا اليوم بس",
  "Again like every %@": "رجّعه مثل كل يوم %@",
  "Not a day off after all": "ألغِ الإجازة",
  "Take the whole day off": "خلّ اليوم كله إجازة",
  "It counts by itself from what you study.": "ينحسب لحاله من مذاكرتك.",
  "I did": "سويت",
  "It is done": "خلصته",
  "Write it down": "سجّلها",
  "Asleep": "نايم",
  "Does not fit": "ما يلحق",
  "%@ missing": "ينقصه %@",
  "The plan counts on three free hours a day. Say how long you are really free, and it fits you.": "التوزيع حاسب إنك فاضي ثلاث ساعات كل يوم. اكتب كم أنت فاضي فعلًا، ويصير على قدّك.",
  "Set my free time": "أكتب وقتي الفاضي",
  "New goal": "هدف جديد",
  "Write a goal, for example: read Robbins, 600 pages by 1 March": "اكتب هدف، مثل: أقرأ روبنز 600 صفحة قبل 1 مارس",
  "My free time": "وقتي الفاضي",
  "A week earlier": "الأسبوع اللي قبل",
  "Back to today": "ارجع لليوم",
  "A week later": "الأسبوع اللي بعد",
  "Done on": "يخلص يوم",
  "Left over": "الباقي لك",
  "full": "مليان",
  "pages": "صفحات",
  "hours": "ساعات",
  "times a week": "مرات في الأسبوع",
  "money": "فلوس",
  "just done or not": "يخلص أو ما يخلص",
  "Goal": "هدف",
  "Add goal": "أضف الهدف",
  "Until": "إلى يوم",
  "One page takes me": "الصفحة تاخذ مني",
  "One lecture takes me": "المحاضرة تاخذ مني",
  "One time takes me": "المرة الوحدة تاخذ مني",
  "It takes me": "ياخذ مني",
  "Most I can do in a day": "أكثر شي أقدر عليه في اليوم",
  "No limit": "بدون حد",
  "As much as fits": "كل اللي يكفيه وقتي",
  "On these days": "في هذي الأيام",
  "Belongs to": "يتبع",
  "Counts by itself from what I study": "ينحسب لحاله من مذاكرتي",
  "Its last day moves by exactly as long as it sleeps.": "يومه الأخير يتأخر بقد ما نام بالضبط.",
  "Why it matters to me": "ليش يهمني",
  "A few words": "كم كلمة",
  "Say how much it is, and the plan for your days stands here.": "اكتب كم هو، ويطلع لك هنا كم عليك كل يوم.",
  "How long are you free on each day? The goals are laid out over exactly this time.": "كم أنت فاضي كل يوم؟ الأهداف تتوزع على هذا الوقت بالضبط.",
  "My lectures are in it too": "ومنه وقت محاضراتي",
  "They get their %@ first, and the goals get the rest.": "المحاضرات تاخذ %@ أول، والأهداف لها الباقي.",
  "This time is for the goals alone. Studying stands beside it.": "هذا الوقت للأهداف بس، والمذاكرة لها وقتها.",
  "No goal counts on these days.": "ما ينحسب عليك هدف في هذي الأيام.",
  "Stood still: %@.": "ما تحرك: %@.",
  "Add goals": "أضف الأهداف",
  "Write it as it comes.": "اكتبه مثل ما يجي في بالك.",
  "The request carries today, your free time, your exams and the goals you have.": "الطلب فيه تاريخ اليوم ووقتك الفاضي واختباراتك وأهدافك الحالية.",
  "at most %@ a day": "بالكثير %@ في اليوم",
  "sleeps before exams": "ينام قبل الاختبارات",
  "Today's goals": "أهداف اليوم",
  "This week's goals": "أهداف الأسبوع",
  "%@ of %@ done": "خلصت %@ من %@",
  "%@ of %@ studied": "ذاكرت %@ من %@",
  "Not today": "مو اليوم",
  "It goes to the other days.": "ينتقل لباقي الأيام.",
  "“%@” went to the other days.": "«%@» انتقل لباقي الأيام.",
  "No goal asks for anything today.": "ما عليك شيء من أهدافك اليوم.",
  "Write down what you want to reach, and its part for each day stands here.": "اكتب وش تبي توصل له، ونصيب كل يوم منه يطلع لك هنا.",
  "%@ {goal is|goals are} left for today": "باقي لك اليوم %@ {هدف|هدفين|أهداف|هدف}",
  "and %@ more": "و%@ غيرها",
  "How much of “%@” today": "كم من «%@» اليوم",
  "%@ more": "%@ غيرها",
  "%@ done already": "خلصت %@"
};

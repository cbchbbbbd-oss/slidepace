// The same days are replayed by GoalsTests.swift. Regenerate with node windows/test/goalsfile.mjs.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { goalsOf, weekGoals, readLine, say } from '../src/model/goals.js';
import { Store } from '../src/model/store.js';
import '../src/model/planning.js';

const day = n => new Date(Date.UTC(2026, 11, 30 + n)).toISOString().slice(0, 10), number = s => Date.parse(s) / 864e5;
let serial = 0;
const pen = (n = 0) => ({ day: day(n), now: Date.parse(day(n)) + 3600000 + serial * 100, id: () => 'e' + String(++serial).padStart(4, '0') });
const facts = { weekStart: 2, lecture: 1.5, studyHours: 2, subjects: [{ id: 'P', name: 'Pathology' }, { id: 'H', name: 'Pharmacology' }],
  exams: [3, 12].map((n, i) => ({ id: 'exam' + i, name: 'Exam ' + i, day: day(n) })),
  study: [-3, -1, 0].map((n, i) => ({ day: day(n), subject: i === 1 ? 'H' : 'P', hours: 1.25, lectures: 1 })) };
const goal = (name, unit, target, due, other = {}, born = -4, steps = []) => say.goal({ name, unit, target, due: due === null ? null : day(due), ...other }, steps, pen(born));
const book = goal('Blue book', 'pages', 140, 9, { minutes: 3 }, 0), id = book[0].goal;
const partial = [...book, ...say.did(id, 6, pen())], full = [...partial, ...say.did(id, 8, pen())], undo = [...full, ...say.undo(id, full.at(-1).id, pen())];
const moved = [...undo, ...say.later(id, day(1), pen())];
const steps = goal('Poster', 'done', null, 6, {}, -4, ['Draw', 'Print', 'Fold']);
const rest = goal('سباحة', 'weekly', 3, 22, { rest: 2, minutes: 45 });
const mix = [...steps, ...say.tick(steps[0].goal, steps[1].step, true, pen(-1)), ...say.tick(steps[0].goal, steps[2].step, true, pen()),
  ...rest, ...say.did(rest[0].goal, 1, pen()), ...goal('Save', 'money', 1065, 28), ...goal('Talks', 'lectures', 8, 15, { minutes: 90, most: 30, days: [1, 2, 4, 6] }),
  ...goal('Log', 'hours', 22, 14, { auto: true, subject: 'P' }), ...goal('Review', 'lectures', 12, 20, { auto: true, subject: 'H' }),
  ...goal('Notes', 'pages', 340, 23, { part: 'study', rest: 5 }), ...goal('Practice', 'hours', 8.25, null, { most: 35 }),
  ...say.week([3, 4, 2, 6, 5, 3.5, 5], pen(-4)), ...say.keep(true, pen(-3)), ...say.hours(day(1), 0.5, pen()), ...say.hours(day(2), 8, pen()),
  ...say.hours(day(2), null, pen()), ...say.off(day(4), day(6), true, pen()), ...say.off(day(5), day(5), false, pen())];
const open = goal('Journal', 'pages', 120, 10), old = goal('Old', 'hours', 3, -1), gone = goal('Gone', 'done', null, 12);
const history = [...open, ...say.change(open[0].goal, { target: null, due: null, days: null }, pen()), ...say.did(open[0].goal, 9, pen(-2)),
  ...old, ...say.drop(old[0].goal, pen(-1)), ...say.back(old[0].goal, pen()), ...gone, ...say.drop(gone[0].goal, pen()),
  ...say.later(id, null, pen(-1)), ...book, ...say.later(rest[0].goal, day(6), pen(-1)), ...rest, ...say.wake(rest[0].goal, pen()),
  ...say.unstep(steps[0].goal, steps[3].step, pen()), ...steps, ...say.did(steps[0].goal, 1, pen())];

function answer(events, date, F) {
  const box = { ...F, studyHours: () => F.studyHours }, S = goalsOf(events, date, box);
  const group = list => list.map(g => ({ id: g.id, state: g.state, whole: g.whole, left: g.left, done: g.done, today: g.today, wants: g.wants, tap: g.tap, doneOn: g.doneOn,
    until: g.until, minutesEach: g.minutesEach, byDay: Object.fromEntries(g.byDay), usual: g.usual, weekOf: g.week?.of ?? null, weekDone: g.week?.done ?? 0 }));
  const rows = [...S.plan.by].map(([id, p]) => ({ id, amounts: Object.fromEntries(p.amounts), share: p.share, now: p.now, minutes: p.minutes, ends: p.ends,
    short: p.short, lack: p.lack, fits: p.fits, late: p.late, perDay: p.perDay, spare: p.spare ?? null, ways: p.ways ?? null }));
  const days = S.plan.days.map(x => ({ day: x.day, free: x.free, study: x.study, open: x.open, used: x.used, left: x.left,
    items: x.items.map(i => ({ id: i.g.id, amount: i.amount, minutes: i.minutes })) }));
  const week = weekGoals(events, S, box).map(w => ({ id: w.g.id, done: w.done, of: w.of, over: w.over }));
  // The home card in mygoals.js also keeps the goals he finished today.
  const daily = [...S.on.filter(g => g.state !== 'exam' && (g.wants > 0 || g.today > 0)), ...S.done.filter(g => g.today > 0 && g.doneOn === S.today)];
  return { on: group(S.on), later: group(S.later), done: group(S.done), dropped: group(S.dropped), daily: daily.map(g => g.id), rows, days, week,
    first: S.first?.id ?? null, short: S.load.plan?.g.id ?? null, wait: S.load.wait?.id ?? null, free: S.time.week, keep: S.time.keep, offs: S.offs };
}

const zones = ['Pacific/Kiritimati', 'America/Los_Angeles', 'Asia/Riyadh', 'Europe/Bucharest'];
const cases = [];
function add(events, n, overrides = {}) {
  const zone = zones[cases.length % zones.length], date = day(n), F = { ...facts, ...overrides };
  process.env.TZ = zone;
  const expected = answer(events, date, F), noon = new Date(date + 'T12:00:00').toISOString();
  process.env.TZ = 'UTC';
  assert.deepEqual(answer([...events, ...events].reverse(), date, F), expected);
  const numbered = a => a.map(x => ({ ...x, day: number(x.day) }));
  cases.push({ zone, date, noon, events, facts: { ...F, exams: numbered(F.exams), study: numbered(F.study) }, expected });
  return expected;
}
const a = add(book, 0), b = add(partial, 0), c = add(full, 0);
assert.deepEqual([a.rows[0].now, b.rows[0].now, c.rows[0].now], [14, 8, 0]);
assert.deepEqual(add(undo, 0), b);
assert.deepEqual(add(moved, 0).week, b.week);
add(moved, 1);
const cap = add(goal('Limit', 'pages', 300, 9, { minutes: 3, most: 60 }, 0), 0);
assert.deepEqual(cap.rows[0].ways, { later: number(day(14)), most: 90, less: 200 });
for (const n of [0, 1, 3, 4, 5, 8, 13, 30]) add(mix, n, { weekStart: n % 2 ? 1 : 2 });
add(history, 0);
add([...mix, ...say.wake(rest[0].goal, pen(1))], 1, { weekStart: 7 });
add([...goal('Leap', 'pages', 360, 80), ...goal('Open', 'hours', null, null)], 60, { exams: [], studyHours: 0 });
add([...goal('Empty', 'money', 55, 2), ...say.off(day(0), day(2), true, pen())], 0);
add([...book, ...say.did(id, 140, pen())], 0);
add([...steps, ...steps.slice(1).flatMap(x => say.tick(x.goal, x.step, true, pen()))], 0);
add([...goal('Single', 'done', null, 0), ...goal('Late', 'pages', 204, -2), ...goal('Daily', 'weekly', 7, null), ...say.week(Array(7).fill(0.5), pen())], 0);
add([...book, ...say.hours(day(0), 0, pen()), ...say.hours(day(1), 24, pen())], 0);
add([...book, ...say.change(id, { due: day(5), target: 101, most: 23, days: [1, 2, 4] }, pen())], 1, { exams: [] });
const relax = goal('Stretch', 'weekly', 7, 9, { minutes: 45, part: 'body' });
const crowded = [...relax, ...goal('Notes', 'pages', 250, 9, { minutes: 3, part: 'study' })];
const tight = add(crowded, 0, { week: Array(7).fill(1.5) });
assert.equal(tight.wait, relax[0].goal);
assert.equal(tight.first, tight.short);
assert.equal(add([...crowded, ...say.later(tight.wait, null, pen())], 0, { week: Array(7).fill(1.5) }).short, null);
const pace = goal('Workbook', 'pages', 220, 14, { rest: 2 }, -12);
for (let d = -11; d < 0; d++) pace.push(...say.did(pace[0].goal, 7, pen(d)));
add([...pace, ...book], 0);
add([...pace, ...book, ...say.wake(pace[0].goal, pen(1))], 2);
add([...goal('Morning', 'lectures', 3.5, 6), ...goal('Afternoon', 'hours', 8, 6, { auto: true, subject: 'H' })], 0,
  { week: [6, 2, 2, 2, 2, 4, 6], weekStart: 7 });
const same = say.change(id, { minutes: 2 }, pen())[0];
add([...book, same, { ...same, minutes: 4 }, { ...same, minutes: 1, at: day(1) + 'T12:00:00Z' },
  { ...same, id: 'later', kind: 'unknown' }, { ...same, id: 'broken', at: 'never' }], 0);
add([...book, ...say.did(id, 10, pen(1)), ...say.off(day(0), day(2), true, pen())], 0);
add([...goal('Spring', 'lectures', 12, 104, { minutes: 75, most: 25 }), ...say.hours(day(88), 1.25, pen(88))], 88,
  { exams: [{ id: 'spring', name: 'Spring exam', day: day(99) }] });
add([], 0);

const S = goalsOf([], day(0), { ...facts, studyHours: () => facts.studyHours });
const lines = ['Read a book, 600 pages by 1 March', 'Gym 3 times a week', 'gym 3x a week until the end of June', 'Save $5,000 by August',
  'Finish 40 pathology lectures before the exam', 'Apply for the elective by Friday', 'Learn Spanish in 3 months', 'Run 5 km', 'Clean the desk',
  'أقرأ كتاب ٦٠٠ صفحة قبل ١ مارس', 'النادي ٣ مرات بالأسبوع', 'أخلص ٤٠ محاضرة باثولوجي قبل الاختبار', 'ختمة قرآن خلال شهر',
  'أوفر ٥٠٠٠ ريال قبل نهاية السنة', 'أزور أهلي هالأسبوع', 'مراجعة الفارما ٣٠ ساعة خلال أسبوعين', 'Walk every day', 'Read 12 pages by 2027-01-31',
  'Read two chapters tomorrow', 'Study 1.5 hours by 4/2', 'أراجع محاضرتين بكره', 'أمشي مرتين في الأسبوع', 'Révision, 20 pages by 4 April.', 'Save €250 in a month'];
const store = new Store();
assert.equal(store.addGoalEvents([...mix, ...mix]), mix.length);
const laptop = store.laptopFile();
assert.deepEqual(laptop.goalEvents, mix);
const other = new Store();
assert.equal(other.merge(laptop).goals, mix.length);
assert.equal(other.merge(laptop).goals, 0);
assert.equal(other.merge({ ...laptop, goalEvents: undefined }).goals, 0);
assert.deepEqual(other.backup().goalEvents, mix);

// Keep the two home sections independent of whether the challenge has been made yet.
const view = name => readFileSync(new URL('../../SlidePace/Views/' + name + '.swift', import.meta.url), 'utf8');
const home = view('HomeView'), cards = view('GoalCards'), page = view('GoalsView'), sheets = view('GoalSheets');
assert.match(home, /TodayGoals\(onStart: onStart\)\s+Divider\(\).*\s+ChallengesPanel\(/);
assert.match(home, /WeeklyChallengeCard\(fills: fills, onStart: onStart\)\s+WeekGoals\(onStart: onStart\)/);
for (const v of [cards, page]) assert.match(v, /GoalCircle\(goal: g, day:/);
assert.match(cards, /goal\.turn\(day\)/);
assert.match(cards, /g\.skip\(day\)/);
assert.match(cards, /sheet = \.amount\(g, day\)/);
assert.match(page, /load\?\.wait/);
assert.match(sheets, /\.appEnvironment\(settings\)/);
assert.match(sheets, /GoalWords\.readLine\(/);
assert.match(sheets, /time\.changes\(from: goals\.time, day: d\)/);
assert.match(cards, /ForEach\(goals\.daily\)/);
assert.match(cards, /goals\.weekGoals\(/);
assert.match(page, /\.listStyle\(\.insetGrouped\)/);
assert.match(cards, /Divider\(\)\.padding\(\.leading,/);
assert.match(cards, /frame\(width: 44, height: 44\)/);
const views = [cards, page, sheets].join('\n');
assert.doesNotMatch(views, /gradient|uppercased|smallCaps|\.custom\(|\.leftToRight|·|\p{Extended_Pictographic}/iu);
for (const [, en, ar] of views.matchAll(/\bword\("([^"]+)", "([^"]+)"\)/g)) {
  assert.match(ar, /\p{Script=Arabic}/u, en);
  assert.equal(en.split('%@').length, ar.split('%@').length, en);
}
const file = { laptop: { ...laptop, savedAt: day(0) + 'T12:00:00Z' }, cases, lines: lines.map(line => ({ line, fields: readLine(line, S) })) };
writeFileSync(new URL('../../SlidePaceTests/Fixtures/goals.json', import.meta.url), JSON.stringify(file) + '\n');
console.log(cases.length + ' days, ' + zones.length + ' zones, ' + lines.length + ' lines and a laptop round trip');

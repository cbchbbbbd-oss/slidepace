// The day in cells, the year on one line, and what is coming. The table of cases stands in the test of the iPad app (SlidePaceTests/LedgerTests.swift): both devices must come to its numbers.
process.env.TZ = 'UTC';
import fs from 'fs'; import assert from 'node:assert/strict';
const { studiedOn, plannedOn, hoursOf, yearLine, brief, ahead, shade } = await import('../src/model/ledger.js'), { wake } = await import('../src/model/records.js'), { fromStamp, stamp, iso, ms, addDays, dayOf } = await import('../src/model/time.js');
const table = JSON.parse(/#"""([^]*?)"""#/.exec(fs.readFileSync(new URL('../../SlidePaceTests/LedgerTests.swift', import.meta.url), 'utf8'))[1]);

const session = s => wake({ id: s.from, subjectID: s.subject, subjectName: s.subject, committeeID: s.committee, fileName: s.file ?? '', startedAt: s.from, endedAt: s.to, activeSeconds: s.active, laps: [], mode: 'stopwatch', source: 'app', ...(s.stops ? { pauses: s.stops.map(([start, seconds]) => ({ start, seconds, after: 0 })) } : {}) });
const lesson = p => ({ id: p.id, subjectID: p.subject, committeeID: p.committee, name: p.name ?? p.id, day: p.day, start: p.start, end: p.end, doneAt: p.done, dropped: false, cancelled: !!p.cancelled, scheduled: true });
/** "48-50" are the cells 48, 49 and 50. */
const spread = cells => { const out = Array(144).fill(null); for (const [k, v] of Object.entries(cells)) { const [a, b = a] = k.split('-').map(Number); for (let i = a; i <= b; i++) out[i] = v; } return out; };
const side = x => ({ seconds: x.seconds, cells: x.cells.map(c => c && [c.id, c.seconds]), subjects: x.subjects.map(s => [s.id, s.seconds]) }), wanted = x => ({ seconds: x.seconds, cells: spread(x.cells), subjects: x.subjects });

let n = 0; for (const c of table) {
  process.env.TZ = c.zone ?? 'UTC'; const sessions = (c.sessions ?? []).map(session), lessons = (c.lessons ?? []).map(lesson), takes = p => c.takes[p.id], why = c.name;
  if (c.day) {
    const d = fromStamp(c.day), had = studiedOn(sessions, d), had2 = studiedOn([...sessions].reverse(), d), plan = plannedOn(d, { challenges: c.challenge ? [{ day: c.challenge.day, createdAt: c.challenge.made, hours: c.challenge.hours, lessonIDs: c.challenge.lessons }] : [], lessons, sessions, total: takes });
    if (c.studied) { assert.deepEqual(side(had), wanted(c.studied), why); assert.deepEqual(had2, had, why + ', the other way round'); n++; }
    if (c.planned) { assert.equal(plan.from, c.planned.from, why); assert.deepEqual(plan.blocks.map(b => [b.id, b.lesson, iso(b.start), iso(b.end)]), c.planned.blocks, why); assert.deepEqual(side(plan), wanted(c.planned), why); n++; }
    const h = hoursOf(plan, had); assert.deepEqual([h.from, h.to], c.hours, why); n++;
  }
  const now = c.now && ms(c.now), committees = (c.committees ?? []).map(k => ({ id: k.id, name: k.id, createdAt: k.created, examDate: k.exam }));
  if (c.year) for (const l of [committees, [...committees].reverse()]) { const y = yearLine(now, { committees: l, lessons, sessions, current: c.current ?? null }); assert.deepEqual({ ...y, start: stamp(y.start), bars: y.bars.map(b => [b.id, b.from, b.to, b.exam, b.done, b.total, b.lane]) }, c.year, why); n++; }
  if (c.names) { assert.deepEqual(brief(c.names), c.brief, why); n++; }
  if (c.coming) {
    const x = ahead(now, { lessons, committees, left: takes }), ids = l => l.map(p => p.id), pick = (f, keep) => Object.fromEntries(x.days.map((d, i) => [i + 1, f(d)]).filter(([, v]) => keep(v)));
    assert.deepEqual({ days: x.days.length, all: [x.seconds, ids(x.lessons)], work: pick(d => [d.seconds, ids(d.lessons)], v => v[1].length), exams: pick(d => d.exams, v => v.length), heaviest: x.heaviest && stamp(x.heaviest), waiting: [x.waiting.seconds, ids(x.waiting.lessons)] }, c.coming, why);
    assert.deepEqual(x.days.map(d => d.day), x.days.map((_, i) => addDays(dayOf(now), i + 1)), why); n++;
  }
}
process.env.TZ = 'UTC'; assert.deepEqual([0, 59, 1800, 3600, 9000].map(x => shade(x, 3600)), [0, 0, 0.5, 1, 1]);

// a term of made-up studying: the cells of every day come to the hours that the statistics show, and nothing in the records is changed by looking
const { Store } = await import('../src/model/store.js'), { demo } = await import('./demo.mjs'); await import('../src/model/planning.js');
const at = Date.UTC(2026, 11, 29, 18, 30), S = new Store({}, { dailyGoalHours: 6, defaultLessonHours: 2 }).load({ data: JSON.stringify(demo(at, { days: 130 }).data) }), before = JSON.stringify(S.snapshot()), days = S.daySeconds(); assert.ok(days.size > 80);
for (let i = 0; i < 131; i++) { const d = addDays(dayOf(at), -i), x = studiedOn(S.sessions, d), subjects = S.sharesOf(d); assert.ok(Math.abs(x.seconds - (days.get(d) ?? 0)) < 1e-6, stamp(d)); assert.deepEqual(x.subjects.filter(s => s.seconds >= 1).map(s => s.id), subjects.map(s => s.id), stamp(d)); }
plannedOn(dayOf(at), { ...S, challenges: S.dailyChallenges, total: p => S.estimate(p).total }); yearLine(at, { ...S, current: S.currentCommitteeID }); ahead(at, { ...S, left: p => S.estimate(p).remaining }); assert.equal(JSON.stringify(S.snapshot()), before);
console.log(`the ledger: ${table.length} cases, ${n} times as they should be, and ${days.size} days as in the statistics`);

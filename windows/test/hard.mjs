// The hard slides. The table of cases stands in the test of the iPad app (SlidePaceTests/HardSlidesTests.swift): both devices must come to its lists.
process.env.TZ = 'UTC';
import fs from 'fs'; import assert from 'node:assert/strict';
const { slidesOf, hardList, slideNow, flipped, press, tick, isHardEvent } = await import('../src/model/hard.js'), { ms, iso } = await import('../src/model/time.js');
const table = JSON.parse(/#"""([^]*?)"""#/.exec(fs.readFileSync(new URL('../../SlidePaceTests/HardSlidesTests.swift', import.meta.url), 'utf8'))[1]);

const lesson = p => ({ id: p.id, subjectID: 'S', committeeID: p.committee, name: p.name ?? p.id, day: p.day, start: p.start, createdAt: p.made ?? '2026-12-01T00:00:00Z', dropped: !!p.dropped, cancelled: !!p.cancelled }), committee = c => ({ id: c.id, name: c.id, createdAt: c.made ?? '2026-11-01T00:00:00Z', examDate: c.exam });
const told = l => l.map(c => [c.committee, c.days, c.open, c.lessons.map(x => [x.lesson, x.open, x.slides.map(s => [s.slide, s.id, s.seen])])]);
/** As they came, the other way round, and everything twice. */
const orders = l => [l, [...l].reverse(), [...l, ...l], [...l, ...[...l].reverse()]];

let n = 0; for (const c of table) {
  process.env.TZ = c.zone ?? 'UTC'; const why = c.name, plan = { lessons: (c.lessons ?? []).map(lesson), committees: (c.committees ?? []).map(committee) }, events = [...c.events];
  (c.do ?? []).forEach((d, i) => {
    const slides = slidesOf(events), now = ms(d.now), id = 'n' + (i + 1), [a, b] = d.press ?? d.tick ?? [], e = d.press ? press(slides, a, b, now, id) : tick(slides.find(s => s.lesson === a && s.slide === b), now, id);
    assert.deepEqual(e, d.gives, `${why}, step ${i + 1}`); events.push(e); n++;
  });
  const before = JSON.stringify([events, plan]);
  for (const l of orders(events)) {
    if (c.list) { assert.deepEqual(told(hardList(l, plan, ms(c.now))), c.list, why); assert.deepEqual(told(hardList(l, { lessons: [...plan.lessons].reverse(), committees: [...plan.committees].reverse() }, ms(c.now))), c.list, why + ', the plan the other way round'); n++; }
  }
  assert.equal(JSON.stringify([events, plan]), before, why + ': nothing is changed by looking');
}

process.env.TZ = 'UTC';
// where he is: the slides of earlier sessions, those of this one, and the one he looks at now
for (const [o, to] of [[{}, 1], [{ done: 3 }, 4], [{ before: 10, done: 3, pages: 40 }, 14], [{ before: 39, done: 1, pages: 40 }, 40], [{ before: 40, pages: 40 }, 1], [{ before: 45, done: 2, pages: 40 }, 8], [{ done: 20000 }, 9999]]) { assert.equal(slideNow(o), to, JSON.stringify(o)); n++; }
const legs = [{ subject: 'A', file: 'One', from: 0 }, { subject: 'A', file: 'Two', from: 100 }, { subject: 'A', file: 'one', from: 200 }];
for (const [marks, l, to] of [[[], legs.slice(0, 1), 0], [[10], [], 0], [[10, 20, 100], legs.slice(0, 1), 3], [[10, 20, 100, 150], legs.slice(0, 2), 1], [[10, 20, 100, 150, 210], legs, 4], [[10, 110], [legs[0], { ...legs[0], subject: 'B', from: 100 }], 1]]) { assert.equal(flipped(marks, l), to); n++; }

// two devices, each adding on its own for a month and hearing of the other now and then: in the end both show the same, whatever came first
const { Session } = await import('../src/model/session.js'), { Store } = await import('../src/model/store.js'), { clock } = await import('../src/model/time.js'); await import('../src/model/planning.js'); await import('../src/model/marks.js');
let seed = 7; const dice = k => { seed = Math.imul(seed ^ seed >>> 15, 2246822519) + 1 | 0; return (seed >>> 8) % k; }, plan = { lessons: ['A', 'B', 'C'].map(id => lesson({ id, committee: 'K' })), committees: [committee({ id: 'K', exam: '2027-02-01T07:00:00Z' })] };
for (let round = 0; round < 40; round++) {
  const sides = [[], []], skew = [0, dice(600) * -1000]; let t = ms('2026-12-20T08:00:00Z'), k = 0;
  for (let i = 0; i < 120; i++) {
    t += dice(5000) * 100; const x = dice(2), mine = sides[x], now = t + skew[x], id = 'e' + k++;
    if (dice(12) === 0) { for (const e of [...sides[1 - x]].sort(() => dice(3) - 1)) if (!mine.some(q => q.id === e.id)) mine.push(e); continue; }
    const all = slidesOf(mine), s = all[dice(all.length || 1)], a = 'ABC'[dice(3)], b = 1 + dice(6), was = all.find(q => q.lesson === a && q.slide === b), e = s && dice(2) ? tick(s, now, id) : press(all, a, b, now, id); mine.push(e);
    // what he has just done is what he sees, on the device in his hand
    const after = slidesOf(mine).find(q => s && e.of === s.id ? q.id === s.id : q.lesson === a && q.slide === b); assert.equal(after.seen, e.k === 'seen' && e.on !== false, `${round} ${i} ${JSON.stringify([was, e])}`);
  }
  const all = [...sides[0], ...sides[1].filter(e => !sides[0].some(q => q.id === e.id))], one = hardList(all, plan, t); assert.deepEqual(hardList([...sides[1], ...sides[0]], plan, t), one); assert.ok(one[0].lessons.length > 1); n++;
}

// a real sitting: marking never touches the clock
let now = ms('2026-12-28T10:00:00Z'); const was = clock.now; clock.now = () => now;
const S = new Store({}, {}).load(), c = S.addCommittee('Committee 303', null), s = S.addSubject('Pathology', 0), p = S.addLesson(s.id, 'Pneumonia', 40), sit = new Session({ store: S, settings: {} }, { subject: s, mode: 'slides', parts: [{ name: 'Pneumonia', finished: false, pages: 40 }] }), events = [];
for (let i = 0; i < 3; i++) { now += 60e3; sit.next(); } const at = slideNow({ before: S.pagesDone('Pneumonia', s.id), done: flipped(sit.engine.marks, sit.legs), pages: S.knownPages('Pneumonia', s.id) }), clockWas = JSON.stringify(sit.engine.snapshot()); assert.equal(at, 4);
events.push(press(slidesOf(events), S.lectureOf('Pneumonia', s.id).id, at, now, 'm1')); assert.equal(JSON.stringify(sit.engine.snapshot()), clockWas); assert.equal(sit.engine.paused, false);
sit.end({ note: 'fine' });
S.updateLesson(p.id, { name: 'Pneumonia and abscess' }); assert.deepEqual(hardList(events, S, now).map(x => [x.committee, x.lessons.map(l => [S.lesson(l.lesson).name, l.slides.map(q => q.slide)])]), [[c.id, [['Pneumonia and abscess', [4]]]]]);
S.dropLesson(p.id); assert.deepEqual(hardList(events, S, now), []); S.updateLesson(p.id, { dropped: false }); assert.equal(hardList(events, S, now)[0].open, 1); n++;

// they are kept: in the ledger, in the backup, in the file for the iPad; what makes no sense is left out, and nothing comes in twice
{
  const lines = [], A = new Store({ append: t => { lines.push(t); return true; }, save: () => true }, {}).load(), good = [{ k: 'hard', id: 'x1', lesson: p.id, slide: 4, at: iso(now) }, { k: 'seen', id: 'x2', of: 'x1', at: iso(now + 1000) }];
  assert.equal(A.addHardEvents([...good, good[0], null, { k: 'hard', id: 'x3', lesson: p.id, at: iso(now) }, { k: 'jotdone', id: 'x4', of: 'q', at: iso(now) }, { k: 'seen', id: '', of: 'x1', at: iso(now) }, { k: 'seen', id: 'x5', of: 'x1', at: 'yesterday' }]), 2); assert.equal(A.addHardEvents(good), 0);
  const again = new Store({}, {}).load({ ledger: lines.join('') }); assert.deepEqual(again.hardEvents, good, 'read back from the ledger alone'); assert.deepEqual(new Store({}, {}).load({ data: JSON.stringify(A.snapshot()), ledger: lines.join('') }).hardEvents, good, 'and once, though it stands in both');
  assert.deepEqual(JSON.parse(JSON.stringify(A.laptopFile())).hardEvents, good); const B = new Store({}, {}).load(), got = B.merge(JSON.parse(JSON.stringify(A.backup()))); assert.deepEqual(B.hardEvents, good); assert.equal(got.hard, 2); assert.equal(B.merge(JSON.parse(JSON.stringify(A.backup()))).hard, 0); assert.equal(B.laptopFile().hardEvents.length, 0, 'what came from the other device is not sent back as his own'); n += 8;
}
clock.now = was;
console.log(`the hard slides: ${table.length} cases, ${n} times as they should be`);

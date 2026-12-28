// The calls to prayer: worked out against what the office's own table says, the rules of the mosques there, and reading its page. No network.
import assert from 'node:assert/strict'; import { worked, timesOf, calls, comingCalls, readTimes, keepTimes, ramadan, friday } from '../src/model/prayer.js';
const m = s => s.split(' ').map(x => { const [h, i] = x.split(':').map(Number); return h * 60 + i; }), at = (day, h, i = 0, off = 2) => Date.UTC(...day.split('-').map((x, k) => +x - (k === 1)), h - off, i);
// lines of the office's table through the whole year, on both sides of the change of the clocks
const T = `2026-01-01 05:26 06:50 11:57 14:33 16:54 18:12
2026-01-31 05:22 06:42 12:07 14:58 17:22 18:37
2026-03-01 04:54 06:12 12:06 15:19 17:50 19:03
2026-03-28 04:16 05:35 11:59 15:29 18:13 19:27
2026-03-29 05:14 06:33 12:58 16:29 19:14 20:27
2026-06-01 03:51 05:29 12:51 16:38 20:04 21:35
2026-06-30 03:51 05:30 12:57 16:44 20:14 21:47
2026-08-16 04:36 06:02 12:58 16:40 19:44 21:04
2026-10-24 05:37 06:55 12:38 15:43 18:11 19:24
2026-10-25 04:38 05:56 11:38 14:42 17:09 18:23
2026-12-08 05:14 06:37 11:45 14:22 16:43 18:02
2026-12-28 05:25 06:49 11:55 14:30 16:51 18:10`.split('\n').map(l => [l.slice(0, 10), m(l.slice(11))]);
let far = 0; for (const [d, l] of T) worked(d).forEach((x, i) => { far = Math.max(far, Math.abs(x - l[i])); assert.ok(Math.abs(x - l[i]) <= 1, `${d} ${i}: ${x} for ${l[i]}`); });
// the rules: an hour before sunrise, in Ramadan when the fast begins, and on a Friday what the table says
const table = Object.fromEntries(T); assert.equal(calls('2026-12-28', table)[0].at, at('2026-12-28', 5, 49)); assert.equal(calls('2026-12-28', table)[2].at, at('2026-12-28', 14, 30)); assert.ok(!ramadan('2026-12-28') && ramadan('2026-03-01') && ramadan('2027-02-10')); assert.equal(calls('2026-03-01', table)[0].at, at('2026-03-01', 4, 54)); assert.equal(calls('2026-06-01', table)[4].at, at('2026-06-01', 21, 35, 3));
assert.ok(friday('2027-01-01')); assert.equal(timesOf('2027-01-01')[2], 750); assert.ok(calls('2027-01-01')[1].friday); assert.ok(timesOf('2026-07-03')[2] >= 770, 'in summer noon itself is later than half past twelve');
// what comes next, over midnight too
assert.deepEqual(comingCalls(at('2026-12-28', 12), table).map(c => c.id), ['asr', 'maghrib', 'isha', 'fajr', 'dhuhr']); assert.equal(comingCalls(at('2026-12-28', 23), table)[0].day, '2026-12-29'); assert.equal(comingCalls(at('2026-12-28', 14, 30), table)[0].id, 'maghrib', 'the one that is called now is over');
// the page, in the ways it may be written; a line the sun does not agree with is not believed
const row = (d, l) => `<tr><td>${d}</td>${l.split(' ').map(x => `<td class="x">${x}</td>`).join('')}</tr>`, now = at('2026-12-28', 9), body = [row('1<!-- --> Aralık <span>Salı</span>', '05:08 06:31 11:42 14:22 16:44 18:01'), row('4 Aralık Cuma', '05:11 06:34 12:30 14:22 16:43 18:01'), row('28 Aralık Pazartesi <b>Bugün</b>', '05:25 06:49 11:55 14:30 16:51 18:10'), row('29 Aralık', '05:25 09:49 11:55 14:31 16:52 18:10')].join('');
const page = `<html><script>var t="3 Aralık 01:01 02:02 03:03 04:04 05:05 06:06"</script><h1>Aralık 2026</h1><p>İmsak 05:25 Güneş 06:49</p><table>${body}</table>`, r = readTimes(page, now); assert.deepEqual(Object.keys(r), ['2026-12-01', '2026-12-04', '2026-12-28']); assert.deepEqual(r['2026-12-04'], m('05:11 06:34 12:30 14:22 16:43 18:01'));
assert.deepEqual(readTimes(`<table>${row('28.12.2026', '05:25 06:49 11:55 14:30 16:51 18:10')}${row('2026-12-30', '05:26 06:49 11:56 14:31 16:52 18:11')}</table>`, now), { '2026-12-28': m('05:25 06:49 11:55 14:30 16:51 18:10'), '2026-12-30': m('05:26 06:49 11:56 14:31 16:52 18:11') });
assert.deepEqual(Object.keys(readTimes(`<h2>OCAK 2027</h2>${row('2', '05:27 06:50 11:57 14:33 16:55 18:13')}`, now)), ['2027-01-02'], 'only the number of the day'); assert.deepEqual(readTimes('<p>Bakım çalışması</p>', now), {});
assert.deepEqual(Object.keys(keepTimes({ '2026-12-01': 1, '2026-12-20': 2 }, { '2026-12-28': 3 }, now)), ['2026-12-20', '2026-12-28']);
console.log(`the calls to prayer: ${T.length} days of the office's table, at most ${far} minute beside it, and its page is read`);

// What happened while he studied is told inside the kingdom: lines that drop down, a bell with a number, and what is new marked in the chronicle.
import assert from 'assert/strict'; import { open, daysOf } from './hand.mjs'; import { events } from './town.mjs';
const now = Date.UTC(2026, 11, 26, 9), lang = process.env.LANG_ ?? 'en', X = await open({ code: process.env.CODE ?? null }), S = events({ now, days: 20 }), days = daysOf(26), by = (d, x) => { const h = Array(24).fill(0); h[8] = d.s > 3600 ? 3600 : d.s; h[9] = d.s - h[8]; h[11] = x; return { ...d, s: d.s + x, h, r: x ? [...d.r, x] : d.r }; }; const last = days.length - 1; days[last] = by(days[last], 0);
try {
  await X.p.waitForFunction('window.SPRealm'); await X.st(() => localStorage.clear());
  // the first visit: nothing is shouted at him, and nothing counts as new
  await X.start({ events: S, days, now, lang }); await X.wait(1500); assert.equal(await X.st(() => SPRealm.now.fresh().length), 0, 'at the first visit nothing is new');
  // he leaves, studies for a while, and two houses are finished
  const site = await X.st(() => { const R = SPRealm.now; R.rest(); return [...R.S.things.values()].filter(t => t.site).length; });
  const more = days.map((d, i) => i === last ? by(d, 2600) : d), S2 = [...S, ...[[60, 40], [72, 40]].map(([x, z], i) => ({ k: 'build', id: 'nn' + i, at: now + 60e3, kind: 'home', x, z, turn: 0, c: 9, g: {}, m: 20, st: days.at(-1).s }))];
  await X.st(() => { const s = JSON.parse(localStorage.getItem('realm.seen')); s.at -= 40 * 60e3; localStorage.setItem('realm.seen', JSON.stringify(s)); }); await X.p.reload(); await X.p.waitForFunction('window.SPRealm');
  await X.start({ events: S2, days: more, now: now + 45 * 60e3, lang }); await X.p.waitForFunction(() => document.querySelectorAll('.notes .toast').length > 0, { timeout: 60000, polling: 100 });
  const got = await X.st(() => ({ lines: [...document.querySelectorAll('.notes .toast')].map(x => x.innerText.trim()), fresh: SPRealm.now.fresh().map(e => e.k), bell: document.querySelector('.bell').className + '|' + document.querySelector('.bell .n').textContent })); console.log(site, got); await X.shot('notices-' + lang);
  assert.equal(got.lines.length, 2, 'the coins, and the two houses in one line'); assert.match(got.lines[1], /× [2٢]/); assert.equal(got.fresh.length, 2); assert.match(got.bell, /on\|2/);
  await X.st(() => { SPRealm.now.ui.queue = []; SPRealm.now.ui.shut(true); document.querySelector('.bell').click(); }); await X.wait(400); console.log(await X.st(() => [document.querySelectorAll('.lg.new').length, SPRealm.now.fresh().length, document.querySelector('.bell').className])); await X.shot('chronicle-' + lang);
  assert.equal(await X.st(() => SPRealm.now.fresh().length), 0, 'what he has read is not new any more'); assert.deepEqual(X.errors, []); console.log('ok');
} finally { await X.stop(); }

// The system takes the drawing away: while the kingdom is still being built, right after it opened, and long after. Every time the page has to ask for a new one, never to stand still behind the curtain.
import { open, daysOf, OUT } from './hand.mjs'; import { events } from './town.mjs'; import fs from 'fs'; import path from 'path'; import assert from 'assert/strict';
const code = fs.existsSync(path.join(OUT, 'new/realm.js')) ? path.join(OUT, 'new') : null, X = await open({ code, size: '1194x834' }); let n = 0; const ok = m => console.log('ok', ++n, m);
const ev = events({ now: Date.UTC(2026, 10, 12, 9) }), days = daysOf(), now = Date.UTC(2026, 11, 26, 9);
await X.p.evaluateOnNewDocument(() => { window.told = []; window.SPHost = { postMessage: m => window.told.push(m.t) }; window.hits = []; Object.defineProperty(window, 'theGl', { get: () => { const c = document.querySelector('canvas'); return c && c.getContext('webgl2'); } }); });
const begin = async () => { await X.p.reload(); await X.p.waitForFunction('window.SPRealm'); await X.st((days, events, now) => { SPRealm.start({ days, events, lang: 'en', now, hour: 10.5 }).catch(e => window.hits.push(e.message)); }, days, ev, now); }, cut = () => X.st(() => theGl.getExtension('WEBGL_lose_context').loseContext()), told = k => X.st(k => told.filter(q => q === k).length, k);
// while it is being built
await X.st(() => localStorage.clear()); await begin(); await X.p.waitForFunction('window.theGl', { timeout: 60000 }); assert.equal(await told('state'), 0); await cut(); await X.p.waitForFunction("told.includes('lost')", { timeout: 20000 }); await X.wait(9000);
assert.equal(await told('lost'), 1); assert.equal(await told('state'), 0); assert.deepEqual(await X.st(() => hits), []); ok('while it is built: a new page is asked for once, and the old one keeps quiet');
// it opens the next time, and is lost right after
await begin(); await X.p.waitForFunction("told.includes('state')", { timeout: 120000 }); assert.equal(await told('lost'), 0); ok('the next page opens'); await cut(); await X.p.waitForFunction("told.includes('lost')", { timeout: 20000 }); ok('right after the opening: the same');
// a third and a fourth time in a row: it says so
await begin(); await X.p.waitForFunction('window.theGl', { timeout: 60000 }); await cut(); await X.p.waitForFunction("told.includes('lost')", { timeout: 20000 }); await begin(); await X.p.waitForFunction('window.theGl', { timeout: 60000 }); await cut(); await X.p.waitForFunction("document.querySelector('.intro button')", { timeout: 20000 }); await X.wait(500);
assert.equal(await told('lost'), 0); assert.match(await X.st(() => document.querySelector('.intro').innerText), /Everything is saved/); await X.shot('lost-four'); await X.st(() => document.querySelector('.intro button').click()); assert.equal(await told('close'), 1); ok('four times in a row: it says so, and the button leads out');
// long after the opening nothing is counted
for (let i = 0; i < 2; i++) { await begin(); await X.p.waitForFunction("told.includes('state')", { timeout: 120000 }); await X.st(() => { SPRealm.now.opened -= 6e4; }); await cut(); await X.p.waitForFunction("told.includes('lost')", { timeout: 20000 }); assert.equal(await X.st(() => localStorage.getItem('realm.lost')), '[]'); } ok('later on it simply begins again, however often');
console.log(n + ' things'); await X.stop(); process.exit(0);

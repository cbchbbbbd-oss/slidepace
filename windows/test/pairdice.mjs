// Thousands of random histories of two devices: changes, files that cross each other, everything deleted and brought back from an old copy, clocks that differ, restarts.
// In the end both agree, and for every field the hour counts at which he changed it himself. (The iPad's half does the same in SlidePaceTests/TwinTests.swift.)
import assert from 'node:assert'; import { Twin } from '../src/model/twin.js'; import { dice } from './dice.mjs';
const FIELDS = { settings: ['theme', 'goal', 'week'], 'lesson:1': ['name', 'pages', 'done'], 'lesson:2': ['name', 'pages', 'done'], 'place:owl': ['v'], 'place:book': ['v'], current: ['committee'] }, DEFAULT = { settings: { theme: 'system', goal: '6', week: '30' } }, RECORD = w => w.startsWith('lesson:');
let worst = 0, checked = 0, restores = 0, late = 0;
for (let seed = 1; seed <= 4000; seed++) {
  const r = dice(seed), int = n => Math.floor(r() * n), one = a => a[int(a.length)]; let now = 1_000_000, id = 0;
  const make = (first, skew) => { const d = { first, skew, s: structuredClone(DEFAULT), file: null, copies: [] }; d.side = { state: () => structuredClone(d.s), apply: (what, f) => { const wait = []; for (const [k, v] of Object.entries(f)) { if (RECORD(what) && !d.s[what]) { wait.push(k); continue; } (d.s[what] ??= {})[k] = v; } return wait; } }; d.twin = new Twin(null, first); return d; };
  const D = { a: make(2, int(4000) - 2000), b: make(1, int(4000) - 2000) }, ever = {}; // the newest word that ever left a device
  const clock = d => now + d.skew, note = d => { for (const [w, f] of Object.entries(d.twin.words())) for (const [k, [at, v]] of Object.entries(f)) { const o = ((ever[w] ??= {})[k] ??= new Map()); o.set(v, Math.min(at, o.get(v) ?? Infinity)); } };
  // records exist on both from the beginning, as they come over with the backup
  for (const d of [D.a, D.b]) { for (const l of ['lesson:1', 'lesson:2']) d.s[l] = { name: 'L', pages: 10, done: null }; }
  D.a.s.current = { committee: 'x' };
  D.a.twin.scan(D.a.side, clock(D.a)); D.b.twin.scan(D.b.side, clock(D.b)); // both look at themselves when they are opened, before he can touch anything
  const send = d => { d.twin.scan(d.side, clock(d)); d.file = JSON.stringify({ state: d.s, words: d.twin.words() }); note(d); if (r() < 0.3) d.copies.push(d.file); }, hear = (d, o) => { if (!o.file) return; const f = JSON.parse(o.file); for (const l of ['lesson:1', 'lesson:2']) if (!d.s[l] && f.state[l]) d.s[l] = f.state[l]; d.twin.absorb(f.words, d.side, clock(d)); };
  const steps = 20 + int(60);
  for (let i = 0; i < steps; i++) {
    now += 200 + int(20000); const d = one([D.a, D.b]), o = d === D.a ? D.b : D.a, x = r();
    if (x < 0.45) { const w = one(Object.keys(FIELDS)); if (RECORD(w) && !d.s[w]) continue; (d.s[w] ??= {})[one(FIELDS[w])] = 'v' + ++id; if (r() < 0.7) { now += 1000; d.twin.scan(d.side, clock(d)); } }
    else if (x < 0.7) send(d); else if (x < 0.93) hear(d, o);
    else if (x < 0.97 && d.copies.length) { // everything deleted; it comes back from a copy of its own (perhaps an old one), and then what lies in Drive
      restores++; const first = d.first, n = make(first, d.skew), f = JSON.parse(one(d.copies)); n.copies = d.copies; n.file = d.file; if (r() < 0.6) n.twin.scan(n.side, clock(n)); for (const [w, v] of Object.entries(f.state)) n.s[w] = structuredClone(v); n.twin.absorb(f.words, n.side, clock(n)); if (d === D.a) D.a = n; else D.b = n; const own = n.file && JSON.parse(n.file); if (own) n.twin.absorb(own.words, n.side, clock(n));
    } else if (x < 1 && d.copies.length) { const f = JSON.parse(one(d.copies)); d.twin.absorb(f.words, d.side, clock(d)); late++; } // an old copy opened once more
    if (r() < 0.1) for (const q of [D.a, D.b]) q.twin = new Twin(q.twin.text(), q.first);
  }
  for (let k = 0; k < 3; k++) { now += 5000; send(D.a); hear(D.b, D.a); now += 5000; send(D.b); hear(D.a, D.b); }
  const clean = s => Object.fromEntries(Object.keys(s).sort().map(k => [k, Object.fromEntries(Object.keys(s[k]).sort().filter(f => s[k][f] !== null).map(f => [f, s[k][f]]))]));
  assert.deepEqual(clean(D.a.s), clean(D.b.s), `seed ${seed}: they do not agree`);
  for (const [w, f] of Object.entries(ever)) for (const [k, m] of Object.entries(f)) { checked++; const [v, at] = [...m].sort((p, q) => q[1] - p[1])[0]; // every value is said only once by him: the hour he said it counts, not the hour a copy came back
    assert.deepEqual(D.a.s[w]?.[k] ?? null, v ?? null, `seed ${seed}: ${w}.${k} should be ${v} (said at ${at}), is ${D.a.s[w]?.[k]} (${JSON.stringify(D.a.twin.known[w]?.[k])})`); }
  now += 5000; const before = JSON.stringify([D.a.twin.words(), D.b.twin.words()]); send(D.a); hear(D.b, D.a); send(D.b); hear(D.a, D.b); assert.equal(JSON.stringify([D.a.twin.words(), D.b.twin.words()]), before, `seed ${seed}: it never becomes quiet`);
}
console.log(`4000 histories, ${restores} restores, ${late} old copies opened again, ${checked} fields checked: both agree, and the last word always counts`);

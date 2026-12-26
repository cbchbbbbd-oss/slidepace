// The story of two devices (SlidePaceTests/Fixtures/twin.json), told to the laptop's half of the pair. The iPad's half hears the same one in SlidePaceTests/TwinTests.swift.
import assert from 'node:assert'; import fs from 'node:fs'; import { Twin, small, large } from '../src/model/twin.js';
const story = JSON.parse(fs.readFileSync(new URL('../../SlidePaceTests/Fixtures/twin.json', import.meta.url)));
const make = first => { const d = { s: {}, later: new Set(), twin: new Twin(null, first) }; d.side = { state: () => structuredClone(d.s), apply: (what, f) => { const wait = []; for (const [k, v] of Object.entries(f)) { if (d.later.has(what + '/' + k)) { wait.push(k); continue; } if (/^(lesson|subject|committee):/.test(what) && !d.s[what]) { wait.push(k); continue; } if (what.startsWith('picture:') && v === null) { delete d.s[what]; continue; } (d.s[what] ??= {})[k] = v; } return wait; } }; return d; };
const D = { a: make(2), b: make(1) }; let quietly = null, n = 0;
for (const [i, x] of story.steps.entries()) {
  const d = D[x.on], at = `step ${i} ${JSON.stringify(x)}`;
  if (x.add) d.s[x.add] = { ...x.fields }; else if (x.set) { d.s[x.set] = { ...(d.s[x.set] ?? {}), ...x.fields }; if (!x.record) d.twin.scan(d.side, x.now); } else if (x.look) d.twin.scan(d.side, x.now); else if (x.later) d.later.add(x.later + '/' + x.field); else if (x.ready) d.later.delete(x.ready + '/' + x.field); else if (x.remove) delete d.s[x.remove];
  else if (x.fetched) { d.s[x.fetched] = { [x.field]: x.value }; d.twin.settle(x.fetched, x.field, x.value); } else if (x.ahead) d.twin.known[x.ahead][x.field] = [x.at, x.value];
  else if (x.sync) { const before = JSON.stringify([D.a.twin.words(), D.b.twin.words()]); D.a.twin.scan(D.a.side, x.now); D.b.twin.absorb(JSON.parse(JSON.stringify(D.a.twin.words())), D.b.side, x.now); D.b.twin.scan(D.b.side, x.now + 1); D.a.twin.absorb(JSON.parse(JSON.stringify(D.b.twin.words())), D.a.side, x.now + 2); quietly = before === JSON.stringify([D.a.twin.words(), D.b.twin.words()]);
    // and both can be put away and taken up again at any time
    for (const k of ['a', 'b']) { const t = new Twin(D[k].twin.text(), D[k].twin.first); assert.deepEqual(t.words(), D[k].twin.words()); D[k].twin = t; } }
  else if (x.quiet) assert(quietly, at); else if (x.expect) { for (const k of ['a', 'b']) { const want = 'both' in x ? x.both : k in x ? x[k] : undefined; if (want === undefined) continue; const have = D[k].s[x.expect] ? D[k].s[x.expect][x.field] ?? null : 'missing'; assert.deepEqual(have, want, `${k}: ${at}`); n++; } }
}
assert.equal(small({ b: 1, a: [2, { d: 1, c: null }] }), 'json:{"a":[2,{"c":null,"d":1}],"b":1}'); assert.deepEqual(large('json:[1]'), [1]); assert.equal(small(undefined), null); assert.equal(large('x'), 'x');
// what nobody ever changed is as the iPad has it; what he changed here stays
{ const d = make(1); d.s['lesson:5'] = { name: 'Old', pages: 3 }; d.twin.scan(d.side, 10); d.s['lesson:5'].pages = 9; d.twin.scan(d.side, 20); assert.equal(d.twin.follow({ 'lesson:5': { name: 'New', pages: 4 }, 'lesson:6': { name: 'x' } }, d.side), 1); assert.deepEqual(d.s['lesson:5'], { name: 'New', pages: 9 }); assert.equal(d.twin.scan(d.side, 30), false); }
console.log(`the pair agrees (${n} times asked)`);

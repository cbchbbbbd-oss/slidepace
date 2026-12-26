// The arithmetic of the shelves, tried a few thousand times. Usage: node test/places.mjs
import assert from 'node:assert'; import { pack, plan, written, newer, widthOf } from '../src/places.js';

let seed = 5; const d = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const S = [[0, 1, 2].map(() => ({ left: -5.9, right: 5.9 })), [0, 1, 2].map(() => ({ left: -6, right: 6 }))];
const book = (id, sort, pose, o = {}) => { const t = 0.2 + d() * 0.4; return { id, sort, pose, w: { spine: t, face: 1.55, flat: 2.1 }, h: { spine: 2.1, face: 2.1, flat: t }, ...o }; };
const world = (books = 6, things = 23) => [...Array.from({ length: 13 }, (_, k) => book('month:' + k, 'month', 'spine', { year: 0 })), ...Array.from({ length: books }, (_, k) => book('book:' + k, k < 2 ? 'now' : 'done', k < 2 ? 'face' : 'spine')), ...Array.from({ length: things }, (_, k) => ({ id: 'thing:' + k, sort: 'thing', w: 0.7 + d() * 0.5, h: 1.2, spare: k > 20 }))];
/** Nothing stands in another thing, nothing hangs over the edge, nothing is lost. */
function sound(items, places, r, what) {
  const seen = new Set([...r.at.keys(), ...r.away]); for (const i of items) assert(seen.has(i.id), what + ': lost ' + i.id); for (const i of items) if (i.sort !== 'thing') assert(r.at.has(i.id), what + ': a book in the drawer ' + i.id);
  const on = new Map(); for (const [id, q] of r.at) { const k = q.on || `${q.c}/${q.r}`; if (!on.has(k)) on.set(k, []); on.get(k).push({ id, ...q }); assert(Number.isFinite(q.x) && Number.isFinite(q.lift), what); }
  for (const [k, l] of on) { l.sort((a, b) => a.x - b.x); for (let i = 1; i < l.length; i++) assert(l[i].x - l[i - 1].x >= (l[i].w + l[i - 1].w) / 2 - 1e-6, `${what}: ${l[i - 1].id} and ${l[i].id} on ${k}`); if (/^\d\//.test(k)) { const s = S[k[0]][k[2]], all = l.reduce((n, q) => n + q.w, 0); if (all <= s.right - s.left) for (const q of l) assert(q.x - q.w / 2 >= s.left - 1e-6 && q.x + q.w / 2 <= s.right + 1e-6, `${what}: ${q.id} hangs over ${k}`); } }
}

// side by side
assert.deepEqual(pack([{ x: 0, w: 1 }, { x: 3, w: 1 }], -5, 5), [0, 3]); { const [a, b] = pack([{ x: 0, w: 1 }, { x: 0.5, w: 1 }], -5, 5); assert(Math.abs(b - a - 1) < 1e-9 && Math.abs(a + 0.25) < 1e-9); } { const [a, b] = pack([{ x: 0, w: 1, m: 1e6 }, { x: 0.5, w: 1 }], -5, 5); assert(Math.abs(a) < 1e-4 && Math.abs(b - 1) < 1e-4, 'what he puts down stays where he puts it'); } { const l = pack([{ x: 4.9, w: 1 }, { x: 5, w: 1 }], -5, 5); assert(Math.abs(l[1] - 4.5) < 1e-9 && Math.abs(l[0] - 3.5) < 1e-9, 'not over the edge'); }

// by itself: as it always was
{ const items = world(), r = plan(items, {}, S); sound(items, {}, r, 'by itself'); const m = items.filter(i => i.sort === 'month').map(i => r.at.get(i.id)); assert(m.every(q => q.c === 0 && q.r === 1)); assert(Math.abs(m[0].x - m[0].w / 2 + m[12].x + m[12].w / 2) < 1e-6, 'the year stands in the middle'); assert(r.at.get('book:0').p === 'face' && r.at.get('book:0').r === 1 && r.at.get('book:3').r === 0); assert(['thing:21', 'thing:22'].every(k => r.away.includes(k)) && r.away.length < 6, 'two of a kind are not shown twice');
  // what is written down stands exactly there again
  const w = written(items, {}, r.at, 5); assert.equal(Object.keys(w).length, r.at.size); const r2 = plan(items, w, S); sound(items, w, r2, 'written'); for (const [id, q] of r.at) assert(Math.abs(r2.at.get(id).x - q.x) < 0.02 && r2.at.get(id).r === q.r && r2.at.get(id).c === q.c, id); assert.equal(Object.keys(written(items, w, r2.at, 6)).filter(k => Math.abs(w[k].x - r2.at.get(k).x) > 0.01).length, 0); }

// a thousand moves by a restless hand: nothing is ever lost, nothing overlaps
for (let round = 0; round < 60; round++) {
  const items = world(Math.floor(d() * 40), Math.floor(d() * 40)); let places = {};
  for (let n = 0; n < 40; n++) {
    const i = items[Math.floor(d() * items.length)], p = { c: d() > 0.5 ? 1 : 0, r: Math.floor(d() * 3), x: (d() - 0.5) * 13, at: n + 1 }; if (i.sort !== 'thing') p.p = ['spine', 'face', 'flat'][Math.floor(d() * 3)]; else if (d() < 0.1) { places = { ...places, [i.id]: { off: true, at: n + 1 } }; sound(items, places, plan(items, places, S), 'put away'); continue; } else if (d() < 0.3) p.s = 0.7 + d() * 0.7;
    const lying = items.filter(k => k !== i && places[k.id] && places[k.id].p === 'flat'); if (lying.length && d() < 0.5) { p.on = lying[Math.floor(d() * lying.length)].id; p.dx = (d() - 0.5) * 2; if (i.sort !== 'thing') p.p = 'flat'; }
    const next = { ...places, [i.id]: p }, r = plan(items, next, S, { hold: i.id }); sound(items, next, r, `move ${round}/${n}`); if (r.full.length) continue; if (!p.on) { const q = r.at.get(i.id); assert(q.c === p.c && q.r === p.r); const s = S[p.c][p.r]; if (p.x - q.w / 2 > s.left && p.x + q.w / 2 < s.right) { /* it may give way only where the others cannot */ } } places = { ...next, ...written(items, next, r.at, n + 1) }; const again = plan(items, places, S); sound(items, places, again, 'again'); for (const [id, q] of r.at) { const z = again.at.get(id); assert(z && z.c === q.c && z.r === q.r && Math.abs(z.x - q.x) < 0.03 && z.on === q.on, `${id} did not stay: ${JSON.stringify(q)} ${JSON.stringify(z)}`); }
  }
  // the newest month, a new book, a new prize: they find a place and move nobody to another shelf
  const more = [...items.slice(0, 13), book('month:13', 'month', 'spine', { year: 0 }), ...items.slice(13), book('book:new', 'now', 'face'), { id: 'thing:new', sort: 'thing', w: 1, h: 1.2 }], a = plan(items, places, S), b = plan(more, places, S); sound(more, places, b, 'newcomers'); for (const [id, q] of a.at) if (places[id] && !places[id].auto) { const z = b.at.get(id); assert(z && z.c === q.c && z.r === q.r, 'pushed to another shelf: ' + id); }
  // a book in his hand: what stood on it sinks and comes up again
  for (const [id, q] of a.at) if (q.on) { const g = plan(items, places, S, { gone: new Set([q.on]) }).at.get(id); assert(g.lift < q.lift && g.x === q.x); }
}
// lying in a circle: nobody hangs in the air
{ const items = [book('book:a', 'done', 'spine'), book('book:b', 'done', 'spine')], places = { 'book:a': { c: 1, r: 0, x: 0, p: 'flat', on: 'book:b' }, 'book:b': { c: 1, r: 0, x: 0, p: 'flat', on: 'book:a' } }; const r = plan(items, places, S); sound(items, places, r, 'circle'); assert(r.at.get('book:a').lift === 0 && r.at.get('book:b').lift === 0); }
assert.deepEqual(newer({ a: { x: 1, at: 5 }, b: { x: 1, at: 1 } }, { a: { x: 2, at: 4 }, b: { x: 2, at: 2 }, c: { x: 3, at: 1 } }), { a: { x: 1, at: 5 }, b: { x: 2, at: 2 }, c: { x: 3, at: 1 } }); void widthOf;
console.log('the shelves hold');

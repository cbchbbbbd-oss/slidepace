// Run with node Realm/bench/colony.mjs.
import { readFileSync } from 'node:fs'; import { registerHooks } from 'node:module';
import { dry, shoreNear, findSea } from '../src/way.js';
import assert from 'assert/strict'; import * as Q from '../src/rules.js'; import * as M from '../src/sea.js';
import { GOODS, FOOD } from '../src/catalog.js'; import { SHIPS, PORTS } from '../src/seas.js';
import { COLONYWORDS } from '../src/colonywords.js'; import * as C from '../src/colony.js';
const { SPOTS, COLONY: A, tend } = C, spots = Object.values(SPOTS), start = Date.UTC(2026, 11, 26, 7);
const worth = bag => Q.sum(Object.entries(bag), ([g, n]) => GOODS[g][1] * n), close = (x, y) => assert.ok(Math.abs(x - y) < 1e-7, x + ' != ' + y);
function kingdom() {
  const S = new Q.Reign([{ k: 'found', id: 'king', at: start }], [], start).S;
  S.purse = 5000; Object.assign(S.goods, { grain: 600, stone: 900, planks: 900, wood: 900, cloth: 900 });
  for (let i = 0; i < 20; i++) Q.settle(S, 'f' + i, 'villager', start);
  for (let i = 0; i < 8; i++) Q.settle(S, 'm' + i, 'sword', start);
  S.sea.since = S.h; S.sea.since0 = S.studied; S.sea.old = 1; S.sea.skins = 400; // a harbour of old and water skins enough
  for (const [i, kind] of ['dhow', 'dhow', 'tarida', 'royal'].entries()) S.sea.ships.set('s' + i, { id: 's' + i, kind, lv: 1, hurt: 0, trip: null, isle: null, site: null });
  return S;
}
const price = C.settlePrice(), first = { id: 'a', spot: 'Reef', ships: ['s0'], men: ['m0'], folk: 5, food: 6, water: 6, c: price.coins, g: price.goods };
const there = S => S.sea.colonies.get('a'), send = { colony: 'a', ships: ['s2'], men: ['m1'], folk: 1, food: { grain: 8 }, water: 8 }, line = { colony: 'a', ship: 's0', out: 'grain', want: 'pearls' };
function found(o = {}) { const S = kingdom(); A.settle(S, { ...first, ...o }); tend(S, 5.5); assert.ok(there(S).folk); return S; }
function build(S, kind) {
  const c = there(S), p = C.workPrice(S, c, kind), e = { colony: c.id, kind, c: p.coins, g: p.goods, m: p.minutes };
  assert.equal(C.lackBuild(S, e), null); A.cbuild(S, e); assert.ok(C.lackBuild(S, e));
  tend(S, p.minutes / 60 - 0.25); assert.ok(c.site); tend(S, 0.25); assert.equal(c.site, null);
}
function sound(x) {
  if (typeof x === 'number') assert.ok(Number.isFinite(x) && x >= 0, 'bad number ' + x);
  else if (x && typeof x === 'object') for (const y of x instanceof Map ? x.values() : Object.values(x)) sound(y);
}
assert.equal(spots.length, 8);
{
  // Use the bench's copy of three and the same home heights as the game.
  const three = import.meta.resolve('three'), hook = registerHooks({ resolve(k, ctx, next) { return k === 'three' ? { url: three, shortCircuit: true } : next(k, ctx); } });
  const { Land, SITES } = await import('../src/land.js'); hook.deregister();
  const L = new Land(), fetch = globalThis.fetch;
  globalThis.fetch = async k => new Response(readFileSync(new URL('../../SlidePace/Resources/Realm/' + k, import.meta.url)));
  try { await L.load(''); } finally { globalThis.fetch = fetch; }
  const home = shoreNear(L, 0, 320), quarters = new Set(), taken = SITES.map(s => [s.x, s.z]);
  for (const { id, at: [x, z] } of spots) {
    assert.ok(dry(L, x, z) && Math.max(Math.abs(x), Math.abs(z)) < 2048, id);
    // Across the whole 28 m clearing, at most one metre of rise in eight.
    const heights = [];
    for (let i = -14; i <= 14; i++) for (let j = -14; j <= 14; j++) if (i * i + j * j <= 196) heights.push(L.at(x + i, z + j));
    assert.ok(Math.min(...heights) > 1 && Math.max(...heights) - Math.min(...heights) <= 3.5, id);
    const s = shoreNear(L, x, z, 60);
    assert.ok(s && Math.hypot(s.x - x, s.z - z) <= 60 && L.at(s.x, s.z) <= -2.6, id);
    assert.ok(findSea(L, [home.x, home.z], [s.x, s.z]), id);
    assert.ok(taken.every(([a, b]) => Math.hypot(a - x, b - z) >= 170), id); taken.push([x, z]);
    if (Math.abs(x) > 1000 && Math.abs(z) > 1000) quarters.add([Math.sign(x), Math.sign(z)].join());
  }
  assert.equal(quarters.size, 4);
}
for (const [k, l] of Object.entries(COLONYWORDS)) assert.ok(l.length === 2 && /[a-z]/i.test(l[0]) && /[ء-ي]/.test(l[1]), k);
for (const p of spots) {
  assert.ok(p.way >= 3 && p.way <= 24 && p.near.every(k => PORTS[k]) && p.gives.every(g => GOODS[g]));
  const S = kingdom(), e = { ...first, spot: p.id };
  if (p.isle) { assert.deepEqual(C.lackSettle(S, e), ['cChart']); S.sea.states[p.isle].open = 0; }
  assert.equal(C.lackSettle(S, e), null);
}
{
  const S = kingdom(), was = structuredClone(S); tend(S, 100); assert.deepEqual(S, was);
  for (const o of [{ ships: ['gone'] }, { ships: ['s0', 's0'] }, { men: ['m0', 'm0'] }, { folk: -1 }, { water: 70 }, { food: { grain: 601 } }, { food: NaN }, { c: -1 }, { g: { wood: -2 } }]) A.settle(S, { ...first, ...o });
  assert.deepEqual(S, was); A.settle(S, first); const c = there(S);
  assert.equal(c.folk, 0); assert.equal(S.goods.grain, 594); assert.equal(M.moored(S).length, 3);
  tend(S, 2.74); assert.equal(c.folk, 0); tend(S, 0.01); assert.equal(c.folk, 5); assert.equal(c.food, 6);
  tend(S, 1); close(c.food, 6 - 0.05 * 5 - 0.06); close(c.water, c.food);
  tend(S, 1.75); assert.equal(M.moored(S).length, 4);
  A.csend(S, send); A.csend(S, send); assert.equal(S.goods.grain, 586);
  tend(S, 3.75); assert.equal(c.folk, 6); assert.deepEqual(c.men, ['m0', 'm1']);
  A.ccall(S, { colony: 'a', men: ['m0'] }); tend(S, 3); assert.equal(S.people.get('m0').trip, null); assert.deepEqual(c.men, ['m1']);
  A.cleave(S, { colony: 'a' }); tend(S, 4); assert.equal(S.people.size, was.people.size); assert.equal(M.moored(S).length, 4); assert.ok(!S.people.get('m1').trip);
}
{
  const S = found({ food: 0.01, water: 0 }), c = there(S); assert.equal(c.food, 0); assert.equal(c.water, 0);
  assert.ok(c.mood < 75 && c.folk === 5); tend(S, 12); assert.equal(c.folk, 4);
  tend(S, 30); assert.equal(c.folk, 1); sound(c);
  const T = found(), d = there(T); build(T, 'well'); build(T, 'field'); tend(T, 24);
  assert.ok(d.folk > first.folk && d.folk === C.homes(d) && d.mood > 75 && d.food > 6 && d.water > 6);
}
{
  const S = found(), c = there(S); tend(S, 4); A.csend(S, send); tend(S, 4);
  assert.equal(c.folk, C.homes(c)); assert.equal(c.people.length, c.folk);
  const q = S.sea.ships.get('s0'); A.cline(S, line); S.purse = 0;
  const food = S.goods.grain; tend(S, 1); assert.equal(S.goods.grain, food); assert.equal(c.line.done, 0);
  S.purse = 2; tend(S, 0.25); assert.ok(c.line.done && q.trip);
  S.sea.ships.delete('s0'); tend(S, 0.25); assert.equal(c.line, null);
}
{
  const S = found({ food: 0, water: 0 }), c = there(S); A.cline(S, line);
  const a = C.line(S, c), grain = S.goods.grain;
  assert.ok(a.food > 0 && a.water > 0 && !a.worth);
  tend(S, a.way); close(grain - S.goods.grain, a.food); close(c.food, a.food); close(c.water, a.water);
  tend(S, a.way); assert.equal(Q.stock(S, 'pearls'), 0); S.purse = 0;
  tend(S, a.hours); assert.equal(c.line.done, 0); assert.equal(Q.stock(S, 'pearls'), 0);
}
{
  const S = found({ spot: 'Grove' }), c = there(S), q = S.sea.ships.get('s1');
  const a = C.line(S, c, { ship: q.id }), foreign = 2 * Math.ceil(M.sailing(S, 'Tunis', [q]) / 15) / 4;
  assert.equal(a.hours, foreign); assert.equal(a.coins, C.seaWages(foreign) / 2);
}
{
  const S = found(); A.cline(S, line); A.cbuild(S, { colony: 'a', kind: 'wall' });
  A.settle(S, { ...first, id: 'b', ships: ['s1'], spot: 'Flats', men: ['m1'] });
  const T = structuredClone(S); tend(S, 100);
  for (let i = 0; i < 100; i++) for (const h of [0.19, 0.03, 0.001, 0.6, 0.179]) tend(T, h);
  assert.deepEqual(T, S); sound(S.sea.colonies); assert.ok(S.sea.lastColony);
}
// Count only what has actually reached home. Pay for every ration and every crossing.
{
  const S = found(), c = there(S), cost = price.coins + worth(price.goods), pay = S.purse;
  assert.ok(cost >= 60 && cost <= 90); A.cline(S, line);
  const a = C.line(S, c), q = S.sea.ships.get('s0');
  assert.ok(a.hours * 60 < 2 * M.sailing(S, 'Tunis', [q]));
  assert.equal(a.coins, C.seaWages(a.hours) / 2); assert.ok(a.worth > a.coins && a.coins > 0);
  tend(S, a.hours); close(pay - S.purse, a.coins); assert.ok(S.goods.pearls > 0);
  let h = a.hours + 5.5;
  const net = () => S.goods.pearls * GOODS.pearls[1] - (pay - S.purse) - (600 - S.goods.grain) * GOODS.grain[1];
  while (net() < cost && h < 50) { tend(S, 0.25); h += 0.25; }
  console.log('first settlement', cost, 'coins, paid back after', h, 'hours of study'); assert.ok(h <= 45);
  assert.equal(C.shortcut(S, 'Tunis'), 1); build(S, 'quay'); build(S, 'quay');
  assert.ok(C.shortcut(S, 'Tunis') < 1); assert.equal(C.shortcut(S, 'Basra'), 1);
  A.cline(S, { colony: 'a', ship: null }); tend(S, a.hours); assert.equal(c.line, null); assert.equal(q.trip, null); assert.equal(C.shortcut(S, 'Tunis'), 1);
}
// A wall and a full guard keep the same watch for many years on every shore.
function reasons(r) {
  const part = k => Q.sum(r.why, ([factor, n, sign]) => { assert.ok(COLONYWORDS[factor]); return sign === k ? n : 0; });
  assert.equal(part('good'), r.def); assert.equal(part('bad'), r.power); assert.equal(r.won, r.def >= r.power); sound(r);
}
for (const p of spots) {
  const S = kingdom(); if (p.isle) S.sea.states[p.isle].open = 0;
  A.settle(S, { ...first, spot: p.id, ships: ['s3'] }); tend(S, p.way);
  const c = there(S); for (let i = 0; i < 3; i++) build(S, 'wall');
  for (const k of ['well', 'field']) build(S, k);
  assert.equal(C.workPrice(S, c, 'wall'), null);
  const n = 120;
  for (let i = 0; i < n; i++) {
    tend(S, c.next - c.h - 6.25); assert.equal(c.raid, null);
    tend(S, 0.25); assert.equal(c.raid.h, c.h + 6); assert.equal(c.raid.state, p.isle);
    tend(S, 5.75); assert.ok(c.raid); tend(S, 0.25); assert.equal(c.raid, null);
    const r = S.sea.lastColony; assert.equal(r.h, c.h); reasons(r); assert.ok(r.won);
  }
  assert.ok(Math.abs(c.h / n / p.wind - 1) < 0.05);
  for (const k of ['well', 'field', 'market', 'quay']) while (c.works[k] < 3) build(S, k);
  tend(S, 320); assert.equal(c.folk, p.folk);
  const stock = worth(c.goods); tend(S, 24); const v = (worth(c.goods) - stock) / 240;
  assert.ok(v > 0.1 && v <= 0.3); sound(c);
  // Start with an empty storehouse so old stock cannot inflate the day's takings.
  c.goods = {}; S.sea.ships.set('big', { id: 'big', kind: 'baghlah', lv: 3, hurt: 0 });
  A.cline(S, { colony: c.id, ship: 'big' });
  const a = C.line(S, c), was = { ...S.goods }; tend(S, a.hours);
  for (const [g, n] of Object.entries(a.brings)) close(Q.stock(S, g) - (was[g] ?? 0), n);
  const before = worth(S.goods) + S.purse; tend(S, 10 * a.hours);
  const share = (worth(S.goods) + S.purse - before) / (10 * a.hours * 10);
  assert.ok(Math.abs(share - 0.15) <= 0.03, p.id + ' share ' + share);
}
{
  const S = found({ men: [] }), c = there(S); build(S, 'field'); build(S, 'well');
  tend(S, c.next - c.h); const r = S.sea.lastColony; reasons(r);
  assert.ok(!r.won && r.folk > 0 && c.folk > 0 && r.goods.pearls > 0 && c.goods.pearls > 0);
  A.cline(S, line); tend(S, c.next - c.h); assert.ok(S.sea.lastColony.taken); reasons(S.sea.lastColony);
  assert.equal(S.sea.colonies.size, 0); tend(S, 3); assert.equal(M.moored(S).length, 4); assert.equal(S.people.size, 20 + 8 - first.folk + c.folk);
}
// Replay late orders, including orders for ships which have since gone.
{
  const S = kingdom(), l = [], kinds = Object.keys(A); let n = 0;
  const pick = a => a[Math.floor(Q.luck('orders', ++n) * a.length)];
  let made = 0, gone = 0;
  for (let i = 0; i < 6000; i++) {
    const ship = pick(['s0', 's1', 's2', 's3']), q = S.sea.ships.get(ship);
    if (i % 41 === 0 && q) { S.sea.ships.delete(ship); gone++; }
    if (i % 17 === 0 && !q) S.sea.ships.set(ship, { id: ship, kind: pick(Object.keys(SHIPS)), lv: 1, hurt: 0, trip: null, isle: null });
    const ids = [...S.sea.colonies?.keys() ?? []], colony = pick(ids.length ? ids : ['none']), k = pick(kinds);
    const e = { k, id: 'z' + i, colony, spot: pick(spots).id, ships: [ship], men: pick([[], ['m0'], ['gone'], [], ['m1']]), folk: pick([1, 2, 4, 0, -1]), food: pick([1, 4, {}, 0, NaN]), water: pick([0, 3, 5]), kind: pick(['well', 'field', 'wall', 'quay', 'market', '__proto__']), name: pick(['Noor', null]), ship: pick([ship, ship, null]), out: pick(FOOD) };
    l.push(e);
    for (const x of [e, e, pick(l)]) { const before = S.sea.colonies?.size ?? 0; A[x.k](S, x); if (S.sea.colonies?.size > before) made++; }
    tend(S, pick([0.01, 0.25, 2, 6])); sound(S.sea.colonies); sound(S.sea.returning); sound(S.goods); sound(S.purse);
  }
  assert.ok(made > 10 && gone > 10); console.log('18000 orders,', made, 'settlements,', gone, 'ships gone');
}
console.log('colony ok');

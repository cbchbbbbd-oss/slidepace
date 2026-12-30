// Run with node Realm/bench/seaworks.mjs. Load the rules first, as the sea knows the shore too.
import * as Q from '../src/rules.js'; import assert from 'assert/strict';
import { GOODS } from '../src/catalog.js'; import { SKILLS } from '../src/skills.js';
import { WORKS7, REASONS7, SEAWORKS as A, toll, lackWork, price, upPrice, mendPrice, build, gauntlet, spring, warning, shine, calmer } from '../src/seaworks.js';

const kinds = ['light', 'chain', 'stakes', 'pots', 'nets', 'decoy', 'buoys'], goods = ['iron', 'planks', 'oil', 'cloth', 'stone', 'tools'];
const start = 1800000000000, found = { k: 'found', id: 'king', at: start }, raid = { id: 'ships', power: 400 }, coast = { way: 'landing', fog: true };
function equip(S) {
  S.purse = 5000; for (const g of goods) S.goods[g] = 900;
  for (const b of Object.values(WORKS7)) S.skills.set(b.skill, { h: S.h });
  S.sea.since = S.h; S.things.set('port', { id: 'port', kind: 'harbour', level: 2 });
  return S;
}
const kingdom = () => equip(new Q.Reign([found], [], start).S);
const quote = p => ({ c: p.coins, g: p.goods, m: p.minutes });
const order = (S, kind, id = kind, x = 40 * (S.sea.works?.size ?? 0)) => ({ id, kind, x, z: 600, ...quote(price(S, kind)) });
const work = (S, id) => S.sea.works?.get(id);
function put(S, kind, id = kind) {
  const e = order(S, kind, id); assert.equal(lackWork(S, kind, e.x, e.z), null);
  A.seawork(S, e); const w = work(S, id); assert.ok(w); return w;
}
function unchanged(S, f) { const before = structuredClone(S); f(); assert.deepEqual(S, before); }
function finite(x) {
  if (typeof x === 'number') assert.ok(Number.isFinite(x));
  else if (x && typeof x === 'object') for (const y of x instanceof Map ? x.values() : Object.values(x)) finite(y);
}

// Neither reading nor a rejected order leaves so much as an empty map.
{
  const S = new Q.Reign([found], [], start).S;
  unchanged(S, () => {
    for (const k of kinds) {
      assert.deepEqual(lackWork(S, k, 0, 0), ['since', 0]); A.seawork(S, order(S, k));
      const b = WORKS7[k]; assert.deepEqual(price(S, k), { coins: b.c, goods: b.g, minutes: b.m });
    }
    assert.equal(price(S, 'missing'), null); assert.equal(upPrice(S), null); assert.equal(mendPrice(S), null);
    for (const act of Object.values(A)) { act(S, {}); act(S, { id: 'gone', eid: 'later' }); }
    build(S, 500); assert.equal(warning(S), 0); assert.equal(shine(S, 75.5), 75.5); assert.equal(calmer(S), 1);
    const r = gauntlet(S, raid, coast); assert.deepEqual(r, { power: 400, was: 400, steps: [], warn: 0 }); spring(S, r);
  });
  assert.ok(!Object.hasOwn(S.sea, 'works'));
}

assert.deepEqual(Object.keys(WORKS7).sort(), kinds.slice().sort());
for (const k of kinds) {
  const b = WORKS7[k], S = kingdom(); assert.ok(SKILLS[b.skill]);
  for (const pair of [b.n, b.d]) { assert.equal(pair.length, 2); assert.match(pair[0], /[a-z]/i); assert.match(pair[1], /[ء-ي]/); }
  for (const g of Object.keys(b.g)) assert.ok(goods.includes(g) && GOODS[g]);
  S.skills.delete(b.skill); assert.deepEqual(lackWork(S, k, 0, 0), ['skill', SKILLS[b.skill].st]);
  unchanged(S, () => A.seawork(S, order(S, k))); S.skills.set(b.skill, { h: 0 });
  for (let i = 0; i < b.most; i++) {
    const p = price(S, k), before = structuredClone(S.goods), purse = S.purse, spent = S.spent, scale = n => Math.round(n * 1.2 ** i);
    assert.equal(p.coins, scale(b.c)); assert.equal(p.minutes, scale(b.m));
    const w = put(S, k, k + i);
    assert.deepEqual(w, { id: k + i, kind: k, x: i * 40, z: 600, turn: 0, lv: 1, need: p.minutes, done: 0, hurt: 0, h: S.h });
    assert.equal(S.purse, purse - p.coins); assert.equal(S.spent, spent + p.coins);
    for (const [g, n] of Object.entries(b.g)) before[g] -= scale(n);
    assert.deepEqual(S.goods, before); assert.equal(upPrice(S, w), null); assert.equal(mendPrice(S, w), null);
  }
  assert.deepEqual(lackWork(S, k, 800, 0), ['most', b.most]); unchanged(S, () => A.seawork(S, order(S, k)));
  build(S, 5000); for (const w of S.sea.works.values()) if (k === 'buoys') assert.equal(upPrice(S, w), null);
}
{
  const S = kingdom(), t = S.things.get('port');
  t.level = 1; assert.deepEqual(lackWork(S, 'chain', 0, 0), ['haven', 2]);
  t.level = 2; t.site = {}; unchanged(S, () => A.seawork(S, order(S, 'chain')));
  t.site = null; assert.equal(lackWork(S, 'chain', 0, 0), null); assert.equal(WORKS7.chain.most, 1);
  assert.equal(lackWork(S, 'nets', 720, -960), null); assert.deepEqual(lackWork(S, 'nets', 721, -960), ['far', 1200]);
  put(S, 'stakes'); assert.deepEqual(lackWork(S, 'nets', 23, 632), ['near', 40]); assert.equal(lackWork(S, 'nets', 24, 632), null);
  unchanged(S, () => A.seawork(S, order(S, 'nets', 'near', 39)));
}

// A quote is for this job only. No partial payment, spare goods, or bad numbers.
function reject(S, act, e) {
  const g = Object.keys(e.g)[0];
  for (const key of Object.keys(e)) {
    if (['c', 'g', 'm'].includes(key)) continue; /* the price is worked out by the rules */
    const bad = [undefined, null, NaN, Infinity, '', {}, []];
    if (key !== 'id' && key !== 'eid') bad.push('12');
    for (const v of bad) unchanged(S, () => act(S, { ...e, [key]: v }));
  }
  const purse = S.purse, n = S.goods[g];
  S.purse = e.c - 1; unchanged(S, () => act(S, e)); S.purse = purse;
  S.goods[g] = e.g[g] - 1; unchanged(S, () => act(S, e)); S.goods[g] = n;
  finite(S);
}
{
  const S = kingdom(), e = order(S, 'nets');
  reject(S, A.seawork, e);
  for (const kind of ['toString', '__proto__', 'constructor', 'gone']) unchanged(S, () => A.seawork(S, { ...e, kind }));
  S.purse = 0; A.seawork(S, e, { total: e.c }); assert.equal(S.purse, -e.c);
  S.purse = 1000; unchanged(S, () => { A.seawork(S, e); A.seawork(S, order(S, 'nets', e.id, 200)); });
  unchanged(S, () => { for (const m of [NaN, '90', undefined, Infinity, -90, 0]) build(S, m); });
  const drop = { id: e.id, eid: 'remove' };
  unchanged(S, () => { A.seadrop(S, { id: e.id }); A.seadrop(S, { ...drop, eid: e.id }); });
  A.seadrop(S, drop); assert.equal(S.sea.works.size, 0);
  unchanged(S, () => { A.seadrop(S, drop); A.seawork(S, e); A.seaup(S, { ...e, eid: 'later' }); A.seamend(S, { ...e, eid: 'later' }); });
}

// Equal hours go by id. A crew can start another job in the same study period.
{
  const S = kingdom(), a = put(S, 'pots', 'z'); S.h++;
  const c = put(S, 'light', 'b'), b = put(S, 'nets', 'a'), T = structuredClone(S);
  build(S, 10); assert.deepEqual([a.done, b.done, c.done], [10, 10, 0]);
  build(S, 40); assert.deepEqual([a.done, b.done, c.done], [45, 50, 5]);
  build(T, 50); assert.deepEqual(S, T); assert.equal(warning(S), 0);
  assert.deepEqual(gauntlet(S, raid, coast).steps.map(x => x.id), ['z']);
}
{
  const S = kingdom(), bells = put(S, 'buoys'); build(S, bells.need);
  assert.equal(warning(S), 4); assert.equal(shine(S, 100), 100); assert.ok(calmer(S) < 1);
  const light = put(S, 'light'), chain = put(S, 'chain');
  for (let lv = 1; lv <= 3; lv++) {
    assert.equal(warning(S), 4); build(S, 5000);
    assert.equal(light.lv, lv); assert.equal(warning(S), 8 * lv); assert.equal(gauntlet(S, raid, coast).warn, 8 * lv);
    assert.equal(shine(S, 100), 100 - 2 * lv); assert.ok(shine(S, 9) >= 9 * 0.94);
    assert.equal(chain.lv, lv); assert.ok(calmer(S) >= 0.8 && calmer(S) < 1);
    for (const w of [light, chain]) {
      const p = upPrice(S, w);
      if (lv >= 3) { assert.equal(p, null); continue; }
      const e = { id: w.id, eid: w.id + lv, ...quote(p) }; reject(S, A.seaup, e);
      const purse = S.purse; A.seaup(S, e); assert.equal(S.purse, purse - e.c); assert.equal(w.done, 0); assert.equal(w.need, e.m);
      unchanged(S, () => A.seaup(S, e));
    }
  }
  assert.equal(calmer(S), 0.8);
}

// Only what actually stopped ships takes wear. Looking at the report costs nothing.
{
  const S = kingdom(), orders = ['chain', 'stakes', 'nets', 'pots', 'decoy'];
  for (const k of orders) put(S, k);
  const day = { way: 'landing' }, hit = (r, k) => r.steps.find(s => s.kind === k)?.took ?? 0;
  assert.deepEqual(gauntlet(S, raid, day).steps, []); build(S, 2000);
  const r = gauntlet(S, raid, day), small = gauntlet(S, raid, { way: 'night', night: true });
  unchanged(S, () => assert.deepEqual(gauntlet(S, raid, day), r));
  assert.notDeepEqual(gauntlet(S, { ...raid, id: 'another' }, day), r);
  assert.ok(hit(r, 'chain') && hit(gauntlet(S, raid, { way: 'broadside' }), 'chain'));
  assert.equal(hit(small, 'chain'), 0); assert.equal(hit(gauntlet(S, raid, { way: 'other' }), 'chain'), 0);
  assert.equal(hit(r, 'decoy'), 0); { const t = toll(raid, r, 7, 4); assert.equal(t.sunk, 3); assert.equal(Q.sum(t.steps, s => s.sunk), 3); assert.ok(t.steps.every(s => s.sunk + s.holed > 0 && s.men > 0) && t.holed <= 4); } assert.ok(hit(small, 'decoy') && hit(gauntlet(S, raid, { fog: true }), 'decoy'));
  assert.ok(hit(small, 'stakes') > 0 && hit(small, 'stakes') < hit(r, 'stakes'));
  assert.ok(hit(r, 'pots') && hit(r, 'nets')); spring(S, r);
  assert.ok(!work(S, 'pots')); assert.equal(work(S, 'decoy').hurt, 0);
  const net = work(S, 'nets'), chain = work(S, 'chain');
  assert.ok(chain.hurt > 0 && chain.hurt < net.hurt && chain.hurt < work(S, 'stakes').hurt);
  assert.equal(upPrice(S, chain), null); assert.ok(hit(gauntlet(S, raid, day), 'nets') < hit(r, 'nets'));
  unchanged(S, () => A.seawork(S, order(S, 'pots', 'pots', 900)));
  const e = { id: net.id, eid: 'patch', ...quote(mendPrice(S, net)) }; reject(S, A.seamend, e);
  const purse = S.purse; A.seamend(S, e); assert.equal(S.purse, purse - e.c);
  assert.equal(net.done, 0); assert.equal(net.need, e.m); assert.equal(mendPrice(S, net), null);
  assert.equal(hit(gauntlet(S, raid, day), 'nets'), 0); build(S, e.m); assert.equal(net.hurt, 0);
  spring(S, gauntlet(S, raid, day)); assert.deepEqual(quote(mendPrice(S, net)), { c: e.c, g: e.g, m: e.m });
  unchanged(S, () => { A.seamend(S, e); A.seadrop(S, { id: chain.id, eid: e.eid }); });
  for (let i = 0; i < 30; i++) spring(S, gauntlet(S, raid, day));
  for (const k of ['chain', 'stakes', 'nets']) { assert.equal(work(S, k).hurt, 1); assert.equal(hit(gauntlet(S, raid, day), k), 0); }
  finite(S);
}
{
  const S = kingdom();
  for (let i = 0; i < WORKS7.pots.most; i++) put(S, 'pots', 'jar' + i);
  build(S, 1000);
  const r = gauntlet(S, raid, coast); assert.equal(r.power, 300); assert.ok(r.steps.length < WORKS7.pots.most);
  spring(S, r);
  for (let i = 0; i < WORKS7.pots.most; i++) assert.equal(S.sea.works.has('jar' + i), !r.steps.some(s => s.id === 'jar' + i));
}

// Register only in this bench. Reign puts earlier orders before later ones, even on a second device.
{
  Object.assign(Q.ACT, A, { equip, minutes: (S, e) => build(S, e.m), attack: S => spring(S, gauntlet(S, raid, coast)) });
  const events = [found, { k: 'equip', id: 'equip', at: start + 1 }], S = kingdom();
  function deed(k, data) {
    const e = { k, ...data, at: start + events.length }; events.push(e); Q.ACT[k](S, e);
  }
  deed('seawork', order(S, 'light')); deed('seawork', order(S, 'nets', 'a')); deed('seawork', order(S, 'nets', 'b'));
  deed('minutes', { id: 'first', m: 500 }); deed('attack', { id: 'raid' });
  deed('seaup', { id: 'light', eid: 'higher', ...quote(upPrice(S, work(S, 'light'))) });
  deed('seamend', { id: 'a', eid: 'mend', ...quote(mendPrice(S, work(S, 'a'))) });
  deed('seadrop', { id: 'b', eid: 'gone' }); deed('minutes', { id: 'second', m: 1000 });
  const replay = l => new Q.Reign(l, [], start + 100).S, T = replay(events);
  assert.deepEqual(T, replay([...events, ...events].reverse())); assert.deepEqual(T.sea.works, S.sea.works);
  assert.equal(T.purse, S.purse); assert.equal(T.spent, S.spent); assert.deepEqual(T.goods, S.goods);
  assert.equal(warning(T), 16); assert.equal(work(T, 'a').hurt, 0); assert.ok(!work(T, 'b'));
}

// Every subset, from an empty shore to every available position filled.
let raids = 0, capped = 0, single = 0;
const reasons = new Set();
for (let mask = 0; mask < 2 ** kinds.length; mask++) {
  const S = kingdom(), deeds = [];
  for (const [j, k] of kinds.entries()) if (mask & (1 << j)) {
    for (let i = 0; i < WORKS7[k].most; i++) {
      const e = order(S, k, k + i); deeds.push(e); A.seawork(S, e); assert.ok(work(S, e.id));
    }
  }
  const T = kingdom();
  for (const k of kinds.slice().reverse()) for (const e of deeds) if (e.kind === k) A.seawork(T, e);
  build(S, 5000); build(T, 5000); assert.deepEqual(S, T);
  const before = structuredClone(S);
  for (let i = 0; i < 400; i++) {
    const power = 40 + Math.round(860 * i / 399), q = { id: 'fleet' + i, power };
    const sky = { way: ['landing', 'broadside', 'night', 'other'][i % 4], night: !!(i & 4), fog: !!(i & 8) };
    const r = gauntlet(S, q, sky), by = {};
    assert.deepEqual(r, gauntlet(T, q, sky)); assert.equal(r.was, power); assert.equal(r.warn, warning(S));
    assert.equal(r.power + Q.sum(r.steps, s => s.took), power); assert.ok(r.power <= power && power - r.power <= power * 0.55);
    if (power - r.power === Math.floor(power * 0.55)) capped++;
    for (const s of r.steps) {
      assert.equal(work(S, s.id).kind, s.kind); assert.ok(Number.isInteger(s.took) && s.took > 0); reasons.add(s.what);
      by[s.kind] = (by[s.kind] ?? 0) + s.took; assert.ok(by[s.kind] <= power / 4);
      if (by[s.kind] === Math.floor(power / 4)) single++;
    }
    raids++;
  }
  assert.deepEqual(S, before);
}
assert.ok(capped && single); assert.equal(raids, 51200);
assert.deepEqual([...reasons].sort(), Object.keys(REASONS7).sort());
for (const pair of Object.values(REASONS7)) {
  assert.equal(pair.length, 2); assert.match(pair[0], /[a-z]/i); assert.match(pair[1], /[ء-ي]/);
  for (const s of pair) assert.ok([2, 3].includes(s.split(' ').length));
}
console.log('Seaworks passed:', raids, 'raids across 128 shores, both limits reached.');

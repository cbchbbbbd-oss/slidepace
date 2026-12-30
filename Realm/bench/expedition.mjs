//   node expedition.mjs
import * as Q from '../src/rules.js'; import assert from 'assert/strict';
import * as X from '../src/expedition.js'; import { EXPEDITIONS, FAMILIES, SETS, TREASURES } from '../src/expeditionwords.js';
import { GOODS, TRADES } from '../src/catalog.js'; import { TREASUREWORDS } from '../src/treasurewords.js';

const both = a => {
  assert.equal(a.length, 2); assert.match(a[0], /[a-z]/i); assert.match(a[1], /[ء-ي]/);
  for (const s of a) assert.doesNotMatch(s, /[!ً-ٟ٠-٩]|الماي|هني|يديدة/);
};
const unique = l => assert.equal(new Set(l).size, l.length);
assert.equal(EXPEDITIONS.length, 24); assert.equal(TREASURES.length, 40);
unique([...EXPEDITIONS, ...TREASURES].map(x => x.id)); unique(EXPEDITIONS.flatMap(x => x.letters.map(l => l.d[0])));
assert.equal(Object.keys(SETS).length, 8); assert.equal(Object.keys(FAMILIES).length, 6);
for (const a of Object.values(TREASUREWORDS)) both(a);
for (const [k, n] of Object.entries(FAMILIES)) { both(n); assert.equal(EXPEDITIONS.filter(x => x.family === k).length, 4); }
for (const [k, x] of Object.entries(SETS)) {
  both(x.n); both(x.d); assert.equal(TREASURES.filter(q => q.set === k).length, 5);
  for (const v of Object.values(x.fx)) assert.ok(v !== 1 && v >= 0.94 && v <= 1.06);
}
for (const q of TREASURES) {
  both(q.n); both(q.d); assert.match(q.pic, /^[a-zA-Z ]+$/); assert.ok([1, 2, 3, 4].includes(q.rarity));
}
const trades = ['builder', 'hunter', 'scholar', 'healer', 'fisher', 'merchant', 'spear', 'farmer', 'farmer', 'farmer', 'farmer'];
const men = trades.slice(0, 7), first = EXPEDITIONS[0];
assert.equal(first.hours, 20); assert.equal(EXPEDITIONS.at(-1).hours, 1000);
for (const [i, x] of EXPEDITIONS.entries()) {
  both(x.n); both(x.end); assert.ok(!i || x.hours > EXPEDITIONS[i - 1].hours);
  assert.ok(x.need >= 180 && x.need <= 720); assert.equal(x.letters.length, 3);
  assert.equal(x.finds.length, 2); unique(x.finds); assert.ok(x.finds.every(k => TREASURES.some(q => q.id === k)));
  for (const l of x.letters) {
    both(l.d); assert.ok([2, 3].includes(l.choices.length));
    for (const c of l.choices) { both(c.n); assert.ok(c.trade === 'soldier' || TRADES[c.trade]); assert.ok(GOODS[c.good]); }
  }
}

function town() {
  const S = Q.fresh(); S.h = 1; S.studied = 1200; S.purse = 5000; S.goods = { grain: 5000, tools: 1 };
  for (const [i, k] of trades.entries()) Q.settle(S, i < men.length ? k : 'p' + i, k, 1);
  return S;
}
const { embark, replyExpedition, exhibit } = X.EXPEDITION;
const start = { id: 'road', to: first.id, men, good: 'tools' };
const S = town(), all = [...S.people.keys()];
for (const l of [men.slice(0, 3), all, [...men, men[0]], [...men, 'lost'], men.slice(1)]) embark(S, { ...start, men: l });
assert.equal(X.lackExpedition(S, first.id, all.slice(0, 10)), null);
for (const k of ['trip', 'sore', 'isle']) { const p = S.people.get('spear'); p[k] = 9; embark(S, start); delete p[k]; }
S.studied--; embark(S, start); S.studied++;
S.purse = 25; embark(S, start); S.purse = 5000; S.goods.grain = 20; embark(S, start); S.goods.grain = 5000;
embark(S, { ...start, good: 'cloth' }); exhibit(S, { item: 'bell' });
assert.equal(S.expedition, undefined); assert.equal(S.spent, 0); assert.equal(S.goods.tools, 1);
assert.ok(X.locked(S, EXPEDITIONS[1].id)); assert.equal(Q.free(S).length, 1);
embark(S, { ...start, c: 0, g: {} }); embark(S, start);
assert.equal(S.purse, 4974); assert.equal(S.spent, 26); assert.equal(S.goods.grain, 4979); assert.equal(S.goods.tools, 0);
assert.equal(Q.free(S).length, 0); assert.equal(Q.totals(S).builders, 0); assert.equal(X.available(S).length, 4);
const answer = { trip: start.id, i: 0, choice: 1 };
X.expedition(S, 59.5); replyExpedition(S, answer); assert.equal(X.letter(S), null);
X.expedition(S, 0.5); const l = X.letter(S); assert.equal(l.choices[1].chance, 83); assert.equal(l.choices[0].chance, 65);
S.h += 500; X.expedition(S, 9999);
for (const bad of [{ trip: 'another' }, { i: 1 }, { choice: 4 }, { choice: null }]) replyExpedition(S, { ...answer, ...bad });
assert.deepEqual(X.letter(S), l); assert.equal(S.expedition.away.done, 60);
replyExpedition(S, answer); replyExpedition(S, answer); X.expedition(S, 59); assert.equal(X.letter(S), null);
X.expedition(S, 400); assert.equal(X.letter(S).i, 1); assert.equal(S.expedition.away.done, 120);
replyExpedition(S, answer); assert.equal(X.letter(S).i, 1);

// Walk every combination of replies, looking for both outcomes of every choice and a full return on every path.
const R = town(), branches = new Set(), outcomes = new Set(); let paths = 0, retreats = 0;
function run(x, path, seed) {
  const id = x.id + '-' + seed; embark(R, { id, to: x.id, men });
  const E = R.expedition, t = E.away; assert.equal(t.id, id);
  for (const [i, choice] of path.entries()) {
    X.expedition(R, x.need / 3); const l = X.letter(R); assert.equal(l.i, i);
    const c = l.choices[choice]; assert.ok(c.chance > 0 && c.chance <= 100); assert.equal(c.hands, 1);
    replyExpedition(R, { trip: id, i, choice });
    const a = t.answers[i]; assert.equal(a.chance, c.chance); assert.ok(t.morale >= 0 && t.morale <= 100);
    outcomes.add([x.id, i, choice, a.ok].join('/')); if (!E.away) break;
  }
  assert.equal(E.away, null); const q = E.last; assert.equal(q.id, id); assert.equal(q.back, q.morale === 0);
  assert.equal(q.finds.length, q.back ? 1 : 2); assert.equal(q.answers.length, q.back ? 2 : 3);
  assert.equal(R.people.size, trades.length); assert.equal(R.fallen, 0); assert.ok(q.ill.length <= 2);
  assert.deepEqual(X.available(R).map(p => p.id), all.filter(k => !q.ill.includes(k)));
  R.h += 6; assert.equal(X.available(R).length, all.length); assert.equal(Q.totals(R).builders, 1);
  if (q.back) retreats++; return !q.back;
}
for (const [j, x] of EXPEDITIONS.entries()) {
  R.studied = x.hours * 60 - 1; assert.equal(X.locked(R, x.id)[0], 'study'); R.studied++; assert.equal(X.locked(R, x.id), null);
  const next = EXPEDITIONS[j + 1]; if (next) assert.equal(X.locked(R, next.id)[0], 'first');
  let ways = [[]];
  for (const [i, l] of x.letters.entries()) {
    ways = ways.flatMap(p => l.choices.map((c, k) => [...p, k]));
    for (const k of l.choices.keys()) for (const ok of [true, false]) branches.add([x.id, i, k, ok].join('/'));
  }
  let seed = 0;
  for (const way of ways) {
    let full = false;
    do { R.goods.grain = R.purse = 5000; full = run(x, way, ++seed); assert.ok(seed < 500); }
    while (!full);
    paths++;
  }
  for (let i = 0; outcomes.size < branches.size; i++) {
    assert.ok(i < 500); R.goods.grain = R.purse = 5000; run(x, ways[i % ways.length], ++seed);
  }
  for (const item of x.finds) { exhibit(R, { item }); exhibit(R, { item }); }
  for (const [k, s] of Object.entries(SETS)) {
    const complete = TREASURES.filter(q => q.set === k).every(q => R.expedition.shown.has(q.id));
    for (const [f, v] of Object.entries(s.fx)) assert.equal(X.gift(R, f), complete ? v : 1);
  }
}
assert.deepEqual(outcomes, branches); assert.ok(retreats > 0); assert.equal(R.expedition.shown.size, 40); assert.equal(R.expedition.done.size, 24);
assert.deepEqual(X.provisions(R, first, 4), { c: 19, g: { grain: 12 * 0.95 } });

// A returning worker takes up the old job if it is still there. A full set changes the odds on the next trip.
const farm = town();
Q.ACT.build(farm, { id: 'field', kind: 'field', x: 0, z: 0, at: 1 });
for (const id of ['p7', 'p8']) Q.ACT.job(farm, { id, work: 'field' });
const workers = () => Q.totals(farm).jobs.find(j => j.t.id === 'field').who.map(p => p.id);
assert.deepEqual(workers(), ['p7', 'p8']);
embark(farm, { ...start, men: ['builder', 'p7', 'p8', 'spear'] }); assert.deepEqual(workers(), []);
while (farm.expedition.away) {
  X.expedition(farm, 60); replyExpedition(farm, { ...answer, i: X.letter(farm).i });
}
assert.deepEqual(workers(), ['p7', 'p8']); assert.equal(Q.totals(farm).builders, 1);
R.purse = R.goods.grain = 5000; embark(R, { id: 'again', to: first.id, men }); X.expedition(R, 60);
assert.equal(X.letter(R).choices[0].chance, Math.round(64.5 * SETS.deck.fx.wreck));

// In the rules themselves. A kingdom without an expedition is what it was.
const at = Date.UTC(2026, 11, 26), days = [{ d: '2026-12-26', s: 23 * 3600, q: [4, 4] }];
const deed = (k, id, n, h, o = {}) => ({ k, id, at: at + n * 1000, st: h * 3600, ...o });
const old = [deed('found', 'town', 1, 0, { x: 0, z: 0 }), deed('mark', 'supplies', 2, 0, { key: 'stores', c: 500, g: { grain: 200 } })];
const events = [...old, deed('embark', 'out', 3, 20, { to: first.id, men: ['v0', 'v1', 'v2', 'v3'] }),
  ...[0, 1, 2].map(i => deed('replyExpedition', 'reply' + i, 4 + i, 21 + i, { trip: 'out', i, choice: 1 })),
  deed('exhibit', 'show', 7, 23, { item: 'needle' })];
const now = at + 10000, before = Q.play(old, days, now).S;
for (const k of Object.keys(X.EXPEDITION)) assert.equal(Q.ACT[k], X.EXPEDITION[k]);
const replay = l => Q.play(l, days, now).S;
assert.deepEqual(replay(old), before); assert.equal(before.expedition, undefined);
const played = replay(events); assert.ok(played.expedition.shown.has('needle')); assert.equal(played.expedition.last.answers.length, 3);
assert.deepEqual(replay([...events].reverse()), played); assert.deepEqual(replay([...events.slice(4), ...events, ...old]), played);
const other = new Q.Reign(events.slice(4), days, now); other.merge(events.slice(0, 4), now); assert.deepEqual(other.S, played);
console.log(paths, 'paths home,', outcomes.size, 'choice outcomes,', retreats, 'early returns, replay agrees');

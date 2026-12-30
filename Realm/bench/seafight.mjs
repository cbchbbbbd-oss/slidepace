// Eight ways to fight at sea. Run with node bench/seafight.mjs.
import assert from 'assert/strict'; import '../src/rules.js'; import { FORMS, FOEFORMS, foeForm, judgeForm, engage, SEAFIGHTWORDS as words } from '../src/seafight.js'; import { SKILLS } from '../src/skills.js';

const forms = Object.keys(FORMS), N = 2000, pct = n => (100 * n).toFixed(1), pair = l => assert.ok(l?.length === 2 && l.every(s => typeof s === 'string' && s.trim()));
const fleet = (form, n, kind = 'galley', hurt = 0) => ({ form, ships: Array.from({ length: n }, (_, id) => ({ id, kind, lv: 1, hurt })), archers: n * 2, marines: n * 2, oil: 1, soap: 1, drill: 1, towers: 0, shore: false, wind: 0 });
const line = fleet('line', 5), judge = (t, u, v = line, sky) => {
  const x = judgeForm(t, u, v, sky); let k = 1;
  for (const [ok, w, ...a] of x.why) { pair(words[w]); assert.ok((ok === 1 || ok === 0) && a.every(Number.isFinite)); if (!w.startsWith('ask_')) k *= a[0]; }
  assert.equal(x.k, k); return x;
};
assert.equal(forms.length, 8);
for (const [t, T] of Object.entries(FORMS)) {
  for (const l of [T.n, T.d, T.w, T.x, words[t]]) pair(l);
  assert.ok(SKILLS[T.s] && (t === 'line' ? T.h === 0 : T.h >= 12 && T.h <= 32));
  for (const k of Object.keys(T.ask)) pair(words['ask_' + k]);
  assert.ok(new Set(T.over).size >= 2 && new Set(T.under).size >= 2);
  for (const w of T.over) assert.ok(w !== t && FORMS[w].under.includes(t) && !T.under.includes(w));
  for (const w of T.under) assert.ok(w !== t && FORMS[w].over.includes(t));
  for (const w of forms) assert.ok(judge(t, line, fleet(w, 5)).ok);
}
for (const [state, l] of Object.entries(FOEFORMS)) {
  const seen = new Set();
  for (let i = 0; i < N; i++) { const t = foeForm(state, i); assert.equal(foeForm(state, i), t); seen.add(t); }
  assert.deepEqual(seen, new Set(l));
}
for (const [t, u] of [['crescent', fleet('line', 3)], ['crescent', fleet('line', 5, 'fisher')], ['wedge', fleet('line', 1)], ['wedge', fleet('line', 5, 'patrol')], ['reserve', fleet('line', 4)], ['feint', fleet('line', 5, 'royal')], ['firefirst', { ...line, oil: 0 }], ['firefirst', { ...line, archers: 0 }], ['soap', { ...line, soap: 0 }]]) assert.equal(judge(t, u).ok, false, t);
assert.ok(judge('firefirst', { ...fleet('line', 1, 'fire'), oil: 0, archers: 0 }).ok);
assert.ok(judge('feint', { ...line, ships: [...fleet('line', 1, 'royal').ships, ...fleet('line', 1, 'scout').ships] }).ok);
for (const sky of ['rain', 'storm', 'fog']) assert.ok(judge('firefirst', line, line, sky).k < judge('firefirst', line).k);

let count = 0;
/** Rebuild both totals twice, once from the phases and once from the signed reasons. */
function battle(u, v, key, sky = 'clear') {
  const r = engage(u, v, key, { sky }); count++;
  let a = 0, b = 0, x = 0, y = 0;
  for (const [w, n, good] of r.why) {
    assert.ok(words[w] && Number.isFinite(n)); const foe = w.startsWith('foe_');
    assert.equal(good, (n > 0) !== foe ? 'good' : 'bad');
    if (foe) b += Math.round(n * 100); else a += Math.round(n * 100);
  }
  assert.equal(r.phases.length, 3);
  for (const [i, p] of r.phases.entries()) {
    assert.equal(p.k, ['arrows', 'clash', 'board'][i]); assert.ok(words[p.k] && words[p.note] && p.mine >= 0 && p.theirs >= 0);
    x += Math.round(p.mine * 100); y += Math.round(p.theirs * 100);
  }
  assert.equal(a / 100, r.a); assert.equal(b / 100, r.b); assert.equal(x, a); assert.equal(y, b);
  assert.equal(r.won, r.a >= r.b); assert.ok(r.fallen >= 0 && r.fallen <= 1);
  for (const [id, n] of Object.entries(r.hurt.mine)) assert.ok(n >= 0 && n <= 0.9 && !r.sunk.mine.includes(+id));
  if (u.ships.length && r.b < 1.8 * r.a) assert.ok(r.sunk.mine.length < u.ships.length);
  const gone = r.sunk.theirs.length + r.prizes.length;
  if (v.ships.length && r.a < 1.8 * r.b) assert.ok(gone < v.ships.length);
  if (!r.won || !u.marines || u.form === 'circle') assert.equal(r.prizes.length, 0);
  assert.ok(gone <= v.ships.length);
  if (u.form === 'circle' && r.b) assert.ok(r.a <= r.b * 1.12 + 0.02);
  return r;
}
const refitted = { ...line, ships: line.ships.map(q => ({ ...q, lv: 3, hurt: 0.4 })), towers: 2, wind: 1 };
const home = battle({ ...refitted, shore: true }, line, 'port'), away = battle(refitted, line, 'port');
const points = (r, k) => r.why.find(([w]) => w === k)?.[1] ?? 0;
assert.ok(points(home, 'refit') > 0 && points(home, 'damage') < 0 && points(home, 'wind') > 0);
assert.ok(points(home, 'towers') > 0 && !points(away, 'towers') && home.a > away.a && home.b < away.b);
assert.ok(home.phases[1].theirs < away.phases[1].theirs && home.phases[2].theirs < away.phases[2].theirs);
// Feint is neutral against soap, so only the slippery deck changes the boarding score.
const feint = fleet('feint', 5), soapy = battle({ ...line, form: 'soap' }, feint, 'pots');
assert.ok(points(soapy, 'foe_slip') < 0 && soapy.phases[2].theirs < battle(feint, feint, 'pots').phases[2].theirs);

/** The same ships, men per ship and drill in every column. Even the smaller side can give all eight orders. */
function rate(t, w, n, m, kind = 'galley', men = 2) {
  const u = fleet(t, n, kind), v = fleet(w, m, kind), key = [t, w, n, m].join('-'); let wins = 0;
  u.marines = n * men; v.marines = m * men;
  for (let i = 0; i < N; i++) if (battle(u, v, key + '-' + i).won) wins++;
  return wins / N;
}
let twice = 1, countered = 1, smaller = 1;
console.log('Wins in % by row against column, ' + N + ' fights per pair');
const row = l => console.log(l.map(x => x.padStart(10)).join(''));
row(['', ...forms]);
for (const t of forms) {
  const l = [t];
  for (const w of forms) {
    const even = rate(t, w, 5, 5), big = rate(t, w, 10, 5), T = FORMS[t], msg = t + ' against ' + w; l.push(pct(even));
    if (t === w) assert.ok(Math.abs(even - 0.5) <= 0.04, msg + ' even ' + even);
    if (T.under.includes(w)) { assert.ok(even < 0.5 && big >= 0.75, msg + ' countered ' + big); countered = Math.min(countered, big); }
    else { assert.ok(big >= 0.95, msg + ' twice ' + big); twice = Math.min(twice, big); }
    if (T.over.includes(w)) {
      const small = rate(t, w, 8, 10); assert.ok(even > 0.5 && small > 0.5, msg + ' smaller ' + small); smaller = Math.min(smaller, small);
    }
  }
  row(l);
}
// Full decks must not turn soap into an answer to every order.
for (const [kind, men] of [['galley', 30], ['patrol', 10]]) {
  for (const t of FORMS.soap.under) smaller = Math.min(smaller, rate(t, 'soap', 8, 10, kind, men));
  countered = Math.min(countered, rate('reserve', 'soap', 10, 5, kind, men));
}
assert.ok(smaller > 0.5 && countered >= 0.75);
console.log('Lowest win rates: twice as strong ' + pct(twice) + '%, twice but countered ' + pct(countered) + '%, 80% with the counter ' + pct(smaller) + '%');

const finite = x => { if (typeof x === 'number') assert.ok(Number.isFinite(x)); else if (x && typeof x === 'object') Object.values(x).forEach(finite); };
const cases = [fleet('line', 0), fleet('line', 1), fleet('line', 4, 'fisher'), fleet('line', 5, 'galley', 0.9), fleet('line', 2, 'fire', 0.65)];
let lost = 0, saved = 0, taken = 0;
for (let i = 0; i < N; i++) {
  for (const [j, c] of cases.entries()) {
    const u = { ...c, form: forms[i % 8] }, v = { ...cases[Math.floor(i / 8) % cases.length], form: forms[Math.floor(i / 40) % 8] }, sky = ['rain', 'storm', 'fog', 'clear'][(i + j) % 4];
    const r = battle(u, v, i, sky); finite(r); assert.deepEqual(r, engage(u, v, i, { sky }));
  }
  const a = battle(line, line, i), b = battle(fleet('circle', 5), fleet('circle', 5), i);
  lost += a.sunk.mine.length; saved += b.sunk.mine.length; taken += a.prizes.length;
}
assert.ok(saved < lost / 2 && taken > 0);
console.log(count + ' battles checked. Circle lost ' + saved + ' ships against ' + lost + ' in line. Replay, report totals, survival and finite numbers passed.');

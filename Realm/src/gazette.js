// The weekly paper: a front page about seven days of the kingdom. It only reads, from the chronicle, from the days of study and from what stands there with a date; no clock, and no chance but `luck` with fixed keys, so both devices print the same page.
// What comes out are keys of gazettewords.js with their values. A value is a number or says what it names: { foe }, { land }, { thing: [kind, level] }, { skill }, { state }, { tribe }, { town }, { good }, { day }, { who }, { trade, who }, { kin }, { match: [house, id] }.
import { luck, weather, stars, HOUR } from './rules.js'; import { BUILD, GOODS, levelOf } from './catalog.js'; import { FRONT, NEWS, GRANTED, YARD, TOWNSIDE, DESK, FOLKS, SKY } from './gazettewords.js';

/** Every line has its place in a turn of nine weeks and is printed in no other week: so nothing comes back within eight weeks, and nobody has to remember what was printed. A list of nine has a line every week, a shorter one pauses in between. */
export const TURN = 9;
const turn = (S, k, week) => (week + Math.floor(luck(S.founded, 'gazette', k) * TURN)) % TURN;
const open = (S, k, l, week) => { const at = turn(S, k, week); return l.findIndex((_, i) => Math.floor(i * TURN / l.length) === at); };
/** The one that comes first in that week. */
const first = (l, f) => { let b = null, v = -1; for (const x of l) { const q = f(x); if (q > v) { v = q; b = x; } } return b; };

/** Which line of the chronicle belongs to which list, and what of it is told. */
const OF = { won: 'won', lost: 'lost', took: 'took', yielded: 'took', friend: 'bond', ally: 'bond', union: 'bond', region: 'found', built: 'built', learned: 'learned', seawon: 'sea', shoreheld: 'sea', wedding: 'wedding', born: 'born', grownup: 'grownup', tribejoin: 'flag', kept: 'kept', broken: 'broken', family: 'family', caravan: 'caravan', storm: 'storm', alms: 'alms', feast: 'feast', hunger: 'hunger', sold: 'sold', bought: 'bought', scout: 'scout', traded: 'traded', revolt: 'revolt', truce: 'truce', waits: 'waits', returned: 'returned', beaten: 'beaten', grown: 'grown' };
const tenth = v => Math.round(v * 10) / 10, land = a => [{ land: a }], coin = c => Math.round(Math.abs(c));
const VALUES = { won: (w, p, d, c) => [{ foe: w }, Math.round(p), Math.round(d), coin(c)], lost: (w, p, d, c, n) => [{ foe: w }, Math.round(p), Math.round(d), coin(c), n], took: (r, c) => [{ land: r }, coin(c)], bond: land, found: land, scout: land, revolt: land, beaten: land, grown: land, built: (k, l) => [{ thing: [k, l] }], storm: k => [{ thing: [k, 1] }], learned: (id, S) => [{ skill: id }, tenth(S.skills.get(id).need / 60)], sea: k => [{ state: k }], wedding: (to, who) => [{ match: [to, who] }], born: id => [{ kin: id }], grownup: id => [{ kin: id }], flag: k => [{ tribe: k }], kept: h => [tenth(h)], broken: h => [tenth(h)], family: id => [{ who: id }], caravan: k => [{ town: k }], alms: c => [coin(c)], sold: (g, n, c) => [{ good: g }, Math.round(n), coin(c)], bought: (g, n, c) => [{ good: g }, Math.round(n), coin(c)], traded: (to, g, n) => [{ town: to }, { good: g }, Math.round(n)], waits: w => [{ foe: w }], returned: n => [n] };
const valuesOf = (S, k, e) => k === 'learned' ? VALUES.learned(e.a[0], S) : VALUES[k]?.(...e.a) ?? [];
/** How much a piece of news weighs: for the front page, and for the column beside it. */
const HEAVY = { wedding: 96, lost: 92, took: 84, born: 82, sea: 74, bond: 62, won: 60, grownup: 56, found: 50, learned: 46, built: 28, study: 36, rest: 0 }, LIGHT = { ask: 66, revolt: 90, beaten: 88, hunger: 80, storm: 60, family: 56, caravan: 52, feast: 74, flag: 78, broken: 48, kept: 58, truce: 60, waits: 64, traded: 44, grown: 44, returned: 40, alms: 44, late: 40, refuse: 38, sold: 34, bought: 34, scout: 36 };

const hourOf = (S, at) => Math.floor((at + (S.tz ?? 0) * 60e3) / HOUR), dayOf = h => Math.floor(h / 24);
/** So many papers have come out: a week counts from the day of the founding and is printed when it is over. */
export const issues = S => S.founded ? Math.max(0, Math.floor((dayOf(S.h) - S.day0) / 7)) : 0;
/** Does the chronicle still hold everything since that hour? It lets go of what is oldest. */
const whole = (S, from) => !!S.log.length && (S.log[0].k === 'found' || S.log[0].h < from);
/** What happened between two hours. Where the chronicle has let go of it, the large things are still known from the kingdom itself. */
function happened(S, a, b) {
  const l = S.log.filter(e => e.h >= a && e.h < b); if (whole(S, a)) return l; const there = new Set(l.map(e => OF[e.k] + '|' + e.a[0])), put = (h, k, ...v) => { if (h >= a && h < b && !there.has(OF[k] + '|' + v[0])) l.push({ h, k, a: v }); };
  for (const r of S.raids) if (!r.march) put(r.h, r.won ? 'won' : 'lost', r.who, r.power, r.def, r.coins, r.hit.length); else if (r.won) put(r.h, 'took', r.region, r.coins); for (const [id, x] of S.skills) if (x.h !== undefined) put(x.h, 'learned', id); for (const [id, L] of S.regions) put(L.h, 'region', id); for (const t of S.things.values()) if (t.since !== undefined && !t.site && levelOf(t.kind, t.level).m >= 8) put(t.since, 'built', t.kind, t.level, t.id); return l;
}

const HERDS = { hen: ['hen', 'hen2', 'hen3'], cock: ['cock'], water: ['duck', 'goose'], sheep: ['sheep', 'ram'], goat: ['goat', 'goat2'], cow: ['cow', 'bull'], donkey: ['donkey'], horse: ['horse', 'horse2'], cat: ['cat', 'cat2'] };
/** What had been finished by then. */
const stood = (S, kind, b, level = 0) => { let n = 0; for (const t of S.things.values()) if (t.kind === kind && !(t.site && (t.level === 1 || t.whole)) && (!level || t.level === level) && (t.since ?? hourOf(S, t.at)) < b) n++; return n; };

/** The paper of a week, 1 = the first seven days. null as long as there is none. */
export function issue(S, W, week) {
  if (!Number.isInteger(week) || week < 1 || week > issues(S)) return null;
  const d0 = S.day0 + 7 * (week - 1), a = d0 * 24, b = a + 168, all = whole(S, a), log = happened(S, a, b), dice = (...k) => luck(S.founded, 'gazette', week, ...k), line = (k, i, v = [], more = '') => [`gz.${k}.${i}${more}`, ...v];
  const days = [0, 1, 2, 3, 4, 5, 6].map(i => ({ n: d0 + i, s: 0, coins: 0, ...W.days.get(d0 + i) })), studied = days.reduce((n, d) => n + d.s, 0), hours = Math.floor(studied / 3600), sky = {}; for (const d of days) { const w = weather(S, d.n); sky[w] = (sky[w] ?? 0) + 1; }

  // the front page: what weighs most and has a line in this week
  const weigh = e => { const k = OF[e.k]; return HEAVY[k] + (k === 'built' ? Math.min(30, levelOf(e.a[0], e.a[1]).m / 20) : 0) + 44 * dice('front', k); }, wet = log.some(e => e.k === 'sealost' || e.k === 'shorelost');
  const big = log.filter(e => { const k = OF[e.k]; return FRONT[k] && open(S, k, FRONT[k], week) >= 0 && !(k === 'took' && !(e.a[1] >= 1)) && !(k === 'sea' && wet); }).map(e => [weigh(e) + dice('which', e.k, e.a[0], e.h) / 10, OF[e.k], valuesOf(S, OF[e.k], e), e]);
  if (hours >= 1) big.push([HEAVY.study + Math.min(16, hours / 2) + 44 * dice('front', 'study'), 'study', [hours, days.filter(d => d.s > 0).length, { day: first(days, d => d.s).n }]]); else big.push([HEAVY.rest, 'rest', [week]]); if (week === 1) big.push([1e3, 'first', []]);
  const top = first(big, x => x[0]), at = top[1] === 'first' ? 0 : open(S, top[1], FRONT[top[1]], week);

  // beside it: one line of a kind, then a few small things that are there or are missing
  const news = new Map(), tell = (k, i, v, w) => { const x = [w + 24 * dice('small', k), line(k === 'ask' ? i : 's_' + k, k === 'ask' ? 0 : i, v), k]; if (!(news.get(k)?.[0] >= x[0])) news.set(k, x); };
  for (const e of log) { const k = OF[e.k], i = NEWS[k] ? open(S, 's_' + k, NEWS[k], week) : -1; if (i < 0 || e === top[3] || (k === 'family' && !S.people.has(e.a[0])) || (k === 'sea' && wet) || (k === 'returned' && !e.a[0])) continue; tell(k, i, valuesOf(S, k, e), (LIGHT[k] ?? HEAVY[k] - 14) + dice('which', e.k, e.a[0], e.h)); }
  const asked = how => log.filter(e => how === 'late' ? e.k === 'late' : e.k === 'answer' && e.a[1] === how), given = asked('grant').filter(e => { const i = Object.keys(GRANTED).indexOf(e.a[0]); return i >= 0 && turn(S, 'ask', week) === i % TURN; });
  if (given.length) tell('ask', 'ask_' + given[0].a[0], [], LIGHT.ask); else if (all) { const n = asked('grant').length, i = open(S, 's_grant', NEWS.grant, week); if (n && i >= 0) tell('grant', i, [n], LIGHT.ask); } if (all) for (const k of ['refuse', 'late']) { const n = asked(k).length, i = open(S, 's_' + k, NEWS[k], week); if (n && i >= 0) tell(k, i, [n], LIGHT[k]); }
  const small = [...news.values()].sort((x, y) => y[0] - x[0]).slice(0, 4), told = small.map(x => x[2]), herd = Object.keys(YARD)[turn(S, 'yard', week)], place = Object.keys(TOWNSIDE)[turn(S, 'town', week)]; let n = 0; for (const x of S.beasts.values()) if (HERDS[herd].includes(x.kind) && hourOf(S, x.at) < b) n++; const m = stood(S, place, b);
  const quiet = [line(herd, n ? 0 : 1, n ? [n] : []), line(place, m ? 0 : 1, m ? [m, ...(place === 'market' ? [Math.round(1 / GOODS.greens[1])] : [])] : []), line('desk', turn(S, 'desk', week), [week])].sort((x, y) => dice(x[0]) - dice(y[0]));

  // somebody who lives here
  const here = [...S.people.values()].filter(p => hourOf(S, p.at) < b), face = l => first(l, p => dice('face', p.id)), since = p => d0 + 7 - dayOf(hourOf(S, p.at)), fresh = new Set(log.filter(e => e.k === 'family').map(e => e.a[0]));
  const kinds = { new: [told.includes('family') ? [] : here.filter(p => fresh.has(p.id)), since], star: [here.filter(p => stars(p) > 0 && !p.work), stars], bed: [here.filter(p => !p.home), since], any: [here.filter(p => since(p) > 0), since] }, kind = Object.keys(kinds).find(k => kinds[k][0].length && open(S, 'p_' + k, FOLKS[k], week) >= 0), who = kind && face(kinds[kind][0]);

  // the sky
  const huts = stood(S, 'home', b, 1), skies = { ...(sky.rain && huts ? { leak: [sky.rain, huts] } : {}), ...Object.fromEntries(['rain', 'storm', 'snow', 'fog', 'heat'].filter(k => sky[k]).map(k => [k, [sky[k]]])) }, above = first(Object.keys(skies).filter(k => open(S, 'w_' + k, SKY[k], week) >= 0), k => dice('sky', k)) ?? 'any', one = k => sky[k] ?? 0;

  const E = (S.earn?.days ?? []).filter(d => d.n >= d0 && d.n < d0 + 7), paid = S.earn && dayOf(S.earn.h) < d0 + 7 && (S.earn.days.length < 15 || S.earn.days[0].n <= d0) ? Math.round(E.reduce((n, d) => n + d.all, 0)) : 0, count = k => all ? log.filter(e => e.k === k).length : 0;
  return { nr: week, week: [d0, d0 + 6], head: line(top[1], at, top[2]), lead: line(top[1], at, top[2], 'b'), small: [...small.map(x => x[1]), ...quiet.slice(0, Math.max(1, 5 - small.length))], people: who ? line('p_' + kind, open(S, 'p_' + kind, FOLKS[kind], week), [{ who: who.id }, { trade: who.trade, who: who.id }, kinds[kind][1](who)]) : null, weather: line('w_' + above, open(S, 'w_' + above, SKY[above], week), above === 'any' ? [one('sun') + one('heat'), one('cloud') + one('fog'), one('rain') + one('storm') + one('snow')] : skies[above]),
    /** Minutes of study first, then what is not nothing. */
    sums: [['gz.study', Math.round(studied / 60)], ...[['gz.coins', days.reduce((n, d) => n + d.coins, 0)], ['gz.work', paid], ...['built', 'learned', 'family', 'won', 'lost'].map(k => ['gz.' + k, count(k)])].filter(x => x[1] > 0)] };
}

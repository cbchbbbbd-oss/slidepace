// The rules. The kingdom is never stored: it is worked out from what he bought (events, never changed) and from what he studied (days from the app). The same events give the same kingdom on both devices.
import { PAY, FIRST, GOODS, FOOD, RARE, RANKS, rankAt, TRADES, TROOPS, BEASTS, BUILD, REGIONS, CITIES, FOLK, TITHE, SCOUTING, MARCHING, BONDS, FIELD, ARM, levelOf } from './catalog.js'; import { SKILLS, skill, stageAt, offered } from './skills.js'; import { SEA, freshSea, voyage, seaHour, seaDawn, storm, kneel } from './sea.js';
export const HOUR = 3600e3, clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), sum = (l, f = x => x) => { let n = 0; for (const x of l) n += f(x); return n; };
/** The same words always give the same number 0..1: chance that both devices agree on. */
export const luck = (...k) => { let h = 2166136261; for (const c of k.join('|')) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } h ^= h >>> 15; h = Math.imul(h, 2246822519); h ^= h >>> 13; h = Math.imul(h, 3266489917); h ^= h >>> 16; return (h >>> 0) / 4294967296; };
const pick = (l, ...k) => l[Math.floor(luck(...k) * l.length)];
export const dayKey = n => new Date(n * 864e5).toISOString().slice(0, 10), dayNo = k => Math.round(Date.parse(k + 'T00:00:00Z') / 864e5);

// MARK: what study pays
/** One day of the app in coins, line by line: [what, how many, coins]. */
export function pay(d, streak = 0) {
  const l = [], add = (k, n, c) => { c = Math.round(c); if (c > 0) l.push([k, n, c]); }; add('hour', d.s / 3600, d.s / 3600 * PAY.hour); let x = 0, runs = 0; for (const r of d.r ?? []) { const m = r / 60, q = PAY.straight.find(p => m >= p[0]); if (q) { x += r / 3600 * PAY.hour * q[1]; runs++; } } add('straight', runs, x); add('bell', d.b ?? 0, (d.b ?? 0) * PAY.bell); const p = d.p ?? 0; add('file', p, p * PAY.file); if (p >= 3) add('files3', 1, PAY.files3); if (p >= 5) add('files5', 1, PAY.files5);
  const [q, all] = d.q ?? [0, 0]; add('task', q, q * PAY.task); if (all > 0 && q >= all) add('tasks', 1, PAY.tasks); add('week', d.w ?? 0, (d.w ?? 0) * PAY.week); add('read', (d.k ?? 0) / 3600, (d.k ?? 0) / 3600 * PAY.read); add('book', d.f ?? 0, (d.f ?? 0) * PAY.book); add('award', d.a ?? 0, (d.a ?? 0) * PAY.award); add('committee', d.c ?? 0, (d.c ?? 0) * PAY.committee); if (streak > 1) add('streak', streak, PAY.streak * Math.min(streak, 10)); return l; }
/** All days since the first of December: coins per day, streak, hours. */
export function wages(days) { const by = new Map(), out = new Map(); for (const d of days) if (d.d >= FIRST) by.set(dayNo(d.d), d); let total = 0, streak = 0, last = null; for (const n of [...by.keys()].sort((a, b) => a - b)) { const d = by.get(n), good = d.s >= 900; streak = good ? (last === n - 1 ? streak + 1 : 1) : streak; if (good) last = n; const lines = pay(d, good ? streak : 0), c = sum(lines, x => x[2]); total += c; out.set(n, { ...d, n, lines, coins: c, streak: good ? streak : 0 }); } return { days: out, total }; }

// MARK: what the kingdom knows
export const knows = (S, id) => S.skills.get(id)?.h !== undefined;
/** How far a skill without end has come. */
export const grade = (S, k) => { let n = 0; while (knows(S, k + (n + 1))) n++; return n; };
/** Hours of study since the kingdom was founded, and the stage they have reached. */
export const hoursOf = S => S.studied / 60, stageOf = S => { let n = 1; while (hoursOf(S) >= stageAt(n + 1)) n++; return n; };
/** So many things can be learned side by side. */
export const slots = S => 3 + (knows(S, 'wisdom') ? 1 : 0) + (knows(S, 'school') ? 1 : 0);
/** What he is learning, and the friendships that are growing: [{ id | land, need, done }], what is ready first comes first. */
export function tasks(S) { const l = []; for (const [id, x] of S.skills) if (x.h === undefined && !x.off) l.push({ id, need: x.need, done: x.done, at: x.at }); for (const [land, L] of S.regions) if (L.task) l.push({ land, to: L.task.to, need: L.task.need, done: L.task.done, at: L.task.at }); return l.sort((a, b) => (a.need - a.done) - (b.need - b.done) || a.at - b.at); }
/** Why something cannot be learned yet: null, or [reason, what]. */
export function lackSkill(S, id) { const k = skill(id), x = S.skills.get(id); if (!k) return ['none']; if (x?.h !== undefined) return ['known']; if (x && !x.off) return ['runs']; if (stageOf(S) < k.st) return ['stage', k.st]; for (const n of k.need ?? []) if (!knows(S, n)) return ['need', n]; if (tasks(S).length >= slots(S)) return ['slots', slots(S)]; return null; }
/** The hours a friendship takes: 1 friend, 2 ally, 3 one kingdom. */
export const bondOf = (id, to) => BONDS[to][REGIONS[id].need] * 60;
export function lackBond(S, id, to) { const L = S.regions.get(id), v = REGIONS[id].v, isle = REGIONS[id].isle; if (!L || v.foe || L.own || L.bond !== to - 1 || REGIONS[id].capital) return ['none']; if (isle && S.sea.states[isle].pact === 'war') return ['pact']; if (L.task) return ['runs']; const s = [null, 'envoys', 'alliance', 'union'][to]; if (!knows(S, s)) return ['skill', s]; if (S.trips.some(q => q.kind === 'march' && q.region === id)) return ['war']; if (tasks(S).length >= slots(S)) return ['slots', slots(S)]; return null; }
/** Minutes of study for everything that is being learned: all from the same hours. */
function learn(S, m) { S.studied += m; for (const [id, x] of S.skills) { if (x.h !== undefined || x.off) continue; x.done += m; if (x.done >= x.need - 1e-6) { x.done = x.need; x.h = S.h; S.sum = null; note(S, 'learned', id); } } for (const [id, L] of S.regions) { if (L.task) { L.task.done += m; if (L.task.done >= L.task.need - 1e-6) { const to = L.task.to; L.task = null; L.bond = to; S.sum = null; if (to === 3) { L.own = 2; L.loyal = 100; S.taken.set(id, S.h); S.mood = clamp(S.mood + 6, 5, 100); } note(S, ['', 'friend', 'ally', 'union'][to], id); } } if (L.up) { L.up.done += m; if (L.up.done >= L.up.need - 1e-6) { L.up = null; L.lv++; note(S, 'grown', id, L.lv); } } } }

// MARK: the lands around
/** What the scouts find there. */
const place = (S, id) => { const v = REGIONS[id].v; return { h: S.h, bond: 0, own: 0, lv: v.lv, folk: FOLK[v.lv], herd: { ...v.herd }, c: v.c, p: Math.round(v.p * (0.92 + 0.16 * luck(S.founded, id, 'p'))), full: Math.round(v.p * (0.92 + 0.16 * luck(S.founded, id, 'p'))), loyal: 0, task: null, up: null }; };
/** Who would fight there: null when the land is his or its people are his friends. */
export function camp(S, id) { const L = S.regions.get(id), v = REGIONS[id].v; if (!L || L.own || L.bond) return null; return { who: v.foe ?? null, power: Math.round(L.p * (1 + 0.04 * S.took)) }; }
/** Which of the four enemies still has his castle. */
export const FOES = Object.fromEntries(Object.entries(REGIONS).filter(([, r]) => r.v.foe && !r.isle).map(([id, r]) => [r.v.foe, id]));
const raiders = S => { const l = Object.keys(FOES).filter(w => !S.taken.has(FOES[w])); return l.length ? l : ['fog']; };
/** What the friends of the kingdom bring along: their soldiers, when he is attacked and when he rides out. */
export const helpers = (S, away = false) => { let n = 0; for (const L of S.regions.values()) n += L.own ? (away ? 0 : L.p * 0.2 * L.loyal / 100) : L.bond === 2 ? L.p * 0.35 : 0; return Math.round(n); };
/** What a land gives of its own things a day, as a share. */
export const share = L => L.own ? 1.5 * L.loyal / 100 : L.bond === 2 ? 0.8 : L.bond === 1 ? 0.5 : 0;
/** What a village needs to grow by a step. */
export const growth = (S, id) => { const L = S.regions.get(id), n = REGIONS[id].need, k = L.lv - REGIONS[id].v.lv; return { coins: round((18 + 26 * n) * 1.9 ** k), goods: { wood: 12 * n * (k + 1), stone: 10 * n * (k + 1) }, minutes: 60 * (3 + 2 * n) * (k + 1) }; };

// MARK: prices
export const owned = (S, kind) => S.count[kind] ?? 0;
const round = v => Math.max(1, v < 100 ? Math.round(v) : v < 1000 ? Math.round(v / 5) * 5 : v < 10000 ? Math.round(v / 10) * 10 : Math.round(v / 100) * 100);
/** Price of a new one, or of the next level of one that stands. */
export function price(S, kind, level = 1, fresh = false) { if (fresh && level > 1) { let c = 0, m = 0; const g = {}; for (let l = 1; l <= level; l++) { const p = price(S, kind, l); c += p.coins; m += p.minutes; for (const [k, n] of Object.entries(p.goods)) g[k] = (g[k] ?? 0) + n; } return { coins: round(c), goods: g, minutes: m }; } const b = BUILD[kind], quick = knows(S, 'masters') ? 0.75 : 1, l = levelOf(kind, level), k = level === 1 ? b.grow ** owned(S, kind) : (b.up ?? 1.05) ** (S.atLeast[kind + level] ?? 0); return { coins: round(l.c * k), goods: l.g, minutes: Math.round(l.m * quick) }; }
/** Another scout and another builder are dearer each time: one scout finds one land after the other, one builder builds one house after the other. */
export const headPrice = (S, trade) => ({ coins: round(4 * TRADES[trade].k * 1.008 ** S.people.size * (trade === 'scout' ? 1.7 ** totals(S).scouts : trade === 'builder' ? 1.1 * 1.34 ** totals(S).builders : 1)), goods: {} });
export const troopPrice = (S, t) => ({ coins: round(TROOPS[t].c * 1.008 ** S.men), goods: TROOPS[t].g });
export const beastPrice = (S, b) => ({ coins: round(BEASTS[b].c * 1.012 ** S.beasts.size), goods: {} });
/** Coins as study: 10 are one hour. */
export const inStudy = coins => coins / PAY.hour * 60;

/** The gates open after so many minutes of study: on a day with lectures, and on a free day. An hour inside costs so many coins. */
export const GATE = { uni: 90, free: 180 }, TOLL = 10;
export function gate(S, W, n) { const d = W.days.get(n), uni = !!(d?.u || d?.x), need = uni ? GATE.uni : GATE.free, have = Math.floor((d?.s ?? 0) / 60); return { need, have, uni, exam: !!d?.x, open: !S.founded || n <= S.day0 || have >= need }; }

// MARK: the state
export const fresh = () => ({ founded: null, name: '', emblem: 0, colour: 1, h: null, purse: 0, spent: 0, goods: {}, had: {}, things: new Map(), people: new Map(), beasts: new Map(), count: {}, atLeast: {}, men: 0, mood: 70, parts: {}, bank: 0, log: [], asks: new Map(), raids: [], raid: null, regions: new Map(), trips: [], offers: null, sold: {}, hungry: 0, wins: 0, losses: 0, feast: 0, truce: 0, truces: 0, marks: new Set(), promise: null, took: 0, traded: 0, taken: new Map(), skills: new Map(), studied: 0, fallen: 0, flags: {}, made: {}, played: new Map(), limit: 0, sum: null, lost: 0, law: {}, lawAt: {}, sea: freshSea() });
/** Three things a king decides for everybody: a notch down, as usual, a notch up. Each has its price, and stands for a day at least. */
export const LAWS = { bread: { food: [0.55, 1, 1.6], joy: [-11, 0, 6] }, tax: { pay: [0.85, 1, 1.22], joy: [5, 0, -11], loyal: [1, 0, -1] }, watch: { def: [0.85, 1, 1.2], pay: [1.05, 1, 0.9], joy: [2, 0, -4] } }, LAWREST = 24;
export const law = (S, k, f) => LAWS[k][f][(S.law[k] ?? 0) + 1], lawWait = (S, k) => Math.max(0, (S.lawAt[k] ?? -1e9) + LAWREST - S.h);
const lawJoy = S => (S.law.bread === 1 && foodIn(S) < 1 ? 0 : law(S, 'bread', 'joy')) + law(S, 'tax', 'joy') + law(S, 'watch', 'joy');
/** Stars of a soldier: for battles he has come home from. */
export const stars = p => (p.xp ?? 0) >= 6 ? 3 : (p.xp ?? 0) >= 3 ? 2 : (p.xp ?? 0) >= 1 ? 1 : 0;
/** What one soldier counts for: his stars, and how the army is trained. */
export const worth = (S, p) => [1, 1.15, 1.35, 1.6][stars(p)] * (knows(S, 'drill') ? 1.15 : 1) * (1 + 0.1 * grade(S, 'sword'));
/** What stands, who works, how many beds: worked out once after every change. */
export function totals(S) {
  if (S.sum) return S.sum; const T = { beds: 0, cap: 60, joy: 0, water: 0, health: 0, calm: 0, def: 0, posts: 0, menRoom: 6, guard: 0, trade: 0, wise: 0, homes: 0, homeLevel: 0, jobs: [], rooms: { coop: 0, fold: 0, barn: 0, stables: 0 }, sites: [], pens: {}, att: 0, horses: 0 }; const at = new Map(), B = {};
  for (const p of S.people.values()) if (p.work) { if (!at.has(p.work)) at.set(p.work, []); at.get(p.work).push(p); }
  for (const t of S.things.values()) { if (t.site) { T.sites.push(t); if (t.level === 1 || t.whole) continue; } const l = levelOf(t.kind, t.site ? t.level - 1 : t.level), b = BUILD[t.kind], k = 1 - (t.hurt ?? 0); T.beds += l.beds ?? 0; if (l.beds) { T.homes++; T.homeLevel += (b.lift ?? 0) + (t.site ? t.level - 1 : t.level); } T.cap += (l.cap ?? 0) * k; if (b.cat === 'beauty') (B[t.kind] ??= []).push((l.joy ?? 0) * k); else T.joy += (l.joy ?? 0) * k; T.water += (l.water ?? 0) * k; T.health += (l.health ?? 0) * k; T.calm += l.calm ?? 0; T.def += (l.def ?? 0) * k; T.posts += l.post ?? 0; T.menRoom += l.men ?? 0; T.guard += l.guard ?? 0; T.trade += (l.trade ?? 0) * k; T.wise = Math.max(T.wise, l.wise ?? 0); if (b.pen) T.rooms[b.pen] += l.room; if (l.jobs) T.jobs.push({ t, b, l, n: l.jobs, who: at.get(t.id) ?? [], k }); }
  for (const l of Object.values(B)) { const n = l.length; T.joy += sum(l) / n * (n <= 10 ? n : 10 + 10 * Math.log(n / 10)); } if (knows(S, 'masonry')) T.joy *= 1.25; for (const a of S.beasts.values()) { const c = BEASTS[a.kind]; if (c.in) (T.pens[c.in] ??= []).push(a); if (c.horse) T.horses++; } let tower = 0, ride = 0; for (const p of S.people.values()) { const w = TROOPS[p.trade]; if (!w) continue; if (p.trip || p.isle || (p.sore ?? 0) > S.h) { T.away = (T.away ?? 0) + 1; continue; } let [d, a] = w.p; if (w.tower && tower++ >= T.posts) d = 4; if (w.ride) ride++; const v = worth(S, p); T.def += d * v; T.att += a * v; } T.def += T.guard; T.help = helpers(S); T.def = (T.def + T.help) * (1 + 0.1 * grade(S, 'shield')) * law(S, 'watch', 'def'); T.ride = ride; S.people.size; T.idle = [...S.people.values()].filter(p => !p.work && !TROOPS[p.trade] && !['builder', 'scout', 'player'].includes(p.trade)); T.builders = [...S.people.values()].filter(p => p.trade === 'builder').length; T.players = [...S.people.values()].filter(p => p.trade === 'player').length; T.scouts = [...S.people.values()].filter(p => p.trade === 'scout').length; T.crews = Math.max(1, T.builders); return S.sum = T; }
export const stock = (S, g) => S.goods[g] ?? 0;
export const add = (S, g, n) => { if (!n) return 0; const cap = totals(S).cap, was = stock(S, g), v = n > 0 ? Math.max(was, Math.min(cap, was + n)) : Math.max(0, was + n); S.goods[g] = v; if (n > 0) S.had[g] = (S.had[g] ?? 0) + (v - was); return v - was; };
export const foodIn = S => sum(FOOD, g => stock(S, g) * GOODS[g][2]);
export const rank = S => { let r = 0; while (S.spent >= rankAt(r + 1)) r++; return r; };
export const note = (S, k, ...a) => { S.log.push({ h: S.h, k, a }); if (S.log.length > 400) S.log.splice(0, 100); };

// MARK: can it be had?
/** Why something cannot be bought yet: null, or [reason, ...what is missing]. */
export function lack(S, kind) { const b = BUILD[kind]; if (b.s && !knows(S, b.s)) return ['skill', b.s]; if (rank(S) < b.rank) return ['rank', b.rank]; for (const [g, n] of Object.entries(b.had ?? {})) if ((S.had[g] ?? 0) < n) return ['had', g, n]; return null; }
/** A trade nobody here has learned yet. */
export const lackTrade = (S, k) => TRADES[k].s && !knows(S, TRADES[k].s) ? ['skill', TRADES[k].s] : null;
export function lackTroop(S, t) { const T = totals(S), w = TROOPS[t]; if (w.s && !knows(S, w.s)) return ['skill', w.s]; if (S.men >= T.menRoom) return ['menRoom']; if (S.people.size >= T.beds) return ['beds']; if (w.tower && [...S.people.values()].filter(p => p.trade === t).length >= T.posts) return ['posts']; if (w.ride && T.ride >= T.horses) return ['horse']; return null; }
/** A soldier can learn something harder. What he could become, what stands in the way, how many there is room for, and what it costs: the new gear, and the difference. */
export const rises = k => { const v = q => TROOPS[q].p[0] + TROOPS[q].p[1]; return Object.keys(TROOPS).filter(q => q !== 'catapult' && k !== 'catapult' && v(q) > v(k)); };
export const riseRoom = (S, k, to) => { const T = totals(S), w = TROOPS[to]; return w.tower ? Math.max(0, T.posts - [...S.people.values()].filter(p => p.trade === to).length) : w.ride && !TROOPS[k].ride ? Math.max(0, T.horses - T.ride) : 1e9; };
export const lackRise = (S, k, to) => { const w = TROOPS[to]; return w.s && !knows(S, w.s) ? ['skill', w.s] : riseRoom(S, k, to) < 1 ? [w.tower ? 'posts' : 'horse'] : null; };
export const risePrice = (S, k, to, n = 1) => ({ coins: Math.max(1, Math.round(TROOPS[to].c - TROOPS[k].c * 0.6)) * n, goods: Object.fromEntries(Object.entries(TROOPS[to].g).map(([g, v]) => [g, v * n])) });
export function lackBeast(S, b) { const c = BEASTS[b], T = totals(S); if (c.from && !S.flags[c.from]) return ['region', c.from]; if (c.in && (T.pens[c.in]?.length ?? 0) >= T.rooms[c.in]) return ['pen', c.in]; return null; }
export const coins = (S, W) => Math.floor(W.total + S.purse);
/** Is there enough? null or [what, how much is missing]. */
export function short(S, W, p) { const c = coins(S, W); if (c < p.coins) return ['coins', p.coins - c]; for (const [g, n] of Object.entries(p.goods ?? {})) if (stock(S, g) < n) return [g, Math.ceil(n - stock(S, g))]; return null; }

/** Wood and stone can always be fetched for coins when some are missing; what comes out of a craft cannot. */
/** An hour with a book counts as much less than an hour of study: for the coins and for the builders. */
export const READ = PAY.read / PAY.hour;
export const FETCH = { wood: 0.3, stone: 0.4 };
export function bill(S, p) { let c = p.coins; const g = {}, extra = {}; for (const [k, n] of Object.entries(p.goods ?? {})) { const have = Math.floor(stock(S, k)), miss = Math.max(0, n - have); if (miss && FETCH[k]) { extra[k] = miss; c += miss * FETCH[k]; if (n > miss) g[k] = n - miss; } else g[k] = n; } return { coins: Math.ceil(c - 1e-6), goods: g, extra, minutes: p.minutes }; }

/** Minutes by the clock until the scouts are back, and until the army stands in front of a village. An hour of study saves an hour of the way. */
const swift = S => knows(S, 'pigeons') ? 2 / 3 : 1;
export const wayOf = (S, id) => Math.round(SCOUTING[REGIONS[id].need] * 60 * swift(S)), marchOf = (S, id, men = []) => Math.round((REGIONS[id].way ?? MARCHING[REGIONS[id].need]) * 60 * swift(S) * (men.length && men.every(p => TROOPS[p.trade]?.ride) ? 0.65 : 1)), scoutPrice = id => 1 + 2 * REGIONS[id].need;
/** The way there: null, or the feature that opens it. */
export const lackWay = (S, id) => knows(S, REGIONS[id].key) ? null : ['skill', REGIONS[id].key];
/** Scouts who are at home. */
export const scoutsFree = S => totals(S).scouts - S.trips.filter(t => !t.kind).length;

// MARK: events
export const spend = (S, e) => { S.purse -= e.c ?? 0; S.spent += e.c ?? 0; for (const [g, n] of Object.entries(e.g ?? {})) S.goods[g] = Math.max(0, stock(S, g) - n); };
export const recount = S => { S.count = {}; S.atLeast = {}; for (const t of S.things.values()) { S.count[t.kind] = (S.count[t.kind] ?? 0) + 1; for (let l = 2; l <= t.level; l++) S.atLeast[t.kind + l] = (S.atLeast[t.kind + l] ?? 0) + 1; } S.men = sum(S.people.values(), p => TROOPS[p.trade] ? 1 : 0); S.sum = null; };
/** A free place of work for this trade, the emptiest first. */
const placeFor = (S, trade) => { const at = TRADES[trade]?.at; if (!at) return null; const l = totals(S).jobs.filter(j => at.includes(j.t.kind) && j.who.length < j.n); l.sort((a, b) => a.who.length / a.n - b.who.length / b.n || (a.t.id < b.t.id ? -1 : 1)); return l[0]?.t.id ?? null; };
const homeFor = (S, near) => { const full = new Map(); for (const p of S.people.values()) if (p.home) full.set(p.home, (full.get(p.home) ?? 0) + 1); let best = null, d = 1e9; for (const t of S.things.values()) { if (t.site && (t.level === 1 || t.whole)) continue; const n = levelOf(t.kind, t.site ? t.level - 1 : t.level).beds ?? 0; if (!n || (full.get(t.id) ?? 0) >= n) continue; const q = near ? Math.hypot(t.x - near.x, t.z - near.z) : 0; if (q < d) { d = q; best = t.id; } } return best; };
export function settle(S, id, trade, at, paid = 0) { const w = TROOPS[trade] ? null : placeFor(S, trade), p = { id, trade, work: w, home: null, at, paid }; p.home = homeFor(S, w ? S.things.get(w) : null); S.people.set(id, p); recount(S); return p; }
/** What the people of a village can do when they move to the capital. */
const FROM = ['farmer', 'villager', 'woodcutter', 'farmer', 'villager', 'mason'];
const ACT = {
  /** Only the first one counts, should both devices have begun at the same time. */
  found(S, e) { if (S.founded) return; S.founded = e.at; S.tz = e.tz ?? 0; S.name = e.name ?? ''; S.emblem = e.emblem ?? 0; S.colour = e.colour ?? 1; Object.assign(S.goods, { grain: 60, greens: 30, fruit: 20, wood: 60, stone: 30 }); for (const g of ['wood', 'stone']) S.had[g] = S.goods[g]; S.bank = e.bank ?? 0; S.day0 = Math.floor((e.at + (e.tz ?? 0) * 60e3) / 864e5); note(S, 'found'); if (e.x !== undefined) { S.things.set('p0', { id: 'p0', kind: 'palace', level: 1, x: e.x, z: e.z, turn: e.turn ?? 0, coat: 0, at: e.at, paid: 0, site: null }); recount(S); ['farmer', 'farmer', 'woodcutter', 'builder', 'builder'].forEach((k, i) => settle(S, 'v' + i, k, e.at)); } },
  rename(S, e) { S.name = e.name ?? S.name; S.emblem = e.emblem ?? S.emblem; S.colour = e.colour ?? S.colour; },
  build(S, e) { if (S.things.has(e.id) || !BUILD[e.kind]) return; spend(S, e); const m = e.m ?? 0; S.things.set(e.id, { id: e.id, kind: e.kind, level: e.level ?? 1, whole: e.level > 1 || undefined, x: e.x, z: e.z, turn: e.turn ?? 0, coat: e.coat ?? 0, tall: e.tall, at: e.at, paid: e.c ?? 0, site: m > 0 ? { need: m, done: 0, at: e.at } : null }); recount(S); work(S, 0); if (e.m >= 30) note(S, 'begin', e.kind, e.level ?? 1, e.id); },
  up(S, e) { const t = S.things.get(e.id); if (!t || t.site) return; spend(S, e); t.level++; t.paid += e.c ?? 0; t.site = e.m > 0 ? { need: e.m, done: 0, at: e.at } : null; recount(S); work(S, 0); if (e.m >= 30) note(S, 'begin', t.kind, t.level, t.id); },
  /** A whole row at once: walls, or many of a kind. */
  line(S, e) { if (!BUILD[e.kind] || S.things.has(e.id + '.0')) return; spend(S, e); const n = e.p.length, m = e.m ?? 0; e.p.forEach(([x, z, turn], i) => S.things.set(e.id + '.' + i, { id: e.id + '.' + i, kind: e.kind, level: 1, x, z, turn, coat: 0, at: e.at, paid: Math.round((e.c ?? 0) / n), site: m > 0 ? { need: m / n, done: 0, at: e.at } : null })); recount(S); work(S, 0); if (m >= 20) note(S, 'begin', e.kind, 1, e.id + '.0'); },
  ups(S, e) { const l = e.ids.map(i => S.things.get(i)).filter(t => t && !t.site); if (!l.length) return; spend(S, e); for (const t of l) { t.level++; t.paid += Math.round((e.c ?? 0) / l.length); t.site = e.m > 0 ? { need: e.m / l.length, done: 0, at: e.at } : null; } recount(S); work(S, 0); if (e.m >= 20) note(S, 'begin', l[0].kind, l[0].level, l[0].id); },
  move(S, e) { const t = S.things.get(e.id); if (t) { t.x = e.x; t.z = e.z; t.turn = e.turn ?? t.turn; } }, coat(S, e) { const t = S.things.get(e.id); if (t) t.coat = e.coat; }, name(S, e) { const t = S.things.get(e.id) ?? S.people.get(e.id) ?? S.beasts.get(e.id); if (t) { if ('name' in e) t.name = e.name; if ('note' in e) t.note = e.note; } },
  /** Taken down by his own hand: within an hour everything comes back, later six tenths. */
  down(S, e) { const t = S.things.get(e.id); if (!t) return; const back = Math.round(t.paid * (e.at - t.at < HOUR ? 1 : 0.6)); S.purse += back; S.spent -= back; S.things.delete(e.id); for (const p of S.people.values()) { if (p.work === e.id) p.work = null; if (p.home === e.id) p.home = null; } recount(S); for (const p of S.people.values()) { if (!p.home) p.home = homeFor(S, null); if (!p.work && !TROOPS[p.trade]) { p.work = placeFor(S, p.trade); S.sum = null; } } },
  hire(S, e) { if (S.people.has(e.id)) return; spend(S, e); const p = settle(S, e.id, e.trade, e.at, e.c ?? 0); if (e.work && S.things.has(e.work)) { p.work = e.work; S.sum = null; } }, enlist(S, e) { if (S.people.has(e.id)) return; spend(S, e); const p = settle(S, e.id, e.trade, e.at, e.c ?? 0); if (knows(S, 'guard')) { p.xp = 1; S.sum = null; } },
  /** Another trade, another place of work, another home. */
  /** Soldiers who have learned something harder: they keep their names and their stars. */
  rise(S, e) { if (!TROOPS[e.trade]) return; spend(S, e); let n = 0; for (const id of e.ids ?? []) { const p = S.people.get(id); if (p && TROOPS[p.trade] && !p.trip) { p.trade = e.trade; n++; } } recount(S); if (n) note(S, 'rise', e.trade, n); },
  job(S, e) { const p = S.people.get(e.id); if (!p) return; spend(S, e); if (e.trade) p.trade = e.trade; if ('work' in e) p.work = e.work; else if (e.trade) p.work = placeFor(S, p.trade); if (e.home) p.home = e.home; recount(S); },
  beast(S, e) { if (S.beasts.has(e.id)) return; spend(S, e); S.beasts.set(e.id, { id: e.id, kind: e.kind, at: e.at, paid: e.c ?? 0, x: e.x, z: e.z, pen: e.pen ?? null }); recount(S); }, pen(S, e) { const b = S.beasts.get(e.id); if (b) { b.pen = e.pen ?? null; b.x = e.x; b.z = e.z; } },
  sell(S, e) { const n = Math.min(e.n, stock(S, e.good)); S.goods[e.good] = stock(S, e.good) - n; S.purse += e.c; S.sold[e.good] = (S.sold[e.good] ?? 0) + n; note(S, 'sold', e.good, n, e.c); }, buy(S, e) { spend(S, { c: e.c }); S.goods[e.good] = stock(S, e.good) + e.n; S.had[e.good] = (S.had[e.good] ?? 0) + e.n; if (e.offer) S.marks.add(e.offer); note(S, 'bought', e.good, e.n, e.c); },
  fix(S, e) { const t = S.things.get(e.id); if (!t) return; spend(S, e); t.hurt = 0; S.sum = null; }, feast(S, e) { spend(S, e); S.feast = e.at + 24 * HOUR; S.mood = Math.min(100, S.mood + 8); note(S, 'feast'); },
  /** A word from the balcony that holds for everybody. */
  law(S, e) { if (!LAWS[e.of] || ![-1, 0, 1].includes(e.to) || (S.law[e.of] ?? 0) === e.to || lawWait(S, e.of) > 0) return; S.law[e.of] = e.to; S.lawAt[e.of] = S.h; S.sum = null; note(S, 'law', e.of, e.to); },
  /** Coins from hand to hand: they like him for it, but only once a day. */
  alms(S, e) { spend(S, e); S.spent -= e.c ?? 0; const n = day(S); if (S.given === n) return; S.given = n; S.mood = Math.min(100, S.mood + Math.min(12, 30 * (e.c ?? 0) / Math.max(1, S.people.size))); note(S, 'alms', e.c); },
  answer(S, e) { const a = S.asks.get(e.id); if (!a || a.done) return; a.done = e.how; if (e.how === 'grant') { spend(S, e); S.mood = Math.min(100, S.mood + a.good); if (a.folk) for (let i = 0; i < a.folk; i++) if (S.people.size < totals(S).beds) settle(S, e.id + '-' + i, 'villager', e.at); } else if (e.how === 'promise') S.promise = { id: e.id, day: day(S) + 1, s: a.hours * 3600, from: day(S), had: e.had ?? 0 }; else S.mood = Math.max(5, S.mood - a.bad); note(S, 'answer', a.k, e.how); },
  /** His own traders: the money goes with them, the goods come back when he has studied the way there. */
  trade(S, e) { spend(S, e); S.spent -= e.c ?? 0; S.trips.push({ kind: 'trade', id: e.id, to: e.to, good: e.good, n: e.n, at: e.at, need: Math.round((CITIES[e.to]?.h ?? 4) * 60 * swift(S)), done: 0 }); note(S, 'trade', e.to); },
  /** The army leaves for a village. There it makes camp and waits for his word. */
  march(S, e) { const isle = REGIONS[e.region]?.isle ?? null, men = e.men.map(id => S.people.get(id)).filter(p => p && TROOPS[p.trade] && !p.trip && (p.isle ?? null) === isle); if (!men.length || !camp(S, e.region)) return; if (isle && !['war', 'mine'].includes(S.sea.states[isle].pact)) SEA.breaks(S, { state: isle }); for (const p of men) p.trip = e.id; S.trips.push({ kind: 'march', id: e.id, region: e.region, men: men.map(p => p.id), at: e.at, need: marchOf(S, e.region, men), done: 0, ...(isle ? { isle } : {}) }); S.sum = null; note(S, 'march', e.region); },
  /** His word: they attack. */
  fight(S, e) { const q = S.trips.find(x => x.id === e.trip && x.there !== undefined && !x.back); if (q) battle(S, q); }, march2: (S, e) => ACT.march(S, e), bond2: (S, e) => ACT.bond(S, e), grow2: (S, e) => ACT.grow(S, e), bring2: (S, e) => ACT.bring(S, e), recruit: (S, e) => ACT.enlist(S, e),
  /** Or they turn round, and nobody has lost anything but the way. */
  back(S, e) { const q = S.trips.find(x => x.id === e.trip && x.kind === 'march' && !x.back); if (q) { home(S, q); note(S, 'back', q.region); } },
  /** Something is to be learned: from now on every hour of study counts for it. What was begun once is taken up again. */
  learn(S, e) { const k = skill(e.skill), x = S.skills.get(e.skill); if (!k || x?.h !== undefined) return; if (x) x.off = false; else S.skills.set(e.skill, { at: e.at, need: k.h * 60, done: 0 }); note(S, 'learn', e.skill); },
  /** Put aside for something else: what has been studied for it stays. */
  aside(S, e) { const x = S.skills.get(e.skill); if (x && x.h === undefined) x.off = true; },
  /** Friendship, alliance, one kingdom. */
  bond(S, e) { const L = S.regions.get(e.region); if (!L || L.own || L.task || e.to !== L.bond + 1 || REGIONS[e.region].v.foe) return; L.task = { to: e.to, need: bondOf(e.region, e.to), done: 0, at: e.at }; note(S, 'bond', e.region, e.to); },
  /** A village of his grows. */
  grow(S, e) { const L = S.regions.get(e.region); if (!L?.own || L.up) return; spend(S, e); L.up = { need: e.m, done: 0, at: e.at }; note(S, 'grow', e.region); },
  /** People and animals of a village come to live in the capital. */
  bring(S, e) { const L = S.regions.get(e.region); if (!L?.own) return; if (e.folk) for (let i = 0; i < e.folk && L.folk > 4 && S.people.size < totals(S).beds; i++) { const id = e.id + '-' + i; if (S.people.has(id)) continue; const p = settle(S, id, FROM[i % FROM.length], e.at); p.from = e.region; L.folk--; } for (const [k, n] of Object.entries(e.herd ?? {})) for (let i = 0; i < n && (L.herd[k] ?? 0) > 0; i++) { const id = e.id + '-' + k + i; if (S.beasts.has(id)) continue; const c = BEASTS[k], T = totals(S); if (c.in && (T.pens[c.in]?.length ?? 0) >= T.rooms[c.in]) break; S.beasts.set(id, { id, kind: k, at: e.at, paid: 0, x: e.x, z: e.z, pen: null, from: e.region }); L.herd[k]--; S.sum = null; } recount(S); },
  /** So many seconds he has spent in the kingdom on that day. Every full hour costs. */
  time(S, e) { const a = S.played.get(e.d) ?? 0, b = a + Math.max(0, Math.min(7200, e.s)), n = Math.floor(b / 3600) - Math.floor(a / 3600); S.played.set(e.d, b); if (S.played.size > 40) S.played.delete(Math.min(...S.played.keys())); if (n > 0) { S.purse -= TOLL * n; note(S, 'toll', Math.floor(b / 3600), TOLL * n); } },
  /** So many minutes a day and no more, if he wants it. */
  limit(S, e) { S.limit = Math.max(0, e.m ?? 0); },
  scout(S, e) { if (!REGIONS[e.region] || S.regions.has(e.region) || S.trips.some(t => t.region === e.region && !t.kind)) return; spend(S, e); S.trips.push({ region: e.region, at: e.at, need: wayOf(S, e.region), done: 0 }); note(S, 'scout', e.region); }, truce(S, e) { S.lastTruce = e.at; S.truce = Math.max(S.truce, e.until ?? e.at + 72 * HOUR); S.truces++; note(S, 'truce'); }, mark(S, e) { if (S.marks.has(e.key)) return; S.marks.add(e.key); if (e.key[0] === 'c') note(S, 'chapter', +e.key.slice(1)); if (e.c) { S.purse += e.c; } if (e.g) for (const [g, n] of Object.entries(e.g)) { S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } },
};
Object.assign(ACT, SEA);
/** Who builds what right now: [[place, speed]…]. Every builder has a place of his own; builders without one help where most is left to do, up to three at a place, each half as much again. */
export function crews(S) { const T = totals(S), l = T.sites.sort((a, b) => a.site.at - b.site.at || (a.id < b.id ? -1 : 1)).slice(0, T.crews).map(t => [t, 1, 0]); let idle = T.crews - l.length; if (l.length && idle > 0) { const by = l.slice().sort((a, b) => (b[0].site.need - b[0].site.done) - (a[0].site.need - a[0].site.done) || (a[0].id < b[0].id ? -1 : 1)); for (let round = 1; round <= 3 && idle > 0; round++) for (const q of by) if (idle > 0) { q[1] += 0.5; q[2]++; idle--; } } return l; }
/** Minutes of study go to the builders. What he studies while nobody has anything to build is not kept; only at the founding there is a little to begin with. */
function work(S, minutes) { const kept = S.bank; let left = S.bank + minutes, guard = 0; while (left > 0.001 && guard++ < 400) { const l = crews(S); if (!l.length) break; const step = Math.min(left, ...l.map(([t, v]) => (t.site.need - t.site.done) / v)); left -= step; for (const [t, v] of l) { t.site.done += step * v; if (t.site.done >= t.site.need - 1e-6) { t.site = null; t.whole = undefined; t.since = S.h; S.sum = null; if (levelOf(t.kind, t.level).m >= 8) note(S, 'built', t.kind, t.level, t.id); for (const p of S.people.values()) { if (!p.home) p.home = homeFor(S, null); if (!p.work && !TROOPS[p.trade]) { const w = placeFor(S, p.trade); if (w) { p.work = w; S.sum = null; } } } } } } S.bank = Math.max(0, Math.min(kept, left)); }

// MARK: time goes by
const day = S => Math.floor(S.h / 24); export const today = day;
const WEATHER = (n, S) => { const m = +dayKey(n).slice(5, 7), w = luck('weather', S.founded, n), cold = m === 12 || m <= 2, hot = m >= 6 && m <= 9; if (cold) return w < 0.10 ? 'storm' : w < 0.34 ? 'rain' : w < 0.42 ? 'snow' : w < 0.52 ? 'fog' : w < 0.72 ? 'cloud' : 'sun'; if (hot) return w < 0.03 ? 'storm' : w < 0.07 ? 'rain' : w < 0.17 ? 'heat' : w < 0.32 ? 'cloud' : 'sun'; return w < 0.06 ? 'storm' : w < 0.27 ? 'rain' : w < 0.34 ? 'fog' : w < 0.55 ? 'cloud' : 'sun'; };
export const weather = (S, n = day(S)) => S.founded ? WEATHER(n, S) : 'sun';
/** How much more is done on a day on which he studied. */
export const boost = d => Math.min(3, 1 + 0.2 * (d?.s ?? 0) / 3600);
function hour(S, W) {
  const hod = S.h % 24, n = day(S), T0 = totals(S), d = W.days.get(n), f = boost(d); if (hod === 0) dawn(S, W, n);
  const T = totals(S), sky = weather(S, n), mood = S.mood >= 80 ? 1.15 : S.mood >= 45 ? 1 : 0.8, able = (1 + 0.1 * grade(S, 'harvest')) * (knows(S, 'school') ? 1.2 : 1); trips(S, 60, true); if (hod % 6 === 0) wage(S, T, W, n); seaHour(S, W);
  if (hod >= 6 && hod < 18) { const k = f * mood * (S.hungry > 2 ? 0.6 : 1) / 12 * (1 + 0.03 * T.wise) * able; for (const j of T.jobs) { const w = Math.min(j.n, j.who.length); if (!w || j.k < 0.3) continue; let q = w * k * j.k; const kind = j.t.kind; if (kind === 'field' || kind === 'garden') q *= (knows(S, 'water') ? 1.4 : 1) * (sky === 'heat' ? 0.6 : sky === 'rain' ? 1.2 : sky === 'storm' ? 0.7 : 1); if (kind === 'pier' && knows(S, 'boats')) q *= 1.5; if (kind === 'pier' && sky === 'storm') q = 0; if (j.b.pen) { const herd = T.pens[j.b.pen] ?? [], share = herd.length / Math.max(1, T.jobs.filter(x => x.b.pen === j.b.pen && x.who.length).length), care = Math.min(1, w * 14 / Math.max(1, share)); for (const [g, v] of Object.entries(yieldOf(herd))) add(S, g, v / Math.max(1, T.jobs.filter(x => x.b.pen === j.b.pen && x.who.length).length) * care * k); continue; }
      if (j.b.self) for (const [g, v] of Object.entries(j.b.self)) add(S, g, v * q * 0.5); let out = j.b.out; if (j.b.pick) { const g = Object.keys(j.b.pick).filter(x => x !== 'armour' || knows(S, 'armour')).sort((a, b) => stock(S, a) / j.b.pick[a] - stock(S, b) / j.b.pick[b])[0]; out = { [g]: j.b.pick[g] }; } if (!out) continue; if (j.b.use) { for (const [g, v] of Object.entries(j.b.use)) q = Math.min(q, stock(S, g) / v); if (q <= 0) continue; let room = 0; for (const g of Object.keys(out)) room = Math.max(room, T.cap - stock(S, g)); if (room <= 0) continue; for (const [g, v] of Object.entries(j.b.use)) S.goods[g] = stock(S, g) - v * q; } for (const [g, v] of Object.entries(out)) S.made[g] = (S.made[g] ?? 0) + add(S, g, v * q); } }
  if (hod === 7 || hod === 13 || hod === 19) eat(S, T, 1 / 3);
  // the mood leans towards what the people have reason for
  const m = content(S, T, W, n); S.parts = m.parts; S.mood = clamp(S.mood + (m.v - S.mood) * 0.05, 4, 100);
  if (S.raid && S.h >= S.raid.h) fight(S, T, W);
}
/** What everybody brings in, every six hours: those who work, the merchants, the villages. More after a day on which he studied. */
export const effort = d => clamp(0.5 + 0.14 * (d?.s ?? 0) / 3600, 0.5, 1.6);
export function wages6(S, T, W, n) { const k = effort(W.days.get(n - 1)) * (0.55 + 0.55 * S.mood / 100) * (knows(S, 'mint') ? 1.4 : 1) * (1 + 0.15 * grade(S, 'gold')) * law(S, 'tax', 'pay') * law(S, 'watch', 'pay'), at = {}; let hands = 0, sell = 0; for (const j of T.jobs) { const m = Math.min(j.n, j.who.length); if (!m || j.k < 0.3) continue; if (j.t.kind === 'market') sell += m; else { hands += m; at[j.t.id] = m; } } const work = 0.11 * hands ** 0.6 * k, trade = 0.2 * Math.min(sell, 1 + T.trade / 5) ** 0.8 * k; let lands = 0; const by = {}; for (const [id, L] of S.regions) { const v = TITHE[REGIONS[id].need] * (1 + 0.2 * (L.lv - REGIONS[id].v.lv)) * (L.own ? L.loyal / 100 : L.bond === 2 ? 0.5 : L.bond === 1 ? 0.25 : 0) * k; if (v > 0) { by[id] = v; lands += v; } } { const f = lands > 0 ? lands ** 0.75 / lands : 0; lands *= f; for (const id of Object.keys(by)) by[id] *= f; } const vein = knows(S, 'goldmine') ? 2 : 0; return { work, trade, lands, vein, all: work + trade + lands + vein, at, hands, by }; }
function wage(S, T, W, n) { if (!S.people.size) return; const x = wages6(S, T, W, n); S.purse += x.all; S.income = [4 * x.work, 4 * x.trade, 4 * x.lands, 4 * x.vein]; S.paid = { h: S.h, ...x }; }
export const yieldOf = herd => { const o = {}; for (const a of herd) for (const [g, v] of Object.entries(BEASTS[a.kind].d)) o[g] = (o[g] ?? 0) + v; return o; };
function eat(S, T, part) { const need = (S.people.size + 0.2 * S.men) * part * law(S, 'bread', 'food'); if (!need) return; const have = FOOD.map(g => [g, stock(S, g) * GOODS[g][2]]).filter(x => x[1] > 0), all = sum(have, x => x[1]); if (all <= need * 0.6) { if (S.hungry++ === 2) note(S, 'hunger'); } else S.hungry = 0; const k = all ? Math.min(1, need / all) : 0; for (const [g] of have) S.goods[g] = stock(S, g) * (1 - k); }
/** Why they are content or not: seven parts, each 0..1, with its weight. */
export function content(S, T, W, n) {
  const pop = Math.max(1, S.people.size), r = rank(S), parts = {}; let word = 0, w = 0; for (let k = 0; k < 4; k++) { const d = W.days.get(n - k), q = d?.q, off = d?.x || S.truce > S.h * HOUR - (S.tz ?? 0) * 60e3; let v = off ? 0.75 : q && q[1] ? q[0] / q[1] : d && d.s > 0 ? Math.min(1, d.s / 10800) * 0.8 : 0; if (k === 0) { if (!off && v < 0.75) continue; } const g = [1, 1, 0.7, 0.4][k]; word += v * g; w += g; } parts.word = [w ? word / w : 0.6, 32, null];
  const days = foodIn(S) / Math.max(1, pop), kinds = FOOD.filter(g => stock(S, g) * GOODS[g][2] >= pop * 0.4).length, menu = Math.min(8, Math.round(2 + r * 0.8)); parts.food = [clamp(days / 3) * clamp(0.4 + 0.6 * kinds / menu), 19, kinds < menu ? ['kinds', kinds, menu] : null];
  const have = T.homes ? T.homeLevel / T.homes : 0, wish = 1 + r * 0.42; parts.homes = [clamp(T.beds / pop) * clamp(0.4 + 0.6 * have / wish), 13, T.beds < pop ? ['beds', T.beds, pop] : have < wish - 0.05 ? ['level', have, wish] : null];
  parts.water = [r < 2 ? clamp(T.water / pop) : 0.55 * clamp(T.water / pop) + 0.45 * clamp(T.health / pop), 11, T.water < pop ? ['wells', Math.round(T.water), pop] : r >= 2 && T.health < pop ? ['heal', Math.round(T.health), pop] : null];
  const want = threat(r, S.wins + S.losses); parts.safety = [r < 1 ? 1 : clamp(T.def / Math.max(1, want)), 10, r >= 1 && T.def < want ? ['guard', Math.round(T.def), Math.round(want)] : null];
  const goods = wants(r), miss = goods.filter(([g, k]) => stock(S, g) < pop * k).map(x => x[0]), need = pop * (0.5 + 0.15 * r); parts.joy = [clamp((T.joy + T.players * 6 + (S.feast > S.h * HOUR - (S.tz ?? 0) * 60e3 ? 40 + pop * 0.3 : 0)) / need) * (goods.length ? 1 - 0.45 * miss.length / goods.length : 1), 15, miss.length ? ['goods', ...miss] : T.joy < need ? ['joy', Math.round(T.joy), Math.round(need)] : null];
  let v = 0, t = 0; for (const [a, b] of Object.values(parts)) { v += a * b; t += b; } return { v: clamp(v / t * 100 + Math.min(6, T.calm * 0.3) + 2 * grade(S, 'heart') + lawJoy(S), 4, 100), parts }; }
/** Things of daily life that people of a larger place expect in the market, and how much of it each of them uses up in a day. */
export const wants = r => [['pottery', 0.008, 3], ['cloth', 0.010, 4], ['oil', 0.010, 5], ['medicine', 0.006, 6], ['books', 0.004, 7]].filter(x => r >= x[2]);
export const threat = (r, k = 0) => r < 1 ? 0 : 8 * 1.8 ** r * (1 + 0.03 * k);
function dawn(S, W, n) {
  const T = totals(S), y = W.days.get(n - 1), pop = S.people.size, r = rank(S), key = (...k) => luck(S.founded, n, ...k); for (const g of Object.keys(S.sold)) S.sold[g] *= 0.8; for (const [g, k] of wants(r)) S.goods[g] = Math.max(0, stock(S, g) - pop * k);
  // the lands: what they send, whether they stay, how they grow
  for (const [id, L] of S.regions) { const k = share(L) * (1 + 0.35 * (L.lv - REGIONS[id].v.lv)); if (k > 0) for (const [g, v] of Object.entries(REGIONS[id].more)) add(S, g, v * k); if ((L.own || L.bond) && L.folk < FOLK[Math.min(L.lv, FOLK.length - 1)] && key('folk', id) < 0.4) L.folk++; if (L.p < L.full) L.p = Math.min(L.full, L.p * 1.04); if (!L.own) continue; L.loyal = clamp(L.loyal + (S.mood >= 60 ? 4 : S.mood >= 42 ? 1 : -4) + ((y?.s ?? 0) >= 3600 ? 2 : -3) + law(S, 'tax', 'loyal'), 0, 100); if (L.loyal <= 0) { L.own = 0; L.bond = 0; L.up = null; L.p = Math.round(L.p * 1.15); L.c = 5 * REGIONS[id].need; S.taken.delete(id); S.sum = null; note(S, 'revolt', id); } }
  if (knows(S, 'pearls')) add(S, 'pearls', 0.6);
  if (S.promise && n > S.promise.day) { let s = 0; for (let k = S.promise.from; k <= S.promise.day; k++) s += W.days.get(k)?.s ?? 0; s -= S.promise.had ?? 0; const kept = s >= S.promise.s; S.mood = clamp(S.mood + (kept ? 12 : -9), 5, 100); note(S, kept ? 'kept' : 'broken', S.promise.s / 3600); S.promise = null; }
  const since = n - Math.floor((S.founded + (S.tz ?? 0) * 60e3) / 864e5); if (S.mood >= 68 && pop < T.beds && since > 1 && key('family') < 0.45) { const id = 'f' + n; settle(S, id, 'villager', S.founded + since * 864e5); note(S, 'family', id); }
  const sky = weather(S, n); if (sky === 'storm' && r >= 1 && !knows(S, 'observatory')) { const l = [...S.things.values()].filter(t => !t.site && t.level === 1 && ['home', 'coop', 'fold', 'pier', 'palisade', 'tower', 'lodge', 'field'].includes(t.kind)); const k = Math.min(3, Math.floor(l.length * 0.06 + key('storm'))); for (let i = 0; i < k; i++) { const t = pick(l, S.founded, n, 'hit', i); if (t && !t.hurt) { t.hurt = 0.5; note(S, 'storm', t.kind, t.id); } } S.sum = null; }
  if (S.asks.size > 30) for (const [id, a] of S.asks) if (a.done || a.day < n - 8) S.asks.delete(id); for (const a of S.asks.values()) if (!a.done && n - a.day >= 3) { a.done = 'late'; S.mood = clamp(S.mood - 3, 5, 100); note(S, 'late', a.k); } if (since > 0 && pop >= 6 && ![...S.asks.values()].some(a => !a.done) && key('ask') < 0.55) { const l = ASKS.filter(a => r >= a.r && (!a.if || a.if(S, T))); const a = pick(l, S.founded, n, 'which'); if (a) { const g = 1.45 ** r; S.asks.set('q' + n, { id: 'q' + n, day: n, k: a.k, c: Math.round((a.c ?? 0) * g), g: a.g ? Object.fromEntries(Object.entries(a.g).map(([k, v]) => [k, Math.ceil(v * (1 + 0.45 * r))])) : {}, hours: a.hours ?? 3 + Math.floor(r / 3), good: a.good ?? 6, bad: a.bad ?? 5, folk: a.folk }); } }
  // caravans from other towns: every third or fourth day, two days long
  if (S.things.size && T.trade > 0) { if (S.offers && n >= S.offers.till) S.offers = null; if (!S.offers && key('caravan') < 0.42) { const l = [], pool = [...RARE, 'tools', 'cloth', 'iron', 'leather', 'saddles', 'medicine', 'books', 'olives', 'herbs']; for (let i = 0; i < 4; i++) { const g = pool[Math.floor(key('good', i) * pool.length)]; if (l.some(o => o.g === g)) continue; const n1 = Math.max(1, Math.round((g in { spice: 1, silk: 1, gold: 1, pearls: 1, books: 1, saddles: 1 } ? 3 : 10) * (0.6 + key('n', i)) * (1 + r * 0.25))); l.push({ id: `o${n}-${i}`, g, n: n1, c: Math.max(1, Math.round(GOODS[g][1] * n1 * (2.6 + 1.6 * key('p', i)))) }); } S.offers = { day: n, till: n + 2, from: pick(['Fas', 'Damas', 'Venezia', 'Tunis', 'Basra', 'Samarqand', 'Zanzibar', 'Qurtuba'], S.founded, n, 'from'), l }; note(S, 'caravan', S.offers.from); } }
  // enemies: they are announced two days before
  if (!S.raid && r >= 1 && since >= 4 && n - (S.lastRaid ?? -9) >= 5 && key('raid') < 0.24 + 0.03 * r) { const who = pick(raiders(S), S.founded, n, 'who'), early = knows(S, 'spies') ? 4 : 2; S.raid = { id: 'r' + n, who, h: (n + early) * 24 + (who === 'night' ? 23 : 18 + Math.floor(key('hour') * 4)), power: Math.round(threat(r, S.wins + S.losses) * (0.65 + (0.55 + 0.05 * r) * key('power')) * (knows(S, 'watch') ? 0.8 : 1)), side: key('side') }; S.lastRaid = n + early; note(S, 'warning', who, S.raid.power); }
  seaDawn(S, W, n); void y; }
/** What people come to the king with. */
export const ASKS = [{ k: 'bread', r: 0, g: { grain: 20 }, if: S => foodIn(S) > 60, good: 6 }, { k: 'wedding', r: 0, c: 4, good: 7, bad: 3 }, { k: 'roof', r: 0, g: { wood: 10 }, good: 6 }, { k: 'teacher', r: 1, c: 6, good: 7 }, { k: 'tools', r: 2, c: 6, good: 6 }, { k: 'guards', r: 1, c: 5, good: 5, bad: 6 }, { k: 'healer', r: 1, c: 6, good: 7, bad: 7 }, { k: 'dispute', r: 1, c: 3, good: 5 }, { k: 'poet', r: 1, c: 4, good: 6, bad: 2 }, { k: 'guests', r: 1, c: 3, g: { grain: 10 }, folk: 2, if: (S, T) => S.people.size + 2 <= T.beds, good: 5, bad: 4 }, { k: 'festival', r: 2, c: 9, good: 10, bad: 4 }, { k: 'orphans', r: 2, c: 7, good: 9, bad: 8 }, { k: 'road', r: 2, g: { stone: 20 }, good: 6 }, { k: 'cloth', r: 3, g: { cloth: 3 }, if: S => (S.had.cloth ?? 0) > 3, good: 8 }, { k: 'lamp', r: 4, g: { oil: 5 }, if: S => (S.had.oil ?? 0) > 5, good: 8 }, { k: 'books', r: 4, g: { books: 1 }, if: S => (S.had.books ?? 0) > 1, good: 10 }];
/** Who does not come back: k is how likely that is. With physicians every third of them lives, and is well again after two days. Whoever has won gets nearer to his next star. */
export function fall(S, men, key, k) { const dead = []; let sore = 0; for (const p of men) { if (luck(key, p.id) >= k * (p.trade === 'knight' && k < 1 ? 0.7 : 1)) { p.xp = (p.xp ?? 0) + 1; continue; } if (knows(S, 'healing') && luck(key, p.id, 'life') < 0.34) { p.sore = S.h + 48; sore++; } else dead.push({ id: p.id, trade: p.trade, ...(p.name ? { name: p.name } : {}), xp: p.xp ?? 0 }); } for (const x of dead) S.people.delete(x.id); S.fallen += dead.length; recount(S); return { dead, sore }; }
/** An attack on the town. Whoever stands there with less than half of their strength loses all his gold; the nearer he comes to them, the less they get. */
function fight(S, T, W) {
  const q = S.raid, off = S.truce > S.h * HOUR - (S.tz ?? 0) * 60e3 || W.days.get(day(S))?.x; if (off) { q.h += 48; note(S, 'waits', q.who); return; } S.raid = null; const d = T.def * (0.85 + 0.3 * S.mood / 100), k = d / Math.max(1, q.power), men = free(S), r = { ...q, def: Math.round(d), won: k >= 1, hit: [], coins: 0, goods: {}, herd: {} };
  if (r.won) { S.wins++; r.coins = Math.max(3, Math.round(q.power * 0.15)); S.purse += r.coins; S.mood = clamp(S.mood + 7, 5, 100); Object.assign(r, fall(S, men, q.id, 0.2 / k ** 1.5)); note(S, 'won', q.who, q.power, r.def, r.coins); }
  else { S.losses++; const miss = clamp(1 - k), l = [...S.things.values()].filter(t => !t.site && !t.hurt && BUILD[t.kind].cat !== 'beauty' && t.kind !== 'palace'), m = Math.min(l.length, Math.ceil(l.length * 0.16 * miss + 0.5)); for (let i = 0; i < m; i++) { const t = l.splice(Math.floor(luck(q.id, i) * l.length), 1)[0]; if (t) { t.hurt = 0.4 + 0.4 * miss; r.hit.push(t.id); } } for (const g of Object.keys(S.goods)) { const x = Math.floor(S.goods[g] * 0.3 * miss); if (x > 0) { S.goods[g] -= x; r.goods[g] = x; } }
    r.coins = -Math.floor(Math.max(0, coins(S, W)) * (k < 0.5 ? 1 : 2 * (1 - k)) * (knows(S, 'vault') ? 0.5 : 1)); S.purse += r.coins; let n = 0; for (const b of [...S.beasts.values()]) if (n < 12 && luck(q.id, b.id) < 0.3 * miss) { S.beasts.delete(b.id); r.herd[b.kind] = (r.herd[b.kind] ?? 0) + 1; n++; }
    Object.assign(r, fall(S, men, q.id, 0.3 + 0.5 * miss)); S.mood = clamp(S.mood - 6 - 8 * miss, 5, 100); note(S, 'lost', q.who, q.power, r.def, r.coins, r.hit.length); }
  S.sum = null; S.last = r; S.raids.push(r); if (S.raids.length > 40) S.raids.shift(); }

/** The kingdom through time: everything from the beginning when it is loaded, afterwards only what is new. */
export class Reign {
  constructor(events = [], days = [], now = Date.now()) { this.load(events, days, now); }
  get founded() { return !!this.S.founded; }
  load(events, days, now) {
    const ids = new Set(); this.events = events.filter(e => e && ACT[e.k] && !ids.has(keyOf(e)) && ids.add(keyOf(e))); this.days = days; const S = this.S = fresh(), W = this.W = wages(days), l = this.events.slice().sort(ORDER), start = this.start = l.find(e => e.k === 'found'); this.given = new Map(); this.marks = new Map(); this.live = false; if (!start) { S.sum = null; totals(S); return this; }
    this.tz = (start.tz ?? 0) * 60e3; S.h = this.first = this.H(start.at); this.from = Math.floor(S.h / 24); for (const e of l) this.mark(e); this.given.set(this.from, this.minutes(this.from, start.st ?? (start.today ?? 0) * 60)); let i = 0; const end = Math.max(S.h, this.H(now)); this.end = end;
    const act = e => { this.reach(e); ACT[e.k](S, e, W); }; for (let h = S.h; h <= end; h++) { S.h = h; if (h > this.first) { this.study(h, h === end ? l.slice(i).find(e => e.st !== undefined && e.k !== 'time' && this.H(e.at) >= h)?.st : undefined); hour(S, W); } while (i < l.length && this.H(l[i].at) <= h) act(l[i++]); } while (i < l.length) act(l[i++]); this.study(end); this.live = true; this.keep(); return this; }
  /** Minutes that count for the builders after so many seconds of study on day k. */
  minutes(k, s) { const d = this.W.days.get(k); if (!d) return 0; const all = d.s / 60 + (d.k ?? 0) / 60 * READ; return d.s > 0 ? Math.min(all, s / 60 * all / (d.s / 60)) : 0; }
  mark(e) { if (e.st === undefined || e.k === 'time') return; const h = (e.at + this.tz) / HOUR, k = Math.floor(h / 24); if (!this.marks.has(k)) this.marks.set(k, []); const m = this.marks.get(k); m.push([h - k * 24, Math.max(e.st, m.length ? m.at(-1)[1] : 0)]); }
  /** Before something he did takes effect, the builders get what he had studied until then. */
  reach(e) { if (e.st === undefined || e.k === 'found') return; const k = Math.floor((e.at + this.tz) / HOUR / 24); this.hand(k, this.minutes(k, e.st)); }
  hand(k, v) { const had = this.given.get(k) ?? 0; if (v > had + 0.01) { this.given.set(k, v); work(this.S, v - had); trips(this.S, v - had); learn(this.S, v - had); voyage(this.S, v - had, this.W); } }
  H(t) { return Math.floor((t + this.tz) / HOUR); }
  keep() { totals(this.S); }
  /** Minutes of study reach the builders in the hour in which they were studied (d.h); when that is not known, evenly between two things he did. `cap`: in the hour that is still running, what he studied after his first order of that hour comes after it. */
  study(until, cap) { const n = Math.floor(until / 24); for (let k = Math.max(this.from, n - (this.live ? 8 : 1)); k <= n; k++) { const d = this.W.days.get(k); if (!d) continue; const all = this.minutes(k, d.s) || (d.k ?? 0) / 60 * READ; if (k < n || until >= this.end) { this.hand(k, k === n && cap !== undefined ? Math.min(all, this.minutes(k, cap)) : all); continue; } const h = until % 24; if (d.h) { let v = 0, whole = 0; for (let i = 0; i < 24; i++) { whole += d.h[i] ?? 0; if (i < h) v += d.h[i] ?? 0; } if (whole > 0) { this.hand(k, all * v / whole); continue; } } const last = k === Math.floor(this.end / 24) ? this.end % 24 + 1 : 24; let a = [0, 0], b = [last, all]; for (const [x, s] of this.marks.get(k) ?? []) { const v = this.minutes(k, s); if (x <= h) a = [x, v]; else { b = [x, v]; break; } } this.hand(k, a[1] + (b[1] - a[1]) * clamp((h - a[0]) / Math.max(0.01, b[0] - a[0]))); } }
  /** Time goes on. Gives true when an hour has passed. */
  to(now) { if (!this.start) return false; const end = this.H(now); let any = false; while (this.S.h < end) { this.end = this.S.h + 1; this.S.h++; this.study(this.S.h); hour(this.S, this.W); any = true; } if (any) this.keep(); return any; }
  add(e) { this.events.push(e); if (!this.start) return void this.load(this.events, this.days, e.at); this.to(e.at); this.mark(e); ACT[e.k](this.S, e, this.W); this.keep(); }
  /** Has the other device known of more study than this one does? Then everything has to be worked out in its right order. */
  get ahead() { const k = Math.floor(this.S.h / 24), m = this.marks.get(k); return !!m?.length && m.at(-1)[1] / 60 > (this.given.get(k) ?? 0) + 1; }
  /** The app has counted more study. */
  learn(days, now) { const old = this.W, W = wages(days), today = this.start ? Math.floor(this.H(now) / 24) : 0; this.days = days; let past = false; for (const n of new Set([...old.days.keys(), ...W.days.keys()])) { if (n >= today - 1 || n < (this.from ?? 0)) continue; const a = old.days.get(n), b = W.days.get(n); if (!a || !b || Math.abs(a.s - b.s) > 60 || String(a.q) !== String(b.q)) past = true; } if (!this.start || past || this.ahead || this.H(now) - this.S.h > 1) return void this.load(this.events, days, now); this.W = W; this.to(now); this.end = this.S.h; this.study(this.S.h); this.keep(); }
  /** What the other device has done. */
  merge(list, now) { const have = new Set(this.events.map(keyOf)), l = list.filter(e => e && ACT[e.k] && !have.has(keyOf(e))); if (!l.length) return false; const S = this.S; const last = this.events.reduce((m, e) => Math.max(m, e.at), 0); if (this.start && l.every(e => e.k !== 'found' && this.H(e.at) >= S.h && e.at >= last)) { this.to(now); for (const e of l.sort(ORDER)) { this.events.push(e); this.mark(e); ACT[e.k](this.S, e, this.W); } this.keep(); } else this.load([...this.events, ...l], this.days, now); return true; }
}
const ORDER = (a, b) => a.at - b.at || (keyOf(a) < keyOf(b) ? -1 : keyOf(a) > keyOf(b) ? 1 : 0);
/** Every event has a number of its own: `eid` when `id` already says whom it is about. */
export const keyOf = e => e.eid ?? e.id;
export const play = (events, days, now) => { const r = new Reign(events, days, now); return { S: r.S, W: r.W }; };
/** Everybody who is on the road gets on: by the clock, and by what he studies. */
function trips(S, m, clock = false) { for (const t of [...S.trips]) {
  if (clock && t.isle) continue;
  if (t.there !== undefined && !t.back) { if (clock && !t.siege && S.h - t.there >= 48) { note(S, 'tired', t.region); home(S, t); } continue; } t.done += m; if (t.done < t.need) continue;
  if (t.kind === 'march' && !t.back) { t.there = S.h; note(S, 'arrived', t.region, t.id); continue; } S.trips.splice(S.trips.indexOf(t), 1); if (t.kind === 'march') { for (const id of t.men) { const p = S.people.get(id); if (p) p.trip = null; } S.sum = null; note(S, 'returned', t.men.length); continue; }
  if (t.kind === 'trade') { S.goods[t.good] = stock(S, t.good) + t.n; S.had[t.good] = (S.had[t.good] ?? 0) + t.n; S.traded++; note(S, 'traded', t.to, t.good, t.n); continue; }
  const r = REGIONS[t.region], c = 1 + r.need + Math.floor(luck(S.founded, t.region, 'find') * 3 * r.need); S.regions.set(t.region, place(S, t.region)); S.purse += c; if (r.opens) S.flags[r.opens] = true; S.sum = null; note(S, 'region', t.region, c); } }
/** The army turns round: half the time it took to come. */
function home(S, t) { t.back = true; t.done = 0; t.need = Math.round(t.need / 2); delete t.there; t.men = t.men.filter(id => S.people.has(id)); if (!t.men.length) S.trips.splice(S.trips.indexOf(t), 1); }
/** What these men are worth at that place: the ground, the walls, their stars, and the soldiers of his allies. */
export const strength = (S, men, id = null) => { const r = id && REGIONS[id], f = r ? FIELD[r.kind] : [1, 1, 1, 1], walls = r?.v.lv >= 4; let a = 0; for (const p of men) { const k = ARM[p.trade] ?? 0; a += (TROOPS[p.trade]?.p[1] ?? 0) * worth(S, p) * f[k] * (walls ? k === 3 ? 1.6 : k === 2 ? 0.75 : 1 : 1); } return Math.round(a * (0.85 + 0.3 * S.mood / 100) + (r && men.length ? r.isle ? friendsThere(S, r.isle) : helpers(S, true) : 0)); };
/** Villages over there that have come over to him send their own men along. */
const friendsThere = (S, isle) => { let n = 0; for (const [id, L] of S.regions) if (REGIONS[id].isle === isle) n += L.bond === 2 ? L.p * 0.35 : L.own ? L.p * 0.12 * L.loyal / 100 : 0; return Math.round(n); };
/** How likely it is that an army of strength a beats one of strength p. */
export const chance = (a, p) => a <= 0 ? 0 : clamp((a * 1.12 - p) / (a * 0.24));
/** Soldiers who could march now. */
export const free = S => [...S.people.values()].filter(p => TROOPS[p.trade] && !p.trip && !p.isle && (p.sore ?? 0) <= S.h);
/** A place is his now. When a capital falls, the whole island lays down its arms. */
function conquer(S, t, L, loyal) { S.took++; Object.assign(L, { own: 1, bond: 0, task: null, loyal }); S.taken.set(t.region, S.h); const r = REGIONS[t.region]; if (r.capital) kneel(S, r.capital, 'sword'); }
/** They open the gate by themselves: from hunger, or for a good word. Nobody dies, and what lies in the stores stays whole. */
export function take(S, t, L, o = {}) { const r = REGIONS[t.region], f = camp(S, t.region), q = { id: t.id, who: f?.who ?? null, region: t.region, march: 1, power: f?.power ?? 0, def: strength(S, t.men.map(i => S.people.get(i)).filter(Boolean), t.region), won: true, h: S.h, goods: {}, hit: [], folk: L.folk, herd: { ...L.herd }, coins: L.c, dead: [], sore: 0, ...o }; S.purse += L.c; L.c = 0; for (const [g, n] of Object.entries(r.gift ?? {})) { q.goods[g] = n; S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } conquer(S, t, L, 55); S.mood = clamp(S.mood + 10, 5, 100); note(S, 'yielded', t.region, q.coins); S.sum = null; t.siege = null; home(S, t); S.last = q; S.raids.push(q); if (S.raids.length > 40) S.raids.shift(); }
/** The battle for a village. Won: it is his, with everybody and everything in it. Lost: nobody comes back. */
function battle(S, t) {
  const men = t.men.map(id => S.people.get(id)).filter(Boolean), foe = camp(S, t.region), L = S.regions.get(t.region), r = REGIONS[t.region]; if (!foe || !men.length) return home(S, t);
  const far = REGIONS[t.region].isle || t.siege, x = far ? storm(S, t) : null, power = x ? x.p : foe.power, a = (x ? x.a : strength(S, men, t.region)) * (0.88 + 0.24 * luck(t.id, 'day', t.siege ? Math.floor(t.siege.h) : '')), won = a >= power, q = { id: t.id, who: foe.who, region: t.region, march: 1, storm: t.siege ? 1 : undefined, power, def: Math.round(a), won, h: S.h, coins: 0, goods: {}, hit: [], folk: 0, herd: {} }; Object.assign(q, fall(S, men, t.id, won ? x ? x.loss : 0.45 * (foe.power / Math.max(1, a)) ** 1.4 : x ? Math.max(0.6, x.loss) : 1));
  if (won) { conquer(S, t, L, 35); q.coins = L.c; S.purse += L.c; L.c = 0; q.folk = L.folk; q.herd = { ...L.herd }; for (const [g, n] of Object.entries(r.gift ?? {})) { q.goods[g] = n; S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } S.mood = clamp(S.mood + 8, 5, 100); note(S, 'took', t.region, q.coins); }
  else { L.p = Math.round(L.p * (1 - 0.3 * Math.min(1, a / foe.power))); S.mood = clamp(S.mood - 8, 5, 100); note(S, 'beaten', t.region, q.dead.length); }
  S.sum = null; t.siege = null; home(S, t); S.last = q; S.raids.push(q); if (S.raids.length > 40) S.raids.shift(); }
export { ACT, RANKS };

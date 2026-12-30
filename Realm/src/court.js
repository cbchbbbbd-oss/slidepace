// The ruler in his own valley: he leaves the palace in the morning, looks at the ranks, goes to the market, prays, hears people in front of his house, and two of his soldiers go with him, one of them with the flag. His children play in the yard.
import { wear } from './folk.js'; import { body, DRESS, garb } from './life.js'; import { TROOPS } from './catalog.js'; import { family, ADULT } from './house.js'; import { at } from './city.js'; import { FOLKS, SENDER, clothe } from './dress.js';
const TAU = Math.PI * 2;
/** The four ways he may dress, in the order of LOOKS in house.js; the last two numbers of the dyes are cloth and coat. */
const ROBES = [{ wear: ['turban', 'beard', 'robe', 'coat'], dyes: [14, 14] }, { wear: ['ghutra', 'beard', 'coat', 'sword'], dyes: [7, 14] }, { wear: ['helmet', 'beard', 'mail', 'tabard', 'coat', 'sword'], dyes: [8, 8] }, { wear: ['turban', 'beard', 'robe'], dyes: [14, 14], book: true }];
/** What he looks like, in the colour of his house. */
export function robes(look, colour) { const q = ROBES[look] ?? ROBES[0], own = DRESS[(colour ?? 0) % 7][2]; return { kind: 'man', size: 1.27, dyes: [q.dyes[0], q.dyes[1], own], tone: body(1, 0.42, 0.34, look === 2 ? 0.8 : look === 1 ? 0.62 : 0.4, 0.55, 0.4), hair: 0, mask: wear(...q.wear), bare: wear(...q.wear.filter(k => k !== 'sword')), old: false }; }
/** The cloth of each tribe, as a number of DYES; and what its own soldiers wear, so that one knows them from afar. */
const TRIBAL = { sanobar: 12, jabal: 11, rih: 2, qasab: 6, lulu: 4, ramla: 10, sakhr: 7, nar: 3 };
const SPECIAL = { engineer: [['cap', 'beard', 'vest', 'apron', 'hammer'], 7], sapper: [['turban', 'beard', 'apron', 'pick'], 7], naphtha: [['turban', 'beard', 'apron', 'lantern'], 3], pine: [['cap', 'beard', 'vest', 'bow'], 12], fen: [['straw', 'beard', 'vest', 'bow'], 6], reef: [['cap', 'beard', 'vest', 'sword', 'shield'], 4], crag: [['turban', 'beard', 'mail', 'coat', 'spear', 'shield'], 11], mare: [['ghutra', 'beard', 'coat', 'bow'], 2], lancer: [['ghutra', 'beard', 'coat', 'spear'], 10] };
const ARMS = ['spear', 'sword', 'shield', 'bow', 'hammer', 'pick', 'lantern'];
/** A soldier in the colours he fights for: his ruler's, or those of the tribe that sent him. */
export function uniform(p, g, own) { const q = SPECIAL[p?.unit], people = p?.from in FOLKS ? p.from : SENDER[p?.unit]; if (people && FOLKS[people]) { const held = q ? { mask: wear(...q[0].filter(k => ARMS.includes(k))), bare: 0 } : null, out = clothe({ ...g, dyes: own, ...held }, p.id, people, true, own); return { ...out, dyes: [own[0], own[1], own[2], out.dyes[3]] }; } const c = TRIBAL[p?.from] ?? (q ? q[1] : null); if (c === null) return { ...g, dyes: own }; const out = { ...g, dyes: q ? [own[2], c, c] : [own[0], own[1], c] }; if (q) { out.mask = wear(...q[0]); out.bare = wear(...q[0].filter(k => !ARMS.includes(k))); } return out; }
/** Who lives in the palace: called whenever the kingdom has changed. */
export function court(life) {
  const S = life.S, p = [...life.city.items.values()].find(i => i.kind === 'palace' && !(i.t.site && (i.t.level === 1 || i.t.whole))); if (!p || !S.house) { life.court = []; return; }
  let a = life.court[0]; if (!a) { a = life.born('~sultan', 'sultan'); a.royal = true; a.why = 'home'; a.p = { id: a.id, home: p.id, trade: 'sultan' }; [a.x, a.z] = at(p, 0, (p.L.door?.[1] ?? p.L.d / 2) + 2); }
  a.p.home = p.id; const look = S.house.look ?? 0, key = look + '.' + S.colour; if (a.key !== key) { a.key = key; a.g = robes(look, S.colour); a.mask = a.g.bare; } life.court = [a];
  for (const k of family(S)) { if (!k.kid || k.age >= ADULT) continue; const id = '~' + k.id; let c = life.heirs.get(id); if (!c) { c = life.born(id, 'child'); let n = 0; while ((c.g.kind === 'woman') !== (k.sex === 'f') && n < 24) c.g = garb(id + n++, 'child'); life.heirs.set(id, c); } c.g.size = 0.62 + 0.56 * Math.min(1, k.age / 18); c.p = { id, home: p.id, trade: 'child', child: true }; life.court.push(c); }
  for (const id of [...life.heirs.keys()]) if (!life.court.some(c => c.id === id)) life.heirs.delete(id);
}
/** The two who go with him: real soldiers on foot who have no post today. */
export function escort(life) { let n = 0; const l = [...life.men.values()].filter(a => TROOPS[a.trade] && a.trade !== 'catapult').sort((a, b) => a.id < b.id ? -1 : 1); for (const a of l) { const on = n < 2 && life.court.length && !a.ride && !a.p.trip && !life.watch.has(a.id) ? n++ : null; if (a.escort !== on) { a.escort = on; a.mask = 0; } } }
/** Where he is at this hour, and what he does there. */
export function day(life, a) {
  const h = life.clock, r = life.roll(a), by = life.by, home = life.city.items.get(a.p.home), hour = Math.floor(h); if (!home) { a.wait = 4; return; } if (a.hr !== hour) { life.seed(a, 'h' + hour); a.hr = hour; }
  if (life.alarm && !life.alarm.trip) { const q = life.alarm; if (life.fight) { a.want = life.fight.t > life.fight.end && life.fight.won ? 'cheer' : 'ready'; a.wait = 1; return; } a.phase = 'alarm'; const v = q.line + 9; return life.go(a, { x: q.x + q.sx * v, z: q.z + q.sz * v, turn: Math.atan2(-q.sx, -q.sz), clip: 'ready', stay: 5, run: true }, 'line'); }
  if (h < 6.3 || h > 21 || life.hurry) { a.phase = 'home'; return life.homeward(a, home, 25, 'home'); }
  a.phase = 'free'; if (life.pray(a)) return;
  const stand = (i, x, z, turn, clips, stay = 9) => { const [X, Z] = at(i, x, z); life.go(a, { to: i, x: X, z: Z, turn: i.turn + turn, step: 'stroll', clip: clips[a.turns++ % clips.length], stay: stay + 7 * r }, 'visit'); return true; }, front = i => i.L.door ?? [0, i.L.d / 2 + 1];
  const camp = life.camps.length && life.camps[hour % life.camps.length], site = life.sites.length && life.sites[Math.floor(r * life.sites.length)], market = by.market?.[Math.floor(r * by.market.length)];
  if (h < 8.4) { const d = front(home); return void stand(home, d[0] + (r - 0.5) * 7, d[1] + 2.5 + 4 * life.roll(a), (r - 0.5) * 1.6, a.g.book || life.S.house.look === 3 ? ['read', 'ponder', 'read'] : ['scan', 'fold', 'talk', 'ponder']); }
  if (h < 10.4 && camp) { const [ox, oz, w, d] = camp.L.drill; return void stand(camp, ox + (r - 0.5) * w * 0.7, oz + d / 2 + 2.6, Math.PI, ['salute', 'fold', 'scan', 'lecture'], 7); }
  if (h < 12 && site) { const e = life.roll(a) * TAU, X = Math.cos(e) * (site.L.w / 2 + 2.2), Z = Math.sin(e) * (site.L.d / 2 + 2.2); return void stand(site, X, Z, Math.atan2(-X, -Z), ['scan', 'lecture', 'fold', 'talk']); }
  if (h > 15 && h < 17.4) { const d = front(home); return void stand(home, d[0], d[1] + 2.2, 0, ['talk', 'fold', 'offer', 'talk', 'ponder'], 12); }
  if (r < 0.55 && life.meet(a)) return;
  if (market) { const w = market.L.w / 2, u = (life.roll(a) - 0.5) * w; return void stand(market, u, market.L.d / 2 - 1.2 + life.roll(a), Math.PI, ['talk', 'offer', 'fold', 'scan']); }
  const d = front(home); stand(home, d[0] + (r - 0.5) * 9, d[1] + 5 + 5 * life.roll(a), r * TAU, ['ponder', 'fold', 'scan']);
}
/** A step behind him, to the left and to the right, looking where he looks. */
export function follow(life, a) { const k = life.court[0]; if (!k || k.hidden || k.phase === 'home' || !k.next || k.next.hide) return false; const o = k.next, turn = o.turn ?? k.yaw, s = a.escort ? 1.35 : -1.35, x = o.x - Math.sin(turn) * 1.9 + Math.cos(turn) * s, z = o.z - Math.cos(turn) * 1.9 - Math.sin(turn) * s; if (a.next && a.do === 'here' && a.after === o) { a.wait = 1.2; return true; } a.after = o; a.phase = 'free'; life.go(a, { x, z, turn, step: 'march', clip: 'guard', stay: 1.5 }, 'watch'); return true; }
/** The one on his left carries the flag instead of his arms: where its foot is just now. */
export function bearer(life, a, flags) { const s = Math.sin(a.yaw), c = Math.cos(a.yaw), k = a.g.size, X = -0.27 * k, Z = 0.19 * k; flags.put(a.x + X * c + Z * s, a.y + (a.mode === 1 ? 0.12 : 0.02), a.z - X * s + Z * c, a.yaw, 3.7, 0.95, flags.home); }
/** Two armies face each other: each has its flag behind the first ranks. */
export function standards(life, F) { if (!F) return; const q = life.alarm, o = life.siege, put = (x, z, who) => F.put(x, Math.max(0, life.land.at(x, z)), z, 0, 5.6, 1.7, who), v = q.line + 7.4; put(q.x + q.sx * v, q.z + q.sz * v, F.home); if (o) { const [x, z] = at(o, 0, 9.6); put(x, z, F.at(o.place ?? 'foe' + o.coat, o.coat ?? 0)[0]); } }
export const UNARMED = ~wear('spear', 'sword', 'bow', 'shield');

// What stands in the water before the fleet rows out. A shore of old has no works at all.
import { clamp, coins, knows, luck, spend, stock, sum } from './rules.js';
import { SKILLS } from './skills.js'; import { tided, tier } from './tide.js';

// most counts places, needs is the level of the harbour, port stands at its entrance and nowhere else, f is the strength of each level.
export const WORKS7 = {
  light: { n: ['Lighthouse', 'منارة'], d: ['Stands at the entrance of your harbour, on the side you choose. Every storey warns you eight hours earlier and helps the rest aim.', 'توقف على مدخل الميناء، يمين أو يسار على كيفك. كل طابق ينبّهك قبل بثمان ساعات، ويخلي الباقي يصيب أحسن.'], c: 120, g: { stone: 60, planks: 12, oil: 6 }, m: 360, most: 1, skill: 'boats', needs: 1, port: 1, f: [6, 13, 24] },
  gate: { n: ['Sea gate', 'بوابة البحر'], d: ['A wall across the entrance with a gate and an iron chain. It opens for your ships and shuts behind them.', 'جدار يسدّ المدخل، وفيه بوابة وسلسلة حديد. تفتح لسفنك وتسكّر وراها.'], c: 160, g: { stone: 40, planks: 30, iron: 30, tools: 6 }, m: 420, most: 1, skill: 'ships', needs: 2, port: 1, f: [24, 48, 92] },
  stakes: { n: ['Hidden stakes', 'خوازيق مخفية'], d: ['Iron tips just under the water. Small boats often pass over them.', 'روسها حديد وتحت الماء بشوي. القوارب الصغيرة غالبًا تعدّي فوقها.'], c: 35, g: { planks: 15, iron: 5 }, m: 90, most: 4, skill: 'iron', needs: 0, f: [9, 16, 27] },
  pots: { n: ['Naphtha pots', 'جرار النفط'], d: ['They float until they burn. After a raid they are empty, and filling them costs half.', 'تطفو على الماء لحد ما تشبّ. بعد الغارة تفضى، وتعبيتها بنص السعر.'], c: 20, g: { oil: 10, cloth: 5 }, m: 45, most: 4, skill: 'marines', needs: 0, f: [13, 23, 38] },
  nets: { n: ['Rudder nets', 'شباك الدفّة'], d: ['Heavy nets catch the rudders of passing ships.', 'شباك ثقيلة تمسك دفّة السفينة اللي تمرّ.'], c: 25, g: { cloth: 10, stone: 5 }, m: 60, most: 4, skill: 'fish', needs: 0, f: [7, 12, 20] },
  decoy: { n: ['False lights', 'فوانيس خدّاعة'], d: ['At night or in fog the lights lead them onto the rocks.', 'في الليل أو الضباب يحسبونها الميناء، وهي توديهم على الصخر.'], c: 45, g: { planks: 10, oil: 5 }, m: 120, most: 3, skill: 'watch', needs: 0, f: [10, 18, 29] },
  buoys: { n: ['Bell buoys', 'عوّامات بأجراس'], d: ['No lighthouse yet? The bells give four hours of warning.', 'ما عندك منارة إلى الآن؟ الأجراس تنبّهك قبل بأربع ساعات.'], c: 30, g: { planks: 10, iron: 5 }, m: 75, most: 1, skill: 'boats', needs: 0 },
};

const kindOf = k => typeof k === 'string' && Object.hasOwn(WORKS7, k) ? WORKS7[k] : null;
const works = S => S.sea.works?.values() ?? [], count = (S, k) => sum(works(S), w => w.kind === k ? 1 : 0);
const ready = w => w.done >= w.need, levels = { light: 3, gate: 3, stakes: 3, pots: 3, nets: 3, decoy: 3, buoys: 1 };
/** How far the harbour itself has been built. An old landing place has no entrance one could guard. */
export function quay(S) { let n = 0; for (const t of S.things.values()) if (t.kind === 'harbour') n = Math.max(n, t.site ? t.whole ? 0 : t.level - 1 : t.level); return n; }
export const mostLevel = kind => levels[kind] ?? 1;
export function lackWork(S, kind, x, z) {
  if (!tided(S)) return ['since', 0];
  const b = kindOf(kind); if (!b) return ['most', 0];
  if (!knows(S, b.skill)) return ['skill', SKILLS[b.skill].st];
  if (b.needs && quay(S) < b.needs) return ['haven', b.needs];
  if (count(S, kind) >= b.most) return ['most', b.most];
  if (b.port) return null;
  if (!Number.isFinite(x) || !Number.isFinite(z) || x * x + z * z > 1200 ** 2) return ['far', 1200];
  for (const w of works(S)) if ((w.x - x) ** 2 + (w.z - z) ** 2 < 40 ** 2) return ['near', 40];
  return null;
}

function cost(b, k) {
  const part = n => Math.max(1, Math.round(n * k));
  return { coins: part(b.c), goods: Object.fromEntries(Object.entries(b.g).map(([g, n]) => [g, part(n)])), minutes: part(b.m) };
}
export function price(S, kind) {
  const b = kindOf(kind); return b ? cost(b, 1.2 ** count(S, kind)) : null;
}
export function upPrice(S, w) {
  const b = kindOf(w?.kind);
  return b && ready(w) && !w.hurt && w.lv < (levels[w.kind] ?? 1) && (!b.needs || quay(S) >= b.needs) ? cost(b, w.lv + 1) : null;
}
export function mendPrice(S, w) {
  const b = kindOf(w?.kind); return b && ready(w) && w.hurt > 0 ? cost(b, w.lv * w.hurt / 2) : null;
}

// Keep the receipt even after the pots have burnt or the same net needs mending again.
const fresh = (S, id) => typeof id === 'string' && id.length > 0 && !S.sea.workDeeds?.has(id) && !S.sea.works?.has(id);
function pay(S, p, W) {
  // The price is worked out here, never taken from the order: a second device may have built something in between.
  if (!p || (W ? coins(S, W) : S.purse) < p.coins) return false;
  for (const [g, n] of Object.entries(p.goods)) if (stock(S, g) < n) return false;
  spend(S, { c: p.coins, g: p.goods }); return p.minutes;
}
function change(S, e, W, up) {
  const w = S.sea.works?.get(e?.id); if (!w || !fresh(S, e.eid)) return;
  const m = pay(S, up ? upPrice(S, w) : mendPrice(S, w), W); if (!m) return;
  (S.sea.workDeeds ??= new Set()).add(e.eid);
  w.old = w.lv; if (up) w.lv++;
  w.hurt = 0; w.need = m; w.done = 0; w.h = S.h;
}
export const SEAWORKS = {
  seawork(S, e, W) {
    if (!fresh(S, e?.id) || lackWork(S, e.kind, e.x, e.z)) return;
    const m = pay(S, price(S, e.kind), W); if (!m) return;
    const { id, kind } = e, turn = Number.isFinite(e.turn) ? e.turn : 0, where = WORKS7[kind].port ? { side: e.side === -1 ? -1 : 1 } : { x: e.x, z: e.z, turn };
    (S.sea.workDeeds ??= new Set()).add(id);
    (S.sea.works ??= new Map()).set(id, { id, kind, ...where, lv: 1, need: m, done: 0, hurt: 0, h: S.h });
  },
  seaup(S, e, W) { change(S, e, W, true); },
  seamend(S, e, W) { change(S, e, W, false); },
  seadrop(S, e) {
    if (!fresh(S, e?.eid) || !S.sea.works?.delete(e.id)) return;
    (S.sea.workDeeds ??= new Set()).add(e.eid);
  },
  /** Who may pass the gate: his own as they come and go, everybody, or nobody at all. */
  seagate(S, e) { if (tided(S) && GATES.includes(e.mode)) S.sea.gate = e.mode; },
};
export const GATES = ['auto', 'open', 'shut'], gateMode = S => S.sea.gate ?? 'auto';
/** The gate as it stands now, or null: not built yet, broken through, or without a harbour. */
export function gate(S) { for (const w of works(S)) if (w.kind === 'gate' && ready(w) && w.hurt < 1 && quay(S) >= WORKS7.gate.needs) return w; return null; }

const oldest = (a, b) => a.h - b.h || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
// Two crews. Whoever finishes first takes the next job with the minutes he has left.
export function build(S, m) {
  if (!S.sea.works?.size || !Number.isFinite(m) || m <= 0) return;
  const left = [m, m];
  for (const w of [...works(S)].filter(w => !ready(w)).sort(oldest)) {
    const i = left[0] >= left[1] ? 0 : 1; if (!left[i]) break;
    const step = Math.min(left[i], w.need - w.done); left[i] -= step; w.done += step;
    if (w.done >= w.need - 1e-9) w.done = w.need;
  }
}

function light(S) { for (const w of works(S)) if (w.kind === 'light' && ready(w)) return w.lv; return 0; }
export function warning(S) {
  const lv = light(S); if (lv) return 8 * lv;
  for (const w of works(S)) if (w.kind === 'buoys' && ready(w)) return 4;
  return 0;
}
export const shine = (S, minutes) => minutes - Math.floor(minutes * (2 * light(S)) / 100);
export function calmer(S) {
  const traps = sum(works(S), w => ready(w) && w.hurt < 1 && w.kind !== 'light' && w.kind !== 'buoys' ? 1 : 0);
  return clamp(1 - warning(S) / 120 - 0.02 * traps, 0.8, 1);
}

export const REASONS7 = {
  shot: ['The lighthouse shot at them', 'المنارة رمتهم'], held: ['The gate held', 'البوابة صمدت'], broke: ['They broke the gate', 'كسروا البوابة'], caught: ['Caught on the stakes', 'علقوا بالخوازيق'], burnt: ['The naphtha caught fire', 'شبّت جرار النفط'],
  tangled: ['Rudders in the nets', 'الشباك مسكت الدفّات'], rocks: ['Lured onto the rocks', 'الفوانيس ودّتهم على الصخر'],
};
const WHAT = { light: 'shot', gate: 'held', stakes: 'caught', pots: 'burnt', nets: 'tangled', decoy: 'rocks' };

/** How strong one work is as it stands: its kind, its level, and how much of it is still whole. */
export const force = w => (WORKS7[w.kind]?.f?.[w.lv - 1] ?? 0) * (1 - w.hurt);
/** All of them together, as they wait for the next fleet. */
export const forces = S => { const k = 1 + 0.06 * light(S); return Math.round(sum(works(S), w => !ready(w) || (WORKS7[w.kind].port && quay(S) < WORKS7[w.kind].needs) || (w.kind === 'gate' && gateMode(S) === 'open') ? 0 : force(w) * (w.kind === 'light' ? 1 : k))); };
/** What is left of a fleet depends on both: much weaker works only scratch it, much stronger ones stop half of it. Never more than 55 of 100. */
export const share = (own, foe) => { const x = own / Math.max(1, foe); return 0.55 * x * x / (1 + x * x); };

export function gauntlet(S, q, { way, night, fog } = {}) {
  const was = Number.isFinite(q.power) ? Math.max(0, q.power) : 0, foe = was * (1 + 0.08 * tier(S, q.state)), aim = 1 + 0.06 * light(S), l = [];
  for (const w of [...works(S)].sort(oldest)) {
    if (!ready(w) || w.hurt >= 1) continue;
    const { id, kind } = w, b = WORKS7[kind]; let k = kind === 'light' ? 1 : aim; // whoever is seen in time is hit harder
    if (!b.f || (b.port && quay(S) < b.needs)) continue;
    if (kind === 'gate') { if (gateMode(S) === 'open') continue; k *= gateMode(S) === 'shut' ? 1.25 : way === 'landing' || way === 'broadside' ? 1 : 0.8; }
    if (kind === 'stakes' && way === 'night') k *= 0.5;
    if (kind === 'decoy' && !night && !fog) continue;
    l.push({ id, kind, what: WHAT[kind], d: force(w) * k, luck: 0.75 + 0.5 * luck(q.id, id, kind) });
  }
  const own = sum(l, w => w.d), all = sum(l, w => w.d * w.luck), lost = Math.min(Math.floor(was * 0.55), Math.round(was * share(own, foe) * (0.88 + 0.24 * luck(q.id, 'water'))));
  // everybody takes his part of it, and what is left over goes to the strongest
  let rest = lost; for (const w of l) { w.took = all ? Math.floor(lost * w.d * w.luck / all) : 0; rest -= w.took; }
  for (const w of [...l].sort((a, b) => b.d - a.d || (a.id < b.id ? -1 : 1))) { if (rest <= 0) break; w.took++; rest--; }
  const steps = l.filter(w => w.took > 0 || w.kind === 'gate').map(({ id, kind, took, what }) => { const hurt = kind === 'gate' ? Math.round(clamp(8 * foe / Math.max(1, own), 3, 60)) : 0, broke = hurt && S.sea.works.get(id).hurt * 100 + hurt > 99.5; return { id, kind, took, what: broke ? 'broke' : what, ...hurt ? { hurt } : {} }; });
  return { power: was - lost, was, own: Math.round(own), foe: Math.round(foe), steps, warn: warning(S) };
}

// How each work bites: the part of its harm that sinks, that only damages, and that falls on the men aboard.
const BITE = { light: [0, 0.4, 1.4], gate: [1, 1.2, 0.7], stakes: [1.3, 1, 0.6], pots: [1.2, 1, 1.5], nets: [0, 1.6, 0.4], decoy: [1.6, 0.6, 0.9] };
/** The same harm in ships and men. `came` ships set out and `left` ships row on: what is missing was sunk here, never all of them. */
export function toll(q, G, came, left) {
  const l = G.steps.map(s => ({ ...s, sunk: 0, holed: 0, men: Math.round(s.took * BITE[s.kind][2] / 4 * (0.8 + 0.4 * luck(q.id, s.id, 'men'))) })), n0 = Math.max(came, left), each = G.was / Math.max(1, n0);
  for (let i = n0 - left; i > 0; i--) { let best = null, top = 0; for (const s of l) { const v = s.took * BITE[s.kind][0] / (s.sunk + 1); if (v > top) { top = v; best = s; } } if (!best) { for (const s of l) if (s.took / (s.sunk + 1) > top) { top = s.took / (s.sunk + 1); best = s; } } if (best) best.sunk++; }
  for (const s of l) s.holed = clamp(Math.round(s.took / each * BITE[s.kind][1]), 0, 3);
  let room = left; for (const s of l) { s.holed = Math.min(s.holed, room); room -= s.holed; }
  return { steps: l, own: G.own, foe: G.foe, came: n0, sunk: n0 - left, holed: sum(l, s => s.holed), men: sum(l, s => s.men), left };
}

const wear = { stakes: 25, nets: 40, pots: 100 };
export function spring(S, r) {
  for (const { id, kind, took, hurt } of r.steps) {
    const w = S.sea.works?.get(id), n = hurt ?? wear[kind]; if (!w || w.kind !== kind || !ready(w) || !n || !(took > 0 || hurt)) continue;
    w.hurt = clamp((Math.round(w.hurt * 100) + n) / 100);
  }
}

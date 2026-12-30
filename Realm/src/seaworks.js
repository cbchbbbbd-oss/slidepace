// What stands in the water before the fleet rows out. A shore of old has no works at all.
import { clamp, coins, knows, luck, spend, stock, sum } from './rules.js';
import { SKILLS } from './skills.js'; import { haven, tided } from './tide.js';

// most counts places, needs is the level of the harbour.
export const WORKS7 = {
  light: { n: ['Lighthouse', 'منارة'], d: ['Each storey gives eight hours of warning and guides the ships home.', 'كل طابق ينبّهك قبل بثمان ساعات زيادة، ويدلّ سفنك على البيت.'], c: 120, g: { stone: 60, planks: 12, oil: 6 }, m: 360, most: 1, skill: 'boats', needs: 0 },
  chain: { n: ['Harbour chain', 'سلسلة الميناء'], d: ['An iron chain across the harbour mouth. Thicker at the second level.', 'سلسلة حديد تسدّ مدخل الميناء. في المستوى الثاني تصير أسمك.'], c: 160, g: { iron: 30, tools: 6 }, m: 300, most: 1, skill: 'ships', needs: 2 },
  stakes: { n: ['Hidden stakes', 'خوازيق مخفية'], d: ['Iron tips just under the water. Small boats often pass over them.', 'روسها حديد وتحت الماء بشوي. القوارب الصغيرة غالبًا تعدّي فوقها.'], c: 35, g: { planks: 15, iron: 5 }, m: 90, most: 4, skill: 'iron', needs: 0 },
  pots: { n: ['Naphtha pots', 'جرار النفط'], d: ['They float until they burn. One raid apiece.', 'تطفو على الماء لحد ما تشبّ. كل جرّة لغارة وحدة.'], c: 20, g: { oil: 10, cloth: 5 }, m: 45, most: 4, skill: 'marines', needs: 0 },
  nets: { n: ['Rudder nets', 'شباك الدفّة'], d: ['Heavy nets catch the rudders of passing ships.', 'شباك ثقيلة تمسك دفّة السفينة اللي تمرّ.'], c: 25, g: { cloth: 10, stone: 5 }, m: 60, most: 4, skill: 'fish', needs: 0 },
  decoy: { n: ['False lights', 'فوانيس خدّاعة'], d: ['At night or in fog the lights lead them onto the rocks.', 'في الليل أو الضباب يحسبونها الميناء، وهي توديهم على الصخر.'], c: 45, g: { planks: 10, oil: 5 }, m: 120, most: 3, skill: 'watch', needs: 0 },
  buoys: { n: ['Bell buoys', 'عوّامات بأجراس'], d: ['No lighthouse yet? The bells give four hours of warning.', 'ما عندك منارة إلى الآن؟ الأجراس تنبّهك قبل بأربع ساعات.'], c: 30, g: { planks: 10, iron: 5 }, m: 75, most: 1, skill: 'boats', needs: 0 },
};

const kindOf = k => typeof k === 'string' && Object.hasOwn(WORKS7, k) ? WORKS7[k] : null;
const works = S => S.sea.works?.values() ?? [], count = (S, k) => sum(works(S), w => w.kind === k ? 1 : 0);
const ready = w => w.done >= w.need, levels = { light: 3, chain: 3, stakes: 3, pots: 3, nets: 3, decoy: 3, buoys: 1 }, STRONG = [0, 1, 1.4, 1.8];
export const mostLevel = kind => levels[kind] ?? 1;
export function lackWork(S, kind, x, z) {
  if (!tided(S)) return ['since', 0];
  const b = kindOf(kind); if (!b) return ['most', 0];
  if (!knows(S, b.skill)) return ['skill', SKILLS[b.skill].st];
  if (b.needs && haven(S) < b.needs) return ['haven', b.needs];
  if (count(S, kind) >= b.most) return ['most', b.most];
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
  return b && ready(w) && !w.hurt && w.lv < (levels[w.kind] ?? 1) && (!b.needs || haven(S) >= b.needs) ? cost(b, w.lv + 1) : null;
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
  if (up) w.lv++;
  w.hurt = 0; w.need = m; w.done = 0; w.h = S.h;
}
export const SEAWORKS = {
  seawork(S, e, W) {
    if (!fresh(S, e?.id) || lackWork(S, e.kind, e.x, e.z)) return;
    const m = pay(S, price(S, e.kind), W); if (!m) return;
    const { id, kind, x, z } = e, turn = Number.isFinite(e.turn) ? e.turn : 0;
    (S.sea.workDeeds ??= new Set()).add(id);
    (S.sea.works ??= new Map()).set(id, { id, kind, x, z, turn, lv: 1, need: m, done: 0, hurt: 0, h: S.h });
  },
  seaup(S, e, W) { change(S, e, W, true); },
  seamend(S, e, W) { change(S, e, W, false); },
  seadrop(S, e) {
    if (!fresh(S, e?.eid) || !S.sea.works?.delete(e.id)) return;
    (S.sea.workDeeds ??= new Set()).add(e.eid);
  },
};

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
  shot: ['Tower shot', 'رمتهم المنارة'], held: ['Chain held', 'السلسلة صدّتهم'], caught: ['Keels caught', 'علقت سفنهم'], burnt: ['Pots flared', 'شبّت الجرار'],
  tangled: ['Rudders tangled', 'نشبت الدفّات'], rocks: ['Wrong harbour', 'غلطوا في الميناء'],
};

// All shares are of the fleet that set out, even for the last net.
export function gauntlet(S, q, { way, night, fog } = {}) {
  const was = Number.isFinite(q.power) ? Math.max(0, q.power) : 0, steps = [], by = {}, limit = Math.floor(was * 0.55);
  const aim = 1 + 0.06 * light(S); let lost = 0; // whoever is seen in time is hit harder
  for (const w of [...works(S)].sort(oldest)) {
    if (lost >= limit) break;
    if (!ready(w) || w.hurt >= 1) continue;
    const { id, kind } = w; let share, what;
    switch (kind) {
      case 'light': share = 0.02 * w.lv; what = 'shot'; break;
      case 'chain':
        if ((way !== 'landing' && way !== 'broadside') || haven(S) < WORKS7.chain.needs) continue;
        share = 0.14 * STRONG[w.lv]; what = 'held'; break;
      case 'stakes': share = (way === 'night' ? 0.04 : 0.09) * STRONG[w.lv]; what = 'caught'; break;
      case 'pots': share = 0.13 * STRONG[w.lv]; what = 'burnt'; break;
      case 'nets': share = 0.07 * STRONG[w.lv]; what = 'tangled'; break;
      case 'decoy': if (!night && !fog) continue; share = 0.1 * STRONG[w.lv]; what = 'rocks'; break;
      default: continue;
    }
    const hit = was * share * (kind === 'light' ? 1 : aim) * (1 - w.hurt) * (0.75 + 0.5 * luck(q.id, id, kind));
    const took = Math.min(Math.round(hit), limit - lost, Math.floor(was / 4) - (by[kind] ?? 0));
    if (took <= 0) continue;
    lost += took; by[kind] = (by[kind] ?? 0) + took; steps.push({ id, kind, took, what });
  }
  return { power: was - lost, was, steps, warn: warning(S) };
}

// How each work bites: the part of its harm that sinks, that only damages, and that falls on the men aboard.
const BITE = { light: [0, 0.4, 1.4], chain: [1, 1.2, 0.7], stakes: [1.3, 1, 0.6], pots: [1.2, 1, 1.5], nets: [0, 1.6, 0.4], decoy: [1.6, 0.6, 0.9] };
/** The same harm in ships and men. `came` ships set out and `left` ships row on: what is missing was sunk here, never all of them. */
export function toll(q, G, came, left) {
  const l = G.steps.map(s => ({ ...s, sunk: 0, holed: 0, men: Math.max(1, Math.round(s.took * BITE[s.kind][2] / 4 * (0.8 + 0.4 * luck(q.id, s.id, 'men')))) })), n0 = Math.max(came, left), each = G.was / Math.max(1, n0);
  for (let i = n0 - left; i > 0; i--) { let best = null, top = 0; for (const s of l) { const v = s.took * BITE[s.kind][0] / (s.sunk + 1); if (v > top) { top = v; best = s; } } if (!best) { for (const s of l) if (s.took / (s.sunk + 1) > top) { top = s.took / (s.sunk + 1); best = s; } } if (best) best.sunk++; }
  for (const s of l) s.holed = s.kind === 'light' && s.took < each * 0.5 ? 0 : clamp(Math.round(s.took / each * BITE[s.kind][1]), s.sunk ? 0 : 1, 3);
  return { steps: l, came: n0, sunk: n0 - left, holed: Math.min(left, sum(l, s => s.holed)), men: sum(l, s => s.men), left };
}

const wear = { stakes: 25, nets: 40, chain: 5 };
export function spring(S, r) {
  for (const { id, kind, took } of r.steps) {
    const w = S.sea.works?.get(id); if (!w || w.kind !== kind || !ready(w) || !(took > 0)) continue;
    if (kind === 'pots') S.sea.works.delete(id);
    else if (wear[kind]) w.hurt = clamp((Math.round(w.hurt * 100) + wear[kind]) / 100);
  }
}

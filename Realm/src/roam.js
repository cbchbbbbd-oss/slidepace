// How ships live at home. Nobody orders any of this: fishing boats go out in the morning, let their nets down, drift, and come back to empty the baskets; the scout runs wide rounds before the coast; one galley rows round the harbour. A ship that comes back from far away sails in, and one that leaves the slip is rowed to her berth.
import { luck } from './rules.js';
const TAU = Math.PI * 2, hyp = Math.hypot, clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), near = a => a - Math.round(a / TAU) * TAU;
/** Metres a second, and how quickly she gathers way. */
const PACE = { fish: [4.6, 0.55], scout: [9.5, 1.3], war: [5.6, 0.6], trade: [7, 0.6], carry: [6, 0.5] };

/** A way of corners becomes a way of bends, with the metres written beside it. */
export function course(l) { let w = l.filter((p, i) => !i || hyp(p[0] - l[i - 1][0], p[1] - l[i - 1][1]) > 0.5); for (let k = 0; k < 2; k++) w = w.flatMap((p, i) => i && i < w.length - 1 ? [[(w[i - 1][0] + 3 * p[0]) / 4, (w[i - 1][1] + 3 * p[1]) / 4], [(w[i + 1][0] + 3 * p[0]) / 4, (w[i + 1][1] + 3 * p[1]) / 4]] : [p]); const d = [0]; for (let i = 1; i < w.length; i++) d.push(d[i - 1] + hyp(w[i][0] - w[i - 1][0], w[i][1] - w[i - 1][1])); return { way: w, d, s: 0, k: 1, L: d.at(-1) }; }
const on = (g, s) => { let k = s < g.d[g.k - 1] ? 1 : g.k; while (k < g.d.length - 1 && g.d[k] < s) k++; const u = clamp((s - g.d[k - 1]) / Math.max(0.01, g.d[k] - g.d[k - 1])); return [k, g.way[k - 1][0] + (g.way[k][0] - g.way[k - 1][0]) * u, g.way[k - 1][1] + (g.way[k][1] - g.way[k - 1][1]) * u]; };
/** The middle of the river, and a little to the right of it where there is room: so two boats can pass each other, and no oar touches the sand. */
const lane = (F, l, o, w = 3.4) => l.map((p, i) => { if (!i || i === l.length - 1 || F.inside(...p)) return p; const a = l[i - 1], b = l[i + 1], L = hyp(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / L, nz = (b[0] - a[0]) / L, free = s => { let d = 0; while (d < 21 && F.land.at(p[0] + nx * s * d, p[1] + nz * s * d) < -1) d += 1.5; return d; }, R = free(1), S = free(-1), mid = clamp((R - S) / 2, -10, 10), k = mid + clamp((R + S) / 2 - o.beam, 0, w), x = p[0] + nx * k, z = p[1] + nz * k; return F.land.at(x, z) < -0.9 ? [x, z] : p; });

/** One step along her course. She slows down before the end, leans into a bend and out of the wind, and gives way to whoever lies in front of her. Gives true when she is there. */
export function sail(F, o, g, dt, most, pull) {
  const left = g.L - g.s, want = F.pass(o) ? Math.min(most, 0.7 + left * 0.16) : 0; o.v = (o.v ?? 0) + clamp(want - (o.v ?? 0), -dt * 1.6, dt * (pull + (o.v ?? 0) * 0.08)); g.s += o.v * dt; const [k, X, Z] = on(g, g.s), [, ax, az] = on(g, Math.min(g.L, g.s + 6 + o.v * 1.1)); g.k = k;
  let px = 0, pz = 0; for (const q of F.ships) { if (q === o || q.gone) continue; const R = q.r + o.r * 0.55 + 2, dx = o.x - q.x, dz = o.z - q.z, d = hyp(dx, dz); if (d < R && d > 0.1) { px += dx / d * (R - d); pz += dz / d * (R - d); } } const e = 1 - Math.exp(-dt * 0.9); o.px = (o.px ?? 0) + (clamp(px, -9, 9) - (o.px ?? 0)) * e; o.pz = (o.pz ?? 0) + (clamp(pz, -9, 9) - (o.pz ?? 0)) * e; if (F.inside(X, Z)) o.px = o.pz = px = pz = 0; if (F.land.at(X + o.px, Z + o.pz) > -0.7) { o.px *= 0.9; o.pz *= 0.9; }
  const x = X + o.px, z = Z + o.pz, far = hyp(ax - X, az - Z); o.x = x; o.z = z; if (far > 0.4) { const was = o.turn; o.turn += near(Math.atan2(ax - X + (px ? o.px * 0.4 : 0), az - Z + (pz ? o.pz * 0.4 : 0)) - o.turn) * (1 - Math.exp(-dt * (0.45 + o.v * 0.11))); bend(o, (o.turn - was) / Math.max(dt, 1e-3), dt); } return g.s >= g.L - 0.3;
}
/** How sharply she turns, softened: the hull leans by it and the wake is bent by it. */
export function bend(o, w, dt) { o.w = (o.w ?? 0) + (w - (o.w ?? 0)) * (1 - Math.exp(-dt * 1.2)); }

// MARK: where to
/** No other ship lies between her berth and that point. */
const open = (F, o, [c, d]) => { const [a, b] = o.berth, L = hyp(c - a, d - b) || 1; return !F.ships.some(q => { if (q === o || !q.berth) return false; const [x, z] = q.berth, u = clamp(((x - a) * (c - a) + (z - b) * (d - b)) / (L * L)); return hyp(a + (c - a) * u - x, b + (d - b) * u - z) < 6; }); };
/** From her berth to the open sea: one way down the river that all of them share. */
function down(F, o, y) { const [a, b] = o.berth, r = F.route(...y); if (o.inner !== undefined) { if (!r) return null; return { way: [...F.way(o), ...r.way.slice(1, r.way.length - 22)], sea: r.sea, a: r.a }; } const own = r && F.clear(a, b, ...r.way[Math.min(4, r.way.length - 1)]) ? r : F.route(a, b); if (!own) return null; let n = own.way.length - 22, k = 0; for (let i = 1; i < n; i++) if (hyp(own.way[i][0] - a, own.way[i][1] - b) < hyp(own.way[k][0] - a, own.way[k][1] - b) && F.clear(a, b, ...own.way[i]) && open(F, o, own.way[i])) k = i; return { way: [[a, b], ...own.way.slice(k + 1, n)], sea: own.sea, a: own.a }; }
/** The same way back. Who lies inside stops where there is room to turn, and is backed to her berth. */
const home = (o, way) => way.slice(o.inner === undefined ? 0 : 1).reverse();
/** Places before the coast where a net can hang: deep, wide and not where a ship lies. */
function grounds(F, sea, a, key) { const l = []; for (let k = 0; k < 26 && l.length < 3; k++) { const e = a + (luck(key, k, 'a') - 0.5) * 2.5, d = 40 + 130 * luck(key, k, 'd'), x = sea[0] + Math.sin(e) * d, z = sea[1] + Math.cos(e) * d; if (F.deep(x, z, 11, F.ships.filter(q => !q.tour)) && F.clear(...sea, x, z) && !l.some(q => hyp(q[0] - x, q[1] - z) < 34)) l.push([x, z]); } return l; }
function loop(F, sea, a, R, off) { for (const r of [R, R * 0.75, R * 0.55]) { const x = sea[0] + Math.sin(a) * off * r / R, z = sea[1] + Math.cos(a) * off * r / R, l = []; for (let k = 0; k <= 12; k++) { const e = a + Math.PI + k / 12 * TAU, q = 1 + 0.16 * Math.sin(k * 2.1); l.push([x + Math.sin(e) * r * q, z + Math.cos(e) * r * q * 0.8]); } if (l.every(p => F.land.at(...p) < -1.4)) return l; } return null; }

// MARK: a day on the water
const LIE = { fish: [35, 60], scout: [30, 50], war: [90, 90] };
/** Is it a time to be out there? One boat stays out at night: the fish come up to her lamp. */
function out(F, o, hour) { if (F.kept || F.w.sky === 'storm' || (F.gate?.mode === 'shut' && o.inner !== undefined && o.tour?.st === 'lie')) return false; const day = hour > 5.6 && hour < 18.3; return o.cls === 'fish' ? day || (o.lamp && (hour > 19.5 || hour < 3.5)) : day; }
export function live(F, dt, hour) {
  const y = F.mouth; if (!y) return;
  for (const o of F.ships) {
    if (o.go || o.gone || o.foe || !o.berth) continue; const g = o.tour, P = PACE[o.cls] ?? PACE.trade;
    if (o.come) { if (sail(F, o, o.come, dt, o.come.most ?? P[0] * 1.3, P[1])) { o.come = null; o.slow = 1; } continue; }
    if (!o.roams) { rest(o, dt); continue; }
    if (!g) { o.tour = { st: 'lie', t: LIE[o.cls][0] * luck(o.id, 'first') }; continue; }
    if (g.st === 'lie') { rest(o, dt); g.t -= dt; if (g.t > 0 || !out(F, o, hour)) continue; const d = down(F, o, y); if (!d) { g.t = 60; continue; } g.n = (g.n ?? 0) + 1; g.spots = null; if (o.cls === 'fish') { const l = grounds(F, d.sea, d.a, o.id + g.n); if (!l.length) { g.t = 60; continue; } g.spots = l; g.home = [d.way, d.sea]; g.go = course(lane(F, [...d.way, l[0]], o)); } else { const l = loop(F, d.sea, d.a, o.cls === 'scout' ? 120 : 62, o.cls === 'scout' ? 110 : 40), rim = l ?? [d.sea]; g.go = course([...lane(F, d.way, o), ...rim, ...lane(F, home(o, d.way), o)]); g.round = true; } g.st = 'out'; continue; }
    if (g.st === 'out' || g.st === 'in' || g.st === 'on') { if (sail(F, o, g.go, dt, P[0], P[1])) { if (g.st === 'in' || g.round) { g.st = 'lie'; g.round = false; g.t = LIE[o.cls][0] + LIE[o.cls][1] * Math.random(); } else { g.st = 'work'; g.t = 55 + 45 * Math.random(); g.at = g.st === 'out' ? 0 : (g.at ?? -1) + 1; } } continue; }
    // the net is out: she drifts, and slowly turns round it
    o.v = Math.max(0.25, (o.v ?? 0) - dt * 0.8); const w = 0.05 + 0.02 * Math.sin(F.t * 0.21 + o.seed); o.turn += w * dt; bend(o, w * 0.3, dt); const X = o.x + Math.sin(o.turn) * o.v * dt, Z = o.z + Math.cos(o.turn) * o.v * dt; if (F.land.at(X, Z) < -1.5) { o.x = X; o.z = Z; } g.t -= dt; if (g.t > 0 && out(F, o, hour)) continue; const next = g.spots[(g.at ?? 0) + 1]; if (next && out(F, o, hour)) { g.go = course([[o.x, o.z], [o.x + Math.sin(o.turn) * 9, o.z + Math.cos(o.turn) * 9], next]); g.st = 'on'; } else { const [way] = g.home; g.go = course([[o.x, o.z], [o.x + Math.sin(o.turn) * 9, o.z + Math.cos(o.turn) * 9], ...lane(F, home(o, way), o)]); g.st = 'in'; g.at = -1; }
  }
}
/** At anchor: whatever way is left on her runs out, and she swings back into the wind. */
function rest(o, dt) { o.v = Math.max(0, (o.v ?? 0) - dt * 0.9); bend(o, 0, dt); const k = (1 - Math.exp(-dt * 0.35)) * (o.inner === undefined ? 1 : clamp(1.15 - Math.abs(near(o.lies - o.turn)) * 1.6) * 0.8); o.x += (o.berth[0] - o.x) * k; o.z += (o.berth[1] - o.z) * k; o.turn += near(o.lies - o.turn) * (1 - Math.exp(-dt * 0.22)); }
/** Whoever opens the kingdom at noon finds the boats where they are at noon. */
export function midday(F, o, hour) { if (!o.roams || o.cls !== 'fish' || !out(F, o, hour) || luck(o.id, 'where') > 0.72 || !F.mouth) return; const d = down(F, o, F.mouth); if (!d) return; const l = grounds(F, d.sea, d.a, o.id + 0); if (!l.length) return; Object.assign(o, { x: l[0][0], z: l[0][1], turn: luck(o.id, 'to') * TAU }); o.tour = { st: 'work', t: 15 + 60 * luck(o.id, 'left'), spots: l, at: 0, home: [d.way, d.sea], n: 0 }; }
/** In from the open sea to her berth. */
export function inbound(F, o) { const d = F.mouth && down(F, o, F.mouth); if (!d) return; const far = []; for (let k = 9; k > 0; k--) far.push([d.sea[0] + Math.sin(d.a) * 26 * k, d.sea[1] + Math.cos(d.a) * 26 * k]); const g = course([...far, ...lane(F, home(o, d.way), o)]); o.come = g; [o.x, o.z] = g.way[0]; const [, ax, az] = on(g, 8); o.turn = Math.atan2(ax - o.x, az - o.z); o.v = 6; }
/** Down the slip, and over to her berth. */
export function launched(F, o, slip, turn) { let foot = null; for (let d = -8; d < 40 && !foot; d += 2) { const x = slip[0] + Math.sin(turn) * d, z = slip[1] + Math.cos(turn) * d; if (F.land.at(x, z) < -1 && F.clear(x, z, ...o.berth)) foot = [x, z]; } if (!foot) return; const g = course(F.land.at(...slip) < 0.4 ? [slip, foot, o.berth] : [foot, o.berth]); g.most = 2.6; o.come = g; [o.x, o.z] = g.way[0]; o.turn = turn; o.v = 0.4; }

// Real mountains: a height field cut by running water, lit from one side, and painted.
import { dice, noise1, breathe } from './paint.js';

const H2 = 4096, rx = new Float32Array(H2), ry = new Float32Array(H2);
{ const d = dice('rock'); for (let i = 0; i < H2; i++) { rx[i] = d(); ry[i] = d(); } }
const at = (x, y) => ((Math.imul(x, 73856093) ^ Math.imul(y, 19349663)) >>> 0) % H2;

/** Smooth noise with its slope: [value, d/dx, d/dy] into `o`. */
function noised(x, y, o) {
  const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g), du = 6 * f * (1 - f), dv = 6 * g * (1 - g);
  const a = rx[at(i, j)], b = rx[at(i + 1, j)], c = rx[at(i, j + 1)], d = rx[at(i + 1, j + 1)], k = a - b - c + d;
  o[0] = a + (b - a) * u + (c - a) * v + k * u * v; o[1] = du * (b - a + k * v); o[2] = dv * (c - a + k * u);
}
const O = new Float32Array(3), E = new Float32Array(3);
// the same few functions are asked a hundred million times: they are looked up
const FALL = Float32Array.from({ length: 1026 }, (_, i) => Math.exp(-i / 1024 * 2.2 * 2.6)), WAVE = Float32Array.from({ length: 5121 }, (_, i) => Math.sin(i / 4096 * 2 * Math.PI));
/** Gullies that run along `dx, dy`. */
function gully(x, y, dx, dy, o) {
  const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j; let c = 0, s = 0, w = 0;
  for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) {
    const k = at(i + a, j + b), px = f - a - 0.25 - rx[k] * 0.5, py = g - b - 0.25 - ry[k] * 0.5, q = px * px + py * py;
    if (q > 2.2) continue;
    const e = FALL[(q * 465.4545) | 0], m = ((px * dx + py * dy) * 4096 | 0) & 4095; w += e; c += e * WAVE[m + 1024]; s += e * WAVE[m];
  }
  if (w === 0) w = 1;
  o[0] = c / w; o[1] = -s / w * dx; o[2] = -s / w * dy;
}

/** The height of one mountain on a grid. Heights are parts of its full height. */
async function rock(seed, n, m, rest, rough = 1) {
  // u: -1.25…1.25 across, v: 0 (the ridge) … 1.25 (towards us), and a little behind
  const h = new Float32Array(n * m), d = dice(seed), ox = d() * 900, oy = d() * 900, lean = (d() - 0.5) * 0.25;
  for (let j = 0; j < m; j++) { await rest(); for (let i = 0; i < n; i++) {
    const u = (i / (n - 1) * 2 - 1) * 1.25, v = -0.18 + j / (m - 1) * 1.43;
    // the big shape: a peak with arms, bent by slow noise
    noised(u * 1.5 + ox, v * 1.5 + oy, O); const wx = (O[0] - 0.5) * 0.62;
    noised(u * 1.5 + ox + 40, v * 1.5 + oy + 7, O); const wy = (O[0] - 0.5) * 0.62;
    const r0 = Math.hypot(u, v), k = Math.min(1, r0 * 2.4), x = u + wx * k + lean * v, y = v + wy * k, r = Math.hypot(x, y) + 1e-4;
    const a = Math.atan2(y, x), arms = Math.cos(a * 3 + ox) * 0.17 + Math.cos(a * 5 + oy) * 0.12 + Math.cos(a * 9 + ox * 3) * 0.05, q = Math.max(0, 1 - r * (1 - arms * Math.min(1, r * 3)) / 1.12);
    let z = Math.pow(q, 1.32), g = 1.32 * Math.pow(q + 1e-4, 0.32) / 1.12;
    // which way it falls
    let sx = -x / r * g, sy = -y / r * g;
    // water
    let gz = 0, gx = 0, gy = 0, amp = 0.5, fr = 1; const mask = Math.min(1, r * 5) * Math.min(1, q * 5);
    for (let o = 0; o < 4; o++) {
      const dx = (sy + gy * 0.55) * 0.95, dy = -(sx + gx * 0.55) * 0.95;
      gully((u + ox) * 2.3 * fr, (v + oy) * 2.3 * fr, dx, dy, E);
      gz += E[0] * amp; gx += E[1] * amp * fr; gy += E[2] * amp * fr; amp *= 0.46; fr *= 2.03;
    }
    z += gz * 0.17 * mask * rough * (0.35 + 0.65 * q);
    // it runs out before the edge of its field
    const rim = Math.max(0, Math.min(1, (1.23 - Math.abs(u)) * 4.5)) * Math.max(0, Math.min(1, (1.25 - v) * 6));
    h[j * n + i] = Math.max(0, z) * rim * rim * (3 - 2 * rim);
  } }
  return h;
}

/**
 * Paints one mountain. `x`: where its summit stands, `base`: the ground, `h`: how high, `bands`: [{to, c}] from the foot up (parts of the height).
 * Gives back a canvas with its place.
 */
export async function peak(seed, { h, wide, scale = 1.5, bands, light, dark, haze, hazeTo = 0.4, snow = 0, side = 1, rest = breathe }) {
  const W = Math.round(wide * 2.5 * scale), T = Math.round((h * 1.14 + 8) * scale), step = 2.1, n = Math.max(24, Math.round(W / step)), m = Math.max(24, Math.round(n * 0.57));
  const f = await rock(seed, n, m, rest), c = document.createElement('canvas'); c.width = W; c.height = T;
  let top = 0; for (let i = 0; i < f.length; i++) if (f[i] > top) top = f[i];
  const g = c.getContext('2d'), im = g.createImageData(W, T), px = im.data, tone = noise1(seed + 't'), lay = noise1(seed + 'l'), z = T - 6 * scale, S = (h * scale) / top;
  const du = 2.5 / (n - 1), dv = 1.43 / (m - 1), R = wide * scale;          // one unit across is `wide`
  const L = [0.80 * side, 0.50, 0.34], ln = Math.hypot(...L); L[0] /= ln; L[1] /= ln; L[2] /= ln;
  const low = new Float32Array(W).fill(T + 1), first = new Int16Array(W).fill(T);
  const get = (i, j) => f[Math.min(m - 1, Math.max(0, j)) * n + Math.min(n - 1, Math.max(0, i))];
  for (let j = m * 2 - 2; j >= 0; j--) {                     // from the front to the back
    const fj = j / 2, j0 = Math.floor(fj), kj = fj - j0; if (!(j & 3)) await rest();
    for (let X = 0; X < W; X++) {
      const fi = X / (W - 1) * (n - 1), i0 = Math.floor(fi), ki = fi - i0;
      const a = get(i0, j0) * (1 - ki) + get(i0 + 1, j0) * ki, b = get(i0, j0 + 1) * (1 - ki) + get(i0 + 1, j0 + 1) * ki, hh = a * (1 - kj) + b * kj;
      if (hh <= 0.004) continue;
      const y = z - hh * S, yi = Math.floor(y);
      if (yi >= low[X]) continue;
      // the slope here
      const gx = (get(i0 + 1, j0) - get(i0 - 1, j0)) * (1 - ki) + (get(i0 + 2, j0) - get(i0, j0)) * ki, gy = (get(i0, j0 + 1) - get(i0, j0 - 1)) * (1 - kj) + (get(i0, j0 + 2) - get(i0, j0)) * kj;
      const nx = -gx / (2 * du) * (S / R), nz = -gy / (2 * dv) * (S / R), len = Math.hypot(nx, 1, nz);
      let lit = (nx * L[0] + L[1] + nz * L[2]) / len;
      const flat = 1 / len, p = hh / top;
      // hollow or crest: the crest catches the light
      const w = 4, curve = (get(i0 + w, j0) + get(i0 - w, j0) + get(i0, j0 + w) + get(i0, j0 - w) - 4 * a) * 5.5;
      lit = lit * 1.05 - Math.max(-0.14, Math.min(0.24, curve)) + 0.06;
      // which layer
      const q = p + (tone(X / (34 * scale)) - 0.5) * 0.07 + (tone(X / (9 * scale) + 90) - 0.5) * 0.018; let band = bands[bands.length - 1]; for (const e of bands) if (q < e.to) { band = e; break; }
      let [r0, g0, b0] = band.c; const bed = (lay(q * 70) - 0.5) * 0.20 + (lay(q * 23 + 60) - 0.5) * 0.16; r0 *= 1 + bed; g0 *= 1 + bed; b0 *= 1 + bed;
      let shade = Math.max(0, Math.min(1, lit)); shade = shade * shade * (3 - 2 * shade);
      const white = snow > 0 ? Math.max(0, Math.min(1, ((p - (1 - snow)) * 7.5 + (flat - 0.42) * 2.4 + (tone(X / (5 * scale) + 20) - 0.5) * 0.6) * 2.4)) : 0;
      let R1, G1, B1;
      const up = 0.42 + shade * 0.95;
      R1 = r0 * up; G1 = g0 * up; B1 = b0 * up;
      if (shade > 0.5) { const t = (shade - 0.5) * 0.50; R1 += (light[0] - R1) * t; G1 += (light[1] - G1) * t; B1 += (light[2] - B1) * t; } else { const t = (0.5 - shade) * 0.86; R1 += (dark[0] - R1) * t; G1 += (dark[1] - G1) * t; B1 += (dark[2] - B1) * t; }
      if (white > 0) { const t = 0.30 + shade * 0.72, sr = 132 + (255 - 132) * t, sg = 150 + (251 - 150) * t, sb = 196 + (243 - 196) * t; R1 += (sr - R1) * white; G1 += (sg - G1) * white; B1 += (sb - B1) * white; }
      const mist = Math.max(0, 1 - p / 0.52); const t = mist * mist * hazeTo; R1 += (haze[0] - R1) * t; G1 += (haze[1] - G1) * t; B1 += (haze[2] - B1) * t;
      const to = Math.min(T, Math.ceil(low[X]) + 1);
      for (let Y = Math.max(0, yi); Y < to; Y++) { const o = (Y * W + X) * 4; px[o] = R1; px[o + 1] = G1; px[o + 2] = B1; px[o + 3] = 255; }
      if (yi < first[X]) { first[X] = yi; const o = (Math.max(0, yi) * W + X) * 4; px[o + 3] = 255 * (1 - (y - yi)); }
      low[X] = Math.max(0, yi);
    }
  }
  g.putImageData(im, 0, 0);
  // where the summit came to stand
  let sx = 0; for (let X = 1; X < W; X++) if (first[X] < first[sx]) sx = X;
  return { canvas: c, w: W / scale, h: T / scale, sx: sx / scale, foot: z / scale, line: first, scale };
}

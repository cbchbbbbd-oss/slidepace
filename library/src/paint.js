// Brush and ink: the pictures in the books are painted anew from the numbers of the days.
import { moon as phase } from './tally.js';
import { peak } from './range.js';

let mark = 0; const waiting = [], NEXT = 'library: next';
if (globalThis.window) addEventListener('message', e => { if (e.source !== window || e.data !== NEXT) return; e.stopImmediatePropagation(); const r = waiting.shift(); if (r) r(); });
/**
 * Lets everything else have its turn, if this has been going on for a while. The page writes a line to itself: that stays inside the page.
 * (A message channel goes by way of other processes on an iPad, which can take long, and a line could get lost with it. Should one ever get lost, the clock goes on.)
 */
export async function breathe(most = 7) {
  if (performance.now() - mark < most) return;
  await new Promise(r => { waiting.push(r); window.postMessage(NEXT, '*'); setTimeout(() => { const i = waiting.indexOf(r); if (i >= 0) { waiting.splice(i, 1); r(); } }, 120); }); mark = performance.now();
}

/** Dice that always fall the same way for the same book. */
export function dice(seed) {
  let s = 2166136261; for (const ch of String(seed)) { s ^= ch.charCodeAt(0); s = Math.imul(s, 16777619); }
  return () => { s |= 0; s = s + 0x6d2b79f5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
}
export const hex = c => { const n = parseInt(c.slice(1), 16); return [n >> 16, n >> 8 & 255, n & 255]; };
export const css = ([r, g, b], a = 1) => `rgba(${r | 0},${g | 0},${b | 0},${a})`;
export const mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);
export function hsl([r, g, b]) {
  r /= 255; g /= 255; b /= 255; const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn; let h = 0, s = 0;
  if (d) { s = d / (1 - Math.abs(2 * l - 1)); h = mx === r ? ((g - b) / d) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4; }
  return [((h * 60) + 360) % 360, s, l];
}
export function rgb(h, s, l) {
  const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = l - c / 2, k = Math.floor(h / 60) % 6;
  return [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][k].map(v => (v + m) * 255);
}
/** A subject's colour as paint: a little deeper and calmer than on a screen. */
export const dye = (c, l = 0.42, s = 0.55) => { const [h, a] = hsl(hex(c)); return rgb(h, Math.min(s, a * 0.8), l); };

/** Smooth noise in one dimension. */
export function noise1(seed) {
  const d = dice(seed), v = Array.from({ length: 512 }, d);
  return x => { const i = Math.floor(x), f = x - i, k = f * f * (3 - 2 * f); return v[(i % 512 + 512) % 512] * (1 - k) + v[((i + 1) % 512 + 512) % 512] * k; };
}
export const fbm = (n, x, o = 4) => { let s = 0, a = 0.5, f = 1; for (let i = 0; i < o; i++) { s += a * (n(x * f + i * 37.7) - 0.5); a /= 2; f *= 2.03; } return s; };

const path = (g, p) => { g.beginPath(); p.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y)); };

/** A line drawn with a pen: it swells and thins, and is never quite straight. */
export function ink(g, pts, { w = 1.4, c = 'rgba(30,24,20,.8)', d = Math.random, taper = 0.5 } = {}) {
  if (pts.length < 2) return;
  const l = [], r = [], n = pts.length;
  pts.forEach((p, i) => {
    const a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)], dx = b[0] - a[0], dy = b[1] - a[1], k = Math.hypot(dx, dy) || 1, t = i / (n - 1);
    const h = w / 2 * (1 - taper + taper * Math.sin(Math.PI * Math.min(1, t * 1.15 + 0.08))) * (0.75 + d() * 0.5);
    l.push([p[0] - dy / k * h, p[1] + dx / k * h]); r.unshift([p[0] + dy / k * h, p[1] - dx / k * h]);
  });
  path(g, [...l, ...r]); g.closePath(); g.fillStyle = c; g.fill();
}

/** Speckle, made once: paint on rough paper. */
let grainTile = null;
function grain() {
  if (grainTile) return grainTile;
  const n = 256, c = document.createElement('canvas'); c.width = c.height = n;
  const g = c.getContext('2d'), im = g.createImageData(n, n), d = dice('grain'), a = new Float32Array(n * n).map(d);
  const at = (x, y) => a[((y + n) % n) * n + (x + n) % n];
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const v = (at(x, y) * 2 + at(x + 1, y) + at(x - 1, y) + at(x, y + 1) + at(x, y - 1)) / 6, i = (y * n + x) * 4;
    im.data[i] = im.data[i + 1] = im.data[i + 2] = v > 0.5 ? 255 : 0; im.data[i + 3] = Math.abs(v - 0.5) * 2 * 74;
  }
  g.putImageData(im, 0, 0);
  return grainTile = c;
}
export function speckle(g, w, h, a = 1, scale = 0.7) {
  g.save(); g.globalAlpha = a; g.globalCompositeOperation = 'soft-light';
  const p = g.createPattern(grain(), 'repeat'); p.setTransform(new DOMMatrix().scale(scale)); g.fillStyle = p; g.fillRect(0, 0, w, h); g.restore();
}
/** A soft round light. */
export function glow(g, x, y, r, c, a = 1) {
  const k = g.createRadialGradient(x, y, 0, x, y, r), q = Array.isArray(c) ? c : hex(c);
  for (const [t, v] of [[0, 1], [0.12, 0.72], [0.3, 0.36], [0.55, 0.12], [0.8, 0.03], [1, 0]]) k.addColorStop(t, css(q, a * v));
  g.fillStyle = k; g.fillRect(x - r, y - r, r * 2, r * 2);
}

/** The moon as it stood in the sky that day. */
export function drawMoon(g, x, y, r, t, { light = [250, 240, 214], dark = null, seed = 3 } = {}) {
  const p = phase(t), d = dice('moon' + seed);
  g.save(); g.beginPath(); g.arc(x, y, r, 0, 7); g.clip();
  g.fillStyle = dark ? css(dark) : 'rgba(255,255,255,.07)'; g.fillRect(x - r, y - r, r * 2, r * 2);
  // the lit part lies between the edge and the shadow line
  const right = p < 0.5, k = Math.cos(p * 2 * Math.PI);
  g.beginPath();
  g.arc(x, y, r + 1, right ? -Math.PI / 2 : Math.PI / 2, right ? Math.PI / 2 : Math.PI * 1.5);
  g.ellipse(x, y, Math.max(0.01, (r + 1) * Math.abs(k)), r + 1, 0, right ? Math.PI / 2 : -Math.PI / 2, right ? -Math.PI / 2 : Math.PI / 2, k > 0);
  g.closePath(); g.clip();
  g.fillStyle = css(light); g.fillRect(x - r, y - r, r * 2, r * 2);
  for (let i = 0; i < 26; i++) { const a = d() * 7, q = Math.sqrt(d()) * r * 0.86, s = r * (0.05 + d() * d() * 0.30); const c = g.createRadialGradient(x + Math.cos(a) * q, y + Math.sin(a) * q, 0, x + Math.cos(a) * q, y + Math.sin(a) * q, s); c.addColorStop(0, css(mix(light, [120, 110, 120], 0.42), 0.5)); c.addColorStop(0.8, css(mix(light, [120, 110, 120], 0.3), 0.28)); c.addColorStop(1, css(light, 0)); g.fillStyle = c; g.fillRect(x - r, y - r, r * 2, r * 2); }
  g.restore();
}

// MARK: The mountains of a week

const SKIES = {
  owl: { sky: ['#0b1233', '#182552', '#35396f', '#74507a', '#b9705f'], far: [74, 72, 120], dark: [14, 17, 44], near: [11, 14, 30], light: [214, 220, 255], glow: [255, 232, 200], sun: false },
  moon: { sky: ['#1b2550', '#41407a', '#87587f', '#d07a60', '#efb778'], far: [128, 92, 128], dark: [30, 22, 56], near: [24, 18, 36], light: [255, 214, 172], glow: [255, 226, 184], sun: false },
  sun: { sky: ['#2c6488', '#5694ad', '#98c0c2', '#dcd7b4', '#f4e2b6'], far: [118, 152, 166], dark: [28, 44, 78], near: [20, 38, 42], light: [255, 240, 206], glow: [255, 246, 214], sun: true },
  rooster: { sky: ['#354272', '#776d9c', '#c88f9d', '#efb394', '#f8dcae'], far: [148, 122, 152], dark: [44, 34, 74], near: [30, 26, 46], light: [255, 222, 188], glow: [255, 232, 198], sun: true },
};
/** The snow and the light of the season. */
const SNOW = { 12: 1, 1: 1.15, 2: 1.05, 3: 0.85, 4: 0.7, 5: 0.5, 6: 0.4, 7: 0.3, 8: 0.3, 9: 0.4, 10: 0.6, 11: 0.85 };

/** Places for the days across two pages. Nothing important falls into the fold. */
export function places(n) {
  if (n >= 7) return [108, 278, 456, 694, 842, 988, 1118];
  const left = Math.floor(n / 2), right = n - left, out = [];
  for (let i = 0; i < left; i++) out.push(70 + 460 * (i + 0.5) / left);
  for (let i = 0; i < right; i++) out.push(665 + 480 * (i + 0.5) / right);
  return out;
}

/**
 * Every day a mountain: its height the hours, its layers the subjects, every tree at its foot a sitting, every fire a cup.
 * Drawn on 1200 × 800, for two pages.
 * @returns where the words go
 */
export async function mountains(g, r, { seed = 'x', spot = '#c2452a', scale = 1.5, rtl = false, rest = breathe } = {}) {
  const W = 1200, H = 800, d = dice(seed), k = SKIES[r.bird] || SKIES.moon, base = 688, month = r.start.getMonth() + 1;
  const sky = g.createLinearGradient(0, 0, 0, base);
  k.sky.forEach((c, i) => sky.addColorStop(i / (k.sky.length - 1), c));
  g.fillStyle = sky; g.fillRect(0, 0, W, H);
  const lx = rtl ? 262 : 938, ly = k.sun ? 196 : 158;
  if (!k.sun) for (let i = 0; i < 340; i++) { const y = Math.pow(d(), 1.4) * 460, a = (1 - y / 480) * (0.2 + d() * 0.8), q = 0.35 + d() * d() * 1.5; g.fillStyle = css([255, 248, 232], a); g.beginPath(); g.arc(d() * W, y, q, 0, 7); g.fill(); }
  glow(g, lx, ly, 520, k.glow, k.sun ? 0.62 : 0.34);
  if (k.sun) { glow(g, lx, ly, 120, [255, 253, 242], 0.9); g.fillStyle = css([255, 252, 238]); g.beginPath(); g.arc(lx, ly, 34, 0, 7); g.fill(); } else drawMoon(g, lx, ly, 44, +r.start + 3 * 86400000, { light: [252, 244, 224] });
  clouds(g, seed, k, d, base);
  await rest();

  // pale ranges far away
  for (const [y, h, q] of [[base - 118, 190, 1], [base - 60, 160, 2], [base - 14, 120, 3]]) {
    const n = noise1(seed + 'far' + q), line = []; for (let x = -4; x <= W + 4; x += 3) { const v = 0.5 + fbm(n, x / 210 + q * 9, 6) * 1.5, ridge = 1 - Math.abs(fbm(n, x / 96 + 50 + q, 5)) * 2.4; line.push([x, y - h * Math.max(0.05, v * 0.62 + ridge * 0.30)]); }
    const c = mix(hex(k.sky[3]), k.far, 0.28 + q * 0.20), f = g.createLinearGradient(0, y - h, 0, y + 60); f.addColorStop(0, css(c, 0.62 + q * 0.12)); f.addColorStop(1, css(mix(c, hex(k.sky[4]), 0.72), 0.62 + q * 0.12));
    path(g, [...line, [W + 4, H], [-4, H]]); g.closePath(); g.fillStyle = f; g.fill();
    for (let i = 0; i < 46; i++) { const p = line[Math.floor(d() * line.length)], s = 14 + d() * h * 0.34; path(g, [p, [p[0] - s * 0.5, p[1] + s], [p[0] - s * 0.12, p[1] + s * 0.86]]); g.closePath(); g.fillStyle = css(mix(c, k.dark, 0.34), 0.13); g.fill(); }
  }

  const xs = places(r.days.length), top = Math.max(5 * 3600, r.best ? r.best.sec : 0), most = 432, side = rtl ? -1 : 1;
  const peaks = r.days.map((day, i) => ({ day, i, x: rtl ? W - xs[i] : xs[i], h: day.sec >= 60 ? 40 + (most - 40) * Math.pow(day.sec / top, 0.94) : 0 }));
  for (const p of [...peaks].filter(p => p.h).sort((a, b) => b.h - a.h)) {
    const by = [...p.day.by].map(([id, sec]) => ({ sec, c: (r.subjects.find(s => s.id === id) || {}).color || '#8a7a68' })).sort((a, b) => b.sec - a.sec), all = by.reduce((a, b) => a + b.sec, 0);
    let done = 0; const far = 1 - p.h / most;
    const bands = by.map((b, j) => { done += b.sec; return { to: j === by.length - 1 ? 9 : done / all, c: mix(dye(b.c, 0.40, 0.50), [120, 98, 84], 0.20) }; });
    const q = await peak(seed + 'p' + p.i, { h: p.h, wide: 88 + p.h * 0.62, scale, bands, light: k.light, dark: k.dark, haze: mix(hex(k.sky[4]), k.far, 0.35), hazeTo: 0.55 + far * 0.12, snow: p.h > most * 0.44 ? (0.10 + 0.17 * p.h / most) * SNOW[month] : 0, side, rest });
    const X = p.x - q.sx, Y = base + 16 - q.foot; p.top = Y + q.line.reduce((a, b) => Math.min(a, b), 9e9) / scale;
    g.drawImage(q.canvas, X, Y, q.w, q.h);
    const line = []; for (let i = 0; i < q.line.length; i += 3) if (q.line[i] < q.foot * scale - 2) line.push([X + i / scale, Y + q.line[i] / scale]);
    ink(g, line, { w: 1.5, c: css(mix(k.dark, k.far, far * 0.6), 0.62), d, taper: 0.2 });
    await rest();
  }
  const best = peaks.find(p => r.best && p.day === r.best);
  if (best) {
    const x = best.x, y = best.top + 2; g.strokeStyle = css(k.sun ? k.dark : [252, 244, 226]); g.lineWidth = 1.7; g.beginPath(); g.moveTo(x, y); g.lineTo(x, y - 38); g.stroke();
    g.fillStyle = spot; g.beginPath(); g.moveTo(x, y - 38); g.bezierCurveTo(x - 11 * side, y - 43, x - 19 * side, y - 31, x - 34 * side, y - 37); g.lineTo(x - 31 * side, y - 22); g.bezierCurveTo(x - 19 * side, y - 17, x - 11 * side, y - 28, x, y - 22); g.closePath(); g.fill();
  }

  // the forest at their feet
  const gn = noise1(seed + 'ground'), ground = (x, q) => base + 4 + q * 17 + fbm(gn, x / 190 + q * 7, 4) * (34 - q * 5);
  for (let q = 0; q < 3; q++) {
    const c = mix(k.near, mix(k.far, hex(k.sky[4]), 0.4), 0.42 - q * 0.21), f = g.createLinearGradient(0, base - 20 + q * 17, 0, base + 70 + q * 20); f.addColorStop(0, css(c)); f.addColorStop(1, css(mix(c, k.near, 0.7)));
    // a line of far trees along the edge
    for (let x = -6; x < W + 6; x += 3.2 + d() * (3 + q * 2)) if (gn(x / 60 + q * 31) > 0.36) pine(g, x, ground(x, q) + 3, (7 + q * 4) * (0.6 + d() * 0.8), css(c), d);
    g.beginPath(); g.moveTo(0, H); for (let x = 0; x <= W; x += 5) g.lineTo(x, ground(x, q)); g.lineTo(W, H); g.closePath(); g.fillStyle = f; g.fill();
    const m = g.createLinearGradient(0, base - 10 + q * 18, 0, base + 46 + q * 18), a = mix(hex(k.sky[4]), k.glow, 0.3); m.addColorStop(0, css(a, 0)); m.addColorStop(0.6, css(a, 0.10 - q * 0.03)); m.addColorStop(1, css(a, 0)); g.fillStyle = m; g.fillRect(0, base - 10, W, 120);
  }
  const deep = css(mix(k.near, [4, 10, 12], 0.55));
  for (const p of peaks) {
    const many = p.day.sittings.length;
    for (let q = 0; q < many; q++) { const x = p.x + (q - (many - 1) / 2) * Math.min(22, 116 / Math.max(1, many)) + (d() - 0.5) * 7; pine(g, x, ground(x, 2) + 9 + d() * 5, 40 + d() * 20, deep, d, css(k.light, 0.22), side); }
    for (let q = 0; q < p.day.cups; q++) {
      const x = p.x + (q - (p.day.cups - 1) / 2) * 19 + (d() - 0.5) * 5, y = ground(x, 2) + 24 + d() * 3;
      glow(g, x, y - 3, 34, [255, 150, 60], 0.9); g.fillStyle = '#ffdf9a'; g.beginPath(); g.moveTo(x - 3, y); g.quadraticCurveTo(x - 3.6, y - 6, x, y - 12); g.quadraticCurveTo(x + 3.6, y - 6, x + 3, y); g.closePath(); g.fill();
      g.strokeStyle = css(k.light, 0.15); g.lineWidth = 2.4; g.beginPath(); g.moveTo(x, y - 13); g.bezierCurveTo(x + 6, y - 26, x - 6, y - 36, x + 3, y - 52); g.stroke();
    }
  }
  speckle(g, W, H, 0.42);
  return { spots: peaks.map(p => ({ x: p.x, top: p.top, sec: p.day.sec, best: p === best })), light: k.light, near: k.near, base };
}

function pine(g, x, y, s, c, d, edge = null, side = 1) {
  g.fillStyle = c; g.beginPath(); g.moveTo(x, y - s);
  const n = s < 16 ? 3 : 7;
  for (let q = 1; q <= n; q++) { const w = s * 0.03 + s * 0.25 * Math.pow(q / n, 0.9), yy = y - s + s * 0.93 * q / n; g.lineTo(x + w * (0.8 + d() * 0.4), yy); g.lineTo(x + w * 0.45, yy - s * 0.02); }
  g.lineTo(x + s * 0.025, y + 3); g.lineTo(x - s * 0.025, y + 3);
  for (let q = n; q >= 1; q--) { const w = s * 0.03 + s * 0.25 * Math.pow(q / n, 0.9), yy = y - s + s * 0.93 * q / n; g.lineTo(x - w * 0.45, yy - s * 0.02); g.lineTo(x - w * (0.8 + d() * 0.4), yy); }
  g.closePath(); g.fill();
  if (edge) { g.strokeStyle = edge; g.lineWidth = 0.9; g.beginPath(); g.moveTo(x, y - s); for (let q = 1; q <= n; q++) { const w = s * 0.03 + s * 0.25 * Math.pow(q / n, 0.9), yy = y - s + s * 0.93 * q / n; g.lineTo(x + side * w * 0.85, yy - s * 0.02); g.moveTo(x + side * w * 0.42, yy - s * 0.01); } g.stroke(); }
}

/** Long bands of cloud, lit from below. */
function clouds(g, seed, k, d, base) {
  const n = noise1(seed + 'cloud');
  for (let i = 0; i < 15; i++) {
    const y = 70 + d() * (base - 330), x = d() * 1200, w = 220 + d() * 520, t = 7 + d() * 17, c = mix(hex(k.sky[Math.min(4, 1 + Math.floor(y / 130))]), k.glow, 0.34 + d() * 0.30), a = 0.10 + d() * 0.16;
    for (let q = 0; q < 3; q++) {
      const u = [], v = []; for (let j = 0; j <= 60; j++) { const s = j / 60, e = Math.pow(Math.sin(Math.PI * s), 0.7); u.push([x - w / 2 + w * s, y - q * 2 - t * e * (0.15 + n(j * 0.17 + i * 13 + q * 3) * (1 - q * 0.22))]); v.unshift([x - w / 2 + w * s, y + q + t * 0.22 * e * n(j * 0.12 + i * 7)]); }
      const f = g.createLinearGradient(x - w / 2, 0, x + w / 2, 0); f.addColorStop(0, css(c, 0)); f.addColorStop(0.3 + d() * 0.3, css(c, a)); f.addColorStop(1, css(c, 0)); path(g, [...u, ...v]); g.closePath(); g.fillStyle = f; g.fill();
    }
  }
}

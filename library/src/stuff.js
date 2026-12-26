// What things are made of: wood, leather, cloth, gold, the edges of pages. All of it is drawn here, once.
import * as THREE from 'three';
import { dice, noise1, hex, mix, css } from './paint.js';

const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
export const picture = (c, { srgb = true, repeat = null, sharp = 8 } = {}) => { const t = new THREE.CanvasTexture(c); if (srgb) t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = sharp; if (repeat) { t.wrapS = t.wrapT = THREE.MirroredRepeatWrapping; t.repeat.set(...repeat); } return t; };

function field(seed, n) {
  const d = dice(seed), a = new Float32Array(n * n).map(d);
  return (x, y) => { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g), q = (p, r) => a[((r % n + n) % n) * n + (p % n + n) % n]; return (q(i, j) * (1 - u) + q(i + 1, j) * u) * (1 - v) + (q(i, j + 1) * (1 - u) + q(i + 1, j + 1) * u) * v; };
}

/** Walnut, the grain running along x. Colour, and how rough it is where. */
export function walnut(seed = 'walnut', w = 1024, h = 512) {
  const c = canvas(w, h), b = canvas(w, h), g = c.getContext('2d'), e = b.getContext('2d'), im = g.createImageData(w, h), bm = e.createImageData(w, h), f = field(seed, 64), k = field(seed + 'b', 32);
  const dark = [46, 24, 13], mid = [96, 55, 30], light = [142, 88, 50];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const u = x / w * 4, v = y / h * 4;
    // rings, stretched along the board and bent around a knot or two
    const bend = f(u * 1.0, v * 2) * 1.5 + f(u * 3, v * 5) * 0.35, ring = (v * 5.2 + bend * 2.6) % 1, r = Math.pow(Math.abs(ring - 0.5) * 2, 1.6);
    const fine = f(u * 5, v * 60) * 0.6 + f(u * 14, v * 130) * 0.4, pore = f(u * 9, v * 210) > 0.84 ? 1 : 0, tone = k(u * 1.4, v * 1.2);
    let q = 0.25 + r * 0.42 + (fine - 0.5) * 0.42 + (tone - 0.5) * 0.34 - pore * 0.13; q = Math.max(0, Math.min(1, q));
    const p = q < 0.5 ? mix(dark, mid, q * 2) : mix(mid, light, q * 2 - 1), i = (y * w + x) * 4;
    im.data[i] = p[0]; im.data[i + 1] = p[1]; im.data[i + 2] = p[2]; im.data[i + 3] = 255;
    const z = 150 + (1 - q) * 60 + pore * 45; bm.data[i] = bm.data[i + 1] = bm.data[i + 2] = z; bm.data[i + 3] = 255;
  }
  g.putImageData(im, 0, 0); e.putImageData(bm, 0, 0);
  return { map: c, rough: b };
}

/** The cut edges of many pages, seen from the side. */
export function edges(w = 256, h = 256) {
  const c = canvas(w, h), g = c.getContext('2d'), d = dice('edges'); g.fillStyle = '#e9dcc0'; g.fillRect(0, 0, w, h);
  for (let y = 0; y < h; y++) { const v = d(); g.fillStyle = v > 0.5 ? `rgba(255,248,226,${(v - 0.5) * 0.9})` : `rgba(96,66,34,${(0.5 - v) * 0.72})`; g.fillRect(0, y, w, 1); }
  for (let i = 0; i < 90; i++) { g.fillStyle = `rgba(90,60,30,${d() * 0.10})`; g.fillRect(d() * w, d() * h, 20 + d() * 120, 1); }
  return c;
}

/** Woven cloth, light and dark around the middle, to be coloured. */
export function cloth(n = 256) {
  const c = canvas(n, n), g = c.getContext('2d'), im = g.createImageData(n, n), d = dice('cloth'), a = Array.from({ length: n }, d), b = Array.from({ length: n }, d);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const over = (Math.floor(x / 2) + Math.floor(y / 2)) % 2, v = 0.5 + (over ? 0.13 : -0.13) * (0.7 + a[over ? y : x] * 0.6) + (b[x] - 0.5) * 0.10 + (a[y] - 0.5) * 0.10 + (d() - 0.5) * 0.10, i = (y * n + x) * 4; im.data[i] = im.data[i + 1] = im.data[i + 2] = Math.max(0, Math.min(255, v * 255)); im.data[i + 3] = 255; }
  g.putImageData(im, 0, 0); return c;
}

export const GOLD = ['#fff4d4', '#f0d08c', '#d6a856', '#f8e4b0'];
export function goldInk(g, x0, y0, x1, y1) { const k = g.createLinearGradient(x0, y0, x1, y1); GOLD.forEach((c, i) => k.addColorStop(i / 3, c)); return k; }

/** Old books without a name, to fill the other shelves: a strip of spines. */
export function oldSpines(n = 24, w = 96, h = 640) {
  const c = canvas(n * w, h), g = c.getContext('2d'), d = dice('old spines'), hues = ['#4a2a1a', '#5a3018', '#3a2418', '#6b4323', '#2f2a24', '#3b1f1c', '#54381f', '#26302a', '#2a2f3c', '#6a5232', '#472019', '#7b6440'];
  for (let i = 0; i < n; i++) {
    const x = i * w, col = hex(hues[Math.floor(d() * hues.length)]), k = g.createLinearGradient(x, 0, x + w, 0); k.addColorStop(0, css(mix(col, [0, 0, 0], 0.55))); k.addColorStop(0.24, css(mix(col, [255, 214, 160], 0.14))); k.addColorStop(0.5, css(mix(col, [255, 214, 160], 0.05))); k.addColorStop(1, css(mix(col, [0, 0, 0], 0.62))); g.fillStyle = k; g.fillRect(x, 0, w, h);
    for (let q = 0; q < 260; q++) { g.fillStyle = d() > 0.6 ? `rgba(255,220,170,${d() * 0.07})` : `rgba(0,0,0,${d() * 0.16})`; g.fillRect(x + d() * w, d() * h, 1 + d() * 3, 1 + d() * 9); }
    const bands = 3 + Math.floor(d() * 4), gold = `rgba(214,170,96,${0.34 + d() * 0.4})`;
    for (let b = 0; b <= bands; b++) { const y = 30 + (h - 60) * b / bands; const s = g.createLinearGradient(0, y - 7, 0, y + 7); s.addColorStop(0, 'rgba(255,220,170,0)'); s.addColorStop(0.35, 'rgba(255,220,170,.20)'); s.addColorStop(0.6, 'rgba(0,0,0,.05)'); s.addColorStop(1, 'rgba(0,0,0,.42)'); g.fillStyle = s; g.fillRect(x, y - 7, w, 14); g.fillStyle = gold; g.fillRect(x + 6, y - 11, w - 12, 1.6); g.fillRect(x + 6, y + 10, w - 12, 1.6); }
    // a label, and ornaments between the bands
    if (d() > 0.35) { const y = 30 + (h - 60) / bands + 16, t = (h - 60) / bands - 32; g.fillStyle = d() > 0.5 ? 'rgba(90,20,14,.8)' : 'rgba(16,14,14,.7)'; g.fillRect(x + 9, y, w - 18, t); g.fillStyle = gold; for (let q = 0; q < 3; q++) { const lw = (w - 34) * (0.45 + d() * 0.5); g.fillRect(x + (w - lw) / 2, y + t * (0.28 + q * 0.2), lw, 3.2); } }
    for (let b = 2; b < bands; b++) { const y = 30 + (h - 60) * (b + 0.5) / bands; g.fillStyle = gold; g.save(); g.translate(x + w / 2, y); g.rotate(Math.PI / 4); g.fillRect(-5, -5, 10, 10); g.restore(); g.fillRect(x + w / 2 - 1, y - 17, 2, 6); g.fillRect(x + w / 2 - 1, y + 11, 2, 6); }
    g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(x, 0, w, 8); g.fillStyle = 'rgba(0,0,0,.5)'; g.fillRect(x, h - 6, w, 6);
  }
  return { canvas: c, n };
}

/** A round soft shadow for things that stand on a shelf. */
export function softDot(n = 128) { const c = canvas(n, n), g = c.getContext('2d'), k = g.createRadialGradient(n / 2, n / 2, 0, n / 2, n / 2, n / 2); for (const [t, a] of [[0, 1], [0.35, 0.72], [0.65, 0.28], [1, 0]]) k.addColorStop(t, `rgba(255,255,255,${a})`); g.fillStyle = k; g.fillRect(0, 0, n, n); return c; }

/** Light that fills a room with lamps: what gold and leather mirror. */
export function room(renderer) {
  const s = new THREE.Scene(), put = (w, h, x, y, z, c, i) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ color: new THREE.Color(c).multiplyScalar(i), side: THREE.DoubleSide })); m.position.set(x, y, z); m.lookAt(0, 0, 0); s.add(m); };
  s.background = new THREE.Color('#1d130c');
  put(9, 5, 0, 9, 5, '#ffd9a0', 5.2); put(3, 9, -10, 2, 4, '#ffbf78', 2.4); put(3, 9, 10, 2, 4, '#ffc98a', 2.0); put(6, 2.2, 0, 2.5, 12, '#fff0d8', 3.4); put(14, 4, 0, -9, 4, '#5a331a', 0.8); put(1.2, 7, -5, 3, 11, '#fff2dc', 3.0); put(1.2, 7, 6, 3, 10, '#ffe2b8', 2.4);
  const p = new THREE.PMREMGenerator(renderer), t = p.fromScene(s, 0.02).texture; p.dispose(); return t;
}

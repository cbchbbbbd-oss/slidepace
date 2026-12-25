// The outside of a book: its picture, its name in gold, its spine.
import { Type } from './type.js';
import { hex, mix, css, dice } from './paint.js';
import { goldInk } from './stuff.js';
import { engrave } from './pages.js';

export const CW = 1.56, CH = 2.10;                      // a cover, in the units of the room
const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };

/**
 * The gold parts of a cover: how they look, and a map that tells the light where metal is
 * (green: how rough, blue: how much metal).
 */
export function gilded(w, h, draw) {
  const c = canvas(w, h), g = c.getContext('2d'); draw(g);
  const s = canvas(w, h), q = s.getContext('2d'); q.drawImage(c, 0, 0); q.globalCompositeOperation = 'source-in'; q.fillStyle = 'rgb(0,84,255)'; q.fillRect(0, 0, w, h);
  const m = canvas(w, h), k = m.getContext('2d'); k.fillStyle = 'rgb(0,222,0)'; k.fillRect(0, 0, w, h); k.drawImage(s, 0, 0);
  // pressed into the cloth: a dark line below every edge
  const e = canvas(w, h), z = e.getContext('2d'); q.fillStyle = 'rgba(8,4,2,.75)'; q.fillRect(0, 0, w, h); const o = Math.max(1, w / 520); z.drawImage(s, 0, o); z.drawImage(s, 0, -o * 0.6); z.drawImage(c, 0, 0); s.width = c.width = 0;
  return { ink: e, mask: m };
}

const corner = (g, x, y, sx, sy) => {
  // a small leaf for the corners of a frame
  g.save(); g.translate(x, y); g.scale(sx, sy); g.beginPath(); g.moveTo(0, 46); g.quadraticCurveTo(3, 24, 20, 20); g.quadraticCurveTo(24, 3, 46, 0); g.lineWidth = 2.4; g.stroke();
  for (const [a, b, r] of [[14, 14, 5], [33, 12, 2.6], [12, 33, 2.6]]) { g.beginPath(); g.arc(a, b, r, 0, 7); g.fill(); }
  g.beginPath(); g.moveTo(22, 22); g.quadraticCurveTo(40, 26, 44, 44); g.quadraticCurveTo(26, 40, 22, 22); g.fill(); g.restore();
};

/** The front, 900 × 1212. `img`: the picture of the month. */
export function front(B, words, img, scale = 1) {
  const W = 900, H = 1212, c = canvas(W * scale, H * scale), g = c.getContext('2d'), col = hex(B.cloth); g.scale(scale, scale);
  g.fillStyle = B.cloth; g.fillRect(0, 0, W, H);
  if (img) { const k = Math.max(W / img.width, H / img.height); g.imageSmoothingQuality = 'high'; g.drawImage(img, (W - img.width * k) / 2, (H - img.height * k) * 0.5, img.width * k, img.height * k); }
  const deep = mix(col, [6, 5, 10], 0.62), t = g.createLinearGradient(0, 0, 0, H); for (const [p, a] of [[0, 0.80], [0.20, 0.60], [0.36, 0.33], [0.50, 0.04], [0.58, 0], [0.80, 0.02], [0.90, 0.48], [1, 0.82]]) t.addColorStop(p, css(deep, a)); g.fillStyle = t; g.fillRect(0, 0, W, H);
  const v = g.createRadialGradient(W / 2, H * 0.55, H * 0.34, W / 2, H * 0.55, H * 0.80); v.addColorStop(0, css(deep, 0)); v.addColorStop(1, css(deep, 0.55)); g.fillStyle = v; g.fillRect(0, 0, W, H);
  const rtl = words.ar, calm = (y0, y1, l) => { const k = g.createLinearGradient(0, y0, 0, y1); for (const [p, a] of l) k.addColorStop(p, css(deep, a)); g.fillStyle = k; g.fillRect(0, y0, W, y1 - y0); };
  // small letters keep a quiet ground, whatever is painted behind them
  let small = 0; const gold = gilded(W * scale, H * scale, q => {
    q.scale(scale, scale); const paint = goldInk(q, 0, 0, W, H); q.strokeStyle = paint; q.fillStyle = paint;
    q.lineWidth = 4; q.strokeRect(44, 44, W - 88, H - 88); q.lineWidth = 1.6; q.strokeRect(56, 56, W - 112, H - 112);
    for (const [x, y, a, b] of [[64, 64, 1, 1], [W - 64, 64, -1, 1], [64, H - 64, 1, -1], [W - 64, H - 64, -1, -1]]) corner(q, x, y, a, b);
    const T = new Type(q, { rtl, ink: '#fff' }); T.left = 100; T.width = W - 200; const m = (W - 200) / 2, ink = goldInk(q, 0, 120, 0, 420);
    T.line(B.month.toUpperCase(), m, 152, { f: 'caps', s: 27, track: 10, a: 'center', c: ink, max: 640 });
    q.fillRect(W / 2 - 62, 174, 124, 1.8); q.save(); q.translate(W / 2, 175); q.rotate(Math.PI / 4); q.fillRect(-5, -5, 10, 10); q.restore();
    // the name, as large as it can be
    const name = rtl ? B.name : B.name.toUpperCase(), f = rtl ? 'title' : 'caps'; let s = 104, l; for (;;) { l = T.wrap(name, 680, f, s); if ((l.length <= 3 && l.every(z => T.measure(z, f, s) <= 684) && l.length * s * 1.08 < 250) || s < 40) break; s -= 2; }
    l = T.even(name, 680, f, s); const y0 = 206; l.forEach((z, i) => T.line(z, m, y0 + s * (0.90 + i * 1.08), { f, s, a: 'center', c: ink }));
    const y1 = y0 + s * (0.95 + (l.length - 1) * 1.08) + 46; const O = new Type(q, { rtl: !rtl, ink: '#fff' }); O.left = 100; O.width = W - 200; small = y1; O.line(B.other, m, y1 + 10, { f: rtl ? 'italic' : 'bold', s: rtl ? 34 : 39, a: 'center', c: ink, max: 640 });
    T.line(words.volumeNo(B.volume).toUpperCase(), m, H - 104, { f: 'caps', s: 24, track: 8, a: 'center', c: goldInk(q, 0, H - 130, 0, H - 90) });
  });
  if (img) { calm(small - 150, small + 150, [[0, 0], [0.25, 0.10], [0.45, 0.26], [0.58, 0.26], [0.78, 0.10], [1, 0]]); calm(H - 190, H, [[0, 0], [0.40, 0.18], [1, 0.26]]); } g.drawImage(gold.ink, 0, 0, W, H);
  return { map: c, gold: gold.mask };
}

/** The spine, `t` wide in the units of the room. */
export function spine(B, words, t, clothTile, { sealed = false, seal = null } = {}) {
  const H = 1212, W = Math.max(96, Math.round(t / CH * H)), c = canvas(W, H), g = c.getContext('2d'); g.fillStyle = B.cloth; g.fillRect(0, 0, W, H);
  if (clothTile) { g.globalCompositeOperation = 'overlay'; g.globalAlpha = 0.5; g.fillStyle = g.createPattern(clothTile, 'repeat'); g.fillRect(0, 0, W, H); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; }
  if (sealed) return { map: c, gold: null, w: W };
  const rtl = words.ar;
  const gold = gilded(W, H, q => {
    const paint = goldInk(q, 0, 0, W, H); q.fillStyle = paint; q.strokeStyle = paint; const pad = W * 0.10;
    for (const y of [54, 62, 222, 230, H - 236, H - 228, H - 70, H - 62]) q.fillRect(0, y, W, y % 8 === 6 || y === 62 || y === 222 || y === H - 228 || y === H - 70 ? 2 : 4.5);
    const T = new Type(q, { rtl, ink: '#fff' });
    // the seal of the month at the head
    if (seal) { const s = Math.min(W - pad * 2, 116); q.drawImage(seal, W / 2 - s / 2, 142 - s / 2, s, s); }
    // the name along the back
    q.save(); q.translate(W / 2, H / 2 - 4); q.rotate(Math.PI / 2 * (rtl ? -1 : 1)); T.left = 0; T.width = 0; const s = Math.min(76, W * 0.50), len = H - 236 - 230 - 56; T.line(rtl ? B.name : B.name.toUpperCase(), 0, s * 0.35, { f: rtl ? 'title' : 'caps', s, a: 'center', c: goldInk(q, 0, -s / 2, 0, s / 2), max: len, track: rtl ? 0 : s * 0.04 }); q.restore();
    T.left = 0; T.width = W; T.line(words.t(words.monthName(B.start).slice(0, 3).toUpperCase(), String(B.m)), W / 2, H - 154, { f: 'caps', s: Math.min(34, W * 0.27), a: 'center', c: paint, max: W - pad * 2 }); T.line(String(B.y), W / 2, H - 108, { f: 'num', s: Math.min(34, W * 0.27), a: 'center', c: paint, max: W - pad * 2 });
  });
  g.drawImage(gold.ink, 0, 0);
  return { map: c, gold: gold.mask, w: W };
}

/** The back: cloth, and the seal pressed into its middle. */
export function back(B, clothTile, seal) {
  const W = 450, H = 606, c = canvas(W, H), g = c.getContext('2d'); g.fillStyle = B.cloth; g.fillRect(0, 0, W, H);
  if (clothTile) { g.globalCompositeOperation = 'overlay'; g.globalAlpha = 0.5; g.fillStyle = g.createPattern(clothTile, 'repeat'); g.fillRect(0, 0, W, H); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; }
  const gold = gilded(W, H, q => { const p = goldInk(q, 0, 0, W, H); q.strokeStyle = p; q.lineWidth = 2; q.strokeRect(22, 22, W - 44, H - 44); if (seal) q.drawImage(seal, W / 2 - 56, H / 2 - 56, 112, 112); });
  g.drawImage(gold.ink, 0, 0); return { map: c, gold: gold.mask };
}
/** A picture as gold leaf. */
export async function goldSeal(P, name) { const i = await P.art(name); return i ? await engrave(i, 128, 128, { lines: 2.6, ink: [236, 204, 138], dark: 0.8 }) : null; }

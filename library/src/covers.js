// The outside of a book: its picture, its name in gold, its spine.
import { Type } from './type.js';
import { hex, mix, css, dice, hsl, rgb } from './paint.js';
import { goldInk } from './stuff.js';
import { engrave } from './pages.js';
import { words as speak } from './words.js';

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

/** What the top of a picture is like: where its quiet sky ends, how light it is there, and how busy. All as shares of its height. */
export function sky(img) {
  const w = 60, h = Math.max(20, Math.round(w * img.height / img.width)), a = canvas(w * 4, h * 4), c = canvas(w, h), g = c.getContext('2d', { willReadFrequently: true }), q = a.getContext('2d'); q.imageSmoothingQuality = g.imageSmoothingQuality = 'high'; q.drawImage(img, 0, 0, w * 4, h * 4); g.drawImage(a, 0, 0, w, h); const d = g.getImageData(0, 0, w, h).data; a.width = 0;
  const L = i => (d[i * 4] * 0.30 + d[i * 4 + 1] * 0.59 + d[i * 4 + 2] * 0.11) / 255, x0 = 7, x1 = 53, rows = [];
  for (let y = 0; y < h - 1; y++) { const l = []; for (let x = x0; x < x1; x++) { const i = y * w + x; l.push(Math.hypot(L(i + 1) - L(i), L(i + w) - L(i))); } l.sort((m, n) => n - m); rows.push((l[0] + l[1] + l[2] + l[3] + l[4]) / 5); }
  const usual = Math.max(0.05, [...rows].sort((m, n) => m - n)[rows.length >> 1]), y0 = Math.round(h * 0.05); let end = 1; for (let y = y0; y < rows.length - 2; y++) if (rows[y] > usual * 0.42 && rows[y + 1] > usual * 0.42) { end = y / h; break; }
  const part = (from, to) => { let n = 0, r = 0, v = 0, b = 0, l = 0, k = 0; for (let y = Math.max(0, Math.floor(from * h)); y < Math.min(h - 1, Math.ceil(to * h)); y++) { k += rows[y] / usual; for (let x = x0; x < x1; x++) { const i = y * w + x; r += d[i * 4]; v += d[i * 4 + 1]; b += d[i * 4 + 2]; l += L(i); n++; } } const m = Math.max(1, n), z = Math.max(1, n / (x1 - x0)); return { col: [r / m, v / m, b / m], light: l / m, busy: k / z }; };
  return { end, part };
}

/** Letters that are printed instead of gilded: for a picture with a light sky. Below every edge a thin bright line. */
function printed(w, h, draw) {
  const c = canvas(w, h), g = c.getContext('2d'); draw(g); const s = canvas(w, h), q = s.getContext('2d'); q.drawImage(c, 0, 0); q.globalCompositeOperation = 'source-in'; q.fillStyle = 'rgba(255,252,244,.62)'; q.fillRect(0, 0, w, h);
  const e = canvas(w, h), z = e.getContext('2d'), o = Math.max(1, w / 560); z.drawImage(s, 0, o); z.drawImage(c, 0, 0); s.width = c.width = 0; return e;
}

/** A label that lies on the frame: its corners are cut round. */
const label = (g, x, y, w, h, r = 11) => { const a = x - w / 2, b = x + w / 2, c = y - h / 2, d = y + h / 2; g.beginPath(); g.moveTo(a + r, c); g.lineTo(b - r, c); g.arc(b, c, r, Math.PI, Math.PI / 2, true); g.lineTo(b, d - r); g.arc(b, d, r, -Math.PI / 2, Math.PI, true); g.lineTo(a + r, d); g.arc(a, d, r, 0, -Math.PI / 2, true); g.lineTo(a, c + r); g.arc(a, c, r, Math.PI / 2, 0, true); g.closePath(); };

// what is printed on the months is English, whatever language the app speaks
const EN = speak('en');
const outside = B => ({ month: `${EN.monthName(B.start)} ${B.y}`.toUpperCase(), short: EN.monthName(B.start).slice(0, 3).toUpperCase(), volume: EN.volumeNo(B.volume).toUpperCase() });
/** A thin rule that ends in a point, with a diamond in its middle. */
const rule = (g, x, y, w, paint) => { g.fillStyle = paint; for (const s of [-1, 1]) { g.beginPath(); g.moveTo(x + s * 15, y - 1.5); g.lineTo(x + s * w / 2, y); g.lineTo(x + s * 15, y + 1.5); g.closePath(); g.fill(); } g.save(); g.translate(x, y); g.rotate(Math.PI / 4); g.fillRect(-5, -5, 10, 10); g.restore(); };

/**
 * The front, 900 × 1212. `img`: the picture of the month. It stays as it was painted: month and volume stand on labels of cloth
 * on the frame, and the name takes the quiet sky. If the sky is short, the picture moves down a little; if it is long, up, so that nothing is lost below.
 */
export function front(B, img, scale = 1) {
  const W = 900, H = 1212, c = canvas(W * scale, H * scale), g = c.getContext('2d'), col = hex(B.cloth), m = W / 2, F = 50, say = outside(B); g.scale(scale, scale); g.imageSmoothingQuality = 'high'; g.fillStyle = B.cloth; g.fillRect(0, 0, W, H);
  // the name, as large as it can be, in lines of the same length
  const t = canvas(8, 8).getContext('2d'), T0 = new Type(t), name = B.en.toUpperCase(), f = 'caps'; let s = 112, l; for (;;) { l = T0.wrap(name, 690, f, s); if ((l.length <= 3 && l.every(z => T0.measure(z, f, s) <= 694) && l.length * s * 1.06 < 270) || s < 40) break; s -= 2; }
  l = T0.even(name, 690, f, s); const y0 = l.length > 2 ? 102 : l.length > 1 ? 114 : 132, y1 = y0 + s * (0.90 + (l.length - 1) * 1.06), y2 = y1 + 40, deep = mix(col, [6, 5, 10], 0.62);
  let bright = false, inkCol = null;
  if (img) {
    const k = Math.max(W / img.width, H / img.height), w = img.width * k, h = img.height * k, S = sky(img), down = S.end > 0.10 ? Math.min(140, Math.max(H - h, y2 + 34 - S.end * h)) : 0, x = (W - w) / 2;
    if (down > 0) { g.save(); g.translate(0, down); g.scale(1, -1); g.drawImage(img, 0, 0, img.width, Math.min(img.height, (down + 2) / k), x, 0, w, Math.min(h, down + 2)); g.restore(); }
    g.drawImage(img, x, down, w, h);
    // a sky so light that gold would be lost on it takes dark letters
    const z = S.part((y0 - down) / h, (y2 - down) / h); bright = z.light > 0.60; const busy = Math.min(1, z.busy), haze = (tone, l) => { const q = g.createLinearGradient(0, 0, 0, H); for (const [p, a] of l) q.addColorStop(Math.min(1, p), css(tone, a)); g.fillStyle = q; g.fillRect(0, 0, W, H); }, e = y2 / H;
    if (bright) { const pale = mix(z.col, [255, 253, 247], 0.62), a = 0.16 + busy * 0.62; haze(pale, [[0, a * 0.8], [e * 0.45, a], [e * 0.85, a * 0.92], [e + 0.07, a * 0.35], [e + 0.16, 0], [1, 0]]); inkCol = mix(col, [10, 8, 22], 0.50); while (inkCol[0] * 0.30 + inkCol[1] * 0.59 + inkCol[2] * 0.11 > 52) inkCol = mix(inkCol, [8, 6, 16], 0.2); }
    else { const a = Math.min(0.80, 0.12 + Math.max(0, z.light - 0.14) * 0.95 + busy * 0.34), [th, ts] = hsl(z.col), night = mix(rgb(th, Math.min(0.72, ts * 1.25 + 0.10), 0.115), deep, 0.22); haze(night, [[0, a], [e * 0.6, a], [e, a * 0.86], [e + 0.07, a * 0.34], [e + 0.17, 0], [1, 0]]); }
    const v = g.createRadialGradient(m, H * 0.54, H * 0.40, m, H * 0.54, H * 0.82); v.addColorStop(0, css(deep, 0)); v.addColorStop(1, css(deep, bright ? 0.16 : 0.42)); g.fillStyle = v; g.fillRect(0, 0, W, H);
  } else { const q = g.createRadialGradient(m, H * 0.42, 80, m, H * 0.5, H * 0.8); q.addColorStop(0, css(mix(col, [255, 220, 170], 0.10))); q.addColorStop(1, css(deep, 0.7)); g.fillStyle = q; g.fillRect(0, 0, W, H); }
  const month = say.month, vol = say.volume, wide = (x, z, tr) => { t.font = ''; return T0.measure(x, 'caps', z) + [...x].length * tr; }, mw = Math.min(640, wide(month, 25, 7) + 92), vw = Math.min(520, wide(vol, 21, 6) + 78);
  const title = q => { const T = new Type(q, { ink: '#fff' }); let paint; if (bright) { paint = q.createLinearGradient(0, y0, 0, y2); paint.addColorStop(0, css(mix(inkCol, [255, 255, 255], 0.13))); paint.addColorStop(1, css(inkCol)); } else paint = goldInk(q, 0, y0 - 20, 0, y2 + 10); T.left = 0; T.width = W; l.forEach((z, i) => T.line(z, m, y0 + s * (0.90 + i * 1.06), { f, s, a: 'center', c: paint })); rule(q, m, y2 - 4, 250, paint); };
  for (const [y, w, h] of [[F, mw, 58], [H - F, vw, 50]]) { label(g, m, y, w, h); const q = g.createLinearGradient(0, y - h / 2, 0, y + h / 2); q.addColorStop(0, css(mix(col, [255, 235, 200], 0.10))); q.addColorStop(1, css(mix(col, [0, 0, 0], 0.34))); g.save(); g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 12 * scale; g.shadowOffsetY = 3 * scale; g.fillStyle = q; g.fill(); g.restore(); }
  const gold = gilded(W * scale, H * scale, q => {
    q.scale(scale, scale); const paint = goldInk(q, 0, 0, W, H); q.strokeStyle = paint; q.fillStyle = paint; q.lineWidth = 4.4; q.strokeRect(F - 6, F - 6, W - 2 * F + 12, H - 2 * F + 12); q.lineWidth = 1.8; q.strokeRect(F + 6, F + 6, W - 2 * F - 12, H - 2 * F - 12);
    for (const [x, y, a, b] of [[F + 14, F + 14, 1, 1], [W - F - 14, F + 14, -1, 1], [F + 14, H - F - 14, 1, -1], [W - F - 14, H - F - 14, -1, -1]]) corner(q, x, y, a, b);
    const T = new Type(q, { ink: '#fff' }); T.left = 0; T.width = W;
    for (const [y, w, h, x, z, tr] of [[F, mw, 58, month, 25, 7], [H - F, vw, 50, vol, 21, 6]]) { q.save(); label(q, m, y, w, h); q.globalCompositeOperation = 'destination-out'; q.fill(); q.globalCompositeOperation = 'source-over'; q.lineWidth = 3.2; q.strokeStyle = paint; q.stroke(); label(q, m, y, w - 12, h - 12, 9); q.lineWidth = 1.2; q.stroke(); q.restore(); T.line(x, m, y + z * 0.36, { f: 'caps', s: z, track: tr, a: 'center', c: goldInk(q, 0, y - 20, 0, y + 20), max: w - 40 }); }
    if (!bright) title(q);
  });
  g.drawImage(gold.ink, 0, 0, W, H); if (bright) g.drawImage(printed(W * scale, H * scale, q => { q.scale(scale, scale); title(q); }), 0, 0, W, H);
  return { map: c, gold: gold.mask };
}

/** The spine, `t` wide in the units of the room. */
export function spine(B, t, clothTile, { sealed = false, seal = null } = {}) {
  const H = 1212, W = Math.max(96, Math.round(t / CH * H)), c = canvas(W, H), g = c.getContext('2d'); g.fillStyle = B.cloth; g.fillRect(0, 0, W, H);
  if (clothTile) { g.globalCompositeOperation = 'overlay'; g.globalAlpha = 0.5; g.fillStyle = g.createPattern(clothTile, 'repeat'); g.fillRect(0, 0, W, H); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; }
  if (sealed) return { map: c, gold: null, w: W };
  const say = outside(B), gold = gilded(W, H, q => {
    const paint = goldInk(q, 0, 0, W, H); q.fillStyle = paint; q.strokeStyle = paint; const pad = W * 0.10;
    for (const y of [54, 62, 222, 230, H - 236, H - 228, H - 70, H - 62]) q.fillRect(0, y, W, y % 8 === 6 || y === 62 || y === 222 || y === H - 228 || y === H - 70 ? 2 : 4.5);
    const T = new Type(q, { ink: '#fff' });
    // the seal of the month at the head
    if (seal) { const s = Math.min(W - pad * 2, 116); q.drawImage(seal, W / 2 - s / 2, 142 - s / 2, s, s); }
    // the name along the back
    q.save(); q.translate(W / 2, H / 2 - 4); q.rotate(Math.PI / 2); T.left = 0; T.width = 0; const s = Math.min(76, W * 0.50), len = H - 236 - 230 - 56; T.line(B.en.toUpperCase(), 0, s * 0.35, { f: 'caps', s, a: 'center', c: goldInk(q, 0, -s / 2, 0, s / 2), max: len, track: s * 0.04 }); q.restore();
    T.left = 0; T.width = W; T.line(say.short, W / 2, H - 154, { f: 'caps', s: Math.min(34, W * 0.27), a: 'center', c: paint, max: W - pad * 2 }); T.line(String(B.y), W / 2, H - 108, { f: 'num', s: Math.min(34, W * 0.27), a: 'center', c: paint, max: W - pad * 2 });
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

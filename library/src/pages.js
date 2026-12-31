// The pages. Each one is drawn on 600 × 800, a double page on 1200 × 800.
import { Type, INK, PAPER, NEWS, W, H, soft, rgba } from './type.js';
import { breathe, dice, dye, css, hex, mix, mountains, drawMoon, glow, ink, noise1, fbm, speckle } from './paint.js';
import { moon, stamp, DAY } from './tally.js';
import { phaseName } from './words.js';

const TOP = 44, IN = 54, OUT = 46, WIDE = W - IN - OUT;

/** The things pages are made of: pictures, paper, words. */
export class Print {
  constructor({ words, spot, data, load, scene }) { Object.assign(this, { w: words, spot, data, scene }); this.pictures = new Map(); this.load = load; this.rtl = words.ar; }
  async art(name) {
    const k = 'art:' + name;
    if (!this.pictures.has(k)) this.pictures.set(k, this.load(`art/${this.data.style || 'painted'}/${name}.webp`).catch(() => null));
    return this.pictures.get(k);
  }
  /** The same picture as an old engraving: lines that swell where it is dark. */
  async engraving(name, size, o = {}) {
    const k = `ink:${name}:${size}`;
    if (!this.pictures.has(k)) this.pictures.set(k, (async () => { const i = await this.art(name); return i && await engrave(i, size, size, o); })());
    return this.pictures.get(k);
  }
  type(g, side, ink = INK) { const t = new Type(g, { rtl: this.rtl, ink }); t.left = side === 'l' ? OUT : IN; t.width = WIDE; t.side = side; return t; }
}

/** Turns a picture into lines, the way steel was once cut. */
export async function engrave(img, w, h, { lines = 3.1, cover = false, ink = [38, 30, 26], dark = 1 } = {}) {
  const S = 2, cw = Math.round(w * S), ch = Math.round(h * S), c = document.createElement('canvas'); c.width = cw; c.height = ch;
  const g = c.getContext('2d', { willReadFrequently: true }), k = (cover ? Math.max : Math.min)(cw / img.width, ch / img.height);
  g.imageSmoothingQuality = 'high'; g.drawImage(img, (cw - img.width * k) / 2, (ch - img.height * k) * (cover ? 0.62 : 0.5), img.width * k, img.height * k);
  const im = g.getImageData(0, 0, cw, ch), p = im.data, L = new Float32Array(cw * ch);
  let lo = 1, hi = 0;
  for (let i = 0; i < L.length; i++) { const a = p[i * 4 + 3] / 255, v = (p[i * 4] * 0.30 + p[i * 4 + 1] * 0.59 + p[i * 4 + 2] * 0.11) / 255; L[i] = 1 - a * (1 - v); if (a > 0.5) { if (v < lo) lo = v; if (v > hi) hi = v; } }
  const P = lines * S, C1 = Math.cos(0.62), S1 = Math.sin(0.62), C2 = Math.cos(-0.9), S2 = Math.sin(-0.9);
  for (let y = 0; y < ch; y++) { if (!(y & 7)) await breathe(); for (let x = 0; x < cw; x++) {
    const i = y * cw + x, a = p[i * 4 + 3]; if (!a) continue;
    let v = Math.max(0, Math.min(1, (L[i] - lo) / Math.max(0.2, hi - lo))); v = Math.pow(v, 0.80 * dark);
    // edges stay sharp
    const e = x > 0 && y > 0 ? Math.min(1, (Math.abs(L[i] - L[i - 1]) + Math.abs(L[i] - L[i - cw])) * 3.2) : 0;
    const bend = Math.sin(y / (17 * S)) * 1.5 + Math.sin(x / (23 * S)) * 1.5;
    const t1 = Math.abs((((x * S1 + y * C1 + bend) / P) % 1 + 1) % 1 - 0.5) * 2, w1 = (1 - v) * 1.12 - 0.05;
    let q = Math.max(0, Math.min(1, (w1 - t1) * P * 0.55 + 0.5));
    if (v < 0.52) { const t2 = Math.abs((((x * S2 + y * C2 + bend) / P) % 1 + 1) % 1 - 0.5) * 2, w2 = (0.52 - v) * 1.7; q = Math.max(q, Math.max(0, Math.min(1, (w2 - t2) * P * 0.55 + 0.5))); }
    q = Math.max(q * 0.94, e * 0.9);
    p[i * 4] = ink[0]; p[i * 4 + 1] = ink[1]; p[i * 4 + 2] = ink[2]; p[i * 4 + 3] = a * q;
  } }
  g.putImageData(im, 0, 0);
  return c;
}

/** The edges of a picture run out into the paper. */
function vignette(c) {
  const g = c.getContext('2d'), w = c.width, h = c.height; g.save(); g.globalCompositeOperation = 'destination-out';
  const e = (x0, y0, x1, y1) => { const k = g.createLinearGradient(x0, y0, x1, y1); k.addColorStop(0, 'rgba(0,0,0,1)'); k.addColorStop(0.35, 'rgba(0,0,0,.55)'); k.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = k; g.fillRect(0, 0, w, h); };
  e(0, 0, w * 0.17, 0); e(w, 0, w * 0.83, 0); e(0, 0, 0, h * 0.30); e(0, h, 0, h * 0.72); g.restore();
}

const ground = (g, c = PAPER, w = W) => { g.fillStyle = c; g.fillRect(0, 0, w, H); };
const running = (t, text, n) => {
  if (text) t.line(text.toUpperCase(), WIDE / 2, TOP + 9, { f: 'caps', s: 10.5, track: 2.4, a: 'center', c: soft(0.62) });
  if (n) { const left = t.side === 'l'; t.line(String(n), left !== t.rtl ? 0 : WIDE, H - 48, { f: 'num', s: 13, a: left !== t.rtl ? 'start' : 'end', c: soft(0.62) }); }
};
const kicker = (t, text, x, y, o = {}) => t.line(text.toUpperCase(), x, y, { f: 'caps', s: 11.5, track: 2.4, ...o });
/** A small ornament: a lozenge between two fading lines. */
const flower = (t, y, c, w = 120) => {
  const g = t.c, x = t.X(WIDE / 2); for (const s of [-1, 1]) { const k = g.createLinearGradient(x + s * 9, 0, x + s * w / 2, 0); k.addColorStop(0, c); k.addColorStop(1, rgba(INK, 0)); g.fillStyle = k; g.fillRect(Math.min(x + s * 9, x + s * w / 2), y - 0.6, w / 2 - 9, 1.2); }
  g.fillStyle = c; g.beginPath(); g.moveTo(x, y - 4.6); g.lineTo(x + 4.6, y); g.lineTo(x, y + 4.6); g.lineTo(x - 4.6, y); g.closePath(); g.fill();
};
/** A row: a name, something small in the middle, a number at the end, and a hair line below. */
const row = (t, y, name, value, { note = '', tall = 30, icon = null, dot = null, x = 0, w = WIDE, c } = {}) => {
  let q = x; const base = y + tall * 0.5 + 5;
  if (icon) { t.art(icon, x + 11, y + tall / 2, 23); q += 33; }
  if (dot) { t.c.fillStyle = dot; t.c.beginPath(); t.c.arc(t.X(x + 4.5), y + tall / 2, 4.5, 0, 7); t.c.fill(); q += 19; }
  const v = value ? t.measure(value, 'figure', 15) : 0, n = t.line(name, q, base, { s: 15, max: w - (q - x) - v - (note ? 84 : 14) });
  if (note) t.line(note, q + n + 7, base, { f: 'italic', s: 14, c: soft(0.6), max: w - (q - x) - n - v - 22 });
  if (value) t.line(value, x + w, base, { f: 'figure', s: 15, a: 'end', c });
  t.hair(x, y + tall - 1, w);
};
const shadow = (g, blur, y, a = 0.35) => { g.shadowColor = `rgba(50,30,14,${a})`; g.shadowBlur = blur; g.shadowOffsetY = y; };
const clear = g => { g.shadowColor = 'transparent'; g.shadowBlur = 0; g.shadowOffsetY = 0; };

export { TOP, IN, OUT, WIDE, ground, running, kicker, flower, row };

// MARK: the first pages

/** Inside the cover: a patterned paper, on the first side with the plate of its owner. */
export const endpaper = (P, B, plate) => ({
  id: plate ? 'plate' : 'end', bare: true,
  async draw(g, side) {
    const t = P.type(g, side), c = hex(B.cloth), dark = c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11 < 130, base = mix(c, dark ? [16, 14, 20] : [255, 250, 240], 0.16); ground(g, css(base));
    const names = ['skull', 'pills', 'bacteria', 'heart', 'lungs', 'dna', 'brain', 'microscope', 'stethoscope', 'flask'];
    const cuts = await Promise.all(names.map(n => P.engraving(n, 42, { lines: 2.0, ink: dark ? [240, 222, 184] : [60, 40, 30] })));
    const x0 = side === 'l' ? 0 : W;            // the pattern runs on over the fold
    g.globalAlpha = 0.40;
    for (let y = -1; y < 13; y++) for (let x = -1; x < 10; x++) { const X = x * 75 + (y % 2 ? 37 : 0) - x0 % 75, i = cuts[Math.abs((x + (side === 'l' ? 0 : 8)) * 3 + y * 7) % cuts.length]; if (i) g.drawImage(i, X - 21, y * 68 - 6, 42, 42); }
    g.globalAlpha = 1;
    if (!plate) return;
    const w = 330, h = 320, x = (W - w) / 2, y = 226; shadow(g, 14, 4); g.fillStyle = '#fbf6ea'; g.fillRect(x, y, w, h); clear(g);
    g.strokeStyle = INK; g.lineWidth = 1.6; g.strokeRect(x + 10, y + 10, w - 20, h - 20); g.lineWidth = 0.7; g.strokeRect(x + 15, y + 15, w - 30, h - 30);
    const m = WIDE / 2 + (side === 'l' ? 4 : -4) * (t.rtl ? -1 : 1);
    t.line(P.w.t('EX LIBRIS', 'من كتب'), m, y + 50, { f: 'caps', s: 13, track: 4, a: 'center' });
    t.art(await P.engraving(B.seal, 128, { lines: 2.5 }), m, y + 126, 128);
    if (P.data.name) t.line(P.data.name, m, y + 232, { f: 'title', s: 29, a: 'center', max: w - 60 });
    t.line(`${P.w.volumeNo(B.volume)}`, m, y + 262, { f: 'italic', s: 15, a: 'center', c: soft(0.7) });
    t.rule(m - 22, y + 281, 44, 1, P.spot);
  },
});

/** The picture of the cover once more, cut in steel. */
export const frontispiece = (P, B) => ({
  id: 'front', async draw(g, side) {
    ground(g); const t = P.type(g, side), img = B.picture && await P.load(B.picture).catch(() => null), x = 62, y = 78, w = W - 124, h = 560;
    if (img) { const c = await engrave(img, w, h, { cover: true, lines: 2.7 }); g.drawImage(c, x, y, w, h); g.strokeStyle = INK; g.lineWidth = 1.2; g.strokeRect(x - 7, y - 7, w + 14, h + 14); g.lineWidth = 0.6; g.strokeRect(x - 11, y - 11, w + 22, h + 22); }
    t.block(B.line, 40, 672, WIDE - 80, { f: 'italic', s: 17, a: 'center', most: 3, c: soft(0.85) });
  },
});

export const title = (P, B) => ({
  id: 'title', async draw(g, side) {
    ground(g); const t = P.type(g, side), m = WIDE / 2, w = P.w;
    kicker(t, w.volumeNo(B.volume), m, 116, { a: 'center', c: P.spot, s: 13, track: 4 });
    const n = B.name.length, s = n > 22 ? 48 : n > 16 ? 55 : 64;
    const h = t.block(B.name, 0, 158, WIDE, { f: 'title', s, lead: 1.10, a: 'center', most: 3 });
    flower(t, 158 + h + 52, P.spot, 180);
    t.art(await P.engraving(B.seal, 190, { lines: 2.6 }), m, 496, 190);
    t.line(B.month, m, 660, { f: 'caps', s: 19, track: 5, a: 'center' });
    if (P.data.name) t.line(w.t('the days of ', 'أيام ') + P.data.name, m, 690, { f: 'italic', s: 17, a: 'center', c: soft(0.75) });
  },
});

/** What the book holds, and what it does not hold yet. */
export const contents = (P, B) => ({
  id: 'contents', async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w;
    t.line(w.t('Contents', 'المحتويات'), 0, 118, { f: 'title', s: 40 });
    t.rule(0, 140, WIDE, 1.2); t.rule(0, 143, WIDE, 0.6);
    let y = 164; B.rows = [];
    for (const c of B.chapters) {
      const open = c.open, k = open ? 1 : 0.42;
      t.line(t.rtl ? String(c.n) : w.roman[c.n], 4, y + 27, { f: 'num', s: 26, c: open ? P.spot : soft(0.35) });
      const h = t.block(open ? c.title : w.t('not yet written', 'لم يُكتب بعد'), 58, y + 4, WIDE - 58 - 62, { f: open ? 'bold' : 'italic', s: 17, lead: 1.32, most: 2, c: soft(open ? 0.95 : 0.45) });
      t.line(w.range(c.start, c.end), 58, y + h + 22, { f: 'italic', s: 14, c: soft(0.62 * k + 0.1) });
      if (open) { t.line(String(c.page), WIDE, y + 27, { f: 'num', s: 17, a: 'end' }); }
      if (open && !c.r.empty) t.line(w.dur(c.r.sec), WIDE, y + h + 22, { f: 'figure', s: 14, a: 'end', c: soft(0.7) });
      if (open) B.rows.push({ y: y - 9, h: Math.max(72, h + 50), to: c.first });
      y += Math.max(72, h + 50); t.hair(0, y - 9, WIDE);
    }
    if (B.read && B.read.any) { const p = B.folio('reading'); t.line(w.t('The books I read', 'الكتب التي قرأتها'), 58, y + 24, { f: 'bold', s: 17 }); t.line(String(p), WIDE, y + 24, { f: 'num', s: 17, a: 'end' }); B.rows.push({ y: y - 9, h: 46, to: p }); y += 46; t.hair(0, y - 9, WIDE); }
    if (B.over) { t.line(w.t('The last pages', 'الصفحات الأخيرة'), 58, y + 24, { f: 'bold', s: 17 }); t.line(String(B.lastPage), WIDE, y + 24, { f: 'num', s: 17, a: 'end' }); }
    else t.block(w.t('This book is being written. Every day adds a line, every week a chapter.', 'هذا الكتاب ما زال يُكتب. كل يوم يضيف سطرًا، وكل أسبوع فصلًا.'), 58, y + 12, WIDE - 116, { f: 'italic', s: 15, c: soft(0.6) });
    running(t, '', B.folio('contents'));
  },
});

/** The month as a page of moons: each day its own, filled with ink as it was filled with work. */
export const almanac = (P, B) => ({
  id: 'almanac', async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = B.r, first = (B.start.getDay() + 6) % 7, cw = WIDE / 7, top = Math.max(3 * 3600, ...r.days.map(d => d.sec)), deep = mix(hex(B.cloth), [30, 40, 90], 0.25);
    t.line(B.monthOnly, WIDE / 2, 116, { f: 'title', s: 40, a: 'center' }); t.line(w.t('the moon of every night, and the hours of every day', 'قمر كل ليلة، وساعات كل يوم'), WIDE / 2, 143, { f: 'italic', s: 15, a: 'center', c: soft(0.66) });
    for (let i = 0; i < 7; i++) t.line(w.wd(new Date(2026, 5, 1 + i)), cw * (i + 0.5), 182, { f: 'italic', s: 13, a: 'center', c: soft(0.6) });
    t.hair(0, 192, WIDE);
    const rows = Math.ceil((first + r.days.length) / 7), rh = Math.min(94, 470 / rows);
    r.days.forEach((d, i) => {
      const k = first + i, x = t.X(cw * (k % 7 + 0.5)), y = 200 + rh * Math.floor(k / 7), past = +d.date <= B.now, q = d.sec / top;
      if (past && d.sec >= 60) { wash(g, x, y + 34, 13 + 10.5 * Math.sqrt(q), deep, 0.16 + 0.66 * Math.pow(q, 0.8), B.key + i); }
      drawMoon(g, x, y + 34, 10.5, +d.date + DAY * 0.8, { light: [250, 243, 224], dark: [58, 48, 44], seed: i });
      g.strokeStyle = soft(0.5); g.lineWidth = 0.8; g.beginPath(); g.arc(x, y + 34, 10.9, 0, 7); g.stroke();
      t.line(String(i + 1), cw * (k % 7 + 0.5) - cw * 0.47, y + 15, { f: 'num', s: 12.5, c: soft(past ? 0.85 : 0.38) });
      if (past && d.sec >= 60) t.line(w.dur(d.sec), cw * (k % 7 + 0.5), y + rh - 17, { f: 'figure', s: 12.5, a: 'center', max: cw - 6 });
    });
    const y = 706; t.hair(0, y - 22, WIDE);
    t.line(w.t(`${w.dur(r.sec)} on ${w.days(r.studied)}`, `${w.dur(r.sec)} في ${w.days(r.studied)}`), WIDE / 2, y, { f: 'sub', s: 18, a: 'center' });
    running(t, '', B.folio('almanac'));
  },
});
/** A drop of ink on paper: pale in the middle, darker where it dried. */
function wash(g, x, y, r, c, a, seed) {
  const n = noise1('wash' + seed), p = []; for (let i = 0; i < 48; i++) { const u = i / 48 * Math.PI * 2, k = r * (0.95 + (n(4 + Math.cos(u) * 1.6 + Math.sin(u) * 1.1) - 0.5) * 0.20); p.push([x + Math.cos(u) * k, y + Math.sin(u) * k]); }
  g.save(); g.beginPath(); p.forEach(([u, v], i) => i ? g.lineTo(u, v) : g.moveTo(u, v)); g.closePath(); g.clip();
  const k = g.createRadialGradient(x - r * 0.15, y - r * 0.2, r * 0.2, x, y, r * 1.02); k.addColorStop(0, css(c, a * 0.62)); k.addColorStop(0.72, css(c, a * 0.78)); k.addColorStop(0.93, css(c, a)); k.addColorStop(1, css(c, Math.min(1, a * 1.25))); g.fillStyle = k; g.fillRect(x - r * 1.2, y - r * 1.2, r * 2.4, r * 2.4); g.restore();
}

/** The sky of the month: every sitting a star. Around it the hours of the day, outwards the days. */
export const sky = (P, B) => ({
  id: 'sky', double: true, async draw(g) {
    const w = P.w, r = B.r, d = dice(B.key + 'sky'), c = hex(B.cloth), deep = mix(mix(c, [8, 12, 34], 0.72), [6, 9, 26], 0.35), cx = 600, cy = 412, R = 330, r0 = 34;
    const k = g.createRadialGradient(cx, cy, 40, cx, cy, 760); k.addColorStop(0, css(mix(deep, [60, 76, 138], 0.34))); k.addColorStop(0.55, css(deep)); k.addColorStop(1, css(mix(deep, [0, 0, 0], 0.45))); g.fillStyle = k; g.fillRect(0, 0, 1200, H);
    // the milky way
    for (let i = 0; i < 1500; i++) { const u = d() * 1500 - 150, v = (d() + d() + d() - 1.5) * 170, x = u, y = 120 + u * 0.42 + v; g.fillStyle = `rgba(226,232,255,${0.05 + d() * d() * 0.34})`; g.beginPath(); g.arc(x, y, 0.3 + d() * d() * 1.0, 0, 7); g.fill(); }
    for (let i = 0; i < 26; i++) { const u = d() * 1300 - 50; glow(g, u, 120 + u * 0.42 + (d() - 0.5) * 110, 80 + d() * 130, mix([150, 160, 230], c, 0.3), 0.055); }
    const gold = a => `rgba(240,216,160,${a})`, ang = h => (h / 24) * Math.PI * 2 - Math.PI / 2, rad = i => r0 + (R - r0) * (i + 0.5) / r.days.length;
    g.lineWidth = 0.8;
    r.days.forEach((x, i) => { const week = (x.date.getDay() + 6) % 7 === 6; g.strokeStyle = gold(week ? 0.30 : 0.10); g.lineWidth = week ? 1 : 0.6; g.beginPath(); g.arc(cx, cy, r0 + (R - r0) * (i + 1) / r.days.length, 0, 7); g.stroke(); });
    for (let h = 0; h < 24; h++) { const a = ang(h), big = h % 6 === 0; g.strokeStyle = gold(big ? 0.34 : 0.12); g.lineWidth = 0.7; g.beginPath(); g.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0); g.lineTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); g.stroke(); }
    // the rim
    g.strokeStyle = gold(0.85); g.lineWidth = 1.6; g.beginPath(); g.arc(cx, cy, R + 4, 0, 7); g.stroke(); g.lineWidth = 0.8; g.beginPath(); g.arc(cx, cy, R + 34, 0, 7); g.stroke(); g.beginPath(); g.arc(cx, cy, R + 38, 0, 7); g.stroke();
    for (let m = 0; m < 96; m++) { const a = ang(m / 4), l = m % 4 ? 5 : 10; g.strokeStyle = gold(m % 4 ? 0.4 : 0.8); g.beginPath(); g.moveTo(cx + Math.cos(a) * (R + 4), cy + Math.sin(a) * (R + 4)); g.lineTo(cx + Math.cos(a) * (R + 4 + l), cy + Math.sin(a) * (R + 4 + l)); g.stroke(); }
    for (let h = 0; h < 24; h += 1) { const a = ang(h); g.save(); g.translate(cx + Math.cos(a) * (R + 23), cy + Math.sin(a) * (R + 23)); g.rotate(a + Math.PI / 2); g.fillStyle = gold(h % 3 ? 0.55 : 0.98); g.font = `${h % 3 ? 9 : 13}px SPFraunces`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.direction = 'ltr'; g.fillText(String(h), 0, 0.5); g.restore(); }
    // the stars, and the figures they make
    const stars = r.sittings.map(s => { const t = new Date((s.start + s.end) / 2), i = Math.floor((new Date(t).setHours(0, 0, 0, 0) - +B.start) / DAY + 0.5), a = ang(t.getHours() + t.getMinutes() / 60), q = rad(Math.max(0, Math.min(r.days.length - 1, i))); return { i, x: cx + Math.cos(a) * q, y: cy + Math.sin(a) * q, sec: s.sec, c: s.subject.color, t: +t }; });
    const top = Math.max(3600, ...stars.map(s => s.sec));
    g.strokeStyle = gold(0.62); g.lineWidth = 1; for (let i = 1; i < stars.length; i++) { const a = stars[i - 1], b = stars[i]; if (a.i !== b.i) continue; const l = Math.hypot(b.x - a.x, b.y - a.y); if (l < 12) continue; const u = (b.x - a.x) / l, v = (b.y - a.y) / l; g.beginPath(); g.moveTo(a.x + u * 6, a.y + v * 6); g.lineTo(b.x - u * 6, b.y - v * 6); g.stroke(); }
    for (const s of stars) { const q = Math.sqrt(s.sec / top), z = 2.2 + 6.2 * q, col = mix(hex(s.c), [255, 255, 255], 0.36); glow(g, s.x, s.y, 9 + 26 * q, col, 0.62); star(g, s.x, s.y, z, css(mix(col, [255, 255, 255], 0.62))); }
    // the middle: the moon of its longest night
    const best = r.best; glow(g, cx, cy, 60, [240, 224, 180], 0.35); drawMoon(g, cx, cy, 22, best ? +best.date + DAY * 0.8 : +B.start, { light: [250, 240, 214], dark: mix(deep, [70, 80, 130], 0.35) });
    // words
    const L = new Type(g, { rtl: P.rtl, ink: gold(1) }); L.left = 40; L.width = 1120;
    const nameW = 210, tt = w.t(`The sky of ${B.monthOnly}`, `سماء ${B.monthOnly}`);
    L.block(tt, 0, 44, nameW, { f: 'title', s: 34, lead: 1.12, most: 3 });
    L.block(w.t('Every star is one sitting: the larger, the longer. Around the circle run the hours of the day, and from the middle outwards the days of the month.', 'كل نجمة جلسة، وكلما طالت كبرت. حول الدائرة ساعات اليوم، ومن المركز إلى الخارج أيام الشهر.'), 0, 610, 190, { f: 'italic', s: 13.5, lead: 1.42, c: gold(0.8), most: 9 });
    let y = 640; const x = 1120;
    for (const s of r.subjects.slice(0, 6)) { const q = L.X(x - 5); glow(g, q, y - 4, 12, hex(s.color), 0.8); star(g, q, y - 4, 4.4, css(mix(hex(s.color), [255, 255, 255], 0.55))); L.line(s.name, x - 18, y, { s: 14, a: 'end', c: gold(0.95), max: 190 }); y += 21; }
    if (stars.length) L.block(w.t(`${w.cap(w.say(stars.length))} ${stars.length === 1 ? 'star' : 'stars'}${B.over ? '' : ' so far'}`, `${stars.length} ${stars.length > 10 || stars.length < 3 ? 'نجمة' : 'نجوم'}${B.over ? '' : ' حتى الآن'}`), x - 200, 44, 200, { f: 'sub', s: 20, a: 'end', c: gold(0.95), most: 2 });
    speckle(g, 1200, H, 0.35);
  },
});
function star(g, x, y, s, c) { g.fillStyle = c; g.beginPath(); for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4 - Math.PI / 2, k = i % 2 ? s * 0.30 : s * (i % 4 ? 0.82 : 1.15); g.lineTo(x + Math.cos(a) * k, y + Math.sin(a) * k); } g.closePath(); g.fill(); g.beginPath(); g.arc(x, y, s * 0.36, 0, 7); g.fill(); }

// MARK: a chapter

export const opener = (P, B, c) => ({
  id: `c${c.n}`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, m = WIDE / 2, seal = c.seal;
    // a painting of its own: printed onto the paper, with the name of the chapter under it
    const painted = await P.load(`plates/${B.key}-${c.n}.webp`).catch(() => null);
    if (painted) {
      const k = Math.min((WIDE - 12) / painted.width, 480 / painted.height), pw = painted.width * k, ph = painted.height * k; t.line(w.chapterNo(c.n).toUpperCase(), m, 62, { f: 'caps', s: 15, track: 6, a: 'center', c: P.spot }); g.save(); g.globalCompositeOperation = 'multiply'; g.drawImage(painted, t.X(m) - pw / 2, 82 + (480 - ph) / 2, pw, ph); g.restore();
      const h = t.block(c.title, 24, 590, WIDE - 48, { f: 'title', s: 32, lead: 1.18, a: 'center', most: 2 }), n = c.r.days.length, step = Math.min(50, 340 / n), y = Math.max(712, 590 + h + 48);
      t.line(w.range(c.start, c.end), m, 590 + h + 20, { f: 'italic', s: 16.5, a: 'center', c: soft(0.72) });
      c.r.days.forEach((d, i) => { const x = t.X(m + (i - (n - 1) / 2) * step); drawMoon(g, x, y, 9, +d.date + DAY * 0.8, { light: [252, 246, 230], dark: [70, 58, 52], seed: i }); g.strokeStyle = soft(0.45); g.lineWidth = 0.8; g.beginPath(); g.arc(x, y, 9.4, 0, 7); g.stroke(); });
      return running(t, '', B.folio(`c${c.n}`));
    }
    t.line(w.chapterNo(c.n).toUpperCase(), m, 120, { f: 'caps', s: 17, track: 6, a: 'center', c: P.spot });
    flower(t, 146, P.spot, 200);
    t.art(await P.engraving(seal, 236, { lines: 2.9 }), m, 292, 236);
    const h = t.block(c.title, 24, 440, WIDE - 48, { f: 'title', s: 34, lead: 1.20, a: 'center', most: 4 });
    t.line(w.range(c.start, c.end), m, 440 + h + 34, { f: 'italic', s: 18, a: 'center', c: soft(0.72) });
    // the nights of this week
    const n = c.r.days.length, step = Math.min(58, 380 / n);
    c.r.days.forEach((d, i) => { const x = t.X(m + (i - (n - 1) / 2) * step); drawMoon(g, x, 676, 12, +d.date + DAY * 0.8, { light: [252, 246, 230], dark: [70, 58, 52], seed: i }); g.strokeStyle = soft(0.45); g.lineWidth = 0.8; g.beginPath(); g.arc(x, 676, 12.4, 0, 7); g.stroke(); t.line(String(d.date.getDate()), m + (i - (n - 1) / 2) * step, 708, { f: 'num', s: 12, a: 'center', c: soft(0.65) }); });
    running(t, '', B.folio(`c${c.n}`));
  },
});

export const story = (P, B, c) => ({
  id: `c${c.n}-story`, async draw(g, side) {
    ground(g); const t = P.type(g, side), text = P.w.story(c.r, c.prev, c.n, B.key + c.n);
    running(t, B.name, B.folio(`c${c.n}-story`));
    let s = 19.5; while (s > 13 && t.columns(text, 0, 0, WIDE, { s, lead: 1.60, draw: false }) > 610) s -= 0.5;
    const h = t.columns(text, 0, 92, WIDE, { s, lead: 1.60, cap: true, capc: P.spot, rule: false }), y = 92 + h, left = 728 - y;
    if (left > 150 && P.scene) {                  // what is left becomes a view out of the window
      const ph = Math.min(230, left - 44), img = await P.load(P.scene(c)).catch(() => null);
      if (img) { const e = await engrave(img, WIDE, ph, { cover: true, lines: 2.7 }), x = t.X(t.rtl ? WIDE : 0); vignette(e); g.drawImage(e, x, y + 30, WIDE, ph); }
    } else if (left > 50) flower(t, y + 34, P.spot, 130);
  },
});

/** Seven days, seven mountains. */
export const range = (P, B, c) => ({
  id: `c${c.n}-range`, double: true, slow: true, async draw(g, side, rest) {
    const w = P.w, r = c.r, scale = P.fine ? 1.6 : 1.3, m = await mountains(g, r, { seed: B.key + 'w' + c.n, rtl: P.rtl, scale, rest }), light = css(mix(m.light, [255, 250, 238], 0.7));
    const t = new Type(g, { rtl: P.rtl, ink: light }); t.left = 0; t.width = 1200; g.shadowColor = 'rgba(8,10,24,.55)'; g.shadowBlur = 9;
    t.block(r.days.length > 1 ? w.t(`${w.cap(w.say(r.days.length))} days, ${w.say(r.days.length)} mountains`, `${w.days(r.days.length)}، ${r.days.length === 7 ? 'سبعة جبال' : r.days.length > 2 ? w.num(r.days.length) + ' جبال' : 'جبلان'}`) : w.t('One day, one mountain', 'يوم واحد، جبل واحد'), 50, 40, 400, { f: 'title', s: 38, lead: 1.12, most: 2 });
    t.block(w.t('As high as the hours, layered with the subjects. Every tree is a sitting, every fire a cup.', 'ارتفاعها بقدر الساعات، وطبقاتها المواد. كل شجرة جلسة، وكل نار كوب.'), 50, 134, 360, { f: 'italic', s: 15.5, lead: 1.4, c: light, most: 3 });
    r.days.forEach((d, i) => { const s = m.spots[i], x = P.rtl ? 1200 - s.x : s.x; g.shadowBlur = 7; t.line(w.weekday(d.date), x, 777, { s: 15, a: 'center', max: 150, c: light }); if (d.sec >= 60) { if (s.best) return; t.line(w.dur(d.sec), x, s.top - 13, { f: 'figure', s: 15, a: 'center', c: light }); } });
    const b = m.spots.findIndex(s => s.best); if (b >= 0) { const s = m.spots[b], x = P.rtl ? 1200 - s.x : s.x; t.line(w.dur(r.days[b].sec), x, s.top - 50, { f: 'figure', s: 23, a: 'center', c: light }); }
    clear(g);
  },
});

/** The front page. */
export const news = (P, B, c, press) => ({
  id: `c${c.n}-news`, paper: 'news', async draw(g, side) {
    ground(g, NEWS); const t = P.type(g, side), w = P.w, r = c.r, img = P.scene && await P.load(P.scene(c)).catch(() => null);
    const out = new Date(Math.min(+c.end, B.now));
    t.line(press.issue, 0, 56, { f: 'italic', s: 12.5 }); t.line(w.full(out), WIDE / 2, 56, { f: 'italic', s: 12.5, a: 'center' }); t.line(press.price, WIDE, 56, { f: 'italic', s: 12.5, a: 'end' });
    t.rule(0, 64, WIDE, 1); t.line(press.title, WIDE / 2, t.rtl ? 113 : 114, { f: 'mast', s: 58, a: 'center', max: WIDE - 10 });
    t.rule(0, 128, WIDE, 1); t.line(press.motto, WIDE / 2, 143, { f: 'italic', s: 12.5, a: 'center' }); t.rule(0, 150, WIDE, 1); t.rule(0, 153, WIDE, 2);
    let y = 166; y += t.block(press.head, 0, y, WIDE, { f: 'head', s: 44, lead: 1.06, most: 2 }) + 6;
    y += t.block(press.sub, 0, y, WIDE, { f: 'sub', s: 17, lead: 1.35, most: 2 }) + 8;
    const step = 15 * 1.42, body = t.columns(press.lead, 0, 0, WIDE, { s: 15, cols: 2, cap: true, draw: false }), ph = Math.max(120, Math.min(350, 742 - y - body - 32));
    if (img) { const e = await engrave(img, WIDE, ph, { cover: true, lines: 2.6 }), x = t.X(t.rtl ? WIDE : 0); g.drawImage(e, x, y, WIDE, ph); g.strokeStyle = INK; g.lineWidth = 1; g.strokeRect(x, y, WIDE, ph); }
    y += ph + 5; t.line(press.caption, 0, y + 11, { f: 'italic', s: 12, c: soft(0.7) }); y += 22;
    t.columns(press.lead, 0, y, WIDE, { s: 15, cols: 2, cap: true, most: 742 - y });
  },
});
export const news2 = (P, B, c, press) => ({
  id: `c${c.n}-news2`, paper: 'news', async draw(g, side) {
    ground(g, NEWS); const t = P.type(g, side), w = P.w, r = c.r, col = 238, x2 = WIDE - 206;
    t.line(press.title, 0, 56, { f: 'italic', s: 12.5 }); t.line(w.dayMonth(new Date(Math.min(+c.end, B.now))), WIDE / 2, 56, { f: 'italic', s: 12.5, a: 'center' }); t.line(w.t('Page 2', 'صفحة 2'), WIDE, 56, { f: 'italic', s: 12.5, a: 'end' }); t.rule(0, 64, WIDE, 1);
    let y = 80;
    if (press.h2) { y += t.block(press.h2, 0, y, 258, { f: 'head', s: 27, lead: 1.08, most: 2 }) + 6; y += t.columns(press.t2, 0, y, 258, { s: 14.5 }) + 12; }
    t.rule(0, y, 258, 2); kicker(t, press.table, 129, y + 20, { a: 'center', s: 10.5, track: 2 }); y += 28; t.hair(0, y, 258);
    r.subjects.slice(0, 6).forEach((s, i) => { t.line(String(i + 1), 0, y + 18, { f: 'num', s: 13 }); const v = w.dur(s.sec), vw = t.measure(v, 'figure', 14); t.line(s.name, 18, y + 18, { s: 14.5, max: 258 - 26 - vw }); t.line(v, 258, y + 18, { f: 'figure', s: 14, a: 'end' }); y += 25; t.hair(0, y, 258); });
    t.rule(0, y + 1, 258, 1.2);
    // beside it: the bird of the hours
    let q = 76; t.art(await P.engraving({ owl: 'owl', rooster: 'rooster', sun: 'sun', moon: 'lantern' }[r.bird], 108, { lines: 2.4 }), x2 + 103, q + 54, 108); q += 116;
    q += t.block(press.h3, x2, q, 206, { f: 'head', s: 23, lead: 1.10, most: 2 }) + 5; q += t.columns(press.t3, x2, q, 206, { s: 14.5 });
    const low = Math.max(y, q) + 16; g.fillStyle = soft(0.35); g.fillRect(t.X(272) - 0.5, 78, 1, low - 92);
    t.rule(0, low, WIDE, 1); t.rule(0, low + 3, WIDE, 2);
    let a = low + 16, b = a;
    if (press.h4) { a += t.block(press.h4, 0, a, col, { f: 'head', s: 24, lead: 1.10, most: 2 }) + 5; a += t.columns(press.t4, 0, a, col, { s: 14.5 }); }
    if (press.h5) { const x = WIDE - col; b += t.block(press.h5, x, b, col, { f: 'head', s: 24, lead: 1.10, most: 2 }) + 5; b += t.columns(press.t5, x, b, col, { s: 14.5 }); }
    const end = Math.max(a, b); g.fillStyle = soft(0.35); g.fillRect(t.X(WIDE / 2) - 0.5, low + 18, 1, end - low - 18);
    // the sky, and the small ads
    const boxH = 172, by = Math.max(end + 16, 742 - boxH); if (by + boxH > 756) return;
    const night = +c.end - DAY * 0.2, p = moon(night), sw = 132;
    t.box(0, by, sw, boxH, 1); kicker(t, press.sky, sw / 2, by + 21, { a: 'center', s: 10.5, track: 2 }); drawMoon(g, t.X(sw / 2), by + 82, 41, night, { light: [250, 243, 224], dark: [52, 44, 42] }); g.strokeStyle = INK; g.lineWidth = 1; g.beginPath(); g.arc(t.X(sw / 2), by + 82, 41.5, 0, 7); g.stroke(); t.line(phaseName(p, w.ar), sw / 2, by + 145, { f: 'italic', s: 13.5, a: 'center', max: sw - 12 });
    const ax = sw + 14, aw = WIDE - ax; t.box(ax, by, aw, boxH, 1); kicker(t, press.adsTitle, ax + aw / 2, by + 21, { a: 'center', s: 10.5, track: 2 });
    press.ads.forEach(([h, s], i) => { const cx = ax + 13 + (i % 2) * (aw / 2), cy = by + 32 + Math.floor(i / 2) * 70, hw = t.line(h, cx, cy + 14, { f: 'bold', s: 13 }); t.block(s, cx, cy + (t.rtl ? 23 : 18), aw / 2 - 22, { s: 12.5, lead: 1.30, most: 3 }); });
  },
});

/** Its hours, as large as they were. */
export const figure = (P, B, c) => ({
  id: `c${c.n}-hours`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, m = WIDE / 2, h = Math.floor(Math.round(r.sec / 60) / 60), min = Math.round(r.sec / 60) % 60, big = h || min;
    running(t, w.t('The number', 'الرقم'), B.folio(`c${c.n}-hours`));
    kicker(t, w.t(`In ${w.days(r.days.length)} you studied`, `خلال ${w.days(r.days.length)} درست`), m, 148, { a: 'center', c: P.spot });
    t.line(String(big), m, 376, { f: 'num', s: big > 99 ? 210 : 258, a: 'center', track: -6 });
    t.line(h ? (min ? w.t(`${h === 1 ? 'hour' : 'hours'} and ${w.minutes(min)}`, `${h > 2 && h < 11 ? 'ساعات' : 'ساعة'} و${w.minutes(min)}`) : w.t(h === 1 ? 'hour' : 'hours', h > 2 && h < 11 ? 'ساعات' : 'ساعة')) : w.t(min === 1 ? 'minute' : 'minutes', 'دقيقة'), m, 436, { f: 'italic', s: 34, a: 'center', max: WIDE });
    flower(t, 470, P.spot, 130);
    const l = [];
    if (c.prev && !c.prev.empty && r.over && c.prev.days.length === r.days.length) { const k = r.sec - c.prev.sec; l.push(Math.abs(k) < 300 ? w.t('As much as in the chapter before.', 'بقدر الفصل السابق.') : k > 0 ? w.t(`${w.dur(k)} more than in the chapter before.`, `أكثر من الفصل السابق بـ ${w.dur(k)}.`) : w.t(`${w.dur(-k)} less than in the chapter before.`, `أقل من الفصل السابق بـ ${w.dur(-k)}.`)); }
    l.push(w.t(`Your heart beat about ${w.num(Math.round(r.sec / 60 * 70 / 1000) * 1000)} times meanwhile.`, `نبض قلبك خلالها حوالي ${w.num(Math.round(r.sec / 60 * 70 / 1000) * 1000)} مرة.`));
    l.forEach((s, i) => t.line(s, m, 512 + i * 26, { s: 17, a: 'center', c: soft(i ? 0.66 : 1), max: WIDE }));
    const cells = [[w.num(r.sittings.length), w.t(r.sittings.length === 1 ? 'sitting' : 'sittings', 'جلسات')], r.slides ? [w.num(r.slides), w.t('slides', 'سلايد')] : [w.dur(r.longest.sec), w.t('the longest', 'الأطول')], [w.t(`${r.studied} of ${r.days.length}`, `${r.studied} من ${r.days.length}`), w.t('days', 'أيام')], [w.dur(r.perDay), w.t('a day', 'في اليوم')]];
    const y = 628, cw = WIDE / 4; t.hair(0, y, WIDE); t.hair(0, y + 76, WIDE);
    cells.forEach(([a, b], i) => { if (i) { g.fillStyle = soft(0.22); g.fillRect(t.X(cw * i), y, 1, 76); } t.line(a, cw * (i + 0.5), y + 37, { f: 'figure', s: 24, a: 'center', max: cw - 12 }); t.line(b, cw * (i + 0.5), y + 59, { f: 'italic', s: 14, a: 'center', c: soft(0.66), max: cw - 8 }); });
  },
});

/** The best day, torn off the wall. */
export const bestDay = (P, B, c) => ({
  id: `c${c.n}-best`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, d = r.best, m = WIDE / 2;
    running(t, w.t('The best day', 'أفضل يوم'), B.folio(`c${c.n}-best`));
    const cw = 262, ch = 282; g.save(); g.translate(t.X(m), 236); g.rotate(-0.030);
    shadow(g, 20, 8, 0.36); g.fillStyle = '#fdfaf2'; g.fillRect(-cw / 2, -ch / 2, cw, ch); clear(g);
    for (let i = 3; i > 0; i--) { g.fillStyle = `rgba(60,40,20,${0.10})`; g.fillRect(-cw / 2 + 2, ch / 2 + (i - 1) * 2, cw - 4, 1); }
    g.fillStyle = P.spot; g.fillRect(-cw / 2, -ch / 2, cw, 58); const q = P.type(g, side); q.left = -WIDE / 2; q.width = WIDE;
    for (let i = 0; i < 5; i++) { g.fillStyle = 'rgba(30,14,8,.8)'; g.beginPath(); g.arc(-cw / 2 + cw * (i + 0.5) / 5, -ch / 2 + 9, 3.3, 0, 7); g.fill(); }
    q.line(w.monthName(d.date).toUpperCase(), m, -ch / 2 + 41, { f: 'caps', s: 20, track: 4, a: 'center', c: '#fdf6e8', max: cw - 30 });
    q.line(String(d.date.getDate()), m, 74, { f: 'num', s: 158, a: 'center', track: -4 }); q.line(w.weekday(d.date), m, 116, { f: 'italic', s: 25, a: 'center', c: soft(0.8) }); g.restore();
    t.line(w.dur(d.sec), m, 454, { f: 'figure', s: 48, a: 'center', c: P.spot });
    const s = d.sittings; t.line(s.length ? w.t(`from ${w.time(s[0].start)} until ${w.time(s[s.length - 1].end)}, in ${w.sittings(s.length)}`, `من ${w.time(s[0].start)} حتى ${w.time(s[s.length - 1].end)}، في ${w.sittings(s.length)}`) : '', m, 482, { f: 'italic', s: 16, a: 'center', c: soft(0.72) });
    // what lay on the desk
    const by = new Map(); for (const o of s) for (const x of o.parts) for (const f of x.f && x.f.length ? x.f : [['', x.t]]) { const sub = r.subjects.find(z => z.id === x.s), name = f[0] || (sub ? sub.name : ''), k = name + x.s, e = by.get(k) || { name, sub, sec: 0, file: !!f[0] }; e.sec += f[1]; by.set(k, e); }
    const l = [...by.values()].sort((a, b) => b.sec - a.sec).slice(0, 5); let y = 510; t.hair(0, y, WIDE);
    for (const e of l) { row(t, y, e.name, w.dur(e.sec), { tall: 40, note: e.file && e.sub ? e.sub.name : '', icon: e.sub && await P.art(e.sub.icon) }); y += 40; }
  },
});

/** The subject that took the most, as a plate in an old atlas. */
export const plate = (P, B, c, before) => ({
  id: `c${c.n}-plate`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, s = r.subjects[0], m = WIDE / 2;
    running(t, w.t('The subject', 'المادة'), B.folio(`c${c.n}-plate`));
    t.line(s.name, m, 122, { f: 'caps', s: 40, track: 1.5, a: 'center', max: WIDE });
    t.line(w.t(`${w.dur(s.sec)} in ${w.sittings(s.sittings || 1)}, ${w.pct(s.sec / r.sec)} of it all`, `${w.dur(s.sec)} في ${w.sittings(s.sittings || 1)}، ${w.pct(s.sec / r.sec)} من الكل`), m, 150, { f: 'italic', s: 16.5, a: 'center', c: soft(0.72) });
    const x = t.X(m) - 200, y = 178, pw = 400, ph = 330; g.fillStyle = '#fbf6ea'; g.fillRect(x, y, pw, ph); g.strokeStyle = INK; g.lineWidth = 1.3; g.strokeRect(x, y, pw, ph); g.lineWidth = 0.6; g.strokeRect(x + 6, y + 6, pw - 12, ph - 12);
    t.art(await P.art(s.icon), m, y + 156, 250);
    const q = 200 - 20; t.line(w.t('Fig. ', 'شكل ') + c.n, m - q, y + ph - 19, { f: 'italic', s: 13.5 }); t.line(w.t('after nature', 'عن الطبيعة'), m + q, y + ph - 19, { f: 'italic', s: 13.5, a: 'end' });
    const l = []; if (s.slides) l.push([w.t('Slides', 'السلايدات'), w.num(s.slides)]);
    if (s.slides >= 5 && s.pagedSec) { const one = s.pagedSec / s.slides, o = before(s.id), k = o ? 1 - one / o : 0; l.push([w.t('One slide', 'السلايد الواحد'), `${Math.floor(one / 60)}:${String(Math.round(one % 60)).padStart(2, '0')}${Math.abs(k) >= 0.05 ? w.t(`, ${w.pct(Math.abs(k))} ${k > 0 ? 'faster' : 'slower'} than before`, `، ${k > 0 ? 'أسرع' : 'أبطأ'} من قبل بنسبة ${w.pct(Math.abs(k))}`) : ''}`]); }
    if (s.longest) l.push([w.t('Longest sitting', 'أطول جلسة'), `${w.dur(s.longest.t)}، ${w.weekday(s.longest.a)}`.replace('، ', w.t(', ', '، '))]);
    const done = r.finished.filter(f => f.s === s.id).map(f => f.name); if (done.length) l.push([w.t('Finished', 'انتهى'), done.slice(0, 4).join(w.t(', ', '، '))]);
    let q0 = 532; t.hair(0, q0, WIDE); for (const [a, b] of l) { t.line(a, 0, q0 + 24, { f: 'italic', s: 15.5, c: soft(0.66) }); t.line(b, 150, q0 + 24, { s: 15.5, max: WIDE - 150 }); q0 += 36; t.hair(0, q0, WIDE); }
  },
});

/** All subjects, on a shelf. */
export const shelf = (P, B, c) => ({
  id: `c${c.n}-shelf`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, l = r.subjects.slice(0, 7), top = l[0].sec, y0 = 560;
    running(t, w.t('The shelf', 'الرف'), B.folio(`c${c.n}-shelf`));
    t.line(l.length === 1 ? w.t('One subject', 'مادة واحدة') : w.t(`${w.cap(w.say(r.subjects.length))} subjects`, `${w.num(r.subjects.length)} مواد`), 0, 118, { f: 'title', s: 40 });
    t.line(w.t('The thicker the book, the longer you were in it.', 'كلما كان الكتاب أسمك، طال بقاؤك فيه.'), 0, 146, { f: 'italic', s: 16, c: soft(0.68) });
    const bw = s => 30 + 58 * Math.sqrt(s.sec / top), bh = s => 214 + 140 * Math.pow(s.sec / top, 0.6); let x = (WIDE - l.reduce((n, s) => n + bw(s) + 2, 0) - (l.length > 1 ? 34 : 0)) / 2;
    for (const [i, s] of l.entries()) {
      const wd = bw(s), hh = bh(s), last = i === l.length - 1 && l.length > 2, X = t.rtl ? t.X(x + wd) : t.X(x), Y = y0 - hh, c1 = dye(s.color, 0.40, 0.55), lean = last ? 0.13 * (t.rtl ? -1 : 1) : 0;
      g.save(); if (last) { g.translate(X + (t.rtl ? wd : 0) + 34 * (t.rtl ? -1 : 1), y0); g.rotate(lean); g.translate(-X - (t.rtl ? wd : 0), -y0); }
      const k = g.createLinearGradient(X, 0, X + wd, 0); k.addColorStop(0, css(mix(c1, [0, 0, 0], 0.42))); k.addColorStop(0.16, css(mix(c1, [255, 255, 255], 0.16))); k.addColorStop(0.42, css(mix(c1, [255, 255, 255], 0.07))); k.addColorStop(0.8, css(mix(c1, [0, 0, 0], 0.18))); k.addColorStop(1, css(mix(c1, [0, 0, 0], 0.5)));
      shadow(g, 9, 3, 0.4); g.fillStyle = k; g.fillRect(X, Y, wd, hh); clear(g);
      g.fillStyle = 'rgba(240,214,150,.9)'; for (const q of [16, 20, hh - 44, hh - 40]) g.fillRect(X, Y + q, wd, 1.2);
      const T = new Type(g, { rtl: P.rtl }); T.left = 0; T.width = 0; g.save(); g.translate(X + wd / 2, Y + 30); g.rotate(Math.PI / 2 * (P.rtl ? -1 : 1)); const len = hh - 92, fs = Math.min(23, wd * 0.52); T.line(s.name, P.rtl ? len / 2 : len / 2, fs * 0.34, { f: 'caps', s: fs, track: 1, a: 'center', c: '#f7e7bf', max: len }); g.restore();
      T.line(w.dur(Math.round(s.sec / 3600) * 3600 || 3600), 0, 0, { s: 0.01 }); g.fillStyle = '#f7e7bf'; g.font = `${Math.min(14, wd * 0.36)}px SPFraunces`; g.textAlign = 'center'; g.direction = 'ltr'; g.fillText(s.sec >= 3600 ? `${Math.round(s.sec / 3600)}h` : `${Math.round(s.sec / 60)}m`, X + wd / 2, Y + hh - 18);
      g.restore(); x += wd + 2;
    }
    const wood = g.createLinearGradient(0, y0, 0, y0 + 17); wood.addColorStop(0, '#a9753f'); wood.addColorStop(0.25, '#8a5a2c'); wood.addColorStop(1, '#5d3a1b'); shadow(g, 10, 5, 0.4); g.fillStyle = wood; g.fillRect(0, y0, W, 17); clear(g);
    let y = 592; for (const s of l.slice(0, 4)) { const o = c.prev && c.prev.over && r.over && c.prev.days.length === r.days.length ? c.prev.subjects.find(q => q.id === s.id) : null, k = o ? s.sec - o.sec : 0; row(t, y, s.name, w.dur(s.sec), { tall: 34, dot: css(dye(s.color, 0.42, 0.6)), note: Math.abs(k) >= 600 ? `${k > 0 ? '+' : '−'}${w.dur(Math.abs(k))}` : '' }); y += 34; }
  },
});

/** Around the clock. */
export const dial = (P, B, c) => ({
  id: `c${c.n}-dial`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, m = WIDE / 2, cx = t.X(m), cy = 372, r0 = 104, top = Math.max(...r.hours), len = 118;
    running(t, w.t('The hours', 'الساعات'), B.folio(`c${c.n}-dial`));
    t.line(w.bird[r.bird][w.ar ? 1 : 0], m, 122, { f: 'title', s: 42, a: 'center', max: WIDE });
    for (let h = 0; h < 24; h++) {
      const a = (h + 0.5) / 24 * Math.PI * 2 - Math.PI / 2, l = 3 + len * Math.sqrt(r.hours[h] / (top || 1)), hot = (h - r.peak + 24) % 24 < 3 && r.hours[h] > 0;
      g.save(); g.translate(cx + Math.cos(a) * (r0 + 5), cy + Math.sin(a) * (r0 + 5)); g.rotate(a); g.fillStyle = r.hours[h] < 60 ? soft(0.25) : hot ? P.spot : INK; const b = r.hours[h] < 60 ? 1.2 : 17; const p = new Path2D(); p.moveTo(0, -b / 2); p.lineTo(l, -b / 2 - (b > 2 ? l * 0.026 : 0)); p.quadraticCurveTo(l + 3, 0, l, b / 2 + (b > 2 ? l * 0.026 : 0)); p.lineTo(0, b / 2); p.closePath(); g.fill(p); g.restore();
    }
    g.strokeStyle = INK; g.lineWidth = 1.2; g.beginPath(); g.arc(cx, cy, r0, 0, 7); g.stroke(); g.lineWidth = 0.6; g.beginPath(); g.arc(cx, cy, r0 - 4, 0, 7); g.stroke();
    for (let h = 0; h < 24; h += 3) { const a = h / 24 * Math.PI * 2 - Math.PI / 2; g.fillStyle = INK; g.font = '14px SPFraunces'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.direction = 'ltr'; g.fillText(String(h), cx + Math.cos(a) * (r0 - 19), cy + Math.sin(a) * (r0 - 19)); }
    t.art(await P.art({ owl: 'owl', rooster: 'rooster', sun: 'sun', moon: 'lantern' }[r.bird]), m, cy, 104);
    t.line(w.t(`${w.hour(r.peak)} to ${w.hour(r.peak + 3)}`, `من ${w.hour(r.peak)} إلى ${w.hour(r.peak + 3)}`), m, 650, { f: 'figure', s: 27, a: 'center' });
    t.block(w.t(`Three hours of the day that hold ${w.pct(r.peakShare)} of ${r.over ? 'the whole chapter' : 'the chapter so far'}.`, `ثلاث ساعات من اليوم فيها ${w.pct(r.peakShare)} من ${r.over ? 'الفصل كله' : 'الفصل حتى الآن'}.`), 40, 660, WIDE - 80, { f: 'italic', s: 16.5, a: 'center', c: soft(0.7), most: 2 });
  },
});

const LOST = '#b5432c', NEEDED = '#b07a1c', UNSAID = '#a49684';
/** Staying, and stopping. */
export const stay = (P, B, c) => ({
  id: `c${c.n}-stay`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r;
    running(t, w.t('Staying, and stopping', 'البقاء والتوقف'), B.folio(`c${c.n}-stay`));
    kicker(t, w.t('The longest sitting', 'أطول جلسة'), 0, 104, { c: P.spot });
    const L = r.longest, bw = t.line(w.dur(L.sec), 0, 164, { f: 'figure', s: 54 }), nx = bw + 22 > WIDE * 0.6 ? 0 : bw + 22, ny = nx ? 0 : 34;
    t.line(w.t(`${w.weekday(L.start)}, with ${L.subject.name}.`, `يوم ${w.weekday(L.start)} مع ${L.subject.name}.`), nx, 141 + ny + (nx ? 0 : 14), { s: 16.5, max: WIDE - nx });
    if (r.run >= 300) t.line(w.t(`Without a single stop: ${w.dur(r.run)}.`, `دون وقفة واحدة: ${w.dur(r.run)}.`), nx, 165 + ny + (nx ? 0 : 14), { s: 16.5, c: soft(0.68), max: WIDE - nx });
    let y = nx ? 200 : 236; t.hair(0, y, WIDE); y += 36;
    if (r.knowsStops && r.stopped >= 60) {
      kicker(t, w.t('The clock stood still', 'توقفت الساعة'), 0, y, { c: P.spot }); t.line(w.dur(r.stopped), 0, y + 56, { f: 'figure', s: 50 });
      t.line(w.t(`in ${w.stops(r.stops.length)}, ${Math.round(r.stopped / r.sec * 60)} minutes for every hour studied`, `في ${w.stops(r.stops.length)}، ${w.minutes(Math.round(r.stopped / r.sec * 60))} لكل ساعة دراسة`), 0, y + 82, { f: 'italic', s: 16, c: soft(0.7), max: WIDE }); y += 102;
      const un = r.stopped - r.lost - r.needed, parts = [[r.lost, LOST], [r.needed, NEEDED], [un, UNSAID]].filter(p => p[0] > 0); let x = 0; for (const [s, col] of parts) { const wd = Math.max(5, (WIDE - 3 * (parts.length - 1)) * s / r.stopped); t.rule(x, y, wd, 22, col); x += wd + 3; } y += 34;
      for (const o of r.why.slice(0, 6)) { row(t, y, w.reason(o.why), w.dur(o.sec), { tall: 34, dot: o.why ? (o.lost ? LOST : NEEDED) : UNSAID, note: o.why ? (o.lost ? w.t('slipped away', 'ضاعت') : w.t('needed', 'لازمة')) : '' }); y += 34; }
    } else {
      kicker(t, w.t('No stops', 'دون توقف'), 0, y, { c: P.spot }); t.block(w.t('The clock was not stopped, or nothing was written down about it.', 'لم تتوقف الساعة، أو لم يُسجّل عنها شيء.'), 0, y + 14, WIDE, { f: 'italic', s: 17, c: soft(0.7) });
    }
  },
});

export const coffee = (P, B, c) => ({
  id: `c${c.n}-coffee`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, n = r.cups, max = r.days.reduce((a, b) => b.cups > a.cups ? b : a), img = await P.art('coffee'), d = dice(B.key + c.n + 'cups');
    running(t, w.t('The coffee house', 'المقهى'), B.folio(`c${c.n}-coffee`));
    t.line(w.cap(w.cups(n)), 0, 118, { f: 'title', s: 40, max: WIDE }); if (max.cups > 1) t.line(w.t(`${w.cap(w.say(max.cups))} of them on ${w.weekday(max.date)}.`, `منها ${w.num(max.cups)} يوم ${w.weekday(max.date)}.`), 0, 146, { f: 'italic', s: 16, c: soft(0.68) });
    const sized = k => Math.min(WIDE / k, 530 / Math.ceil(Math.min(n, 42) / k)), per = [2, 3, 4, 5, 6, 7].reduce((a, b) => sized(b) > sized(a) + 1 ? b : a), size = sized(per);
    // rings the cups have left
    for (let i = 0; i < Math.min(7, n); i++) { const x = OUT + d() * WIDE, y = 200 + d() * 440, q = 26 + d() * 12; g.strokeStyle = `rgba(120,76,36,${0.06 + d() * 0.09})`; g.lineWidth = 2 + d() * 3; g.beginPath(); g.arc(x, y, q, d() * 6, d() * 6 + 4.6); g.stroke(); }
    for (let i = 0; i < Math.min(n, 42); i++) t.art(img, (i % per + 0.5) * (WIDE / per), 196 + (Math.floor(i / per) + 0.5) * size, size * 0.80, { turn: (d() - 0.5) * 0.10 });
  },
});

/** What was won, as stamps. */
export const stamps = (P, B, c) => ({
  id: `c${c.n}-stamps`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, l = c.r.awards.slice(0, 6), d = dice(B.key + c.n + 'st');
    running(t, w.t('Stamps', 'الطوابع'), B.folio(`c${c.n}-stamps`)); t.line(w.t('Collected', 'المجموعة'), 0, 118, { f: 'title', s: 40 });
    const two = l.length > 1, sw = l.length > 4 ? 150 : two ? 196 : 270, sh = sw * 1.19, tint = ['#bfe0d4', '#d9bd8b', '#b9bde8', '#e4bcbc', '#cfdca8', '#e8cf9a'];
    for (const [i, a] of l.entries()) {
      const cols = l.length > 4 ? 3 : two ? 2 : 1, x = t.X(WIDE * (i % cols + 0.5) / cols), y = 160 + sh / 2 + Math.floor(i / cols) * (sh + 24) + (two ? 0 : 60); g.save(); g.translate(x, y); g.rotate((d() - 0.5) * 0.09);
      const p = new Path2D(), n = 14, m = Math.round(n * sh / sw), e = sw / n / 2, f = sh / m / 2; p.moveTo(-sw / 2, -sh / 2); for (let k = 0; k < n; k++) { const q = -sw / 2 + (k + 0.5) * sw / n; p.lineTo(q - e * 0.55, -sh / 2); p.arc(q, -sh / 2, e * 0.55, Math.PI, 0, true); } p.lineTo(sw / 2, -sh / 2); for (let k = 0; k < m; k++) { const q = -sh / 2 + (k + 0.5) * sh / m; p.lineTo(sw / 2, q - f * 0.55); p.arc(sw / 2, q, f * 0.55, -Math.PI / 2, Math.PI / 2, true); } p.lineTo(sw / 2, sh / 2); for (let k = n - 1; k >= 0; k--) { const q = -sw / 2 + (k + 0.5) * sw / n; p.lineTo(q + e * 0.55, sh / 2); p.arc(q, sh / 2, e * 0.55, 0, Math.PI, true); } p.lineTo(-sw / 2, sh / 2); for (let k = m - 1; k >= 0; k--) { const q = -sh / 2 + (k + 0.5) * sh / m; p.lineTo(-sw / 2, q + f * 0.55); p.arc(-sw / 2, q, f * 0.55, Math.PI / 2, -Math.PI / 2, true); } p.closePath();
      shadow(g, 7, 3, 0.4); g.fillStyle = '#fdfaf1'; g.fill(p); clear(g);
      const pad = 13, pw = sw - pad * 2, ph = sh - pad * 2 - 40; g.fillStyle = tint[(i * 5 + B.volume) % tint.length]; g.fillRect(-pw / 2, -sh / 2 + pad, pw, ph);
      const im = await P.art(a.icon); if (im) { const k = Math.min(pw, ph) * 0.84 / Math.max(im.width, im.height); g.imageSmoothingQuality = 'high'; g.drawImage(im, -im.width * k / 2, -sh / 2 + pad + ph / 2 - im.height * k / 2, im.width * k, im.height * k); }
      const q = P.type(g, side); q.left = -pw / 2; q.width = pw; q.line(a.title, 0, sh / 2 - pad - 19, { f: 'figure', s: 14, max: pw }); q.line(w.weekday(a.at), 0, sh / 2 - pad - 2, { f: 'italic', s: 12, c: soft(0.65), max: pw });
      // the postmark
      g.globalAlpha = 0.42; g.strokeStyle = INK; g.lineWidth = 1.4; g.beginPath(); g.arc(pw * 0.36, -sh * 0.30, 25, 0, 7); g.stroke(); g.beginPath(); g.arc(pw * 0.36, -sh * 0.30, 19, 0, 7); g.stroke(); g.fillStyle = INK; g.font = '11px SPFraunces'; g.textAlign = 'center'; g.direction = 'ltr'; g.fillText(`${new Date(a.at).getDate()}.${new Date(a.at).getMonth() + 1}`, pw * 0.36, -sh * 0.30 + 4); for (let z = 0; z < 4; z++) { g.beginPath(); for (let s = 0; s <= 20; s++) { const u = pw * 0.36 - 26 - s * 3.6, v = -sh * 0.30 - 12 + z * 8 + Math.sin(s * 0.7) * 2; s ? g.lineTo(u, v) : g.moveTo(u, v); } g.stroke(); }
      g.restore();
    }
    if (c.r.awards.length > 6) t.line(w.t(`and ${w.num(c.r.awards.length - 6)} more`, `و${w.num(c.r.awards.length - 6)} غيرها`), WIDE / 2, 716, { f: 'italic', s: 16, a: 'center', c: soft(0.65) });
  },
});

/** Lectures that are done, crossed off by hand. */
export const crossed = (P, B, c) => ({
  id: `c${c.n}-crossed`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = c.r, l = r.finished, d = dice(B.key + c.n + 'x'), most = 15, tall = Math.min(40, 540 / Math.min(most, l.length));
    running(t, w.t('Crossed off', 'شُطبت'), B.folio(`c${c.n}-crossed`)); t.line(w.cap(w.lectures(l.length)), 0, 118, { f: 'title', s: 40, max: WIDE });
    let y = 156; t.hair(0, y - 1, WIDE);
    for (const x of l.slice(0, most)) {
      const s = r.subjects.find(q => q.id === x.s) || P.data.subjects.find(q => q.id === x.s), a = t.X(11), b = y + tall / 2; ink(g, [[a - 7, b - 1], [a - 3, b + 5], [a + 1, b + 1 - 3], [a + 9, b - 9 - d() * 3]], { w: 3, c: P.spot, d, taper: 0.4 });
      const note = s ? s.name : '', nw = note ? t.measure(note, 'italic', 14) : 0, n = t.line(x.name, 32, b + 5, { s: 16, max: WIDE - 46 - nw }); if (note) t.line(note, WIDE, b + 5, { f: 'italic', s: 14, a: 'end', c: soft(0.6) });
      const from = 32 - 3, to = 32 + n + 4, pts = []; for (let k = 0; k <= 12; k++) pts.push([t.X(from + (to - from) * k / 12), b + (d() - 0.5) * 1.5]); ink(g, pts, { w: 1.3, c: soft(0.55), d, taper: 0.3 });
      y += tall; t.hair(0, y - 1, WIDE);
    }
    if (l.length > most) t.line(w.t(`and ${w.num(l.length - most)} more`, `و${w.num(l.length - most)} غيرها`), 32, y + 22, { f: 'italic', s: 15, c: soft(0.65) });
  },
});

/** Thoughts written down while the clock was running. */
export const margin = (P, B, c) => ({
  id: `c${c.n}-notes`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, l = c.r.notes, d = dice(B.key + c.n + 'n'); running(t, w.t('In the margin', 'على الهامش'), B.folio(`c${c.n}-notes`));
    t.line(w.t('Written in the margin', 'كُتب على الهامش'), 0, 118, { f: 'title', s: 36, max: WIDE }); let y = 160;
    for (const n of l) { const h = t.block(n.text, 26, y, WIDE - 26, { f: 'italic', s: 18, lead: 1.42, most: 5 }); if (y + h > 706) break; t.rule(0, y + 4, 2.4, h - 6, P.spot); t.line(`${w.weekday(n.at)}, ${w.time(n.at)}`.replace(', ', w.t(', ', '، ')), 26, y + h + 17, { s: 13, c: soft(0.55) }); y += h + 44; if (y > 690) break; }
  },
});

/** A page with nothing on it but its own weather. */
export const white = (P, B, c) => ({
  id: `c${c.n}-white`, double: true, async draw(g) {
    const r = { ...c.r, bird: 'moon', best: null }, m = await mountains(g, r, { seed: B.key + 'w' + c.n, rtl: P.rtl, scale: 1 }), light = css(mix(m.light, [255, 250, 238], 0.7)), t = new Type(g, { rtl: P.rtl, ink: light }), w = P.w; t.left = 0; t.width = 1200;
    g.shadowColor = 'rgba(8,10,24,.55)'; g.shadowBlur = 9; const d = dice(B.key + 'snow' + c.n); if ([12, 1, 2].includes(B.start.getMonth() + 1)) { for (let i = 0; i < 420; i++) { g.fillStyle = `rgba(255,255,255,${0.25 + d() * 0.6})`; g.beginPath(); g.arc(d() * 1200, d() * H, 0.6 + d() * d() * 3.2, 0, 7); g.fill(); } }
    t.block(c.r.over ? w.t('No mountains this week', 'لا جبال هذا الأسبوع') : w.t('The mountains are still to come', 'الجبال لم ترتفع بعد'), 50, 48, 480, { f: 'title', s: 40, lead: 1.14, most: 2 });
    t.block(c.r.over ? w.t('Even flat land has a horizon.', 'حتى الأرض المنبسطة لها أفق.') : w.t('They rise with the first hour.', 'ترتفع مع أول ساعة.'), 50, 146, 400, { f: 'italic', s: 18, c: light }); clear(g);
  },
});

// MARK: the last pages

/** The records of the month. */
export const records = (P, B) => ({
  id: 'records', async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = B.r, m = WIDE / 2; running(t, w.t('The month', 'الشهر'), B.folio('records'));
    const h = Math.floor(Math.round(r.sec / 60) / 60); t.line(w.t('In the end', 'في النهاية'), m, 118, { f: 'title', s: 40, a: 'center' });
    t.line(String(h), m, 288, { f: 'num', s: h > 99 ? 168 : 186, a: 'center', track: -4 }); t.line(w.t(`hours in ${B.monthOnly}`, `${h > 2 && h < 11 ? 'ساعات' : 'ساعة'} في ${B.monthOnly}`), m, 332, { f: 'italic', s: 26, a: 'center' });
    let y = 366; t.hair(0, y, WIDE); const l = [['crown', w.t('The best day', 'أفضل يوم'), r.best && w.dur(r.best.sec), r.best && w.dayMonth(r.best.date)], ['hourglass', w.t('The longest sitting', 'أطول جلسة'), r.longest && w.dur(r.longest.sec), r.longest && r.longest.subject.name], ['shield', w.t('Without a stop', 'دون توقف'), r.run >= 300 && w.dur(r.run), ''], ['flame', w.t('Days in a row', 'أيام متتالية'), r.streak > 1 && w.num(r.streak), ''], ['target', w.t('Days at the goal', 'أيام بلغت الهدف'), r.goalDays && w.num(r.goalDays), ''], ['books', w.t('Slides', 'السلايدات'), r.slides && w.num(r.slides), ''], ['quill', w.t('Lectures finished', 'محاضرات انتهت'), r.finished.length && w.num(r.finished.length), ''], ['coffee', w.t('Cups', 'أكواب'), r.cups && w.num(r.cups), '']];
    for (const [i, a, v, n] of l) { if (!v) continue; row(t, y, a, v, { tall: 40, icon: await P.art(i), note: n || '' }); y += 40; }
  },
});

/** The last words. */
export const epilogue = (P, B) => ({
  id: 'epilogue', async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, r = B.r, m = WIDE / 2, live = B.chapters.filter(c => c.r && !c.r.empty), top = live.length ? live.reduce((a, b) => b.r.sec > a.r.sec ? b : a) : null;
    running(t, B.name, B.folio('epilogue')); kicker(t, w.t('Epilogue', 'خاتمة'), m, 128, { a: 'center', c: P.spot, s: 14, track: 5 });
    const text = r.empty ? w.t('This month was not studied, and the book says so. It keeps its place on the shelf all the same, because a shelf with a gap tells a story too.', 'لم تكن في هذا الشهر دراسة، والكتاب يقول ذلك. لكنه يحتفظ بمكانه على الرف، فالرف الذي فيه فراغ يروي حكاية أيضًا.') : w.t(
      `${B.monthOnly} was opened on a ${w.weekday(B.start)} and closed on a ${w.weekday(new Date(+B.end - DAY / 2))}. Between the two lie ${w.long(r.sec)}, on ${w.days(r.studied)}. ${top ? `The fullest chapter was the ${['', 'first', 'second', 'third', 'fourth', 'fifth', 'sixth'][top.n]}, with ${w.long(top.r.sec)}. ` : ''}${r.subjects[0] ? `No subject was visited more often than ${r.subjects[0].name}. ` : ''}\nNothing in these pages was made up. Every number was written by a day, at the hour it happened. The book is closed now, and nothing in it will change; what comes next stands in another one.`,
      `فُتح ${B.monthOnly} يوم ${w.weekday(B.start)} وأُغلق يوم ${w.weekday(new Date(+B.end - DAY / 2))}. بينهما ${w.long(r.sec)} في ${w.days(r.studied)}. ${top ? `وكان أملأ الفصول هو ${w.chapterNo(top.n)} مع ${w.long(top.r.sec)}. ` : ''}${r.subjects[0] ? `ولم تُزر مادة أكثر من ${r.subjects[0].name}. ` : ''}\nلا شيء في هذه الصفحات من نسج الخيال. كل رقم كتبه يوم، في الساعة التي حدث فيها. أُغلق الكتاب الآن ولن يتغير فيه شيء، وما سيأتي مكتوب في كتاب آخر.`);
    const h = t.columns(text, 26, 166, WIDE - 52, { s: 18, lead: 1.58, cap: true, rule: false }); flower(t, 166 + h + 40, P.spot, 150);
    t.art(await P.engraving(B.seal, 120, { lines: 2.4 }), m, Math.min(640, 166 + h + 130), 112);
    t.line(w.t(`${B.name}, ${w.volumeNo(B.volume)}`, `${B.name}، ${w.volumeNo(B.volume)}`), m, 728, { f: 'italic', s: 14, a: 'center', c: soft(0.6), max: WIDE - 60 });
  },
});

/** A page that rests: one picture, one sentence. */
export const tail = (P, B, c) => ({
  id: `c${c.n}-tail`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, d = dice(B.key + c.n + 'tail'), l = ['campfire', 'tree', 'windmill', 'cottage', 'ship', 'compass', 'camel', 'lighthouse', 'palm', 'telescope', 'cat', 'plane'], n = l[Math.floor(d() * l.length)];
    const says = [['Small steps are still steps. The path does not count them, it only grows.', 'الخطوات الصغيرة تبقى خطوات. الطريق لا يعدّها، بل يطول بها.'], ['Nobody sees a tree grow, and still there are forests.', 'لا أحد يرى الشجرة وهي تكبر، ومع ذلك هناك غابات.'], ['What is learned slowly leaves slowly.', 'ما يُتعلّم ببطء يرحل ببطء.'], ['The desk remembers who comes back to it.', 'المكتب يتذكر من يعود إليه.'], ['Patience is a kind of speed that is only seen from far away.', 'الصبر سرعة لا تُرى إلا من بعيد.'], ['Every page was white once.', 'كل صفحة كانت بيضاء يومًا.']];
    t.art(await P.engraving(n, 260, { lines: 3 }), WIDE / 2, 322, 260); const s = says[(c.n + B.volume) % says.length];
    flower(t, 498, P.spot, 130); t.block(s[w.ar ? 1 : 0], 60, 520, WIDE - 120, { f: 'italic', s: 20, lead: 1.45, a: 'center', most: 4 }); running(t, '', B.folio(`c${c.n}-tail`));
  },
});
export const next = (P, B) => ({
  id: 'next', async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, c = B.chapters.find(x => !x.open), m = WIDE / 2;
    t.art(await P.engraving('quill', 190, { lines: 2.8 }), m, 300, 190); flower(t, 430, P.spot, 130);
    t.block(c ? w.t(`${w.chapterNo(c.n)} is opened on ${w.weekday(c.start)}, ${w.dayMonth(c.start)}.`, `يُفتح ${w.chapterNo(c.n)} يوم ${w.weekday(c.start)}، ${w.dayMonth(c.start)}.`) : w.t(`The book is closed when ${B.monthOnly} is over.`, `يُغلق الكتاب حين ينتهي ${B.monthOnly}.`), 50, 456, WIDE - 100, { f: 'italic', s: 21, lead: 1.45, a: 'center', most: 3 });
  },
});
export const blank = () => ({ id: 'blank', async draw(g) { ground(g); } });

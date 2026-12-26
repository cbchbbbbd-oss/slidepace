// The books he reads himself: how they look on the shelf, and the few pages that are written in them.
// Nothing of the book's own text is ever here. What is written is how he read it.
import * as THREE from 'three';
import { Book3D, BOARD } from './book3d.js';
import { CW, CH, gilded } from './covers.js';
import { picture, goldInk } from './stuff.js';
import { Type, INK, PAPER, W, H, soft, rgba } from './type.js';
import { Print, engrave } from './pages.js';
import { dice, hex, mix, css, breathe } from './paint.js';

const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), sum = (l, f) => l.reduce((n, x) => n + f(x), 0);
export const CLOTHS = ['#1f3a5f', '#5b1f24', '#1f4a3a', '#3b2a4a', '#6a4a1c', '#23303a', '#7a3b1e', '#2d4f56', '#4a1f3a', '#3a3a34'];
const EMBLEMS = ['owl', 'compass', 'key', 'lantern', 'ship', 'castle', 'quill', 'lighthouse', 'falcon', 'tree', 'telescope', 'hourglass'];
const hash = s => { let h = 2166136261; for (const c of String(s)) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return h >>> 0; };
/** Is it written in Arabic letters? The cover follows the title, not the language of the app. */
const arabic = s => /[\u0600-\u06FF]/.test(s || '');

/** Everything that is known about how a book was read. rows: [start, end, seconds, from, to, note] */
export function record(q, now) {
  const l = (q.r || []).slice().sort((a, b) => a[0] - b[0]), sec = sum(l, x => x[2]), days = new Set(l.map(x => new Date(x[0]).toDateString())).size, known = l.filter(x => x[3] !== null && x[4] !== null && x[4] > x[3]), read = sum(known, x => x[4] - x[3]), at = Math.max(0, ...l.map(x => x[4] || 0)), perHour = read > 0 ? read / (sum(known, x => x[2]) / 3600) : null, left = q.pages && at && !q.done ? Math.max(0, q.pages - at) : null;
  const span = l.length ? Math.max(1, Math.round((new Date(now).setHours(0, 0, 0, 0) - new Date(l[0][0]).setHours(0, 0, 0, 0)) / 864e5) + 1) : 1, daily = sec / span; let ends = null; if (left && perHour && daily > 300) ends = now + left / perHour * 3600 / daily * 864e5;
  return { l, sec, days, read, at: q.done && q.pages ? q.pages : at, perHour, left, ends, begun: l.length ? l[0][0] : null, longest: l.reduce((m, x) => !m || x[2] > m[2] ? x : m, null) };
}

// MARK: the outside

const weave = (g, tile, w, h) => { if (!tile) return; g.globalCompositeOperation = 'overlay'; g.globalAlpha = 0.5; g.fillStyle = g.createPattern(tile, 'repeat'); g.fillRect(0, 0, w, h); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; };
const fit = (T, t, w, f, s, most, tall) => { let l; for (;;) { l = T.wrap(t, w, f, s); if ((l.length <= most && l.every(z => T.measure(z, f, s) <= w) && l.length * s * 1.10 < tall) || s < 26) return { l: T.even(t, w, f, s), s }; s -= 2; } };

/** A cover for a book without a picture: cloth, a gold frame, a small engraving, and the title as large as it can be. */
export async function plainFront(q, L, f = 1) {
  const w = Math.round(900 * f), h = 1212, c = canvas(w, h), g = c.getContext('2d'); g.fillStyle = q.cloth; g.fillRect(0, 0, w, h); weave(g, L.weave, w, h); const rtl = arabic(q.title), img = await L.P.art(q.emblem || EMBLEMS[hash(q.id) % EMBLEMS.length]), em = img ? await engrave(img, 210, 210, { lines: 2.7, ink: [236, 204, 138], dark: 0.85 }) : null;
  const gold = gilded(w, h, z => {
    const p = goldInk(z, 0, 0, w, h); z.strokeStyle = p; z.fillStyle = p; z.lineWidth = 5; z.strokeRect(46, 46, w - 92, h - 92); z.lineWidth = 1.8; z.strokeRect(60, 60, w - 120, h - 120); z.strokeRect(68, 68, w - 136, h - 136);
    for (const [x, y] of [[60, 60], [w - 60, 60], [60, h - 60], [w - 60, h - 60]]) { z.save(); z.translate(x, y); z.rotate(Math.PI / 4); z.fillRect(-9, -9, 18, 18); z.restore(); }
    const T = new Type(z, { rtl, ink: '#fff' }); T.left = 0; T.width = w; const face = rtl ? 'title' : 'caps', t = fit(T, rtl ? q.title : q.title.toUpperCase(), w - 220, face, 104, 4, 400), y0 = 190; t.l.forEach((x, i) => T.line(x, w / 2, y0 + t.s * (0.90 + i * 1.10), { f: face, s: t.s, a: 'center', c: goldInk(z, 0, y0, 0, y0 + 360) }));
    const y1 = y0 + t.s * (1.05 + (t.l.length - 1) * 1.10) + 40; z.fillRect(w / 2 - 70, y1, 140, 2); if (q.author) T.line(q.author, w / 2, y1 + 56, { f: 'italic', s: 40, a: 'center', c: p, max: w - 240 });
    if (em) { const s = Math.min(420, h - 170 - y1 - 110); if (s > 120) z.drawImage(em, w / 2 - s / 2, h - 118 - s, s, s); }
  });
  g.drawImage(gold.ink, 0, 0); return { map: c, gold: gold.mask };
}
function plainSpine(q, L, t) {
  const h = 1212, w = Math.max(84, Math.round(t / CH * h)), c = canvas(w, h), g = c.getContext('2d'); g.fillStyle = q.cloth; g.fillRect(0, 0, w, h); weave(g, L.weave, w, h); const rtl = arabic(q.title);
  const gold = gilded(w, h, z => {
    const p = goldInk(z, 0, 0, w, h); z.fillStyle = p; for (const y of [56, 64, 150, 158, h - 160, h - 152, h - 70, h - 62]) z.fillRect(0, y, w, (y === 56 || y === 158 || y === h - 160 || y === h - 62) ? 4.5 : 2); z.save(); z.translate(w / 2, 107); z.rotate(Math.PI / 4); z.fillRect(-9, -9, 18, 18); z.restore();
    const T = new Type(z, { rtl, ink: '#fff' }), s = Math.min(70, w * 0.50), two = q.author && w > 60; z.save(); z.translate(w / 2, 0); z.rotate(Math.PI / 2 * (rtl ? -1 : 1)); T.left = 0; T.width = 0; const a = 196, b = h - 200, len = b - a, au = two ? Math.min(len * 0.32, T.measure(q.author, 'italic', s * 0.62) + 30) : 0, mid = rtl ? b - (len - au) / 2 : a + (len - au) / 2;
    T.line(rtl ? q.title : q.title.toUpperCase(), mid, s * 0.35, { f: rtl ? 'title' : 'caps', s, a: 'center', c: goldInk(z, 0, -s / 2, 0, s / 2), max: len - au - 24, track: rtl ? 0 : s * 0.04 }); if (two) T.line(q.author, rtl ? a + au / 2 : b - au / 2, s * 0.24, { f: 'italic', s: s * 0.62, a: 'center', c: p, max: au }); z.restore();
    z.save(); z.translate(w / 2, h - 111); z.rotate(Math.PI / 4); z.fillRect(-9, -9, 18, 18); z.restore();
  });
  g.drawImage(gold.ink, 0, 0); return { map: c, gold: gold.mask };
}
async function plainBack(q, L, f = 1) {
  const w = Math.round(450 * f), h = 606, c = canvas(w, h), g = c.getContext('2d'), W = L.words; g.fillStyle = q.cloth; g.fillRect(0, 0, w, h); weave(g, L.weave, w, h); const img = await L.P.art(q.emblem || EMBLEMS[hash(q.id) % EMBLEMS.length]), em = img ? await engrave(img, 110, 110, { lines: 2.4, ink: [236, 204, 138], dark: 0.85 }) : null, name = L.data.name;
  const gold = gilded(w, h, z => { const p = goldInk(z, 0, 0, w, h); z.strokeStyle = p; z.fillStyle = p; z.lineWidth = 2.4; z.strokeRect(22, 22, w - 44, h - 44); if (em) z.drawImage(em, w / 2 - 62, h / 2 - 96, 124, 124); const T = new Type(z, { rtl: W.ar, ink: '#fff' }); T.left = 0; T.width = w; T.line(name ? W.t(`From the library of ${name}`, `من مكتبة ${name}`) : W.t('From my library', 'من مكتبتي'), w / 2, h / 2 + 74, { f: 'italic', s: 21, a: 'center', c: p, max: w - 90 }); });
  g.drawImage(gold.ink, 0, 0); return { map: c, gold: gold.mask };
}

/** Where a picture shows fine lines and letters of gold, so that they shine like foil when the book is turned. A golden sky or a golden desert is paint, and stays paint. */
function foil(c) {
  const w = c.width, h = c.height, m = canvas(w, h), g = m.getContext('2d', { willReadFrequently: true }); g.drawImage(c, 0, 0); const im = g.getImageData(0, 0, w, h), p = im.data, on = new Uint8Array(w * h);
  for (let i = 0, j = 0; i < p.length; i += 4, j++) { const R = p[i], G = p[i + 1], B = p[i + 2], mx = Math.max(R, G, B), mn = Math.min(R, G, B), s = mx ? (mx - mn) / mx : 0, q = (G - B) / Math.max(1, R - B); if (R > G && G > B * 1.15 && q > 0.45 && q < 0.92) on[j] = 255 * clamp((s - 0.30) * 4) * clamp((mx - 125) / 50); }
  // how much of the neighbourhood is golden too
  const k = 12, sw = Math.ceil(w / k), sh = Math.ceil(h / k), sum0 = new Float32Array(sw * sh), n0 = new Float32Array(sw * sh); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const q = ((y / k) | 0) * sw + ((x / k) | 0); sum0[q] += on[y * w + x]; n0[q]++; }
  const near = new Float32Array(sw * sh); for (let y = 0; y < sh; y++) for (let x = 0; x < sw; x++) { let a = 0, b = 0; for (let v = -2; v <= 2; v++) for (let u = -2; u <= 2; u++) { const X = x + u, Y = y + v; if (X < 0 || Y < 0 || X >= sw || Y >= sh) continue; a += sum0[Y * sw + X]; b += n0[Y * sw + X]; } near[y * sw + x] = a / b / 255; }
  let n = 0; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const j = y * w + x, i = j * 4, d = near[((y / k) | 0) * sw + ((x / k) | 0)], v = on[j] / 255 * clamp((0.52 - d) * 5); if (v > 0.5) n++; p[i] = 0; p[i + 1] = 226 - v * 140; p[i + 2] = v * 170; p[i + 3] = 255; }
  g.putImageData(im, 0, 0); void n; return m;
}
/** Fills the whole board, and loses a little at the sides rather than being squeezed. */
const filled = (img, w, h) => { const c = canvas(w, h), g = c.getContext('2d'), k = Math.max(w / img.width, h / img.height); g.imageSmoothingQuality = 'high'; g.drawImage(img, (w - img.width * k) / 2, (h - img.height * k) / 2, img.width * k, img.height * k); return c; };
const drawn = (img, w, h) => { const c = canvas(w, h), g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(img, 0, 0, w, h); return c; };

/** One book, bound: with his pictures if he gave it any, otherwise in cloth and gold. */
export async function wrapRead(q0, L) {
  const q = { ...q0, title: (q0.title || '').trim() || L.words.t('A new book', 'كتاب جديد') }, id = hash(q.id); q.cloth = q.cloth || CLOTHS[id % CLOTHS.length]; if (!q0.cloth) q0.cloth = q.cloth;
  const get = u => u ? L.load(u).catch(() => null) : null, first = q.front && !q.ratio ? await get(q.front) : null, side = await get(q.spine), far = q.back, std = o => new THREE.MeshStandardMaterial({ roughness: 0.78, envMapIntensity: 0.8, ...o }), col = new THREE.Color(q.cloth);
  const f = q.front && (q.ratio || first) ? clamp((q.ratio || first.width / first.height) / (CW / CH), 0.80, 1.12) : 0.90, k = 0.93 + (id % 97) / 97 * 0.15; let t = q.pages ? clamp(0.10 + q.pages * 0.00060, 0.13, 0.66) : side ? clamp(side.width / side.height * CH, 0.16, 0.62) - BOARD * 2 : 0.26; t = Math.max(0.10, t);
  const cloth = std({ color: col, roughness: 0.86 }), inside = std({ color: col, envMapIntensity: 0.4 }), front = std({ color: col }), rear = std({ color: col }), spine = std({}), S = side ? (() => { const c = drawn(side, Math.max(96, Math.round((t + BOARD * 2) / CH * 1240)), 1240); return { map: c, gold: foil(c) }; })() : plainSpine(q, L, t + BOARD * 2); L.lay(spine, S);
  const body = new Book3D({ thick: t, rtl: arabic(q.title), materials: { cloth, inside }, cover: front, spine, back: rear, grain: L.grain, edge: L.edgeM }); body.inner.scale.x = f; const face = async () => { const i = await get(q.front); b.img = i; if (!i) return plainFront(q, L, f); const c = drawn(i, Math.round(1000 * f), 1346); return { map: c, gold: foil(c) }; };
  const b = { v: { key: q.id, name: q.title, month: q.author || '', cloth: q.cloth }, body, spread: 0, img: first, f, k, T: t, hash: id, wide: (t + BOARD * 2 + 0.014) * k, turn: { x: 0, y: 0, rest: 0 }, read: q0, cover: async () => (await face()).map.toDataURL('image/jpeg', 0.92), picture: async () => (await get(q.front)) || (await plainFront(q, L, f)).map };
  b.dress = () => b.dressing = b.dressing || (async () => { const [F, i] = await Promise.all([face(), get(far)]), B = i ? (() => { const c = filled(i, Math.round(1000 * f), 1346); return { map: c, gold: foil(c) }; })() : await plainBack(q, L, f); L.lay(front, F); L.lay(rear, B); L.stage.stale = true; L.stage.wake(0.5); })(); b.undress = () => { if (!b.dressing) return; b.dressing = null; for (const m of [front, rear]) L.lay(m, null, col); }; return b;
}

// MARK: the pages

const TOP = 60, SIDE = 58;
export function bindRead(b, L) {
  const q = b.read, w = L.words, R = record(q, L.data.now), f = b.f, WID = Math.round(W * f), P = new Print({ words: w, spot: '#8e2f2a', data: L.data, load: L.load, scene: null }), col = hex(q.cloth), dark = css(mix(col, [20, 12, 8], 0.35)), way = b.body.rtl, B = { words: w, rtl: way, f, key: q.id, name: q.title, month: q.author || '', read: true, chapters: [], links: [], picture: q.front, title: q.title };
  // the page is a little narrower than those of the months, so it is laid out narrower and never squeezed
  const page = (id, draw, o = {}) => ({ id, ...o, async draw(g, side) { g.save(); g.scale(1 / f, 1); const t = new Type(g, { rtl: L.rtl, ink: INK }); t.left = SIDE; t.width = WID - SIDE * 2; t.side = side; await draw(g, t, side); g.restore(); } });
  const ground = (g, c = PAPER, x = WID) => { g.fillStyle = c; g.fillRect(0, 0, x, H); }, N = Math.round(WID - SIDE * 2), date = x => w.dayMonth(new Date(x)), cap = (t, s, y, o = {}) => t.line(s.toUpperCase(), N / 2, y, { f: 'caps', s: 12, track: 2.6, a: 'center', c: soft(0.62), max: N, ...o });
  const flower = (g, t, y, c = dark, l = 130) => { const x = t.X(N / 2); for (const s of [-1, 1]) { const k = g.createLinearGradient(x + s * 9, 0, x + s * l / 2, 0); k.addColorStop(0, c); k.addColorStop(1, rgba(INK, 0)); g.fillStyle = k; g.fillRect(Math.min(x + s * 9, x + s * l / 2), y - 0.6, l / 2 - 9, 1.2); } g.fillStyle = c; g.save(); g.translate(x, y); g.rotate(Math.PI / 4); g.fillRect(-3.4, -3.4, 6.8, 6.8); g.restore(); };

  /** The paper inside the cover: small stars on the colour of the cloth. */
  const lining = (id) => page(id, async g => { const c0 = mix(col, [12, 8, 8], 0.18); ground(g, css(c0)); g.strokeStyle = css(mix(col, [250, 226, 180], 0.42), 0.55); g.lineWidth = 1; const a = 50; for (let j = -1; j * a < H + a; j++) for (let i = -1; i * a < WID + a; i++) for (const r of [0, Math.PI / 4]) { g.save(); g.translate((i + 0.5) * a, (j + 0.5) * a); g.rotate(r); const s = a / (2 * Math.SQRT2); g.strokeRect(-s, -s, 2 * s, 2 * s); g.restore(); } }, { bare: true });

  /** Whose book it is. */
  const plate = page('plate', async (g, t) => {
    ground(g); const x0 = t.X(L.rtl ? N : 0) + 34, bw = N - 68, y0 = 150, bh = 470; g.fillStyle = '#fffaf0'; g.shadowColor = 'rgba(60,34,12,.28)'; g.shadowBlur = 10; g.shadowOffsetY = 3; g.fillRect(x0, y0, bw, bh); g.shadowColor = 'transparent'; g.strokeStyle = dark; g.lineWidth = 2; g.strokeRect(x0 + 12, y0 + 12, bw - 24, bh - 24); g.lineWidth = 0.8; g.strokeRect(x0 + 18, y0 + 18, bw - 36, bh - 36);
    const e = await P.engraving(q.emblem || EMBLEMS[b.hash % EMBLEMS.length], 220, { ink: mix(col, [20, 12, 8], 0.35).map(Math.round) }); if (e) g.drawImage(e, x0 + bw / 2 - 110, y0 + 66, 220, 220);
    t.line('EX LIBRIS', N / 2, y0 + 336, { f: 'caps', s: 30, track: 9, a: 'center', c: dark, max: bw - 60 }); flower(g, t, y0 + 360); t.line(L.data.name || w.t('This library', 'هذه المكتبة'), N / 2, y0 + 402, { f: 'title', s: 30, a: 'center', max: bw - 60 }); if (q.added) t.line(w.t(`On the shelf since ${date(q.added)} ${new Date(q.added).getFullYear()}`, `على الرف منذ ${date(q.added)} ${new Date(q.added).getFullYear()}`), N / 2, y0 + 434, { f: 'italic', s: 15, a: 'center', c: soft(0.7), max: bw - 60 });
  });

  /** The cover once more, as a picture in the book; and what the book is called. */
  const facing = page('facing', async (g, t) => {
    ground(g); const x = WID / 2, img = b.img || await b.picture(); if (img) { const th = 430, tw = th * img.width / img.height, y = 372; g.save(); g.shadowColor = 'rgba(52,30,12,.42)'; g.shadowBlur = 16; g.shadowOffsetY = 6; g.fillStyle = '#fffaf0'; g.fillRect(x - tw / 2 - 13, y - th / 2 - 13, tw + 26, th + 26); g.restore(); g.strokeStyle = rgba(INK, 0.22); g.lineWidth = 0.8; g.strokeRect(x - tw / 2 - 13, y - th / 2 - 13, tw + 26, th + 26); g.imageSmoothingQuality = 'high'; g.drawImage(img, x - tw / 2, y - th / 2, tw, th); }
    else { const e = await P.engraving(q.emblem || EMBLEMS[b.hash % EMBLEMS.length], 300); if (e) g.drawImage(e, x - 150, 220, 300, 300); }
    if (R.longest) t.line(w.t(`The longest sitting: ${w.long(R.longest[2])}, on ${date(R.longest[0])}`, `أطول جلسة: ${w.long(R.longest[2])}، يوم ${date(R.longest[0])}`), N / 2, 640, { f: 'italic', s: 16, a: 'center', c: soft(0.72), max: N });
  });
  const titlePage = page('title', async (g, t) => {
    ground(g); const T = new Type(g, { rtl: arabic(q.title), ink: INK }); T.left = SIDE; T.width = N; const s = fit(T, q.title, N - 20, 'title', 58, 4, 250); s.l.forEach((x, i) => T.line(x, N / 2, 176 + s.s * (0.9 + i * 1.1), { f: 'title', s: s.s, a: 'center' })); let y = 176 + s.s * (1.1 * s.l.length) + 34; if (q.author) { T.line(q.author, N / 2, y, { f: 'italic', s: 22, a: 'center', c: soft(0.8), max: N }); y += 34; } flower(g, t, y); y += 46;
    const says = q.done ? [w.t(`Begun on ${date(R.begun || q.added)}`, `بدأت قراءته ${date(R.begun || q.added)}`), w.t(`Finished on ${date(q.done)} ${new Date(q.done).getFullYear()}`, `وانتهت ${date(q.done)} ${new Date(q.done).getFullYear()}`)] : R.begun ? [w.t(`Begun on ${date(R.begun)}`, `بدأت قراءته ${date(R.begun)}`), w.t('and still being read', 'وما زالت مستمرة')] : [w.t('Not begun yet', 'لم تبدأ قراءته بعد')]; for (const x of says) { t.line(x, N / 2, y, { f: 'text', s: 19, a: 'center', max: N }); y += 29; }
    const cells = [[R.sec ? w.dur(R.sec) : '0', w.t('of reading', 'من القراءة')], [String(R.days), w.t(R.days === 1 ? 'day' : 'days', 'يوم')], [R.at ? (q.pages ? `${R.at}/${q.pages}` : String(R.at)) : String(R.l.length), R.at ? w.t(q.pages ? 'pages' : 'page', 'صفحة') : w.t(R.l.length === 1 ? 'sitting' : 'sittings', 'جلسة')]]; t.rule(0, 560, N, 1.4, dark); cells.forEach(([a, z], i) => { const x = N * (i + 0.5) / 3; t.line(a, x, 612, { f: 'figure', s: 32, a: 'center', max: N / 3 - 10 }); t.line(z, x, 636, { f: 'italic', s: 15, a: 'center', c: soft(0.66) }); }); t.rule(0, 660, N, 1.4, dark);
  });

  /** The way through the book, drawn as a map: one lantern for every sitting. */
  const road = { id: 'road', double: true, bare: false, async draw(g) {
    const TW = WID * 2; g.save(); g.scale(1 / f, 1); ground(g, '#f3e6cb', TW); const d = dice(q.id + 'road'), m = way ? -1 : 1, X = x => m > 0 ? x / 1200 * TW : TW - x / 1200 * TW;
    // old paper, a coast at the edge
    for (let i = 0; i < 60; i++) { const r = 60 + d() * 190, x = d() * TW, y = d() * H, k = g.createRadialGradient(x, y, 0, x, y, r), o = d() > 0.5; k.addColorStop(0, o ? 'rgba(150,104,48,.050)' : 'rgba(255,250,230,.10)'); k.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = k; g.fillRect(x - r, y - r, r * 2, r * 2); }
    g.strokeStyle = 'rgba(84,52,24,.65)'; g.lineWidth = 2.4; g.strokeRect(26, 26, TW - 52, H - 52); g.lineWidth = 0.9; g.strokeRect(34, 34, TW - 68, H - 68);
    const pts = [[120, 668], [250, 600], [400, 652], [520, 600], [500, 480], [360, 440], [250, 360], [330, 250], [480, 262], [600, 330], [742, 420], [860, 540], [1010, 560], [1088, 450], [1010, 350], [900, 300], [905, 200], [1040, 158]].map(([x, y]) => [X(x), y]), curve = [], n = pts.length;
    for (let i = 0; i < n - 1; i++) { const a = pts[Math.max(0, i - 1)], b1 = pts[i], c = pts[i + 1], e = pts[Math.min(n - 1, i + 2)]; for (let k = 0; k < 26; k++) { const u = k / 26, u2 = u * u, u3 = u2 * u, z = j => 0.5 * (2 * b1[j] + (c[j] - a[j]) * u + (2 * a[j] - 5 * b1[j] + 4 * c[j] - e[j]) * u2 + (-a[j] + 3 * b1[j] - 3 * c[j] + e[j]) * u3); curve.push([z(0), z(1)]); } } curve.push(pts[n - 1]);
    const run = [0]; for (let i = 1; i < curve.length; i++) run.push(run[i - 1] + Math.hypot(curve[i][0] - curve[i - 1][0], curve[i][1] - curve[i - 1][1])); const all = run.at(-1), at = k => { const s = clamp(k) * all; let i = run.findIndex(x => x >= s); if (i < 1) i = 1; const u = (s - run[i - 1]) / (run[i] - run[i - 1] || 1); return [curve[i - 1][0] + (curve[i][0] - curve[i - 1][0]) * u, curve[i - 1][1] + (curve[i][1] - curve[i - 1][1]) * u]; };
    // how far along the road each sitting came: by pages if they are known, otherwise by time
    const paged = q.pages && R.l.some(x => x[4]), total = paged ? q.pages : q.done ? R.sec : Math.max(R.sec * 1.35, 6 * 3600), marks = []; let s = 0; for (const x of R.l) { s = paged ? Math.max(s, x[4] || s) : s + x[2]; marks.push([clamp(s / total), x]); } const here = q.done ? 1 : marks.length ? marks.at(-1)[0] : 0;
    // the country beside the road
    const land = async (name, x, y, size, a = 0.85) => { const e = await P.engraving(name, size, { ink: [92, 60, 30], dark: 0.9 }); if (e) { g.globalAlpha = a; g.drawImage(e, X(x) - size / 2, y - size / 2, size, size); g.globalAlpha = 1; } }; await land('tower', 1080, 104, 120); await land('peak', 170, 210, 170, 0.7); await land('peak', 92, 300, 110, 0.5); await land('tree', 620, 190, 110, 0.75); await land('tree', 706, 214, 84, 0.6); await land('windmill', 700, 610, 130, 0.8); await land('ship', 1006, 690, 120, 0.75); await land('cottage', 176, 500, 96, 0.8); await land('palm', 850, 700, 90, 0.6); await land('tree', 420, 560, 74, 0.6); await land('compass', 1110, 640, 0 || 92, 0.0);
    g.lineCap = 'round'; g.lineJoin = 'round'; const line = (a, b2) => { g.beginPath(); for (let i = 0; i < curve.length; i++) { const k = run[i] / all; if (k < a || k > b2) continue; g.lineTo(curve[i][0], curve[i][1]); } g.stroke(); }; g.strokeStyle = 'rgba(243,230,203,.95)'; g.lineWidth = 15; line(0, 1); g.strokeStyle = 'rgba(122,82,42,.42)'; g.lineWidth = 9; line(0, 1); g.strokeStyle = 'rgba(247,236,212,1)'; g.lineWidth = 6; line(0, 1); g.setLineDash([2, 11]); g.strokeStyle = 'rgba(110,70,34,.75)'; g.lineWidth = 3; line(here, 1); g.setLineDash([]); if (here > 0) { g.strokeStyle = '#8e2f2a'; g.lineWidth = 5; line(0, here); }
    const t = new Type(g, { rtl: L.rtl, ink: '#4a2e16' }); const put = (x, px, y, o) => { t.left = px; t.width = 0; t.line(x, 0, y, { a: 'center', ...o }); };
    // one lantern for each sitting; the longest has a fire
    const lamp = await P.art('lantern'), fire = await P.art('campfire'), shown = marks.length > 16 ? marks.filter((_, i) => i === 0 || i === marks.length - 1 || marks[i][1] === R.longest || i % Math.ceil(marks.length / 14) === 0) : marks; let last = [-999, -999];
    for (const [k, x] of shown) { const [px, py] = at(k), big = x === R.longest && marks.length > 2, im = big ? fire : lamp, z = big ? 46 : 30; g.fillStyle = 'rgba(70,40,14,.30)'; g.beginPath(); g.ellipse(px, py + 2, z * 0.30, z * 0.10, 0, 0, 7); g.fill(); if (im) { const u = z / Math.max(im.width, im.height); g.drawImage(im, px - im.width * u / 2, py + 3 - im.height * u, im.width * u, im.height * u); } if (Math.hypot(px - last[0], py - last[1]) > 58) { g.save(); g.lineWidth = 4.5; g.strokeStyle = '#f3e6cb'; g.font = t.face('figure', 12); g.textAlign = 'center'; g.direction = 'ltr'; const on = `${new Date(x[0]).getDate()}.${new Date(x[0]).getMonth() + 1}`; g.strokeText(on, px, py + 19); g.fillStyle = 'rgba(74,46,22,.92)'; g.fillText(on, px, py + 19); g.restore(); last = [px, py]; } }
    const [hx, hy] = at(here), horse = await P.art(q.done ? 'crown' : 'horse'); if (horse && (marks.length || q.done)) { const z = 62, u = z / Math.max(horse.width, horse.height); g.save(); g.translate(hx + 34 * m, hy - 8); if (m < 0 && !q.done) g.scale(-1, 1); g.drawImage(horse, -horse.width * u / 2, -horse.height * u, horse.width * u, horse.height * u); g.restore(); }
    put(w.t('Page 1', 'صفحة ١').replace('١', '1'), pts[0][0], 702, { f: 'italic', s: 17 }); put(q.pages ? w.t(`Page ${q.pages}`, `صفحة ${q.pages}`) : w.t('The last page', 'آخر صفحة'), pts[n - 1][0], 194, { f: 'italic', s: 17 });
    // the scroll with the name of the map
    const sx = X(600), sy = 92; g.fillStyle = '#fbf1da'; g.strokeStyle = 'rgba(84,52,24,.75)'; g.lineWidth = 1.4; g.beginPath(); g.moveTo(sx - 190, sy - 32); g.quadraticCurveTo(sx, sy - 46, sx + 190, sy - 32); g.lineTo(sx + 176, sy); g.lineTo(sx + 190, sy + 32); g.quadraticCurveTo(sx, sy + 18, sx - 190, sy + 32); g.lineTo(sx - 176, sy); g.closePath(); g.fill(); g.stroke(); put(q.done ? w.t('The way through the book', 'الطريق عبر الكتاب') : w.t('The way so far', 'الطريق حتى الآن'), sx, sy + 6, { f: 'title', s: 25, max: 330 });
    if (!marks.length) put(w.t('The road begins with the first page you read.', 'يبدأ الطريق مع أول صفحة تقرؤها.'), sx, sy + 66, { f: 'italic', s: 19 }); g.restore();
  } };

  /** The card in its pocket: a stamp for every time he sat down with it. */
  const card = page('card', async (g, t) => {
    ground(g); const cx = WID / 2, cw = Math.min(N, 410), x0 = cx - cw / 2, y0 = 62, ch = 560, d = dice(q.id + 'card'); g.save(); g.translate(cx, y0 + ch / 2); g.rotate(-0.012); g.translate(-cx, -(y0 + ch / 2)); g.shadowColor = 'rgba(60,34,12,.35)'; g.shadowBlur = 14; g.shadowOffsetY = 5; g.fillStyle = '#fbf4df'; g.beginPath(); g.roundRect(x0, y0, cw, ch, 7); g.fill(); g.shadowColor = 'transparent'; g.fillStyle = 'rgba(120,80,40,.55)'; g.beginPath(); g.arc(cx, y0 + 18, 5.5, 0, 7); g.fill();
    const c = new Type(g, { rtl: L.rtl, ink: '#2f2a3a' }); c.left = x0 + 22; c.width = cw - 44; const w0 = cw - 44; const a = new Type(g, { rtl: arabic(q.title), ink: '#2f2a3a' }); a.left = c.left; a.width = w0; a.line(q.title, w0 / 2, y0 + 58, { f: 'figure', s: 20, a: 'center', max: w0 }); if (q.author) a.line(q.author, w0 / 2, y0 + 80, { f: 'italic', s: 14, a: 'center', c: 'rgba(47,42,58,.7)', max: w0 });
    const cols = [[w.t('Date', 'التاريخ'), 0, 'start'], [w.t('From', 'من'), w0 * 0.40, 'start'], [w.t('Read', 'القراءة'), w0 * 0.60, 'start'], [w.t('Page', 'الصفحة'), w0, 'end']], ty = y0 + 114; for (const [s, x, al] of cols) c.line(s, x, ty, { f: 'caps', s: 10.5, track: 1.6, a: al, c: 'rgba(47,42,58,.62)' }); c.rule(0, ty + 9, w0, 1.6, '#a5422f'); const rows = 14, rh = 28, l = R.l.slice(-rows), more = R.l.length - l.length;
    for (let i = 0; i < rows; i++) { const y = ty + 9 + (i + 1) * rh; c.rule(0, y, w0, 0.8, 'rgba(70,96,140,.36)'); const x = l[i]; if (!x) continue; const day = new Date(x[0]), txt = `${day.getDate()} ${w.monthName(day).slice(0, w.ar ? 9 : 3).toUpperCase()} ${day.getFullYear()}`; g.save(); g.translate(c.X(4), y - 8); g.rotate((d() - 0.5) * 0.035 * (L.rtl ? -1 : 1)); g.globalAlpha = 0.66 + d() * 0.26; const st = new Type(g, { rtl: L.rtl, ink: i % 3 === 1 ? '#a32a2a' : '#2c3f7a' }); st.left = 0; st.width = 0; st.line(txt, 0, 0, { f: 'figure', s: 15.5, track: w.ar ? 0 : 1.1 }); g.restore(); c.line(w.time(x[0]), w0 * 0.40, y - 8, { f: 'num', s: 14 }); c.line(w.dur(x[2]), w0 * 0.60, y - 8, { f: 'num', s: 14 }); c.line(x[4] ? (x[3] !== null && x[3] !== undefined && x[4] > x[3] ? `${x[3]} – ${x[4]}` : String(x[4])) : '·', w0, y - 8, { f: 'num', s: 14, a: 'end' }); }
    if (more > 0) c.line(w.t(`and ${w.num(more)} before these`, `و${w.num(more)} قبلها`), w0 / 2, y0 + ch - 14, { f: 'italic', s: 13, a: 'center', c: 'rgba(47,42,58,.62)' }); g.restore();
    // the pocket it stands in
    const py = y0 + ch - 34, ph = 158; g.shadowColor = 'rgba(60,34,12,.30)'; g.shadowBlur = 10; g.shadowOffsetY = 3; g.fillStyle = '#d9bd8b'; g.beginPath(); g.moveTo(x0 - 16, py); g.quadraticCurveTo(cx, py + 26, x0 + cw + 16, py); g.lineTo(x0 + cw + 16, py + ph); g.lineTo(x0 - 16, py + ph); g.closePath(); g.fill(); g.shadowColor = 'transparent'; g.strokeStyle = 'rgba(110,74,34,.45)'; g.lineWidth = 1; g.stroke(); const z = new Type(g, { rtl: L.rtl, ink: '#4a3216' }); z.left = x0; z.width = cw; z.line(R.sec ? w.cap(w.long(R.sec)) : w.t('Nothing read yet', 'لم يُقرأ شيء بعد'), cw / 2, py + 82, { f: 'title', s: 25, a: 'center', max: cw - 20 }); z.line(R.l.length ? w.t(`in ${w.sittings(R.l.length)}, on ${w.days(R.days)}`, `في ${w.sittings(R.l.length)}، خلال ${w.days(R.days)}`) : w.t('Every time you read, it is stamped here.', 'كل مرة تقرأ فيها تُختم هنا.'), cw / 2, py + 110, { f: 'italic', s: 17, a: 'center', c: 'rgba(74,50,22,.82)', max: cw - 20 });
  });

  /** What he wrote down while reading. */
  const said = R.l.filter(x => x[5]).map(x => [x[0], x[5]]);
  const notes = page('notes', async (g, t) => {
    ground(g); t.line(w.t('In the margin', 'على الهامش'), 0, 112, { f: 'title', s: 36 }); t.rule(0, 130, N, 1.4, dark); let y = 172;
    if (!said.length) { for (let i = 0; i < 17; i++) t.rule(0, 178 + i * 34, N, 0.8, soft(0.16)); t.line(w.t('Lines you liked, and what you thought of them.', 'سطور أعجبتك، وما خطر لك عندها.'), 0, 170, { f: 'italic', s: 17, c: soft(0.55), max: N }); return; }
    for (const [at, s] of said.slice(-7).reverse()) { if (y > 660) break; t.line(date(at), 0, y, { f: 'caps', s: 11, track: 1.8, c: dark }); const n = new Type(g, { rtl: arabic(s), ink: INK }); n.left = SIDE; n.width = N; y += 8 + n.block(s, 0, y + 8, N, { f: 'italic', s: 19, lead: 1.42, most: 5 }) + 34; }
  });

  /** The end: how it was; or, while it lasts, when the end will come. */
  const last = page('last', async (g, t) => {
    ground(g); if (q.done) {
      t.line(w.t('What stays', 'ما بقي منه'), N / 2, 150, { f: 'title', s: 40, a: 'center' }); const st = q.rating || 0; for (let i = 0; i < 5; i++) { const x = t.X(N / 2 + (i - 2) * 46), y = 208, on = i < st; g.beginPath(); for (let k = 0; k < 16; k++) { const a = k * Math.PI / 8 - Math.PI / 2, r = k % 2 ? 8 : 17; g[k ? 'lineTo' : 'moveTo'](x + Math.cos(a) * r, y + Math.sin(a) * r); } g.closePath(); g.lineWidth = 1.2; g.strokeStyle = '#a8742c'; g.fillStyle = on ? '#d9a441' : 'rgba(0,0,0,0)'; g.fill(); g.stroke(); }
      if (q.words) { const n = new Type(g, { rtl: arabic(q.words), ink: INK }); n.left = SIDE + 20; n.width = N - 40; n.block(q.words, 0, 268, N - 40, { f: 'text', s: 20, lead: 1.55, most: 11 }); } else t.line(w.t('One sentence about it can still be written here.', 'ما زال هنا مكان لجملة عنه.'), N / 2, 300, { f: 'italic', s: 18, a: 'center', c: soft(0.6), max: N });
      flower(g, t, 640); t.line(w.t(`${w.cap(w.long(R.sec))}, ${w.days(R.days)}.`, `${w.long(R.sec)}، ${w.days(R.days)}.`), N / 2, 678, { f: 'italic', s: 18, a: 'center', max: N }); return;
    }
    const e = await P.engraving('hourglass', 190); if (e) g.drawImage(e, WID / 2 - 95, 130, 190, 190); t.line(w.t('Still to come', 'ما بقي للنهاية'), N / 2, 384, { f: 'title', s: 38, a: 'center' }); let y = 440;
    const l = R.left && R.perHour ? [w.t(`${w.num(R.left)} pages are left.`, `بقيت ${w.num(R.left)} صفحة.`), w.t(`You read about ${w.num(R.perHour)} pages an hour, so that is ${w.long(R.left / R.perHour * 3600)} more.`, `تقرأ نحو ${w.num(R.perHour)} صفحة في الساعة، أي ${w.long(R.left / R.perHour * 3600)} أخرى.`), ...(R.ends ? [w.t(`Reading as you do now, you close it on ${date(R.ends)}.`, `بهذه الوتيرة تطويه يوم ${date(R.ends)}.`)] : [])] : [q.pages ? w.t('Say at the end of a sitting which page you reached, and the end can be foretold.', 'اكتب في آخر كل جلسة رقم الصفحة التي وصلت إليها، فيُعرف متى تنتهي.') : w.t('Write down how many pages it has, and the end can be foretold.', 'اكتب عدد صفحاته، فيُعرف متى تنتهي.')]; for (const s of l) y += t.block(s, 0, y, N, { f: 'text', s: 20, lead: 1.5, a: 'center', most: 4 }) + 16;
  });
  B.pages = [lining('l0'), plate, facing, titlePage, road, null, card, notes, last, lining('l1')]; if (B.pages.length % 2) B.pages.push(lining('l2')); B.pages.push(lining('l3'), lining('l4')); B.spreads = B.pages.length / 2; B.folio = () => ''; void breathe; return B;
}
export { EMBLEMS, hash, arabic };

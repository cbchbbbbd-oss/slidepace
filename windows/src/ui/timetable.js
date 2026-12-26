// Opens a timetable in any form he gets it in: Word, Excel, PDF, a photo or screenshot, CSV, text or JSON. It is read here on the laptop and goes nowhere.
import { pdfjs } from './files.js'; import { t } from './core.js'; import { Reader, NothingFound } from '../model/timetable/reader.js'; import { Gray, pageGrids, linesOfWords, tighten } from '../model/timetable/tables.js'; import { larger, onlyWords, tilt } from '../model/timetable/picture.js'; import { stamp, clock } from '../model/time.js';

const NOTHING = 'No timetable was found in this file. Try the PDF or Word version, or use “Read it with ChatGPT” below.', letters = s => (s.match(/\p{L}/gu) ?? []).length, canvas = (w, h) => { const c = new OffscreenCanvas(w, h); return [c, c.getContext('2d', { willReadFrequently: true })]; };
/** `app`: for the lecturers he has already; `tell(share)`: how far it is, for a photo. */
export async function readTimetable(app, b, fileName, tell = () => {}) {
  const make = () => new Reader({ today: stamp(clock.now()), fileName, lecturers: app.store.knownLecturers }), is = (...x) => x.every((v, i) => b[i] === v);
  try {
    if (is(0xD0, 0xCF, 0x11, 0xE0)) throw new Error(t('This is an old Word file (.doc). Save it as .docx or PDF and try again.')); if (is(0x25, 0x50, 0x44, 0x46)) return await pdfPages(b, make(), tell); if (/\.(png|jpe?g|webp|bmp|gif|heic|avif)$/i.test(fileName) || is(0x89, 0x50, 0x4E, 0x47) || is(0xFF, 0xD8)) return await photo(new Blob([b]), make(), tell); return make().bytes(b);
  } catch (e) { throw e instanceof NothingFound ? new Error(t(NOTHING)) : e.known || e.message === t('This is an old Word file (.doc). Save it as .docx or PDF and try again.') ? e : Object.assign(new Error(t('This file could not be opened.')), { cause: e }); }
}
const gray = (ctx, w, h, scale) => { const d = ctx.getImageData(0, 0, w, h).data, g = new Uint8Array(w * h); for (let i = 0, j = 0; j < g.length; i += 4, j++) g[j] = (d[i] * 77 + d[i + 1] * 150 + d[i + 2] * 29) >> 8; return new Gray(w, h, g, scale); };

// MARK: PDF

async function pdfPages(b, reader, tell) {
  const lib = await pdfjs(), doc = await lib.getDocument({ data: b, isEvalSupported: false, stopAtErrors: false }).promise, grids = [], n = Math.min(doc.numPages, 40); let text = '';
  try {
    for (let i = 0; i < n; i++) {
      const page = await doc.getPage(i + 1), v = page.getViewport({ scale: 1 }), W = v.width, H = v.height; if (W < 50 || H < 50) continue; let words = await pdfWords(lib, page, v), image = null; const scan = words.length < 12, scale = scan ? Math.min(4, 2300 / Math.max(W, H)) : Math.min(3, 2000 / Math.max(W, H)), [c, ctx] = canvas(Math.round(W * scale), Math.round(H * scale));
      ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height); await page.render({ canvasContext: ctx, viewport: page.getViewport({ scale }) }).promise; image = gray(ctx, c.width, c.height, scale); let g; if (scan) [words, g] = await seen(image, H, i * 1e5, x => tell((i + x) / n)); else { words = tighten(words, image); g = pageGrids(words, image, H, i * 1e5); } grids.push(...g); text += linesOfWords(words) + '\n'; page.cleanup(); tell((i + 1) / n);
    }
  } finally { await doc.destroy(); } return reader.tables(grids, text);
}
/** Every word of a page and where it stands. */
async function pdfWords(lib, page, v) {
  const out = [], { items } = await page.getTextContent(), [, ctx] = canvas(8, 8); ctx.font = '20px Arial, sans-serif'; let last = null;
  for (const it of items) {
    if (!it.str) { if (it.hasEOL) last = null; continue; } const m = lib.Util.transform(v.transform, it.transform), h = Math.hypot(m[2], m[3]) || it.height || 10, y1 = m[5] + h * 0.22, y0 = m[5] - h * 0.78, whole = ctx.measureText(it.str).width || 1, at = s => m[4] + it.width * ctx.measureText(s).width / whole;
    for (const w of it.str.matchAll(/\S+/g)) { const x0 = at(it.str.slice(0, w.index)), x1 = at(it.str.slice(0, w.index + w[0].length)); if (last && w.index === 0 && Math.abs(last.y1 - y1) < h * 0.2 && x0 - last.x1 < h * 0.12 && x0 > last.x0) { last.text += w[0]; last.x1 = x1; } else { last = { text: w[0], x0, y0, x1, y1 }; out.push(last); } } if (/\s$/.test(it.str) || it.hasEOL) last = null;
  } return out;
}

// MARK: photos

async function photo(blob, reader, tell) {
  let bmp; try { bmp = await createImageBitmap(blob, { imageOrientation: 'from-image' }); } catch { throw Object.assign(new Error(t('This file could not be opened.')), { known: true }); }
  const L = Math.max(bmp.width, bmp.height), d = Math.min(1, 3200 / L), [c, ctx] = canvas(Math.round(bmp.width * d), Math.round(bmp.height * d)); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height); ctx.imageSmoothingQuality = 'high'; ctx.drawImage(bmp, 0, 0, c.width, c.height); even(ctx, c.width, c.height); let g = gray(ctx, c.width, c.height, 1); const a = tilt(g.pixels, g.width, g.height);
  // a page that lies crooked is put straight
  if (a) { ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height); ctx.translate(c.width / 2, c.height / 2); ctx.rotate(-a * Math.PI / 180); ctx.drawImage(bmp, -c.width / 2, -c.height / 2, c.width, c.height); ctx.setTransform(1, 0, 0, 1, 0, 0); even(ctx, c.width, c.height); g = gray(ctx, c.width, c.height, 1); } bmp.close(); const most = Math.max(c.width, c.height); if (most < 2200) g = new Gray(...grown(larger(g.pixels, g.width, g.height, Math.min(2.6, 2300 / most))), 1);
  g.scale = Math.max(1.2, g.width / 900); const [words, grids] = await seen(g, g.height / g.scale, 0, tell); reader.photo = true; return reader.tables(grids, linesOfWords(words));
}
const grown = ([px, w, h]) => [w, h, px], picture = async (px, w, h) => { const [c, ctx] = canvas(w, h), im = ctx.createImageData(w, h); for (let i = 0, j = 0; i < px.length; i++, j += 4) { im.data[j] = im.data[j + 1] = im.data[j + 2] = px[i]; im.data[j + 3] = 255; } ctx.putImageData(im, 0, 0); return c.convertToBlob({ type: 'image/png' }); };
/** Takes the shadow off a photo of a page: every place is made as bright as the paper around it. */
function even(ctx, w, h) {
  const im = ctx.getImageData(0, 0, w, h), d = im.data, S = 32, W = Math.ceil(w / S), H = Math.ceil(h / S), top = new Float32Array(W * H); for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const v = []; for (let j = y * S; j < Math.min(h, y * S + S); j += 3) for (let i = x * S; i < Math.min(w, x * S + S); i += 3) { const p = (j * w + i) * 4; v.push((d[p] * 77 + d[p + 1] * 150 + d[p + 2] * 29) >> 8); } v.sort((a, b) => a - b); top[y * W + x] = v[Math.floor(v.length * 0.9)] ?? 255; }
  const near = new Float32Array(W * H); let lo = 255, hi = 0; for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { let m = 0; for (let j = Math.max(0, y - 2); j <= Math.min(H - 1, y + 2); j++) for (let i = Math.max(0, x - 2); i <= Math.min(W - 1, x + 2); i++) m = Math.max(m, top[j * W + i]); near[y * W + x] = m; lo = Math.min(lo, m); hi = Math.max(hi, m); } if (hi - lo < 25) return;
  for (let y = 0; y < h; y++) { const fy = Math.min(H - 1, Math.max(0, y / S - 0.5)), a = Math.floor(fy), b = Math.min(H - 1, a + 1), v = fy - a; for (let x = 0; x < w; x++) { const fx = Math.min(W - 1, Math.max(0, x / S - 0.5)), l = Math.floor(fx), r = Math.min(W - 1, l + 1), u = fx - l, light = (near[a * W + l] * (1 - u) + near[a * W + r] * u) * (1 - v) + (near[b * W + l] * (1 - u) + near[b * W + r] * u) * v, k = 248 / Math.max(50, light), p = (y * w + x) * 4; if (k > 1.02) { d[p] = Math.min(255, d[p] * k); d[p + 1] = Math.min(255, d[p + 1] * k); d[p + 2] = Math.min(255, d[p + 2] * k); } } } ctx.putImageData(im, 0, 0);
}
/** Reads the words in a picture, finds the table, and then looks at every cell once more by itself. Gives the words and the tables. */
async function seen(image, pageHeight, firstID, tell) {
  const { createWorker } = await import(/* webpackIgnore: true */ './ocr/tesseract.esm.min.js').then(m => m.default ?? m), at = n => new URL('ocr/' + n, location.href).href, W = await createWorker(['eng', 'tur'], 1, { workerPath: at('worker.min.js'), corePath: at('tesseract-core-simd-lstm.wasm.js'), langPath: at('').replace(/\/$/, ''), workerBlobURL: false, cacheMethod: 'none', gzip: true, errorHandler: () => {} });
  try {
    const k = image.scale, lines = d => (d.blocks ?? []).flatMap(b => b.paragraphs.flatMap(p => p.lines)); await W.setParameters({ tessedit_pageseg_mode: '11', user_defined_dpi: '200' }); const { data } = await W.recognize(await picture(image.pixels, image.width, image.height), {}, { blocks: true }); tell(0.4);
    const words = lines(data).flatMap(l => l.words).filter(q => q.confidence > 20 && /[\p{L}\p{N}]/u.test(q.text)).map(q => ({ text: q.text, x0: q.bbox.x0 / k, y0: q.bbox.y0 / k, x1: q.bbox.x1 / k, y1: q.bbox.y1 / k })), grids = pageGrids(words, image, pageHeight, firstID), boxes = grids.flatMap(g => [...g.boxes].map(([id, b]) => [g, id, b])); if (!boxes.length) return [words, grids];
    const { page, ink } = onlyWords(image, boxes.map(b => b[2])), clean = await picture(page, image.width, image.height); await W.setParameters({ tessedit_pageseg_mode: '6' });
    for (const [i, [g, id, b]] of boxes.entries()) {
      tell(0.4 + 0.6 * i / boxes.length); const left = Math.round((b.x0 + 2) * k), top = Math.round((b.y0 + 2) * k), width = Math.min(image.width - left, Math.round((b.x1 - b.x0 - 4) * k)), height = Math.min(image.height - top, Math.round((b.y1 - b.y0 - 4) * k)); if (width < 20 || height < 12 || ink[i] < 25) continue;
      const { data: q } = await W.recognize(clean, { rectangle: { left, top, width, height } }, { blocks: true }), text = lines(q).map(l => l.words.filter(w => w.text === '&' || (w.confidence > 30 && /[\p{L}\p{N}]/u.test(w.text))).map(w => w.text).join(' ')).filter(Boolean).join('\n'), cells = g.rows.flat().filter(x => x.id === id); if (cells.length && q.confidence > 60 && letters(text) >= letters(cells[0].text) * 0.9) for (const x of cells) x.text = text;
    } return [words, grids];
  } finally { await W.terminate(); }
}

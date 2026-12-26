// Tables out of Word, Excel, CSV, PDF pages and photos. A table is { rows: [[{ text, id }]], before }; merged cells share the same id, so that a lecture of two hours is read once.
// (The iPad's: SlidePace/Schedule/DocumentGrid.swift and PageGrid.swift)
import { unzipSync, strFromU8 } from 'fflate'; import { dates, times, weekday, fold, trim, utcStamp } from './words.js'; import { isBreak } from './reader.js';

const NONE = { text: '', id: -1 }; export const cell = (g, r, c) => g.rows[r]?.[c] ?? NONE, columns = g => Math.max(0, ...g.rows.map(r => r.length));
const ENT = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" }, plain = s => s.replace(/&(#x[0-9a-f]+|#\d+|\w+);/gi, (a, e) => e[0] === '#' ? String.fromCodePoint(e[1] === 'x' || e[1] === 'X' ? parseInt(e.slice(2), 16) : +e.slice(1)) : ENT[e] ?? a);
/** Goes through an XML text from the front to the back. */
function xml(s, { open, close, text }) {
  const T = /<!--[\s\S]*?-->|<!\[CDATA\[([\s\S]*?)\]\]>|<\?[\s\S]*?\?>|<![^>]*>|<(\/?)([\w:.-]+)((?:\s+[\w:.-]+\s*=\s*(?:"[^"]*"|'[^']*'))*)\s*(\/?)>|([^<]+)/g;
  for (const m of s.matchAll(T)) { if (m[6] !== undefined) text?.(plain(m[6])); else if (m[1] !== undefined) text?.(m[1]); else if (m[3]) { if (m[2]) close?.(m[3]); else { open?.(m[3], Object.fromEntries([...m[4].matchAll(/([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)].map(a => [a[1], plain(a[2] ?? a[3])]))); if (m[5]) close?.(m[3]); } } }
}
const unzip = b => { try { return unzipSync(b, { filter: f => /\.xml$/.test(f.name) && f.originalSize < 60e6 }); } catch { return null; } };
const tidy = s => s.replaceAll('\u00a0', ' ').split('\n').map(l => l.split(' ').filter(Boolean).join(' ')).filter(Boolean).join('\n');

/** The tables of word/document.xml, merged cells kept merged. */
function word(x) {
  const grids = [], stack = [], top = () => stack[stack.length - 1]; let all = '', recent = '', para = '', inText = false, skip = 0, next = 0; const add = s => { if (stack.length) top().text += s; else para += s; };
  xml(x, {
    open(e, a) { if (e === 'mc:Fallback') { skip++; return; } if (skip) return; const t = top(); switch (e) {
      case 'w:tbl': stack.push({ rows: [], row: [], text: '', span: 1, goesOn: false, before: recent }); recent = ''; break; case 'w:tr': if (t) t.row = []; break; case 'w:gridBefore': if (t) for (let i = 0; i < Math.min(+a['w:val'] || 0, 40); i++) t.row.push(NONE); break;
      case 'w:tc': if (t) { t.text = ''; t.span = 1; t.goesOn = false; } break; case 'w:gridSpan': if (t) t.span = Math.max(1, Math.min(40, +a['w:val'] || 1)); break; case 'w:vMerge': if (t) t.goesOn = (a['w:val'] ?? 'continue') !== 'restart'; break;
      case 'w:t': inText = true; break; case 'w:tab': add(' '); break; case 'w:br': case 'w:cr': add('\n'); break; case 'w:noBreakHyphen': add('-'); break; } },
    text(s) { if (inText && !skip) add(s); },
    close(e) { if (e === 'mc:Fallback') { skip--; return; } if (skip) return; const t = top(); switch (e) {
      case 'w:t': inText = false; break; case 'w:p': if (!t) { all += para + '\n'; if (para.trim()) recent += para + '\n'; para = ''; } else t.text += '\n'; break;
      case 'w:tc': { if (!t) break; const col = t.row.length; let c = { text: tidy(t.text), id: next++ }; const above = t.rows[t.rows.length - 1]; if (t.goesOn && above && col < above.length) c = above[col]; for (let i = 0; i < t.span; i++) t.row.push(c); break; }
      case 'w:tr': if (t) t.rows.push(t.row); break;
      case 'w:tbl': { if (!t) break; stack.pop(); grids.push({ rows: t.rows, before: t.before }); const flat = t.rows.map(r => { const seen = new Set(); return r.filter(c => !seen.has(c.id) && seen.add(c.id)).map(c => c.text).join(' | '); }).join('\n'); if (stack.length) top().text += flat; else all += flat + '\n'; } } },
  }); return { grids, all };
}
export function docx(b) { const z = unzip(b); if (!z?.['word/document.xml']) return null; const d = word(strFromU8(z['word/document.xml'])); let head = ''; for (const n of Object.keys(z)) if (n.startsWith('word/header')) head += word(strFromU8(z[n])).all + '\n'; return { grids: d.grids, text: head + d.all }; }

/** Every sheet of an Excel file is a table. */
export function xlsx(b) {
  const z = unzip(b); if (!z) return null; const shared = [], dateStyles = new Set(), get = n => z[n] ? strFromU8(z[n]) : null; let s = get('xl/sharedStrings.xml');
  if (s) { let cur = '', inT = false, ph = false; xml(s, { open(e) { if (e === 'si') cur = ''; else if (e === 't') inT = true; else if (e === 'rPh') ph = true; }, text(x) { if (inT && !ph) cur += x; }, close(e) { if (e === 'si') shared.push(cur); else if (e === 't') inT = false; else if (e === 'rPh') ph = false; } }); }
  if ((s = get('xl/styles.xml'))) { const formats = {}; let inXfs = false, i = 0; xml(s, { open(e, a) { if (e === 'numFmt') formats[+a.numFmtId] = a.formatCode ?? ''; if (e === 'cellXfs') inXfs = true; if (e === 'xf' && inXfs) { const id = +a.numFmtId || 0, f = (formats[id] ?? '').toLowerCase(); if ((id >= 14 && id <= 17) || id === 22 || (f.includes('d') && f.includes('m')) || f.includes('yy')) dateStyles.add(i); i++; } }, close(e) { if (e === 'cellXfs') inXfs = false; } }); }
  const sheets = Object.keys(z).filter(n => /^xl\/worksheets\/sheet\d*\.xml$/.test(n)).sort((a, c) => (+a.replace(/\D/g, '') || 0) - (+c.replace(/\D/g, '') || 0)); if (!sheets.length) return null; const grids = []; let text = '';
  for (const n of sheets) { const g = sheet(get(n), shared, dateStyles), seen = new Set(); grids.push(g); text += g.rows.map(r => r.filter(c => c.text && !seen.has(c.id) && seen.add(c.id)).map(c => c.text).join(' | ')).join('\n') + '\n'; } return { grids, text };
}
const position = s => { let c = 0, r = 0; for (const ch of s) { const u = ch.charCodeAt(0); if (u >= 65 && u <= 90) c = c * 26 + u - 64; else if (u >= 48 && u <= 57) r = r * 10 + u - 48; } return [Math.max(0, r - 1), Math.max(0, c - 1)]; };
function sheet(x, shared, dateStyles) {
  const cells = new Map(), merges = []; let ref = [0, 0], type = '', style = 0, value = '', inV = false, maxR = -1, maxC = -1;
  xml(x, { open(e, a) { if (e === 'c') { ref = position(a.r ?? 'A1'); type = a.t ?? ''; style = +a.s || 0; value = ''; } else if (e === 'v' || e === 't') inV = true; else if (e === 'mergeCell') { const p = (a.ref ?? '').split(':').map(position); if (p.length === 2) merges.push([...p[0], ...p[1]]); } }, text(s) { if (inV) value += s; },
    close(e) { if (e === 'v' || e === 't') inV = false; if (e !== 'c' || ref[0] >= 3000 || ref[1] >= 200) return; let s = value; if (type === 's') s = shared[+value] ?? ''; else if ((!type || type === 'n') && dateStyles.has(style)) { const n = +value; if (value && n > 20000 && n < 80000) s = utcStamp((Math.floor(n) - 25569) * 864e5 + 432e5); } s = s.trim(); if (s) { cells.set(ref[0] * 1000 + ref[1], s); maxR = Math.max(maxR, ref[0]); maxC = Math.max(maxC, ref[1]); } } });
  if (maxR < 0) return { rows: [], before: '' }; const rows = Array.from({ length: maxR + 1 }, (_, r) => Array.from({ length: maxC + 1 }, (_, c) => ({ text: cells.get(r * 1000 + c) ?? '', id: r * 1000 + c }))); for (const [a, b, c, d] of merges) if (a <= maxR && b <= maxC) { const t = rows[a][b]; for (let r = a; r <= Math.min(c, maxR); r++) for (let k = b; k <= Math.min(d, maxC); k++) rows[r][k] = t; } return { rows, before: '' };
}
export function csv(text) {
  const head = text.slice(0, 2000), n = c => head.split(c).length, by = [',', ';', '\t'].reduce((a, b) => n(b) > n(a) ? b : a), rows = []; let row = [], cur = '', quoted = false, id = 0; const end = () => { row.push({ text: cur.trim(), id: id++ }); cur = ''; };
  for (let i = 0; i < text.length; i++) { const ch = text[i]; if (quoted) { if (ch === '"') { if (text[i + 1] === '"') { cur += '"'; i++; } else quoted = false; } else cur += ch; } else if (ch === '"') quoted = true; else if (ch === by) end(); else if (ch === '\n' || ch === '\r') { if (ch === '\r' && text[i + 1] === '\n') i++; end(); rows.push(row); row = []; } else cur += ch; }
  if (cur || row.length) { end(); rows.push(row); } return { rows: rows.filter(r => r.some(c => c.text)), before: '' };
}

// MARK: a page: words and where they stand. Origin at the top left. A word: { text, x0, y0, x1, y1 }

const cx = w => (w.x0 + w.x1) / 2, cy = w => (w.y0 + w.y1) / 2, high = w => w.y1 - w.y0, mean = l => l.reduce((a, b) => a + b, 0) / l.length;
/** The page as a grey picture, to see where the lines of the table are. `scale`: pixels for each unit of the page. */
export class Gray {
  constructor(width, height, pixels, scale = 1) { Object.assign(this, { width, height, pixels, scale }); }
  v(x, y) { return x >= 0 && y >= 0 && x < this.width && y < this.height ? this.pixels[y * this.width + x] : 255; }
  /** How much of the way from x0 to x1 has a thin line at height y (0 … 1). */
  horizontal(y, x0, x1) { const s = this.scale, p = Math.round(y * s), a = Math.trunc(x0 * s), b = Math.trunc(x1 * s); if (b <= a + 4) return 0; let hit = 0, n = 0; const d = Math.max(3, Math.trunc(2.2 * s)), step = Math.max(1, Math.trunc((b - a) / 160)); for (let x = a; x <= b; x += step) { n++; const c = this.v(x, p), u = this.v(x, p - d), l = this.v(x, p + d); if ((u - c > 14 && l - c > 14) || (c < 90 && u > 130 && l > 130)) hit++; } return hit / n; }
  vertical(x, y0, y1) { const s = this.scale, p = Math.round(x * s), a = Math.trunc(y0 * s), b = Math.trunc(y1 * s); if (b <= a + 4) return 0; let hit = 0, n = 0; const d = Math.max(3, Math.trunc(2.2 * s)), step = Math.max(1, Math.trunc((b - a) / 160)); for (let y = a; y <= b; y += step) { n++; const c = this.v(p, y), u = this.v(p - d, y), l = this.v(p + d, y); if ((u - c > 14 && l - c > 14) || (c < 90 && u > 130 && l > 130)) hit++; } return hit / n; }
  /** Top and bottom of the writing around the middle of a box. */
  ink(x0, x1, y0, y1) {
    const s = this.scale, a = Math.trunc(x0 * s), b = Math.trunc(x1 * s), top = Math.trunc(y0 * s), bottom = Math.trunc(y1 * s), mid = Math.trunc((top + bottom) / 2); if (!(b > a + 2 && bottom > top + 4)) return null; const paper = this.v(a - 1, mid);
    const written = y => { let n = 0; for (let x = a; x <= b; x++) if (Math.abs(this.v(x, y) - paper) > 40) n++; return n > 0 && n * 10 < (b - a + 1) * 9; }, gap = Math.max(1, Math.trunc((bottom - top) / 12)); let start = null; for (let k = 0; k <= Math.trunc((bottom - top) / 3) && start === null; k++) start = written(mid - k) ? mid - k : written(mid + k) ? mid + k : null; if (start === null) return null;
    let up = start, down = start; for (;;) { let y = null; for (let k = 1; k <= gap && y === null; k++) if (up - k >= top && written(up - k)) y = up - k; if (y === null) break; up = y; } for (;;) { let y = null; for (let k = 1; k <= gap && y === null; k++) if (down + k <= bottom && written(down + k)) y = down + k; if (y === null) break; down = y; } return [up / s, (down + 1) / s];
  }
  all(a, b) { const i = Math.round(a * this.scale), j = Math.round(b * this.scale), out = []; for (let k = i; k <= j; k++) out.push(k / this.scale); return out; }
  cluster(v, gap) { const out = []; let cur = []; for (const x of v) { if (cur.length && x - cur[cur.length - 1] > gap) { out.push(mean(cur)); cur = []; } cur.push(x); } if (cur.length) out.push(mean(cur)); return out; }
  lines(y0, y1, x0, x1, least = 0.8) { return this.cluster(this.all(y0, y1).filter(y => this.horizontal(y, x0, x1) >= least), 3 / this.scale); }
  uprights(x0, x1, y0, y1, least = 0.8) { return this.cluster(this.all(x0, x1).filter(x => this.vertical(x, y0, y1) >= least), 3 / this.scale); }
}
/** Pulls each box in to the ink that is really on the page. */
export const tighten = (words, image) => words.map(w => { const i = image.ink(w.x0, w.x1, w.y0, w.y1); return i && i[1] - i[0] > high(w) * 0.3 ? { ...w, y0: i[0], y1: i[1] } : w; });
/** Words on one line that belong together. */
export function runs(words) { const out = []; for (const w of [...words].sort((a, b) => Math.abs(cy(a) - cy(b)) > Math.min(high(a), high(b)) * 0.5 ? cy(a) - cy(b) : a.x0 - b.x0)) { const l = out[out.length - 1], h = l && Math.max(high(l), high(w)); if (l && Math.abs(cy(l) - cy(w)) < h * 0.5 && w.x0 - l.x1 < h * 0.75 && w.x0 >= l.x0) { l.text += ' ' + w.text; l.x1 = Math.max(l.x1, w.x1); l.y0 = Math.min(l.y0, w.y0); l.y1 = Math.max(l.y1, w.y1); } else out.push({ ...w }); } return out; }
/** The words of one cell, put back into lines. */
export function linesOfWords(words) { const rows = []; for (const w of [...words].sort((a, b) => cy(a) - cy(b))) { const l = rows[rows.length - 1], ref = l?.[0]; if (ref && Math.abs(cy(ref) - cy(w)) < Math.max(high(ref), high(w)) * 0.5) l.push(w); else rows.push([w]); } return rows.map(r => r.sort((a, b) => a.x0 - b.x0).map(w => w.text).join(' ')).join('\n'); }
function centresOf(items) { const g = []; for (const w of [...items].sort((a, b) => cx(a) - cx(b))) { const l = g[g.length - 1], a = l?.[l.length - 1]; if (a && (w.x0 < a.x1 + 3 || Math.abs(cx(w) - cx(a)) < 12)) l.push(w); else g.push([w]); } return g.map(l => mean(l.map(cx))); }
function startsOf(items) { const out = []; for (const w of [...items].sort((a, b) => a.x0 - b.x0)) if (!out.length || w.x0 - out[out.length - 1] >= 14) out.push(w.x0); return out; }

/** Rebuilds a timetable from where the words sit on the page. */
export function pageGrids(words, image, pageHeight, firstID = 0) {
  const all = runs(words), folded = all.map(w => fold(w.text)), isTime = folded.map(f => f.length < 26 && times(f).length > 0), isDay = folded.map(f => f.length < 40 && (dates(f).length > 0 || weekday(f).length > 0) && !times(f).length);
  // headings: two or more days side by side, with hours underneath on the left
  let heads = []; all.forEach((w, i) => { if (!isDay[i]) return; const h = heads.find(x => Math.abs((x.y0 + x.y1) / 2 - cy(w)) < Math.max(high(w), 6) * 2.4); if (h) { h.items.push(w); h.y0 = Math.min(h.y0, w.y0); h.y1 = Math.max(h.y1, w.y1); } else heads.push({ y0: w.y0, y1: w.y1, items: [w] }); }); heads = heads.filter(h => centresOf(h.items).length >= 3).sort((a, b) => a.y0 - b.y0); const out = []; let id = firstID;
  heads.forEach((h, n) => {
    const limit = n + 1 < heads.length ? heads[n + 1].y0 - 2 : pageHeight; let centres = centresOf(h.items); const left = centres[0] - (centres[1] - centres[0]) * 0.5; let hours = all.filter((w, i) => isTime[i] && cx(w) < left && w.y0 > h.y0 && w.y1 < limit).sort((a, b) => cy(a) - cy(b)); const merged = [];
    // "08.30-09.20" may be written on two lines
    for (const t of hours) { const l = merged[merged.length - 1]; if (l && t.y0 - l.y1 < high(t) * 0.7 && !times(fold(l.text))[0]?.end) merged[merged.length - 1] = { text: trim(l.text, '-–') + ' - ' + t.text, x0: Math.min(l.x0, t.x0), y0: l.y0, x1: Math.max(l.x1, t.x1), y1: t.y1 }; else merged.push(t); } hours = merged; if (hours.length < 2) return;
    const tx0 = Math.min(...hours.map(t => t.x0)), tx1 = Math.max(...hours.map(t => t.x1)), N = centres.length, step = (centres[N - 1] - centres[0]) / (N - 1), headY0 = h.y0 - 1, headY1 = hours[0].y0 - 1;
    // where the columns end: at a drawn line between two headings, or half way
    const upright = (a, b) => image ? image.uprights(a, b, headY0, Math.max(headY1, headY0 + 8), 0.75).reduce((x, y) => x === null || Math.abs(y - (a + b) / 2) < Math.abs(x - (a + b) / 2) ? y : x, null) : null; let edges = [upright(tx1, centres[0] - step * 0.15) ?? Math.max(tx1 + 1, centres[0] - step * 0.5)]; for (let i = 1; i < N; i++) edges.push(upright(centres[i - 1] + step * 0.12, centres[i] - step * 0.12) ?? (centres[i - 1] + centres[i]) / 2); edges.push(upright(centres[N - 1] + step * 0.12, centres[N - 1] + step * 0.85) ?? centres[N - 1] + step * 0.52);
    // text pushed to the left with no lines drawn: columns start where their headings start
    const starts = startsOf(h.items); if (!image && starts.length === N && starts.filter(s => words.filter(w => cy(w) > h.y1 && cy(w) < limit && Math.abs(w.x0 - s) < 2).length >= 3).length * 5 >= N * 4) edges = [...starts.map(s => s - 3), starts[N - 1] + step - 3]; centres = centres.map((_, i) => (edges[i] + edges[i + 1]) / 2);
    // where the rows end, from the lines in the column of the hours
    const T = hours.length, last = hours[T - 1], rowH = T > 1 ? (cy(last) - cy(hours[0])) / (T - 1) : 40, pairs = hours.slice(1).map((b, i) => [hours[i], b]); let ys = [], drawn = false;
    if (image) {
      ys = image.lines(Math.max(0, h.y0 - 4), Math.min(limit, pageHeight), tx0 + 1, tx1 - 1, 0.85).filter(y => !hours.some(t => Math.abs(y - cy(t)) < high(t) * 0.3)); const parts = ([a, b]) => ys.some(y => y > cy(a) && y < cy(b)); drawn = pairs.filter(parts).length >= T - 1 - Math.trunc(T / 3);
      // a low row can hide its line behind the hours: it is looked for across the page, else half way
      if (drawn) { for (const p of pairs) if (!parts(p)) { const [a, b] = p, best = image.all(cy(a) + high(a) * 0.3, cy(b) - high(b) * 0.3).map(y => [y, mean(Array.from({ length: N }, (_, c) => image.horizontal(y, edges[c] + step * 0.06, edges[c + 1] - step * 0.06)))]).reduce((x, y) => !x || y[1] >= x[1] ? y : x, null); ys.push(best && best[1] >= 0.4 ? best[0] : (cy(a) + cy(b)) / 2); } ys.sort((a, b) => a - b); }
    }
    if (!drawn) {
      // no lines: are the hours written at the top of their row, or in the middle of it?
      const body = words.filter(w => cx(w) > edges[0] && cx(w) < edges[N]).filter(w => w.y0 > h.y1 - 1).map(w => w.y0), top = body.length ? Math.min(...body) : 0; if (Math.abs(top - hours[0].y0) < high(hours[0]) * 0.6) ys = [...hours.map(t => t.y0 - high(t) * 0.25), last.y0 + rowH]; else ys = [cy(hours[0]) - (cy(hours[1]) - cy(hours[0])) / 2, ...pairs.map(([a, b]) => (cy(a) + cy(b)) / 2), cy(last) + rowH / 2];
    } else { ys = ys.filter(y => y > h.y1 - 2); if (ys.length && ys[0] > cy(hours[0])) ys.unshift((h.y1 + hours[0].y0) / 2); if (ys[ys.length - 1] < cy(last)) ys.push(cy(last) + rowH / 2); const i = ys.findIndex((y, k) => k > 0 && y - ys[k - 1] > rowH * 2.6 && ys[k - 1] > cy(last)); if (i > 0) ys = ys.slice(0, i); }
    if (ys.length < 3) return; const nR = ys.length - 1, ids = Array.from({ length: nR }, (_, r) => Array.from({ length: N }, (_, c) => id + r * N + c)); id += nR * N + 1;
    // cells without a line between them are one cell
    if (drawn && image) { const line = (y, c) => { for (let k = -4; k <= 4; k++) if (image.horizontal(y + k / image.scale, edges[c] + step * 0.06, edges[c + 1] - step * 0.06) >= 0.45) return true; return false; }, text = (r, c) => linesOfWords(words.filter(w => cy(w) > ys[r] && cy(w) < ys[r + 1] && cx(w) > edges[c] && cx(w) < edges[c + 1])); for (let c = 0; c < N; c++) for (let r = 1; r < nR; r++) if (!line(ys[r], c) && !isBreak(text(r - 1, c))) ids[r][c] = ids[r - 1][c]; }
    const texts = new Map(); for (const w of words) { if (!(cy(w) > ys[0] && cy(w) < ys[nR] && cx(w) > edges[0] && cx(w) < edges[N])) continue; let r = 0, c = 0; while (r < nR && cy(w) >= ys[r + 1]) r++; while (c < N && cx(w) >= edges[c + 1]) c++; if (r >= nR || c >= N) continue; const k = ids[r][c]; if (!texts.has(k)) texts.set(k, []); texts.get(k).push(w); }
    const rows = [[NONE, ...Array.from({ length: N }, (_, c) => ({ text: h.items.filter(w => cx(w) > edges[c] && cx(w) < edges[c + 1]).sort((a, b) => cy(a) - cy(b)).map(w => w.text).join('\n'), id: ++id }))]];
    for (let r = 0; r < nR; r++) rows.push([{ text: hours.filter(t => cy(t) > ys[r] && cy(t) < ys[r + 1]).map(t => t.text).join(' '), id: ++id }, ...Array.from({ length: N }, (_, c) => ({ text: linesOfWords(texts.get(ids[r][c]) ?? []), id: ids[r][c] }))]);
    // where each cell lies on the page, for a second look at a photo
    const boxes = new Map(); for (let r = 0; r < nR; r++) for (let c = 0; c < N; c++) { const k = ids[r][c], b = boxes.get(k); if (b) b.y1 = ys[r + 1]; else boxes.set(k, { x0: edges[c], y0: ys[r], x1: edges[c + 1], y1: ys[r + 1] }); }
    out.push({ rows, boxes, before: all.filter(w => w.y1 <= h.y0 + 1 && (n === 0 || w.y0 > heads[n - 1].y1)).map(w => w.text).join('\n') });
  }); return out;
}

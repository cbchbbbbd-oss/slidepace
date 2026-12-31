// Setting type on a page: a small typesetter for the canvas, with real justified columns.
import hyphenate from 'hyphen/en/index.js';

const { hyphenateSync } = hyphenate;
export const INK = '#2a201a', PAPER = '#f8efde', NEWS = '#f2ecdf';
export const W = 600, H = 800;

// face: [latin, arabic, how much larger the arabic one is set, how much larger the latin one: Garamond is small on its body]
const FACES = {
  text: ['SPBook', 'SPNaskh', 1.14, 1.19], bold: ['SPBookBold', 'SPNaskhBold', 1.14, 1.19], italic: ['SPBookItalic', 'SPNaskh', 1.10, 1.19],
  title: ['SPFraunces', 'SPKufi', 0.94], figure: ['SPFraunces', 'SPNaskhBold', 1.05], num: ['SPFraunces', 'SPFraunces', 1],
  caps: ['SPCinzel', 'SPAlexandria', 0.98], head: ['SPHeadline', 'SPNaskhBold', 1.04], sub: ['SPHeadlineItalic', 'SPNaskhBold', 1.0],
  mast: ['SPMasthead', 'SPKufi', 0.86], code: ['SPChakra', 'SPChakra', 1],
};
export const FONTS = ['SPBook', 'SPBookBold', 'SPBookItalic', 'SPNaskh', 'SPNaskhBold', 'SPFraunces', 'SPKufi', 'SPCinzel', 'SPAlexandria', 'SPHeadline', 'SPHeadlineItalic', 'SPMasthead', 'SPChakra'];
export const loadFonts = () => Promise.all(FONTS.map(f => document.fonts.load(`20px ${f}`, 'Aa1²ابج')));

export const rgba = (hex, a = 1) => { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16},${n >> 8 & 255},${n & 255},${a})`; };
export const soft = (a = 0.66) => rgba(INK, a);

export class Type {
  /** @param rtl an Arabic page: x is counted from the right, and everything that leans to one side leans to the other */
  constructor(ctx, { rtl = false, ink = INK } = {}) { this.c = ctx; this.rtl = rtl; this.ink = ink; this.left = 0; this.width = W; }

  /** Logical x (from the edge where reading begins) to a place on the page. */
  X(x) { return this.rtl ? this.left + this.width - x : this.left + x; }
  face(f, s) { const [l, a, k, n = 1] = FACES[f]; return this.rtl ? `${s * k}px ${a}` : `${s * n}px ${l}`; }

  measure(t, f, s, track = 0) {
    this.c.font = this.face(f, s);
    return this.c.measureText(t).width + (this.rtl ? 0 : track * Math.max(0, t.length - 1));
  }

  /** One line. `y` is its baseline. `max`: it gets smaller until it fits. Returns the width. */
  line(t, x, y, { f = 'text', s = 16, c = this.ink, a = 'start', track = 0, max = 0, min = 0.5 } = {}) {
    t = String(t);
    let w = this.measure(t, f, s, track);
    if (max && w > max) { const k = Math.max(min, max / w); s *= k; track *= k; w = this.measure(t, f, s, track); if (w > max) { while (t.length > 2 && this.measure(t + '…', f, s, track) > max) t = t.slice(0, -1).trimEnd(); t += '…'; w = this.measure(t, f, s, track); } }
    const g = this.c;
    g.font = this.face(f, s); g.fillStyle = c; g.textBaseline = 'alphabetic'; g.direction = this.rtl ? 'rtl' : 'ltr';
    const at = this.X(x);
    // the left end of the text
    const from = a === 'center' ? at - w / 2 : (a === 'start') !== this.rtl ? at : at - w;
    if (track && !this.rtl) {
      g.textAlign = 'left';
      let q = from;
      for (const ch of t) { g.fillText(ch, q, y); q += g.measureText(ch).width + track; }
    } else if (this.rtl) { g.textAlign = 'right'; g.fillText(t, from + w, y); } else { g.textAlign = 'left'; g.fillText(t, from, y); }
    return w;
  }

  /** Several pieces after each other on one line: [[text, {f, s, c}], …] */
  run(parts, x, y) { for (const [t, o] of parts) x += this.line(t, x, y, o); return x; }

  /** Breaks a text into ragged lines. */
  wrap(t, w, f, s) {
    const out = []; let line = '';
    for (const word of String(t).split(/[ \t\n]+/)) {
      const next = line ? line + ' ' + word : word;
      if (line && this.measure(next, f, s) > w) { out.push(line); line = word; } else line = next;
    }
    if (line) out.push(line);
    return out;
  }

  /** Lines of nearly the same length, without a lost word at the end: for titles. */
  even(t, w, f, s) { const l = this.wrap(t, w, f, s); if (l.length < 2) return l; let best = l; for (let q = w * 0.97; q > w * 0.40; q -= w * 0.03) { const n = this.wrap(t, q, f, s); if (n.length !== l.length || n.some(z => this.measure(z, f, s) > w)) break; best = n; } return best; }

  /** A block of ragged text. `y` is the top. Shrinks to at most `most` lines. Returns its height. */
  block(t, x, y, w, { f = 'text', s = 16, lead = 1.4, c = this.ink, a = 'start', most = 99, min = 0.62 } = {}) {
    let size = s, l = this.wrap(t, w, f, size);
    const fits = () => l.length <= most && l.every(q => this.measure(q, f, size) <= w + 1);
    while (!fits() && size > s * min) { size *= 0.96; l = this.wrap(t, w, f, size); }
    if (l.length > most) { l = l.slice(0, most); l[most - 1] = l[most - 1].replace(/[\s,.;:]+$/, '') + '…'; }
    const step = size * lead;
    l.forEach((q, i) => this.line(q, a === 'center' ? x + w / 2 : a === 'end' ? x + w : x, y + step * i + step * 0.5 + size * 0.34, { f, s: size, c, a, max: w }));
    return step * l.length;
  }

  // MARK: justified text

  /** Pieces of text that can end a line, with their widths. */
  pieces(t, f, s) {
    const out = [], g = this.c;
    g.font = this.face(f, s);
    const wide = q => g.measureText(q).width;
    let tokens = t.split(/[ \t\n]+/).filter(Boolean);
    if (this.rtl) {
      // words in Latin letters are read the other way round, so those that stand together stay together
      const l = []; for (const q of tokens) { if (l.length && /[A-Za-z0-9]$/.test(l[l.length - 1]) && /[A-Za-z]/.test(l[l.length - 1]) && /^[A-Za-z0-9]/.test(q) && !/^\d+[:.]\d/.test(q) && l[l.length - 1].length + q.length < 34) l[l.length - 1] += ' ' + q; else l.push(q); }
      tokens = l;
    }
    for (const word of tokens) {
      const parts = this.rtl || word.length < 6 ? [word] : hyphenateSync(word).split('\u00ad');
      let before = '';
      const all = wide(word);
      parts.forEach((p, i) => { const so = before + p, w = (i === parts.length - 1 ? all : wide(so)) - wide(before); out.push({ t: p, w, glue: i === parts.length - 1, hyphen: i < parts.length - 1 && !/-$/.test(p) }); before = so; });
    }
    return { list: out, space: wide(' '), dash: wide('-') };
  }

  /** Breaks a paragraph so that the spaces of all its lines together are as even as they can be. `width(i)`: how wide line i may be. */
  breaks({ list, space, dash }, width) {
    const n = list.length, best = [{ at: 0, line: 0, cost: 0, from: null }];
    let open = [best[0]], end = null;
    const cum = [0], gaps = [0];
    list.forEach((p, i) => { cum.push(cum[i] + p.w); gaps.push(gaps[i] + (p.glue ? 1 : 0)); });
    for (let j = 1; j <= n; j++) {
      const p = list[j - 1], last = j === n;
      if (!p.glue && !p.hyphen && !last) continue;
      let pick = new Map();
      const keep = [];
      for (const q of open) {
        const w = width(q.line), natural = cum[j] - cum[q.at] + (p.glue || last ? 0 : dash), k = gaps[j] - gaps[q.at] - (p.glue ? 1 : 0), full = natural + k * space;
        const slack = w - full, room = k * space;
        // too much for the line, even with narrow spaces
        if (slack < -room * 0.28 - 0.01) { if (j - q.at < 60) { if (q.at === j - 1 || k === 0) { /* a word wider than the line stands alone */ const c = q.cost + 5000; add(pick, { at: j, line: q.line + 1, cost: c, from: q, r: 0 }); } } continue; }
        keep.push(q);
        let r = last ? Math.min(0, slack / (room || 1)) : slack / (room || 0.001), bad;
        if (last) bad = 0; else bad = 100 * Math.pow(Math.abs(r) / (r < 0 ? 0.28 : 0.9), 3);
        bad = Math.min(bad, 20000);
        let cost = q.cost + Math.pow(1 + bad, 2) / 100 + (p.hyphen && !last ? 60 + (q.hyphen ? 300 : 0) : 0);
        if (last && natural < w * 0.12 && q.line > 0) cost += 400;      // no orphaned scrap at the end
        add(pick, { at: j, line: q.line + 1, cost, from: q, r, hyphen: p.hyphen && !p.glue });
      }
      open = keep;
      for (const b of pick.values()) { open.push(b); if (last && (!end || b.cost < end.cost)) end = b; }
      if (!open.length) break;
    }
    const lines = [];
    for (let b = end; b && b.from; b = b.from) lines.unshift({ a: b.from.at, b: b.at, r: b.r, hyphen: b.hyphen });
    return lines;
    function add(m, b) { const o = m.get(b.line); if (!o || b.cost < o.cost) m.set(b.line, b); }
  }

  /**
   * Justified text in one or more columns, with a drop cap if wanted. `y` is the top. Returns the height.
   * `most`: no higher than this; whole sentences are left out at the end.
   */
  columns(text, x, y, w, { f = 'text', s = 15, lead = 1.42, cols = 1, gap = 20, cap = false, capc = null, most = 1e9, rule = true, c = this.ink, indent = 18, draw = true } = {}) {
    const step = Math.round(s * (this.rtl ? lead * 1.1 : lead) * 2) / 2, cw = (w - gap * (cols - 1)) / cols, paras = String(text).split('\n').filter(q => q.trim());
    const first = cap && !this.rtl && /^[A-Za-z0-9“]/.test(paras[0]) ? paras[0][0] : null;
    const capSize = (step * 2 + s * 0.66) / 0.708, capWidth = first ? this.measure(first, 'head', capSize) + 7 : 0;
    const body = first ? [paras[0].slice(1), ...paras.slice(1)] : paras;
    let set;
    for (;;) {
      set = []; let at = 0;
      body.forEach((q, i) => {
        const inset = i === 0 ? 0 : indent, pc = this.pieces(q, f, s), base = at;
        const width = k => cw - (base + k < 3 ? capWidth : 0) - (k === 0 ? inset : 0);
        const l = this.breaks(pc, width);
        l.forEach((b, k) => set.push({ pc, ...b, last: k === l.length - 1, w: width(k), x: (base + k < 3 ? capWidth : 0) + (k === 0 ? inset : 0) }));
        at += l.length;
      });
      const per = Math.ceil(set.length / cols);
      if (per * step <= most) break;
      const p = body[body.length - 1], cut = p.slice(0, -2).lastIndexOf('. ');
      if (cut > 0) body[body.length - 1] = p.slice(0, cut + 1); else if (body.length > 1) body.pop(); else break;
    }
    const per = Math.max(first ? 3 : 1, Math.ceil(set.length / cols)), tall = per * step;
    if (!draw) return tall;
    if (first) this.line(first, x - 1, y + step * 2.5 + s * 0.34, { f: 'head', s: capSize, c: capc ?? c });
    set.forEach((l, i) => {
      const col = Math.floor(i / per), row = i % per;
      this.set(l, x + col * (cw + gap) + l.x, y + row * step + step * 0.5 + s * 0.34, f, s, c);
    });
    if (rule && cols > 1) { this.c.fillStyle = soft(0.22); for (let i = 1; i < cols; i++) this.c.fillRect(this.X(x + i * (cw + gap) - gap / 2) - 0.5, y + 2, 1, tall - 4); }
    return tall;
  }

  /** One justified line. */
  set(l, x, y, f, s, c) {
    const g = this.c, { list, space } = l.pc;
    g.font = this.face(f, s); g.fillStyle = c; g.textBaseline = 'alphabetic'; g.direction = this.rtl ? 'rtl' : 'ltr'; g.textAlign = this.rtl ? 'right' : 'left';
    const words = []; let word = '';
    for (let i = l.a; i < l.b; i++) { word += list[i].t; if (list[i].glue || i === l.b - 1) { words.push(word + (i === l.b - 1 && l.hyphen ? '-' : '')); word = ''; } }
    const wide = words.map(q => g.measureText(q).width), natural = wide.reduce((a, b) => a + b, 0), gaps = words.length - 1;
    const room = gaps ? (l.last ? Math.min(space, (l.w - natural) / gaps) : (l.w - natural) / gaps) : 0;
    let q = x;
    words.forEach((t, i) => { g.fillText(t, this.X(q), y); q += wide[i] + room; });
  }

  rule(x, y, w, h = 1, c = this.ink) { this.c.fillStyle = c; this.c.fillRect(this.rtl ? this.X(x + w) : this.X(x), y, w, h); }
  hair(x, y, w) { this.rule(x, y, w, 1, soft(0.22)); }
  box(x, y, w, h, t = 1, c = this.ink) { this.c.strokeStyle = c; this.c.lineWidth = t; this.c.strokeRect((this.rtl ? this.X(x + w) : this.X(x)) + t / 2, y + t / 2, w - t, h - t); }
  /** A picture standing on its centre. */
  art(img, x, y, size, { engraved = false, alpha = 1, turn = 0, grey = false } = {}) {
    if (!img) return;
    const g = this.c, k = size / Math.max(img.width, img.height), w = img.width * k, h = img.height * k;
    g.save();
    g.translate(this.X(x), y); g.rotate(turn); g.globalAlpha = alpha;
    if (engraved || grey) { g.filter = engraved ? 'grayscale(1) contrast(1.25) brightness(1.05)' : 'grayscale(1)'; if (engraved) g.globalCompositeOperation = 'multiply'; }
    g.imageSmoothingQuality = 'high';
    g.drawImage(img, -w / 2, -h / 2, w, h);
    g.restore();
  }
}

// Finds the front of a book, its spine and its back in a picture, and cuts them out.

const wide = i => i.naturalWidth || i.width, high = i => i.naturalHeight || i.height;      // not how large it is shown on the card
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));

/**
 * What there is in a picture, from left to right: [{ r: [x0, y0, x1, y1] in parts of the picture, as: 'front' | 'spine' | 'back' | 'cover' }].
 * 'cover': a front or a back, nobody can tell. Pieces that stand on a plain ground are found one by one; a jacket in one piece is folded where its spine is.
 */
export function findParts(img) {
  const k = Math.min(1, 640 / Math.max(wide(img), high(img))), w = Math.max(8, Math.round(wide(img) * k)), h = Math.max(8, Math.round(high(img) * k)), c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0, w, h); const p = g.getImageData(0, 0, w, h).data, at = (x, y) => (y * w + x) * 4, asp = wide(img) / high(img);
  // the ground: what most of the rim looks like
  const rim = []; for (let x = 0; x < w; x += 2) for (const y of [0, 1, h - 2, h - 1]) rim.push(at(x, y)); for (let y = 0; y < h; y += 2) for (const x of [0, 1, w - 2, w - 1]) rim.push(at(x, y)); const med = j => { const l = rim.map(i => p[i + j]).sort((a, b) => a - b); return l[l.length >> 1]; }, bg = [med(0), med(1), med(2)], far = i => Math.max(Math.abs(p[i] - bg[0]), Math.abs(p[i + 1] - bg[1]), Math.abs(p[i + 2] - bg[2])), plain = rim.filter(i => far(i) < 26).length / rim.length;
  if (plain < 0.72) return asp < 0.30 ? [{ r: [0, 0, 1, 1], as: 'spine' }] : asp < 1.12 ? [{ r: [0, 0, 1, 1], as: 'cover' }] : folded(p, w, h);
  // only what is joined to the rim is ground; a white patch inside a cover is not
  const ground = new Uint8Array(w * h), todo = []; for (let x = 0; x < w; x++) todo.push(x, (h - 1) * w + x); for (let y = 0; y < h; y++) todo.push(y * w, y * w + w - 1); while (todo.length) { const i = todo.pop(); if (ground[i] || far(i * 4) >= 30) continue; ground[i] = 1; const x = i % w, y = (i / w) | 0; if (x) todo.push(i - 1); if (x < w - 1) todo.push(i + 1); if (y) todo.push(i - w); if (y < h - 1) todo.push(i + w); }
  const col = Array.from({ length: w }, (_, x) => { let n = 0; for (let y = 0; y < h; y++) n += 1 - ground[y * w + x]; return n / h; }), l = []; let from = -1; for (let x = 0; x <= w; x++) { const on = x < w && col[x] > 0.22; if (on && from < 0) from = x; if (!on && from >= 0) { if (x - from > w * 0.016) l.push([from, x]); from = -1; } }
  const box = l.map(([a, b]) => { const row = Array.from({ length: h }, (_, y) => { let n = 0; for (let x = a; x < b; x++) n += 1 - ground[y * w + x]; return n / (b - a); }); let y0 = row.findIndex(v => v > 0.5), y1 = h - [...row].reverse().findIndex(v => v > 0.5); if (y0 < 0) return null; const i = 1.1; return { r: [(a + i) / w, (y0 + i) / h, (b - i) / w, (y1 - i) / h], w: (b - a) / k, h: (y1 - y0) / k }; }).filter(b => b && b.h > high(img) * 0.25);
  if (!box.length) return [{ r: [0, 0, 1, 1], as: 'cover' }]; const size = b => b.w * b.h, ratio = b => b.w / b.h, most = Math.max(...box.map(b => b.h));
  // one wide piece on a plain ground is the whole jacket
  const all = box.filter(b => b.h > most * 0.6); if (all.length === 1 && ratio(all[0]) > 1.15) { const [x0, y0, x1, y1] = all[0].r; return folded(p, w, h, all[0].r).map(q => ({ ...q, r: [x0 + q.r[0] * (x1 - x0), y0 + q.r[1] * (y1 - y0), x0 + q.r[2] * (x1 - x0), y0 + q.r[3] * (y1 - y0)] })); }
  const covers = all.filter(b => ratio(b) > 0.42 && ratio(b) < 1.15).sort((a, b) => size(b) - size(a)).slice(0, 2).sort((a, b) => a.r[0] - b.r[0]), spine = all.filter(b => !covers.includes(b) && ratio(b) < 0.36).sort((a, b) => size(b) - size(a))[0];
  if (!covers.length) { if (spine) return [{ r: spine.r, as: 'spine' }]; const b = all.sort((a, b) => size(b) - size(a))[0]; return [{ r: b.r, as: 'cover' }]; }
  const out = covers.length > 1 ? [{ r: covers[0].r, as: 'back' }, { r: covers[1].r, as: 'front' }] : [{ r: covers[0].r, as: spine ? 'front' : 'cover' }]; if (spine) out.push({ r: spine.r, as: 'spine' }); return out.sort((a, b) => a.r[0] - b.r[0]);
}

/** A jacket in one piece: the back, the spine, the front. It is folded at the two strongest upright lines near its middle; without such lines the spine gets the breadth it mostly has. */
function folded(p, w, h, r = [0, 0, 1, 1]) {
  const x0 = Math.round(r[0] * w), x1 = Math.round(r[2] * w), y0 = Math.round(r[1] * h), y1 = Math.round(r[3] * h), W = x1 - x0, L = (x, y) => { const i = (y * w + x) * 4; return p[i] * 0.3 + p[i + 1] * 0.59 + p[i + 2] * 0.11; }, e = new Float32Array(W); for (let x = 1; x < W - 1; x++) { let n = 0; for (let y = y0 + 2; y < y1 - 2; y += 2) n += Math.min(60, Math.abs(L(x0 + x + 1, y) - L(x0 + x - 1, y))); e[x] = n / ((y1 - y0) / 2); }
  const usual = [...e].sort((a, b) => a - b)[W >> 1] + 0.5; let best = null; for (let a = Math.round(W * 0.38); a < W * 0.5; a++) for (let b = a + Math.round(W * 0.035); b < Math.min(W * 0.62, a + W * 0.15); b++) { const v = e[a] + e[b] - Math.abs((a + b) / 2 - W / 2) / W * usual * 14; if (!best || v > best.v) best = { v, a, b }; }
  const sure = best && Math.min(e[best.a], e[best.b]) > usual * 2.2, [a, b] = sure ? [best.a / W, best.b / W] : [0.5 - 0.038, 0.5 + 0.038]; return [{ r: [0, 0, a, 1], as: 'back' }, { r: [a, 0, b, 1], as: 'spine' }, { r: [b, 0, 1, 1], as: 'front' }];
}

/** Cuts a part out, at most `tall` high. */
export function cutOut(img, r, tall = 1500) { const x = r[0] * wide(img), y = r[1] * high(img), w = (r[2] - r[0]) * wide(img), h = (r[3] - r[1]) * high(img), k = Math.min(1, tall / h), c = document.createElement('canvas'); c.width = Math.max(8, Math.round(w * k)); c.height = Math.max(8, Math.round(h * k)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(img, x, y, w, h, 0, 0, c.width, c.height); return c; }

/** The colour its cloth should have: the deep colour along the edges of a cover. */
export function clothOf(c) { const s = document.createElement('canvas'); s.width = 40; s.height = 60; const g = s.getContext('2d', { willReadFrequently: true }); g.drawImage(c, 0, 0, 40, 60); const p = g.getImageData(0, 0, 40, 60).data, l = []; for (let y = 0; y < 60; y++) for (let x = 0; x < 40; x++) if (x < 5 || x > 34 || y < 5 || y > 54) { const i = (y * 40 + x) * 4; l.push([p[i], p[i + 1], p[i + 2]]); } l.sort((a, b) => a[0] + a[1] + a[2] - b[0] - b[1] - b[2]); const m = l.slice(l.length * 0.2 | 0, l.length * 0.7 | 0), v = [0, 1, 2].map(j => m.reduce((n, q) => n + q[j], 0) / m.length), top = Math.max(...v), k = top > 118 ? 118 / top : top < 40 ? 40 / Math.max(8, top) : 1; return '#' + v.map(x => Math.round(Math.min(255, x * k)).toString(16).padStart(2, '0')).join(''); }

/** What he copies into ChatGPT, or wherever he likes: one picture with all three sides, or three pictures that are sharper. */
export function promptFor(title, author, three = false) {
  const book = `Title: ${title}\n${author ? `Author: ${author}\n` : ''}`, names = author ? "the title and the author's name spelled exactly as above" : 'the title spelled exactly as above';
  if (three) return `Design an original collector's edition of this book:
${book}
Make THREE separate pictures, one after the other, all in the same style, material and colours.
1. The front cover, upright 2:3 (1024x1536): the cover fills the whole picture from edge to edge. A strong painted scene that fits the book, ${names}, gold foil details.
2. The back cover, upright 2:3 (1024x1536): it fills the whole picture from edge to edge. A quieter view of the same world as the front, with no text at all and no barcode.
3. The spine, upright 2:3 (1024x1536): one tall narrow strip, 170 wide and 1440 high, in the middle of a completely flat, plain white background, with the title${author ? ' and the author' : ''} running along it from top to bottom.
All three are flat, exactly from the front like scans: no perspective, no shadow, no rounded corners, no hands, no table. Do not copy the real published cover. No logos, no publisher's name, no watermark.`;
  return `Design an original collector's edition of this book:
${book}
Make ONE picture, landscape 3:2 (1536x1024), on a completely flat, plain white background. Show three flat pieces side by side, exactly from the front like scans of a jacket that was cut apart: no perspective, no shadow, no rounded corners, nothing else.
LEFT: the back cover, a portrait rectangle (600 wide, 900 high): a quieter view of the same world as the front, with no text at all and no barcode.
MIDDLE: the spine, the same height (900) and 110 wide, same material and colours, with the title${author ? ' and the author' : ''} running along it from top to bottom.
RIGHT: the front cover, the same size as the back (600 wide, 900 high): a strong painted scene that fits the book, ${names}, gold foil details.
Leave at least 45 pixels of plain white between the pieces and around them. Do not copy the real published cover. No logos, no publisher's name, no watermark.`;
}

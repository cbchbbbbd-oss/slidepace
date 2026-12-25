// Finds the front of a book and its spine in a picture, and cuts them out.

const wide = i => i.naturalWidth || i.width, high = i => i.naturalHeight || i.height;      // not how large it is shown on the card

/** Rectangles that stand on a plain ground, in parts of the picture: { front, spine }, each [x0, y0, x1, y1] or null. */
export function findBook(img) {
  const k = Math.min(1, 560 / Math.max(wide(img), high(img))), w = Math.max(8, Math.round(wide(img) * k)), h = Math.max(8, Math.round(high(img) * k)), c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0, w, h); const p = g.getImageData(0, 0, w, h).data, at = (x, y) => (y * w + x) * 4;
  // the ground: what most of the rim looks like
  const rim = []; for (let x = 0; x < w; x += 2) for (const y of [0, 1, h - 2, h - 1]) rim.push(at(x, y)); for (let y = 0; y < h; y += 2) for (const x of [0, 1, w - 2, w - 1]) rim.push(at(x, y)); const med = j => { const l = rim.map(i => p[i + j]).sort((a, b) => a - b); return l[l.length >> 1]; }, bg = [med(0), med(1), med(2)], far = i => Math.max(Math.abs(p[i] - bg[0]), Math.abs(p[i + 1] - bg[1]), Math.abs(p[i + 2] - bg[2])), plain = rim.filter(i => far(i) < 26).length / rim.length, asp = wide(img) / high(img);
  if (plain < 0.72) return asp < 0.98 ? { front: [0, 0, 1, 1], spine: null } : { front: [clamp(1 - 0.667 * high(img) / wide(img)), 0, 1, 1], spine: null };
  // only what is joined to the rim is ground; a white patch inside a cover is not
  const ground = new Uint8Array(w * h), todo = []; for (let x = 0; x < w; x++) todo.push(x, (h - 1) * w + x); for (let y = 0; y < h; y++) todo.push(y * w, y * w + w - 1); while (todo.length) { const i = todo.pop(); if (ground[i] || far(i * 4) >= 30) continue; ground[i] = 1; const x = i % w, y = (i / w) | 0; if (x) todo.push(i - 1); if (x < w - 1) todo.push(i + 1); if (y) todo.push(i - w); if (y < h - 1) todo.push(i + w); }
  const col = Array.from({ length: w }, (_, x) => { let n = 0; for (let y = 0; y < h; y++) n += 1 - ground[y * w + x]; return n / h; }), l = []; let from = -1; for (let x = 0; x <= w; x++) { const on = x < w && col[x] > 0.22; if (on && from < 0) from = x; if (!on && from >= 0) { if (x - from > w * 0.018) l.push([from, x]); from = -1; } }
  const box = l.map(([a, b]) => { const row = Array.from({ length: h }, (_, y) => { let n = 0; for (let x = a; x < b; x++) n += 1 - ground[y * w + x]; return n / (b - a); }); let y0 = row.findIndex(v => v > 0.5), y1 = h - [...row].reverse().findIndex(v => v > 0.5); if (y0 < 0) return null; const i = 0.6; return { r: [(a + i) / w, (y0 + i) / h, (b - i) / w, (y1 - i) / h], w: (b - a) / k, h: (y1 - y0) / k }; }).filter(b => b && b.h > high(img) * 0.25);
  if (!box.length) return { front: [0, 0, 1, 1], spine: null };
  const fronts = box.filter(b => b.w / b.h > 0.45 && b.w / b.h < 1.1).sort((a, b) => b.w * b.h - a.w * a.h), f = fronts[0] || box.slice().sort((a, b) => b.w * b.h - a.w * a.h)[0], s = box.filter(b => b !== f && b.w / b.h < 0.36 && b.h > f.h * 0.6).sort((a, b) => b.w * b.h - a.w * a.h)[0]; return { front: f.r, spine: s ? s.r : null };
}
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));

/** Cuts a part out, at most `tall` high. */
export function cutOut(img, r, tall = 1400) { const x = r[0] * wide(img), y = r[1] * high(img), w = (r[2] - r[0]) * wide(img), h = (r[3] - r[1]) * high(img), k = Math.min(1, tall / h), c = document.createElement('canvas'); c.width = Math.max(8, Math.round(w * k)); c.height = Math.max(8, Math.round(h * k)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(img, x, y, w, h, 0, 0, c.width, c.height); return c; }

/** The colour its cloth should have: the deep colour along the edges of a cover. */
export function clothOf(c) { const s = document.createElement('canvas'); s.width = 40; s.height = 60; const g = s.getContext('2d', { willReadFrequently: true }); g.drawImage(c, 0, 0, 40, 60); const p = g.getImageData(0, 0, 40, 60).data, l = []; for (let y = 0; y < 60; y++) for (let x = 0; x < 40; x++) if (x < 5 || x > 34 || y < 5 || y > 54) { const i = (y * 40 + x) * 4; l.push([p[i], p[i + 1], p[i + 2]]); } l.sort((a, b) => a[0] + a[1] + a[2] - b[0] - b[1] - b[2]); const m = l.slice(l.length * 0.2 | 0, l.length * 0.7 | 0), v = [0, 1, 2].map(j => m.reduce((n, q) => n + q[j], 0) / m.length), top = Math.max(...v), k = top > 118 ? 118 / top : top < 40 ? 40 / Math.max(8, top) : 1; return '#' + v.map(x => Math.round(Math.min(255, x * k)).toString(16).padStart(2, '0')).join(''); }

/** What he copies into ChatGPT to get both at once. */
export const promptFor = (title, author) => `Design an original collector's edition of this book:
Title: ${title}
${author ? `Author: ${author}\n` : ''}
Make ONE picture, landscape 3:2 (1536x1024), on a completely flat, plain white background. Show two flat pieces side by side, exactly from the front like scans: no perspective, no shadow, no rounded corners, nothing else.
LEFT: the front cover, a portrait rectangle (about 620 wide, 930 high) with a strong painted scene that fits the book, the title${author ? " and the author's name" : ''} spelled exactly as above, gold foil details.
RIGHT: the spine of the same book, the same height (930) and about 110 wide, same material and colours, with the title${author ? ' and the author' : ''} running along it from top to bottom.
Leave at least 45 pixels of plain white around both pieces. Do not copy the real published cover. No logos, no publisher's name, no watermark.`;

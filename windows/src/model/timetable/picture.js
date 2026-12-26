// Makes a photo of a timetable easy to read: grey, large enough, and every word dark on white, whatever colour stands behind it.

/** Larger, and still sharp (cubic). */
export function larger(g, w, h, k) {
  const W = Math.round(w * k), H = Math.round(h * k), A = -0.75, f = t => { t = Math.abs(t); return t <= 1 ? ((A + 2) * t - (A + 3)) * t * t + 1 : t < 2 ? ((A * t - 5 * A) * t + 8 * A) * t - 4 * A : 0; };
  const table = (n, m) => { const at = new Int32Array(n * 4), by = new Float32Array(n * 4); for (let i = 0; i < n; i++) { const s = (i + 0.5) / k - 0.5, b = Math.floor(s); for (let j = 0; j < 4; j++) { at[i * 4 + j] = Math.min(m - 1, Math.max(0, b - 1 + j)); by[i * 4 + j] = f(s - (b - 1 + j)); } } return [at, by]; };
  const [ax, bx] = table(W, w), [ay, by] = table(H, h), mid = new Float32Array(W * h), out = new Uint8Array(W * H); for (let y = 0; y < h; y++) for (let x = 0, r = y * w; x < W; x++) { const i = x * 4; mid[y * W + x] = g[r + ax[i]] * bx[i] + g[r + ax[i + 1]] * bx[i + 1] + g[r + ax[i + 2]] * bx[i + 2] + g[r + ax[i + 3]] * bx[i + 3]; }
  for (let y = 0; y < H; y++) { const i = y * 4, a = ay[i] * W, b = ay[i + 1] * W, c = ay[i + 2] * W, d = ay[i + 3] * W, p = by[i], q = by[i + 1], r = by[i + 2], s = by[i + 3]; for (let x = 0; x < W; x++) { const v = mid[a + x] * p + mid[b + x] * q + mid[c + x] * r + mid[d + x] * s; out[y * W + x] = v < 0 ? 0 : v > 255 ? 255 : v + 0.5; } } return [out, W, H];
}
/**
 * A white page with nothing on it but the words of these cells, dark on white, whatever colour stood behind them: white letters on red, black ones on blue. Lines and borders stay out.
 * `boxes`: { x0, y0, x1, y1 } in units of the page. Gives the page, and how much writing there is in every box.
 */
export function onlyWords(image, boxes) {
  const { width: w, height: h, pixels: g, scale: k } = image, out = new Uint8Array(w * h).fill(255), H = new Int32Array(32), ink = [];
  for (const b of boxes) {
    const x0 = Math.max(0, Math.round(b.x0 * k) + 3), x1 = Math.min(w - 1, Math.round(b.x1 * k) - 3), y0 = Math.max(0, Math.round(b.y0 * k)), y1 = Math.min(h - 1, Math.round(b.y1 * k)); let n = 0; if (x1 - x0 < 12 || y1 - y0 < 8) { ink.push(0); continue; }
    // the colour behind the words, row by row: what stands at both ends of the row, where no word reaches; if the ends differ, what most of the row has
    const back = new Int16Array(y1 - y0 + 1), ends = []; for (let y = y0; y <= y1; y++) {
      const r = y * w, mid = a => { ends.length = 0; for (let x = a; x < a + 7; x++) ends.push(g[r + x]); ends.sort((p, q) => p - q); return ends[3]; }, l = mid(x0), e = mid(x1 - 6); if (Math.abs(l - e) <= 14) { back[y - y0] = (l + e) >> 1; continue; }
      H.fill(0); for (let x = x0; x <= x1; x++) H[g[r + x] >> 3]++; let m = 0; for (let i = 1; i < 32; i++) if (H[i] > H[m]) m = i; back[y - y0] = m * 8 + 4;
    }
    // rows of one colour make a band; what is too low for a line of words is a border
    for (let a = 0; a < back.length;) { let e = a + 1; while (e < back.length && Math.abs(back[e] - back[e - 1]) <= 10 && Math.abs(back[e] - back[a]) <= 28) e++; if (e - a >= 9) { const top = a + 2, end = e - 2; for (let j = top; j < end; j++) for (let x = x0, r = (y0 + j) * w; x <= x1; x++) { const d = Math.abs(g[r + x] - back[j]) * 1.45; if (d > 28) { out[r + x] = d > 245 ? 10 : 255 - d; if (d > 110) n++; } } } a = e; }
    ink.push(n / k / k);
  } return { page: out, ink };
}
/** How far a photographed page is turned, in degrees: at the right angle its lines fall together. */
export function tilt(g, w, h) {
  const q = Math.max(1, Math.floor(w / 700)), W = Math.floor(w / q), H = Math.floor(h / q), pts = []; for (let y = 1; y < H - 1; y++) for (let x = 0; x < W; x += 2) { const d = Math.abs(g[(y + 1) * q * w + x * q] - g[(y - 1) * q * w + x * q]); if (d > 40) pts.push(x - W / 2, y, Math.min(d, 120)); } if (pts.length < 600) return 0;
  const score = a => { const t = Math.tan(a * Math.PI / 180), P = new Float64Array(H + W); let s = 0; for (let i = 0; i < pts.length; i += 3) { const y = pts[i + 1] - pts[i] * t + W / 2, j = Math.floor(y), f = y - j; if (j >= 0 && j < P.length - 1) { P[j] += pts[i + 2] * (1 - f); P[j + 1] += pts[i + 2] * f; } } for (const v of P) s += v * v; return s; };
  let best = 0, most = score(0); for (const [from, to, by] of [[-6, 6, 0.25], [-0.25, 0.25, 0.05]]) { const c = best; for (let a = c + from; a <= c + to + 1e-9; a += by) { const s = score(a); if (s > most * 1.0001) { most = s; best = a; } } } return Math.abs(best) < 0.12 ? 0 : Math.round(best * 100) / 100;
}

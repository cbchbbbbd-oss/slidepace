// The things of the small window, small and still, in any colour: put together from pictures made beforehand (tools/faces.mjs), one after the other whenever there is time.
import { h } from 'preact'; import { useEffect, useRef } from 'preact/hooks';
/** Width and height of a place in the row. */
export const BOX = [132, 104];
const got = new Map(), idle = f => (window.requestIdleCallback ?? (g => setTimeout(g, 16)))(f, { timeout: 400 });
/** Five pictures under one another: what does not follow the colour, how much every point follows its red, green and blue, and where the thing is. */
const load = id => { let q = got.get(id); if (!q) { q = (async () => { const m = await createImageBitmap(await (await fetch(`mini/small/${id}.webp`)).blob()), c = new OffscreenCanvas(m.width, m.height), g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(m, 0, 0); m.close(); return { w: m.width || c.width, h: c.height / 5, d: g.getImageData(0, 0, c.width, c.height).data }; })(); got.set(id, q); q.then(x => { x.w = x.d.length / 4 / (x.h * 5); }, () => got.delete(id)); } return q; };
export function paint(canvas, { w, h, d }, colour) {
  const n = w * h * 4, [r, g, b] = [1, 3, 5].map(k => parseInt(colour.slice(k, k + 2), 16) / 255), x = new ImageData(w, h), o = x.data; for (let k = 0; k < n; k += 4) { const a = d[n * 4 + k]; if (a < 3) continue; for (let c = k; c < k + 3; c++) o[c] = 2 * (d[c] + r * d[n + c] + g * d[2 * n + c] + b * d[3 * n + c]) - 255 * (1 + r + g + b); o[k + 3] = a; }
  canvas.width = w; canvas.height = h; canvas.getContext('2d').putImageData(x, 0, 0); }
export function Thumb({ id, colour }) {
  const ref = useRef(null); useEffect(() => { let on = true; load(id).then(x => idle(() => { if (on && ref.current) { paint(ref.current, x, /^#[0-9a-f]{6}$/i.test(colour) ? colour : '#8a8f98'); ref.current.classList.add('there'); } })).catch(() => {}); return () => { on = false; }; }, [id, colour]);
  return h('canvas', { ref, class: 'thumb', style: { width: BOX[0] + 'px', height: BOX[1] + 'px' }, 'aria-hidden': 'true' });
}

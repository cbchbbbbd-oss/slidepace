// A picture or a film of his own as the background: the same choices as on the iPad, and its colours are taken from it.
import { f, t } from './core.js';

export const MOTION = [['still', 'Still', 0], ['gentle', 'Gentle', 0.010], ['deep', 'Deep', 0.024]];
export const AIR = [
  ['none', 'Nothing', {}], ['dust', 'Dust in the light', { kind: 7, count: 150, partSize: 1.1, partColor: [1, 0.92, 0.74] }], ['snow', 'Snow', { kind: 1, count: 520, wind: 0.8, partColor: [1, 1, 1] }], ['rain', 'Rain', { kind: 2, count: 560, wind: 0.7, partColor: [0.78, 0.86, 0.95] }],
  ['petals', 'Petals', { kind: 3, count: 64, wind: 0.9, partColor: [1, 0.80, 0.87], partColor2: [0.93, 0.50, 0.66] }], ['leaves', 'Leaves', { kind: 4, count: 44, wind: 0.9, partColor: [0.95, 0.42, 0.12], partColor2: [0.70, 0.13, 0.07] }], ['embers', 'Embers', { kind: 5, count: 170, partColor: [1, 0.68, 0.26], partColor2: [1, 0.36, 0.10] }],
  ['fireflies', 'Fireflies', { kind: 6, count: 120, partSize: 1.4, partColor: [0.85, 1, 0.42] }], ['stars', 'Shooting stars', { kind: 10, count: 3 }], ['lanterns', 'Lanterns', { kind: 11, count: 120, partSize: 1.15, wind: 0.6, horizon: 0.80, partColor: [1, 0.62, 0.24], partColor2: [0.86, 0.26, 0.10] }], ['birds', 'Birds', { kind: 12, count: 9, partGlow: 3.6, partSpeed: 0.6, breatheAt: [0.55, 0.26], partColor: [0.06, 0.07, 0.09] }],
];
export const LIGHT = [['none', 'As it is', {}], ['rays', 'Sunbeams', { rays: 0.5, raysFrom: [0.72, -0.2], raysReach: 0.95, raysSpeed: 0.03, raysColor: [1, 0.90, 0.68] }], ['mist', 'Mist', { fog: 0.5, fogColor: [0.82, 0.86, 0.90], fogScale: 1.7, fogSpeed: 0.035, fogNear: 0.1, fogFar: 0.8, fogLow: 0.5, fogHigh: 1 }]];
const of = (l, k) => l.find(x => x[0] === k) ?? l[0];

/** The still picture of a world, for tiles, the small window and the moment before it moves. */
export const cardOf = id => /^my-/.test(id) ? `mine/${id}-card.jpg` : `worlds/${id}.card.jpg`;
/** What the painter needs to know. */
export function sceneOf(w) { return { id: w.id, image: `mine/${w.id}.jpg`, map1: `mine/${w.id}-near.png`, values: { focus: [0.5, 0.5], zoom: w.motion === 'still' ? 1 : 1.05, move: of(MOTION, w.motion)[2], pivot: 0.35, shade: w.brightness, vignette: w.dark ? 0.30 : 0.10, ...of(AIR, w.air)[2], ...of(LIGHT, w.light)[2] } }; }
export const themeOf = w => ({ id: w.id, name: w.name || (w.film ? t('Your film') : t('Your picture')), world: w.film ? 'Your film' : 'Your picture', scheme: w.dark ? 'dark' : 'light', bg: w.background, card: w.card, accent: w.accent, heat: w.accent, face: 'bricolage', radius: 18, group: 'mine', own: true });

const hex = (h, s, v) => { const k = n => { const x = (n + h * 6) % 6; return v - v * s * Math.max(0, Math.min(x, 4 - x, 1)); }; return '#' + [k(5), k(3), k(1)].map(x => Math.round(x * 255).toString(16).padStart(2, '0')).join('').toUpperCase(); };
const hsv = (r, g, b) => { const v = Math.max(r, g, b), d = v - Math.min(r, g, b), h = !d ? 0 : v === r ? ((g - b) / d + 6) % 6 : v === g ? (b - r) / d + 2 : (r - g) / d + 4; return [h / 6, v ? d / v : 0, v]; };
/** What a picture's colours suggest: light or dark words, a background, and a few accents that can be read on it. `wanted`: he chose light words (true) or dark ones himself, and the cards under them follow. */
export function colours(source, wanted = null) {
  const n = 40, c = new OffscreenCanvas(n, n), g = c.getContext('2d', { willReadFrequently: true }); g.imageSmoothingQuality = 'high'; g.drawImage(source, 0, 0, n, n); const p = g.getImageData(0, 0, n, n).data, sum = [0, 0, 0], hues = Array.from({ length: 12 }, () => [0, 0, 0, 0]); let light = 0;
  for (let i = 0; i < p.length; i += 4) { const r = p[i] / 255, q = p[i + 1] / 255, b = p[i + 2] / 255; sum[0] += r; sum[1] += q; sum[2] += b; light += 0.299 * r + 0.587 * q + 0.114 * b; const [h, s, v] = hsv(r, q, b), w = s * s * v, k = hues[Math.min(11, Math.floor(h * 12))]; k[0] += w; k[1] += h * w; k[2] += s * w; k[3] += v * w; }
  const all = n * n, dark = wanted ?? light / all < 0.62, [h, s] = hsv(...sum.map(x => x / all)), accents = []; for (const k of [...hues].sort((a, b) => b[0] - a[0])) if (k[0] > 0.5 && accents.length < 5) accents.push(hex(k[1] / k[0], dark ? Math.min(0.62, Math.max(0.34, k[2] / k[0])) : Math.max(0.62, k[2] / k[0]), dark ? 0.98 : 0.56));
  for (const x of dark ? ['#FFB454', '#8FC7FF', '#F2F2F7'] : ['#2F6FB2', '#B93A62', '#1C1C1E']) if (accents.length < 6 && !accents.includes(x)) accents.push(x); return { dark, background: dark ? hex(h, Math.min(s * 1.1, 0.62), 0.09) : hex(h, Math.min(s, 0.14), 0.94), card: dark ? hex(h, Math.min(s, 0.45), 0.17) : hex(h, Math.min(s, 0.03), 1), accents };
}
const bytes = async (c, type, q) => new Uint8Array(await (await c.convertToBlob({ type, quality: q })).arrayBuffer()), paint = (source, w, h, W, H) => { const c = new OffscreenCanvas(W, H), g = c.getContext('2d'), k = Math.max(W / w, H / h); g.imageSmoothingQuality = 'high'; g.drawImage(source, (W - w * k) / 2, (H - h * k) / 2, w * k, h * k); return c; };
async function finish(w, source, W, H) { const c = colours(source); Object.assign(w, { dark: c.dark, background: c.background, card: c.card, accent: c.accents[0] }); await window.pc.keepPicture('mine', `${w.id}-card.jpg`, await bytes(paint(source, W, H, 640, 480), 'image/jpeg', 0.86)); return w; }

/** How near each part of a picture is: the ground comes nearer towards the bottom. */
async function ground(ratio) { const n = new OffscreenCanvas(512, Math.max(2, Math.round(512 * ratio))), g = n.getContext('2d'), d = g.createImageData(n.width, n.height); for (let y = 0; y < n.height; y++) { const z = Math.round((0.04 + 0.42 * Math.pow(y / (n.height - 1), 1.6)) * 255); for (let x = 0; x < n.width; x++) { const o = (y * n.width + x) * 4; d.data[o] = z; d.data[o + 3] = 255; } } g.putImageData(d, 0, 0); return bytes(n, 'image/png'); }

/** A background he made on the iPad, with the picture or the film it is made of. */
export async function takeOver(id, w, files) {
  const film = !!w.film, main = files[film ? 'film.mp4' : 'picture.jpg'], card = files['card.jpg'], keep = (n, b) => window.pc.keepPicture('mine', n, b); if (!main || !card) throw new Error('incomplete');
  await keep(id + (film ? '.mp4' : '.jpg'), main); await keep(id + '-card.jpg', card); if (!film) await keep(id + '-near.png', files['near.png'] ?? await ground(0.75));
  return { id, name: String(w.name ?? '').slice(0, 40), film, createdAt: w.createdAt ?? new Date().toISOString(), motion: of(MOTION, w.motion)[0], air: of(AIR, w.air)[0], light: of(LIGHT, w.light)[0], brightness: w.brightness > 0 ? Math.min(1, w.brightness) : 0.9, dark: w.dark !== false, background: w.background, card: w.card, accent: w.accent, ...(film ? { file: id + '.mp4' } : {}) };
}

/** Takes a file from his disk into the app. The file itself stays where it is, untouched. */
export async function make(path) {
  const w = { id: 'my-' + Math.random().toString(36).slice(2, 10).padEnd(8, '0'), name: path.split(/[\\/]/).pop().replace(/\.\w+$/, '').replace(/[_]+/g, ' ').trim().slice(0, 40), film: false, createdAt: new Date().toISOString(), motion: 'gentle', air: 'none', light: 'none', brightness: 0.9 }, kind = path.toLowerCase().split('.').pop();
  if (['mp4', 'webm', 'mov', 'm4v', 'gif'].includes(kind)) {
    w.film = true; w.file = await window.pc.keepFilm(path, w.id); if (!w.file) throw new Error(t('This film could not be read.'));
    try { const u = 'mine/' + w.file; if (kind === 'gif') { const i = new Image(); i.src = u; await i.decode(); return await finish(w, i, i.naturalWidth, i.naturalHeight); }
      const v = document.createElement('video'); v.muted = true; v.preload = 'auto'; await new Promise((ok, no) => { const stop = setTimeout(() => no(new Error('slow')), 20000); v.onerror = () => { clearTimeout(stop); no(new Error('unreadable')); }; v.onloadeddata = () => { v.currentTime = Math.min(2, (v.duration || 0) * 0.1); }; v.onseeked = () => { clearTimeout(stop); ok(); }; v.src = u; }); if (!v.videoWidth) throw new Error('no picture'); await finish(w, v, v.videoWidth, v.videoHeight); v.removeAttribute('src'); v.load(); return w; }
    catch { await window.pc.dropWorld(w.id); throw new Error(t('This film could not be read.')); }
  }
  const b = await window.pc.readPicture(path); let i = null; try { i = await createImageBitmap(new Blob([b]), { imageOrientation: 'from-image' }); } catch { throw new Error(t('This picture could not be read.')); }
  const k = Math.min(1, 3000 / Math.max(i.width, i.height)), W = Math.round(i.width * k), H = Math.round(i.height * k); await window.pc.keepPicture('mine', w.id + '.jpg', await bytes(paint(i, i.width, i.height, W, H), 'image/jpeg', 0.9));
  await window.pc.keepPicture('mine', w.id + '-near.png', await ground(H / W));
  await finish(w, i, i.width, i.height); i.close(); return w;
}
export { f };

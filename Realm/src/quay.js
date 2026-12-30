// A pier on a real bank. Its pieces were drawn for flat sand; here the planks rise with the slope, a piece that would lie buried is left out, and huts, racks and lamps look for dry ground of their own.
const D = Math.PI / 180, clamp = (v, a, b) => Math.min(b, Math.max(a, v)), DECK = 0.78, ISLAND = new Set(['fishrack', 'crates', 'jars', 'sacks', 'lantern', 'shed', 'barnlet', 'shop']);
const HALF = { shop: 2.6, barnlet: 2.2, shed: 1.9 };
/** For every part [x, z, height above the water] or null; and how much higher the planks lie. `at(i, x, z)` is the place in the land, `ground(X, Z)` its height. */
export function quay(i, at, ground) {
  const P = i.L.parts, g = (x, z) => ground(...at(i, x, z)), dock = P.map(([n, x, z, a = 0]) => n === 'dock' ? [2, 4.5, 7].map(k => g(x + k * Math.sin(a * D), z + k * Math.cos(a * D))) : null);
  const banks = dock.filter(Boolean).map(l => l[1]).filter(v => v < 1.6), lift = clamp(Math.max(0, ...banks) - DECK + 0.12, 0, 0.6), taken = [], out = [];
  P.forEach(([n, x, z, a = 0, q], k) => {
    if (dock[k]) { const under = dock[k].filter(v => v > DECK + lift - 0.06).length; out.push(under > 1 ? null : [x, z, 0.1 + lift]); if (under <= 1) for (const t of [1, 3, 5, 7]) taken.push([x + t * Math.sin(a * D), z + t * Math.cos(a * D), 1.5]); return; } out.push(q?.y ? [x, z, null] : null); });
  P.forEach(([n, x, z], k) => { if (!ISLAND.has(n)) return; const r = HALF[n] ?? 0.7, w = i.L.w / 2 + 1, dry = (X, Z) => { const c = [[0, 0], [r, r], [-r, r], [r, -r], [-r, -r]].map(([u, v]) => g(X + u, Z + v)); return Math.min(...c) > 0.32 && Math.max(...c) - Math.min(...c) < 1.7 && Math.abs(X) + r <= w && Math.abs(Z) + r <= i.L.d / 2 + 1 && !taken.some(([u, v, s]) => Math.hypot(u - X, v - Z) < s + r) ? c : null; };
    find: for (let far = 0; far <= 9; far += 0.75) for (const [u, v] of [[0, -1], [0.7, -0.7], [-0.7, -0.7], [1, 0], [-1, 0], [0, 1]]) { const X = x + u * far, Z = z + v * far, c = dry(X, Z); if (c) { out[k] = [X, Z, (Math.max(...c) + c[0]) / 2 - (HALF[n] ? 0.05 : 0.12)]; taken.push([X, Z, r]); break find; } if (!far) break; } });
  return { at: out, lift }; }
/** The same, worked out once for each place. */
export const onBank = (i, at, land) => { const k = [i.x, i.z, i.turn, i.level].join(); if (i.bank?.k !== k) i.bank = { k, ...quay(i, at, (x, z) => land.at(x, z)) }; return i.bank; };

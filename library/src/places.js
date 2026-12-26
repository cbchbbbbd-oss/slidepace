// Where everything stands on the shelves. Only arithmetic: no pictures, nothing on the screen.
// Until he touches something, everything finds its place by itself. What he has put somewhere stays there, and the rest makes room.

export const POSES = ['spine', 'face', 'flat'];
const clamp = (x, a, b) => Math.min(Math.max(a, b), Math.max(a, x)), sum = (l, f) => l.reduce((n, x) => n + f(x), 0);

/** Side by side without touching, each as close as can be to where it wishes to be. items: [{ x, w, m }] in their order; `m`: how much it insists. Returns the middles. */
export function pack(items, left, right) {
  let before = 0; const off = items.map(i => { const o = before + i.w / 2; before += i.w; return o; }), blocks = [];
  items.forEach((it, k) => {
    blocks.push({ v: it.x - off[k], m: it.m || 1, n: 1 });
    while (blocks.length > 1 && blocks[blocks.length - 2].v > blocks[blocks.length - 1].v) { const b = blocks.pop(), a = blocks[blocks.length - 1]; a.v = (a.v * a.m + b.v * b.m) / (a.m + b.m); a.m += b.m; a.n += b.n; }
  });
  const y = []; for (const b of blocks) for (let i = 0; i < b.n; i++) y.push(clamp(b.v, left, right - before)); return y.map((v, k) => v + off[k]);
}

/** How it stands: the way he chose if it can stand like that, otherwise its own. */
export const poseOf = (i, p) => i.sort === 'thing' ? 'thing' : p && POSES.includes(p.p) ? p.p : i.pose;
export const sizeOf = p => p && p.s ? clamp(p.s, 0.6, 1.5) : 1;
export const widthOf = (i, p) => i.sort === 'thing' ? i.w * sizeOf(p) : i.w[poseOf(i, p)];
export const heightOf = (i, p) => i.sort === 'thing' ? i.h * sizeOf(p) : i.h[poseOf(i, p)];
const placed = p => !!p && !p.auto && !p.off && p.c >= 0 && p.r >= 0 && Number.isFinite(p.x);

/**
 * @param items   everything there is: { id, sort: 'month' | 'now' | 'done' | 'thing', year, pose, w, h, spare }; `w` and `h`: a number for things, one for each pose for books.
 *                `spare`: something like it is shown already, so it stays in the drawer until he takes it out
 * @param places  what he has decided: id → { c, r, x, p, on, dx, s, off }. `on`: the lying book it stands on, `dx` from the middle of that one
 * @param shelves the shelves of each bookcase: { left, right, high }
 * @param o.gone  what he holds in his hand: it leaves its place free, and what stood on it sinks
 * @param o.hold  what he is just putting down: it gets exactly the place it is given
 * @returns       at: id → { c, r, x, p, on, lift, w, h }, `lift`: how high above the shelf it stands; away: what lies in the drawer; full: shelves that cannot take what was put on them
 */
export function plan(items, places, shelves, { gone = null, hold = null, dir = 1 } = {}) {
  const by = new Map(items.map(i => [i.id, i])), at = new Map(), rows = shelves.map(c => c.map(() => [])), piles = new Map(), late = [], away = [], full = [], P = i => places[i.id], W = i => widthOf(i, P(i));
  /** Is this a book that lies, on something that stands for sure? */
  const lies = (id, from) => { for (let n = 0, k = id, seen = new Set([from]); n < 9; n++) { const i = by.get(k), p = i && places[k]; if (!i || seen.has(k) || !p || p.off || p.auto || poseOf(i, p) !== 'flat') return false; seen.add(k); if (!p.on) return placed(p); k = p.on; } return false; };
  for (const i of items) {
    const p = P(i); if (!p || p.auto) { late.push(i); continue; } if (p.off) { i.sort === 'thing' ? away.push(i.id) : late.push(i); continue; }
    if (p.on && (i.sort === 'thing' || poseOf(i, p) === 'flat') && lies(p.on, i.id)) { if (!piles.has(p.on)) piles.set(p.on, []); piles.get(p.on).push(i); continue; }
    if (placed(p) && rows[p.c] && rows[p.c][p.r]) rows[p.c][p.r].push({ i, x: p.x, w: W(i), m: i.id === hold ? 1e6 : 1 }); else late.push(i);
  }
  const bare = rows.map(c => c.map(l => !l.length)), room = (c, r) => shelves[c][r].right - shelves[c][r].left - sum(rows[c][r], q => q.w), put = (i, c, r, x) => rows[c][r].push({ i, x, w: W(i), m: 1 });
  // more on a shelf than it can hold: the last ones look for another place
  rows.forEach((c, a) => c.forEach((l, r) => { l.sort((p, q) => p.x - q.x || (p.i.id < q.i.id ? -1 : 1)); while (l.length > 1 && room(a, r) < -1e-6) { let k = l.length - 1; if (l[k].i.id === hold) k--; if (hold) full.push([a, r]); late.push(l.splice(k, 1)[0].i); } }));

  // MARK: what finds its place by itself
  const order = new Map(items.map((i, k) => [i.id, k])); late.sort((a, b) => order.get(a.id) - order.get(b.id));
  /** Beside the one it follows, or in the first gap, or where there is most air. */
  const squeeze = (i, tries) => {
    const w = W(i), kin = items.filter(k => k.sort === i.sort && order.get(k.id) < order.get(i.id)).reverse(), all = [...tries, ...shelves.flatMap((c, a) => c.map((_, r) => [a, r])).filter(([a, r]) => !tries.some(t => t[0] === a && t[1] === r))];
    for (const k of kin) for (const [c, r] of all) { const l = rows[c][r], n = l.findIndex(q => q.i === k); if (n < 0) continue; if (room(c, r) < w) break; const xs = pack(l, shelves[c][r].left, shelves[c][r].right); l.forEach((q, j) => { q.x = xs[j]; }); l.splice(dir > 0 ? n + 1 : n, 0, { i, x: l[n].x + dir * (l[n].w + w) / 2, w, m: 1 }); return true; }
    for (const [c, r] of all) { const l = rows[c][r].slice().sort((p, q) => p.x - q.x), { left, right } = shelves[c][r], ends = [[left, left], ...l.map(q => [q.x - q.w / 2, q.x + q.w / 2]), [right, right]]; for (let k = 0; k + 1 < ends.length; k++) if (ends[k + 1][0] - ends[k][1] >= w) { put(i, c, r, dir > 0 || k ? ends[k][1] + w / 2 : ends[k + 1][0] - w / 2); rows[c][r].sort((p, q) => p.x - q.x); return true; } }
    const [c, r] = all.slice().sort((p, q) => room(...q) - room(...p))[0]; put(i, c, r, shelves[c][r].right * dir); rows[c][r].sort((p, q) => p.x - q.x); return true;
  };
  // the months: a year on a shelf, the first at the height of the eyes, the next above it, the one after below
  const months = late.filter(i => i.sort === 'month'), years = [...new Set(items.filter(i => i.sort === 'month').map(i => i.year))].slice(-3), taken = [0, 0, 0];
  years.forEach((y, n) => { const r = [1, 0, 2][n], l = months.filter(i => i.year === y); if (!l.length) return; if (!bare[0][r]) { l.forEach(i => squeeze(i, [[0, r]])); return; } const all = sum(l, W); let x = -all / 2; taken[r] = all; for (const i of l) { put(i, 0, r, (x + W(i) / 2) * dir); x += W(i); } });
  for (const i of months) if (!years.includes(i.year)) squeeze(i, [[0, 2]]);
  if (shelves[1]) {
    // the books he is reading show their faces, in the middle of the second bookcase; the finished ones fill the shelf above, then the one below
    const now = late.filter(i => i.sort === 'now'), face = bare[1][1] ? now.slice(0, 5) : [], gap = Math.min(2.25, 11.4 / Math.max(1, face.length)); face.forEach((i, k) => put(i, 1, 1, (k - (face.length - 1) / 2) * gap * dir));
    if (!bare[1][1]) now.forEach(i => squeeze(i, [[1, 1], [1, 0], [1, 2]]));
    let k = 0, x = null; const free = [[1, 0], [1, 2]].filter(([c, r]) => bare[c][r]);
    for (const i of [...late.filter(i => i.sort === 'done'), ...(bare[1][1] ? now.slice(5) : [])]) { const w = W(i); while (k < free.length) { const s = shelves[1][free[k][1]]; if (x === null) x = s.left + 0.04; if (x + w <= s.right) break; k++; x = null; } if (k >= free.length) { squeeze(i, [[1, 0], [1, 2], [1, 1]]); continue; } put(i, 1, free[k][1], (x + w / 2) * dir); x += w; }
  }
  // what he has won stands beside the months, from the middle outwards; where he has arranged a shelf himself nothing comes along
  const things = late.filter(i => i.sort === 'thing' && !i.spare), spots = []; away.push(...late.filter(i => i.sort === 'thing' && i.spare).map(i => i.id));
  for (const r of [1, 0, 2]) { if (!bare[0][r]) continue; const half = taken[r] / 2, l = []; for (let x = half ? half + 0.72 : 0.70, n = 0; x < shelves[0][r].right - 0.55; x += 1.24 + ((n * 7 + r * 5) % 12) / 100, n++) l.push([0, r, x], [0, r, -x]); spots.push(...(half ? l.slice(0, 6) : l)); }
  things.forEach((i, k) => { if (k < spots.length) put(i, ...spots[k]); else away.push(i.id); });

  // MARK: side by side, and one on the other
  const stack = (i, c, r, x, lift, on) => {
    const p = P(i), w = W(i), h = heightOf(i, p), up = gone && gone.has(i.id) ? 0 : h; at.set(i.id, { c, r, x, p: poseOf(i, p), on: on || null, lift, w, h }); const l = piles.get(i.id); if (!l) return;
    const q = l.map(k => ({ i: k, x: x + (places[k.id].dx || 0), w: W(k), m: k.id === hold ? 1e6 : 1 })).sort((a, b) => a.x - b.x || (a.i.id < b.i.id ? -1 : 1)), most = Math.max(w, ...q.map(z => z.w)), all = Math.max(most, sum(q, z => z.w)), xs = pack(q, x - all / 2, x + all / 2); q.forEach((z, k) => stack(z.i, c, r, xs[k], lift + up, i.id));
  };
  rows.forEach((c, a) => c.forEach((l, r) => { l.sort((p, q) => p.x - q.x || order.get(p.i.id) - order.get(q.i.id)); const s = shelves[a][r], xs = pack(l, s.left, s.right); l.forEach((q, k) => stack(q.i, a, r, xs[k], 0, null)); }));
  return { at, away, full };
}

/** What has to be written down so that everything stays where `at` says: only what is not written like that already. */
export function written(items, places, at, now) {
  const out = {}, near = (a, b) => Math.abs((a || 0) - (b || 0)) < 0.004;
  for (const i of items) {
    const q = at.get(i.id), p = places[i.id]; if (!q) continue; const base = q.on ? at.get(q.on) : null, n = { c: q.c, r: q.r, x: Math.round(q.x * 1000) / 1000, at: now }; if (i.sort !== 'thing') n.p = q.p; if (q.on) { n.on = q.on; n.dx = Math.round((q.x - base.x) * 1000) / 1000; } if (p && p.s && p.s !== 1) n.s = p.s;
    if (p && !p.auto && !p.off && p.c === n.c && p.r === n.r && (n.on ? p.on === n.on && near(p.dx, n.dx) : !p.on && near(p.x, n.x)) && (p.p || null) === (n.p || null)) continue; out[i.id] = n;
  }
  return out;
}

/** Two lists of places become one: for each thing the newer word counts. */
export function newer(a, b) { const out = { ...a }; for (const [k, p] of Object.entries(b || {})) if (p && (!out[k] || (p.at || 0) > (out[k].at || 0))) out[k] = p; return out; }

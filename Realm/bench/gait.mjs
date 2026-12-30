// node Realm/bench/gait.mjs. Read the feet out of the same picture and instance buffer as the painter.
import assert from 'node:assert/strict'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { buildSync } from 'esbuild'; import { DataUtils } from 'three';
import { BUILD, Mover, cycle, gaitFor, idle } from '../src/gait.js';

const here = path.dirname(fileURLToPath(import.meta.url)), base = path.resolve(here, '../../SlidePace/Resources/Realm');
const read = name => fs.readFileSync(path.join(base, name)), j = JSON.parse(read('beasts.json')), bin = read('beasts.bin');
const code = buildSync({ entryPoints: [path.resolve(here, '../src/beasts.js')], nodePaths: [path.join(here, 'node_modules')], bundle: true, write: false, format: 'cjs', platform: 'node' });
const mod = {}; new Function('module', 'fetch', code.outputFiles[0].text)(mod, async name => new Response(read(name)));
const beasts = await new mod.exports.Beasts().load(''); beasts.meshes(1);

/** Lowest neutral vertex of each foot, before the rigid part of carry(). */
function soles(kind, lod) {
  const [start, count] = j.list[kind][lod], row = j.clips[kind].idle[0], b = BUILD[kind], feet = [];
  for (let i = 0; i < count; i++) {
    const o = start + i * 28, p = [0, 0, 0], v = [bin.readFloatLE(o), bin.readFloatLE(o + 4), bin.readFloatLE(o + 8), 1];
    for (let k = 0; k < 4; k++) {
      const w = bin[o + 24 + k] / 255, at = j.tex + 8 * (row * j.width + 3 * bin[o + 20 + k]); if (w <= 0.01) continue;
      for (let y = 0; y < 3; y++) for (let x = 0; x < 4; x++) p[y] += w * v[x] * DataUtils.fromHalfFloat(bin.readUInt16LE(at + 8 * y + 2 * x));
    }
    const [x, y, z] = p, n = (x > 0 ? 0 : 2) + (z > 0 && !b.bird ? 1 : 0);
    if (!feet[n] || feet[n].y > y) feet[n] = { x, y, z, n, down: false, prints: 0 };
  }
  const l = feet.filter(Boolean); assert.equal(l.length, b.bird ? 2 : 4);
  for (const p of l) assert(p.y < 0.22 * b.leg);
  return l;
}

let slide = 0, drift = 0, contacts = 0;
const eps = 1e-9, names = ['stand', 'walk', 'trot', 'canter', 'gallop'];
function checkFeet(m, feet, lod) {
  beasts.draw(m, lod); const a = beasts.sets.all[lod].b.array;
  assert.equal(a[11], j.clips[m.kind].idle[0]); assert(Math.abs(Math.abs(a[26]) - m.build.leg) < eps * 50);
  for (const p of feet) {
    const i = 28 + p.n * 4, phase = m.progress[p.n];
    // At low frame rates a whole swing can fall between two sightings of a little bird.
    if (a[i + 1] > 1e-7 || phase < p.phase || m.v / (m.size * m.build.run) * m.dt >= 1) p.down = false;
    p.phase = phase;
    if (a[i + 1] > 1e-7) continue;
    const c = Math.cos(a[i + 3]), s = Math.sin(a[i + 3]), x = a[7] * (c * p.x + s * p.z + a[i]), z = a[7] * (c * p.z - s * p.x + a[i + 2]);
    const X = a[0] + Math.cos(a[3]) * x + Math.sin(a[3]) * z, Z = a[2] + Math.cos(a[3]) * z - Math.sin(a[3]) * x;
    if (!p.down) { p.X = X; p.Z = Z; p.down = true; p.prints++; }
    else { slide = Math.max(slide, Math.hypot(X - p.X, Z - p.Z)); contacts++; assert(slide < 0.03, m.kind + ' ' + m.gait + ' slid ' + slide); }
  }
}

/** Accelerate all the way up and brake all the way down on an S, passing every border in both directions. */
function ride(kind, hz, size, ref) {
  const dt = 1 / hz, b = BUILD[kind], m = new Mover(kind, 0, size), feet = [soles(kind, 0), soles(kind, 1)], path = [], seen = new Set();
  m.x = m.y = m.z = 0; m.dt = dt;
  let distance = 0, error = 0;
  for (let i = 0; i < 22 * hz; i++) {
    const t = i * dt, speed = (t < 10 ? 11 : t < 14 ? 0 : t < 17 ? 5 : 0) * b.scale;
    const { v, yaw, lean, pitch, headYaw, headPitch, rise, bend, clip, mix, rate, t: time } = m;
    assert.equal(m.step(dt, speed, 1.65 * Math.sin(0.92 * t)), m); seen.add(m.gait);
    const ds = m.v * dt; distance += ds; m.x += ds * Math.sin(m.yaw); m.z += ds * Math.cos(m.yaw);
    assert(m.v >= 0 && m.v - v <= b.push * dt + eps && v - m.v <= b.brake * dt + eps);
    const radius = 1.5 * b.leg * size + m.v ** 2 / b.side;
    assert(Math.abs(m.yaw - yaw) * radius <= ds + eps);
    assert(Math.abs(m.lean - lean) <= 1.6 * dt + eps && Math.abs(m.pitch - pitch) <= 0.45 * dt + eps);
    assert(Math.abs(m.headYaw - headYaw) <= 2.6 * dt + eps && Math.abs(m.headPitch - headPitch) <= 1.4 * dt + eps);
    assert(Math.abs(m.rise - rise) <= 1.5 * b.leg * size * dt + eps && Math.abs(m.bend - bend) <= dt + eps);
    assert(m.mix >= 0 && m.mix <= 0.5 && Math.abs(m.mix - mix) <= dt / 0.24 + eps);
    // Rates have different units across a clip swap. Follow the old clock through the swap as well.
    const old = clip === m.clip ? m.t : m.ft;
    if (clip !== m.clip) { assert.equal(m.from, clip); assert(m.mix >= 0.5 - dt / 0.24); }
    assert(Math.abs(old - time - dt * cycle(m.v, kind, clip, size)) < eps);
    if (clip === m.clip) assert(Math.abs(m.rate - rate) <= (clip === 'idle' ? 0 : cycle(Math.abs(m.v - v), kind, clip, size)) + eps);
    if (m.clip !== 'idle') assert(Math.abs(m.rate * beasts.pace(kind, m.clip, size) - m.v) < eps);
    beasts.begin(); checkFeet(m, feet[0], 0); checkFeet(m, feet[1], 1);
    if ((i + 1) % (hz / 10) === 0) {
      if (ref) { const p = ref[path.length]; error = Math.max(error, Math.hypot(m.x - p.x, m.z - p.z)); }
      path.push({ x: m.x, z: m.z });
    }
  }
  assert.equal(seen.size, 5); assert.equal(m.v, 0); assert.equal(m.clip, 'idle'); assert(m.feet.every(x => x === 0));
  for (const l of feet) for (const p of l) assert(p.prints > 5);
  drift = Math.max(drift, error / distance); assert(drift < 0.02, kind + ' drift ' + drift);
  return path;
}

/** Count actual touchdowns, including the diagonals that must touch together. */
function beats(kind, speed, expected) {
  const m = new Mover(kind), dt = 1 / 240, hits = [], last = [0, 0, 0, 0];
  for (let i = 0; i < 12 / dt && hits.length < expected.length + 1; i++) {
    m.step(dt, speed, 0);
    let hit = 0;
    for (let k = 0; k < 4; k++) {
      const y = m.feet[k * 4 + 1];
      if (last[k] > eps && y <= eps) hit |= 1 << k;
      last[k] = y;
    }
    if (i * dt > 8 && hit && (hits.length || hit === expected[0])) hits.push(hit);
  }
  assert.deepEqual(hits, [...expected, expected[0]], kind + ' ' + m.gait);
}
for (const [kind, b] of Object.entries(BUILD)) {
  beats(kind, 1.6 * b.scale, b.bird ? [1, 4] : [1, 2, 4, 8]);
  beats(kind, 3 * b.scale, b.bird ? [1, 4] : [9, 6]);
  beats(kind, 5 * b.scale, b.bird ? [1, 4] : [1, 6, 8]);
  beats(kind, 8 * b.scale, b.bird ? [1, 4] : [1, 4, 2, 8]);
  for (const [i, edge] of [0.04, 1.9, 4, 7].entries()) {
    for (const last of [names[i], names[i + 1]]) {
      let gait = last;
      for (let k = 0; k < 200; k++) {
        gait = gaitFor(b.scale * (edge + (i ? 0.04 : 0.01) * Math.sin(k)), kind, gait);
        assert.equal(gait, i && k > 0 ? names[i + 1] : last);
      }
    }
  }
  for (let i = 0; i <= 1200; i++) {
    const v = i * b.scale / 100;
    for (const clip of ['walk', 'run']) assert(Math.abs(cycle(v, kind, clip) * beasts.pace(kind, clip, 1) - v) < eps);
  }
  const size = kind.startsWith('horse') ? 1.12 : 1, ref = ride(kind, 60, size);
  ride(kind, 30, size, ref); ride(kind, 20, size, ref);
  if (b.bird) ride(kind, 240, size);
}
// Reuse a near slot with the old call, including the shadow and the lowered body.
const legacy = { kind: 'horse', x: 1, y: 2, z: 3, yaw: 0, clip: 'walk', t: 0.5, low: 1 };
beasts.begin(); beasts.draw(legacy, 0); beasts.end();
const slot = beasts.sets.all[0].b.array; assert.equal(slot[26], 0); assert.equal(slot[15], Math.fround(0.76)); assert.equal(slot[19], slot[15]);
assert.equal(slot[4], Math.fround(514 + 17 * 0.5 / 1.167)); assert.equal(beasts.pace('horse', 'run', 1), 2.4 / 0.583);
const m = new Mover(); m.step(0.05, 2, 1); assert(m.headYaw > 0 && !m.yaw && m.pitch > 0);
for (const pause of [1, 5, 12, 25, 40]) {
  const h = new Mover(), dt = 1 / 60;
  for (let i = 0; i < 120; i++) h.step(dt, 1.3, 0.5);
  while (h.v) h.step(dt, 0, 0);
  for (let i = 0; i < pause; i++) h.step(dt, 0, 0);
  for (let i = 0; i < 60; i++) {
    const before = h.feet.slice(); h.step(dt, 2, 0);
    for (let k = 0; k < 4; k++) {
      const y = h.feet[k * 4 + 1]; assert(Math.abs(y - before[k * 4 + 1]) <= 2 * dt);
      if (h.progress[k] < h.hold) assert(y < eps);
    }
  }
}
const trace = seed => Array.from({ length: 2400 }, (_, i) => idle(seed, i / 5));
const a = trace(0.134); assert.deepEqual(a, trace(0.134)); assert.notDeepEqual(a, trace(0.135)); assert.equal(new Set(a).size, 7);
console.log(Object.keys(BUILD).length, 'kinds,', contacts, 'planted samples, worst slide', (100 * slide).toFixed(4), 'cm, worst path difference', (100 * drift).toFixed(3) + '%');

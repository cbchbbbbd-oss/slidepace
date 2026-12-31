// Calm sounds under the study: rain, brown noise, the sea, the cabin of an aeroplane, wind in trees. Made here by rules, without a file and without the internet. The iPad makes the same ones, sample for sample (SlidePace/Engine/CalmSound.swift).
export const KINDS = ['rain', 'brown', 'sea', 'cabin', 'wind'];
/** Samples a second, the length of the loop (longer than a minute, so that nothing comes back within one), and the second in which its end melts into its beginning. */
export const RATE = 32000, SECONDS = 64, MELT = 1;
/** The highest peak of each at full volume. The ceiling is -14 dBFS (0.1995); rain stays further below it, because the ear takes it for louder. */
export const PEAK = { rain: 0.11, brown: 0.18, sea: 0.18, cabin: 0.18, wind: 0.18 };
const HOP = 64;

/** Numbers from 0 to 1 that only depend on the seed. */
const dice = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
/** Lets through what is slower than `hz`. */
class Low { constructor(hz) { this.a = 1 - Math.exp(-2 * Math.PI * hz / RATE); this.y = 0; } next(x) { return this.y += this.a * (x - this.y); } }
/** Rings at `hz` for about `time` seconds when it is struck. */
class Ring { constructor(hz, time) { const r = Math.exp(-1 / (time * RATE)); this.b = 2 * r * Math.cos(2 * Math.PI * hz / RATE); this.c = r * r; this.y = 0; this.z = 0; } next(x) { const v = x + this.b * this.y - this.c * this.z; this.z = this.y; this.y = v; return v; } }

/** What comes and goes, waves and gusts: when each begins and how high it is, all round the loop. */
function swells(rnd, seconds, every) {
  const n = Math.max(1, Math.round(seconds / every)), gaps = [], out = []; let sum = 0, at = 0;
  for (let i = 0; i < n; i++) { gaps.push(0.65 + 0.7 * rnd()); sum += gaps[i]; }
  for (let i = 0; i < n; i++) { out.push([at, 0.5 + 0.5 * rnd()]); at += gaps[i] / sum * seconds; }
  return out;
}
/** Their height every HOP samples: each rises for `rise` seconds and dies away over `fall`, `late` seconds behind its time. */
function tide(list, seconds, rise, fall, late) {
  const n = Math.round(seconds * RATE / HOP), out = new Float64Array(n);
  for (const [at, high] of list) for (let i = 0; i < n; i++) {
    let d = (i * HOP / RATE - at - late) % seconds; if (d < 0) d += seconds;
    out[i] += d < rise ? high * (d / rise) * (d / rise) * (3 - 2 * d / rise) : high * Math.exp((rise - d) / fall) * (1 - (d - rise) / (seconds - rise));
  }
  return out;
}

/** One ear of one kind: what gives its next sample. `a` and `b` are the tides at that moment. */
const EARS = {
  rain: rnd => {
    const top = new Low(6000), soft = new Low(6000), foot = new Low(700), ground = new Low(260), drops = [[1150, 0.006], [1700, 0.005], [2300, 0.004], [3100, 0.003], [4200, 0.0025]].map(([hz, time]) => new Ring(hz, time));
    return a => { const x = 2 * rnd() - 1, fall = rnd() < 70 / RATE ? Math.floor(rnd() * 5) : -1, hard = fall < 0 ? 0 : 0.04 + 0.2 * rnd() ** 3; let y = (soft.next(top.next(x)) - foot.next(x)) * (0.85 + 0.25 * a) + 1.4 * ground.next(x); for (let i = 0; i < 5; i++) y += drops[i].next(i === fall ? hard : 0); return y; };
  },
  brown: rnd => { const low = new Low(28), still = new Low(14); return a => { const y = low.next(2 * rnd() - 1); return (y - still.next(y)) * (0.9 + 0.1 * a); }; },
  sea: rnd => {
    const one = new Low(320), two = new Low(320), still = new Low(25), top = new Low(3800), foot = new Low(700);
    return (a, b) => { const x = 2 * rnd() - 1, y = two.next(one.next(x)); return (y - still.next(y)) * (1 + 2.4 * a) + (top.next(x) - foot.next(x)) * (0.1 + 0.32 * b); };
  },
  cabin: rnd => {
    const one = new Low(210), two = new Low(210), still = new Low(30), top = new Low(2400), foot = new Low(500), hum = new Ring(98, 0.05), over = new Ring(196, 0.04);
    return a => { const x = 2 * rnd() - 1, y = two.next(one.next(x)); return (y - still.next(y)) * (1.9 + 0.2 * a) + 0.2 * (top.next(x) - foot.next(x)) + 0.0001 * hum.next(x) + 0.00008 * over.next(x); };
  },
  wind: rnd => {
    const one = new Low(520), two = new Low(520), still = new Low(170), top = new Low(6500), foot = new Low(2200), flutter = new Low(5);
    return (a, b) => { const x = 2 * rnd() - 1, y = two.next(one.next(x)), f = Math.max(0, 1 + 20 * flutter.next(2 * rnd() - 1)); return (y - still.next(y)) * (0.5 + 1.6 * a) + (top.next(x) - foot.next(x)) * f * (0.08 + 0.26 * b); };
  },
};
/** How often something comes, and rise, fall and delay of the tides it carries: one for all, or a second one for the high part. */
const TIDES = { rain: [11, [4, 5, 0]], brown: [16, [6, 6, 0]], sea: [8.5, [3, 1.8, 0], [1.4, 2.6, 2.2]], cabin: [16, [6, 6, 0]], wind: [7.5, [2.4, 2.6, 0], [2, 1.8, 0.5]] };

/** The loop of a kind, [left, right], piece by piece: between two pieces the page may breathe. The same seed gives the same loop. */
export function* weave(kind, seed = 1, seconds = SECONDS) {
  const rnd = dice(seed), [every, first, second] = TIDES[kind], list = swells(rnd, seconds, every), a = tide(list, seconds, ...first); yield;
  const b = second ? tide(list, seconds, ...second) : a, n = a.length * HOP, melt = MELT * RATE, sides = []; let peak = 0; yield;
  for (let side = 0; side < 2; side++) {
    const next = EARS[kind](rnd), out = new Float32Array(n), tail = new Float32Array(melt); let sum = 0;
    for (let i = 0; i < n + melt; i++) {
      // the sea and the gusts reach the right ear a moment earlier
      const p = i / HOP + side * 90, k = Math.floor(p), part = p - k, u = k % a.length, v = (k + 1) % a.length, y = next(a[u] + (a[v] - a[u]) * part, b[u] + (b[v] - b[u]) * part);
      if (i < n) out[i] = y; else tail[i - n] = y;
      if (i % 4096 === 4095) yield;
    }
    for (let i = 0; i < melt; i++) { const w = i / melt * Math.PI / 2; out[i] = out[i] * Math.sin(w) + tail[i] * Math.cos(w); }
    for (let i = 0; i < n; i++) sum += out[i];
    const mean = sum / n; for (let i = 0; i < n; i++) { out[i] -= mean; peak = Math.max(peak, Math.abs(out[i])); if (i % 65536 === 65535) yield; }
    sides.push(out);
  }
  for (const out of sides) for (let i = 0; i < n; i++) { out[i] *= PEAK[kind] / peak; if (i % 65536 === 65535) yield; }
  return sides;
}
/** The same in one go. */
export function noise(kind, seed, seconds) { const w = weave(kind, seed, seconds); let r; do r = w.next(); while (!r.done); return r.value; }

/** Seconds: how long a sound takes to come, to become softer or louder, and to go. In a break it keeps `SOFT` of its strength. */
export const COME = 4, BEND = 2, GO = 2, SOFT = 0.35;
/** The one that is on, `{ kind, level }`, and once it is made the graph it is heard through: `ctx`, `from`, `gain`. `gone` keeps its promise when the one before has let go. */
let on = null, soft = false, gone = Promise.resolve();
const wait = seconds => new Promise(done => setTimeout(done, seconds * 1000));
/** Makes a loop without holding up the page: eight milliseconds of work, then a breath. Stops when it is no longer wanted. */
async function made(x) { const w = weave(x.kind, Date.now() >>> 0); while (on === x) { const until = performance.now() + 8; do { const r = w.next(); if (r.done) return r.value; } while (performance.now() < until); await wait(0); } }
function glide(x, to, seconds) { const g = x.gain.gain, now = x.ctx.currentTime, was = g.value; g.cancelScheduledValues(now); g.setValueAtTime(was, now); g.linearRampToValueAtTime(to, now + seconds); }
const strength = () => on.level * (soft ? SOFT : 1);
/** Fades out what is on and lets everything go. */
function leave(seconds) { const x = on; on = null; if (x?.ctx) { glide(x, 0, seconds); gone = wait(seconds + 0.1).then(() => { x.from.stop(); x.from.disconnect(); x.gain.disconnect(); return x.ctx.close(); }).catch(() => {}); } return gone; }

/** Starts a kind softly, volume 0 to 1. Said again for the kind that is on, it only takes the new volume; another kind comes when the first has gone. Anything that is not a kind is silence. */
export async function play(kind, volume = 1) {
  if (!KINDS.includes(kind)) return stop();
  const level = Math.min(1, Math.max(0, volume)) ** 2; // the ear hears half the slider as half as loud
  if (on?.kind === kind) { on.level = level; if (on.ctx) glide(on, strength(), 0.3); return; }
  const before = leave(0.6), mine = on = { kind, level }, sides = await made(mine); await before;
  if (on !== mine) return;
  const ctx = mine.ctx = new AudioContext({ latencyHint: 'playback', sampleRate: RATE }), loop = ctx.createBuffer(2, sides[0].length, RATE); sides.forEach((x, i) => loop.copyToChannel(x, i));
  mine.from = ctx.createBufferSource(); mine.from.buffer = loop; mine.from.loop = true; mine.gain = ctx.createGain(); mine.gain.gain.value = 0;
  mine.from.connect(mine.gain); mine.gain.connect(ctx.destination); mine.from.start(); glide(mine, strength(), COME);
}
/** Softer in a break, and back again. May be said at every tick. */
export function soften(yes) { if (soft === !!yes) return; soft = !!yes; if (on?.ctx) glide(on, strength(), BEND); }
/** Ends softly and lets everything go. The promise is kept when nothing is left. */
export function stop() { soft = false; return leave(GO); }

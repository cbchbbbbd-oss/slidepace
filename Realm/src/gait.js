// Metres to the hip, metres to the neck from the middle, strides in metres and the two clip lengths in seconds.
function animal(leg, neck, walk, run, slow, fast, push, brake, side, bird = false) {
  return { leg, neck, walk, run, slow, fast, push, brake, side, bird, scale: Math.sqrt(leg) };
}
const horse = animal(1, 0.39, 1.25, 2.4, 1.167, 0.583, 2, 3.2, 4.8), cow = animal(0.84, 0.45, 1.1, 1.9, 1.167, 0.583, 1.5, 2.8, 3.5);
const donkey = animal(0.73, 0.23, 1.15, 2, 1.167, 0.5, 1.9, 3.5, 4), deer = animal(0.78, 0.25, 1.1, 2, 1.167, 0.5, 4, 6, 6);
const dog = animal(0.39, 0.21, 0.45, 1.1, 1.042, 0.542, 4.5, 7, 7), cat = animal(0.17, 0.11, 0.24, 0.44, 1.05, 0.52, 5, 8, 8);
const goat = animal(0.54, 0.23, 1, 2.3, 1.05, 0.52, 3, 5, 5), sheep = animal(0.48, 0.27, 0.95, 2.1, 1.05, 0.52, 2.5, 4, 4);
const hen = animal(0.125, 0.075, 0.25, 0.36, 0.66, 0.36, 2.8, 5, 4, true), duck = animal(0.08, 0.09, 0.13, 0.2, 0.66, 0.36, 2, 4, 3, true);
export const BUILD = { horse, horse2: horse, cow, bull: cow, donkey, deer, stag: deer, dog, fox: animal(0.32, 0.31, 0.45, 1.1, 1.042, 0.542, 4, 6, 6),
  wolf: animal(0.48, 0.45, 0.6, 1.3, 1.042, 0.542, 4, 6, 6), goat, goat2: goat, sheep, ram: sheep, cat, cat2: cat, hen, hen2: hen, hen3: hen, cock: hen,
  chick: animal(0.035, 0.025, 0.07, 0.1, 0.66, 0.36, 2, 4, 3, true), duck, duck2: duck, goose: duck };

const TAU = 2 * Math.PI, clamp = (x, a, b) => Math.max(a, Math.min(b, x)), limit = (x, a) => clamp(x, -a, a), near = a => a - TAU * Math.round(a / TAU);
const NAMES = ['stand', 'walk', 'trot', 'canter', 'gallop'], UP = [0.06, 1.9, 4, 7], DOWN = [0.02, 1.7, 3.65, 6.5];
/** The same Froude number for long legs and short ones. */
export function gaitFor(speed, kind = 'horse', last = 'stand') {
  const scale = BUILD[kind].scale; let i = Math.max(0, NAMES.indexOf(last));
  while (i < 4 && speed > UP[i] * scale) i++;
  while (i && speed <= DOWN[i - 1] * scale) i--;
  return NAMES[i];
}
const picture = gait => gait === 'stand' ? 'idle' : gait === 'walk' ? 'walk' : 'run';
/** Clip seconds per second. During a blend both pictures cover the same ground. */
export function cycle(speed, kind = 'horse', clip = picture(gaitFor(speed, kind)), size = 1) {
  const b = BUILD[kind]; return clip === 'idle' ? 1 : speed * (clip === 'walk' ? b.slow : b.fast) / (size * b[clip]);
}

const THINGS = ['graze', 'look', 'shake', 'shift', 'swish', 'paw'], SPAN = [7, 2.2, 0.85, 1.7, 1.2, 1.6];
/** Each animal has its own clock, including those born with a fractional seed. */
export function idle(seed, t) {
  const s = seed * 379.61803398875, time = t / (8 + 3 * (s - Math.floor(s))) + s, k = Math.floor(time);
  const r = Math.sin(k * 78.233 + seed * 127.1) * 43758.5453, i = Math.floor((r - Math.floor(r)) * THINGS.length);
  return (time - k) * 10 < SPAN[i] ? THINGS[i] : 'idle';
}

// Fraction of a stride planted, lift, rise and the beats of hind, fore, other hind, other fore.
const WALK = { hold: 0.59, lift: 0.14, rise: 0.018, beat: [0, 0.25, 0.5, 0.75] };
const STEPS = { stand: WALK, walk: WALK, trot: { hold: 0.37, lift: 0.19, rise: 0.045, beat: [0, 0.5, 0.5, 0] },
  canter: { hold: 0.29, lift: 0.24, rise: 0.055, beat: [0, 0.22, 0.22, 0.46] }, gallop: { hold: 0.23, lift: 0.28, rise: 0.07, beat: [0, 0.42, 0.14, 0.56] } };
const smooth = x => x * x * (3 - 2 * x);

/** One per animal. Angles in radians, forward along +z. Advance x,z by v*dt along the returned yaw.
 * The result is reused, including the two clip clocks and four local foot transforms for Beasts.draw. */
export class Mover {
  constructor(kind = 'horse', yaw = 0, size = 1) {
    this.kind = kind; this.size = size; this.yaw = yaw; this.build = BUILD[kind]; this.radius = 1.5 * this.build.leg * size;
    this.v = this.w = this.lean = this.pitch = this.headYaw = this.headPitch = this.rise = this.bend = 0;
    this.gait = 'stand'; this.clip = this.from = 'idle'; this.rate = 1; this.t = this.ft = this.mix = this.phase = 0;
    this.feet = new Float64Array(16); this.progress = new Float64Array(4); this.hold = WALK.hold; this.lift = WALK.lift;
    this.rest = 1;
    /** How fast it may turn on the spot, in radians a second, stepping round with its feet. 0: only while it goes. `tight`: the smallest circle, in lengths of its leg. */
    this.pivot = 0;
  }
  step(dt, speed, direction) {
    if (dt <= 0) return this;
    const b = this.build, leg = b.leg * this.size, dv = clamp(Math.max(0, speed) - this.v, -b.brake * dt, b.push * dt);
    this.v += dv; const v = this.v, e = near(direction - this.yaw), look = this.headYaw;
    this.radius = (this.tight ?? 1.5) * leg + v * v / b.side;
    // The eyes lead. The sideways acceleration, even while braking, stays below b.side.
    this.headYaw += limit(limit(e, 0.52) - look, 2.6 * dt);
    const most = Math.max(v / this.radius, this.pivot * clamp(1 - v / (0.9 * b.scale), 0, 1)), turn = limit(3 * look, most);
    this.w = limit(this.w + limit(turn - this.w, 5 * dt), most); if (this.pivot && v < 0.02 && Math.abs(e) < 0.03) this.w = 0;
    const da = this.w * dt; this.yaw += da;
    this.lean += limit(Math.atan(v * this.w / 9.81) - this.lean, 1.6 * dt);
    this.bend += limit(limit(this.w * leg / (v + 0.5), 0.18) - this.bend, dt);
    this.pitch += limit(0.075 * dv / (dt * (dv > 0 ? b.push : b.brake)) - this.pitch, 0.45 * dt);
    this.gait = gaitFor(v, this.kind, this.gait); this.play(dt, picture(this.gait));
    const g = STEPS[this.gait], ds = v * dt / this.size, stride = this.gait === 'walk' || this.gait === 'stand' ? b.walk : b.run;
    // A chick can take almost a whole stride in a single frame. Turn once, then cover the straight segment.
    const round = this.pivot ? Math.abs(da) * b.leg * 0.75 * clamp(1 - v / (0.9 * b.scale), 0, 1) : 0, go = ds + round, n = Math.max(1, Math.ceil(go / (0.12 * stride))), d = go / (stride * n);
    for (let i = 0; i < n; i++) {
      this.phase = (this.phase + d) % 1;
      this.plant(dt / n, ds / n, i ? 0 : da, d ? da / (d * n) : 0, d ? ds / (d * n) : 0, d, g);
    }
    const a = TAU * this.phase, walk = g === WALK, weight = Math.min(1, v / b.scale);
    const bounce = walk ? Math.sin(2 * a) : this.gait === 'trot' ? -Math.cos(2 * a) : -Math.sin(a);
    this.rise += limit(leg * weight * g.rise * bounce - this.rise, 1.5 * leg * dt);
    this.headPitch += limit(weight * (walk ? 0.085 * Math.sin(2 * a - 0.6) : 0.036 * Math.sin(a)) - this.headPitch, 1.4 * dt);
    return this;
  }
  /** Swap the two clocks halfway through, when changing their names costs no jump in weight. */
  play(dt, want) {
    const k = this.kind, size = this.size;
    if (!this.mix && want !== this.clip) { this.from = want; this.ft = want === 'idle' ? 0 : this.phase * (want === 'walk' ? this.build.slow : this.build.fast); }
    this.t += dt * cycle(this.v, k, this.clip, size); this.ft += dt * cycle(this.v, k, this.from, size);
    this.mix = clamp(this.mix + (this.from === want && this.clip !== want ? 1 : -1) * dt / 0.24, 0, 1);
    if (this.mix > 0.5) { const c = this.clip, t = this.t; this.clip = this.from; this.t = this.ft; this.from = c; this.ft = t; this.mix = 1 - this.mix; }
    this.rate = cycle(this.v, k, this.clip, size);
  }
  /** The baked contacts are uneven. Undo the whole body step under each planted foot, including yaw.
   * Only a lifted foot can move to a new print. Ease the beats into their new order over a change of gait. */
  plant(dt, ds, da, swing, stride, d, g) {
    if (!d && this.rest >= 1) return;
    const b = this.build, f = this.feet, c = Math.cos(da), s = Math.sin(da), hold = this.hold;
    this.hold += limit(g.hold - hold, d * 0.25); this.lift += limit(g.lift - this.lift, d * 0.1);
    const start = this.rest > 0; this.rest = d ? 0 : Math.min(1, this.rest + dt);
    for (let i = 0; i < 4; i++) {
      if (b.bird && (i & 1)) continue;
      const j = i * 4, x = f[j], z = f[j + 2], beat = b.bird ? i * 0.25 : g.beat[i];
      f[j] = c * x - s * z; f[j + 2] = s * x + c * z - ds; f[j + 3] -= da;
      if (!d) {
        // Put down a raised foot, then square up one at a time.
        const u = clamp((this.rest * 5 - i) / 2, 0, 1), prev = Math.max(0, u - dt / 0.4);
        const left = u === 1 ? 0 : (1 - smooth(u)) / (1 - smooth(prev));
        f[j] *= left; f[j + 2] *= left; f[j + 3] *= left;
        f[j + 1] = u === 1 ? 0 : Math.max(0, f[j + 1] - b.leg * dt * 2, Math.sin(Math.PI * u) * Math.min(b.leg * 0.07, Math.abs(z) + Math.abs(x)));
        continue;
      }
      // If asked to go again halfway through squaring up, resume the swing at its present height.
      let q = this.progress[i];
      if (start) q = f[j + 1] ? hold + (1 - hold) * Math.asin(Math.min(1, f[j + 1] / (b.leg * this.lift))) / Math.PI : Math.max(0, hold - 0.5 * beat);
      // While it gathers speed a foot can be left behind: it is picked up at once and catches up.
      if (q < hold && d && f[j + 1] === 0 && -f[j + 2] > 0.5 * g.hold * stride * 1.12 + b.leg * 0.1) q = hold;
      const error = this.phase - beat - q - d;
      const next = q + d + limit(error - Math.round(error), d * 0.35);
      this.progress[i] = next % 1;
      if (next <= this.hold) continue;
      const u = Math.min(1, (next - this.hold) / (1 - this.hold)), prev = Math.max(0, (q - hold) / (1 - hold));
      const take = u === 1 ? 1 : (smooth(u) - smooth(prev)) / (1 - smooth(prev));
      const ahead = 0.5 * this.hold + 1 - next, reach = stride * ahead, angle = ahead * swing;
      f[j] += take * (0.5 * angle * reach - f[j]); f[j + 2] += take * (reach - f[j + 2]); f[j + 3] += take * (angle - f[j + 3]);
      f[j + 1] = b.leg * this.lift * Math.sin(Math.PI * u);
    }
  }
}

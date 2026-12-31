// The calm sounds, without a sound card: how loud they are, their seam, what sets them apart, and that one graph at most is ever open. The samples both devices must give stand in SlidePaceTests/CalmSoundTests.swift.
import assert from 'node:assert/strict'; import fs from 'node:fs'; import { KINDS, RATE, SECONDS, PEAK, COME, BEND, GO, SOFT, noise, play, soften, stop } from '../src/ui/calm.js';
const CEILING = 10 ** (-14 / 20), db = x => 10 * Math.log10(x), power = (x, from = 0, to = x.length) => { let s = 0; for (let i = from; i < to; i++) s += x[i] * x[i]; return s / (to - from); };
/** The usual transform, in place; the length is a power of two. */
function fft(re, im) { const n = re.length; for (let i = 1, j = 0; i < n; i++) { let bit = n >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; } } for (let len = 2; len <= n; len *= 2) { const half = len / 2, turn = -2 * Math.PI / len, c = new Float64Array(half).map((_, k) => Math.cos(turn * k)), s = new Float64Array(half).map((_, k) => Math.sin(turn * k)); for (let i = 0; i < n; i += len) for (let k = 0; k < half; k++) { const p = i + k, q = p + half, x = re[q] * c[k] - im[q] * s[k], y = re[q] * s[k] + im[q] * c[k]; re[q] = re[p] - x; im[q] = im[p] - y; re[p] += x; im[p] += y; } } }
/** How much of its strength lies in each octave from 62 Hz to 16 kHz, in dB of the whole. */
function octaves(x) { const n = 4096, out = new Array(8).fill(0); let all = 0; for (let at = 0; at + n <= x.length; at += n * 4) { const re = new Float64Array(n).map((_, i) => x[at + i] * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / n))), im = new Float64Array(n); fft(re, im); for (let k = 1; k < n / 2; k++) { const p = re[k] ** 2 + im[k] ** 2, o = Math.floor(Math.log2(k * RATE / n / 62.5)); all += p; if (o >= 0 && o < 8) out[o] += p; } } return out.map(p => db(p / all)); }
/** How much it is like itself later on: the greatest likeness at any distance from one second to a minute, 1 is the same. */
function likeness(x) { const n = 2 ** 20, re = new Float64Array(n), im = new Float64Array(n), short = Math.floor(x.length / 4); for (let i = 0; i < short; i++) re[i] = (x[4 * i] + x[4 * i + 1] + x[4 * i + 2] + x[4 * i + 3]) / 4; const own = power(re) * n; fft(re, im); for (let i = 0; i < n; i++) { re[i] = re[i] ** 2 + im[i] ** 2; im[i] = 0; } fft(re, im); let most = 0; for (let lag = RATE / 4; lag < 60 * RATE / 4; lag++) most = Math.max(most, Math.abs(re[lag]) / n / own / (1 - lag / short)); return most; }

// ---- the noise ----
assert.deepEqual(KINDS, ['rain', 'brown', 'sea', 'cabin', 'wind']); assert(SECONDS > 60, 'the loop is longer than a minute');
const heard = {};
for (const kind of KINDS) {
  const sides = noise(kind, 1); assert.equal(sides.length, 2);
  for (const [ear, x] of sides.entries()) {
    const at = `${kind}, ${ear ? 'right' : 'left'}`; assert.equal(x.length, SECONDS * RATE, at);
    let peak = 0, sum = 0, steepest = 0, steps = 0; for (let i = 0; i < x.length; i++) { peak = Math.max(peak, Math.abs(x[i])); sum += x[i]; if (i) { const d = Math.abs(x[i] - x[i - 1]); steepest = Math.max(steepest, d); steps += d * d; } }
    assert(peak <= CEILING, `${at}: ${db(peak ** 2).toFixed(2)} dBFS`); assert(Math.abs(sum / x.length) < 1e-6, `${at}: stands beside the middle by ${sum / x.length}`);
    // the seam is a step like any other, and it is neither a hole nor a bump
    const usual = Math.sqrt(steps / x.length), seam = Math.abs(x[0] - x.at(-1)); assert(seam <= Math.min(steepest, 5 * usual), `${at}: a click at the seam, ${seam / usual} times the usual step`);
    if (['rain', 'brown', 'cabin'].includes(kind)) { const melt = power(x, 0, RATE), rest = power(x, 2 * RATE, 9 * RATE); assert(Math.abs(db(melt / rest)) < 2, `${at}: ${db(melt / rest)} dB at the seam`); }
  }
  assert(Math.abs(Math.max(...sides.map(x => x.reduce((m, y) => Math.max(m, Math.abs(y)), 0))) - PEAK[kind]) < 1e-6, `${kind}: as loud as it says`);
  let both = 0; for (let i = 0; i < sides[0].length; i++) both += sides[0][i] * sides[1][i]; assert(Math.abs(both / sides[0].length) < 0.1 * Math.sqrt(power(sides[0]) * power(sides[1])), `${kind}: each ear has its own`);
  const most = likeness(sides[0]); assert(most < 0.15, `${kind}: comes back within a minute (${most})`);
  heard[kind] = octaves(sides[0]);
}
{ const x = noise('rain', 1)[0], twice = x.map((_, i) => x[i % (20 * RATE)]); assert(likeness(twice) > 0.9, 'a loop of twenty seconds would be noticed'); }
// the five are five: in at least one octave each pair is 6 dB apart, and each is what it is called
const loudest = k => heard[k].indexOf(Math.max(...heard[k]));
for (const [i, a] of KINDS.entries()) for (const b of KINDS.slice(i + 1)) assert(Math.max(...heard[a].map((x, o) => Math.abs(x - heard[b][o]))) > 6, `${a} and ${b} sound alike`);
assert(loudest('rain') >= 4, 'rain is bright'); assert(loudest('cabin') <= 1, 'the cabin is deep'); for (let o = 1; o < 6; o++) { const fall = heard.brown[o - 1] - heard.brown[o]; assert(fall > 1.5 && fall < 4.5, `brown noise falls evenly, 3 dB from octave to octave (${fall})`); }
{ const swing = kind => { const x = noise(kind, 1)[0], s = []; for (let i = 0; i + RATE / 2 <= x.length; i += RATE / 2) s.push(db(power(x, i, i + RATE / 2))); s.sort((a, b) => a - b); return s.at(-7) - s[6]; }; assert(swing('sea') > 5 && swing('wind') > 5, 'the sea and the wind come and go'); assert(swing('rain') < 3 && swing('brown') < 3.5 && swing('cabin') < 3.5, 'the others are even'); }
// the seed alone decides
assert.deepEqual(noise('sea', 5, 12), noise('sea', 5, 12)); assert.notDeepEqual(noise('sea', 5, 12), noise('sea', 6, 12));
for (let seed = 2; seed < 6; seed++) for (const kind of KINDS) for (const x of noise(kind, seed * 987654321 >>> 0, 12)) { let peak = 0; for (const y of x) peak = Math.max(peak, Math.abs(y)); assert(peak <= CEILING && peak > 0.02, `${kind}, seed ${seed}`); }
// and the iPad gives the same samples
const swift = fs.readFileSync(new URL('../../SlidePaceTests/CalmSoundTests.swift', import.meta.url), 'utf8'), rows = [...swift.matchAll(/^\s*\("(\w+)", \[([^\]]+)\]\),?$/gm)], places = JSON.parse(swift.match(/let places = (\[[\d, ]+\])/)[1]);
const samples = kind => noise(kind, 7, 12).flatMap(x => places.map(i => x[i]));
if (process.argv.includes('--samples')) { for (const kind of KINDS) console.log(`        ("${kind}", [${samples(kind).map(x => x.toFixed(8)).join(', ')}]),`); process.exit(); }
assert.deepEqual(rows.map(r => r[1]), KINDS);
for (const [, kind, list] of rows) samples(kind).forEach((x, i) => assert(Math.abs(x - +list.split(',')[i]) < 1e-6, `${kind}, sample ${i}: ${x} here, ${list.split(',')[i]} on the iPad`));

// ---- what plays them: a page with a clock of its own ----
let now = 0; const jobs = []; globalThis.setTimeout = (f, ms = 0) => { jobs.push({ at: now + ms / 1000, f }); };
const turn = () => new Promise(done => setImmediate(done)), pass = async seconds => { const end = now + seconds; for (;;) { await turn(); jobs.sort((a, b) => a.at - b.at); if (!jobs.length || jobs[0].at > end + 1e-9) break; const j = jobs.shift(); now = Math.max(now, j.at); j.f(); } now = end; await turn(); };
let open = 0, most = 0, made = []; const near = (a, b, why) => assert(Math.abs(a - b) < 1e-3, `${why}: ${a}, not ${b}`);
class Param { constructor() { this.v = 0; this.ramp = null; } get value() { const r = this.ramp; return !r ? this.v : now >= r.end ? r.to : r.from + (r.to - r.from) * (now - r.start) / (r.end - r.start); } set value(x) { this.v = x; this.ramp = null; } cancelScheduledValues() { this.v = this.start = this.ramp?.from ?? this.v; this.ramp = null; } setValueAtTime(x) { this.v = x; } linearRampToValueAtTime(to, end) { assert(end > now, 'never at once'); this.ramp = { from: this.v, to, start: now, end }; } }
class Node { constructor() { this.to = null; this.gain = new Param(); } connect(x) { this.to = x; } disconnect() { this.to = null; } start() { this.on = true; } stop() { this.on = false; } }
globalThis.AudioContext = class { constructor(o) { this.options = o; this.destination = 'ears'; open++; most = Math.max(most, open); made.push(this); } get currentTime() { return now; } createBuffer(n, length, rate) { return { n, length, rate, sides: [], copyToChannel(x, i) { this.sides[i] = x; } }; } createBufferSource() { return this.from = new Node(); } createGain() { return this.gain = new Node(); } close() { assert(!this.from.on && !this.from.to && !this.gain.to, 'let go before it is closed'); near(this.gain.gain.value, 0, 'silent before it is closed'); open--; return Promise.resolve(); } };
await pass(60); assert.equal(made.length, 0, 'nothing is opened before it is asked for'); soften(true); soften(false); await stop(); assert.equal(made.length, 0);
play('rain', 0.5); await pass(1); assert.equal(open, 1); const first = made[0], g = first.gain.gain; assert(first.from.loop && first.from.on && first.from.to === first.gain && first.gain.to === 'ears'); assert.equal(first.from.buffer.length, SECONDS * RATE); assert(g.value < 0.25 / COME * 1.01, 'it comes softly'); await pass(COME); near(g.value, 0.25, 'half the volume');
play('rain', 1); await pass(1); assert.equal(made.length, 1, 'a new volume needs no new graph'); near(g.value, 1, 'full'); play('rain', 7); await pass(1); near(g.value, 1, 'never more than full');
soften(true); await pass(BEND / 4); soften(true); await pass(BEND / 4); near(g.value, (1 + SOFT) / 2, 'on the way to softer, however often it is said'); await pass(BEND); near(g.value, SOFT, 'softer in a break'); play('rain', 0.5); await pass(1); near(g.value, SOFT / 4, 'a new volume in a break'); soften(false); await pass(BEND); near(g.value, 0.25, 'and back');
// another kind comes when the first has gone
play('sea', 1); await pass(0.3); assert.equal(made.length, 1); assert(g.value > 0 && g.value < 0.25); await pass(1); assert.equal(made.length, 2); assert.equal(open, 1); await pass(COME); near(made[1].gain.gain.value, 1, 'the sea');
// a soft end, and nothing is left
let left = false; stop().then(() => { left = true; }); await pass(GO / 2); near(made[1].gain.gain.value, 0.5, 'half gone'); assert(!left); await pass(GO); assert(left); assert.equal(open, 0);
// one after the other in a hurry, stopped before it was made, and what is not a kind
for (const k of KINDS) { play(k); await turn(); } await pass(10); assert.equal(open, 1); assert.equal(made.length, 3, 'only the last one is opened'); play('none'); await pass(3); assert.equal(open, 0, 'what is not a kind is silence'); play('wind'); await turn(); stop(); await pass(10); assert.equal(made.length, 3, 'stopped before it was made');
play('wind'); await pass(5); stop(); await pass(0.5); play('wind'); await pass(0.5); assert.equal(open, 1); assert.equal(made.length, 4, 'the old one goes first'); await pass(3); assert.equal(open, 1); assert.equal(made.length, 5); stop(); await pass(3); assert.equal(open, 0); assert.equal(most, 1, 'one graph at most');
soften(true); stop(); await pass(3); play('brown'); await pass(6); near(made.at(-1).gain.gain.value, 1, 'the next session does not begin in a break'); await Promise.all([stop(), pass(3)]); assert.equal(open, 0);
// ---- and what it costs ----
const from = process.cpuUsage(); for (const kind of KINDS) noise(kind, 3); const spent = process.cpuUsage(from);
console.log(`the calm sounds hold (${KINDS.map(k => `${k} ${db(PEAK[k] ** 2).toFixed(1)} dBFS`).join(', ')}; making one takes ${Math.round((spent.user + spent.system) / 5000)} ms)`);

// node Realm/bench/people.mjs : do the people and the animals of the kingdom live? Ten days in three towns, without a picture, and then what one picture of them costs against the code as it was before. It says what it found and ends with an error when something is not as it should be.
import { execFile } from 'child_process'; import { fileURLToPath } from 'url'; import inspector from 'inspector/promises'; import { code, town, walls, soles, feet, posed, days } from './walks.mjs';
const DAYS = 10, SLOW = 30, DT = 1 / 15;
/** The movements that belong to a trade. Four of them at least have to be seen. */
const OWN = { smith: ['forge', 'bellows', 'quench', 'file'], farmer: ['hoe', 'sow', 'harvest', 'water', 'tote'], builder: ['hammer', 'lay', 'saw', 'measure', 'kneel'], guard: ['guard', 'scan', 'lean', 'salute'], merchant: ['call', 'weigh', 'count', 'offer'], scholar: ['read', 'write', 'lecture', 'ponder'], fisher: ['cast', 'angle', 'haul', 'mend', 'tote'], rider: ['watchride', 'pat', 'sweep', 'gallop'], soldier: ['guard', 'thrust', 'parry', 'shoot'] };
/** Two centimetres for a foot that carries; how fast somebody on foot, on a horse or on four legs may turn, in a second; nobody waits on his way longer than this. */
const SLIP = 0.02, TURN = 3.5, REIN = 1.5, WAIT = 12;
const near = v => v - Math.round(v / (2 * Math.PI)) * 2 * Math.PI;

/** Ten days in one town. */
async function live(name) {
  const t = await town(await code(), name), L = t.life, S = soles(t.folk), wall = walls(t), o = new Float32Array(12), p = {}, was = new Map(), seen = {}, herd = {}, r = { name, people: 0, looks: 0, inside: 0, herdInside: 0, herdLooks: 0, passage: 0, outside: 0, shut: 0, steps: 0, slips: 0, slip: 0, turns: 0, turn: 0, idle: 0, still: 0, bumps: 0, pairs: 0, ranks: 0, rows: 0, seen, herd, why: {} };
  L.warm(5); r.people = L.men.size + L.kids.length; let n = 0;
  for (const q of days(DAYS, SLOW, DT)) {
    L.step(q.dt, q.h, q.T); const all = L.who, ring = L.gates.filter(g => g.ring && g.shut && g.k > 0.6); if (ring.length) r.shut += DT;
    for (const a of all) {
      if (a.hidden || a.fade < 0.05) { was.delete(a); continue; } r.looks++; const top = a.y0 > 1; /* the plan has four points to a metre: whoever only brushes past a corner is not in the wall */ if (!top && wall(a.x, a.z) && wall(a.x - 0.15, a.z) && wall(a.x + 0.15, a.z) && wall(a.x, a.z - 0.15) && wall(a.x, a.z + 0.15)) r.inside++;
      (seen[a.ride ? 'rider' : L.camps && a.why === 'watch' ? 'guard' : a.why === 'drill' ? 'soldier' : a.trade] ??= {})[a.clip] = 1; if (a.trade && !a.why) r.idle++; else r.why[a.why] = 1;
      for (const g of ring) { const c = Math.cos(g.turn), s = Math.sin(g.turn), X = a.x - g.x, Z = a.z - g.z; if (!top && Math.abs(X * c - Z * s) < g.half && Math.abs(X * s + Z * c) < 0.4) r.passage++; if (!a.local && L.bed(a) && !top) { const at = L.side(a.x, a.z); if ((g.in === at || g.out === at) && at !== L.bed(a)) r.outside++; } }
      let e = was.get(a); if (!e) { was.set(a, { yaw: a.yaw, x: a.x, z: a.z, stood: 0, on: [null, null, null, null], d: [0, 0, 0, 0] }); continue; }
      const w = Math.abs(near(a.yaw - e.yaw)) / DT; e.yaw = a.yaw; r.turn = Math.max(r.turn, w); if (w > (a.ride ? REIN : TURN)) r.turns++;
      /* on his way, and not a hand's breadth further */ if (a.do === 'way' && Math.hypot(a.x - e.x, a.z - e.z) < 0.1) e.stood += DT; else { e.stood = 0; e.x = a.x; e.z = a.z; } r.still = Math.max(r.still, e.stood); if (a.ride || a.clip === 'fall') continue;
      /* A foot stands as long as heel or ball lie on the ground; once the heel is higher than a hand it only rolls off its toes. */
      posed(L, a, p); feet(t.folk, S, p, o); for (let k = 0; k < 4; k++) { const h = o[k * 3 + 1], x = o[k * 3], z = o[k * 3 + 2]; if (h < (k % 2 ? 0.0064 : 0.0115) * p.size && !(k % 2 && o[k * 3 - 2] > 0.1)) { if (e.on[k]) e.d[k] = Math.max(e.d[k], Math.hypot(x - e.on[k][0], z - e.on[k][1])); else { e.on[k] = [x, z]; e.d[k] = 0; } } else if (e.on[k]) { e.on[k] = null; r.steps++; r.slip = Math.max(r.slip, e.d[k]); if (e.d[k] > SLIP) r.slips++; } }
    }
    for (const b of t.life.herd.values()) { if (b.hidden || b.local) continue; r.herdLooks++; if (wall(b.x, b.z)) r.herdInside++; const c = b.low > 0.9 || b.clip === 'sit' ? 'sleeps' : b.tx !== null && b.tx !== undefined ? b.fast ? 'flees' : 'walks' : b.clip === 'graze' || b.clip === 'peck' ? 'grazes' : 'looks up'; herd[c] = 1; if (b.kind === 'dog' && b.tx !== null && all.some(a => Math.hypot(a.x - b.x, a.z - b.z) < 3)) herd.follows = 1; }
    /* twice a second: who stands in whom, and whether those who drill look the same way */
    if (n++ % 8 === 0) { const l = all.filter(a => !a.hidden && !(a.y0 > 1)); r.pairs += l.length; for (let i = 0; i < l.length; i++) for (let j = i + 1; j < l.length; j++) if (Math.abs(l[i].x - l[j].x) < 0.35 && Math.hypot(l[i].x - l[j].x, l[i].z - l[j].z) < 0.35) r.bumps++; const d = l.filter(a => a.why === 'drill' && a.do === 'here' && a.turn !== undefined && a.mode === 0 && !a.ride); for (let i = 1; i < d.length; i++) { r.rows++; if (Math.abs(near(d[i].yaw - d[0].yaw)) < 0.2) r.ranks++; } }
  }
  for (const k in seen) seen[k] = Object.keys(seen[k]); r.herd = Object.keys(herd); r.why = Object.keys(r.why); return r;
}

/** What a picture costs in the greatest town at ten in the morning: time, new objects, bytes, strokes. */
async function cost(old) {
  const K = await code(old); if (!K) return null; const t = await town(K, 'citadel'), L = t.life, cam = { position: { x: 4, y: 18, z: 30 } }; let T = 0; L.warm(10); const picture = () => { T += 1 / 60; L.step(1 / 60, 10, T); L.draw(cam, 4, -2, 40, 1200, {}); }; for (let i = 0; i < 1800; i++) picture();
  const time = []; for (let k = 0; k < 10; k++) { const a = performance.now(); for (let i = 0; i < 300; i++) picture(); time.push((performance.now() - a) / 300); } time.sort((a, b) => a - b); globalThis.gc(); const h = process.memoryUsage().heapUsed; for (let i = 0; i < 1200; i++) picture(); const bytes = (process.memoryUsage().heapUsed - h) / 1200;
  const I = new inspector.Session(), N = 150; I.connect(); await I.post('HeapProfiler.startSampling', { samplingInterval: 1, includeObjectsCollectedByMajorGC: true, includeObjectsCollectedByMinorGC: true }); for (let i = 0; i < N; i++) picture(); const { profile } = await I.post('HeapProfiler.stopSampling'); const strokes = s => Object.values(s).flat().filter(l => l.m.visible && l.m.geometry.instanceCount !== 0).length; return { time: time[2], bytes, objects: profile.samples.length / N, strokes: strokes(t.folk.sets) + strokes(t.beasts.sets) };
}

const [what, arg] = process.argv.slice(2), me = fileURLToPath(import.meta.url), child = (...a) => new Promise((ok, no) => execFile(process.execPath, ['--expose-gc', '--max-semi-space-size=512', me, ...a], { maxBuffer: 1e8 }, (e, out, err) => { if (e) no(new Error(err || e.message)); else ok(JSON.parse(out)); }));
if (what === 'live') console.log(JSON.stringify(await live(arg)));
else if (what === 'cost') console.log(JSON.stringify(await cost(arg === 'before')));
else {
  let bad = 0; const say = (ok, text) => { if (!ok) bad++; console.log((ok ? 'ok    ' : 'WRONG ') + text); }, all = await Promise.all(['hamlet', 'walled', 'citadel'].map(n => child('live', n))), seen = {};
  for (const r of all) { console.log(`\n${r.name}: ${DAYS} days, ${r.people} people, looked at ${r.looks} times`); say(!r.inside, `nobody inside a wall, a fence or a house (${r.inside})`); say(!r.herdInside, `no animal inside one (${r.herdInside} of ${r.herdLooks})`); if (r.name !== 'hamlet') say(r.shut > 0 && !r.passage && !r.outside, `gates shut for ${r.shut.toFixed(0)} s: nobody in them (${r.passage}), nobody shut out (${r.outside})`); say(!r.slips, `a foot that stands moves less than 2 cm: ${r.steps} times, ${r.slips} further, ${(r.slip * 100).toFixed(1)} cm at most`); say(!r.turns, `nobody turns faster than a person can: ${(r.turn * 57.3).toFixed(0)} degrees in a second at most`); say(!r.idle, `nobody walks without a purpose: ${r.why.join(', ')}`); say(r.still < WAIT, `nobody is stuck on the way: ${r.still.toFixed(1)} s at most`); say(r.bumps < r.pairs * 0.01, `hardly anybody stands in another: ${(r.bumps / r.pairs * 100).toFixed(2)} %`); if (r.rows) say(r.ranks > r.rows * 0.9, `soldiers drill in ranks: ${(r.ranks / r.rows * 100).toFixed(0)} % look the same way`); say(r.herd.length >= 6, `animals: ${r.herd.join(', ')}`); for (const k in r.seen) for (const c of r.seen[k]) (seen[k] ??= new Set()).add(c); }
  console.log('\ntheir own movements'); for (const [k, l] of Object.entries(OWN)) { const s = l.filter(c => seen[k]?.has(c)); say(s.length >= 4, `${k}: ${s.join(', ')}`); }
  const now = await child('cost', 'now'), was = await child('cost', 'before'), one = c => `${c.time.toFixed(3)} ms, ${c.objects.toFixed(0)} new objects, ${(c.bytes / 1024).toFixed(1)} kB, ${c.strokes} strokes`; console.log('\none picture of all people and animals'); if (!was) say(false, 'the code from before is not in this copy of the repository (git fetch --unshallow)'); else { console.log(`      before: ${one(was)}\n      now:    ${one(now)}`); say(now.time < was.time, 'less time'); say(now.objects < was.objects, 'fewer new objects'); say(now.strokes < was.strokes, 'fewer strokes'); }
  console.log(bad ? `\n${bad} things are not as they should be` : '\nall is as it should be'); process.exitCode = bad ? 1 : 0;
}

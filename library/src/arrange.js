// He takes hold of a book, or of something he has won, and puts it where he likes. The others make room while he is still looking for a place.
import * as THREE from 'three';
import { BOARD } from './book3d.js';
import { CW, CH } from './covers.js';
import { picture } from './stuff.js';
import { ease } from './stage.js';
import { Type } from './type.js';
import { record } from './reads.js';
import { plan, written, newer, poseOf, sizeOf, heightOf } from './places.js';

export const FRONT = -0.15, STAND = -0.62, LEAN = -0.13;       // where the backs of the books stand, seen from the edge of the shelf; where an easel stands; how far a book leans on it
const NEAR = 1.0;                                               // how far in front of the shelves he carries things
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), hash = s => { let h = 2166136261; for (const c of String(s)) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return h >>> 0; };
const turn = (x, y, z) => new THREE.Quaternion().setFromEuler(new THREE.Euler(x, y, z));
/** A book that lies: its front looks up, its back looks at him, and its name can be read. */
const lying = m => new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(new THREE.Vector3(0, 0, -m), new THREE.Vector3(-m, 0, 0), new THREE.Vector3(0, 1, 0)));
const off = new THREE.Vector3();

// what cannot stand by itself hangs in a frame
const FLAT = new Set(['flame', 'lightning', 'sun', 'moon', 'peak', 'target', 'bacteria', 'eye', 'heart', 'brain', 'lungs', 'ribs', 'xray', 'dna', 'blood', 'calendar', 'exam', 'plane', 'phoenix', 'volcano', 'palace']);

/** Something he has won, painted on a square of `n` points: as it is, or in a small golden frame. */
export function portrait(img, framed, n = 512) {
  const c = document.createElement('canvas'); c.width = c.height = n; const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.scale(n / 512, n / 512);
  if (framed) {
    const k = g.createLinearGradient(40, 0, 470, 512); for (const [t, q] of [[0, '#f3d795'], [0.3, '#a8742c'], [0.55, '#e7c273'], [0.8, '#8a5a1e'], [1, '#d9ae5c']]) k.addColorStop(t, q); g.fillStyle = k; g.beginPath(); g.roundRect(56, 26, 400, 480, 10); g.fill(); g.strokeStyle = 'rgba(40,18,4,.55)'; g.lineWidth = 3; g.strokeRect(76, 46, 360, 440); g.strokeStyle = 'rgba(255,240,200,.5)'; g.strokeRect(66, 36, 380, 460); const v = g.createRadialGradient(256, 240, 30, 256, 266, 300); v.addColorStop(0, '#4a3a2c'); v.addColorStop(1, '#191009'); g.fillStyle = v; g.fillRect(88, 58, 336, 416); const q = 300 / Math.max(img.width, img.height); g.drawImage(img, 256 - img.width * q / 2, 266 - img.height * q / 2, img.width * q, img.height * q);
  } else { const k = 500 / Math.max(img.width, img.height); g.drawImage(img, 256 - img.width * k / 2, 506 - img.height * k, img.width * k, img.height * k); }
  return c;
}

/** The part of the library that knows where everything stands. */
export const Arranging = {
  // MARK: what there is

  /** What he has won, each once: the picture is painted when it is needed. */
  won() {
    const old = new Map((this.things || []).map(t => [t.id, t])), seen = new Set(), ids = new Set(), l = (this.data.things || this.data.awards || []).filter(a => a.icon).sort((a, b) => b.at - a.at);
    this.things = []; for (const a of l) { const id = 'thing:' + (a.key || a.icon); if (ids.has(id)) continue; ids.add(id); if (old.has(id)) { const t = old.get(id); t.a = a; t.spare = seen.has(a.icon); this.things.push(t); seen.add(a.icon); continue; } const h = hash(id), framed = FLAT.has(a.icon), size = framed ? 1.22 : [1.34, 1.18, 1.28, 1.12, 1.24, 1.16][h % 6]; this.things.push({ id, a, framed, size, spare: seen.has(a.icon), w: framed ? size * 0.80 : size * 0.94, h: size, z: framed ? -0.95 - (h >> 4) % 20 / 100 : -0.62 - (h >> 4) % 40 / 100, tilt: ((h >> 9) % 80) / 1000, o: null, sh: null }); seen.add(a.icon); }
  },
  /** Gives it a body, so that it can stand on a shelf. */
  async embody(t) {
    if (t.o || t.missing) return t; const img = await this.P.art(t.a.icon); if (t.o) return t; if (!img) { t.missing = true; return t; } const most = Math.max(img.width, img.height); if (!t.framed) { t.w = t.size * Math.max(0.42, img.width / most * 0.977) * 0.96; t.h = t.size * img.height / most * 0.977; }
    const m = new THREE.MeshStandardMaterial({ map: picture(portrait(img, t.framed)), transparent: true, alphaTest: 0.35, roughness: t.framed ? 0.6 : 0.85, envMapIntensity: 0.55, side: THREE.DoubleSide }), o = t.o = new THREE.Mesh(new THREE.PlaneGeometry(t.size, t.size), m); o.castShadow = true;
    const sh = t.sh = new THREE.Mesh(new THREE.PlaneGeometry(t.size, t.size * 0.40), new THREE.MeshBasicMaterial({ color: '#000', alphaMap: this.soft, transparent: true, opacity: 0.66, depthWrite: false })); sh.rotation.x = -Math.PI / 2; return t;
  },
  bring(t, on) { if (!t.o || !!t.shown === on) return; t.shown = on; for (const x of [t.o, t.sh]) on ? this.stage.back.add(x) : this.stage.back.remove(x); if (!on) t.cur = null; },
  /** Everything that can stand somewhere, as the arithmetic wants it. */
  kin() {
    const l = [], sizes = b => ({ w: { spine: b.wide, face: CW * b.f * b.k + 0.20, flat: CH * b.k + 0.05 }, h: { spine: CH * b.k, face: CH * b.k + 0.05, flat: (b.T + BOARD * 2) * b.k } });
    this.books.forEach((b, i) => { b.id = 'month:' + b.v.key; l.push({ id: b.id, sort: 'month', year: i < 13 ? 0 : 1 + Math.floor((i - 13) / 12), pose: 'spine', o: b, ...sizes(b) }); }); for (const b of this.reads) b.id = 'book:' + b.v.key;
    for (const b of this.reads.filter(b => !b.read.done)) l.push({ id: b.id, sort: 'now', pose: 'face', o: b, ...sizes(b) }); for (const b of this.reads.filter(b => b.read.done).sort((a, b) => a.read.done - b.read.done)) l.push({ id: b.id, sort: 'done', pose: 'spine', o: b, ...sizes(b) });
    for (const t of this.things) if (!t.missing) l.push({ id: t.id, sort: 'thing', spare: t.spare, w: t.w, h: t.h, o: t }); return l;
  },
  rowsOf() { return this.hall.cases.map(c => c.rows.map(r => ({ left: r.left + 0.10, right: r.right - 0.10 }))); },
  every() { return [...this.books, ...this.reads, ...this.things.filter(t => t.o)]; },
  named(id) { return this.every().find(o => o.id === id) || this.things.find(t => t.id === id) || null; },

  // MARK: where it stands

  /** Works out where everything stands and sends it there: at once, or gliding. `with`: another wish than the one that is written down. */
  async layout({ now = false, wish = null, hold = null, gone = null } = {}) {
    let items = this.kin(), places = wish ? { ...this.places, ...wish } : this.places, r = plan(items, places, this.rowsOf(), { hold, gone, dir: this.m });
    // what has no body yet gets one now; then its breadth is known, and it is reckoned once more
    const bare = items.filter(i => i.sort === 'thing' && r.at.has(i.id) && !i.o.o); if (bare.length) { await Promise.all(bare.map(i => this.embody(i.o))); items = this.kin(); r = plan(items, places, this.rowsOf(), { hold, gone, dir: this.m }); }
    this.apply(items, r, now); return r;
  },
  /** What is seen at this moment, as if he had put all of it there: from the first time he moves something on nothing finds its place by itself any more. */
  asItIs() { return { ...this.places, ...written(this.kin(), this.places, this.map, 0) }; },
  /** The same without waiting, while he carries something: everything has a body by then. */
  reckon(wish, hold) { const items = this.kin(), base = this.base || this.asItIs(), r = plan(items, wish ? { ...base, ...wish } : base, this.rowsOf(), { hold, dir: this.m }); return { items, r }; },
  apply(items, r, now = false) {
    this.map = r.at; const s = this.stage;
    for (const i of items) { const o = i.o, q = r.at.get(i.id); if (i.sort === 'thing' && !(this.hand && this.hand.o === o)) this.bring(o, !!q); if (q) this.send(o, q, now || !o.cur); }
    // an empty stand waits for the first book
    const free = !this.reads.some(b => !b.read.done) && ![...r.at.values()].some(q => q.c === 1 && q.r === 1); if (free && !this.empty) { const c = this.hall.cases[1], e = this.empty = { f: 0.92, k: 1, T: 0.2, empty: true, slot: { x: c.x, y: c.rows[1].floor, z: STAND } }; e.prop = this.easel(e); e.prop.position.set(e.slot.x, e.slot.y, e.slot.z); s.back.add(e.prop); } else if (!free && this.empty) { this.unstand(this.empty); this.empty = null; }
    s.shade = s.stale = true; s.wake(1);
  },
  /** Tells a book or a thing where it belongs. */
  send(o, q, now) {
    const c = this.hall.cases[q.c], row = c.rows[q.r], x = c.x + q.x, floor = row.floor + q.lift, t = { floor };
    if (o.a) { const s = sizeOf(this.places[o.id]), h = o.size * s; Object.assign(t, { x, y: floor + h / 2 - 0.012 * h, z: q.lift ? -0.74 : o.z, q: turn(o.framed ? -0.10 : 0, -Math.sign(q.x || 1) * o.tilt, 0), s }); o.slot = { kind: 'thing', c: q.c, x, y: floor, z: t.z, wide: q.w }; }
    else {
      const h = CH * o.k / 2, w = CW * o.f * o.k / 2, m = o.body.m, z = FRONT - (o.read ? o.hash % 3 * 0.02 : 0);
      if (q.p === 'face') Object.assign(t, { x, y: floor + 0.045 + Math.cos(LEAN) * h, z: STAND + 0.20 + Math.sin(LEAN) * h, q: turn(LEAN, 0, 0) }); else if (q.p === 'flat') Object.assign(t, { x, y: floor + q.h / 2, z: z - w, q: lying(m) }); else Object.assign(t, { x, y: floor + h, z: z - w, q: turn(0, Math.PI / 2 * m, 0) });
      t.s = o.k; o.slot = { kind: q.p, c: q.c, x, y: floor, z: q.p === 'face' ? STAND : z, wide: o.wide, lean: LEAN, high: q.h }; if (q.p !== 'spine') o.dress(); else if (o !== this.b && !(this.hand && this.hand.o === o)) o.undress(); if (q.p !== 'face') this.unstand(o); else { if (!o.prop) { o.prop = this.easel(o); this.stage.back.add(o.prop); } if (o === this.b) o.prop.position.set(x, floor, STAND); }
    }
    t.lift = q.lift; o.tgt = t; if (o === this.b) return; if (now || !o.cur) this.stand(o); else o.cur.still = false;
  },
  /** At its place, at once. */
  stand(o) { const t = o.tgt; if (!t) return; o.cur = { x: t.x, y: t.y, z: t.z, s: t.s, q: t.q.clone(), v: { x: 0, y: 0, z: 0, s: 0 }, still: true }; this.put(o); },
  /** A book, by its middle. */
  hang(b, x, y, z, q, s) { const g = b.body.group; g.scale.setScalar(s); g.quaternion.copy(q); off.set(CW * b.f / 2 * b.body.m, 0, 0).multiplyScalar(s).applyQuaternion(q); g.position.set(x - off.x, y - off.y, z - off.z); },
  /** Moves its body to where it is at this moment. */
  put(o) {
    const c = o.cur, t = o.tgt; if (o.a) { o.o.position.set(c.x, c.y, c.z); o.o.quaternion.copy(c.q); o.o.scale.setScalar(c.s); const up = Math.max(0, c.y - t.y); o.sh.position.set(c.x, t.floor + 0.005, Math.min(c.z, -0.1) + 0.02); o.sh.scale.setScalar(c.s * (1 + up * 0.3)); o.sh.material.opacity = 0.66 * Math.max(0, 1 - up * 2.2) * (c.z > 0 ? 0 : 1); return; }
    this.hang(o, c.x, c.y, c.z, c.q, c.s); if (o.spineM) { const k = clamp((c.z + CW / 2 + 0.2) / 1.4); o.spineM.color.setRGB(0.70 + 0.30 * k, 0.68 + 0.32 * k, 0.66 + 0.34 * k); } if (o.prop) { o.prop.position.set(t.x, t.floor, STAND); o.prop.visible = Math.abs(c.x - t.x) < 0.5 && c.z < 0.2; }
  },
  /** Everything on its way comes a little closer to its place, and gives a little when it arrives. */
  glide(dt) {
    let busy = false; const h = Math.min(dt, 1 / 30), n = dt > 1 / 45 ? 2 : 1;
    for (const o of this.every()) {
      const c = o.cur, t = o.tgt; if (!c || !t || c.still || o === this.b || (this.hand && (this.hand.o === o || this.hand.on.has(o)))) continue; let far = 0;
      for (let i = 0; i < n; i++) for (const k of ['x', 'y', 'z', 's']) { c.v[k] += ((t[k] - c[k]) * 190 - c.v[k] * 21) * h / n; c[k] += c.v[k] * h / n; }
      for (const k of ['x', 'y', 'z', 's']) far = Math.max(far, Math.abs(t[k] - c[k]), Math.abs(c.v[k]) * 0.12); c.q.slerp(t.q, 1 - Math.exp(-h * 12)); if (far < 0.0016 && c.q.angleTo(t.q) < 0.004) { Object.assign(c, { x: t.x, y: t.y, z: t.z, s: t.s, still: true }); c.q.copy(t.q); if (o.lands) { const f = o.lands; o.lands = null; f(); } } this.put(o); busy = true;
    }
    if (busy) this.stage.stale = this.stage.shade = true; return busy;
  },

  /** Does something stand on this book? */
  bears(b) { return !!this.map && [...this.map.values()].some(a => a.on === b.id); },

  // MARK: a small stand of brass

  /** Two feet, two arms, a shadow, and a plate that says how far he is. Everything is measured from where the book stands. */
  easel(b) {
    const G = new THREE.Group(), M = this.hall.brass, add = (geo, x, y, z, rx = 0) => { const o = new THREE.Mesh(geo, M); o.position.set(x, y, z); o.rotation.x = rx; o.castShadow = true; G.add(o); return o; }, w = CW * b.f * b.k, T = b.T; for (const x of [-w * 0.30, w * 0.30]) { add(new THREE.CapsuleGeometry(0.022, 0.30, 4, 10), x, 0.024, 0.20, Math.PI / 2); add(new THREE.CapsuleGeometry(0.022, 0.10, 4, 10), x, 0.07, 0.36); add(new THREE.CapsuleGeometry(0.018, 1.0, 4, 10), x, 0.55, -T - 0.12, -0.13); if (b.empty) add(new THREE.SphereGeometry(0.042, 18, 14), x, 1.08, -T - 0.19); }
    if (b.empty) { const c = new THREE.CatmullRomCurve3([[-0.30, 0.80], [-0.17, 0.95], [0, 1.12], [0.17, 0.95], [0.30, 0.80]].map(([x, y]) => new THREE.Vector3(x * w, y, -T - 0.12 - y * 0.075))); add(new THREE.TubeGeometry(c, 40, 0.017, 10), 0, 0, 0); add(new THREE.CapsuleGeometry(0.014, w * 0.58, 4, 10), 0, 0.42, -T - 0.14).rotation.set(0, 0, Math.PI / 2); const s = new THREE.Shape(); for (let k = 0; k < 16; k++) { const a = k * Math.PI / 8 + Math.PI / 2, d = k % 2 ? 0.045 : 0.105; s[k ? 'lineTo' : 'moveTo'](Math.cos(a) * d, Math.sin(a) * d); } add(new THREE.ExtrudeGeometry(s, { depth: 0.01, bevelEnabled: true, bevelThickness: 0.012, bevelSize: 0.01, bevelSegments: 2 }), 0, 0.80, -T - 0.17); }
    const sh = new THREE.Mesh(new THREE.PlaneGeometry(w * 1.35, 1.0), new THREE.MeshBasicMaterial({ color: '#000', alphaMap: this.soft, transparent: true, opacity: 0.7, depthWrite: false })); sh.rotation.x = -Math.PI / 2; sh.position.set(0, 0.006, 0.05); G.add(sh); G.add(this.plaque(b)); return G;
  },
  /** What the plate says. */
  says(b) {
    const w = this.words; if (b.empty) return [w.t('Your first book goes here', 'هنا مكان أول كتاب لك'), 0]; const q = b.read, date = x => w.dayMonth(new Date(x)); if (!q) return b.v.sealed ? [w.t(`Opens on ${date(b.v.start)}`, `يُفتح ${date(b.v.start)}`), 0] : [b.v.r.sec ? w.t(`${w.dur(b.v.r.sec)} of study`, `${w.dur(b.v.r.sec)} من الدراسة`) : w.t('Not begun yet', 'لم يبدأ بعد'), 0];
    const R = record(q, this.data.now); if (q.done) return [w.t(`Finished on ${date(q.done)}`, `انتهى ${date(q.done)}`), 1]; return [R.at && q.pages ? w.t(`Page ${w.num(R.at)} of ${w.num(q.pages)}`, `صفحة ${w.num(R.at)} من ${w.num(q.pages)}`) : R.sec ? w.dur(R.sec) : w.t('Not begun yet', 'لم يبدأ بعد'), R.at && q.pages ? Math.min(1, R.at / q.pages) : 0];
  },
  plaque(b) {
    const w = this.words, [says, part] = this.says(b), c = document.createElement('canvas'); c.width = 640; c.height = 128; const g = c.getContext('2d');
    const k = g.createLinearGradient(0, 0, 640, 128); for (const [t, z] of [[0, '#c79a4a'], [0.25, '#97692a'], [0.5, '#d6b066'], [0.75, '#8a5c22'], [1, '#b98d44']]) k.addColorStop(t, z); g.fillStyle = k; g.fillRect(0, 0, 640, 128); g.strokeStyle = 'rgba(50,24,4,.7)'; g.lineWidth = 3; g.strokeRect(9, 9, 622, 110); for (const x of [26, 614]) { g.fillStyle = '#6b4415'; g.beginPath(); g.arc(x, 64, 7, 0, 7); g.fill(); g.fillStyle = 'rgba(255,240,200,.7)'; g.fillRect(x - 5, 63, 10, 1.6); }
    const T = new Type(g, { rtl: w.ar, ink: '#1c0c02' }); T.left = 0; T.width = 640; g.shadowColor = 'rgba(255,236,190,.55)'; g.shadowOffsetY = 1.6; T.line(says, 320, 84, { f: 'figure', s: 58, a: 'center', max: 550 }); g.shadowColor = 'transparent';
    if (part) { g.fillStyle = 'rgba(50,24,4,.35)'; g.fillRect(40, 104, 560, 5); g.fillStyle = '#7a1f16'; g.fillRect(w.ar ? 40 + 560 * (1 - part) : 40, 104, 560 * part, 5); }
    const m = new THREE.MeshStandardMaterial({ map: picture(c), color: '#a8957a', roughness: 0.6, metalness: 0.1, envMapIntensity: 0.5 }), o = new THREE.Mesh(new THREE.BoxGeometry(1.26, 0.252, 0.02), [m, m, m, m, m, m]); o.position.set(0, 0.150, 0.60); o.rotation.x = -0.30; o.castShadow = true; return o;
  },
  /** Takes the stand of a book away. */
  unstand(b) { const g = b.prop; if (!g) return; b.prop = null; this.stage.back.remove(g); g.traverse(x => { if (x.isMesh) { x.geometry.dispose(); for (const m of new Set([].concat(x.material))) if (m !== this.hall.brass) { if (m.map) m.map.dispose(); m.dispose(); } } }); },

  // MARK: arranging

  /** From now on everything can be taken hold of; or he is done. */
  begin(on) {
    if (!!this.arranging === on || (on && this.state !== 'shelf')) return; this.arranging = on; if (!on) { this.choose(null); if (this.hand) this.letGo(true); } this.goal = { x: 0, y: 0 }; this.quiet = 0; this.tell({ t: 'arranging', on });
    const s = this.stage, a = this.room || 0, b = on ? 1 : 0; if (this.calm) { this.room = b; this.frame(); } else s.tween(0.55, q => { this.room = a + (b - a) * q; this.frame(); }, ease.inOut).then(() => { if (this.chosen) this.choose(this.chosen); });
  },
  /** A place on the screen, on a plane in front of or behind the edge of the shelves. */
  onPlane(p, z) { const s = this.stage, r = this.ray || (this.ray = new THREE.Raycaster()); s.camera.updateMatrixWorld(); r.setFromCamera(new THREE.Vector2(p.x / s.w * 2 - 1, 1 - p.y / s.h * 2), s.camera); const o = r.ray.origin, d = r.ray.direction, k = (z - o.z) / d.z; return { x: o.x + d.x * k, y: o.y + d.y * k }; },
  /** And back: where a point of the room is seen, in points of the screen. */
  seen(x, y, z) { const s = this.stage; s.camera.updateMatrixWorld(); const p = new THREE.Vector3(x, y, z).project(s.camera); return { x: (p.x + 1) / 2 * s.w, y: (1 - p.y) / 2 * s.h }; },

  /** He has it in his hand. */
  grab(o, p) {
    if (this.hand || !o || !o.cur) return false; this.choose(null); this.base = this.asItIs(); const q = this.onPlane(p, o.cur.z + (o.a ? 0 : 0.4)), g = this.places[o.id], on = new Set(), kids = id => { for (const k of this.every()) { const a = this.map.get(k.id); if (a && a.on === id && !on.has(k)) { on.add(k); k.rel = { x: k.cur.x - o.cur.x, y: k.cur.y - o.cur.y, z: k.cur.z - o.cur.z }; kids(k.id); } } }; if (o.id) kids(o.id);
    this.hand = { o, on, p: { ...p }, dx: clamp(o.cur.x - q.x, -1.4, 1.4), dy: clamp(o.cur.y - q.y, -1.2, 1.2), pose: o.a ? null : poseOf({ sort: 'book', pose: this.map.get(o.id)?.p || 'spine' }, g && !g.off ? g : { p: this.map.get(o.id)?.p }), from: this.map.get(o.id), spot: null, edge: 0, t: 0, lean: 0 };
    if (o.dress && !o.v.sealed && this.hand.pose !== 'spine') o.dress(); if (o.prop) o.prop.visible = false; this.tell({ t: 'sound', n: 'lift' }); this.tell({ t: 'carry', on: true, id: o.id }); this.mark(true); this.quiet = 0; this.stage.wake(1); this.seek(); return true;
  },
  /** Which place he means: a shelf, or the top of a lying book. */
  meant() {
    const h = this.hand, o = h.o, p = h.p, C = this.hall.cases[this.side], rows = C.rows, q = this.onPlane(p, -0.25), x = q.x + h.dx * 0.9 - C.x; if (this.onDrawer && this.onDrawer(p)) return { off: true };
    let r = rows.findIndex(r => q.y >= r.floor - 0.22); if (r < 0) r = rows.length - 1; const R = rows[r], item = { sort: o.a ? 'thing' : 'book', w: o.w, h: o.a ? o.h : { flat: (o.T + BOARD * 2) * o.k } }, high = heightOf(item, { ...(this.places[o.id] || {}), p: 'flat' });
    let best = null; for (const [id, a] of this.rest) { if (a.c !== this.side || a.r !== r || a.p !== 'flat' || id === o.id || [...h.on].some(k => k.id === id)) continue; const top = a.lift + a.h; if (Math.abs(x - a.x) < a.w / 2 + 0.05 && q.y > R.floor + top - 0.16 && top + high < R.top - R.floor - 0.04 && (!best || top > best.top)) best = { id, a, top }; }
    const spot = { c: this.side, r, x, ...(o.a ? {} : { p: best ? 'flat' : h.pose }) }; if (best) { spot.on = best.id; spot.dx = clamp(x - best.a.x, -best.a.w / 2 + 0.2, best.a.w / 2 - 0.2); } const s = sizeOf(this.places[o.id]); if (o.a && s !== 1) spot.s = s; return spot;
  },
  /** Looks for the place under his finger, and lets the others make room. */
  seek() {
    const h = this.hand, o = h.o; if (!this.rest) this.rest = this.map; const spot = this.meant(), was = h.spot; if (was && spot.off === was.off && spot.c === was.c && spot.r === was.r && spot.on === was.on && Math.abs((spot.x || 0) - (was.x || 0)) < 0.012) return; h.spot = spot;
    const { items, r } = this.reckon({ [o.id]: spot.off ? { off: true } : { ...spot, at: 1 } }, o.id); h.full = r.full.length > 0; if (h.full) { h.spot = { ...spot, full: true }; const back = this.reckon(null, null); this.apply(back.items, back.r); } else { this.apply(items, r); const a = r.at.get(o.id); if (a && h.last && (h.last.r !== a.r || h.last.on !== a.on || h.last.c !== a.c)) this.tell({ t: 'sound', n: 'tick' }); h.last = a; }
    this.tell({ t: 'over', drawer: !!spot.off });
  },
  /** His finger moves. */
  carry(p) { const h = this.hand; if (!h) return; h.p = { ...p }; this.quiet = 0; this.seek(); this.stage.wake(0.5); },
  /** What he holds follows his finger, and swings a little. */
  sway(dt) {
    const h = this.hand; if (!h) return false; const o = h.o, c = o.cur, q = this.onPlane(h.p, NEAR), k = 1 - Math.exp(-dt * 20), x0 = c.x, s = this.stage; h.t += dt; const flat = !o.a && h.spot && h.spot.on, pose = flat ? 'flat' : h.pose, base = o.a ? turn(0, 0, 0) : pose === 'flat' ? lying(o.body.m) : pose === 'face' ? turn(-0.04, 0, 0) : turn(0, Math.PI / 2 * o.body.m - 0.34 * o.body.m, 0);
    c.x += (q.x + h.dx - c.x) * k; c.y += (q.y + h.dy + 0.10 - c.y) * k; c.z += (NEAR - (o.a ? 0 : 0.35) - c.z) * (1 - Math.exp(-dt * 11)); const size = o.a ? sizeOf(this.places[o.id]) : o.k, big = size * (1.07 - 0.35 * (h.spot && h.spot.off ? 1 : 0)); c.s += (big - c.s) * (1 - Math.exp(-dt * 14)); h.lean += (clamp((c.x - x0) / Math.max(dt, 0.004) * -0.028, -0.30, 0.30) - h.lean) * (1 - Math.exp(-dt * 9)); c.q.slerp(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), h.lean).multiply(base), 1 - Math.exp(-dt * 12)); c.v = { x: 0, y: 0, z: 0, s: 0 }; c.still = false; this.put(o);
    for (const kid of h.on) { const u = kid.cur; u.x = c.x + kid.rel.x; u.y = c.y + kid.rel.y; u.z = c.z + kid.rel.z; u.still = false; this.put(kid); }
    // where it will stand: a light on the board
    const a = h.full || !h.spot || h.spot.off ? null : this.map.get(o.id), L = this.light; if (a) { const C = this.hall.cases[a.c], y = C.rows[a.r].floor + a.lift, w = a.w; if (!L.visible) { L.position.set(C.x + a.x, y, 0); L.visible = true; L.userData.w = w; } L.position.x += (C.x + a.x - L.position.x) * k; L.position.y = y; L.userData.w += (w - L.userData.w) * k; L.children[0].scale.set(L.userData.w * 1.25, 1, 1); L.children[1].scale.set(L.userData.w, 1, 1); L.position.z = a.lift ? -0.1 : 0; const f = 0.75 + 0.25 * Math.sin(h.t * 5); L.children[0].material.opacity = 0.42 * f; L.children[1].material.opacity = 0.95 * f; } else L.visible = false;
    // at the edge of the screen the other bookcase comes over
    const e = h.p.x / s.w, to = e > 0.945 ? this.side + 1 : e < 0.055 ? this.side - 1 : -1; if (to >= 0 && to < this.hall.cases.length && this.state === 'shelf' && h.t > 0.5) { h.edge += dt; if (h.edge > 0.42) { h.edge = -0.5; this.go(to).then(() => { if (this.hand) { this.hand.spot = null; this.seek(); } }); } } else if (this.state === 'shelf') h.edge = 0;
    s.shade = s.stale = true; return true;
  },
  /** The light on the board under what he carries. */
  mark(on) {
    if (!this.light) { const g = this.light = new THREE.Group(), glow = new THREE.Mesh(new THREE.PlaneGeometry(1, 1.5), new THREE.MeshBasicMaterial({ map: this.soft, color: '#ffc46a', transparent: true, opacity: 0.5, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false })), line = new THREE.Mesh(new THREE.PlaneGeometry(1, 0.036), new THREE.MeshBasicMaterial({ color: '#ffdc94', transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false })); glow.rotation.x = -Math.PI / 2; glow.position.set(0, 0.012, -0.55); line.position.set(0, -0.012, 0.012); g.add(glow, line); this.stage.back.add(g); } this.light.visible = false; void on;
  },
  /** He lets go: it stands where the light is; if there is no place, it goes back. */
  letGo(back = false) {
    const h = this.hand; if (!h) return; const o = h.o, now = Date.now(), spot = back || !h.spot || h.spot.full ? null : h.spot, home = this.base; this.hand = null; this.rest = null; this.base = null; if (!spot) this.map = plan(this.kin(), home, this.rowsOf(), { dir: this.m }).at; this.light.visible = false; this.tell({ t: 'carry', on: false, id: o.id }); this.tell({ t: 'over', drawer: false }); this.quiet = 0;
    if (h.full && !back) this.tell({ t: 'nospace' }); if (o.cur) { o.cur.still = false; for (const k of h.on) k.cur.still = false; }
    if (!spot || (spot.off && !o.a)) { this.apply(this.kin(), { at: plan(this.kin(), home, this.rowsOf(), { dir: this.m }).at }); if (h.from) this.soundly(o); return; }
    if (spot.off) { this.stash(o, home); return; }
    this.keepAt({ [o.id]: { ...spot, at: now } }, o.id, now, home); this.soundly(o); this.choose(o);
  },
  /** It arrives with a small sound and a little dust. */
  soundly(o) { if (!o.tgt) return; o.lands = () => { this.tell({ t: 'sound', n: 'shelve' }); if (this.puff && !this.calm) { const s = this.stage, t = o.tgt; s.back.add(this.puff); this.puffM.uniforms.c.value.set(0.34, 0.22, 0.12); this.puff.position.set(t.x, t.floor + 0.02, -0.05); this.puffM.uniforms.t.value = 0; this.puff.visible = true; s.stale = true; } }; },
  /** Writes down where everything stands now that this has changed. From the first time on nothing moves by itself any more. */
  keepAt(wish, hold, now = Date.now(), base = this.asItIs()) {
    const places = { ...base, ...wish }, items = this.kin(), r = plan(items, places, this.rowsOf(), { hold, dir: this.m }), out = {}; for (const i of items) { const p = wish[i.id]; if (p && (p.off || p.auto)) { out[i.id] = p; continue; } if (!r.at.has(i.id)) continue; const w = written([i], p ? {} : this.places, r.at, now)[i.id]; if (w) { const s = sizeOf(places[i.id]); if (s !== 1) w.s = s; out[i.id] = w; } }
    this.places = { ...this.places, ...out }; this.apply(items, r); this.tell({ t: 'places', places: out }); return out;
  },
  /** Into the drawer. */
  stash(o, base) { const s = this.stage, c = o.cur; this.choose(null); this.keepAt({ [o.id]: { off: true, at: Date.now() } }, null, Date.now(), base); this.tell({ t: 'sound', n: 'close' }); o.shown = true; s.back.add(o.o); o.sh.visible = false; const y = c.y, k = c.s; s.tween(this.calm ? 0.01 : 0.26, q => { o.o.position.y = y - q * 1.2; o.o.scale.setScalar(k * (1 - q * 0.8)); s.stale = s.shade = true; }, ease.in).then(() => { o.sh.visible = true; if (!this.map.get(o.id)) { o.shown = true; this.bring(o, false); } s.stale = s.shade = true; this.tell({ t: 'drawer' }); }); },
  /** What lies in the drawer, the newest first. */
  drawer() { return this.things.filter(t => !t.missing && !(this.map && this.map.has(t.id)) && !(this.hand && this.hand.o === t)); },
  /** Out of the drawer: into his hand, or by itself to a free place. */
  async fetch(id, p = null) {
    const t = this.things.find(t => t.id === id); if (!t || this.hand || this.state !== 'shelf') return false; await this.embody(t); if (t.missing || this.hand) return false; const c = this.hall.cases[this.side];
    if (p) { const q = this.onPlane(p, NEAR); this.bring(t, true); t.tgt = t.tgt || { x: q.x, y: q.y, z: NEAR, s: 1, q: turn(0, 0, 0), floor: -99, lift: 0 }; t.cur = { x: q.x, y: q.y - 0.2, z: NEAR, s: 0.5, q: turn(0, 0, 0), v: { x: 0, y: 0, z: 0, s: 0 }, still: false }; return this.grab(t, p); }
    // the first gap that is wide enough, from the middle outwards
    const taken = this.reckon(null, null).r.at, S = this.rowsOf()[this.side]; let best = null; for (const r of [1, 0, 2]) { const l = [...taken.values()].filter(a => a.c === this.side && a.r === r && !a.on).map(a => [a.x - a.w / 2, a.x + a.w / 2]).sort((a, b) => a[0] - b[0]); let x = S[r].left; for (const [a, b] of [...l, [S[r].right, 0]]) { if (a - x >= t.w) { const m = clamp(0, x + t.w / 2, a - t.w / 2); if (!best || Math.abs(m) + (r === best.r ? 0 : 3) < Math.abs(best.x)) best = best && best.r !== r ? best : { r, x: m }; } x = Math.max(x, b); } }
    if (!best) { this.tell({ t: 'nospace' }); return false; } this.bring(t, true); const F = c.rows[best.r].floor; t.cur = { x: c.x + best.x, y: F + 1.6, z: 0.8, s: 0.4, q: turn(0, 0, 0), v: { x: 0, y: 0, z: 0, s: 0 }, still: false }; this.keepAt({ [t.id]: { c: this.side, r: best.r, x: best.x, at: Date.now() } }, t.id); this.soundly(t); this.choose(t); this.tell({ t: 'drawer' }); return true;
  },

  // MARK: one of them is chosen

  /** The one whose tools are shown, and where they are to be shown. */
  choose(o) {
    this.chosen = o; if (!o) { this.tell({ t: 'chosen', id: null }); return; } const t = o.tgt, h = o.a ? o.h * t.s : o.slot.kind === 'flat' ? o.slot.high : CH * o.k, top = this.seen(t.x, t.floor + h, -0.2), foot = this.seen(t.x, t.floor, -0.1);
    this.tell({ t: 'chosen', id: o.id, kind: o.a ? 'thing' : 'book', pose: o.a ? null : o.slot.kind, title: o.a ? o.a.title : o.v.sealed ? this.words.monthName(o.v.start) : o.v.name, size: o.a ? t.s : 1, x: top.x, y: top.y, foot: foot.y, at: o.a ? o.a.at : null });
  },
  /** The chosen book stands, shows its face, or lies down. */
  turnTo(pose) {
    const o = this.chosen; if (!o || o.a || this.hand) return false; const a = this.map.get(o.id), wish = { c: a.c, r: a.r, x: a.x, p: pose, at: Date.now() }; if (a.on && pose === 'flat') return false; if (this.reckon({ [o.id]: wish }, o.id).r.full.length) { this.tell({ t: 'nospace' }); return false; }
    if (pose !== 'spine' && o.dress && !o.v.sealed) o.dress(); this.keepAt({ [o.id]: wish }, o.id); this.soundly(o); this.choose(o); return true;
  },
  /** With the keys: a little to the side, or to the next shelf. */
  nudge(dx, dr = 0) { const o = this.chosen; if (!o || this.hand) return; const a = this.map.get(o.id), S = this.rowsOf()[a.c], r = clamp(a.r + dr, 0, S.length - 1), wish = { c: a.c, r, x: clamp(a.x + dx, S[r].left + a.w / 2, S[r].right - a.w / 2), at: Date.now(), ...(o.a ? { s: sizeOf(this.places[o.id]) } : { p: o.slot.kind }) }; if (this.reckon({ [o.id]: wish }, o.id).r.full.length) { this.tell({ t: 'nospace' }); return; } this.keepAt({ [o.id]: wish }, o.id); this.tell({ t: 'sound', n: 'tick' }); this.choose(o); },
  /** Something he has won grows or shrinks a little. */
  resize(k) { const o = this.chosen; if (!o || !o.a || this.hand) return; const a = this.map.get(o.id), s = Math.round(clamp(sizeOf(this.places[o.id]) * k, 0.7, 1.45) * 100) / 100, wish = { c: a.c, r: a.r, x: a.x, ...(a.on ? { on: a.on, dx: a.x - this.map.get(a.on).x } : {}), s, at: Date.now() }, R = this.hall.cases[a.c].rows[a.r]; if (a.lift + o.h * s > R.top - R.floor - 0.03 || this.reckon({ [o.id]: wish }, o.id).r.full.length) { this.tell({ t: 'nospace' }); return; } this.keepAt({ [o.id]: wish }, o.id); this.tell({ t: 'sound', n: 'tick' }); this.choose(o); },
  /** Everything finds its place by itself again. */
  tidy() { const now = Date.now(), out = {}; for (const id of Object.keys(this.places)) if (!this.places[id].auto) out[id] = { auto: true, at: now }; this.choose(null); this.places = { ...this.places, ...out }; this.tell({ t: 'places', places: out }); this.tell({ t: 'sound', n: 'riffle' }); return this.layout().then(() => this.tell({ t: 'drawer' })); },
  /** Somebody else has moved something: himself, on the other device. */
  async moved(places) { const all = newer(this.places, places); if (JSON.stringify(all) === JSON.stringify(this.places)) return false; this.places = all; if (this.hand || this.state === 'busy') { this.late = true; return true; } await this.layout({ gone: this.b && this.b.id ? new Set([this.b.id]) : null }); if (this.chosen) this.choose(this.map.has(this.chosen.id) ? this.chosen : null); this.tell({ t: 'drawer' }); return true; },
};

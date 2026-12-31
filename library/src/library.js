// The library: the hall with its two bookcases, and what happens when a book is taken from one of them.
import * as THREE from 'three';
import { Stage, ease } from './stage.js';
import { hall, plainCase, Doors, DW, DH, LAYOUT } from './hall.js';
import { Book3D, PW, PH, BOARD, smooth, byHand, FALL } from './book3d.js';
import { CW, CH, front as drawFront, spine as drawSpine, back as drawBack, goldSeal } from './covers.js';
import { edges, picture, cloth, walnut } from './stuff.js';
import { shelfOf, bind } from './book.js';
import { wrapRead, bindRead } from './reads.js';
import { Arranging, FRONT, STAND, LEAN } from './arrange.js';
import { monthKey } from './tally.js';
import { words } from './words.js';
import { dice, hex, mix, breathe } from './paint.js';
import { W, H } from './type.js';

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), lerp = (a, b, k) => a + (b - a) * k;
const hex6 = c => '#' + c.map(x => Math.round(x).toString(16).padStart(2, '0')).join('');

/** The pages of one book as pictures, drawn when they are needed. */
class Pages {
  constructor(book, scale, sharp, kept = new Map()) { this.kept = kept; this.B = book; this.s = scale; this.sharp = sharp; this.made = new Map(); this.queue = Promise.resolve(); this.want = []; }
  /** The picture of a page if it is ready; otherwise it is put at the head of the line and `then` is called. */
  get(i, then) {
    if (i < 0 || i >= this.B.pages.length) return null;
    const m = this.made.get(i); if (m && m.tex) { m.at = performance.now(); return m.tex; }
    if (then) { const w = this.made.get(i) || { calls: [] }; w.calls = (w.calls || []).concat(then); this.made.set(i, w); this.ask(i); }
    return null;
  }
  ask(...l) { for (const i of l.reverse()) { if (i < 0 || i >= this.B.pages.length) continue; const m = this.made.get(i); if (m && m.tex) continue; this.want = [i, ...this.want.filter(x => x !== i)]; } if (!this.busy) this.work(); }
  async work() {
    this.busy = true;
    while (this.want.length && !this.gone) { const i = this.want.shift(); try { await this.make(i); } catch (e) { console.warn('page', i, e.message); this.put(i, null); } }
    this.busy = false;
  }
  /** Draws two pages that are one picture. What took long is kept, small, for the next time. */
  async both(e, rest) {
    const S = this.s, d = this.B.pages[e], c = document.createElement('canvas'); c.width = 2 * W * S; c.height = H * S; const g = c.getContext('2d'), kept = this.kept.get(e);
    if (kept) { const i = await createImageBitmap(kept); g.drawImage(i, 0, 0, c.width, c.height); i.close(); return c; }
    g.scale(S, S); await d.draw(g, 'l', rest); if (d.slow) await new Promise(ok => c.toBlob(b => { if (b) this.kept.set(e, b); ok(); }, 'image/jpeg', 0.93)); return c;
  }
  /** Mountains take their time to rise: while he looks at the cover they are drawn already, between two frames. They step aside for every page he turns to. */
  async ahead() {
    if (this.rising) return; this.rising = true; const nap = t => new Promise(r => setTimeout(r, t)); await nap(1200);
    const rest = async () => { await breathe(); while (this.busy && !this.hurry && !this.gone) await nap(40); if (this.gone) throw new Error('closed'); };
    for (let e = 0; e < this.B.pages.length && !this.gone; e += 2) {
      const d = this.B.pages[e]; if (!d || !d.slow || this.kept.has(e) || (this.made.get(e) || {}).tex) continue; while (this.busy && !this.gone) await nap(40); if (this.gone) break;
      this.rise = e; this.risen = this.both(e, rest).then(c => { c.width = 0; }, x => { if (!this.gone) console.warn('page', e, x.message); }); await this.risen; this.rise = null; this.hurry = false;
    }
    this.rising = false;
  }
  async make(i) {
    if ((this.made.get(i) || {}).tex) return;
    const p = this.B.pages, rtl = this.B.rtl ?? this.B.words.ar, e = i - i % 2, d = p[e] && p[e].double ? p[e] : null, S = this.s;
    if (d) {
      // it is rising already: it is given all the time there is, and not begun twice
      if (this.rise === e) { this.hurry = true; await this.risen; if (this.gone) return; }
      const c = await this.both(e);
      for (const k of [0, 1]) { const o = document.createElement('canvas'), right = k === (rtl ? 0 : 1); o.width = W * S; o.height = H * S; o.getContext('2d').drawImage(c, right ? -W * S : 0, 0); this.put(e + k, o); } c.width = 0;
    } else { const c = document.createElement('canvas'); c.width = W * S; c.height = H * S; const g = c.getContext('2d'); g.scale(S, S); await p[i].draw(g, (i % 2 === 0) !== rtl ? 'l' : 'r'); this.put(i, c); }
  }
  put(i, c) {
    const m = this.made.get(i) || {}, calls = m.calls || [];
    if (c && !this.gone) { const t = picture(c, { sharp: this.sharp }); t.onUpdate = () => { c.width = c.height = 0; t.onUpdate = null; t.source.data = { width: W * this.s, height: H * this.s }; }; const d = this.B.pages[i], e = this.B.pages[i - i % 2]; t.userData = { falls: !!d && !d.double && !e?.double && d.paper !== 'news', half: (i % 2 === 0) !== !!(this.B.rtl ?? this.B.words.ar) ? 0 : 1 }; m.tex = t; m.at = performance.now(); }
    m.calls = null; this.made.set(i, m); for (const f of calls) f(m.tex || null);
  }
  /** Lets go of pages that are far away. */
  tidy(near) { for (const [i, m] of this.made) if (m.tex && !near.includes(i)) { m.tex.dispose(); this.made.delete(i); } }
  close() { this.gone = true; this.want = []; for (const m of this.made.values()) if (m.tex) m.tex.dispose(); this.made.clear(); }
}

const STRAIGHT = new THREE.Quaternion();

export class Library {
  constructor(el, { data, names, load, pictures = {}, scenes = [], tiles = {}, tell = () => {}, quality = 1, calm = false, places = {} }) {
    Object.assign(this, { data, names, load, pictures, scenes, tell, calm, places }); this.words = words(data.lang); this.rtl = this.words.ar; this.m = this.rtl ? -1 : 1;
    this.stage = new Stage(el, { quality }); this.stage.live = true; this.state = 'busy'; this.books = []; this.reads = []; this.tiles = tiles; this.look = { x: 0, y: 0 }; this.goal = { x: 0, y: 0 }; this.pan = { x: 0, y: 0 }; this.zoom = 1; this.side = 0; this.clock = 0; this.quiet = 0;
    this.stage.onsize = () => this.frame();
  }

  async build() {
    const s = this.stage, tile = this.tiles, wood = tile.wood || walnut().map, one = tile.first || plainCase(wood), two = tile.second || one, own = !!tile.second;
    const map = i => { const t = picture(i); t.anisotropy = Math.min(8, s.renderer.capabilities.getMaxAnisotropy()); return t; }; this.hall = hall(s.back, { pics: [{ map: map(one), layout: tile.layout }, { map: map(two), layout: own ? tile.layout2 || tile.layout : tile.layout, wood: own && tile.wood2 ? picture(tile.wood2) : null }], wood: picture(wood) }); this.soft = this.hall.soft;
    const grain = picture(this.tiles.paper, { repeat: [1, 1] }), edge = picture(edges(), { repeat: [1, 1] }); this.grain = grain; this.weave = this.tiles.cloth || cloth(); this.edgeM = byHand(new THREE.MeshStandardMaterial({ map: edge, roughness: 0.92, envMapIntensity: 0.5 }));
    const vol = shelfOf(this.data, this.names), all = [...vol];
    // the months that are still to come: bound, but without a name
    const last = vol[vol.length - 1]; let y = last.y, m = last.m; const until = Math.max(13, Math.ceil((vol.length - 1) / 12) * 12 + 1);
    while (all.length < until) { m++; if (m > 12) { m = 1; y++; } const n = this.names.find(x => x.key === monthKey(y, m)) || this.names[m]; all.push({ y, m, key: monthKey(y, m), start: new Date(y, m - 1, 1), end: new Date(y, m, 1), volume: all.length + 1, cloth: n.cloth, spot: n.spot, seal: n.seal, sealed: true, thick: 0, now: this.data.now }); }
    // they wait in the half-dark
    for (const v of all) if (v.sealed) { const c = hex(v.cloth), g = (c[0] + c[1] + c[2]) / 3; v.cloth = hex6(mix(mix(c, [g, g, g], 0.28), [22, 14, 9], 0.50)); }
    this.volumes = all; this.P = { art: n => this.load(`art/${this.data.style || 'painted'}/${n}.webp`).catch(() => null) };
    for (const v of all) { v.T = v.sealed ? 0.215 : 0.20 + 0.26 * Math.sqrt(v.thick); v.wide = v.T + BOARD * 2 + 0.014; const b = await this.bindShelf(v, this.P); b.T = v.T; b.wide = v.wide; b.hash = v.m; this.books.push(b); s.back.add(b.body.group); }
    this.won(); await this.arrange(); this.dust(); this.frame(true); s.shade = true; s.stale = true;
    const el = s.renderer.domElement; for (const [n, f] of [['pointerdown', 'down'], ['pointermove', 'move'], ['pointerup', 'up'], ['pointercancel', 'up']]) el.addEventListener(n, e => this[f](e)); el.addEventListener('wheel', e => this.wheel(e), { passive: false });
    s.each.add((dt, t) => this.idle(dt, t));
  }

  metal(m) { return { metalnessMap: m, roughnessMap: m, metalness: 1, roughness: 1, envMapIntensity: 1.35 }; }
  async bindShelf(v, P) {
    const col = new THREE.Color(v.cloth), std = o => new THREE.MeshStandardMaterial({ roughness: 0.86, envMapIntensity: 0.8, ...o });
    const clothM = std({ color: col }), inside = std({ color: col, envMapIntensity: 0.4 }), seal = v.sealed ? null : await goldSeal(P, v.seal);
    const sp = drawSpine(v, v.T + BOARD * 2, this.weave, { sealed: v.sealed, seal }), orm = c => picture(c, { srgb: false }), spineM = std({ map: picture(sp.map), ...(sp.gold ? this.metal(orm(sp.gold)) : {}) });
    const coverM = std({ color: col }), backM = std({ color: col }), body = new Book3D({ thick: v.T, rtl: this.rtl, materials: { cloth: clothM, inside }, cover: coverM, spine: spineM, back: backM, grain: this.grain, edge: this.edgeM }), b = { v, body, spineM, spread: 0, coverM, img: null, f: 1, k: 1, turn: { x: 0, y: 0, rest: 0 } };
    // front and back are only painted when he reaches for the book: a year of covers would fill the memory
    b.dress = v.sealed ? async () => {} : () => b.dressing = b.dressing || (async () => {
      const pic = this.pictures[v.key]; b.img = pic ? await this.load(pic).catch(() => null) : null; v.picture = b.img ? pic : null; const f = drawFront(v, b.img), bk = drawBack(v, this.weave, seal);
      this.lay(coverM, f); this.lay(backM, bk); this.stage.stale = true; this.stage.wake(0.5);
    })();
    b.undress = () => { if (!b.dressing) return; b.dressing = null; for (const m of [coverM, backM]) this.lay(m, null, col); };
    if (!v.sealed) b.cover = () => drawFront(v, b.img).map.toDataURL('image/jpeg', 0.92); return b;
  }
  /** Lays a picture with its gold on a board, or takes it off again. */
  lay(m, q, col) { const old = new Set([m.map, m.metalnessMap].filter(Boolean)); if (q) { const orm = q.gold ? picture(q.gold, { srgb: false }) : null; m.map = picture(q.map, { sharp: 16 }); m.metalnessMap = m.roughnessMap = orm; m.metalness = orm ? 1 : 0; m.roughness = orm ? 1 : 0.78; m.envMapIntensity = orm ? 1.35 : 0.8; m.color.set('#fff'); } else { m.map = m.metalnessMap = m.roughnessMap = null; m.metalness = 0; m.roughness = 0.86; m.envMapIntensity = 0.8; m.color.set(col || '#fff'); } m.needsUpdate = true; for (const t of old) t.dispose(); }
  /** Another picture for the cover of a month. */
  async recover(key) { const b = this.books.find(b => b.v.key === key); if (!b || b.v.sealed) return; const old = b.dressing; await old; b.dressing = null; await b.dress(); if (b.bound) b.bound.picture = b.v.picture; if (!old) b.undress(); this.stage.stale = true; this.stage.wake(1); }

  // MARK: the second bookcase, with the books he reads

  /** Which books he reads: new ones are bound, changed ones bound anew, and everything goes to its place. */
  async arrange() {
    const list = this.data.books || [], s = this.stage, keep = new Map(this.reads.map(b => [b.v.key, b])), next = [], first = !this.map;
    for (const q of list) { let b = keep.get(q.id); const mark = this.markOf(q), old = b; if (b && b.mark !== mark) { if (b === this.b) b.stale = mark; else { s.back.remove(b.body.group); this.unstand(b); b.body.dispose(); b = null; } } if (!b) { b = await wrapRead(q, this); b.mark = mark; if (old) { b.cur = old.cur; b.tgt = old.tgt; if (b.cur) b.cur.still = false; } s.back.add(b.body.group); } else if (b.prop && b.read !== q) this.unstand(b); b.read = q; keep.delete(q.id); next.push(b); }
    for (const b of keep.values()) if (b !== this.b) { s.back.remove(b.body.group); this.unstand(b); b.body.dispose(); } this.reads = next; await this.layout({ now: first });
  }
  /** One of them is touched: it hops, and says what it was won for. */
  async greet(t) { const s = this.stage, o = t.o, y = t.tgt.y; if (t.busy || !t.cur.still) return; t.busy = true; this.tell({ t: 'thing', title: t.a.title, at: t.a.at }); this.tell({ t: 'sound', n: 'tap' }); await s.tween(0.62, q => { if (!t.cur.still) return; const j = Math.abs(Math.sin(q * Math.PI * 2)) * (1 - q); o.position.y = y + j * 0.24; o.rotation.z = Math.sin(q * Math.PI * 4) * (1 - q) * 0.07; s.stale = s.shade = true; }, ease.line); this.put(t); s.shade = s.stale = true; t.busy = false; }

  /** Dust in the light of the lamps. */
  dust() {
    const n = 150, p = new Float32Array(n * 3), k = new Float32Array(n), d = dice('dust'); for (let i = 0; i < n; i++) { p[i * 3] = (d() - 0.5) * 16; p[i * 3 + 1] = (d() - 0.5) * 9; p[i * 3 + 2] = 0.6 + d() * 8; k[i] = d() * 7; }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('k', new THREE.BufferAttribute(k, 1));
    this.dustM = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 }, map: { value: this.soft }, s: { value: 1 }, on: { value: 1 } }, vertexShader: `attribute float k; uniform float t,s; varying float a; void main(){ vec3 q=position; q.x+=sin(t*.11+k*3.)*.5; q.y+=mod(position.y+t*.045+k,9.)-4.5-position.y; q.z+=cos(t*.09+k*2.)*.4; vec4 m=modelViewMatrix*vec4(q,1.); a=(.35+.65*pow(.5+.5*sin(t*.6+k*9.),2.))*smoothstep(4.5,3.,abs(q.y)); gl_PointSize=s*(5.+6.*fract(k*5.))/-m.z; gl_Position=projectionMatrix*m; }`, fragmentShader: `uniform sampler2D map; uniform float on; varying float a; void main(){ gl_FragColor=vec4(vec3(1.,.78,.48)*.55,texture2D(map,gl_PointCoord).r*a*.42*on); }` });
    const o = this.motes = new THREE.Points(g, this.dustM); o.frustumCulled = false; this.hall.rig.add(o);
    // and the puff when a book is pulled from between the others
    const m = 70, q = new Float32Array(m * 3), v = new Float32Array(m * 3); for (let i = 0; i < m; i++) { q[i * 3] = (d() - 0.5) * 0.44; q[i * 3 + 1] = d() * 0.1; q[i * 3 + 2] = -d() * 1.2; v[i * 3] = (d() - 0.5) * 1.1; v[i * 3 + 1] = 0.25 + d() * 0.95; v[i * 3 + 2] = 0.2 + d() * 1.5; }
    const e = new THREE.BufferGeometry(); e.setAttribute('position', new THREE.BufferAttribute(q, 3)); e.setAttribute('v', new THREE.BufferAttribute(v, 3));
    this.puffM = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: { t: { value: 0 }, map: { value: this.soft }, s: { value: 1 }, c: { value: new THREE.Vector3(0.86, 0.70, 0.50) } }, vertexShader: `attribute vec3 v; uniform float t,s; varying float a; void main(){ float u=1.-exp(-t*2.6); vec3 q=position+v*u*.62; q.y-=t*t*.05; vec4 m=modelViewMatrix*vec4(q,1.); a=(1.-smoothstep(.25,1.7,t))*smoothstep(0.,.08,t); gl_PointSize=s*(46.+90.*u*fract(v.x*7.+v.y*3.))/-m.z; gl_Position=projectionMatrix*m; }`, fragmentShader: `uniform sampler2D map; uniform vec3 c; varying float a; void main(){ gl_FragColor=vec4(c,texture2D(map,gl_PointCoord).r*a*.20); }` });
    this.puff = new THREE.Points(e, this.puffM); this.puff.frustumCulled = false; this.puff.visible = false; this.stage.front.add(this.puff);
  }

  // MARK: where one stands

  frame(first) {
    const s = this.stage, wide = s.w / s.h, c = this.hall.cases[this.side], v = 2 * Math.tan(s.camera.fov * Math.PI / 360); this.home = s.far(wide < 1 ? 14.25 : 14.9, 11.05); const tall = v * this.home; this.homeY = wide < 1 ? 0.35 : clamp(tall / 2 - c.h / 2 - 0.42, 0, 0.62);
    if (this.room) { const under = this.under || 150, above = 74, need = (c.h + 0.5) * s.h / Math.max(200, s.h - under - above), t2 = Math.max(need, v * s.far(14.9, 1)), y2 = -c.h / 2 - 0.05 - under / s.h * t2 + t2 / 2; this.home = lerp(this.home, t2 / v, this.room); this.homeY = lerp(this.homeY, y2, this.room); }
    this.scale = s.h * s.renderer.getPixelRatio() / v; if (this.dustM) this.dustM.uniforms.s.value = this.puffM.uniforms.s.value = this.scale * 0.0022;
    if (first || !this.eye) this.eye = { x: c.x, y: this.homeY, z: this.home }; else if (!this.entering && this.state !== 'busy') Object.assign(this.eye, { x: c.x, y: this.homeY, z: this.home });
    this.closedZ = s.far(CW * 1.30, CH * 1.46); this.openZ = s.far(PW * 2 * (s.w > s.h ? 1.09 : 1.045), PH * 1.20); this.place(); if (this.b && this.state !== 'busy') this.pose(this.b);
    s.stale = true; s.wake();
  }
  place() { const c = this.stage.camera, e = this.eye, l = this.look; c.position.set(e.x + l.x * 0.85, e.y + l.y * 0.45, e.z); c.rotation.set(0, 0, 0); c.lookAt(e.x + l.x * 0.12, e.y + l.y * 0.10, 0); this.hall.rig.position.x = e.x; this.stage.stale = true; }

  /** The first look. `how`: 'gate' with the doors and all, 'ajar' when he was here today already, 'none' without any of it. */
  async enter(how = 'gate') {
    const s = this.stage, H = this.hall, dark = k => { H.cases.forEach(c => c.light(0)); H.key.intensity = 0; H.lamps.forEach(l => l.intensity = 0); H.fill.intensity = H.base.fill * 0.12; s.back.environmentIntensity = 0.08; this.dustM.uniforms.on.value = 0; }, full = q => { H.key.intensity = H.base.key * q; H.fill.intensity = H.base.fill * lerp(0.12, 1, q); s.back.environmentIntensity = lerp(0.08, 1, q); this.dustM.uniforms.on.value = q; s.stale = true; };
    const done = () => { this.entering = false; this.state = 'shelf'; s.rate = 1; this.frame(); this.tell({ t: 'state', state: 'shelf', side: this.side, at: this.where() }); s.wake(1); };
    if (how === 'none' || this.calm) { this.lamp = [1, 1]; done(); return; }
    this.entering = true; this.lamp = [0, 0]; dark();
    const z = this.home + 4.5, D = new Doors(H, z), start = z + s.far(DW * 2 + 3.0, DH + 1.3), ajar = how === 'ajar', c = H.cases[this.side]; D.scene.environment = s.env; D.scene.environmentIntensity = 0.35; D.scene.position.x = c.x; s.gate = D.scene; this.doors = D; D.lit(0); D.swing(0); Object.assign(this.eye, { x: c.x, y: 0.1, z: start }); this.place(); await s.ready?.();
    const flame = q => q < 0.30 ? q * 2.6 : q < 0.42 ? 0.40 : q < 0.5 ? 0.62 : 0.5 + (q - 0.5), lamp = (i, wait) => s.tween(0.62, q => { this.lamp[i] = flame(q); D.lit(this.lamp[0], this.lamp[1]); }, ease.line, wait), say = (n, wait) => s.tween(0.01, () => {}, ease.line, wait).then(() => this.tell({ t: 'sound', n })), l = [];
    // the key turns, the lamps are lit one after the other, and then the doors
    if (!ajar) { say('lock', 0.42); s.tween(0.55, q => { D.ring.rotation.x = -0.16 + Math.sin(q * Math.PI * 5) * 0.20 * (1 - q); }, ease.line, 0.46); say('lamp', 0.80); say('lamp', 1.16); l.push(lamp(0, 0.82), lamp(1, 1.18)); }
    else { this.lamp = [0.8, 0.8]; l.push(lamp(0, 0), lamp(1, 0.08)); }
    const t0 = ajar ? 0.10 : 1.62, open = ajar ? 1.15 : 2.35, walk = ajar ? 1.75 : 3.05; say('door', t0 - 0.05); s.tween(open, q => D.swing(q), t => t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2, t0); s.tween(walk * 0.75, full, ease.soft, t0 + walk * 0.22);
    await s.tween(walk, q => { this.eye.z = lerp(start, this.home, q); this.eye.y = lerp(0.1, this.homeY, q); this.place(); if (s.gate && this.eye.z < z + 0.6) { s.gate = null; s.stale = true; } }, t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2, t0 + (ajar ? 0.05 : 0.28));
    await Promise.all(l); s.gate = null; D.dispose(); this.doors = null; done(); this.shimmer();
  }
  /** A light runs along the shelf, and the gold answers. */
  shimmer() { const s = this.stage, l = this.hall.glint; return s.tween(1.25, q => { l.position.x = lerp(-6.6, 6.6, q); l.position.y = this.hall.cases[this.side].rows[1].floor + 1.5; l.intensity = 20 * Math.sin(Math.PI * q); s.stale = true; }, ease.soft); }
  /** Over to the other bookcase. */
  async go(side) {
    side = clamp(side, 0, this.hall.cases.length - 1); if (this.state !== 'shelf') return; const s = this.stage, x0 = this.eye.x + this.look.x * 0.85, x1 = this.hall.cases[side].x, first = !this.been; this.goal = { x: 0, y: 0 }; if (side === this.side) return; if (this.chosen) this.choose(null); this.side = side; this.state = 'busy'; this.look.x = 0; this.tell({ t: 'state', state: 'walking', side });
    if (side && first) { this.been = true; }
    await s.tween(this.calm ? 0.4 : 1.15, q => { this.eye.x = lerp(x0, x1, q); this.eye.z = this.home + Math.sin(Math.PI * q) * 1.6; this.place(); }, ease.inOut); this.state = 'shelf'; this.tell({ t: 'state', state: 'shelf', side, at: this.where() }); s.wake(1); if (first && side) this.shimmer();
  }
  /** Where the newest book stands, as parts of the screen. */
  where(b = this.hand ? this.hand.o : this.side ? this.reads.find(b => !b.read.done) || this.reads.at(-1) : this.books.filter(b => !b.v.sealed).at(-1)) { if (!b || !b.tgt) return [0, 0]; const p = this.seen(b.tgt.x, b.tgt.y, b.slot.kind === 'spine' || b.slot.kind === 'flat' ? FRONT : b.tgt.z + 0.1), s = this.stage; return [p.x / s.w, p.y / s.h]; }

  idle(dt) {
    this.dustM.uniforms.s.value = this.puffM.uniforms.s.value = this.scale * 0.0022 * this.stage.grain; this.clock += dt; this.quiet += dt; this.dustM.uniforms.t.value = this.clock; if (this.puff.visible) { this.puffM.uniforms.t.value += dt; if (this.puffM.uniforms.t.value > 1.8) this.puff.visible = false; }
    const s = this.stage, u = this.look, g = this.goal, H = this.hall, near = this.lamp || [1, 1]; const gliding = this.glide(dt); let busy = gliding, turned = false; if (this.hand) busy = this.sway(dt);
    if (s.focus < 1) {
      H.cases.forEach((c, i) => { const o = Math.min(1, Math.abs(this.eye.x - c.x) / (c.w + 1.75)); c.light(near[0], near[1]); c.tick(this.clock, 1 - 0.45 * o); }); const f = H.cases[this.side].f; H.lamps.forEach((l, i) => { l.intensity = H.base.lamp * near[i] * (1 + (f[i] - 1) * 3); }); s.stale = true;
      if (this.state === 'shelf') { const k = 1 - Math.exp(-dt * 6); if (Math.abs(g.x - u.x) + Math.abs(g.y - u.y) > 1e-4) { u.x += (g.x - u.x) * k; u.y += (g.y - u.y) * k; this.place(); busy = true; turned = Math.abs(g.x - u.x) + Math.abs(g.y - u.y) > 0.004; } s.steady = !this.hand && !this.puff.visible && !turned && !gliding; busy = busy || this.quiet < 25; } else s.steady = false;
    }
    if (this.b && (this.state === 'closed' || this.state === 'craft')) {
      const b = this.b, k = 1 - Math.exp(-dt * 6.5), t = b.turn; if (!this.held) { t.x += (0 - t.x) * k; t.y += ((t.rest || 0) - t.y) * k; } const w = this.calm ? 0 : Math.max(0, 1 - Math.max(0, this.quiet - 14) / 4); b.bob = Math.sin(this.clock * 1.25) * 0.022 * w; b.sway = Math.sin(this.clock * 0.8) * 0.055 * w; const lies = w === 0 && !this.held && Math.abs(t.x) + Math.abs(t.y - (t.rest || 0)) <= 1e-3, q = this.seat(), at = lies && [q.x, q.y, q.z, this.zoom, this.pan.x, this.pan.y, this.eye.x, this.eye.y, this.eye.z, b.pop, b.body.open].join(); if (!lies || b.lies !== at) this.pose(b); b.lies = at; busy = busy || !lies;
    }
    // leaves in autumn, snow in winter, blossom in spring: they sink while the book lies open
    const open = this.state === 'open' && FALL.leaves.value, want = open || (this.b && this.b.body.open > 0.5 && FALL.leaves.value) ? 1 : 0; if (Math.abs(want - FALL.amount.value) > 0.002) { FALL.amount.value += (want - FALL.amount.value) * (1 - Math.exp(-dt * 1.6)); busy = busy || want > 0; } if (want && !this.calm && !this.heavy) {
      FALL.tick.value += dt; s.slow = !!open && !this.held && !s.moving.size && this.quiet > 1.2; busy = true;
      // a machine that cannot keep up shows them lying still
      const now = performance.now(); if (s.slow && this.drawn) { this.takes = (this.takes ?? 33) * 0.95 + Math.min(400, now - this.drawn) * 0.05; if (this.takes > 90) this.heavy = true; } this.drawn = s.slow ? now : 0;
    } else s.slow = false;
    s.live = s.focus < 1; return busy;
  }

  // MARK: taking a book

  /** To which side the book in his hand opens. */
  get way() { return this.b ? this.b.body.m : this.m; }

  /** Where the closed book hangs: in the middle, or beside the card that is being filled in. */
  seat() { const s = this.stage, k = this.beside || 0, wide = s.w > s.h, z = this.closedZ * (wide ? 1 : lerp(1, 1.85, k)), tall = 2 * Math.tan(s.camera.fov * Math.PI / 360) * z; return { z, x: wide ? -0.265 * tall * s.w / s.h * k : 0, y: (wide ? 0 : 0.27 * tall * k) + (this.raise || 0) * (1 - k) }; }
  /** The place of the book in front of him, closed or open. */
  pose(b) {
    const o = b.body.open, g = b.body.group, m = b.body.m, e = this.eye, k = smooth(o), q = this.seat(), z = e.z - lerp(q.z, this.openZ, k) / this.zoom - Math.sin(Math.PI * o) * 0.85, t = b.turn, n = b.pop ?? 1, cw = CW * b.f * n;
    g.scale.setScalar(n); g.position.set(e.x + (-cw / 2 * (1 - k) + -b.body.gutter * k) * m + this.pan.x + q.x * (1 - k), e.y + (b.bob || 0) * (1 - k) + this.pan.y + q.y * (1 - k), z); g.rotation.set(t.x - 0.02 * k, t.y + (b.sway || 0) * (1 - k), 0);
    // it turns around its middle, not around its back
    const a = g.rotation.y, half = cw / 2 * (1 - k) * m; g.position.x += half - half * Math.cos(a); g.position.z += half * Math.sin(a); this.stage.wake();
  }

  async take(b) {
    if (this.state !== 'shelf' || this.hand) return; if (this.arranging) this.begin(false);
    if (b.v.sealed) return this.refuse(b); b.dress();
    const s = this.stage, g = b.body.group, m = b.body.m, q0 = b.slot, face = q0.kind === 'face', flat = q0.kind === 'flat', t0 = b.tgt, e = this.eye; this.state = 'busy'; this.b = b; if (this.bears(b)) this.layout({ gone: new Set([b.id]) }); this.beside = 0; this.raise = b.read ? 0.075 * 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.closedZ : 0; b.turn = { x: 0, y: 0, rest: 0 }; b.bob = b.sway = 0; this.quiet = 0; this.goal = { x: 0, y: 0 }; this.tell({ t: 'state', state: 'taking', key: b.v.key }); this.tell({ t: 'sound', n: face ? 'lift' : 'pull' });
    if (!b.pages) { b.kept = b.kept || new Map(); b.bound = b.read ? bindRead(b, this) : bind(this.data, b.v, { load: this.load, picture: b.v.picture, scenes: this.scenes, weave: this.weave }); b.pages = new Pages(b.bound, this.pageScale || 2, Math.min(16, s.renderer.capabilities.getMaxAnisotropy()), b.kept); }
    b.pages.gone = false; b.lined = b.lined && !b.read; this.ready(b, 0);
    // it goes over to the front of the stage, exactly where it stood
    if (b.spineM) b.spineM.color.setRGB(1, 1, 1); s.back.remove(g); s.front.add(g); s.front.userData.shown = true; s.shade = true; s.stale = true; s.hand.intensity = 0.55; s.fill.intensity = 0.40; if (!face) { s.front.add(this.puff); this.puffM.uniforms.c.value.set(0.86, 0.70, 0.50); this.puff.position.set(q0.x, flat ? q0.y + q0.high : q0.y + CH * b.k, q0.z); this.puffM.uniforms.t.value = 0; this.puff.visible = true; }
    if (!face && !flat) { const l = (b.read ? this.reads : this.books).filter(n => n !== b && n.slot.kind === 'spine' && n.slot.y === q0.y && Math.abs(Math.abs(n.slot.x - q0.x) - (n.slot.wide + q0.wide) / 2) < 0.03); for (const n of l) { const d = Math.sign(q0.x - n.slot.x); s.tween(0.9, q => { const a = 0.055 * Math.sin(Math.PI * q) * d; n.body.group.rotation.z = -a; n.body.group.position.x = n.slot.x + a * CH / 2; s.stale = s.shade = true; }, ease.soft, 0.35); } }
    const hh = CH * b.k / 2, from = g.position.clone(), out = q0.z + 2.35, zEnd = e.z - this.closedZ, time = this.calm ? 0.9 : face ? 1.75 : 2.15, half = CW * b.f / 2, lx = this.look.x * 0.85, ly = this.look.y * 0.45;
    s.tween(time * 0.8, q => { s.focus = q; s.dim = 1 - 0.46 * q; }, ease.soft, time * 0.2);
    await s.tween(time, (_, t) => {
      this.look.x = lx / 0.85 * (1 - ease.soft(t)); this.look.y = ly / 0.45 * (1 - ease.soft(t)); this.place(); const ex = e.x, ey = e.y + (this.raise || 0);
      if (flat) {
        // it slides out from under what lies on it, and stands up in front of him
        const slide = ease.inOut(clamp(t / 0.38)), fly = ease.inOut(clamp((t - 0.24) / 0.76)), side = t0.x >= ex ? 1 : -1; this.hang(b, lerp(t0.x, ex, fly) + Math.sin(Math.PI * fly) * 0.30 * side, lerp(t0.y, ey, fly) + Math.sin(Math.PI * fly) * 0.30, lerp(t0.z + slide * 2.3, zEnd, fly), new THREE.Quaternion().slerpQuaternions(t0.q, STRAIGHT, fly), lerp(b.k, 1, fly)); s.hand.intensity = lerp(0.55, 2.1, fly); s.fill.intensity = lerp(0.40, 0.75, fly); return;
      }
      if (face) {
        // it comes off its stand and turns once around itself, so that all of it is seen
        const up = ease.out(clamp(t / 0.30)), fly = ease.inOut(clamp((t - 0.06) / 0.94)), a = this.calm ? 0 : Math.PI * 2 * ease.inOut(clamp((t - 0.05) / 0.90)), sc = lerp(b.k, 1, fly), cx = lerp(q0.x, ex, fly), cy = lerp(q0.y + hh + 0.045, ey, fly) + Math.sin(Math.PI * fly) * 0.35 + up * 0.10 * (1 - fly), cz = lerp(q0.z + 0.20, zEnd, fly) + Math.sin(Math.PI * clamp(t / 0.4)) * 0.5;
        g.scale.setScalar(sc); g.rotation.set(q0.lean * (1 - up), a * m, 0); g.position.set(cx - Math.cos(a) * half * sc * m, cy, cz + Math.sin(a) * half * sc); s.hand.intensity = lerp(0.55, 2.1, fly); s.fill.intensity = lerp(0.40, 0.75, fly); return;
      }
      // first the head tips forward, then it slides out, then it comes over and shows its face
      const tip = smooth(t / 0.17) * (1 - smooth((t - 0.20) / 0.22)), slide = ease.inOut(clamp((t - 0.10) / 0.34)), fly = ease.inOut(clamp((t - 0.36) / 0.64)), a = tip * 0.235, sc = lerp(b.k, 1, fly);
      const x1 = q0.x, y1 = from.y - hh + Math.cos(a) * hh + slide * 0.10, z1 = lerp(from.z, out, slide) + Math.sin(a) * hh;
      const turn = (Math.PI / 2) * (1 - fly) - Math.sin(Math.PI * fly) * 0.16 - Math.sin(Math.PI * clamp((fly - 0.72) / 0.28)) * 0.05, side = q0.x >= ex ? 1 : -1, cx = lerp(x1, ex, fly) + Math.sin(Math.PI * fly) * 0.42 * side, cy = lerp(y1, ey, fly) + Math.sin(Math.PI * fly) * 0.40, cz = lerp(z1, zEnd, fly);
      // its middle travels; the group hangs on its back
      const w = smooth(fly * 1.4); g.scale.setScalar(sc); g.rotation.set(a - Math.sin(Math.PI * fly) * 0.10, turn * m, Math.sin(Math.PI * fly) * 0.05 * m); g.position.set(cx - Math.cos(turn) * half * m * w, cy, cz + Math.sin(turn) * half * w);
      s.hand.intensity = lerp(0.55, 2.1, fly); s.fill.intensity = lerp(0.40, 0.75, fly);
    }, ease.line);
    this.clock = 0; b.bob = b.sway = 0; this.pose(b); this.state = 'closed'; this.quiet = 0; this.told(b); s.wake(1); b.pages.ahead();
  }
  told(b) { this.tell({ t: 'state', state: 'closed', key: b.v.key, name: b.v.name, month: b.v.month, read: !!b.read }); }
  /** A month that has not begun: it comes a little way, and goes back. */
  async refuse(b) { const s = this.stage, g = b.body.group, q0 = b.slot; this.tell({ t: 'later', key: b.v.key, start: +b.v.start }); this.tell({ t: 'sound', n: 'tap' }); if (q0.kind !== 'spine') { b.cur.v.z = 2.6; b.cur.still = false; s.wake(1); return; } this.state = 'busy'; await s.tween(0.62, q => { const a = Math.sin(Math.PI * q) * 0.12; g.rotation.x = a; g.position.set(q0.x, q0.y + Math.cos(a) * CH / 2, q0.z + Math.sin(a) * CH / 2 + a * 0.6); s.stale = s.shade = true; }, ease.soft); this.stand(b); this.state = 'shelf'; }

  async putBack() {
    const b = this.b; if (!b || this.state === 'busy') return; const s = this.stage, g = b.body.group, m = this.way, e = this.eye;
    if (b.body.open > 0) await this.shut(); this.state = 'busy'; this.quiet = 0; this.tell({ t: 'state', state: 'returning' }); if (this.late || this.bears(b)) { this.late = false; await this.layout(); }
    const q0 = b.slot, face = q0.kind === 'face', flat = q0.kind === 'flat', t0 = b.tgt, y0 = b.turn.y, near = Math.round(y0 / (Math.PI * 2)) * Math.PI * 2, half = CW * b.f / 2, hh = CH * b.k / 2, out = q0.z + 2.35, time = this.calm ? 0.7 : 1.5, r0 = { x: g.rotation.x, y: (g.rotation.y - near) * m }, p0 = g.position.clone(); this.goal = { x: 0, y: 0 };
    const c0 = { x: p0.x + Math.cos(r0.y) * half * m, y: p0.y, z: p0.z - Math.sin(r0.y) * half }, end = face ? { x: q0.x, y: q0.y + 0.045 + Math.cos(q0.lean) * hh, z: q0.z + 0.20 + Math.sin(q0.lean) * hh, a: 0 } : { x: q0.x, y: q0.y + hh, z: q0.z, a: Math.PI / 2 };
    s.tween(time * 0.8, q => { s.focus = 1 - q; s.dim = 0.54 + 0.46 * q; s.stale = true; }, ease.soft, time * 0.05); s.tween(time * 0.2, () => {}, ease.line, time * 0.62).then(() => this.tell({ t: 'sound', n: 'shelve' }));
    const Q0 = new THREE.Quaternion().setFromEuler(new THREE.Euler(r0.x, r0.y * m, 0)); await s.tween(time, (_, t) => {
      if (flat) { const fly = ease.inOut(clamp(t / 0.66)), slide = ease.out(clamp((t - 0.60) / 0.40)), side = t0.x >= e.x ? 1 : -1; this.hang(b, lerp(c0.x, t0.x, fly) + Math.sin(Math.PI * fly) * 0.3 * side, lerp(c0.y, t0.y + 0.05 * (1 - slide), fly) + Math.sin(Math.PI * fly) * 0.28, lerp(c0.z, t0.z + 2.2 * (1 - slide), fly), new THREE.Quaternion().slerpQuaternions(Q0, t0.q, fly), lerp(1, b.k, fly)); s.hand.intensity = lerp(2.1, 0.55, fly); s.fill.intensity = lerp(0.75, 0.40, fly); return; }
      const fly = ease.inOut(clamp(t / (face ? 1 : 0.62))), slide = face ? 0 : ease.out(clamp((t - 0.58) / 0.42)), a = lerp(r0.y, end.a, fly), w = face ? 1 : 1 - smooth((fly - 0.3) / 0.7), sc = lerp(1, b.k, fly), side = q0.x >= e.x ? 1 : -1, cx = lerp(c0.x, end.x, fly) + Math.sin(Math.PI * fly) * 0.3 * side, cy = lerp(c0.y, end.y + (face ? 0 : 0.10), fly) + Math.sin(Math.PI * fly) * 0.30 - slide * 0.10, cz = face ? lerp(c0.z, end.z, fly) + Math.sin(Math.PI * fly) * 0.4 : lerp(lerp(c0.z, out, fly), end.z, slide);
      g.scale.setScalar(sc); g.rotation.set(lerp(r0.x, face ? q0.lean : 0, fly), a * m, 0); g.position.set(cx - Math.cos(a) * half * sc * m * w, cy, cz + Math.sin(a) * half * sc * w); s.hand.intensity = lerp(2.1, 0.55, fly); s.fill.intensity = lerp(0.75, 0.40, fly);
    }, ease.line);
    s.front.remove(g); s.back.add(g); this.stand(b); s.front.userData.shown = false; s.shade = s.stale = true; b.body.blank(); b.on = {}; if (b.pages) b.pages.close(); b.pages = null; b.bound = null; this.b = null; this.beside = 0; if (b.slot.kind === 'spine') b.undress(); this.state = 'shelf'; s.wake(1); this.tell({ t: 'state', state: 'shelf', side: this.side, at: this.where() }); if (b.stale) { b.stale = null; await this.arrange(); } else if (this.late) { this.late = false; await this.layout(); }
  }

  // MARK: binding a book

  /** The slight turn in which a book hangs beside its card, so that its back is seen as well. */
  get lean() { return 0.52 * this.way; }
  /** Opens the card of a book: a new one is bound in the air, one that he holds moves aside. */
  async craft(q) {
    if (this.arranging) this.begin(false); const s = this.stage, old = this.state === 'closed' && this.b && this.b.read ? this.b : null; if (!old && this.state !== 'shelf') return false; this.state = 'busy'; this.goal = { x: 0, y: 0 }; this.tell({ t: 'state', state: 'craft', key: q.id });
    if (old) { const b = old, y0 = b.turn.y; b.turn.rest = this.lean; await s.tween(this.calm ? 0.4 : 0.85, k => { this.beside = k; b.turn.y = lerp(y0, this.lean, k); this.pose(b); }, ease.inOut); this.state = 'craft'; this.quiet = 0; return true; }
    const b = await wrapRead(q, this); await b.dress(); const lx = this.look.x, ly = this.look.y; b.mark = this.markOf(q); b.loose = true; b.pop = 0.001; b.spread = 0; this.b = b; this.beside = 1; this.raise = 0; s.front.add(b.body.group); s.front.userData.shown = true; s.hand.intensity = 2.1; s.fill.intensity = 0.75; this.tell({ t: 'sound', n: 'lift' });
    await s.tween(this.calm ? 0.6 : 1.45, (_, t) => { const k = ease.out(clamp(t / 0.8)); s.focus = ease.soft(clamp(t * 1.5)); s.dim = 1 - 0.46 * s.focus; this.look.x = lx * (1 - k); this.look.y = ly * (1 - k); this.place(); b.pop = Math.max(0.001, ease.back(clamp(t / 0.7))); b.turn.y = this.lean - (1 - ease.out(t)) * Math.PI * 1.5 * this.way; b.turn.x = (1 - k) * 0.5; s.stale = true; this.pose(b); }, ease.line);
    b.pop = 1; b.turn.rest = this.lean; this.state = 'craft'; this.quiet = 0; return true;
  }
  /** Turns the book beside the card so that this side of it is seen. */
  face(side) { const b = this.b; if (!b || this.state !== 'craft') return; const m = this.way, all = Math.PI * 2, want = side === 'back' ? (Math.PI - 0.42) * m : side === 'spine' ? 1.22 * m : this.lean, n = Math.round((b.turn.y - want) / all) * all; b.turn.y -= n; b.turn.rest = want; this.quiet = 0; this.stage.wake(1); }
  /** The same book, bound anew: another title, another picture. Only the last wish counts. */
  rebind(q) {
    this.wish = q; if (this.binding) return this.binding;
    return this.binding = (async () => {
      while (this.wish) {
        const n = this.wish; this.wish = null; const o = this.b; if (!o || this.markOf(n) === o.mark) continue; let b; try { b = await wrapRead(n, this); await b.dress(); } catch (e) { console.warn('bind', e && e.message); continue; } if (this.b !== o) { b.body.dispose(); break; }
        b.mark = this.markOf(n); b.turn = o.turn; if (Math.sign(b.turn.rest) !== b.body.m && Math.abs(b.turn.rest) < 0.6) b.turn.rest = 0.52 * b.body.m; b.pop = o.pop; b.bob = o.bob; b.sway = o.sway; b.loose = o.loose; b.slot = o.slot; const s = this.stage, i = this.reads.indexOf(o); if (i >= 0) this.reads[i] = b; if (o.pages) { o.body.blank(); o.pages.close(); } this.b = b; this.pose(b); s.front.add(b.body.group); s.front.remove(o.body.group); o.body.dispose(); s.wake(0.5);
      }
      this.binding = null;
    })();
  }
  /** What makes a book look the way it does. */
  markOf(q) { return JSON.stringify([q.title, q.author, q.pages, q.cloth, q.emblem, q.front && q.front.length > 400 ? q.front.length + q.front.slice(-60) : q.front, q.spine && q.spine.length > 400 ? q.spine.length + q.spine.slice(-60) : q.spine, ...(q.back ? [q.back.length > 400 ? q.back.length + q.back.slice(-60) : q.back] : [])]); }
  /** The card is filled in. A new book flies to its place, one that was changed comes back to the middle. */
  async keep(q) {
    if (this.state !== 'craft') return; await this.rebind(q); this.state = 'busy'; const b = this.b, fresh = b.loose, s = this.stage; b.loose = false; b.read = q; b.v.name = q.title; b.v.month = q.author || ''; const l = this.data.books || (this.data.books = []), i = l.findIndex(x => x.id === q.id); if (i < 0) l.push(q); else l[i] = q; if (!this.reads.includes(b)) this.reads.push(b); await this.arrange();
    if (fresh) { this.state = 'closed'; await this.putBack(); this.shimmer(); return; } await this.middle(b);
  }
  /** Back to the middle, closed. */
  async middle(b) { const s = this.stage, y0 = b.turn.y, r0 = this.raise; this.state = 'busy'; b.turn.rest = 0; this.raise = r0 || 0.075 * 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.closedZ; if (b.pages) { b.body.blank(); b.on = {}; b.pages.close(); b.pages = null; } b.lined = false; this.bindAgain(b); await s.tween(this.calm ? 0.35 : 0.75, k => { this.beside = 1 - k; b.turn.y = lerp(y0, 0, k); this.pose(b); }, ease.inOut); this.beside = 0; this.state = 'closed'; this.quiet = 0; this.told(b); }
  bindAgain(b) { b.bound = bindRead(b, this); b.pages = new Pages(b.bound, this.pageScale || 2, Math.min(16, this.stage.renderer.capabilities.getMaxAnisotropy())); this.ready(b, 0); }
  /** The card is thrown away. `q`: how the book was before. */
  async drop(q) {
    if (this.state !== 'craft') return; const b0 = this.b; if (!b0.loose) { await this.rebind(q); this.b.read = q; return this.middle(this.b); } this.wish = null; await this.binding; const b = this.b, s = this.stage, y0 = b.turn.y; this.state = 'busy'; this.tell({ t: 'state', state: 'returning' });
    await s.tween(this.calm ? 0.35 : 0.6, k => { b.pop = Math.max(0.001, 1 - k); b.turn.y = y0 + k * Math.PI * this.way; s.focus = 1 - k; s.dim = 0.54 + 0.46 * k; s.stale = true; this.pose(b); }, ease.in); s.front.remove(b.body.group); s.front.userData.shown = false; b.body.dispose(); this.b = null; this.beside = 0; s.focus = 0; s.dim = 1; this.state = 'shelf'; s.stale = s.shade = true; s.wake(1); this.tell({ t: 'state', state: 'shelf', side: this.side, at: this.where() });
  }
  /** He takes it off the shelf for good; what he read in it stays written down. */
  async away() {
    const b = this.b; if (!b || !b.read || this.state === 'busy') return; const s = this.stage, id = b.v.key; this.wish = null; await this.binding; this.state = 'busy'; const c = this.b, y0 = c.turn.y; await s.tween(this.calm ? 0.35 : 0.8, k => { c.pop = Math.max(0.001, 1 - k); c.turn.y = y0 + k * Math.PI * 1.5 * this.way; s.focus = 1 - k; s.dim = 0.54 + 0.46 * k; s.stale = true; this.pose(c); }, ease.in);
    s.front.remove(c.body.group); s.front.userData.shown = false; if (c.pages) { c.body.blank(); c.pages.close(); } c.body.dispose(); this.reads = this.reads.filter(x => x !== c); this.data.books = this.data.books.filter(x => x.id !== id); this.b = null; this.beside = 0; s.focus = 0; s.dim = 1; await this.arrange(); this.state = 'shelf'; this.tell({ t: 'state', state: 'shelf', side: this.side, at: this.where() });
  }

  // MARK: opening it, and turning its pages

  /** Has the pictures of these two pages, and of their neighbours, drawn. */
  ready(b, k) {
    const p = b.pages, i = k * 2; p.ask(i, i + 1, i + 2, i + 3, i - 1, i - 2, i + 4, i + 5);
    this.line(b); this.strew(b);
  }
  /** What sinks over the pages of this month, and in which way: snow comes straight and slowly, leaves tumble, parasols sail. */
  strew(b) {
    const m = b.read ? 0 : +String(b.v.key).slice(5, 7); if (this.strewn === m) return; this.strewn = m; const old = FALL.leaves.value; FALL.leaves.value = null; FALL.amount.value = 0; if (old) old.dispose(); if (!m) return;
    FALL.way.value.set(...({ 1: [0, 0.8, 0.7], 12: [0, 0.9, 0.7], 6: [0.25, 0.7, 1.9], 2: [0.9, 1, 1.2], 3: [1, 1, 1.3] }[m] ?? [1, 1.15, 1.2])); this.load(`falling/${String(m).padStart(2, '0')}.webp`).then(i => { if (this.strewn !== m || !i) return; FALL.leaves.value = picture(i); this.stage.wake(2); }, () => {});
  }
  /** The first page is pasted to the inside of the cover. */
  line(b) {
    if (b.lined) return; b.lined = true; const S = 1.1, w = Math.round(CW / PW * W * S), h = Math.round(CH / PH * H * S), c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'); g.fillStyle = b.v.cloth; g.fillRect(0, 0, w, h);
    const o = document.createElement('canvas'); o.width = W * S; o.height = H * S; const q = o.getContext('2d'); q.scale(S, S);
    const R = b.body.rtl; b.bound.pages[0].draw(q, R ? 'r' : 'l').then(() => { const m = (h - H * S) / 2; g.drawImage(o, R ? 0 : w - W * S, m); const u = b.body.lining.uniforms; u.map.value = picture(c); u.has.value = 1; this.stage.wake(); });
  }
  /** Prints page `i` on a side of the book, now or as soon as it is drawn. */
  show(b, s, i) { b.on = b.on || {}; b.on[s] = i; const t = b.pages.get(i, x => { if (b.on[s] !== i) return; b.body.print(s, x); this.stage.wake(); if (x) { const u = b.body.pile[s].top.material.uniforms.has; this.stage.tween(0.45, q => { if (b.on[s] === i) u.value = q; }, ease.soft); } }); b.body.print(s, t); this.stage.wake(); }
  sheetFace(b, l, front, back) { const put = (m, i) => { if (i === null) return; const u = m.material.uniforms, set = t => { u.map.value = t; u.has.value = t ? 1 : 0; this.stage.wake(); }; const t = b.pages.get(i, x => { if (l.live && l[m === l.a ? 'fi' : 'bi'] === i) set(x); }); set(t); }; l.fi = front; l.bi = back; put(l.a, front); put(l.b, back); }
  get last() { return this.b.bound.spreads - 1; }
  part(b, k) { return clamp(k / this.last); }

  /** Opens the cover so far; 1 is flat. */
  crack(o) { const b = this.b; b.body.open = o; b.body.left = this.part(b, b.spread); b.body.shape(); this.pose(b); }
  async unfold(from = this.b.body.open) {
    const b = this.b, s = this.stage; if (this.state === 'busy') return; this.state = 'busy'; b.spread = 0; this.show(b, 'L', 0); this.show(b, 'R', 1); if (from < 0.25) this.tell({ t: 'sound', n: 'open' }); const t0 = { ...b.turn }, bob = b.bob, sway = b.sway;
    await s.tween((this.calm ? 0.5 : 1.25) * (1 - from * 0.6), q => { b.turn.x = t0.x * (1 - q); b.turn.y = t0.y * (1 - q); b.bob = bob * (1 - q); b.sway = sway * (1 - q); this.crack(lerp(from, 1, q)); }, from > 0.05 ? ease.out : ease.inOut); this.state = 'open'; this.turned();
  }
  async fold(from = this.b.body.open) { const s = this.stage; this.state = 'busy'; this.tell({ t: 'sound', n: 'close' }); this.setZoom(1); await s.tween((this.calm ? 0.4 : 0.9) * Math.max(0.3, from), q => this.crack(from * (1 - q)), ease.inOut); this.state = 'closed'; this.quiet = 0; this.b.turn.rest = 0; this.told(this.b); }
  /** From wherever he is back to the closed cover. */
  async shut() { if (this.b.spread > 0) await this.jump(0, true); await this.fold(); }
  turned() { const b = this.b; this.show(b, 'L', b.spread * 2); this.show(b, 'R', b.spread * 2 + 1); this.ready(b, b.spread); const i = b.spread * 2; b.pages.tidy([i - 4, i - 3, i - 2, i - 1, i, i + 1, i + 2, i + 3, i + 4, i + 5, i + 6, 0, 1]); const ch = b.bound.chapters.filter(c => c.open && c.first <= i + 1).at(-1); this.tell({ t: 'page', key: b.v.key, spread: b.spread, of: this.last, chapter: ch ? ch.n : 0 }); }

  /** Takes hold of a sheet. dir 1: forwards. */
  lift(dir, corner = 0) {
    const b = this.b, k = b.spread; if (dir > 0 ? k >= this.last : k <= 0) return null; const l = b.body.leaf(); l.dir = dir; l.corner = corner; l.bend = 0.9;
    if (dir > 0) { this.sheetFace(b, l, k * 2 + 1, k * 2 + 2); this.show(b, 'R', k * 2 + 3); l.p = 0; } else { this.sheetFace(b, l, k * 2 - 1, k * 2); this.show(b, 'L', k * 2 - 2); l.p = 1; } l.k = k; this.bendTo(l, l.p); return l;
  }
  bendTo(l, p) { const b = this.b, B = b.body; B.left = this.part(b, l.dir > 0 ? l.k + smooth(p) : l.k - 1 + smooth(p)); B.shape(); for (const t of B.turns) B.bend(t, t === l ? p : t.p); B.shadows(); this.stage.wake(); }
  async land(l, to, speed = 1) {
    const b = this.b, from = l.p, c = l.corner, s = this.stage; this.state = 'busy'; await s.tween(Math.max(0.16, (this.calm ? 0.42 : 0.78) * Math.abs(to - from)) / speed, q => { l.corner = c * (1 - q); this.bendTo(l, lerp(from, to, q)); }, Math.abs(to - from) > 0.8 ? ease.inOut : ease.out);
    b.spread = l.dir > 0 ? l.k + (to === 1 ? 1 : 0) : l.k - (to === 0 ? 1 : 0); b.body.drop(l); b.body.left = this.part(b, b.spread); b.body.shape(); b.body.shadows(); this.state = 'open'; this.turned();
  }
  async turn(dir, corner = 0.35) { if (this.state !== 'open') return; const l = this.lift(dir, corner); if (!l) { if (dir < 0) return this.fold(); return; } this.tell({ t: 'sound', n: 'flip' }); await this.land(l, dir > 0 ? 1 : 0); }

  /** Many pages at once, the thumb running over the edge. */
  async jump(k, quiet = false) {
    const b = this.b, B = b.body, s = this.stage; k = clamp(k, 0, this.last); const far = k - b.spread; if (!far || this.state === 'busy') return; if (Math.abs(far) === 1 && !quiet) return this.turn(Math.sign(far)); this.state = 'busy'; this.setZoom(1);
    const n = Math.min(Math.abs(far), 7), dir = Math.sign(far), k0 = b.spread, leaves = []; b.pages.ask(k * 2, k * 2 + 1); this.tell({ t: 'sound', n: 'riffle' });
    for (let i = 0; i < n; i++) { const l = B.leaf(); l.dir = dir; l.bend = 0.75; l.corner = 0.2; l.p = dir > 0 ? 0 : 1; this.sheetFace(b, l, dir > 0 ? (i ? null : k0 * 2 + 1) : (i === n - 1 ? k * 2 + 1 : null), dir > 0 ? (i === n - 1 ? k * 2 : null) : (i ? null : k0 * 2)); for (const [m, x] of [[l.a, l.fi], [l.b, l.bi]]) if (x === null) { m.material.uniforms.map.value = this.plain(); m.material.uniforms.has.value = 1; } l.group.visible = i === 0; leaves.push(l); }
    if (dir > 0) this.show(b, 'R', k * 2 + 1); else this.show(b, 'L', k * 2);
    const each = 0.62, gap = 0.085, total = each + gap * (n - 1);
    await s.tween(total / (this.calm ? 1.8 : 1), (_, t) => { const T = t * total; let sum = 0; leaves.forEach((l, i) => { const q = ease.soft(clamp((T - i * gap) / each)); l.group.visible = q > 0 && (q < 1 || i === n - 1); l.p = dir > 0 ? q : 1 - q; sum += q; }); B.left = this.part(b, lerp(k0, k, sum / n)); B.shape(); for (const l of leaves) B.bend(l, l.p); B.shadows(); }, ease.line);
    for (const l of leaves) B.drop(l); b.spread = k; B.left = this.part(b, k); B.shape(); B.shadows(); this.state = 'open'; this.turned();
  }
  /** What flies past too quickly to be read. */
  plain() { if (this.blur) return this.blur; const c = document.createElement('canvas'); c.width = 300; c.height = 400; const g = c.getContext('2d'), d = dice('plain'); g.fillStyle = '#f8efde'; g.fillRect(0, 0, 300, 400); for (let y = 52; y < 350; y += 9) { g.fillStyle = `rgba(42,32,26,${0.16 + d() * 0.10})`; g.fillRect(32, y, 236 * (d() < 0.15 ? 0.5 : 1), 3.4); } return this.blur = picture(c); }

  chapter(n) { const c = this.b && this.b.bound && this.b.bound.chapters.find(x => x.n === n && x.open); if (c && this.state === 'open') this.jump(c.first / 2); }

  /** Whole turns are forgotten: a book that was turned once around itself lies as it lay before. */
  whole(t) { const all = Math.PI * 2, n = Math.trunc((t.rest + Math.sign(t.rest) * 0.6) / all) * all; t.rest -= n; t.y -= n; }

  // MARK: the finger

  at(e) { return { x: e.clientX - this.stage.el.getBoundingClientRect().left, y: e.clientY - this.stage.el.getBoundingClientRect().top }; }
  /** A place on the screen, in the plane of the open book: units from its middle. */
  world(p) { const s = this.stage, z = this.openZ / this.zoom, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * z; return { x: (p.x / s.w - 0.5) * v * s.w / s.h - this.pan.x, y: (0.5 - p.y / s.h) * v - this.pan.y }; }
  /** The same, in the measure of its pages: some books are narrower than others. */
  spot(p) { const q = this.world(p); return { x: q.x / (this.b ? this.b.f : 1), y: q.y }; }
  hit(p) {
    const s = this.stage, r = this.ray || (this.ray = new THREE.Raycaster()); r.setFromCamera(new THREE.Vector2(p.x / s.w * 2 - 1, 1 - p.y / s.h * 2), s.camera); const box = new THREE.Box3(), q = new THREE.Vector3(); let best = null, near = 1e9;
    const test = o => { if (r.ray.intersectBox(box, q)) { const d = q.distanceTo(r.ray.origin); if (d < near) { near = d; best = o; } } };
    for (const b of [...this.books, ...this.reads]) { if (b === this.b || !b.slot) continue; const t = b.slot, w = t.kind === 'face' ? CW * b.f * b.k / 2 + 0.05 : t.kind === 'flat' ? CH * b.k / 2 : t.wide / 2, high = t.kind === 'flat' ? t.high : CH * b.k + 0.05; box.min.set(t.x - w, t.y - (t.kind === 'flat' ? 0 : 0.05), t.kind === 'face' ? t.z - 0.3 : t.z - CW); box.max.set(t.x + w, t.y + high, t.kind === 'face' ? t.z + 0.35 : t.z + 0.14); test(b); }
    for (const t of this.things) { if (!t.cur || !t.shown) continue; const o = t.cur, h = t.h * o.s, w = t.w * o.s / 2; box.min.set(o.x - w, t.tgt.floor, o.z - 0.1); box.max.set(o.x + w, t.tgt.floor + h, o.z + 0.1); test(t); }
    if (!best && this.empty) { const t = this.empty.slot; box.min.set(t.x - 0.9, t.y, t.z - 0.4); box.max.set(t.x + 0.9, t.y + CH, t.z + 0.7); if (r.ray.intersectBox(box, q)) best = this.empty; }
    return best;
  }

  down(e) {
    this.stage.renderer.domElement.setPointerCapture?.(e.pointerId); const p = this.at(e); this.fingers = this.fingers || new Map(); this.fingers.set(e.pointerId, p); this.quiet = 0; this.stage.wake(1); if (this.entering) this.stage.rate = 3.2;
    if (this.fingers.size === 2 && this.state === 'open') { if (this.leaf) { const l = this.leaf; this.leaf = null; this.land(l, l.dir > 0 ? 0 : 1); } const [a, b] = [...this.fingers.values()]; this.pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), z: this.zoom, c: this.world({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }) }; this.held = null; return; }
    this.held = { ...p, x0: p.x, y0: p.y, t: performance.now(), v: 0, lx: p.x, lt: performance.now(), mode: null, mouse: e.pointerType === 'mouse' }; clearTimeout(this.press);
    if (this.state === 'shelf') { const b = this.hit(p), h = this.held; h.it = b && !b.empty ? b : null; if (h.it && b.dress) b.dress(); if (h.it && !h.mouse && !this.arranging) this.press = setTimeout(() => { if (this.held !== h || h.mode || this.state !== 'shelf') return; this.begin(true); if (this.grab(h.it, h)) h.mode = 'carry'; }, 380); }
  }
  move(e) {
    const p = this.at(e); if (this.fingers && this.fingers.has(e.pointerId)) this.fingers.set(e.pointerId, p);
    if (this.pinch && this.fingers.size === 2) { const [a, b] = [...this.fingers.values()], d = Math.hypot(a.x - b.x, a.y - b.y), m = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }; this.setZoom(clamp(this.pinch.z * d / this.pinch.d, 1, 3), this.pinch.c, m); return; }
    if (this.hand) { if (this.held) this.carry(p); return; }
    const h = this.held, s = this.stage; if (!h) { if (this.state === 'shelf' && e.pointerType === 'mouse') { if (this.arranging) { s.renderer.domElement.style.cursor = this.hit(p) ? 'grab' : 'default'; return; } this.goal = { x: (p.x / s.w - 0.5) * 1.5, y: (0.5 - p.y / s.h) * 1.1 }; this.quiet = Math.min(this.quiet, 20); s.wake(0.5); s.renderer.domElement.style.cursor = this.hit(p) ? 'pointer' : 'default'; } return; }
    const now = performance.now(), dx = p.x - h.x0, dy = p.y - h.y0; if (now > h.lt) { h.v = h.v * 0.6 + (p.x - h.lx) / (now - h.lt) * 0.4; h.lx = p.x; h.lt = now; } this.quiet = 0;
    const m = this.way;
    if (this.state === 'shelf' && Math.hypot(dx, dy) > 9) clearTimeout(this.press);
    if (this.state === 'shelf' && h.it && !h.mode && (this.arranging || h.mouse) && Math.hypot(dx, dy) > 7) { this.begin(true); if (this.grab(h.it, { x: h.x0, y: h.y0 })) { h.mode = 'carry'; this.carry(p); s.renderer.domElement.style.cursor = 'grabbing'; } return; }
    if (this.state === 'shelf') { const to = this.side + (-dx > 0 ? 1 : -1), far = to >= 0 && to < this.hall.cases.length ? 7 : 2.2; this.goal = { x: far * Math.tanh(-dx / s.w * 14.9 / 0.85 / far), y: clamp(dy / s.h * 2.4, -1, 1) }; if (Math.hypot(dx, dy) > 12) h.mode = 'look'; s.wake(0.5); return; }
    if (this.state === 'closed' || this.state === 'craft') {
      if (!h.mode && Math.hypot(dx, dy) > 9) { h.y0b = this.b.turn.y; h.x0b = this.b.turn.x; h.mode = this.state === 'closed' && Math.abs(dx) > Math.abs(dy) * 0.8 && dx * m < 0 && Math.abs(this.b.turn.y - (this.b.turn.rest || 0)) < 0.5 && !(this.b.turn.rest || 0) && this.onEdge(h) ? 'open' : 'turn'; if (h.mode === 'open') { const b = this.b; b.spread = 0; this.show(b, 'L', 0); this.show(b, 'R', 1); this.tell({ t: 'sound', n: 'open' }); } }
      if (h.mode === 'open') { const b = this.b, wide = s.h / this.closedZ / (2 * Math.tan(s.camera.fov * Math.PI / 360)) * CW * b.f * 1.55; b.turn.x *= 0.8; b.turn.y *= 0.8; b.bob *= 0.8; b.sway *= 0.8; this.crack(clamp(-dx * m / wide, 0, 0.98)); } else if (h.mode === 'turn') { const b = this.b; b.turn.y = h.y0b + dx * 0.0085; b.turn.x = clamp(h.x0b + dy * 0.004, -0.7, 0.7); this.pose(b); }
      return;
    }
    if (this.state !== 'open') return;
    if (this.zoom > 1.02 && !this.leaf) { if (!h.mode && Math.hypot(dx, dy) > 6) { h.mode = 'pan'; h.pan = { ...this.pan }; } if (h.mode === 'pan') { const u = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.openZ / this.zoom / s.h; this.movePan(h.pan.x + dx * u, h.pan.y - dy * u); } return; }
    if (!h.mode && Math.abs(dx) > 7 && Math.abs(dx) > Math.abs(dy) * 0.7) {
      const dir = dx * m < 0 ? 1 : -1, q = this.spot(h); if (dir < 0 && this.b.spread === 0) { h.mode = 'fold'; } else { const l = this.lift(dir, clamp(q.y / (PH / 2), -1, 1) * 0.9); if (l) { this.leaf = l; h.mode = 'leaf'; h.from = q; this.tell({ t: 'sound', n: 'lift' }); } else h.mode = 'none'; }
    }
    if (h.mode === 'fold') this.crack(clamp(1 - dx * m / (s.w * 0.42), 0.02, 1));
    if (h.mode === 'leaf' && this.leaf) { const l = this.leaf, x = clamp((this.spot(p).x * m + (l.dir > 0 ? 1 : -1) * Math.max(0, PW - Math.abs(h.from.x)) * 0.9) / PW, -1, 1); h.p = clamp(Math.acos(clamp(x, -1, 1)) / Math.PI, 0.004, 0.996); this.bendTo(l, h.p); }
  }
  up(e) {
    if (this.fingers) this.fingers.delete(e.pointerId); clearTimeout(this.press); if (this.hand) { if (!this.held) return; this.held = null; this.stage.renderer.domElement.style.cursor = 'default'; this.letGo(e.type === 'pointercancel'); return; } if (this.pinch) { if (!this.fingers.size) { this.pinch = null; if (this.zoom < 1.06) this.setZoom(1); } this.held = null; return; }
    const h = this.held; this.held = null; if (!h) return; const p = this.at(e), tap = !h.mode && performance.now() - h.t < 450, m = this.way, s = this.stage; s.wake(1); this.quiet = 0;
    if (this.state === 'shelf') { const dx = p.x - h.x0; if (h.mode === 'look' && (Math.abs(dx) > s.w * 0.20 || Math.abs(h.v) > 0.55) && Math.sign(h.v || dx) === Math.sign(dx)) { this.go(this.side + (dx < 0 ? 1 : -1)); if (this.state === 'busy') return; } this.goal = { x: 0, y: 0 }; if (tap) { const b = this.hit(p); if (this.arranging) { this.choose(b && !b.empty && b !== this.chosen ? b : null); return; } if (b) b.empty ? this.tell({ t: 'add' }) : b.a ? this.greet(b) : this.take(b); } return; }
    if (this.state === 'closed' || this.state === 'craft') { const b = this.b, own = this.state === 'craft'; if (h.mode === 'open') { const go = b.body.open > 0.30 || -h.v * m > 0.45; go ? this.unfold(b.body.open) : this.fold(b.body.open); } else if (h.mode === 'turn') { const q = Math.PI / 2, t = b.turn, v = h.v * 0.0085 * 190; t.rest = Math.round((t.y + v - (own ? this.lean : 0)) / q) * q + (own ? this.lean : 0); this.whole(t); this.tell({ t: 'turned', key: b.v.key, face: ((Math.round(t.rest / q) % 4) + 4) % 4 }); } else if (tap && !own) { if (!this.onCover(p)) this.putBack(); else if (Math.abs(b.turn.rest || 0) > 0.1) { const t = b.turn, n = Math.round(t.rest / (Math.PI * 2)) * Math.PI * 2; t.y -= n; t.rest = 0; } else this.unfold(0); } return; }
    if (this.state !== 'open') return;
    if (h.mode === 'fold') { const o = this.b.body.open; if (o < 0.72 || h.v * m > 0.5) this.fold(o); else this.unfold(o); return; }
    if (h.mode === 'leaf' && this.leaf) { const l = this.leaf, v = -h.v * m, q = h.p ?? l.p; this.leaf = null; const to = Math.abs(v) > 0.35 ? (v > 0 ? 1 : 0) : q > 0.5 ? 1 : 0; if ((l.dir > 0) === (to === 1)) this.tell({ t: 'sound', n: 'flip' }); this.land(l, to, 1 + Math.min(1, Math.abs(v))); return; }
    if (tap) {
      const q = this.spot(p), now = performance.now(), twice = this.lastTap && now - this.lastTap.t < 320 && Math.hypot(p.x - this.lastTap.x, p.y - this.lastTap.y) < 40; clearTimeout(this.tapTimer);
      if (twice) { this.lastTap = null; const z0 = this.zoom, to = z0 > 1.05 ? 1 : 1.85, c = this.world(p); s.tween(0.38, k => this.setZoom(lerp(z0, to, k), to > 1 ? c : null, to > 1 ? p : null), ease.inOut); return; }
      this.lastTap = { ...p, t: now }; if (this.zoom > 1.02) return; const x = q.x * m;
      if (Math.abs(q.y) > PH / 2 + 0.03 || Math.abs(q.x) > PW + 0.05) { this.tapTimer = setTimeout(() => this.tell({ t: 'outside' }), 330); return; }
      const link = this.link(q); if (link) { link(); return; } if (Math.abs(x) > PW * 0.52) this.tapTimer = setTimeout(() => this.turn(x > 0 ? 1 : -1, clamp(q.y / (PH / 2), -1, 1) * 0.7), 230);
    }
  }
  /** Is this place on the closed cover? And on the half of it where one takes hold to open it? */
  over(p) { const s = this.stage, q = this.seat(), v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * q.z, b = this.b; return { x: (p.x / s.w - 0.5) * v * s.w / s.h - q.x, y: (0.5 - p.y / s.h) * v - q.y, w: CW * (b ? b.f : 1) / 2 }; }
  onCover(p) { const q = this.over(p); return Math.abs(q.x) < q.w + 0.05 && Math.abs(q.y) < CH / 2 + 0.05; }
  onEdge(p) { const q = this.over(p); return q.x * this.way > -q.w * 0.15 && q.x * this.way < q.w + 0.12 && Math.abs(q.y) < CH / 2 + 0.05; }
  /** The lines of the contents lead to their chapters. */
  link(q) { const b = this.b, i = b.spread * 2, B = b.bound; if (B.links) for (const l of B.links) if (l.page === (q.x * this.way > 0 ? i + 1 : i)) { const y = (1 - (q.y / PH + 0.5)) * H; if (y >= l.y && y < l.y + l.h) return () => this.tell({ t: l.t, key: b.v.key }); } if (!B.pages[i] || B.pages[i].id !== 'contents' || q.x * this.way > 0 || !B.rows) return null; const y = (1 - (q.y / PH + 0.5)) * H, r = B.rows.find(r => y >= r.y && y < r.y + r.h); return r ? () => this.jump(r.to / 2) : null; }

  setZoom(z, c = null, p = null) { this.zoom = z; document.body.classList.toggle('near', z > 1.02); if (z <= 1.001) this.pan = { x: 0, y: 0 }; else if (c && p) { const s = this.stage, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.openZ / z; this.movePan((p.x / s.w - 0.5) * v * s.w / s.h - c.x, (0.5 - p.y / s.h) * v - c.y); return; } if (this.b) this.pose(this.b); }
  movePan(x, y) { const s = this.stage, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.openZ / this.zoom, ax = Math.max(0, PW * (this.b ? this.b.f : 1) + 0.08 - v * s.w / s.h / 2), ay = Math.max(0, PH / 2 + 0.08 - v / 2); this.pan = { x: clamp(x, -ax, ax), y: clamp(y, -ay, ay) }; if (this.b) this.pose(this.b); }
  wheel(e) { e.preventDefault(); if (this.state === 'shelf') { const now = performance.now(), d = Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.shiftKey ? e.deltaY : 0; if (Math.abs(d) > 18 && now - (this.wheeled || 0) > 900) { this.wheeled = now; this.go(this.side + (d > 0 ? 1 : -1)); } return; } if (this.state !== 'open') return; if (e.ctrlKey) { const p = this.at(e); this.setZoom(clamp(this.zoom * Math.exp(-e.deltaY * 0.01), 1, 3), this.world(p), p); return; } if (this.zoom > 1.02) { const k = 0.0022 / this.zoom; this.movePan(this.pan.x - e.deltaX * k, this.pan.y + e.deltaY * k); return; } const now = performance.now(); if (now - (this.wheeled || 0) > 420 && Math.abs(e.deltaY) + Math.abs(e.deltaX) > 12) { this.wheeled = now; this.turn((e.deltaY + e.deltaX * this.way) > 0 ? 1 : -1); } }
  key(k) { if (this.state === 'open') { if (k === 'ArrowRight' || k === 'ArrowLeft') this.turn((k === 'ArrowRight') === (this.way > 0) ? 1 : -1); else if (k === 'Home') this.jump(0); else if (k === 'End') this.jump(this.last); else if (k === 'Escape') this.shut(); } else if (this.state === 'closed') { if (k === 'ArrowRight' || k === 'ArrowLeft') { const t = this.b.turn; t.rest = (Math.round((t.rest || 0) / (Math.PI / 2)) + (k === 'ArrowRight' ? 1 : -1)) * Math.PI / 2; this.whole(t); this.quiet = 0; this.stage.wake(1); } else if (k === 'Enter' || k === ' ') this.unfold(0); else if (k === 'Escape') this.putBack(); } else if (this.state === 'shelf') { if (this.arranging && k === 'Escape') { this.hand ? this.letGo(true) : this.chosen ? this.choose(null) : this.begin(false); return; } if (this.arranging && this.chosen) { const d = { ArrowRight: [0.12], ArrowLeft: [-0.12], ArrowUp: [0, -1], ArrowDown: [0, 1] }[k]; if (d) this.nudge(...d); if ((k === 'Delete' || k === 'Backspace') && this.chosen.a) this.stash(this.chosen); return; } if (k === 'ArrowRight' || k === 'ArrowLeft') this.go(this.side + (k === 'ArrowRight' ? 1 : -1)); } }
}
Object.assign(Library.prototype, Arranging);

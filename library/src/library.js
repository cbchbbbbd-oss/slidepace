// The shelf of the months, and what happens when one of them is taken from it.
import * as THREE from 'three';
import { Stage, ease } from './stage.js';
import { room, SHELF, FLOOR } from './room.js';
import { Book3D, PW, PH, BOARD, smooth, byHand } from './book3d.js';
import { CW, CH, front as drawFront, spine as drawSpine, back as drawBack, goldSeal } from './covers.js';
import { edges, picture, cloth } from './stuff.js';
import { shelfOf, bind } from './book.js';
import { FIRST, monthKey } from './tally.js';
import { words } from './words.js';
import { dice, hex, mix, css } from './paint.js';
import { W, H } from './type.js';

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), lerp = (a, b, k) => a + (b - a) * k;
const CAM = 14.4, FRONT = SHELF.deep / 2 - 0.34;               // where the backs of the books stand

/** The pages of one book as pictures, drawn when they are needed. */
class Pages {
  constructor(book, scale, sharp) { this.B = book; this.s = scale; this.sharp = sharp; this.made = new Map(); this.queue = Promise.resolve(); this.want = []; }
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
  async make(i) {
    if ((this.made.get(i) || {}).tex) return;
    const p = this.B.pages, rtl = this.B.words.ar, e = i - i % 2, d = p[e] && p[e].double ? p[e] : null, S = this.s;
    if (d) {
      const c = document.createElement('canvas'); c.width = 2 * W * S; c.height = H * S; const g = c.getContext('2d'); g.scale(S, S); await d.draw(g);
      for (const k of [0, 1]) { const o = document.createElement('canvas'), right = k === (rtl ? 0 : 1); o.width = W * S; o.height = H * S; o.getContext('2d').drawImage(c, right ? -W * S : 0, 0); this.put(e + k, o); } c.width = 0;
    } else { const c = document.createElement('canvas'); c.width = W * S; c.height = H * S; const g = c.getContext('2d'); g.scale(S, S); await p[i].draw(g, (i % 2 === 0) !== rtl ? 'l' : 'r'); this.put(i, c); }
  }
  put(i, c) {
    const m = this.made.get(i) || {}, calls = m.calls || [];
    if (c && !this.gone) { const t = picture(c, { sharp: this.sharp }); t.onUpdate = () => { c.width = c.height = 0; t.onUpdate = null; t.source.data = { width: W * this.s, height: H * this.s }; }; m.tex = t; m.at = performance.now(); }
    m.calls = null; this.made.set(i, m); for (const f of calls) f(m.tex || null);
  }
  /** Lets go of pages that are far away. */
  tidy(near) { for (const [i, m] of this.made) if (m.tex && !near.includes(i)) { m.tex.dispose(); this.made.delete(i); } }
  close() { this.gone = true; this.want = []; for (const m of this.made.values()) if (m.tex) m.tex.dispose(); this.made.clear(); }
}

export class Library {
  constructor(el, { data, names, load, pictures = {}, scenes = [], tiles = {}, tell = () => {}, quality = 1, calm = false }) {
    Object.assign(this, { data, names, load, pictures, scenes, tell, calm }); this.words = words(data.lang); this.rtl = this.words.ar; this.m = this.rtl ? -1 : 1;
    this.stage = new Stage(el, { quality }); this.stage.live = true; this.state = 'busy'; this.books = []; this.tiles = tiles; this.look = { x: 0, y: 0 }; this.pan = { x: 0, y: 0 }; this.zoom = 1;
    this.stage.onsize = () => this.frame();
  }

  async build() {
    const s = this.stage; this.room = room(s.back, { rtl: this.rtl });
    const grain = picture(this.tiles.paper, { repeat: [1, 1] }), edge = picture(edges(), { repeat: [1, 1] }); this.grain = grain; this.weave = this.tiles.cloth || cloth(); this.edgeM = byHand(new THREE.MeshStandardMaterial({ map: edge, roughness: 0.92, envMapIntensity: 0.5 }));
    const vol = shelfOf(this.data, this.names), all = [...vol];
    // the months that are still to come: bound, but without a name
    const now = new Date(this.data.now), last = vol[vol.length - 1]; let y = last.y, m = last.m; const until = Math.max(13, Math.ceil((vol.length - 1) / 12) * 12 + 1);
    while (all.length < until) { m++; if (m > 12) { m = 1; y++; } const n = this.names.find(x => x.key === monthKey(y, m)) || this.names[m]; all.push({ y, m, key: monthKey(y, m), start: new Date(y, m - 1, 1), end: new Date(y, m, 1), volume: all.length + 1, cloth: n.cloth, spot: n.spot, seal: n.seal, sealed: true, thick: 0, now: this.data.now }); }
    // they wait in the half-dark
    for (const v of all) if (v.sealed) { const c = hex(v.cloth), g = (c[0] + c[1] + c[2]) / 3; v.cloth = '#' + mix(mix(c, [g, g, g], 0.28), [22, 14, 9], 0.50).map(x => Math.round(x).toString(16).padStart(2, '0')).join(''); }
    this.volumes = all; const P = { art: n => this.load(`art/${this.data.style || 'painted'}/${n}.webp`).catch(() => null) };
    const show = all.slice(Math.max(0, all.length - 13)); let w = 0; for (const v of show) { v.T = v.sealed ? 0.215 : 0.20 + 0.26 * Math.sqrt(v.thick); v.wide = v.T + BOARD * 2 + 0.014; w += v.wide; }
    let x = -w / 2;
    for (const v of show) { const b = await this.bindShelf(v, P); b.x = (x + v.wide / 2) * this.m; x += v.wide; this.books.push(b); this.stand(b); s.back.add(b.body.group); }
    await this.trinkets(w, P); this.dust(); this.frame(true); s.shade = true; s.stale = true;
    const el = s.renderer.domElement; for (const [n, f] of [['pointerdown', 'down'], ['pointermove', 'move'], ['pointerup', 'up'], ['pointercancel', 'up']]) el.addEventListener(n, e => this[f](e)); el.addEventListener('wheel', e => this.wheel(e), { passive: false });
    s.each.add((dt, t) => this.idle(dt, t));
  }

  async bindShelf(v, P) {
    const w = this.words, col = new THREE.Color(v.cloth), std = o => new THREE.MeshStandardMaterial({ roughness: 0.86, envMapIntensity: 0.8, ...o });
    const clothM = std({ color: col }), inside = std({ color: col, envMapIntensity: 0.4 }), seal = v.sealed ? null : await goldSeal(P, v.seal);
    const sp = drawSpine(v, w, v.T + BOARD * 2, this.weave, { sealed: v.sealed, seal }), metal = m => ({ metalnessMap: m, roughnessMap: m, metalness: 1, roughness: 1, envMapIntensity: 1.35 });
    const orm = c => picture(c, { srgb: false }), spineM = std({ map: picture(sp.map), ...(sp.gold ? metal(orm(sp.gold)) : {}) });
    let coverM = clothM, backM = clothM;
    if (!v.sealed) {
      const pic = this.pictures[v.key], img = pic ? await this.load(pic).catch(() => null) : null, f = drawFront(v, w, img), bk = drawBack(v, this.weave, seal);
      coverM = std({ map: picture(f.map), ...metal(orm(f.gold)) }); backM = std({ map: picture(bk.map), ...metal(orm(bk.gold)) }); v.picture = pic;
    }
    const body = new Book3D({ thick: v.T, rtl: this.rtl, materials: { cloth: clothM, inside }, cover: coverM, spine: spineM, back: backM, grain: this.grain, edge: this.edgeM });
    const b = { v, body, spread: 0, coverM }; if (!v.sealed) b.cover = () => { const c = drawFront(v, w, b.img); const u = c.map.toDataURL('image/jpeg', 0.92); return u; }; b.img = null; if (!v.sealed && v.picture) b.img = await this.load(v.picture).catch(() => null); return b;
  }
  /** Another picture for the cover of a month. */
  async recover(key) {
    const b = this.books.find(b => b.v.key === key); if (!b || b.v.sealed) return; const v = b.v, pic = this.pictures[key]; b.img = pic ? await this.load(pic).catch(() => null) : null; v.picture = b.img ? pic : null; const f = drawFront(v, this.words, b.img), m = b.coverM, old = [m.map, m.metalnessMap];
    m.map = picture(f.map); m.metalnessMap = m.roughnessMap = picture(f.gold, { srgb: false }); m.needsUpdate = true; for (const t of old) t && t.dispose(); if (b.bound) { b.bound.picture = v.picture; } this.stage.stale = true; this.stage.wake(1);
  }

  /** A book in its place on the shelf. */
  stand(b) { const g = b.body.group; g.rotation.set(0, Math.PI / 2 * this.m, 0); g.position.set(b.x, FLOOR + CH / 2, FRONT); g.scale.setScalar(1); b.lean = 0; }

  /** Things that stand beside the books: what he has won, and a few that belong to every desk. */
  async trinkets(w, P) {
    const won = [...new Set((this.data.awards || []).slice().sort((a, b) => b.at - a.at).map(a => a.icon))].filter(i => !['flame', 'lightning', 'sun', 'moon', 'peak', 'target'].includes(i)), l = [...new Set([...won.slice(0, 5), 'skull', 'hourglass', 'microscope', 'telescope', 'teddy', 'candle'])].slice(0, 6), free = SHELF.w / 2 - w / 2 - 0.35, d = dice('things');
    const at = []; for (const s of [-1, 1]) { const n = 3; let x = w / 2 + 0.62; for (let i = 0; i < n; i++) { if (x + 0.42 > SHELF.w / 2 - 0.1) break; at.push([s * x, i]); x += 0.98 + d() * 0.10; } }
    at.sort((a, b) => a[1] - b[1]); this.things = [];
    for (const [i, [x]] of at.entries()) {
      const name = l[i]; if (!name) break; const img = await P.art(name); if (!img) continue; const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d'), k = 500 / Math.max(img.width, img.height); g.imageSmoothingQuality = 'high'; g.drawImage(img, 256 - img.width * k / 2, 506 - img.height * k, img.width * k, img.height * k);
      const size = [1.10, 0.96, 1.04, 0.90, 1.0, 0.94][i % 6], t = picture(c), m = new THREE.MeshStandardMaterial({ map: t, transparent: true, alphaTest: 0.35, roughness: 0.8, envMapIntensity: 0.7, side: THREE.DoubleSide }), q = new THREE.Mesh(new THREE.PlaneGeometry(size, size), m); q.position.set(x, FLOOR + size / 2 - 0.012 * size, FRONT - 0.30 + d() * 0.16); q.castShadow = true; q.rotation.y = -Math.sign(x) * 0.10; this.stage.back.add(q); this.things.push(q);
      const sh = new THREE.Mesh(new THREE.PlaneGeometry(size * 1.05, size * 0.42), new THREE.MeshBasicMaterial({ color: '#000', alphaMap: this.room.soft, transparent: true, opacity: 0.62, depthWrite: false })); sh.rotation.x = -Math.PI / 2; sh.position.set(x, FLOOR + 0.004, q.position.z); this.stage.back.add(sh);
    }
  }

  /** Dust in the light of the lamps. */
  dust() {
    const n = 110, p = new Float32Array(n * 3), k = new Float32Array(n), d = dice('dust'); for (let i = 0; i < n; i++) { p[i * 3] = (d() - 0.5) * 10; p[i * 3 + 1] = (d() - 0.5) * 6.4; p[i * 3 + 2] = 1.4 + d() * 5; k[i] = d() * 7; }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('k', new THREE.BufferAttribute(k, 1));
    this.dustM = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 }, map: { value: this.room.soft }, s: { value: 1 } }, vertexShader: `attribute float k; uniform float t,s; varying float a; void main(){ vec3 q=position; q.x+=sin(t*.11+k*3.)*.5; q.y+=mod(position.y+t*.045+k,6.4)-3.2-position.y; q.z+=cos(t*.09+k*2.)*.4; vec4 m=modelViewMatrix*vec4(q,1.); a=(.35+.65*pow(.5+.5*sin(t*.6+k*9.),2.))*smoothstep(3.2,1.8,abs(q.y)); gl_PointSize=s*(5.+6.*fract(k*5.))/-m.z; gl_Position=projectionMatrix*m; }`, fragmentShader: `uniform sampler2D map; varying float a; void main(){ gl_FragColor=vec4(vec3(1.,.78,.48)*.55,texture2D(map,gl_PointCoord).r*a*.42); }` });
    const o = new THREE.Points(g, this.dustM); o.frustumCulled = false; this.stage.back.add(o);
    // and the puff when a book is pulled from between the others
    const m = 70, q = new Float32Array(m * 3), v = new Float32Array(m * 3); for (let i = 0; i < m; i++) { q[i * 3] = (d() - 0.5) * 0.44; q[i * 3 + 1] = d() * 0.1; q[i * 3 + 2] = -d() * 1.2; v[i * 3] = (d() - 0.5) * 1.1; v[i * 3 + 1] = 0.25 + d() * 0.95; v[i * 3 + 2] = 0.2 + d() * 1.5; }
    const e = new THREE.BufferGeometry(); e.setAttribute('position', new THREE.BufferAttribute(q, 3)); e.setAttribute('v', new THREE.BufferAttribute(v, 3));
    this.puffM = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: { t: { value: 0 }, map: { value: this.room.soft }, s: { value: 1 } }, vertexShader: `attribute vec3 v; uniform float t,s; varying float a; void main(){ float u=1.-exp(-t*2.6); vec3 q=position+v*u*.62; q.y-=t*t*.05; vec4 m=modelViewMatrix*vec4(q,1.); a=(1.-smoothstep(.25,1.7,t))*smoothstep(0.,.08,t); gl_PointSize=s*(46.+90.*u*fract(v.x*7.+v.y*3.))/-m.z; gl_Position=projectionMatrix*m; }`, fragmentShader: `uniform sampler2D map; varying float a; void main(){ gl_FragColor=vec4(vec3(.86,.70,.50),texture2D(map,gl_PointCoord).r*a*.20); }` });
    this.puff = new THREE.Points(e, this.puffM); this.puff.frustumCulled = false; this.puff.visible = false; this.stage.front.add(this.puff);
  }

  /** Where the camera stands, for the shelf and for the book. */
  frame(first) {
    const s = this.stage, d = s.far(Math.min(10.3, 7.7 * Math.max(0.9, s.w / s.h)), 6.0); this.home = Math.max(9, d);
    if (s.w / s.h < 1) this.home = s.far(6.9, 7); this.scale = s.h * s.renderer.getPixelRatio() / (2 * Math.tan(s.camera.fov * Math.PI / 360)); if (this.dustM) { this.dustM.uniforms.s.value = this.scale * 0.0022; this.puffM.uniforms.s.value = this.scale * 0.0022; }
    this.eye = this.eye || { z: this.home + 1.05, k: 0 }; if (!first && this.state === 'shelf') this.eye.z = this.home + 1.05;
    this.closedZ = s.far(CW * 1.30, CH * 1.42); this.openZ = s.far(PW * 2 * (s.w > s.h ? 1.09 : 1.045), PH * 1.20); this.place(); if (this.b && this.state !== 'busy') this.pose(this.b);
    s.stale = true; s.wake();
  }
  place() { const c = this.stage.camera; c.position.set(this.look.x * 0.55, this.look.y * 0.35, this.eye.z); c.rotation.set(0, 0, 0); c.lookAt(this.look.x * 0.10, this.look.y * 0.08, 0); this.stage.stale = true; }

  /** The first look: from far away, while the lamps come on one after the other. */
  async enter(quick) {
    const s = this.stage, r = this.room, k = [r.key, ...r.lamps, ...r.sides], v = k.map(l => l.intensity), z = this.home + 1.05;
    if (quick || this.calm) { this.eye.z = z; this.place(); this.state = 'shelf'; this.tell({ t: 'state', state: 'shelf', at: this.where() }); s.wake(1); return; }
    k.forEach(l => l.intensity = 0); this.eye.z = z + 7; this.place(); s.back.environmentIntensity = 0.10;
    const order = [2, 3, 1, 4, 5]; order.forEach((i, n) => s.tween(0.55, q => { k[i].intensity = v[i] * (q < 0.35 ? q * 2.2 : q < 0.5 ? 0.45 : q); s.stale = true; }, ease.line, 0.25 + n * 0.16)); s.tween(1.5, q => { k[0].intensity = v[0] * q; s.back.environmentIntensity = 0.10 + 0.90 * q; s.stale = true; }, ease.soft, 0.55);
    await s.tween(2.7, q => { this.eye.z = z + 7 * (1 - q); this.place(); }, ease.out); this.state = 'shelf'; this.tell({ t: 'state', state: 'shelf', at: this.where() });
  }
  /** Where the newest book stands, as parts of the screen. */
  where() { const b = this.books.filter(b => !b.v.sealed).at(-1); if (!b) return [0, 0]; const c = this.stage.camera; c.updateMatrixWorld(); const p = new THREE.Vector3(b.x, FLOOR + CH / 2, FRONT + 0.1).project(c); return [(p.x + 1) / 2, (1 - p.y) / 2]; }

  idle(dt, t) {
    this.clock = (this.clock || 0) + dt; this.quiet = (this.quiet || 0) + dt; this.dustM.uniforms.t.value = this.clock; if (this.puff.visible) { this.puffM.uniforms.t.value += dt; if (this.puffM.uniforms.t.value > 1.8) this.puff.visible = false; }
    const s = this.stage, u = this.look, g = this.goal || (this.goal = { x: 0, y: 0 }); let busy = false;
    if (this.state === 'shelf' || (this.state === 'busy' && s.focus < 1)) {
      const k = 1 - Math.exp(-dt * 5); if (Math.abs(g.x - u.x) + Math.abs(g.y - u.y) > 1e-4) { u.x += (g.x - u.x) * k; u.y += (g.y - u.y) * k; if (this.state === 'shelf') this.place(); busy = true; }
      // a lamp is never quite still
      const f = 1 + 0.018 * Math.sin(this.clock * 7.3) + 0.014 * Math.sin(this.clock * 11.9 + 1.3); if (this.state === 'shelf') this.room.lamps[1].intensity = 15 * f; s.stale = true; busy = busy || this.quiet < 25;
    }
    if (this.b && this.state === 'closed') { const b = this.b, k = 1 - Math.exp(-dt * 7); if (!this.held) { b.turn.x += (0 - b.turn.x) * k; b.turn.y += (0 - b.turn.y) * k; } const w = this.calm ? 0 : Math.max(0, 1 - Math.max(0, this.quiet - 14) / 4); b.bob = Math.sin(this.clock * 1.25) * 0.022 * w; b.sway = Math.sin(this.clock * 0.8) * 0.055 * w; this.pose(b); busy = busy || w > 0 || Math.abs(b.turn.x) + Math.abs(b.turn.y) > 1e-3; }
    s.live = s.focus < 1; return busy;
  }

  // MARK: taking a book

  /** The place of the book in front of him, closed or open. */
  pose(b) {
    const o = b.body.open, g = b.body.group, m = this.m, k = smooth(o), z = this.eye.z - lerp(this.closedZ, this.openZ, k) / this.zoomed() - Math.sin(Math.PI * o) * 0.85; const t = b.turn || { x: 0, y: 0 };
    g.position.set((-CW / 2 * (1 - k) + -b.body.gutter * k) * m + this.pan.x, (b.bob || 0) * (1 - k) + this.pan.y, z); g.rotation.set(t.x - 0.02 * k, t.y + (b.sway || 0) * (1 - k), 0);
    // it turns around its middle, not around its back
    const a = g.rotation.y, half = CW / 2 * (1 - k) * m; g.position.x += half - half * Math.cos(a); g.position.z += half * Math.sin(a); this.stage.wake();
  }
  zoomed() { return this.zoom; }

  async take(b) {
    if (this.state !== 'shelf') return;
    if (b.v.sealed) return this.refuse(b);
    const s = this.stage, g = b.body.group, m = this.m; this.state = 'busy'; this.b = b; b.turn = { x: 0, y: 0 }; b.bob = b.sway = 0; this.quiet = 0; this.tell({ t: 'state', state: 'taking', key: b.v.key }); this.tell({ t: 'sound', n: 'pull' });
    if (!b.pages) { b.bound = bind(this.data, b.v, { load: this.load, picture: b.v.picture, scenes: this.scenes }); b.pages = new Pages(b.bound, this.pageScale || 2, Math.min(16, s.renderer.capabilities.getMaxAnisotropy())); }
    b.pages.gone = false; this.ready(b, 0);
    // it goes over to the front of the stage, exactly where it stood
    s.back.remove(g); s.front.add(g); s.front.userData.shown = true; s.shade = true; s.stale = true; s.hand.intensity = 0.35; s.fill.intensity = 0.32; const top = FLOOR + CH; this.puff.position.set(b.x, top, FRONT); this.puffM.uniforms.t.value = 0; this.puff.visible = true;
    const i = this.books.indexOf(b), near = [[this.books[i - 1], 1], [this.books[i + 1], -1]].filter(x => x[0]); for (const [n, d] of near) s.tween(0.9, q => { const a = 0.055 * Math.sin(Math.PI * q) * d * m; n.body.group.rotation.z = -a; n.body.group.position.x = n.x + a * CH / 2; s.stale = true; s.shade = true; }, ease.soft, 0.35);
    const from = { y: FLOOR + CH / 2, z: FRONT }, out = FRONT + 2.35, zEnd = this.eye.z - this.closedZ; const time = this.calm ? 0.9 : 2.15;
    s.tween(time * 0.8, q => { s.focus = q; s.dim = 1 - 0.46 * q; }, ease.soft, time * 0.2);
    await s.tween(time, (_, t) => {
      // first the head tips forward, then it slides out, then it comes over and shows its face
      const tip = smooth(t / 0.17) * (1 - smooth((t - 0.20) / 0.22)), slide = ease.inOut(clamp((t - 0.10) / 0.34)), fly = ease.inOut(clamp((t - 0.36) / 0.64)), a = tip * 0.235;
      const x1 = b.x, y1 = from.y - CH / 2 + Math.cos(a) * CH / 2 + slide * 0.10, z1 = lerp(from.z, out, slide) + Math.sin(a) * CH / 2;
      const turn = (Math.PI / 2) * (1 - fly) - Math.sin(Math.PI * fly) * 0.16 - Math.sin(Math.PI * clamp((fly - 0.72) / 0.28)) * 0.05, cx = lerp(x1, 0, fly) + Math.sin(Math.PI * fly) * 0.42 * (b.x >= 0 ? 1 : -1), cy = lerp(y1, 0, fly) + Math.sin(Math.PI * fly) * 0.40, cz = lerp(z1, zEnd, fly), half = CW / 2;
      // its middle travels; the group hangs on its back
      const w = smooth(fly * 1.4); g.rotation.set(a - Math.sin(Math.PI * fly) * 0.10, turn * m, Math.sin(Math.PI * fly) * 0.05 * m); g.position.set(cx - Math.cos(turn) * half * m * w, cy, cz + Math.sin(turn) * half * w);
      s.hand.intensity = lerp(0.35, 2.1, fly); s.fill.intensity = lerp(0.32, 0.75, fly); this.clock = 0;
    }, ease.line);
    b.bob = b.sway = 0; this.pose(b); this.state = 'closed'; this.quiet = 0; this.tell({ t: 'state', state: 'closed', key: b.v.key, name: b.v.name, month: b.v.month }); s.wake(1);
  }
  /** A month that has not begun: it comes a little way, and goes back. */
  async refuse(b) { const s = this.stage, g = b.body.group; this.state = 'busy'; this.tell({ t: 'later', key: b.v.key, start: +b.v.start }); this.tell({ t: 'sound', n: 'tap' }); await s.tween(0.62, q => { const a = Math.sin(Math.PI * q) * 0.12; g.rotation.x = a; g.position.set(b.x, FLOOR + Math.cos(a) * CH / 2, FRONT + Math.sin(a) * CH / 2 + a * 0.6); s.stale = s.shade = true; }, ease.soft); this.stand(b); this.state = 'shelf'; }

  async putBack() {
    const b = this.b; if (!b || this.state === 'busy') return; const s = this.stage, g = b.body.group, m = this.m;
    if (b.body.open > 0) await this.shut(); this.state = 'busy'; this.quiet = 0; this.tell({ t: 'state', state: 'returning' });
    const p0 = g.position.clone(), r0 = g.rotation.clone(), out = FRONT + 2.35, time = this.calm ? 0.7 : 1.5, half = CW / 2; this.goal = { x: 0, y: 0 };
    const c0 = { x: p0.x + Math.cos(r0.y) * half * m, y: p0.y, z: p0.z - Math.sin(r0.y) * half * m };
    s.tween(time * 0.8, q => { s.focus = 1 - q; s.dim = 0.54 + 0.46 * q; s.stale = true; }, ease.soft, time * 0.05); s.tween(time * 0.2, () => {}, ease.line, time * 0.62).then(() => this.tell({ t: 'sound', n: 'shelve' }));
    await s.tween(time, (_, t) => { const fly = ease.inOut(clamp(t / 0.62)), slide = ease.out(clamp((t - 0.58) / 0.42)), turn = lerp(r0.y * m, Math.PI / 2, fly), w = 1 - smooth((fly - 0.3) / 0.7), cx = lerp(c0.x, b.x, fly) + Math.sin(Math.PI * fly) * 0.3 * (b.x >= 0 ? 1 : -1), cy = lerp(c0.y, FLOOR + CH / 2 + 0.10, fly) + Math.sin(Math.PI * fly) * 0.30 - slide * 0.10, cz = lerp(lerp(c0.z, out, fly), FRONT, slide); g.rotation.set(r0.x * (1 - fly), turn * m, 0); g.position.set(cx - Math.cos(turn) * half * m * w, cy, cz + Math.sin(turn) * half * w); s.hand.intensity = lerp(2.1, 0.35, fly); s.fill.intensity = lerp(0.75, 0.32, fly); }, ease.line);
    s.front.remove(g); s.back.add(g); this.stand(b); s.front.userData.shown = false; s.shade = s.stale = true; b.body.blank(); b.on = {}; b.pages.close(); b.pages = null; b.bound = null; b.printed = null; this.b = null; this.state = 'shelf'; s.wake(1); this.tell({ t: 'state', state: 'shelf' });
  }

  // MARK: opening it, and turning its pages

  /** Has the pictures of these two pages, and of their neighbours, drawn. */
  ready(b, k) {
    const p = b.pages, i = k * 2; p.ask(i, i + 1, i + 2, i + 3, i - 1, i - 2, i + 4, i + 5);
    this.line(b);
  }
  /** The first page is pasted to the inside of the cover. */
  line(b) {
    if (b.lined) return; b.lined = true; const S = 1.1, w = Math.round(CW / PW * W * S), h = Math.round(CH / PH * H * S), c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'); g.fillStyle = b.v.cloth; g.fillRect(0, 0, w, h);
    const o = document.createElement('canvas'); o.width = W * S; o.height = H * S; const q = o.getContext('2d'); q.scale(S, S);
    b.bound.pages[0].draw(q, this.rtl ? 'r' : 'l').then(() => { const m = (h - H * S) / 2; g.drawImage(o, this.rtl ? 0 : w - W * S, m); const u = b.body.lining.uniforms; u.map.value = picture(c); u.has.value = 1; this.stage.wake(); });
  }
  /** Prints page `i` on a side of the book, now or as soon as it is drawn. */
  show(b, s, i) { b.on = b.on || {}; b.on[s] = i; const t = b.pages.get(i, x => { if (b.on[s] === i) { b.body.print(s, x); this.stage.wake(); } }); b.body.print(s, t); this.stage.wake(); }
  sheetFace(b, l, front, back) { const put = (m, i) => { if (i === null) return; const u = m.material.uniforms, set = t => { u.map.value = t; u.has.value = t ? 1 : 0; this.stage.wake(); }; const t = b.pages.get(i, x => { if (l.live && l[m === l.a ? 'fi' : 'bi'] === i) set(x); }); set(t); }; l.fi = front; l.bi = back; put(l.a, front); put(l.b, back); }
  get last() { return this.b.bound.spreads - 1; }
  part(b, k) { return clamp(k / this.last); }

  /** Opens the cover so far; 1 is flat. */
  crack(o) { const b = this.b; b.body.open = o; b.body.left = this.part(b, b.spread); b.body.shape(); this.pose(b); }
  async unfold(from = this.b.body.open) {
    const b = this.b, s = this.stage; if (this.state === 'busy') return; this.state = 'busy'; b.spread = 0; this.show(b, 'L', 0); this.show(b, 'R', 1); if (from < 0.25) this.tell({ t: 'sound', n: 'open' }); const t0 = { ...b.turn }, bob = b.bob, sway = b.sway;
    await s.tween((this.calm ? 0.5 : 1.25) * (1 - from * 0.6), q => { b.turn.x = t0.x * (1 - q); b.turn.y = t0.y * (1 - q); b.bob = bob * (1 - q); b.sway = sway * (1 - q); this.crack(lerp(from, 1, q)); }, from > 0.05 ? ease.out : ease.inOut); this.state = 'open'; this.turned();
  }
  async fold(from = this.b.body.open) { const s = this.stage; this.state = 'busy'; this.tell({ t: 'sound', n: 'close' }); this.setZoom(1); await s.tween((this.calm ? 0.4 : 0.9) * Math.max(0.3, from), q => this.crack(from * (1 - q)), ease.inOut); this.state = 'closed'; this.quiet = 0; this.tell({ t: 'state', state: 'closed', key: this.b.v.key, name: this.b.v.name, month: this.b.v.month }); }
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

  // MARK: the finger

  at(e) { return { x: e.clientX - this.stage.el.getBoundingClientRect().left, y: e.clientY - this.stage.el.getBoundingClientRect().top }; }
  /** A place on the screen, in the plane of the open book: units from its middle. */
  spot(p) { const s = this.stage, z = this.openZ / this.zoom, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * z; return { x: (p.x / s.w - 0.5) * v * s.w / s.h - this.pan.x, y: (0.5 - p.y / s.h) * v - this.pan.y }; }
  hit(p) { const s = this.stage, r = this.ray || (this.ray = new THREE.Raycaster()); r.setFromCamera(new THREE.Vector2(p.x / s.w * 2 - 1, 1 - p.y / s.h * 2), s.camera); const box = new THREE.Box3(), q = new THREE.Vector3(); let best = null, near = 1e9; for (const b of this.books) { if (b === this.b) continue; box.min.set(b.x - b.v.wide / 2, FLOOR - 0.05, FRONT - CW); box.max.set(b.x + b.v.wide / 2, FLOOR + CH + 0.05, FRONT + 0.14); if (r.ray.intersectBox(box, q)) { const d = q.distanceTo(r.ray.origin); if (d < near) { near = d; best = b; } } } return best; }

  down(e) {
    this.stage.renderer.domElement.setPointerCapture?.(e.pointerId); const p = this.at(e); this.fingers = this.fingers || new Map(); this.fingers.set(e.pointerId, p); this.quiet = 0; this.stage.wake(1);
    if (this.fingers.size === 2 && this.state === 'open') { if (this.leaf) { const l = this.leaf; this.leaf = null; this.land(l, l.dir > 0 ? 0 : 1); } const [a, b] = [...this.fingers.values()]; this.pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), z: this.zoom, c: this.spot({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }) }; this.held = null; return; }
    this.held = { ...p, x0: p.x, y0: p.y, t: performance.now(), v: 0, lx: p.x, lt: performance.now(), mode: null };
  }
  move(e) {
    const p = this.at(e); if (this.fingers && this.fingers.has(e.pointerId)) this.fingers.set(e.pointerId, p);
    if (this.pinch && this.fingers.size === 2) { const [a, b] = [...this.fingers.values()], d = Math.hypot(a.x - b.x, a.y - b.y), m = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }; this.setZoom(clamp(this.pinch.z * d / this.pinch.d, 1, 3), this.pinch.c, m); return; }
    const h = this.held, s = this.stage; if (!h) { if (this.state === 'shelf' && e.pointerType === 'mouse') { this.goal = { x: (p.x / s.w - 0.5) * 1.6, y: (0.5 - p.y / s.h) * 1.2 }; this.quiet = Math.min(this.quiet, 20); s.wake(0.5); s.renderer.domElement.style.cursor = this.hit(p) ? 'pointer' : 'default'; } return; }
    const now = performance.now(), dx = p.x - h.x0, dy = p.y - h.y0; if (now > h.lt) { h.v = h.v * 0.6 + (p.x - h.lx) / (now - h.lt) * 0.4; h.lx = p.x; h.lt = now; } this.quiet = 0;
    const m = this.m;
    if (this.state === 'shelf') { this.goal = { x: clamp(-dx / s.w * 4, -2.4, 2.4), y: clamp(dy / s.h * 2.4, -1, 1) }; if (Math.hypot(dx, dy) > 12) h.mode = 'look'; s.wake(0.5); return; }
    if (this.state === 'closed') {
      if (!h.mode && Math.hypot(dx, dy) > 9) { h.mode = Math.abs(dx) > Math.abs(dy) * 0.8 && dx * m < 0 && this.onCover(h) ? 'open' : 'turn'; if (h.mode === 'open') { const b = this.b; b.spread = 0; this.show(b, 'L', 0); this.show(b, 'R', 1); this.tell({ t: 'sound', n: 'open' }); } }
      if (h.mode === 'open') { const b = this.b, wide = s.h / this.closedZ / (2 * Math.tan(s.camera.fov * Math.PI / 360)) * CW * 1.55; b.turn.x *= 0.8; b.turn.y *= 0.8; b.bob *= 0.8; b.sway *= 0.8; this.crack(clamp(-dx * m / wide, 0, 0.98)); } else if (h.mode === 'turn') { const b = this.b; b.turn.y = clamp(dx * 0.0075, -Math.PI, Math.PI); b.turn.x = clamp(dy * 0.004, -0.7, 0.7); this.pose(b); }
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
    if (this.fingers) this.fingers.delete(e.pointerId); if (this.pinch) { if (!this.fingers.size) { this.pinch = null; if (this.zoom < 1.06) this.setZoom(1); } this.held = null; return; }
    const h = this.held; this.held = null; if (!h) return; const p = this.at(e), tap = !h.mode && performance.now() - h.t < 450, m = this.m, s = this.stage; s.wake(1); this.quiet = 0;
    if (this.state === 'shelf') { this.goal = { x: 0, y: 0 }; if (tap) { const b = this.hit(p); if (b) this.take(b); } return; }
    if (this.state === 'closed') { const b = this.b; if (h.mode === 'open') { const go = b.body.open > 0.30 || -h.v * m > 0.45; go ? this.unfold(b.body.open) : this.fold(b.body.open); } else if (tap) this.onCover(p) ? this.unfold(0) : this.putBack(); return; }
    if (this.state !== 'open') return;
    if (h.mode === 'fold') { const o = this.b.body.open; if (o < 0.72 || h.v * m > 0.5) this.fold(o); else this.unfold(o); return; }
    if (h.mode === 'leaf' && this.leaf) { const l = this.leaf, v = -h.v * m, q = h.p ?? l.p; this.leaf = null; const to = Math.abs(v) > 0.35 ? (v > 0 ? 1 : 0) : q > 0.5 ? 1 : 0; if ((l.dir > 0) === (to === 1)) this.tell({ t: 'sound', n: 'flip' }); this.land(l, to, 1 + Math.min(1, Math.abs(v))); return; }
    if (tap) {
      const q = this.spot(p), now = performance.now(), twice = this.lastTap && now - this.lastTap.t < 320 && Math.hypot(p.x - this.lastTap.x, p.y - this.lastTap.y) < 40; clearTimeout(this.tapTimer);
      if (twice) { this.lastTap = null; const z0 = this.zoom, to = z0 > 1.05 ? 1 : 1.85, c = this.spot(p); s.tween(0.38, k => this.setZoom(lerp(z0, to, k), to > 1 ? c : null, to > 1 ? p : null), ease.inOut); return; }
      this.lastTap = { ...p, t: now }; if (this.zoom > 1.02) return; const x = q.x * m;
      if (Math.abs(q.y) > PH / 2 + 0.03 || Math.abs(q.x) > PW + 0.05) { this.tapTimer = setTimeout(() => this.tell({ t: 'outside' }), 330); return; }
      const link = this.link(q); if (link) { link(); return; } if (Math.abs(x) > PW * 0.52) this.tapTimer = setTimeout(() => this.turn(x > 0 ? 1 : -1, clamp(q.y / (PH / 2), -1, 1) * 0.7), 230);
    }
  }
  /** Is this place on the closed cover? */
  onCover(p) { const s = this.stage, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.closedZ, x = (p.x / s.w - 0.5) * v * s.w / s.h, y = (0.5 - p.y / s.h) * v; return Math.abs(x) < CW / 2 + 0.05 && Math.abs(y) < CH / 2 + 0.05; }
  /** The lines of the contents lead to their chapters. */
  link(q) { const b = this.b, i = b.spread * 2, B = b.bound; if (!B.pages[i] || B.pages[i].id !== 'contents' || q.x * this.m > 0 || !B.rows) return null; const y = (1 - (q.y / PH + 0.5)) * H, r = B.rows.find(r => y >= r.y && y < r.y + r.h); return r ? () => this.jump(r.to / 2) : null; }

  setZoom(z, c = null, p = null) { this.zoom = z; document.body.classList.toggle('near', z > 1.02); if (z <= 1.001) this.pan = { x: 0, y: 0 }; else if (c && p) { const s = this.stage, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.openZ / z; this.movePan((p.x / s.w - 0.5) * v * s.w / s.h - c.x, (0.5 - p.y / s.h) * v - c.y); return; } if (this.b) this.pose(this.b); }
  movePan(x, y) { const s = this.stage, v = 2 * Math.tan(s.camera.fov * Math.PI / 360) * this.openZ / this.zoom, ax = Math.max(0, PW + 0.08 - v * s.w / s.h / 2), ay = Math.max(0, PH / 2 + 0.08 - v / 2); this.pan = { x: clamp(x, -ax, ax), y: clamp(y, -ay, ay) }; if (this.b) this.pose(this.b); }
  wheel(e) { e.preventDefault(); if (this.state !== 'open') return; if (e.ctrlKey) { const p = this.at(e); this.setZoom(clamp(this.zoom * Math.exp(-e.deltaY * 0.01), 1, 3), this.spot(p), p); return; } if (this.zoom > 1.02) { const k = 0.0022 / this.zoom; this.movePan(this.pan.x - e.deltaX * k, this.pan.y + e.deltaY * k); return; } const now = performance.now(); if (now - (this.wheeled || 0) > 420 && Math.abs(e.deltaY) + Math.abs(e.deltaX) > 12) { this.wheeled = now; this.turn((e.deltaY + e.deltaX * this.m) > 0 ? 1 : -1); } }
  key(k) { if (this.state === 'open') { if (k === 'ArrowRight' || k === 'ArrowLeft') this.turn((k === 'ArrowRight') === (this.m > 0) ? 1 : -1); else if (k === 'Home') this.jump(0); else if (k === 'End') this.jump(this.last); else if (k === 'Escape') this.shut(); } else if (this.state === 'closed') { if (k === 'Enter' || k === ' ' || k === 'ArrowRight' || k === 'ArrowLeft') this.unfold(0); else if (k === 'Escape') this.putBack(); } }
}

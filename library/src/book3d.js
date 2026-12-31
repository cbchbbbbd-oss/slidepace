// A book you can hold: boards, a rounded back, a block of pages, and sheets that bend when they are turned.
import * as THREE from 'three';
import { CW, CH } from './covers.js';

export const PW = 1.5, PH = 2.0, BOARD = 0.034;
const SEG = 44, ROWS = 14;

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const smooth = x => { x = clamp(x); return x * x * (3 - 2 * x); };

/** For surfaces whose normals are set by hand: they stay as they are, from whichever side they are seen. */
export function byHand(m) { m.side = THREE.DoubleSide; m.onBeforeCompile = s => { s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', THREE.ShaderChunk.normal_fragment_begin.replace('gl_FrontFacing ? 1.0 : - 1.0', '1.0')); }; return m; }

/** A grid whose corners are moved by hand. */
function sheet(nx, ny) {
  const g = new THREE.BufferGeometry(), n = (nx + 1) * (ny + 1), uv = new Float32Array(n * 2), idx = [];
  for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) { const k = j * (nx + 1) + i; uv[k * 2] = i / nx; uv[k * 2 + 1] = j / ny; if (i < nx && j < ny) idx.push(k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1); }
  g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 3), 3)); g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(n * 3), 3)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); g.setIndex(idx); g.nx = nx; g.ny = ny;
  return g;
}

/** What drifts down over the pages of the month that is read, the same for every sheet: the painted leaves or flakes, the time, and how they fall (how much they tumble, how fast, how far they sway). */
export const FALL = { leaves: { value: null }, tick: { value: 0 }, amount: { value: 0 }, way: { value: new THREE.Vector3(1, 1, 1) } };

/** Paper in lamplight: the light falls from the upper left, the fold lies in the shade, and a sheet held against the lamp glows. */
export function paper({ back = false } = {}) {
  return new THREE.ShaderMaterial({
    side: back ? THREE.BackSide : THREE.FrontSide,
    uniforms: { map: { value: null }, has: { value: 0 }, tone: { value: new THREE.Color('#f8efde') }, grain: { value: null }, side: { value: 1 }, flip: { value: 0 }, swap: { value: 0 }, fold: { value: 1 }, lift: { value: 0 }, shadeAt: { value: 9 }, shade: { value: 0 }, warm: { value: 1 }, dim: { value: 1 }, leaves: FALL.leaves, tick: FALL.tick, amount: FALL.amount, way: FALL.way, falls: { value: 0 }, half_: { value: 0 } },
    vertexShader: `varying vec2 vUv; varying vec3 vN; varying float vX; void main(){ vUv=uv; vN=normalize(mat3(modelMatrix)*normal); vX=position.x; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0); }`,
    fragmentShader: `
      uniform sampler2D map, grain; uniform float has, side, flip, swap, fold, lift, shadeAt, shade, warm, dim; uniform vec3 tone; varying vec2 vUv; varying vec3 vN; varying float vX;
      uniform sampler2D leaves; uniform float tick, amount, falls, half_; uniform vec3 way;
      // printed like the pictures, under the words: over both pages, from one to the other, and fainter where there is something to read
      vec3 drift(vec3 c, vec2 q){
        vec2 p = vec2(q.x + half_, q.y * 1.3333), gx = dFdx(p), gy = dFdy(p); float read = smoothstep(.05, .13, q.x) * smoothstep(.96, .88, q.x) * smoothstep(.06, .12, q.y) * smoothstep(.95, .88, q.y), k = falls * amount * mix(.95, .5, read);
        for (int i = 0; i < 15; i++) {
          float f = float(i); vec4 h = fract(sin(vec4(f * 12.9 + 1.3, f * 78.2 + 2.7, f * 37.7 + 4.1, f * 93.9 + .6)) * 43758.5453);
          float run = h.y + f / 15. + tick * way.y * (.017 + .012 * h.x), n = floor(run), y = 1.50 - (run - n) * 1.68, size = .078 + .062 * h.w;
          float x = fract(h.z + n * .618) * 2. + way.z * .075 * sin(tick * (.32 + .3 * h.w) + f * 2.4); vec2 d = p - vec2(x, y); if (dot(d, d) > size * size * .55) continue;
          float a = h.x * 6.283 + tick * (h.w - .5) * .5 * way.x + .45 * way.z * sin(tick * (.32 + .3 * h.w) + f * 2.4 + 1.2), co = cos(a), si = sin(a); d = mat2(co, si, -si, co) * d / size; d.y /= mix(1., .42 + .58 * abs(cos(tick * (.35 + .3 * h.z) + f)), way.x); d += .5;
          if (d.x < 0. || d.y < 0. || d.x > 1. || d.y > 1.) continue; float cell = mod(f * 4. + n * 5., 9.);
          vec4 t = texture2DGradEXT(leaves, (vec2(mod(cell, 3.), floor(cell / 3. + .01)) + d) / 3., gx / size / 3., gy / size / 3.); c *= mix(vec3(1.), t.rgb, t.a * k);
        }
        return c;
      }
      void main(){
        vec2 q = vec2(flip > .5 ? 1. - vUv.x : vUv.x, vUv.y);
        vec3 c = mix(tone, texture2D(map, q).rgb, has);
        if (falls * amount > .003) c = drift(c, q);
        vec3 lin = c;
        lin *= mix(vec3(1.), texture2D(grain, vUv * vec2(1.17, 1.56)).rgb, .9);
        vec3 n = normalize(vN.z < 0. ? -vN : vN);
        float d = dot(n, normalize(vec3(-.38, .42, .92)));
        float l = .62 + .46 * clamp(d, 0., 1.);
        // the light that a bent sheet catches
        l += .10 * pow(clamp(dot(n, normalize(vec3(-.55, .30, .8))), 0., 1.), 18.) * (.3 + lift);
        float s = swap > .5 ? 1. - vUv.x : vUv.x;               // 0 at the fold
        float ao = 1. - fold * (.50 * exp(-s * 17.) + .15 * exp(-s * 4.6));
        ao *= 1. - .05 * smoothstep(.9, 1., s);
        // the shadow of the sheet that is being turned
        float x = abs(vX); float thrown = shade * (1. - smoothstep(shadeAt - .10 - shade * .25, shadeAt + .04 + shade * .25, x));
        vec3 light = mix(vec3(1.), vec3(1.035, 1., .945), warm);
        vec3 o = lin * l * ao * light * (1. - thrown * .42);
        // light from behind
        o += lin * vec3(1., .86, .66) * lift * (1. - abs(n.z)) * .16;
        gl_FragColor = vec4(o * dim, 1.);
        #include <colorspace_fragment>
      }`,
  });
}

/** Whether something falls over this page, and whether it is the left or the right one. */
const strewn = (u, t) => { u.falls.value = t?.userData.falls ? 1 : 0; u.half_.value = t?.userData.half ?? 0; };

/** How one side of the open book rises from the fold: heights along the page, by arc length. `T`: thickness of the pile, `d`: 0 closed, 1 open. */
function rest(T, d) {
  const x = new Float32Array(SEG + 1), z = new Float32Array(SEG + 1), a = new Float32Array(SEG + 1), ds = PW / SEG, lam = 0.10 + T * 0.42, dip = d * 0.94, fall = Math.min(0.02, T * 0.35), up = q => 0.0022 + T * (1 - dip * Math.exp(-q / lam)) + d * (0.006 + fall * 1.2) * Math.sin(Math.min(1, q / PW) * Math.PI) - d * fall * Math.pow(q / PW, 3);
  x[0] = 0; z[0] = up(0);
  for (let i = 1; i <= SEG; i++) { const q = x[i - 1], s = (up(q + 1e-3) - up(q)) / 1e-3, t = Math.atan(s); a[i - 1] = t; x[i] = q + Math.cos(t) * ds; z[i] = up(x[i]); }
  a[SEG] = a[SEG - 1]; return { x, z, a };
}

export class Book3D {
  /**
   * @param o.thick how thick the pages are together, o.rtl whether it opens the other way
   */
  constructor({ thick, rtl, materials, cover, spine, back, grain, edge }) {
    this.T = thick; this.rtl = rtl; this.group = new THREE.Group(); this.inner = new THREE.Group(); this.group.add(this.inner); this.inner.scale.x = 1; this.m = rtl ? -1 : 1;
    this.open = 0; this.left = 0; this.turns = [];
    const board = new THREE.BoxGeometry(CW, CH, BOARD, 1, 1, 1);
    const cloth = materials.cloth;
    // front board: a hinge at the back of the book
    this.hinge = new THREE.Group(); this.inner.add(this.hinge);
    this.lining = paper(); { const u = this.lining.uniforms; u.grain.value = grain; u.swap.value = rtl ? 0 : 1; u.fold.value = 0; u.tone.value = materials.inside.color.clone(); }
    const f = new THREE.Mesh(board, [cloth, cloth, cloth, cloth, cover, this.lining]); f.position.set(CW / 2, 0, BOARD / 2); this.hinge.add(f); this.front = f;
    const bare = paper(); { const u = bare.uniforms; u.grain.value = grain; u.fold.value = 0; u.tone.value = materials.inside.color.clone(); }
    const b = new THREE.Mesh(board, [cloth, cloth, cloth, cloth, bare, back]); b.position.set(CW / 2, 0, -thick / 2 - BOARD / 2); this.inner.add(b); this.rear = b;
    // the rounded back
    this.spineGeo = sheet(18, 1); this.spine = new THREE.Mesh(this.spineGeo, byHand(spine)); this.inner.add(this.spine);
    this.hollow = new THREE.Mesh(new THREE.PlaneGeometry(1, CH), bare); this.inner.add(this.hollow); this.hollow.visible = false;
    for (const o of [f, b, this.spine]) { o.castShadow = o.receiveShadow = true; }
    // the piles left and right: a top that carries the page, and the cut edges around it
    this.pile = {};
    for (const s of ['L', 'R']) {
      const top = new THREE.Mesh(sheet(SEG, 1), paper()), rim = new THREE.Mesh(this.rim(), edge); top.material.uniforms.grain.value = grain; top.material.uniforms.flip.value = (s === 'L') !== !!rtl ? 1 : 0; this.inner.add(top, rim); this.pile[s] = { top, rim, T: 0 };
    }
    this.grain = grain; this.pool = []; this.shape();
  }

  /** The edges of a pile: outer side, head and foot. */
  rim() { const g = new THREE.BufferGeometry(), n = SEG + 1; g.setAttribute('position', new THREE.BufferAttribute(new Float32Array((n * 4 + 4) * 3), 3)); g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array((n * 4 + 4) * 2), 2)); g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array((n * 4 + 4) * 3), 3)); const x = []; for (const k of [0, 1]) for (let i = 0; i < SEG; i++) { const a = (k * 2) * n + i, b = (k * 2 + 1) * n + i; k ? x.push(a, a + 1, b, a + 1, b + 1, b) : x.push(a, b, a + 1, a + 1, b, b + 1); } const o = n * 4; x.push(o, o + 1, o + 2, o + 1, o + 3, o + 2); g.setIndex(x); return g; }

  /** Puts every part where it belongs for how far the book is open and how the pages are divided. */
  shape() {
    const { T, open: o, m } = this, phi = o * Math.PI, d = smooth(o * 1.6 - 0.35);
    // the hinge travels from the front edge of the back to its side
    const gap = T * 0.30, hx = -gap * (1 - Math.cos(phi)) / 2, hz = T / 2 * Math.cos(phi) - (1 - Math.cos(phi)) / 2 * 0.0;
    this.hinge.position.set(hx * m, 0, hz); this.hinge.rotation.y = -phi * m;
    this.front.position.x = CW / 2 * m; this.rear.position.x = CW / 2 * m;
    // the back between the two boards, a bow of cloth
    const p = this.spineGeo.attributes.position, nrm = this.spineGeo.attributes.normal, uv = this.spineGeo.attributes.uv, A = [0, -T / 2 - BOARD], B = [hx + Math.sin(phi) * -BOARD * 0, hz + BOARD * Math.cos(phi)], cx = (A[0] + B[0]) / 2, cz = (A[1] + B[1]) / 2, len = Math.hypot(B[0] - A[0], B[1] - A[1]) || 1e-3, ux = (B[0] - A[0]) / len, uz = (B[1] - A[1]) / len, bow = (0.060 + T * 0.12) * (1 - 0.75 * o), n = this.spineGeo.nx;
    for (let j = 0; j <= 1; j++) for (let i = 0; i <= n; i++) { const t = i / n * 2 - 1, k = j * (n + 1) + i, h = Math.sqrt(Math.max(0, 1 - t * t)), x = cx + ux * t * len / 2 - uz * h * bow, z = cz + uz * t * len / 2 + ux * h * bow; p.setXYZ(k, x * m, (j - 0.5) * CH, z); let nx = -uz * (0.4 + h) + ux * t * 0.9, nz = ux * (0.4 + h) + uz * t * 0.9; const l = Math.hypot(nx, nz); nrm.setXYZ(k, nx / l * m, 0, nz / l); uv.setX(k, this.rtl ? 1 - i / n : i / n); }
    p.needsUpdate = nrm.needsUpdate = uv.needsUpdate = true;
    // the piles
    const zb = -T / 2, l = this.left; this.floor = zb;
    this.place('R', T * (1 - l), d, zb, -gap / 2 * o); this.place('L', Math.max(T * l, 0.0015), d, zb, -gap / 2 * o); this.pile.L.top.visible = this.pile.L.rim.visible = o > 0.999 || l > 0; this.d = d; this.gutter = -gap / 2 * o;
    this.lining.uniforms.fold.value = d * 0.8; this.hollow.visible = o > 0.6; this.hollow.scale.x = gap + 0.06; this.hollow.position.set(-gap / 2 * m, 0, -T / 2 - BOARD * 0.5);
  }
  place(s, T, d, zb, x0) {
    const k = this.pile[s], r = rest(T, d), sg = s === 'R' ? 1 : -1, m = this.m * sg, g = k.top.geometry, p = g.attributes.position, nr = g.attributes.normal, n = SEG + 1; k.T = T; k.rest = r; k.x0 = x0;
    for (let j = 0; j <= 1; j++) for (let i = 0; i < n; i++) { const q = j * n + i; p.setXYZ(q, (x0 + r.x[i] * sg) * this.m, (j - 0.5) * PH, zb + r.z[i]); nr.setXYZ(q, -Math.sin(r.a[i]) * m, 0, Math.cos(r.a[i])); }
    p.needsUpdate = nr.needsUpdate = true; g.computeBoundingSphere(); k.top.material.side = m > 0 ? THREE.FrontSide : THREE.BackSide; k.top.material.uniforms.fold.value = d;
    const e = k.rim.geometry, a = e.attributes.position, u = e.attributes.uv, w = e.attributes.normal, slope = T * 0.10 * d;
    for (const h of [0, 1]) for (let i = 0; i < n; i++) { const y = h ? PH / 2 : -PH / 2, t = (h * 2) * n + i, b = (h * 2 + 1) * n + i, x = x0 + r.x[i] * sg; a.setXYZ(t, x * this.m, y, zb + r.z[i]); a.setXYZ(b, (x + (i / SEG) * slope * sg) * this.m, y, zb); u.setXY(t, i / SEG, r.z[i] * 2.2); u.setXY(b, i / SEG, 0); w.setXYZ(t, 0, h ? 1 : -1, 0); w.setXYZ(b, 0, h ? 1 : -1, 0); }
    const o = n * 4, x = x0 + r.x[SEG] * sg, zt = zb + r.z[SEG]; for (const [i, y] of [[0, -PH / 2], [1, PH / 2]]) { a.setXYZ(o + i, x * this.m, y, zt); a.setXYZ(o + 2 + i, (x + slope * sg) * this.m, y, zb); u.setXY(o + i, i, (zt - zb) * 2.2); u.setXY(o + 2 + i, i, 0); w.setXYZ(o + i, m, 0, 0); w.setXYZ(o + 2 + i, m, 0, 0); }
    a.needsUpdate = u.needsUpdate = w.needsUpdate = true; e.computeBoundingSphere();
  }

  /** What is printed on the two pages that lie open. */
  /** Lets go of every page, before their pictures are given back. */
  blank() { for (const m of [this.pile.L.top, this.pile.R.top, ...[...this.pool, ...this.turns].flatMap(l => [l.a, l.b])]) { m.material.uniforms.map.value = null; m.material.uniforms.has.value = 0; } }
  print(s, tex) { const u = this.pile[s].top.material.uniforms; u.map.value = tex; u.has.value = tex ? 1 : 0; strewn(u, tex); }

  /** The book is gone for good. */
  dispose() { this.group.traverse(o => { if (!o.isMesh) return; o.geometry.dispose(); for (const m of [].concat(o.material)) { for (const k of ['map', 'metalnessMap']) if (m[k] && m[k].isCanvasTexture && m[k] !== this.grain) m[k].dispose(); if (m.isShaderMaterial || m.map) m.dispose(); } }); }

  // MARK: sheets on their way

  leaf() {
    let l = this.pool.pop();
    if (!l) { const g = sheet(SEG, ROWS), a = paper(), b = paper({ back: true }); for (const x of [a, b]) x.uniforms.grain.value = this.grain; a.uniforms.flip.value = this.rtl ? 1 : 0; b.uniforms.flip.value = this.rtl ? 0 : 1; l = { group: new THREE.Group(), geo: g, a: new THREE.Mesh(g, a), b: new THREE.Mesh(g, b) }; l.group.add(l.a, l.b); l.a.frustumCulled = l.b.frustumCulled = false; this.inner.add(l.group); }
    l.live = true; l.group.visible = true; l.p = 0; l.corner = 0; l.bend = 0.8; this.turns.push(l); return l;
  }
  drop(l) { l.live = false; l.group.visible = false; l.a.material.uniforms.map.value = l.b.material.uniforms.map.value = null; this.turns.splice(this.turns.indexOf(l), 1); this.pool.push(l); }
  face(l, front, back) { for (const [m, t] of [[l.a, front], [l.b, back]]) { const u = m.material.uniforms; u.map.value = t; u.has.value = t ? 1 : 0; strewn(u, t); } }

  /** Bends a sheet: p 0 lies right, 1 lies left. `corner`: -1 taken at the foot, 1 at the head. */
  bend(l, p) {
    l.p = p; const R = this.pile.R.rest, L = this.pile.L.rest, g = l.geo, P = g.attributes.position, N = g.attributes.normal, n = SEG + 1, ds = PW / SEG, m = this.m, zb = this.floor, e0 = smooth(p), c = l.bend * 4 * p * (1 - p) * (1 - 1.9 * p), z0 = zb + (R.z[0] * (1 - e0) + L.z[0] * e0) + 0.0016 + 0.006 * Math.sin(Math.PI * p);
    let edge = 0, high = 0;
    for (let j = 0; j <= ROWS; j++) {
      const v = j / ROWS, y = (v - 0.5) * PH, tw = l.corner * 4 * p * (1 - p) * (v - 0.5) * 0.36; let x = this.gutter, z = z0;
      for (let i = 0; i <= SEG; i++) {
        const s = i / SEG, e = smooth(clamp(p + c * (s - 0.42) * 1.25 + tw * s * s)), th = R.a[i] * (1 - e) + (Math.PI - L.a[i]) * e;
        if (i) { x += Math.cos(l.t) * ds; z += Math.sin(l.t) * ds; } l.t = th; const k = j * n + i; P.setXYZ(k, x * m, y, z); N.setXYZ(k, -Math.sin(th) * m, 0, Math.cos(th));
      }
      if (j === (ROWS >> 1)) { edge = x; high = z; }
    }
    P.needsUpdate = N.needsUpdate = true; l.edge = edge; l.high = high;
    const lift = Math.sin(Math.PI * p); l.a.material.side = m > 0 ? THREE.FrontSide : THREE.BackSide; l.b.material.side = m > 0 ? THREE.BackSide : THREE.FrontSide; for (const x of [l.a, l.b]) { x.material.uniforms.lift.value = lift; x.material.uniforms.fold.value = this.d * (1 - 0.5 * lift); }
  }
  /** The shadows the moving sheets throw on what lies below. */
  shadows() {
    let r = 0, l = 0, xr = 0, xl = 0;
    for (const t of this.turns) { const k = Math.sin(Math.PI * t.p); if (t.edge > this.gutter) { const a = k * (1 - t.p * 0.5); if (a > r) { r = a; xr = t.edge; } } else { const a = k * (0.5 + t.p * 0.5); if (a > l) { l = a; xl = -t.edge; } } if (t.p < 0.5) { l = Math.max(l, 0); } }
    const set = (s, v, x) => { const u = this.pile[s].top.material.uniforms; u.shade.value = v; u.shadeAt.value = x + v * 0.16; }; set('R', r, xr); set('L', l, xl);
  }
}

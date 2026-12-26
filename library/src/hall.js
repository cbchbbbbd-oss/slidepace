// The hall: tall doors, and behind them two bookcases in the light of their lamps.
// A bookcase is a painting that was given depth: every wall of it shows what the painter put there, and the books really stand inside.
import * as THREE from 'three';
import { picture, walnut, softDot } from './stuff.js';
import { gilded } from './covers.js';
import { goldInk } from './stuff.js';
import { dice } from './paint.js';

export const PX = 110, DEEP = 1.80, EYE = 20;                  // pixels of the painting in one unit; how deep a shelf is; from where it was painted
/** Where the openings, the lamps and the floor of a bookcase lie, in pixels of its picture. */
export const LAYOUT = { size: [1536, 1024], x: [104.5, 1430.5], rows: [[67, 349], [369.5, 643.5], [663, 990.5]], lamps: [[61, 470], [1477, 470]], leaves: 0.075 };
export const GAP = 1.75;                                        // between one bookcase and the next

const VS = 'varying vec3 vP; void main(){ vP=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }';
const FS = `uniform sampler2D map; uniform vec2 size,a0,a1; uniform float eye,l0,l1,time,leaves,side,ghost,lift; varying vec3 vP;
void main(){
  vec2 q=vP.xy*eye/(eye-vP.z), u=q/size+.5;
  // the ivy is never quite still
  float x=side>0.?u.x:1.-u.x; if(leaves>0.&&x<leaves){ vec3 b=texture2D(map,u,4.).rgb; float g=smoothstep(.0,.03,b.g-b.r*.62)*smoothstep(leaves,leaves*.7,x); u+=g*vec2(sin(time*1.1+u.y*21.),cos(time*.9+u.y*17.))*vec2(.0011,.0008); }
  vec3 c=texture2D(map,u).rgb;
  float d0=distance(vP.xy,a0), d1=distance(vP.xy,a1), w=d1*d1/(d0*d0+d1*d1+.001);
  float L=l0*w+l1*(1.-w);
  vec3 night=dot(c,vec3(.25,.55,.2))*vec3(.44,.62,1.05)*.42+vec3(.0008,.0011,.0026);
  vec3 o=mix(night,c,clamp(L,0.,1.))*max(1.,L);
  // a dark painting would lose its last light to the camera's film; what the film takes is added before
  if(lift>0.){ o*=lift; float m=min(o.r,min(o.g,o.b)); o+=m<.04?sqrt(m/6.25)-m:.04; }
  if(ghost>0.){ float h=(vP.y+size.y*.5); o*=ghost*exp(-h*.62); }
  gl_FragColor=vec4(o,1.);
}`;

/** A strip of wood with a profile, along x. points: [z, y] from below to above. */
export function moulding(points, length, scale = 0.16) {
  const P = [], N = [], U = [], I = []; let run = 0;
  for (let i = 0; i + 1 < points.length; i++) { const [z0, y0] = points[i], [z1, y1] = points[i + 1], l = Math.hypot(z1 - z0, y1 - y0) || 1e-6, n = [0, -(z1 - z0) / l * -1, (y1 - y0) / l], k = P.length / 3; n[1] = -(z1 - z0) / l; for (const [x, z, y, r] of [[-length / 2, z0, y0, run], [length / 2, z0, y0, run], [length / 2, z1, y1, run + l], [-length / 2, z1, y1, run + l]]) { P.push(x, y, z); N.push(...n); U.push(x * scale, r * scale * 1.6); } I.push(k, k + 1, k + 2, k, k + 2, k + 3); run += l; }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); g.setIndex(I); return g;
}

/** Rectangles in space, each given by its four corners. */
function faces(list) { const P = [], N = [], I = []; for (const [a, b, c, d] of list) { const k = P.length / 3, u = b.map((v, i) => v - a[i]), v = d.map((w, i) => w - a[i]), n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]], l = Math.hypot(...n) || 1; for (const p of [a, b, c, d]) { P.push(...p); N.push(n[0] / l, n[1] / l, n[2] / l); } I.push(k, k + 1, k + 2, k, k + 2, k + 3); } const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setIndex(I); return g; }

export class Case {
  constructor({ layout = LAYOUT, map, x = 0, flipped = false, soft, wood, crown: tint, brass }) {
    const [W, H] = layout.size, k = PX * W / 1536, X = p => (flipped ? W / 2 - p : p - W / 2) / k, Y = p => (H / 2 - p) / k; this.x = x; this.w = W / k; this.h = H / k; this.group = new THREE.Group(); this.group.position.x = x;
    const [x0, x1] = [X(layout.x[0]), X(layout.x[1])].sort((a, b) => a - b), w = this.w / 2, h = this.h / 2; this.rows = layout.rows.map(([t, b]) => ({ floor: Y(b), top: Y(t), left: x0, right: x1 }));
    this.lamps = layout.lamps.map(([a, b]) => new THREE.Vector3(X(a), Y(b), 0.42)).sort((a, b) => a.x - b.x);
    const u = this.u = { map: { value: map }, size: { value: new THREE.Vector2(this.w, this.h) }, eye: { value: EYE }, l0: { value: 1 }, l1: { value: 1 }, a0: { value: new THREE.Vector2(this.lamps[0].x, this.lamps[0].y) }, a1: { value: new THREE.Vector2(this.lamps[1].x, this.lamps[1].y) }, time: { value: 0 }, leaves: { value: layout.leaves || 0 }, side: { value: 1 }, ghost: { value: 0 }, lift: { value: layout.lift || 0 } };
    const paint = this.paint = new THREE.ShaderMaterial({ uniforms: u, vertexShader: VS, fragmentShader: FS, side: THREE.DoubleSide, toneMapped: false });
    // what stands in front: the board above, the posts, the edges of the shelves, the foot
    const R = (a, b, c, d) => [[a, d, 0], [c, d, 0], [c, b, 0], [a, b, 0]], r = this.rows, front = [R(-w, h, w, r[0].top), R(-w, r[0].top, x0, -h), R(x1, r[0].top, w, -h)]; for (let i = 0; i < r.length; i++) front.push(R(x0, r[i].floor, x1, i + 1 < r.length ? r[i + 1].top : -h));
    const frame = new THREE.Mesh(faces(front), paint); this.group.add(frame);
    // and the room in every shelf
    const inner = []; for (const q of r) { const { floor: b, top: t } = q, z = -DEEP; inner.push([[x0, b, z], [x1, b, z], [x1, t, z], [x0, t, z]], [[x0, b, 0], [x1, b, 0], [x1, b, z], [x0, b, z]], [[x0, t, z], [x1, t, z], [x1, t, 0], [x0, t, 0]], [[x0, b, 0], [x0, b, z], [x0, t, z], [x0, t, 0]], [[x1, b, z], [x1, b, 0], [x1, t, 0], [x1, t, z]]); }
    const ig = faces(inner); this.group.add(new THREE.Mesh(ig, paint));
    // the shadows of the books fall on the painting
    const sh = new THREE.Mesh(ig, new THREE.ShadowMaterial({ color: layout.lift ? '#010302' : '#0a0402', opacity: 0.62, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -2 })); sh.receiveShadow = true; this.group.add(sh);
    // the boards stop the light: the shadow of a book never falls through its shelf
    const stop = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false }); for (let i = 0; i < r.length; i++) { const under = i + 1 < r.length ? r[i + 1].top : -h, b = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, r[i].floor - under - 0.01, DEEP - 0.30), stop); b.position.set((x0 + x1) / 2, (r[i].floor + under) / 2 - 0.005, -DEEP / 2 - 0.15); b.castShadow = true; this.group.add(b); }
    // the sides and the crown, in the same wood
    const box = faces([[[-w, -h, -DEEP], [-w, -h, 0], [-w, h, 0], [-w, h, -DEEP]], [[w, -h, 0], [w, -h, -DEEP], [w, h, -DEEP], [w, h, 0]]]); box.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 0.3, 0, 0.3, 1.4, 0, 1.4, 0, 0, 0.3, 0, 0.3, 1.4, 0, 1.4], 2)); this.group.add(new THREE.Mesh(box, wood));
    const cw = wood.clone(); cw.color.set(tint); const crown = new THREE.Mesh(moulding([[0.00, h - 0.05], [0.07, h - 0.045], [0.09, h + 0.02], [0.15, h + 0.05], [0.17, h + 0.11], [0.27, h + 0.19], [0.33, h + 0.30], [0.43, h + 0.33], [0.45, h + 0.40], [-DEEP, h + 0.40]], this.w + 0.66), cw); crown.castShadow = false; this.group.add(crown);
    // the light around each lamp
    this.glow = this.lamps.map(l => { const m = new THREE.Mesh(new THREE.PlaneGeometry(3.3, 3.3), new THREE.MeshBasicMaterial({ map: soft, color: '#ff9c3c', transparent: true, opacity: 0.30, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false })); m.position.copy(l); m.position.z = 0.05; this.group.add(m); return m; });
    // its image in the polished floor
    const gu = { ...u, ghost: { value: 0.30 } }, gm = new THREE.ShaderMaterial({ uniforms: gu, vertexShader: VS, fragmentShader: FS, side: THREE.DoubleSide, toneMapped: false }), g2 = new THREE.Mesh(frame.geometry, gm); g2.scale.y = -1; g2.position.y = -2 * h; this.group.add(g2);
    this.l = [1, 1]; this.f = 1;
  }
  /** How bright the two lamps burn, 0 to 1. */
  light(a, b = a) { this.l = [a, b]; }
  tick(t, near = 1) {
    this.u.time.value = t; const n = (k, s) => 0.026 * Math.sin(t * 7.3 + k) + 0.020 * Math.sin(t * 11.9 + k * 2.3) + 0.012 * Math.sin(t * 23.1 + k * s), f = [1 + n(0, 1), 1 + n(4.1, 1.7)]; this.f = f;
    this.u.l0.value = this.l[0] * f[0] * near; this.u.l1.value = this.l[1] * f[1] * near; this.glow.forEach((g, i) => { g.material.opacity = 0.10 * this.l[i] * (1 + (f[i] - 1) * 5) * near; const s = 1 + (f[i] - 1) * 1.6; g.scale.set(s, s, 1); });
  }
}

/** The picture of a bookcase for the version without one: the same shelves, plainly drawn. */
export function plainCase(wood) {
  const [W, H] = LAYOUT.size, c = document.createElement('canvas'); c.width = W; c.height = H; const g = c.getContext('2d'), pat = g.createPattern(wood, 'repeat'); g.fillStyle = pat; g.fillRect(0, 0, W, H); const shade = (x, y, w, h, l) => { const k = g.createLinearGradient(x, y, x + (l[4] ? 0 : w), y + (l[4] ? h : 0)); l.slice(0, 4).forEach((a, i) => k.addColorStop(i / 3, `rgba(${a < 0 ? '255,190,110' : '10,4,1'},${Math.abs(a)})`)); g.fillStyle = k; g.fillRect(x, y, w, h); };
  g.fillStyle = 'rgba(30,12,4,.35)'; g.fillRect(0, 0, W, H); const [x0, x1] = LAYOUT.x; shade(0, 0, x0, H, [0.55, -0.10, 0.12, 0.62]); shade(x1, 0, W - x1, H, [0.62, 0.12, -0.10, 0.55]); shade(0, 0, W, 67, [0.5, -0.12, 0.10, 0.6, 1]);
  for (const x of [14, 34, 70, 90]) for (const a of [x, W - x]) { g.fillStyle = 'rgba(0,0,0,.45)'; g.fillRect(a, 70, 2, H - 90); g.fillStyle = 'rgba(255,190,110,.20)'; g.fillRect(a + 2, 70, 1, H - 90); }
  for (const [t, b] of LAYOUT.rows) { g.save(); g.beginPath(); g.rect(x0, t, x1 - x0, b - t); g.clip(); g.fillStyle = 'rgba(14,5,1,.66)'; g.fillRect(x0, t, x1 - x0, b - t); shade(x0, t, x1 - x0, 90, [0.8, 0.45, 0.16, 0, 1]); for (const lx of [x0 + 90, x1 - 90]) { const k = g.createRadialGradient(lx, 480, 10, lx, 480, 420); k.addColorStop(0, 'rgba(255,140,40,.40)'); k.addColorStop(1, 'rgba(255,120,30,0)'); g.fillStyle = k; g.fillRect(x0, t, x1 - x0, b - t); } g.restore(); g.fillStyle = 'rgba(255,196,120,.60)'; g.fillRect(x0, b, x1 - x0, 1.6); }
  for (const [x, y] of LAYOUT.lamps) { const k = g.createRadialGradient(x, y, 2, x, y, 44); k.addColorStop(0, '#fff3c0'); k.addColorStop(0.35, '#ffc24a'); k.addColorStop(0.62, 'rgba(240,130,20,.55)'); k.addColorStop(1, 'rgba(240,120,20,0)'); g.fillStyle = k; g.fillRect(x - 46, y - 46, 92, 92); g.strokeStyle = '#7a5520'; g.lineWidth = 5; g.beginPath(); g.moveTo(x - 24, y - 34); g.lineTo(x + 24, y - 34); g.moveTo(x - 17, y + 30); g.lineTo(x + 17, y + 30); g.moveTo(x, y + 30); g.lineTo(x, y + 74); g.stroke(); }
  return c;
}

/** Everything that stands in the hall. pics: [{ map, layout, flipped, wood }]; `wood`: a bookcase of another tree brings its own */
export function hall(scene, { pics, wood: woodMap }) {
  const soft = picture(softDot(), { srgb: false }), std = o => new THREE.MeshStandardMaterial({ map: woodMap, roughness: 0.52, metalness: 0, envMapIntensity: 0.55, ...o }); for (const m of [woodMap, ...pics.map(p => p.wood)]) if (m) m.wrapS = m.wrapT = THREE.MirroredRepeatWrapping;
  const wood = std({}), brass = new THREE.MeshStandardMaterial({ color: '#c99a4e', roughness: 0.30, metalness: 1, envMapIntensity: 1.2 }), g = new THREE.Group(); scene.add(g);
  const cases = pics.map((p, i) => { const c = new Case({ ...p, x: i * (LAYOUT.size[0] / PX + GAP), soft, wood: p.wood ? std({ map: p.wood }) : wood, crown: p.wood ? '#8f9384' : '#8a6a58', brass }); g.add(c.group); return c; }), h = cases[0].h, mid = cases[cases.length - 1].x / 2;
  const cut = (geo, along, a, b) => { const p = geo.attributes.position, uv = geo.attributes.uv; for (let i = 0; i < p.count; i++) uv.setXY(i, p.getComponent(i, along) * a, p.getComponent(i, along ? 0 : 1) * b); return geo; };
  const wall = new THREE.Mesh(cut(new THREE.PlaneGeometry(110, 44), 1, 0.07, 0.19), std({ color: '#6e5a50', roughness: 0.85, envMapIntensity: 0.16 })); wall.position.set(mid, 0, -DEEP - 0.04); g.add(wall);
  const floor = new THREE.Mesh(cut(new THREE.PlaneGeometry(110, 60), 0, 0.06, 0.17), std({ color: '#7d5a45', roughness: 0.26, envMapIntensity: 0.30, transparent: true, opacity: 0.86 })); floor.rotation.x = -Math.PI / 2; floor.position.set(mid, -h / 2 - 0.004, 28); g.add(floor);
  // one set of lights follows the eye from bookcase to bookcase
  const rig = new THREE.Group(); g.add(rig); const key = new THREE.SpotLight('#fff0dc', 420, 60, 0.42, 0.8, 1.75); key.position.set(-4.6, 7.4, 15); key.target.position.set(0.2, -0.2, -0.6); key.castShadow = true; key.shadow.mapSize.set(2048, 2048); key.shadow.bias = -0.0005; key.shadow.normalBias = 0.02; key.shadow.radius = 6; key.shadow.camera.near = 6; key.shadow.camera.far = 30; rig.add(key, key.target);
  const lamps = cases[0].lamps.map(l => { const p = new THREE.PointLight('#ffab58', 12, 11, 1.55); p.position.copy(l); p.position.z = 1.05; rig.add(p); return p; }), fill = new THREE.HemisphereLight('#ffe6c8', '#4a2412', 0.5); g.add(fill);
  const glint = new THREE.PointLight('#fff1d0', 0, 4.2, 1.4); glint.position.set(-7, 0.6, 2.0); rig.add(glint);
  return { group: g, cases, soft, brass, wood, std, woodMap, rig, key, lamps, fill, glint, base: { key: 420, lamp: 12, fill: 0.5 }, power: 1, half: h / 2 };
}

// MARK: the doors

const DW = 4.7, DH = 11.0, SPRING = 7.2;
/** The outline of the left leaf, hinged at x = 0. Two of them make a pointed arch. */
function leafShape(inset = 0) { const s = new THREE.Shape(), i = inset; s.moveTo(i, i); s.lineTo(DW - i * 0.8, i); s.lineTo(DW - i * 0.8, DH - i * 1.55); s.bezierCurveTo(DW * 0.62, DH - 1.0 - i, i * 1.1, SPRING + 2.35 - i, i, SPRING); s.lineTo(i, i); return s; }
const rectPath = (x0, y0, x1, y1) => { const p = new THREE.Path(); p.moveTo(x0, y0); p.lineTo(x0, y1); p.lineTo(x1, y1); p.lineTo(x1, y0); p.lineTo(x0, y0); return p; };

/** A lattice of eight-pointed stars and crosses, as in the windows of old houses: brass bands, and holes the light comes through. */
function lattice(w, h, n = 4) {
  const S = 170, W = Math.round(w * S), H = Math.round(h * S), a = W / n, s = a / (2 * Math.SQRT2), lines = q => { for (let j = -1; j * a < H + a; j++) for (let i = -1; i * a < W + a; i++) { q.save(); q.translate((i + 0.5) * a, H - (j + 0.5) * a); q.strokeRect(-s, -s, 2 * s, 2 * s); q.rotate(Math.PI / 4); q.strokeRect(-s, -s, 2 * s, 2 * s); q.restore(); } };
  const small = q => { for (let j = -1; j * a < H + a; j++) for (let i = -1; i * a < W + a; i++) { q.save(); q.translate((i + 0.5) * a, H - (j + 0.5) * a); for (let k = 0; k < 2; k++) { q.rotate(Math.PI / 4); q.strokeRect(-s * 0.36, -s * 0.36, s * 0.72, s * 0.72); } q.restore(); q.save(); q.translate(i * a, H - j * a); q.rotate(Math.PI / 4); q.strokeRect(-s * 0.20, -s * 0.20, s * 0.40, s * 0.40); q.restore(); } };
  const gold = gilded(W, H, q => { q.strokeStyle = goldInk(q, 0, 0, W, H); q.lineJoin = 'miter'; q.lineWidth = a * 0.058; lines(q); q.lineWidth = a * 0.026; small(q); }), c = document.createElement('canvas'); c.width = W; c.height = H; const g = c.getContext('2d'); g.fillStyle = '#120906'; g.fillRect(0, 0, W, H); g.drawImage(gold.ink, 0, 0);
  const e = document.createElement('canvas'); e.width = W; e.height = H; const q = e.getContext('2d'), k = q.createRadialGradient(W, H * 1.02, 0, W, H * 1.02, H * 1.06); k.addColorStop(0, '#fff4dc'); k.addColorStop(0.30, '#ffc47a'); k.addColorStop(0.70, '#b8651f'); k.addColorStop(1, '#4a2208'); q.fillStyle = k; q.fillRect(0, 0, W, H); q.strokeStyle = '#000'; q.lineJoin = 'miter'; q.lineWidth = a * 0.085; lines(q); q.lineWidth = a * 0.040; small(q); return { map: c, mask: gold.mask, light: e };
}

/** Old stone, course upon course: large blocks, worn at the edges, each of its own colour. */
function stones(n = 1024) {
  const N = 256, d = dice('stones'), grid = m => { const a = new Float32Array(m * m); for (let i = 0; i < a.length; i++) a[i] = d(); return (x, y) => { x = (x % 1 + 1) % 1 * m; y = (y % 1 + 1) % 1 * m; const i = x | 0, j = y | 0, u = x - i, v = y - j, s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v), i1 = (i + 1) % m, j1 = (j + 1) % m; return (a[j * m + i] * (1 - s) + a[j * m + i1] * s) * (1 - t) + (a[j1 * m + i] * (1 - s) + a[j1 * m + i1] * s) * t; }; };
  const o = [[6, 0.30], [17, 0.24], [48, 0.20], [130, 0.16], [N, 0.10]].map(([m, k]) => [grid(m), k]), fbm = (x, y) => o.reduce((q, [f, k]) => q + f(x, y) * k, 0), warp = grid(22), rows = 5, blocks = [];
  for (let r = 0; r < rows; r++) { let x = 0; const l = []; while (x < 1) { let w = 0.20 + d() * 0.15; if (1 - x - w < 0.15) w = 1 - x; l.push([x, x + w, d(), d(), d()]); x += w; } blocks.push({ l, off: r * 0.137 + d() * 0.05 }); }
  const c = document.createElement('canvas'), b = document.createElement('canvas'); c.width = c.height = b.width = b.height = n; const g = c.getContext('2d'), q = b.getContext('2d'), im = g.createImageData(n, n), bm = q.createImageData(n, n);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const u = x / n + (warp(x / n, y / n) - 0.5) * 0.012, v = y / n + (warp(y / n + 0.31, x / n + 0.7) - 0.5) * 0.012, vv = ((v * rows) % rows + rows) % rows, r = Math.min(rows - 1, vv | 0), B = blocks[r], uu = ((u + B.off) % 1 + 1) % 1, k = B.l.find(z => uu >= z[0] && uu < z[1]) || B.l[0];
    const ex = Math.min(uu - k[0], k[1] - uu) * n, ey = Math.min(vv - r, r + 1 - vv) / rows * n, e = Math.min(ex, ey, Math.hypot(Math.max(0, 16 - ex), Math.max(0, 16 - ey)) > 16 ? 0 : 99), face = Math.min(1, Math.max(0, (e - 2.2) / 9)), f = fbm(x / n, y / n), fine = f - 0.5, i = (y * n + x) * 4;
    const t = 0.30 + k[2] * 0.15 + fine * 0.52 + (k[3] - 0.5) * (y / n * rows - r - 0.5) * 0.08, s = (0.10 + face * 0.90) * t * (0.80 + 0.20 * Math.min(1, e / 34)), w = (k[4] - 0.5) * 0.10; im.data[i] = 255 * s * (1.02 + w); im.data[i + 1] = 255 * s * (0.985 + w * 0.2); im.data[i + 2] = 255 * s * (0.985 - w); im.data[i + 3] = 255;
    const h = 255 * Math.min(1, face * 0.62 + f * 0.42); bm.data[i] = bm.data[i + 1] = bm.data[i + 2] = h; bm.data[i + 3] = 255;
  }
  g.putImageData(im, 0, 0); q.putImageData(bm, 0, 0); return { map: c, bump: b };
}
/** The same line, a little further out. */
function further(pts, by) { return pts.map((p, i) => { const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)], l = Math.hypot(b.x - a.x, b.y - a.y) || 1; return new THREE.Vector3(p.x - (b.y - a.y) / l * by, p.y + (b.x - a.x) / l * by, p.z); }); }

export class Doors {
  constructor(H, z) {
    this.scene = new THREE.Scene(); this.z = z; const s = this.scene, wood = H.woodMap, std = o => new THREE.MeshStandardMaterial({ map: wood, roughness: 0.50, envMapIntensity: 0.55, ...o }), oak = std({ color: '#b48a72' }), dark = std({ color: '#6b4a3a', roughness: 0.62 }), brass = new THREE.MeshStandardMaterial({ color: '#d8a552', roughness: 0.26, metalness: 1, envMapIntensity: 1.35 });
    const uvs = (geo, a = 0.16, b = 0.30, off = 0) => { const p = geo.attributes.position, uv = new Float32Array(p.count * 2); for (let i = 0; i < p.count; i++) { uv[i * 2] = p.getY(i) * a + off; uv[i * 2 + 1] = p.getX(i) * b * 0.5 + p.getZ(i) * 0.3 + off * 0.7; } geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); return geo; };
    const bevel = { bevelEnabled: true, bevelThickness: 0.05, bevelSize: 0.045, bevelSegments: 4, curveSegments: 28 }; this.leaves = []; this.light = [];
    const arch = leafShape(0.62), top = arch.getPoints(40).filter(p => p.y > 4.55), window = new THREE.Path(); window.moveTo(0.62, 4.55); window.lineTo(DW - 0.50, 4.55); const up = top.filter(p => p.x < DW - 0.5).sort((a, b) => b.x - a.x); window.lineTo(DW - 0.50, up.length ? up[0].y + 0.12 : DH - 1.2); for (const p of up) window.lineTo(p.x, p.y); window.lineTo(0.62, 4.55);
    for (const side of [-1, 1]) {
      const leaf = new THREE.Group(), m = new THREE.Group(); m.scale.x = -side; leaf.add(m);
      const f = leafShape(0.02); f.holes.push(window, rectPath(0.62, 0.62, DW - 0.50, 3.95)); const frame = new THREE.Mesh(uvs(new THREE.ExtrudeGeometry(f, { depth: 0.30, ...bevel })), oak); m.add(frame);
      // the plate behind, a raised panel below, and the window of stars above
      const plate = new THREE.Mesh(uvs(new THREE.ExtrudeGeometry(leafShape(0.12), { depth: 0.06, bevelEnabled: false, curveSegments: 24 }), 0.16, 0.30, 0.37), dark); plate.position.z = 0.03; m.add(plate);
      const rp = new THREE.Shape(); rp.moveTo(1.02, 1.02); rp.lineTo(DW - 0.90, 1.02); rp.lineTo(DW - 0.90, 3.55); rp.lineTo(1.02, 3.55); const raised = new THREE.Mesh(uvs(new THREE.ExtrudeGeometry(rp, { depth: 0.05, bevelEnabled: true, bevelThickness: 0.13, bevelSize: 0.26, bevelSegments: 5 }), 0.16, 0.30, 0.61), oak); raised.position.z = 0.09; m.add(raised);
      const WW = DW - 1.12, WH = DH - 4.55, lat = lattice(WW, WH), lm = new THREE.MeshStandardMaterial({ map: picture(lat.map), metalnessMap: picture(lat.mask, { srgb: false }), roughnessMap: null, metalness: 1, roughness: 0.42, emissiveMap: picture(lat.light), emissive: '#ffffff', emissiveIntensity: 0, envMapIntensity: 1.1 }), lg = new THREE.ShapeGeometry(new THREE.Shape(window.getPoints(60)), 40); { const p = lg.attributes.position, uv = lg.attributes.uv; for (let i = 0; i < p.count; i++) uv.setXY(i, (p.getX(i) - 0.62) / WW, (p.getY(i) - 4.55) / WH); } const win = new THREE.Mesh(lg, lm); win.position.z = 0.13; m.add(win); this.light.push(lm);
      // brass: a rim around the window, the star in the panel, hinges, and the ring one knocks with
      const rim = new THREE.CurvePath(); const pts = window.getPoints(60).map(p => new THREE.Vector3(p.x, p.y, 0.33)); const tube = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts, true, 'catmullrom', 0.02), 260, 0.030, 8, true), brass); m.add(tube);
      const star = new THREE.Shape(); for (let k = 0; k < 16; k++) { const a = k * Math.PI / 8 + Math.PI / 2, d = k % 2 ? 0.34 : 0.78; star[k ? 'lineTo' : 'moveTo'](Math.cos(a) * d, Math.sin(a) * d); } const sm = new THREE.Mesh(new THREE.ExtrudeGeometry(star, { depth: 0.012, bevelEnabled: true, bevelThickness: 0.06, bevelSize: 0.05, bevelSegments: 3 }), brass); sm.position.set(DW / 2 + 0.06, 2.285, 0.27); m.add(sm); for (const [r, t] of [[0.98, 0.030], [0.30, 0.026]]) { const o = new THREE.Mesh(new THREE.TorusGeometry(r, t, 12, 72), brass); o.position.set(DW / 2 + 0.06, 2.285, r > 0.5 ? 0.28 : 0.35); m.add(o); } const boss = new THREE.Mesh(new THREE.SphereGeometry(0.15, 28, 18), brass); boss.scale.z = 0.7; boss.position.set(DW / 2 + 0.06, 2.285, 0.34); m.add(boss);
      for (const y of [0.95, 4.25, 7.0]) { const hg = new THREE.Mesh(new THREE.CapsuleGeometry(0.075, 0.42, 6, 14), brass); hg.position.set(0.05, y, 0.32); m.add(hg); const st = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.17, 0.03), brass); st.position.set(0.30, y, 0.355); m.add(st); }
      const pl = new THREE.Mesh(new THREE.CylinderGeometry(0.21, 0.24, 0.07, 36), brass); pl.rotation.x = Math.PI / 2; pl.position.set(DW - 0.27, 4.28, 0.37); m.add(pl); const ring = new THREE.Mesh(new THREE.TorusGeometry(0.235, 0.036, 14, 48), brass); ring.position.set(DW - 0.27, 4.07, 0.45); ring.rotation.x = -0.16; m.add(ring); const knob = new THREE.Mesh(new THREE.SphereGeometry(0.085, 24, 16), brass); knob.position.set(DW - 0.27, 4.29, 0.44); m.add(knob); if (side < 0) this.ring = ring;
      leaf.position.set(side * DW, -DH / 2, z); s.add(leaf); this.leaves.push({ leaf, side });
    }
    // the wall they hang in: dark stone with an arch of wood
    const wallShape = new THREE.Shape(); wallShape.moveTo(-40, -14); wallShape.lineTo(40, -14); wallShape.lineTo(40, 24); wallShape.lineTo(-40, 24); wallShape.lineTo(-40, -14); const hole = new THREE.Path(), l = leafShape(0).getPoints(40), left = l.filter(p => p.y >= SPRING - 0.01 && p.x < DW - 0.001).sort((a, b) => a.x - b.x); hole.moveTo(-DW, -DH / 2); hole.lineTo(-DW, SPRING - DH / 2); for (const p of left) hole.lineTo(p.x - DW, p.y - DH / 2); hole.lineTo(0, DH / 2); for (const p of [...left].reverse()) hole.lineTo(DW - p.x, p.y - DH / 2); hole.lineTo(DW, SPRING - DH / 2); hole.lineTo(DW, -DH / 2); wallShape.holes.push(hole);
    const st = stones(), tile = (c, o) => { const t = picture(c, { repeat: [1, 1], ...o }); t.wrapS = t.wrapT = THREE.RepeatWrapping; return t; }, wg = new THREE.ExtrudeGeometry(wallShape, { depth: 0.9, bevelEnabled: false, curveSegments: 30 }), sm = new THREE.MeshStandardMaterial({ map: tile(st.map), bumpMap: tile(st.bump, { srgb: false }), bumpScale: 9, roughness: 0.96, envMapIntensity: 0.06 }); { const p = wg.attributes.position, n = wg.attributes.normal, uv = wg.attributes.uv; for (let i = 0; i < p.count; i++) uv.setXY(i, (Math.abs(n.getZ(i)) > 0.5 ? p.getX(i) : p.getZ(i)) / 7.4, p.getY(i) / 7.4); } const wall = new THREE.Mesh(wg, sm); wall.position.z = z - 0.45; s.add(wall);
    const half = [new THREE.Vector3(-DW, -DH / 2, z + 0.47), ...Array.from({ length: 12 }, (_, i) => new THREE.Vector3(-DW, -DH / 2 + SPRING * (i + 1) / 12.5, z + 0.47)), ...left.map(p => new THREE.Vector3(p.x - DW, p.y - DH / 2, z + 0.47)), new THREE.Vector3(0, DH / 2, z + 0.47)];
    for (const [r, dz, m, grow] of [[0.15, 0, oak, 0.12], [0.045, 0.14, brass, 0.12], [0.05, 0.02, brass, 0.33]]) for (const sx of [1, -1]) { const l = further(half, grow).map(p => new THREE.Vector3(p.x * sx, p.y, p.z + dz)); if (grow) { const e = l[l.length - 1], f = l[l.length - 2], t = -e.x / ((e.x - f.x) || 1e-6); l.push(new THREE.Vector3(0, e.y + (e.y - f.y) * t, e.z)); } const c = new THREE.CatmullRomCurve3(l, false, 'catmullrom', 0.05); s.add(new THREE.Mesh(new THREE.TubeGeometry(c, 220, r, 12, false), m)); }
    const step = new THREE.Mesh(uvs(new THREE.BoxGeometry(40, 0.5, 12), 0.1, 0.12), std({ color: '#5a453b', roughness: 0.35 })); step.position.set(0, -DH / 2 - 0.26, z + 5); s.add(step);
    // the moon outside, the lamps inside
    this.moon = new THREE.SpotLight('#c3d3f7', 1150, 70, 0.60, 0.95, 1.6); this.moon.position.set(-11, 13, z + 15); this.moon.target.position.set(0.6, -0.4, z); s.add(this.moon, this.moon.target); this.hemi = new THREE.HemisphereLight('#9fb0d6', '#2c1c12', 0.22); s.add(this.hemi);
    this.warm = new THREE.PointLight('#ffb25c', 0, 26, 1.4); this.warm.position.set(0, 0.5, z - 3.4); s.add(this.warm);
    // the light between the leaves, and the light that comes out when they open
    const soft = H.soft; this.slit = new THREE.Mesh(new THREE.PlaneGeometry(0.62, DH * 0.98), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { a: { value: 0 } }, vertexShader: 'varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform float a; varying vec2 vUv; void main(){ float x=abs(vUv.x-.5)*2., c=exp(-x*x*260.)*1.5+exp(-x*x*16.)*.34, y=smoothstep(0.,.12,vUv.y)*smoothstep(1.,.72,vUv.y); gl_FragColor=vec4(vec3(1.,.66,.28)*c*y*a,1.); }' })); this.slit.position.set(0, 0, z + 0.45); s.add(this.slit);
    this.flood = new THREE.Mesh(new THREE.PlaneGeometry(34, 26), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, depthTest: false, blending: THREE.AdditiveBlending, uniforms: { a: { value: 0 }, g: { value: 0 } }, vertexShader: 'varying vec2 p; void main(){ p=position.xy; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: `uniform float a,g; varying vec2 p; void main(){
      float x=max(0.,abs(p.x)-g), y=max(0.,abs(p.y+.4)-3.4), d=length(vec2(x,y*.8)), t=atan(p.y+7.5,p.x), s=.60+.22*sin(t*23.+1.)+.18*sin(t*41.+2.6); gl_FragColor=vec4(vec3(1.,.61,.27)*(exp(-d*1.15)*.26+exp(-d*.42)*.15*s)*a,1.); }` })); this.flood.renderOrder = 9; this.flood.position.set(0, 0, z + 0.6); s.add(this.flood); void soft;
    // the hall seen through the gap, before it is lit
    this.dark = new THREE.Mesh(new THREE.PlaneGeometry(DW * 2 + 1, DH + 1), new THREE.MeshBasicMaterial({ color: '#050302', transparent: true, opacity: 1 })); this.dark.position.set(0, 0, z - 0.62); this.dark.renderOrder = -1; s.add(this.dark);
  }
  /** How far the leaves stand open, 0 to 1. */
  swing(k) { for (const { leaf, side } of this.leaves) leaf.rotation.y = -side * k * 1.72; const v = k > 0.004 ? Math.max(0, 1 - k * 9) : 1; this.slit.scale.x = 1 + k * 26; this.slit.material.uniforms.a.value = this.glow * v; this.flood.material.uniforms.a.value = this.glow * Math.sin(Math.min(1, k * 1.15) * Math.PI); this.flood.material.uniforms.g.value = DW * (1 - Math.cos(k * 1.72)); this.dark.material.opacity = Math.max(0, 1 - this.glow); this.dark.visible = this.glow < 0.995; }
  /** How much light there is behind them; `l`: only on the left, `r`: only on the right. */
  lit(l, r = l) { this.glow = (l + r) / 2; this.light[0].emissiveIntensity = l * 1.45; this.light[1].emissiveIntensity = r * 1.45; this.warm.intensity = this.glow * 60; this.slit.material.uniforms.a.value = this.glow; this.dark.material.opacity = 1 - this.glow; this.dark.visible = this.glow < 0.995; }
  dispose() { const seen = new Set(); this.scene.traverse(o => { if (o.geometry) o.geometry.dispose(); if (o.material && !seen.has(o.material)) { seen.add(o.material); for (const k of ['map', 'metalnessMap', 'emissiveMap']) { const t = o.material[k]; if (t && t.isCanvasTexture) t.dispose(); } o.material.dispose(); } }); }
}
export { DW, DH, walnut, dice };

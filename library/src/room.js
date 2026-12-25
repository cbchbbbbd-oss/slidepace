// The library: a walnut bookcase with lamps, old books that were always there, and one lit shelf for the months.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { walnut, picture, oldSpines, softDot } from './stuff.js';
import { dice } from './paint.js';

export const SHELF = { w: 9.6, h: 2.86, board: 0.19, deep: 2.1 };         // one compartment
export const FLOOR = -SHELF.h / 2 + 0.06;                                  // where the months stand

function extrude(points, length) { const s = new THREE.Shape(points.map(p => new THREE.Vector2(...p))); const g = new THREE.ExtrudeGeometry(s, { depth: length, bevelEnabled: false, curveSegments: 10 }); return g; }
/** Boards take the grain along their length. */
function grainUV(g, axis, scale = 0.24) { g.computeBoundingBox(); const p = g.attributes.position, n = g.attributes.normal, uv = new Float32Array(p.count * 2); for (let i = 0; i < p.count; i++) { const v = [p.getX(i), p.getY(i), p.getZ(i)], k = [Math.abs(n.getX(i)), Math.abs(n.getY(i)), Math.abs(n.getZ(i))], long = v[axis], cross = [0, 1, 2].filter(a => a !== axis), c = k[cross[0]] > k[cross[1]] ? v[cross[1]] : v[cross[0]]; uv[i * 2] = long * scale; uv[i * 2 + 1] = c * scale * 2; } g.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); return g; }

export function room(scene, { rtl = false } = {}) {
  const wood = walnut(), map = picture(wood.map, { repeat: [1, 1] }), rough = picture(wood.rough, { srgb: false, repeat: [1, 1] });
  const oak = new THREE.MeshStandardMaterial({ map, roughnessMap: rough, roughness: 0.78, metalness: 0, envMapIntensity: 0.62 }), deep = new THREE.MeshStandardMaterial({ map, roughnessMap: rough, roughness: 0.95, color: '#a8968a', envMapIntensity: 0.34 });
  const brass = new THREE.MeshStandardMaterial({ color: '#c99a4e', roughness: 0.28, metalness: 1, envMapIntensity: 1.25 });
  const g = new THREE.Group(), { w, h, board, deep: dz } = SHELF; scene.add(g);
  const add = (geo, m, x = 0, y = 0, z = 0) => { const o = new THREE.Mesh(geo, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; g.add(o); return o; };
  const step = h + board, rows = [-2, -1, 0, 1, 2], all5 = step * 5 + 0.4;
  // the back, in panels
  add(grainUV(new THREE.PlaneGeometry(w + 1, all5), 1, 0.15), deep, 0, 0, -dz / 2);
  // and the wall it stands against
  { const wall = deep.clone(); wall.color.set('#5b4d44'); add(grainUV(new THREE.PlaneGeometry(44, 26), 1, 0.11), wall, 0, 0, -dz / 2 - 0.03); }
  // the floors, with a moulding at the front
  const lip = [[0, 0], [dz, 0], [dz + 0.05, -0.02], [dz + 0.085, -0.055], [dz + 0.085, -0.115], [dz + 0.05, -0.135], [dz + 0.05, -0.16], [dz + 0.02, -board], [0, -board]];
  for (let i = -2; i <= 3; i++) { const e = extrude(lip, w + 0.1); e.rotateY(-Math.PI / 2); e.scale(-1, 1, 1); const idx = e.index; if (!idx) { const p = e.attributes.position; for (let q = 0; q < p.count; q += 3) { for (const a of [p, e.attributes.normal]) { const x = a.getX(q + 1), y = a.getY(q + 1), z = a.getZ(q + 1); a.setXYZ(q + 1, a.getX(q + 2), a.getY(q + 2), a.getZ(q + 2)); a.setXYZ(q + 2, x, y, z); } } } e.computeVertexNormals(); grainUV(e, 0, 0.16); add(e, oak, -(w + 0.1) / 2, -h / 2 + i * step, -dz / 2); }
  // fluted pillars
  const pw = 0.86, fl = [[-pw / 2, 0]]; for (let i = 0; i <= 64; i++) { const x = -pw / 2 + pw * i / 64, k = (x + pw / 2 - 0.11) / (pw - 0.22), inside = k > 0 && k < 1, a = inside ? Math.abs(Math.sin(k * Math.PI * 5)) : 0; fl.push([x, 0.20 - (inside ? 0.052 * Math.pow(a, 0.8) : 0)]); } fl.push([pw / 2, 0]);
  for (const s of [-1, 1]) {
    const e = extrude(fl, all5); e.rotateX(-Math.PI / 2); e.scale(1, 1, 1); e.computeVertexNormals(); grainUV(e, 1, 0.14); const o = add(e, oak, s * (w / 2 + pw / 2), -all5 / 2, dz / 2 + 0.02); o.scale.z = -1; o.material = oak.clone(); o.material.side = THREE.DoubleSide;
    add(grainUV(new THREE.BoxGeometry(0.12, all5, dz), 1, 0.15), oak, s * (w / 2 + 0.06), 0, 0);
    for (const i of rows) { // a small block where shelf and pillar meet
      add(grainUV(new RoundedBoxGeometry(pw + 0.10, 0.36, 0.42, 3, 0.03), 0, 0.2), oak, s * (w / 2 + pw / 2), -h / 2 + i * step - board / 2, dz / 2 + 0.10);
      const stud = add(new THREE.SphereGeometry(0.075, 24, 14, 0, Math.PI * 2, 0, Math.PI / 2), brass, s * (w / 2 + pw / 2), -h / 2 + i * step - board / 2, dz / 2 + 0.31); stud.rotation.x = Math.PI / 2;
    }
  }
  // cornice and base, seen when one steps back
  const cor = [[0, 0], [0, -0.55], [0.16, -0.55], [0.20, -0.44], [0.30, -0.40], [0.42, -0.26], [0.46, -0.16], [0.60, -0.10], [0.62, 0]];
  { const e = extrude(cor, w + pw * 2 + 0.5); e.rotateY(-Math.PI / 2); e.scale(-1, 1, 1); { const p = e.attributes.position; for (let q = 0; q < p.count; q += 3) { const a = p, x = a.getX(q + 1), y = a.getY(q + 1), z = a.getZ(q + 1); a.setXYZ(q + 1, a.getX(q + 2), a.getY(q + 2), a.getZ(q + 2)); a.setXYZ(q + 2, x, y, z); } } e.computeVertexNormals(); grainUV(e, 0, 0.16); add(e, oak, -(w + pw * 2 + 0.5) / 2, step * 2.5 + 0.62, dz / 2 - 0.05); }
  // a thin line of brass along the shelf of the months
  add(new THREE.BoxGeometry(w, 0.018, 0.012), brass, 0, -h / 2 - 0.085, dz / 2 + 0.087);

  // the old books
  const strip = oldSpines(24), tex = picture(strip.canvas), leather = new THREE.MeshStandardMaterial({ map: tex, roughness: 0.62, metalness: 0.05, envMapIntensity: 0.55 }), dark = new THREE.MeshStandardMaterial({ color: '#2a1a10', roughness: 0.9, envMapIntensity: 0.2 }), d = dice('the old library'), geos = [];
  const box = (x, y, bw, bh, bd, lean, n, lying = false) => geos.push({ x, y, bw, bh, bd, lean, n, lying });
  for (const r of [-1, 1, -2, 2]) {
    const y = -h / 2 + r * step; let x = -w / 2 + 0.05;
    while (x < w / 2 - 0.30) {
      const roll = d();
      if (roll < 0.07 && x < w / 2 - 2.4) { let yy = y; const n = 2 + Math.floor(d() * 3); for (let i = 0; i < n; i++) { const t = 0.22 + d() * 0.16; box(x + 0.98 + (d() - 0.5) * 0.12, yy + t / 2, t, 1.72 + d() * 0.2, 1.30, 0, Math.floor(d() * 24), true); yy += t; } x += 2.05; continue; }
      if (roll < 0.12) { x += 0.25 + d() * 0.5; continue; }
      const bw = 0.20 + d() * 0.24, bh = 1.62 + d() * 0.78, lean = d() < 0.06 ? 0.10 : 0; box(x + bw / 2 + lean * bh / 2, y + bh / 2, bw, bh, 1.40, -lean, Math.floor(d() * 24)); x += bw + 0.006 + lean * bh;
    }
  }
  // all of them in one piece
  const P = [], N = [], U = [], I = []; let v = 0;
  for (const b of geos) {
    const seg = 6, m = new THREE.Matrix4().makeRotationZ(b.lying ? Math.PI / 2 : b.lean).setPosition(b.x, b.y, 0), z = dz / 2 - 0.34 - d() * 0.16, q = new THREE.Vector3(), put = (x, y, zz, nx, ny, nz, u, w2) => { q.set(x, y, zz).applyMatrix4(m); P.push(q.x, q.y, q.z); q.set(nx, ny, nz).transformDirection(m); N.push(q.x, q.y, q.z); U.push(u, w2); return v++; };
    const u0 = (b.n + 0.02) / 24, u1 = (b.n + 0.98) / 24, prev = [];
    for (let i = 0; i <= seg; i++) { const t = i / seg * 2 - 1, zz = z + Math.sqrt(Math.max(0, 1 - t * t * 0.96)) * b.bw * 0.22, nx = t * 0.8, nz = Math.sqrt(1 - nx * nx); const a = put(t * b.bw / 2, -b.bh / 2, zz, nx, 0, nz, u0 + (u1 - u0) * i / seg, 0), c = put(t * b.bw / 2, b.bh / 2, zz, nx, 0, nz, u0 + (u1 - u0) * i / seg, 1); if (i) I.push(prev[0], a, c, prev[0], c, prev[1]); prev[0] = a; prev[1] = c; }
    const e = (x0, y0, x1, y1, nx, ny) => { const a = put(x0, y0, z, nx, ny, 0, u0 + 0.004, 0.02), b2 = put(x1, y1, z, nx, ny, 0, u0 + 0.006, 0.02), c = put(x1, y1, z - b.bd, nx, ny, 0, u0 + 0.006, 0.03), f = put(x0, y0, z - b.bd, nx, ny, 0, u0 + 0.004, 0.03); I.push(a, b2, c, a, c, f, a, c, b2, a, f, c); };
    e(-b.bw / 2, b.bh / 2, b.bw / 2, b.bh / 2, 0, 1); e(b.bw / 2, -b.bh / 2, b.bw / 2, b.bh / 2, 1, 0); e(-b.bw / 2, -b.bh / 2, -b.bw / 2, b.bh / 2, -1, 0);
  }
  const all = new THREE.BufferGeometry(); all.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); all.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); all.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); all.setIndex(I); add(all, leather);

  // light: a lamp above each shelf, the one of the months brighter; and a wide one from the front that throws the shadows
  const key = new THREE.SpotLight('#ffdcae', 420, 40, 0.52, 0.75, 1.9); key.position.set(-3.4, 6.2, 11.5); key.target.position.set(0.3, -0.35, 0); key.castShadow = true; key.shadow.mapSize.set(2048, 2048); key.shadow.bias = -0.0004; key.shadow.normalBias = 0.02; key.shadow.radius = 5; key.shadow.camera.near = 4; key.shadow.camera.far = 22; scene.add(key, key.target);
  const lamps = [-1, 0, 1].map(i => { const l = new THREE.PointLight('#ffba6a', i ? 8 : 15, 7.5, 1.7); l.position.set(0, i * step + h / 2 - 0.20, dz / 2 + 0.75); scene.add(l); return l; });
  // and one hidden behind the edge of the shelf, that washes over the back
  for (const x of [-3, 0, 3]) { const l = new THREE.PointLight('#ffae58', 3.2, 4.2, 1.6); l.position.set(x, h / 2 - 0.16, -0.25); scene.add(l); }
  const sides = [-1, 1].map(s => { const l = new THREE.PointLight('#ffb05e', 5, 5, 1.9); l.position.set(s * 3.3, h / 2 - 0.22, dz / 2 + 0.55); scene.add(l); return l; });
  return { group: g, key, lamps, sides, brass, oak, step, soft: picture(softDot(), { srgb: false }) };
}

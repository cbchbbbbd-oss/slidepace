/* SlidePace living worlds. One canvas for art, one WebGL canvas behind it for skies and water. No network, no libraries. */
'use strict';
const TAU = Math.PI * 2;
const worlds = {};
let W = 0, H = 0, DPR = 1, g = null, gl = null, T = 0, world = null, worldID = '', growth = 0.5, power = 1, running = false, last = 0, raf = 0, frozen = false;
let fps = 60, acc = 0;

const cvs = document.getElementById('art'), glc = document.getElementById('gl');
g = cvs.getContext('2d');

function rng(seed) { let a = seed >>> 0; return () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const lerp = (a, b, t) => a + (b - a) * t, clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const S = () => Math.min(W, H) / 1000;                       // art scale
function hexA(hex, a) { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16},${n >> 8 & 255},${n & 255},${a})`; }

function layer(w, h, fn, scale = DPR) {
  const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(w * scale)); c.height = Math.max(1, Math.round(h * scale));
  const x = c.getContext('2d'); x.scale(scale, scale); fn(x, w, h); return c;
}
const sprites = {};
function glowSprite(hex) {
  return sprites[hex] || (sprites[hex] = layer(128, 128, x => {
    const r = x.createRadialGradient(64, 64, 0, 64, 64, 64);
    r.addColorStop(0, hexA(hex, 1)); r.addColorStop(.18, hexA(hex, .55)); r.addColorStop(.45, hexA(hex, .16)); r.addColorStop(1, hexA(hex, 0));
    x.fillStyle = r; x.fillRect(0, 0, 128, 128);
  }, 1));
}
function glow(x, px, py, r, hex, a) { x.globalAlpha = clamp(a, 0, 1); x.drawImage(glowSprite(hex), px - r, py - r, r * 2, r * 2); x.globalAlpha = 1; }
function dot(x, px, py, r, color) { x.fillStyle = color; x.beginPath(); x.arc(px, py, r, 0, TAU); x.fill(); }
function sky(x, w, h, stops) { const l = x.createLinearGradient(0, 0, 0, h); stops.forEach(s => l.addColorStop(s[0], s[1])); x.fillStyle = l; x.fillRect(0, 0, w, h); }

/* fractal ridge line */
function ridge(seed, n, rough) {
  const r = rng(seed), p = new Float32Array(n + 1);
  const oct = [[1.3, 1], [2.9, .5], [6.1, .26], [13, .13 * rough], [29, .07 * rough], [61, .035 * rough]];
  const ph = oct.map(() => r() * TAU), ph2 = oct.map(() => r() * TAU);
  for (let i = 0; i <= n; i++) { const u = i / n; let v = 0; oct.forEach((o, k) => { v += o[1] * (Math.sin(u * o[0] * TAU + ph[k]) + .6 * Math.sin(u * o[0] * 1.7 * TAU + ph2[k])) / 1.6; }); p[i] = v; }
  return p;
}
function drawRidge(x, w, h, y, amp, seed, fill, rough = 1, sharp = 0) {
  const n = 220, p = ridge(seed, n, rough); x.beginPath(); x.moveTo(-5, h + 5);
  for (let i = 0; i <= n; i++) { let v = p[i]; if (sharp) v = lerp(v, 1 - Math.abs(v) * 2, sharp); x.lineTo(i / n * (w + 10) - 5, y - v * amp); }
  x.lineTo(w + 5, h + 5); x.closePath(); x.fillStyle = fill; x.fill();
  return u => { const i = clamp(Math.round(u * n), 0, n); let v = p[i]; if (sharp) v = lerp(v, 1 - Math.abs(v) * 2, sharp); return y - v * amp; };
}
function vgrad(x, y0, y1, a, b) { const l = x.createLinearGradient(0, y0, 0, y1); l.addColorStop(0, a); l.addColorStop(1, b); return l; }
function pine(x, px, py, h, color, r) {
  x.fillStyle = color; x.beginPath(); x.moveTo(px, py - h);
  const tiers = 9; const side = [];
  for (let i = 1; i <= tiers; i++) { const t = i / tiers, wd = h * .23 * Math.pow(t, .85) * (.8 + r() * .4), yy = py - h + h * .94 * t; side.push([wd, yy]); }
  side.forEach(([wd, yy]) => { x.lineTo(px + wd, yy + h * .015); x.lineTo(px + wd * .42, yy - h * .012); });
  x.lineTo(px + h * .02, py); x.lineTo(px - h * .02, py);
  side.reverse().forEach(([wd, yy]) => { x.lineTo(px - wd * .42, yy - h * .012); x.lineTo(px - wd, yy + h * .015); });
  x.closePath(); x.fill();
}
/* real-looking mountains: jagged peaks with a lit side, a shaded side and snow that follows the ridge */
function peaks(x, w, h, base, amp, seed, lit, shade, snow, count = 6) {
  const r = rng(seed); const P = []; for (let i = 0; i <= count; i++) P.push([(i + (i && i < count ? (r() - .5) * .55 : 0)) / count * (w * 1.16) - w * .08, base - amp * (.55 + r() * .45), base - amp * (.10 + r() * .22)]);
  const jag = (a, b, d, out) => { if (d === 0) { out.push(b); return; } const l = Math.hypot(b[0] - a[0], b[1] - a[1]), m = [(a[0] + b[0]) / 2 + (r() - .5) * l * .10, (a[1] + b[1]) / 2 + (r() - .5) * l * .20]; jag(a, m, d - 1, out); jag(m, b, d - 1, out); };
  for (const [px, py] of P.map((q, i) => [q, i]).sort((a, b) => b[0][1] - a[0][1]).map(q => q[0])) {
    const hh = base - py, L = [px - hh * (.95 + r() * .5), base + h * .02], Rr = [px + hh * (.95 + r() * .5), base + h * .02], left = [L], right = [[px, py]], spine = [[px, py]];
    jag(L, [px, py], 5, left); jag([px, py], Rr, 5, right); jag([px, py], [px + hh * (r() - .35) * .5, base + h * .02], 5, spine);
    x.fillStyle = lit; x.beginPath(); left.concat(right).forEach((q, i) => i ? x.lineTo(q[0], q[1]) : x.moveTo(q[0], q[1])); x.closePath(); x.fill();
    x.fillStyle = shade; x.beginPath(); spine.forEach((q, i) => i ? x.lineTo(q[0], q[1]) : x.moveTo(q[0], q[1])); right.slice().reverse().forEach(q => x.lineTo(q[0], q[1])); x.closePath(); x.fill();
    if (snow) { const lim = py + hh * (.34 + r() * .12); [[left.filter(q => q[1] < lim), spine.filter(q => q[1] < lim), snow[0]], [spine.filter(q => q[1] < lim), right.filter(q => q[1] < lim), snow[1]]].forEach(([a, b, c], k) => { if (a.length < 2 || b.length < 2) return; const e1 = k ? a : a, e2 = b; const from = k ? e1[e1.length - 1] : e1[0], to = e2[e2.length - 1]; x.fillStyle = c; x.beginPath(); (k ? e1.slice() : e1.slice()).forEach((q, i) => i ? x.lineTo(q[0], q[1]) : x.moveTo(q[0], q[1])); if (k) { x.beginPath(); x.moveTo(px, py); e2.forEach(q => x.lineTo(q[0], q[1])); zig(x, to, from, hh, r); e1.slice().reverse().forEach(q => x.lineTo(q[0], q[1])); } else { e2.forEach(q => x.lineTo(q[0], q[1])); zig(x, to, from, hh, r); } x.closePath(); x.fill(); }); }
  }
}
function zig(x, a, b, hh, r) { const n = 6; for (let i = 1; i < n; i++) { const u = i / n; x.lineTo(lerp(a[0], b[0], u), lerp(a[1], b[1], u) + (i % 2 ? hh * (.05 + r() * .13) : -hh * .02)); } }
/* soft cloud: many translucent puffs */
function cloudSprite(seed, w, h, top, bottom) {
  return layer(w, h, x => {
    const r = rng(seed); const n = 26;
    for (let k = 0; k < 2; k++) for (let i = 0; i < n; i++) {
      const u = r(), cx = w * (.12 + .76 * u), env = Math.sin(Math.PI * u), rad = h * (.12 + .22 * r()) * (.5 + env * .8), cy = h * (.68 - env * .28 * r()) + (k ? -h * .03 : h * .05);
      const gr = x.createRadialGradient(cx, cy, 0, cx, cy, rad); const c = k ? top : bottom;
      gr.addColorStop(0, hexA(c, .5)); gr.addColorStop(.6, hexA(c, .22)); gr.addColorStop(1, hexA(c, 0)); x.fillStyle = gr; x.beginPath(); x.arc(cx, cy, rad, 0, TAU); x.fill();
    }
  }, 1);
}
function starField(seed, n, yMax, sizes = [.5, 1.5], colors = ['#FFFFFF', '#CFE0FF', '#FFE9CF']) {
  const r = rng(seed); const a = [];
  for (let i = 0; i < n; i++) a.push({ x: r(), y: Math.pow(r(), 1.15) * yMax, s: lerp(sizes[0], sizes[1], Math.pow(r(), 4)), p: r() * TAU, v: .4 + r() * 1.8, c: colors[Math.floor(r() * colors.length)], a: .35 + r() * .65 });
  return a;
}
function drawStars(stars, t, show = 1) {
  const n = Math.floor(stars.length * show);
  for (let i = 0; i < n; i++) { const s = stars[i], tw = .62 + .38 * Math.sin(t * s.v + s.p); g.globalAlpha = s.a * tw; g.fillStyle = s.c;
    const d = s.s; if (d > 1.15) { glow(g, s.x * W, s.y * H, d * 6, s.c, .35 * tw * s.a); g.globalAlpha = s.a * tw; g.fillStyle = s.c; }
    g.beginPath(); g.arc(s.x * W, s.y * H, d, 0, TAU); g.fill(); }
  g.globalAlpha = 1;
}
/* meteors: every one is a bright head with a fading tail */
function meteorSystem(opt) {
  const list = []; let wait = .6; const r = Math.random;
  const spawn = big => { const ang = opt.angle + (r() - .5) * .12; const sp = (big ? 1500 : 700 + r() * 700) * Math.max(.6, S());
    list.push({ x: r() * W * 1.25 - W * (opt.angle > Math.PI / 2 ? -.05 : .3), y: -30 - r() * H * .15, vx: Math.cos(ang) * sp, vy: Math.sin(ang) * sp, l: (big ? 420 : 110 + r() * 170) * Math.max(.6, S()), w: big ? 3.2 : .8 + r() * 1.3, a: big ? 1 : .35 + r() * .6, life: 0 }); };
  return { spawn, step(dt) {
      wait -= dt * power; if (wait < 0) { spawn(r() < .06); wait = opt.every * (.3 + r() * 1.4) / (.6 + growth); }
      for (let i = list.length - 1; i >= 0; i--) { const m = list[i]; m.life += dt; m.x += m.vx * dt; m.y += m.vy * dt; if (m.y - m.l > H || m.life > 4) list.splice(i, 1); }
    }, draw() { for (const m of list) { const k = Math.hypot(m.vx, m.vy), dx = m.vx / k, dy = m.vy / k, fade = Math.min(1, m.life * 5) * clamp(1.25 - m.y / H, 0, 1);
        const lg = g.createLinearGradient(m.x, m.y, m.x - dx * m.l, m.y - dy * m.l); lg.addColorStop(0, hexA(opt.color, m.a * fade)); lg.addColorStop(.25, hexA(opt.tail, .45 * m.a * fade)); lg.addColorStop(1, hexA(opt.tail, 0));
        g.strokeStyle = lg; g.lineWidth = m.w; g.lineCap = 'round'; g.beginPath(); g.moveTo(m.x, m.y); g.lineTo(m.x - dx * m.l, m.y - dy * m.l); g.stroke(); glow(g, m.x, m.y, 7 + m.w * 5, opt.color, .8 * m.a * fade); } } };
}
/* generic drifting field: snow, petals, leaves, dust, embers */
function field(n, make, step, draw) {
  const a = []; for (let i = 0; i < n; i++) a.push(make(true));
  return { a, step(dt) { for (let i = 0; i < a.length; i++) if (step(a[i], dt)) a[i] = make(false); }, draw(show = 1) { const k = Math.floor(a.length * clamp(show, 0, 1)); for (let i = 0; i < k; i++) draw(a[i]); } };
}
let gustV = 0; const gust = v => { gustV = Math.min(2.4, gustV + v); };

/* ---------- WebGL sky ---------- */
let prog = null, uni = {};
const VS = 'attribute vec2 p;void main(){gl_Position=vec4(p,0.,1.);}';
const FSH = `precision highp float;uniform vec2 R;uniform float t;uniform float G;
float h1(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float v=0.,a=.5;mat2 m=mat2(1.6,1.2,-1.2,1.6);for(int i=0;i<5;i++){v+=a*ns(p);p=m*p;a*=.5;}return v;}
`;
function setShader(body) {
  prog = null; glc.style.display = body ? 'block' : 'none'; if (!body) return;
  if (!gl) gl = glc.getContext('webgl', { antialias: false, alpha: false, preserveDrawingBuffer: true, powerPreference: 'low-power' });
  if (!gl) { glc.style.display = 'none'; return; }
  const mk = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) { console.error(gl.getShaderInfoLog(o)); return null; } return o; };
  const v = mk(gl.VERTEX_SHADER, VS), f = mk(gl.FRAGMENT_SHADER, FSH + body); if (!v || !f) return;
  prog = gl.createProgram(); gl.attachShader(prog, v); gl.attachShader(prog, f); gl.linkProgram(prog); gl.useProgram(prog);
  const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  const l = gl.getAttribLocation(prog, 'p'); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, 2, gl.FLOAT, false, 0, 0);
  uni = { R: gl.getUniformLocation(prog, 'R'), t: gl.getUniformLocation(prog, 't'), G: gl.getUniformLocation(prog, 'G') };
}
function drawShader() {
  if (!prog) return; gl.viewport(0, 0, glc.width, glc.height); gl.uniform2f(uni.R, glc.width, glc.height); gl.uniform1f(uni.t, T); gl.uniform1f(uni.G, growth); gl.drawArrays(gl.TRIANGLES, 0, 3);
}

/* ---------- lifecycle ---------- */
function fit() {
  W = window.innerWidth || 1; H = window.innerHeight || 1; DPR = Math.min(window.devicePixelRatio || 1, 1.5);
  cvs.width = Math.round(W * DPR); cvs.height = Math.round(H * DPR);
  const q = .5; glc.width = Math.max(1, Math.round(W * q)); glc.height = Math.max(1, Math.round(H * q));
}
function build() { fit(); if (!worlds[worldID]) return; world = worlds[worldID](); setShader(world.shader || null); document.body.style.background = world.base || '#000'; }
function paint(dt) {
  g.setTransform(DPR, 0, 0, DPR, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over';
  if (world.shader && prog) { drawShader(); g.clearRect(0, 0, W, H); }
  gustV *= Math.pow(.35, dt); world.draw(T, dt);
}
function frame(now) {
  raf = 0; if (!running) return; raf = requestAnimationFrame(frame);
  if (!last) last = now; const el = (now - last) / 1000; if (el < 1 / fps - .003) return; last = now;
  const dt = Math.min(.05, el); T += dt; if (world) paint(dt);
}
function play(on) { running = on && !frozen; last = 0; if (running && !raf) raf = requestAnimationFrame(frame); }
let rebuildTimer = 0;
window.addEventListener('resize', () => { clearTimeout(rebuildTimer); rebuildTimer = setTimeout(() => { build(); if (world) paint(1 / 60); }, 60); });

window.World = {
  set(o) {
    if (o.growth !== undefined) { const v = clamp(o.growth, 0, 1); const jump = Math.abs(v - growth) > .04; growth = v; if (jump && world && world.regrow && o.id === undefined) world.regrow(); }
    if (o.power !== undefined) power = clamp(o.power, .2, 1.6);
    if (o.fps) fps = o.fps;
    if (o.freeze !== undefined) frozen = !!o.freeze;
    if (o.id !== undefined && (o.id !== worldID || !world)) { worldID = o.id; T = 40; build(); warm(); }
    if (o.play !== undefined) play(o.play);
    if (!running && world) paint(1 / 60);
    return worldID;
  },
  pulse(kind) { if (world && world.pulse) world.pulse(kind); },
  ids() { return Object.keys(worlds); }, time() { return T; }
};
/* a few silent seconds so particles are already everywhere on the first frame */
function warm() { if (!world) return; for (let i = 0; i < 90; i++) { T += 1 / 30; if (world.step) world.step(1 / 30); } paint(1 / 60); }

// The stage: one camera, the library behind, the book in front, and light that costs nothing while nothing moves.
import * as THREE from 'three';
import { room as lampRoom } from './stuff.js';

export const ease = { inOut: t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2, out: t => 1 - Math.pow(1 - t, 3), in: t => t * t * t, back: t => { const c = 1.25; return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2); }, soft: t => t * t * (3 - 2 * t), line: t => t };

const FS = `varying vec2 vUv; void main(){ vUv=uv; gl_Position=vec4(position.xy,0.,1.); }`;

export class Stage {
  constructor(el, { quality = 1 } = {}) {
    this.el = el; this.quality = quality; this.loop = this.loop.bind(this); this.awake = false; this.until = 0;
    const r = this.renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance', alpha: false }); r.setClearColor('#0b0705'); el.append(r.domElement); r.domElement.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none';
    r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; r.toneMapping = THREE.NeutralToneMapping; r.toneMappingExposure = 1.0;        // paintings keep the colours they were painted in
    r.autoClear = false;
    this.back = new THREE.Scene(); this.front = new THREE.Scene(); this.env = lampRoom(r); this.back.environment = this.front.environment = this.env; this.back.background = new THREE.Color('#0b0705');
    this.camera = new THREE.PerspectiveCamera(23, 1, 0.1, 90); this.camera.position.set(0, 0, 14.4);
    // light on the book in the hand
    this.hand = new THREE.DirectionalLight('#fff0d6', 2.1); this.hand.position.set(-3.2, 4.2, 7); this.front.add(this.hand, this.hand.target); this.fill = new THREE.HemisphereLight('#ffe9cc', '#6b4427', 0.75); this.front.add(this.fill);
    // the library goes out of focus while a book is read
    const q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); q.frustumCulled = false; this.quad = q; this.flat = new THREE.Scene(); this.flat.add(q); this.ortho = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    this.blurM = new THREE.ShaderMaterial({ uniforms: { t: { value: null }, d: { value: new THREE.Vector2() } }, vertexShader: FS, depthTest: false, depthWrite: false, toneMapped: false, fragmentShader: `uniform sampler2D t; uniform vec2 d; varying vec2 vUv; void main(){ vec4 c=texture2D(t,vUv)*.2042; c+=(texture2D(t,vUv+d*1.4117)+texture2D(t,vUv-d*1.4117))*.2989; c+=(texture2D(t,vUv+d*3.2941)+texture2D(t,vUv-d*3.2941))*.0923; c+=(texture2D(t,vUv+d*5.1765)+texture2D(t,vUv-d*5.1765))*.0068; gl_FragColor=c; }` });
    this.mixM = new THREE.ShaderMaterial({ uniforms: { a: { value: null }, b: { value: null }, k: { value: 0 }, dim: { value: 1 }, asp: { value: 1 } }, vertexShader: FS, depthTest: false, depthWrite: false, fragmentShader: `uniform sampler2D a,b; uniform float k,dim,asp; varying vec2 vUv; void main(){ vec3 c=mix(texture2D(a,vUv).rgb,texture2D(b,vUv).rgb,k); vec2 q=(vUv-.5)*vec2(min(asp,1.4),1.); float v=1.-smoothstep(.34,.98,length(q))*.72; gl_FragColor=vec4(c*v*dim,1.);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }` });
    this.focus = 0; this.dim = 1; this.stale = true; this.moving = new Set(); this.each = new Set(); this.last = 0; this.frames = 0;
    this.size(); addEventListener('resize', () => this.size());
    r.domElement.addEventListener('webglcontextlost', e => { e.preventDefault(); this.lost = true; }); r.domElement.addEventListener('webglcontextrestored', () => { this.lost = false; location.reload(); });
  }

  size() {
    const w = Math.max(1, this.el.clientWidth), h = Math.max(1, this.el.clientHeight), d = Math.min(devicePixelRatio || 1, 2) * this.quality; this.w = w; this.h = h; this.renderer.setPixelRatio(d); this.renderer.setSize(w, h, false); this.camera.aspect = w / h; this.camera.updateProjectionMatrix();
    const k = Math.min(1, 1.5 / d) * d, make = (a, b, s) => new THREE.WebGLRenderTarget(Math.max(2, Math.round(a)), Math.max(2, Math.round(b)), { type: THREE.HalfFloatType, samples: s });
    for (const t of [this.A, this.B, this.C]) t && t.dispose(); this.A = make(w * k, h * k, this.quality < 0.8 ? 0 : 4); this.B = make(w * k / 4, h * k / 4, 0); this.C = make(w * k / 4, h * k / 4, 0); this.stale = true; this.onsize && this.onsize(); this.wake();
  }

  /** Something runs from 0 to 1. */
  tween(seconds, fn, e = ease.inOut, wait = 0) { return new Promise(done => { const t = { t: -wait, d: Math.max(0.001, seconds / (this.speed || 1)), fn, e, done }; if (wait <= 0) fn(e(0), 0); this.moving.add(t); this.wake(); }); }
  stop(t) { this.moving.clear(); }
  wake(seconds = 0.3) { this.until = Math.max(this.until, performance.now() + seconds * 1000); if (!this.awake) { this.awake = true; this.last = 0; requestAnimationFrame(this.loop); } }

  loop(now) {
    if (this.lost) { this.awake = false; return; }
    if (this.last) this.pulse(now - this.last);
    const dt = (this.last ? Math.min(0.05, (now - this.last) / 1000) : 1 / 60) * (this.rate || 1); this.last = now;
    for (const m of [...this.moving]) { m.t += dt; if (m.t < 0) continue; const k = Math.min(1, m.t / m.d); m.fn(m.e(k), k); if (k >= 1) { this.moving.delete(m); m.done(); } }
    for (const f of this.each) if (f(dt, now / 1000)) this.until = Math.max(this.until, now + 200);
    this.draw();
    if (this.moving.size || now < this.until) requestAnimationFrame(this.loop); else this.awake = false;
  }

  /** On a slow machine everything is drawn a little coarser, so that it still moves like paper. */
  pulse(ms) {
    if (this.quality <= 0.5 || ms > 1000) return; const l = this.beats || (this.beats = []); l.push(ms); if (l.length < 45) return; l.sort((a, b) => a - b); const mid = l[22]; this.beats = []; if (mid > 27) { this.quality = Math.max(0.5, this.quality * 0.74); this.size(); }
  }

  draw() {
    const r = this.renderer, q = this.quad; this.frames++;
    if (this.stale || this.live) {
      if (this.shade) { r.shadowMap.needsUpdate = true; this.shade = false; }
      const tm = r.toneMapping; r.setRenderTarget(this.A); r.clear(); r.render(this.back, this.camera); if (this.gate) { r.clearDepth(); r.render(this.gate, this.camera); }
      if (this.focus > 0.002) { q.material = this.blurM; let src = this.A.texture; for (let i = 0; i < 3; i++) { const s = 1 + i * 0.9; for (const [t, x, y] of [[this.B, s, 0], [this.C, 0, s]]) { this.blurM.uniforms.t.value = src; this.blurM.uniforms.d.value.set(x / this.B.width, y / this.B.height); r.setRenderTarget(t); r.render(this.flat, this.ortho); src = t.texture; } } }
      r.setRenderTarget(null); r.toneMapping = tm; this.stale = false;
    }
    r.clear(); const u = this.mixM.uniforms; u.a.value = this.A.texture; u.b.value = this.C.texture; u.k.value = this.focus; u.dim.value = this.dim; u.asp.value = this.w / this.h; q.material = this.mixM; r.render(this.flat, this.ortho); r.clearDepth();
    if (this.front.userData.shown) r.render(this.front, this.camera);
  }

  /** Makes everything ready before anyone looks: the first step must not stumble. */
  ready() { const r = this.renderer; for (const s of [this.back, this.gate, this.front]) if (s) r.compile(s, this.camera); this.stale = true; this.draw(); }

  /** How far away the camera has to be to see so much. */
  far(w, h) { const v = 2 * Math.tan(this.camera.fov * Math.PI / 360), a = this.w / this.h; return Math.max(h / v, w / v / a); }
}

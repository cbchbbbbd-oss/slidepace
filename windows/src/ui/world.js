// The moving background: the same worlds and the same shader as on the iPad.
const HEAD = `#version 300 es
precision highp float; precision highp int; precision highp sampler2D;
uniform sampler2D img, m1, m2, noi, spr;
#define TEXL(t,uv,l) textureLod(t,uv,l)
#define T_ARGS
#define T_PASS
#define constant_
#define U_ U
#define Part_ Part
#define atan2(y,x) atan(y,x)
`;
const DEFAULT = { focus: [0.5, 0.5], zoom: 1.05, pivot: 0.35, flowPeriod: 6, rippleSize: 1, horizon: 0.5, twinkleGrid: 26, twinkleSpeed: 1, glowWave: 1, starScale: 34, starSky: 0.055, curtainY: 0.45, fogScale: 2, fogSpeed: 0.02, fogNear: 0.2, fogFar: 0.9, fogHigh: 1, fogColor: [0.7, 0.75, 0.8], raysReach: 0.7, raysSpeed: 0.05, raysFrom: [0.5, 0], raysColor: [1, 0.95, 0.8], breatheAt: [0.5, 0.5], breatheSize: 0.1, exposure: 1, contrast: 1, saturation: 1, vignette: 0.35, shade: 1, partSize: 1, partSpeed: 1, wind: 1, partColor: [1, 1, 1], partColor2: [1, 1, 1], partSpread: 0.02 };
const later = ms => new Promise(r => setTimeout(r, ms)), WEAK = /swiftshader|basic render|llvmpipe|software/i;
export class World {
  /**
   * The painter is made ready on the side: on some laptops Windows takes seconds to translate it the first time, and nobody should wait for a background.
   * Until then the still picture is there, and again if the graphics card is taken away for a moment (a new driver, a laptop that slept).
   */
  static async make(canvas, common) {
    const w = new World(); w.c = canvas; w.common = common; const gl = w.gl = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'low-power', preserveDrawingBuffer: false }); if (!gl) throw new Error('no WebGL'); const who = gl.getExtension('WEBGL_debug_renderer_info'); w.weak = WEAK.test(String(who && gl.getParameter(who.UNMASKED_RENDERER_WEBGL)));
    Object.assign(w, { time: 9, level: w.weak ? 0.6 : 1, mark: 0, awake: true, rests: true, still: 0 }); canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); w.lost = true; canvas.style.opacity = 0; }); canvas.addEventListener('webglcontextrestored', async () => { w.on = null; try { await w.ready(); w.lost = false; if (w.shown_ && await w.show(w.shown_)) canvas.style.opacity = 1; } catch (e) { console.warn('world', e.message); } });
    await w.ready(); return w;
  }
  async ready() {
    const gl = this.gl, side = gl.getExtension('KHR_parallel_shader_compile'), begin = (v, f) => { const p = gl.createProgram(), l = [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]].map(([k, s]) => { const o = gl.createShader(k); gl.shaderSource(o, s); gl.compileShader(o); gl.attachShader(p, o); return o; }); gl.linkProgram(p); return { p, l }; }, done = async q => { while (side && !gl.isContextLost() && !gl.getProgramParameter(q.p, side.COMPLETION_STATUS_KHR)) await later(40); if (!gl.getProgramParameter(q.p, gl.LINK_STATUS)) throw new Error([...q.l.map(o => gl.getShaderInfoLog(o)), gl.getProgramInfoLog(q.p)].filter(Boolean).join('\n') || 'lost'); for (const o of q.l) gl.deleteShader(o); return q.p; };
    const body = HEAD + this.common.replace('const float PI', 'uniform U u;\nconst float PI'), pic = begin(`#version 300 es
void main(){ vec2 q=vec2((gl_VertexID==1)?3.:-1.,(gl_VertexID==2)?3.:-1.); gl_Position=vec4(q,0,1); }`, body + 'out vec4 o_; void main(){ vec2 p=vec2(gl_FragCoord.x, u.size.y-gl_FragCoord.y)/u.size; o_=vec4(worldColor(p),1.); }');
    const air = begin(body + `out vec2 q_; flat out vec4 a_; out vec2 at_;
void main(){ int c=gl_VertexID; vec2 q=vec2((c==1||c==2||c==4)?1.:-1.,(c==2||c==4||c==5)?1.:-1.); Part o=partAt(gl_InstanceID,u); vec2 at=o.at+q.x*o.axisX+q.y*o.axisY; q_=q; at_=at; a_=vec4(o.depth,o.alpha,o.seed,o.turn); gl_Position=vec4(at.x*2.-1.,1.-at.y*2.,0,1); }`,
    body + `in vec2 q_; flat in vec4 a_; in vec2 at_; out vec4 o_;
void main(){ Part o; o.depth=a_.x;o.alpha=a_.y;o.seed=a_.z;o.turn=a_.w; o_=partColor(q_,o,TEXL(m1,cover(at_,u),0.).xyz,u); }`);
    this.pic = await done(pic); this.air = await done(air); this.places = new Map();
    const n = new Uint8Array(262144); let s = 1234567; for (let i = 0; i < n.length; i++) { s = (Math.imul(s, 1103515245) + 12345) & 0x7fffffff; n[i] = (s >> 16) & 255; } this.tex = { noi: this.texture(n, 256, false, true), none: this.texture(new Uint8Array([0, 0, 0, 255]), 1) };
  }
  /** Waits until what was drawn is really there, so that no black picture flashes up. */
  async seen(most = 6000) { const gl = this.gl, f = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0), end = performance.now() + most; gl.flush(); while (f && performance.now() < end && !gl.isContextLost() && gl.getSyncParameter(f, gl.SYNC_STATUS) !== gl.SIGNALED) await later(16); if (f) gl.deleteSync(f); }
  texture(src, size = 0, mip = false, repeat = false) { const gl = this.gl, t = gl.createTexture(), w = repeat ? gl.REPEAT : gl.CLAMP_TO_EDGE; gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); if (size) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, size, size, 0, gl.RGBA, gl.UNSIGNED_BYTE, src); else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, src); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, w); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, w); if (mip) gl.generateMipmap(gl.TEXTURE_2D); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR); return t; }
  async show(w) {
    const mark = ++this.mark, one = async (u, mip) => { if (!u) return this.tex.none; const i = new Image(); i.src = u.startsWith('mine/') ? u : 'worlds/' + u; await i.decode(); return Object.assign(this.texture(i, 0, mip), { size: [i.naturalWidth, i.naturalHeight] }); }, l = await Promise.all([one(w.image, true), one(w.map1), one(w.map2), one(w.sprite, true)]);
    if (mark !== this.mark) { for (const t of l) if (t !== this.tex.none) this.gl.deleteTexture(t); return false; } for (const t of this.on ?? []) if (t !== this.tex.none) this.gl.deleteTexture(t); this.on = l; this.shown_ = w; this.w = { ...DEFAULT, ...w.values, image: l[0].size, also: w.also ?? [] }; this.draw(); await this.seen(); if (mark !== this.mark) return false; this.wake(); return true;
  }
  /** Other weather, other light, the same picture. */
  tune(w) { if (this.w) { this.shown_ = w; this.w = { ...DEFAULT, ...w.values, image: this.w.image, also: w.also ?? [] }; this.wake(); } }
  /**
   * Every knob of the painter is turned for every picture. One that a world does not mention stands at zero:
   * the graphics card keeps the last value of each, and the pixels of one world or the rain on the window of another would otherwise stay on all that come after.
   */
  use(p, P) {
    const gl = this.gl, from = { img: this.on[0], m1: this.on[1], m2: this.on[2], noi: this.tex.noi, spr: this.on[3] }; gl.useProgram(p); let i = 0;
    for (const k of this.knobs(p)) {
      if (k.name in from) { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, from[k.name]); gl.uniform1i(k.at, i++); continue; }
      const v = P[k.name], n = (q, d = 0) => Number.isFinite(q) ? q : d; if (k.size === 1) gl.uniform1f(k.at, n(Array.isArray(v) ? v[0] : v)); else if (k.size === 2) gl.uniform2f(k.at, n(v?.[0]), n(v?.[1])); else gl.uniform3f(k.at, n(v?.[0]), n(v?.[1]), n(v?.[2]));
    }
  }
  /** All the knobs a painter really has, asked of the painter itself. */
  knobs(p) { const gl = this.gl; let l = this.places.get(p); if (!l) { l = []; const size = { [gl.FLOAT_VEC2]: 2, [gl.FLOAT_VEC3]: 3 }; for (let i = 0, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i < n; i++) { const a = gl.getActiveUniform(p, i); l.push({ name: a.name.replace(/^u\./, ''), size: size[a.type] ?? 1, at: gl.getUniformLocation(p, a.name) }); } this.places.set(p, l); } return l; }
  draw() {
    if (!this.w || this.lost) return; const c = this.c, gl = this.gl, k = Math.min(devicePixelRatio, 1.5) * this.level, W = Math.max(2, Math.round(c.clientWidth * k)), H = Math.max(2, Math.round(c.clientHeight * k)); if (c.width !== W || c.height !== H) { c.width = W; c.height = H; } const force = this.power ?? 1, m = (this.w.move ?? 0.010) * (0.4 + 0.6 * force), t = this.time, P = { ...this.w, size: [W, H], time: t, growth: this.growth ?? 0.75, beat: 99, beatGain: 1, drift: [Math.sin(t * 0.17) * m, Math.sin(t * 0.13 + 1) * m * 0.55] };
    gl.viewport(0, 0, W, H); gl.disable(gl.BLEND); this.use(this.pic, P); gl.drawArrays(gl.TRIANGLES, 0, 3); for (const layer of [{}, ...P.also]) { const Q = { ...P, ...layer }; if (Q.kind > 0 && Q.count > 0) { gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); this.use(this.air, Q); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, Math.max(1, Math.round(Q.count * (0.45 + 0.55 * force)))); } } this.drawn = (this.drawn ?? 0) + 1;
  }
  /** It moves while he looks at it, and comes to rest when nothing happens: a laptop on its battery thanks for that. */
  wake() { this.still = 0; if (!this.run && this.awake) { this.run = true; this.last = performance.now(); requestAnimationFrame(x => this.frame(x)); } }
  sleep(on) { this.awake = !on; if (!on) this.wake(); }
  frame(now) {
    if (!this.awake || this.lost) { this.run = false; return; } const dt = Math.min(0.1, (now - this.last) / 1000); if (dt < (this.weak ? 1 / 9 : 1 / ((this.frames ?? 30) + 1))) { requestAnimationFrame(x => this.frame(x)); return; } this.last = now; this.still += dt; const slow = this.rests && this.still > (this.weak ? 6 : 20) ? Math.max(0, 1 - (this.still - (this.weak ? 6 : 20)) / 3) : 1; this.time += dt * slow * (this.speed ?? 1); this.draw(); this.pace();
    if (slow <= 0) { this.run = false; return; } requestAnimationFrame(x => this.frame(x));
  }
  /** How long the graphics card really takes; when it is too long, the background is drawn a little coarser and the app stays quick. */
  pace() {
    const gl = this.gl; if (!this.fence) { this.fence = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0); this.since = performance.now(); gl.flush(); return; } if (gl.getSyncParameter(this.fence, gl.SYNC_STATUS) !== gl.SIGNALED && performance.now() - this.since < 1000) return;
    const took = performance.now() - this.since; gl.deleteSync(this.fence); this.fence = null; const slow = took > 75; this.late = slow ? (this.late ?? 0) + 1 : 0; this.good = slow ? 0 : (this.good ?? 0) + 1;
    if (this.late > 3 && this.level > 0.45) { this.level *= 0.85; this.late = 0; this.trust = Math.min(20000, (this.trust ?? 240) * 2); }
    // one bad moment (another program, a big file) does not make it a slow laptop: after half a minute that went well it is drawn finer again, and whenever that was too early it waits twice as long
    else if (this.good > (this.trust ?? 240) && this.level < 1 && !this.weak) { this.level = Math.min(1, this.level / 0.85); this.good = 0; }
  }
}

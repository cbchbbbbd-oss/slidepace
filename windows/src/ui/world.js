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
export class World {
  constructor(canvas, common) {
    this.c = canvas; const gl = this.gl = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'low-power', preserveDrawingBuffer: false }); if (!gl) throw new Error('no WebGL'); const sh = (k, s) => { const o = gl.createShader(k); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(o)); return o; }, link = (v, f) => { const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, v)); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, f)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p)); return p; };
    const body = HEAD + common.replace('const float PI', 'uniform U u;\nconst float PI'); this.pic = link(`#version 300 es
void main(){ vec2 q=vec2((gl_VertexID==1)?3.:-1.,(gl_VertexID==2)?3.:-1.); gl_Position=vec4(q,0,1); }`, body + 'out vec4 o_; void main(){ vec2 p=vec2(gl_FragCoord.x, u.size.y-gl_FragCoord.y)/u.size; o_=vec4(worldColor(p),1.); }');
    this.air = link(body + `out vec2 q_; flat out vec4 a_; out vec2 at_;
void main(){ int c=gl_VertexID; vec2 q=vec2((c==1||c==2||c==4)?1.:-1.,(c==2||c==4||c==5)?1.:-1.); Part o=partAt(gl_InstanceID,u); vec2 at=o.at+q.x*o.axisX+q.y*o.axisY; q_=q; at_=at; a_=vec4(o.depth,o.alpha,o.seed,o.turn); gl_Position=vec4(at.x*2.-1.,1.-at.y*2.,0,1); }`,
    body + `in vec2 q_; flat in vec4 a_; in vec2 at_; out vec4 o_;
void main(){ Part o; o.depth=a_.x;o.alpha=a_.y;o.seed=a_.z;o.turn=a_.w; o_=partColor(q_,o,TEXL(m1,cover(at_,u),0.).xyz,u); }`);
    const n = new Uint8Array(262144); let s = 1234567; for (let i = 0; i < n.length; i++) { s = (Math.imul(s, 1103515245) + 12345) & 0x7fffffff; n[i] = (s >> 16) & 255; } this.tex = { noi: this.texture(n, 256, false, true), none: this.texture(new Uint8Array([0, 0, 0, 255]), 1) }; this.places = new Map(); this.time = 9; this.level = 1; this.mark = 0; this.awake = true; this.rests = true; this.still = 0; canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); this.lost = true; });
  }
  texture(src, size = 0, mip = false, repeat = false) { const gl = this.gl, t = gl.createTexture(), w = repeat ? gl.REPEAT : gl.CLAMP_TO_EDGE; gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); if (size) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, size, size, 0, gl.RGBA, gl.UNSIGNED_BYTE, src); else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, src); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, w); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, w); if (mip) gl.generateMipmap(gl.TEXTURE_2D); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR); return t; }
  async show(w) {
    const mark = ++this.mark, one = async (u, mip) => { if (!u) return this.tex.none; const i = new Image(); i.src = 'worlds/' + u; await i.decode(); return Object.assign(this.texture(i, 0, mip), { size: [i.naturalWidth, i.naturalHeight] }); }, l = await Promise.all([one(w.image, true), one(w.map1), one(w.map2), one(w.sprite, true)]);
    if (mark !== this.mark) { for (const t of l) if (t !== this.tex.none) this.gl.deleteTexture(t); return false; } for (const t of this.on ?? []) if (t !== this.tex.none) this.gl.deleteTexture(t); this.on = l; this.w = { ...DEFAULT, ...w.values, image: l[0].size, also: w.also ?? [] }; this.wake(); return true;
  }
  use(p, P) { const gl = this.gl; gl.useProgram(p); let i = 0; for (const [k, t] of [['img', this.on[0]], ['m1', this.on[1]], ['m2', this.on[2]], ['noi', this.tex.noi], ['spr', this.on[3]]]) { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, t); const l = this.where(p, k); if (l) gl.uniform1i(l, i); i++; } for (const [k, v] of Object.entries(P)) { if (k === 'also') continue; const l = this.where(p, 'u.' + k); if (!l) continue; if (Array.isArray(v)) v.length === 2 ? gl.uniform2fv(l, v) : gl.uniform3fv(l, v); else gl.uniform1f(l, v); } }
  where(p, k) { let m = this.places.get(p); if (!m) this.places.set(p, m = {}); return k in m ? m[k] : (m[k] = this.gl.getUniformLocation(p, k)); }
  draw() {
    if (!this.w || this.lost) return; const c = this.c, gl = this.gl, k = Math.min(devicePixelRatio, 1.5) * this.level, W = Math.max(2, Math.round(c.clientWidth * k)), H = Math.max(2, Math.round(c.clientHeight * k)); if (c.width !== W || c.height !== H) { c.width = W; c.height = H; } const m = this.w.move ?? 0.010, t = this.time, P = { ...this.w, size: [W, H], time: t, growth: this.growth ?? 0.75, beat: 99, beatGain: 1, drift: [Math.sin(t * 0.17) * m, Math.sin(t * 0.13 + 1) * m * 0.55] };
    gl.viewport(0, 0, W, H); gl.disable(gl.BLEND); this.use(this.pic, P); gl.drawArrays(gl.TRIANGLES, 0, 3); for (const layer of [{}, ...P.also]) { const Q = { ...P, ...layer }; if (Q.kind > 0 && Q.count > 0) { gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); this.use(this.air, Q); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, Math.round(Q.count)); } } this.drawn = (this.drawn ?? 0) + 1;
  }
  /** It moves while he looks at it, and comes to rest when nothing happens: a laptop on its battery thanks for that. */
  wake() { this.still = 0; if (!this.run && this.awake) { this.run = true; this.last = performance.now(); requestAnimationFrame(x => this.frame(x)); } }
  sleep(on) { this.awake = !on; if (!on) this.wake(); }
  frame(now) {
    if (!this.awake || this.lost) { this.run = false; return; } const dt = Math.min(0.1, (now - this.last) / 1000); if (dt < 1 / 31) { requestAnimationFrame(x => this.frame(x)); return; } this.last = now; this.still += dt; const slow = this.rests && this.still > 20 ? Math.max(0, 1 - (this.still - 20) / 3) : 1; this.time += dt * slow; const a = performance.now(); this.draw(); this.gl.flush(); const cost = performance.now() - a; if (cost > 22 && this.level > 0.5) this.level *= 0.9;
    if (slow <= 0) { this.run = false; return; } requestAnimationFrame(x => this.frame(x));
  }
}

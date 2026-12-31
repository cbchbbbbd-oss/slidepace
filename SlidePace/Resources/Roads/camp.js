// A resting place, alive: the painting stays as it was painted, and in it only what lives moves. Fire and embers, smoke and steam, the light of lamps, branches in the wind, water, an animal
// that lifts its head or eats, a bird that comes and goes. The laptop and the iPad draw with this one file. What moves where stands in camps.json; `<camp>-life.webp` says how much each spot
// belongs to the wind (red) and to the water (green).
//   const c = SlideCamp.start(glCanvas, overCanvas, { picture, map, life, air }); c.still(true); c.stop();
(function (root) {
  const VS = 'attribute vec2 a;varying vec2 v;uniform vec4 U;void main(){v=vec2(a.x*.5+.5,.5-a.y*.5)*U.xy+U.zw;gl_Position=vec4(a,0.,1.);}';
  const FS = `precision highp float;varying vec2 v;uniform sampler2D P,M;uniform float T,K;uniform vec4 B[8],Q[8];uniform vec4 F[3];uniform vec3 H;uniform vec4 L[5];uniform vec4 S[5];uniform vec4 W[2];
float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){return n(p)*.55+n(p*2.03+7.1)*.3+n(p*4.1+3.7)*.15;}
void main(){vec2 p=v;const float A=1.7778;vec4 m=texture2D(M,p);
 // animals, lanterns: a soft circle around a joint turns a little, everything outside it keeps still
 for(int i=0;i<8;i++){vec4 b=B[i],q=Q[i];if(b.z<=0.)continue;vec2 d=(p-b.xy)/b.zw;float w=1.-smoothstep(.42,1.,length(d));if(w<=0.)continue;vec2 r=(p-q.xy)*vec2(A,1.);
  if(q.w>1.5){p-=vec2(0.,q.z)*w;}else if(q.w>.5){p=q.xy+(p-q.xy)/(1.+vec2(q.z*.5,q.z)*w);}else{float a=-q.z*w,c=cos(a),s=sin(a);r=vec2(c*r.x-s*r.y,s*r.x+c*r.y);p=q.xy+r/vec2(A,1.);}}
 // wind: slow gusts over the picture, small leaves of their own on top
 float gust=.55+.75*n(vec2(p.x*1.6-T*.16,T*.05));vec2 o=vec2(sin(T*1.05+p.x*17.+n(p*9.)*5.)+.45*sin(T*2.3+p.y*41.+p.x*23.),.5*sin(T*1.35+p.x*29.+n(p*13.+4.)*6.))*.00165*gust*m.r;
 o+=vec2(n(p*46.+T*.7)-.5,n(p*46.+31.-T*.6)-.5)*.0021*gust*m.r;
 // water: flat ripples, tighter the farther away they are
 float z=1.+3.*(1.-p.y);o+=vec2(sin(p.y*190.*z*.5+T*1.5+n(p*vec2(14.,60.)+T*.3)*5.),.35*sin(p.y*240.+p.x*30.-T*1.1))*.00125*m.g;
 // smoke that is painted there winds upwards
 for(int i=0;i<5;i++){vec4 s=S[i];if(s.z<=0.)continue;vec2 d=(p-s.xy)*vec2(A,1.);float hi=s.z*.15,y=-d.y/hi,w=smoothstep(-.02,.12,y)*(1.-smoothstep(.75,1.15,y))*(1.-smoothstep(.2,.5,abs(d.x)/(hi*(.35+.5*max(y,0.)))));o.x+=s.w*w*(n(vec2(d.x*34.,d.y*30./max(s.z,.5)+T*1.1))-.5)*.0085*min(1.3,s.z);}
 // fire: what is painted there licks upwards
 float warm=0.;vec3 flame=vec3(0.);for(int i=0;i<3;i++){vec4 f=F[i];if(f.z<=0.)continue;vec2 d=vec2((p.x-f.x)/f.z*2.,(f.y-p.y)/f.w);float w=(1.-smoothstep(.75,1.25,abs(d.x)))*smoothstep(-.12,.08,d.y)*(1.-smoothstep(.95,1.5,d.y));if(w>0.){float up=clamp(d.y,0.,1.4);vec2 k=vec2(d.x*2.1,d.y*1.7-T*1.55);o+=vec2((fbm(k+9.)-.5)*.42*f.z,(fbm(k)-.42)*.34*f.w)*w*(.25+up)*(i==0?H.x:i==1?H.y:H.z);
   float t=fbm(vec2(d.x*2.6+sin(T*.9+float(i))*.25,d.y*1.5-T*1.9))+.35*n(vec2(d.x*6.,d.y*3.-T*3.1)),e=t*(1.12-abs(d.x)*.95)-d.y*.62-.12,a=smoothstep(.1,.42,e)*w;flame+=mix(vec3(.95,.28,.04),vec3(1.,.82,.38),smoothstep(.22,.62,e))*a*.55;}}
 vec3 c=texture2D(P,p+o).rgb;float l=dot(c,vec3(.3,.59,.11));
 // painted fire keeps its logs dark: only what burns is lifted
 for(int i=0;i<3;i++){vec4 f=F[i];if(f.z<=0.)continue;float fl=.72+.28*n(vec2(T*3.3+float(i)*9.,1.))+.18*(n(vec2(T*8.1,float(i)))-.5);vec2 d=(v-vec2(f.x,f.y-f.w*.4))*vec2(A,1.);float r=length(d)/(f.z*2.6);warm+=exp(-r*r)*(fl-.78);float hot=smoothstep(.1,.5,c.r-c.b)*smoothstep(.3,.7,c.r);vec2 b=vec2((v.x-f.x)/f.z*2.,(f.y-v.y)/f.w);float in_=(1.-smoothstep(.8,1.3,abs(b.x)))*smoothstep(-.3,.05,b.y)*(1.-smoothstep(1.,1.6,b.y));c*=1.+hot*in_*(fl-.8)*1.1;}
 c+=flame*(1.-.45*l);c*=1.+vec3(1.,.72,.42)*warm*(1.15-.6*l)*K;
 for(int i=0;i<5;i++){vec4 g=L[i];if(g.z<=0.)continue;vec2 d=(v-g.xy)*vec2(A,1.);float r=length(d)/g.z,fl=.6*n(vec2(T*1.7+g.w*13.,g.w))+.4*n(vec2(T*5.3,g.w*7.))-.5;c*=1.+vec3(1.,.8,.5)*exp(-r*r*.75)*fl*.42*K;}
 // stars and the windows of a far town
 for(int i=0;i<2;i++){vec4 q=W[i];if(q.z<=q.x||v.x<q.x||v.x>q.z||v.y<q.y||v.y>q.w)continue;float near=min(min(v.x-q.x,q.z-v.x),min(v.y-q.y,q.w-v.y)),a=smoothstep(0.,.03,near)*smoothstep(.3,.62,l);c*=1.+a*(n(floor(v*vec2(210.,118.))+vec2(T*1.1,-T*.7))-.45)*1.05;}
 gl_FragColor=vec4(c,1.);}`;
  const ease = x => x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x), rnd = s => { const x = Math.sin(s * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };
  /** What a joint does at the moment `t`: an animal looks up, waits, goes on eating; no two of them at the same time. */
  function move(kind, t, i, by) {
    const seed = i * 7.3 + 1, slot = (len) => { const x = t / len + rnd(seed), k = Math.floor(x); return [x - k, k]; };
    if (kind === 'eat') { const [x, k] = slot(11 + 5 * rnd(seed + 2)), up = ease((x - 0.12) / 0.09) * (1 - ease((x - (0.36 + 0.16 * rnd(k + seed))) / 0.1)), chew = (1 - up) * Math.sin(t * 5.2 + i) * 0.13 + up * Math.sin(t * 6.4) * 0.05; return by * (up + chew); }
    if (kind === 'nibble') { const [x] = slot(7), on = ease(x / 0.06) * (1 - ease((x - 0.62) / 0.06)); return by * (0.5 * Math.sin(t * 13) * on + 0.35 * Math.sin(t * 0.7)); }
    if (kind === 'look') { const [x, k] = slot(8 + 5 * rnd(seed + 4)), a = rnd(k * 3.1 + seed) * 2 - 1, b = rnd((k + 1) * 3.1 + seed) * 2 - 1; return by * (a + (b - a) * ease((x - 0.82) / 0.07)); }
    if (kind === 'ear') return by * (Math.max(0, Math.sin(t * 0.62 + i)) ** 3 * Math.sin(t * 5.1) + 0.3 * Math.sin(t * 0.8 + i));
    if (kind === 'tail') return by * (0.6 * Math.sin(t * 1.3 + i) + 0.4 * Math.sin(t * 3.7) * Math.max(0, Math.sin(t * 0.43)));
    if (kind === 'swing') return by * (0.65 * Math.sin(t * 1.12 + i * 2) + 0.35 * Math.sin(t * 0.71 + i)) * (0.6 + 0.4 * Math.sin(t * 0.13 + i));
    if (kind === 'breathe') return by * (0.5 - 0.5 * Math.cos(t * 1.45 + i));
    if (kind === 'bob') return by * (0.7 * Math.sin(t * 1.1 + i * 1.9) + 0.3 * Math.sin(t * 1.9 + i));
    return 0;
  }
  let sprite; const puff = () => { if (sprite) return sprite; sprite = document.createElement('canvas'); sprite.width = sprite.height = 96; const g = sprite.getContext('2d'), G = g.createRadialGradient(48, 48, 2, 48, 48, 47); G.addColorStop(0, 'rgba(244,244,248,.55)'); G.addColorStop(0.45, 'rgba(238,239,245,.24)'); G.addColorStop(1, 'rgba(236,238,244,0)'); g.fillStyle = G; g.fillRect(0, 0, 96, 96); return sprite; };

  function start(gl_, over, o) {
    const g = gl_.getContext('webgl', { antialias: false, alpha: false, powerPreference: 'low-power' }), c = over.getContext('2d'), life = o.life ?? {}, dark = life.night ? 1 : 0.62; let raf = 0, last = 0, begun = performance.now(), frozen = false, dead = false, u = {}, ready = false, flights = [], nextFlight = 2.5, held = 0;
    const pack = (l, n, f) => { const a = new Float32Array(n * 4); (l ?? []).slice(0, n).forEach((x, i) => a.set(f(x, i), i * 4)); return a; }, pc = x => x / 100;
    const B = pack(life.joints, 8, x => [pc(x[0]), pc(x[1]), pc(x[2]), pc(x[3])]), Fi = pack(life.fires, 3, x => x.slice(0, 4).map(pc)), Bars = [0, 1, 2].map(i => life.fires?.[i]?.[4] ?? 1), Li = pack(life.lamps, 5, (x, i) => [pc(x[0]), pc(x[1]), pc(x[2]) * 1.7778, i + 1]), Sm = pack(life.smoke, 5, x => [pc(x[0]), pc(x[1]), x[2], x[3] ?? 1]), Tw = pack(life.stars, 2, x => x.map(pc));
    function build() {
      const sh = (t, s) => { const x = g.createShader(t); g.shaderSource(x, s); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(x)); return x; }, p = g.createProgram(); g.attachShader(p, sh(g.VERTEX_SHADER, VS)); g.attachShader(p, sh(g.FRAGMENT_SHADER, FS)); g.linkProgram(p); if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p)); g.useProgram(p);
      g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW); const a = g.getAttribLocation(p, 'a'); g.enableVertexAttribArray(a); g.vertexAttribPointer(a, 2, g.FLOAT, false, 0, 0); for (const k of ['U', 'P', 'M', 'T', 'K', 'B', 'Q', 'F', 'L', 'S', 'W', 'H']) u[k] = g.getUniformLocation(p, k);
      const tex = (n, im) => { g.activeTexture(g.TEXTURE0 + n); g.bindTexture(g.TEXTURE_2D, g.createTexture()); for (const [k, x] of [[g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE], [g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE], [g.TEXTURE_MIN_FILTER, g.LINEAR], [g.TEXTURE_MAG_FILTER, g.LINEAR]]) g.texParameteri(g.TEXTURE_2D, k, x); if (im) g.texImage2D(g.TEXTURE_2D, 0, g.RGB, g.RGB, g.UNSIGNED_BYTE, im); else g.texImage2D(g.TEXTURE_2D, 0, g.RGB, 1, 1, 0, g.RGB, g.UNSIGNED_BYTE, new Uint8Array([0, 0, 0])); };
      tex(0, o.picture); tex(1, o.map?.naturalWidth || o.map?.width ? o.map : null); g.uniform1i(u.P, 0); g.uniform1i(u.M, 1); g.uniform4fv(u.B, B); g.uniform4fv(u.F, Fi); g.uniform3fv(u.H, Bars); g.uniform4fv(u.L, Li); g.uniform4fv(u.S, Sm); g.uniform4fv(u.W, Tw); g.uniform1f(u.K, dark); ready = true;
    }
    if (g) { try { build(); } catch (e) { console.warn('camp', e.message); } } gl_.addEventListener('webglcontextlost', e => { e.preventDefault(); ready = false; }); gl_.addEventListener('webglcontextrestored', () => { try { build(); } catch {} });
    /** The picture fills the page; what does not fit is cut off evenly. */
    let box = [1, 1, 0, 0, 1, 1]; function fit() { const w = Math.max(1, gl_.clientWidth), h = Math.max(1, gl_.clientHeight), d = Math.min(root.devicePixelRatio || 1, 2), k = Math.min(1, 1760 / (w * d)), R = (o.picture.naturalWidth || o.picture.width) / (o.picture.naturalHeight || o.picture.height), W = Math.max(w, h * R), H = W / R, pw = Math.round(w * d * k), ph = Math.round(h * d * k); if (gl_.width !== pw || gl_.height !== ph) { gl_.width = pw; gl_.height = ph; } if (over.width !== Math.round(w * d) || over.height !== Math.round(h * d)) { over.width = Math.round(w * d); over.height = Math.round(h * d); } box = [w / W, h / H, (1 - w / W) / 2, (1 - h / H) * (o.lean ?? 0.5), W, H, d, w, h]; }
    const X = x => (x / 100 - box[2]) * box[4], Y = y => (y / 100 - box[3]) * box[5];
    function smoke(t) { const im = puff(); (life.smoke ?? []).forEach(([x, y, k], j) => { const n = k > 0.9 ? 9 : 6, tall = k * 13, S = box[4] / 100; for (let i = 0; i < n; i++) { const a = (t / (4.2 + 1.7 * k) + i / n + rnd(j)) % 1, e = rnd(i * 3 + j * 11 + Math.floor(t / (4.2 + 1.7 * k) + i / n + rnd(j))), up = a ** 0.86, dx = (Math.sin(a * 5.2 + e * 6 + t * 0.35) * 0.9 + (e - 0.5) * 1.3) * k * (0.25 + up * 1.7) + up * up * k * 2.2 * Math.sin(t * 0.09 + j), r = (0.55 + 2.7 * up) * k * S * (0.8 + e * 0.5); c.globalAlpha = Math.sin(Math.PI * Math.min(1, a * 1.02)) * (0.2 + 0.1 * e) * (life.night ? 0.62 : 0.9); c.drawImage(im, X(x + dx) - r, Y(y - tall * up * 1.7778 * 0.56) - r, r * 2, r * 2); } }); c.globalAlpha = 1; }
    function mist(t) { const im = puff(); (life.mist ?? []).forEach(([x, y, w], j) => { for (let i = 0; i < 3; i++) { const S = box[4] / 100, dx = Math.sin(t * 0.035 + i * 2.1 + j) * w * 0.35, W = w * S * (0.8 + 0.25 * i); c.globalAlpha = (0.2 + 0.1 * Math.sin(t * 0.07 + i * 1.7 + j)) * (life.night ? 0.4 : 1); c.drawImage(im, X(x + dx + (i - 1) * w * 0.3) - W / 2, Y(y) - W * 0.13, W, W * 0.26); } }); c.globalAlpha = 1; }
    function sparks(t) { (life.fires ?? []).forEach(([x, y, w, h, , shut], j) => { if (h < 4.5 || shut) return; c.globalCompositeOperation = 'lighter'; for (let i = 0; i < 7; i++) { const L = 2.6 + rnd(i + j) * 2.4, q = t / L + rnd(i * 5 + j), a = q % 1, e = rnd(Math.floor(q) * 7 + i); if (e > 0.62) continue; const px = X(x + (e - 0.3) * w * 0.9 + Math.sin(a * 7 + e * 20) * 0.9 * a), py = Y(y - h * 0.5 - a * (h * 1.3 + 9)), r = Math.max(0.5, box[4] / 1500 * (1.5 - a)); c.globalAlpha = (1 - a) ** 1.4 * 0.9; c.fillStyle = a < 0.4 ? '#ffd48a' : '#ff8a3c'; c.beginPath(); c.arc(px, py, r, 0, 7); c.fill(); } c.globalCompositeOperation = 'source-over'; }); c.globalAlpha = 1; }
    /** Snow behind the panes of a window. */
    function snow(t) { if (!life.panes) return; c.save(); c.beginPath(); for (const [a, b, d, e] of life.panes) c.rect(X(a), Y(b), X(d) - X(a), Y(e) - Y(b)); c.clip(); c.fillStyle = '#fff'; for (let i = 0; i < 150; i++) { const z = rnd(i), v = 2.4 + z * 3.4, x = ((rnd(i + 200) * 60 - t * (0.5 + z * 0.6) + Math.sin(t * 0.5 + i) * 0.7) % 60 + 60) % 60, y = (rnd(i + 400) * 80 + t * v) % 80; c.globalAlpha = 0.35 + 0.5 * z; c.beginPath(); c.arc(X(x), Y(y), box[4] / 1000 * (0.7 + 1.7 * z), 0, 7); c.fill(); } c.restore(); c.globalAlpha = 1; }
    /** Birds: a few of them cross the open sky, turn away and are gone; then for a while there is nothing. */
    function birds(t, dt) {
      const s = life.sky; if (!s) return; nextFlight -= dt; if (nextFlight <= 0) { const dir = Math.random() < 0.5 ? 1 : -1, n = 1 + Math.floor(Math.random() * Math.random() * 7), y0 = s[1] + (0.25 + Math.random() * 0.55) * (s[3] - s[1]); flights.push({ at: 0, len: 15 + Math.random() * 9, dir, y0, bend: (Math.random() - 0.65) * (s[3] - s[1]) * 0.8, k: 0.55 + Math.random() * 0.6, l: Array.from({ length: n }, (_, i) => [((i + 1) >> 1) * 2.1 + Math.random() * 0.7, (i % 2 ? 1 : -1) * ((i + 1) >> 1) * 1.15 + Math.random() * 0.5, Math.random() * 6, 7.4 + Math.random() * 1.4]) }); nextFlight = 11 + Math.random() * 17; }
      flights = flights.filter(f => (f.at += dt) < f.len); for (const f of flights) { const a = f.at / f.len, W = s[2] - s[0], cx = f.dir > 0 ? s[0] + W * a : s[2] - W * a, cy = f.y0 + f.bend * a + Math.sin(a * 5) * 0.8, k = f.k * (1 - 0.45 * a), fade = Math.min(1, a * 9, (1 - a) * 6); for (const [bx, by, ph, sp] of f.l) { const glide = Math.sin(t * 0.8 + ph) > 0.45, wing = glide ? 0.35 : Math.sin(t * sp + ph), S = box[4] / 100 * 0.62 * k, x = X(cx - f.dir * bx * k), y = Y(cy + by * k) + (glide ? 0 : -wing * S * 0.12); c.globalAlpha = fade * (life.night ? 0.5 : 0.78); c.strokeStyle = c.fillStyle = life.white ? '#f7f8fa' : '#2b3038'; c.lineWidth = Math.max(0.7, S * 0.17); c.lineCap = 'round'; c.beginPath(); c.moveTo(x - S, y - wing * S * 0.62); c.quadraticCurveTo(x - S * 0.42, y - wing * S * 0.5 - S * 0.16, x, y); c.quadraticCurveTo(x + S * 0.42, y - wing * S * 0.5 - S * 0.16, x + S, y - wing * S * 0.62); c.stroke(); c.beginPath(); c.ellipse(x + f.dir * S * 0.06, y + S * 0.03, S * 0.27, S * 0.1, 0, 0, 7); c.fill(); } } c.globalAlpha = 1;
    }
    const Q = new Float32Array(32), KIND = { breathe: 1, bob: 2 }; function draw(t, dt) {
      fit(); (life.joints ?? []).slice(0, 8).forEach((j, i) => { const kind = j[7], a = move(kind, t, i, j[6]); Q.set([pc(j[4]), pc(j[5]), KIND[kind] ? a / 100 : a * Math.PI / 180, KIND[kind] ?? 0], i * 4); });
      if (ready) { g.viewport(0, 0, gl_.width, gl_.height); g.uniform4f(u.U, box[0], box[1], box[2], box[3]); g.uniform1f(u.T, t % 3600); g.uniform4fv(u.Q, Q); g.drawArrays(g.TRIANGLES, 0, 3); }
      c.setTransform(box[6], 0, 0, box[6], 0, 0); c.clearRect(0, 0, box[7], box[8]); if (!ready) c.drawImage(o.picture, -box[2] * box[4], -box[3] * box[5], box[4], box[5]); mist(t); birds(t, dt); smoke(t); sparks(t); snow(t); if (!life.indoors) o.air?.(c, box[7], box[8], t);
    }
    function frame(now) { raf = 0; if (dead) return; if (!frozen) raf = requestAnimationFrame(frame); if (now - last < 31 && !frozen) return; const dt = Math.min(0.1, (now - last) / 1000); last = now; held += dt; draw(held + 40, dt); }
    raf = requestAnimationFrame(frame); const seen = root.ResizeObserver && new ResizeObserver(() => { if (frozen && !raf && !dead) raf = requestAnimationFrame(frame); }); seen?.observe(over);
    return { stop() { dead = true; seen?.disconnect(); cancelAnimationFrame(raf); if (g) g.getExtension('WEBGL_lose_context')?.loseContext(); }, still(v) { if (v === frozen) return; frozen = v; if (!v && !raf) { last = performance.now(); raf = requestAnimationFrame(frame); } }, /** for the tests: one moment, drawn at once */ at(t) { frozen = true; draw(t, 0.03); }, get ready() { return ready; }, begun };
  }
  root.SlideCamp = { start, move };
})(typeof globalThis === 'undefined' ? window : globalThis);

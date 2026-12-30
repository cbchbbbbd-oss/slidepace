// Flags: his own over his palace, towers and lands, each tribe's over its village, and both side by side where they have sworn. A cloth of one colour with the emblem of the house, painted once for all of them; pole, bar, knob and cloth go in one stroke.
import * as THREE from 'three'; import { U, LIGHT } from './light.js'; import { GROUND } from './land.js'; import { COLOURS, emblems } from './dom.js'; import { TRIBES } from './tribes.js'; import { luck } from './rules.js';
const TRIBE = Object.keys(TRIBES);
/** Whose land that is. */
export const tribeOf = region => TRIBE.find(k => TRIBES[k].lands.includes(region)) ?? null;
/** iA: foot of the pole and where it looks; iB: how high, how high the cloth, which emblem, 1 = it hangs from a bar and does not fly; iC: colour and a number of its own. part: 0 pole 1 knob 2 bar 3 cloth. */
const CLOTH = /* glsl */`
vec3 cloth(vec2 q){ float H=iB.y,ph=iC.w,str=clamp(uWind.z*1.7,.22,1.),k=uTime*(3.1+2.2*str)+ph*6.283;
  if(iB.w>.5){ float W=H*.62,x=(q.x-.5)*W,z=.07+H*(.050*q.y*q.y*sin(uTime*1.25+ph*6.283)*(.4+str)+.016*q.y*sin(q.x*7.+uTime*1.7+ph*9.)); float c=cos(iA.w),s=sin(iA.w); return vec3(x*c+z*s,-q.y*H-.03,-x*s+z*c); }
  float W=H*1.5,a=q.x*(.3+.7*q.x),sway=.2*sin(uTime*.45+ph*6.283),c=cos(sway),s=sin(sway); vec2 w=uWind.xy/max(length(uWind.xy),1e-4); w=vec2(w.x*c-w.y*s,w.x*s+w.y*c);
  float side=W*a*(.115*sin(q.x*5.6-k+q.y*1.1)+.034*sin(q.x*12.6-k*1.73+q.y*2.3+1.)), x=.05+q.x*W*mix(.78,.965,str), y=-q.y*H-W*q.x*q.x*mix(.5,.05,str)+.02*W*a*sin(q.x*4.-k*.8); return vec3(w.x*x-w.y*side,y,w.y*x+w.x*side); }`;
const VS = /* glsl */`in vec3 part; in vec4 iA,iB,iC; out vec3 vW,vN; out vec2 vQ; flat out vec4 vB,vC; flat out float vK; ${CLOTH}
void main(){ vec3 p=position,n=normal; vK=part.x; vQ=part.yz; vB=iB; vC=iC; float thick=.35+iB.x*.075;
  if(part.x<.5){ p=vec3(p.x*thick,p.y*iB.x,p.z*thick); } else if(part.x<1.5){ p=p*thick*1.5+vec3(0.,iB.x,0.); }
  else if(part.x<2.5){ float c=cos(iA.w),s=sin(iA.w),L=iB.w>.5?iB.y*.76:0.; p=vec3(p.x*L,p.y*thick,p.z*thick+.07*step(.5,iB.w)); p=vec3(p.x*c+p.z*s,p.y+iB.x-.16,-p.x*s+p.z*c); n=vec3(n.x*c+n.z*s,n.y,-n.x*s+n.z*c); if(iB.w<.5) p=vec3(0.); }
  else { vec3 a=cloth(vQ),b=cloth(vQ+vec2(.02,0.)),d=cloth(vQ+vec2(0.,.02)); n=normalize(cross(d-a,b-a)); p=a+vec3(0.,iB.x-.16,0.); }
  vW=iA.xyz+p; vN=n; gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.); }`;
/* The end of the cloth: two tails where it flies, three points where it hangs. */
const CUT = /* glsl */`if(vK>2.5){ if(vB.w<.5){ if(vQ.x>1.-.17*(1.-abs(vQ.y-.5)*2.)) discard; } else if(vQ.y>1.-.13*abs(fract(vQ.x*3.)-.5)*2.) discard; }`;
const FS = /* glsl */`uniform sampler2D uSigns; in vec3 vW,vN; in vec2 vQ; flat in vec4 vB,vC; flat in float vK; out vec4 o;
float line(float a,float b,float v){ float w=fwidth(v)+1e-4; return smoothstep(a-w,a+w,v)*(1.-smoothstep(b-w,b+w,v)); }
void main(){ ${CUT} vec3 n=normalize(vN); if(!gl_FrontFacing) n=-n; vec3 c,gold=vec3(.58,.37,.11); float soft=0.;
  if(vK<.5) c=vec3(.17,.085,.04)*(.8+.3*sin(vW.y*9.)); else if(vK<1.5) c=gold; else if(vK<2.5) c=vec3(.2,.1,.05);
  else { bool hang=vB.w>.5; soft=.55; c=vC.rgb; vec2 e; float d; if(hang){ vec2 p=vec2(vQ.x*.62,vQ.y); d=min(min(p.x,.62-p.x),p.y); float low=1.-.13*abs(fract(vQ.x*3.)-.5)*2.-vQ.y; d=min(d,low); e=(p-vec2(.31,.40))/.44+.5; } else { vec2 p=vec2(vQ.x*1.5,vQ.y); d=min(min(p.y,1.-p.y),p.x); float tail=(1.-.17*(1.-abs(vQ.y-.5)*2.)-vQ.x)*1.35; d=min(d,tail); e=(p-vec2(.62,.5))/.62+.5; }
    float far=fwidth(d); c*=mix(1.,.62,1.-smoothstep(.045-far,.045+far,d)); c=mix(c,gold*1.15,line(.05,.075,d)*(1.-smoothstep(.02,.06,far)*.6));
    if(e.x>0.&&e.x<1.&&e.y>0.&&e.y<1.){ float k=floor(vB.z+.5); vec2 cell=vec2(mod(k,3.),floor(k/3.)); float s=texture(uSigns,(cell+clamp(e,.01,.99))/3.).r; c=mix(c,vec3(.80,.73,.58),smoothstep(.35,.65,s)); }
    vec2 w=vQ*vec2(vB.y*1.5,vB.y)*46.; c*=1.-.05*(sin(w.x)*sin(w.y))*(1.-smoothstep(.3,.9,max(fwidth(w.x),fwidth(w.y)))); }
  c*=mix(1.,.82,uWet); float sh=sunlit(vW,n)*cloudy(vW); vec3 r=lit(c,n,vW,1.,sh,soft); if(vK>.5&&vK<1.5){ vec3 v=normalize(uEye-vW); r+=uSunC*gold*pow(max(dot(n,normalize(v+uSun)),0.),24.)*sh; } if(vK>2.5) r+=c*uSunC*max(dot(-n,uSun),0.)*.22*sh; o=vec4(film(veil(r,vW)),1.); }`;
function shape() {
  const P = [], N = [], K = [], I = [], add = (p, n, k) => { P.push(...p); N.push(...n); K.push(...k); return P.length / 3 - 1; }, ring = 6;
  for (let i = 0; i <= ring; i++) { const a = i / ring * Math.PI * 2, s = Math.sin(a), c = Math.cos(a), at = P.length / 3; add([s * 0.075, 0, c * 0.075], [s, 0, c], [0, 0, 0]); add([s * 0.05, 1, c * 0.05], [s, 0, c], [0, 0, 1]); if (i) I.push(at - 2, at, at - 1, at - 1, at, at + 1); }
  { const l = [[0, 0.02, 0.055], [0.05, 0.10, 0.09], [0.16, 0.13, 0.04], [0.24, 0.05, -0.05], [0.29, 0.075, 0.02], [0.52, 0.003, -0.02]]; let from = null; for (const [y, r] of l) { const at = P.length / 3; for (let i = 0; i <= ring; i++) { const a = i / ring * Math.PI * 2; add([Math.sin(a) * r, y, Math.cos(a) * r], [Math.sin(a), 0.25, Math.cos(a)], [1, 0, 0]); } if (from !== null) for (let i = 0; i < ring; i++) I.push(from + i, from + i + 1, at + i, at + i, from + i + 1, at + i + 1); from = at; } }
  for (const [n, a, b] of [[[0, 1, 0], [1, 0, 0], [0, 0, 1]], [[0, 0, 1], [1, 0, 0], [0, -1, 0]], [[0, 0, -1], [1, 0, 0], [0, 1, 0]], [[0, -1, 0], [1, 0, 0], [0, 0, -1]]]) { const v = (s, t) => [0, 1, 2].map(e => a[e] * 0.5 * s + (n[e] + b[e] * t) * 0.045), q = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(e => add(v(...e), n, [2, 0, 0])); I.push(q[0], q[1], q[2], q[0], q[2], q[3]); }
  const w = 18, h = 7, at = P.length / 3; for (let j = 0; j <= h; j++) for (let i = 0; i <= w; i++) add([0, 0, 0], [0, 0, 1], [3, i / w, j / h]); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const a = at + j * (w + 1) + i, d = a + w + 1; I.push(a, d, a + 1, a + 1, d, d + 1); }
  const g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('part', new THREE.Float32BufferAttribute(K, 3)); g.setIndex(I); return g;
}
export class Flags {
  constructor(most = 240) {
    this.most = most; this.n = 0; const g = shape(), b = this.b = new THREE.InstancedInterleavedBuffer(new Float32Array(most * 12), 12, 1); b.setUsage(THREE.DynamicDrawUsage); ['iA', 'iB', 'iC'].forEach((k, i) => g.setAttribute(k, new THREE.InterleavedBufferAttribute(b, 4, i * 4))); g.instanceCount = 0;
    const c = document.createElement('canvas'); c.width = c.height = 768; this.page = c.getContext('2d'); this.page.fillStyle = '#000'; this.page.fillRect(0, 0, 768, 768); const t = this.t = new THREE.CanvasTexture(c); t.flipY = false; t.generateMipmaps = true; t.minFilter = THREE.LinearMipmapLinearFilter; t.anisotropy = 4;
    const o = { glslVersion: THREE.GLSL3, uniforms: { ...U, uSigns: { value: t } }, side: THREE.DoubleSide }; this.material = new THREE.ShaderMaterial({ ...o, vertexShader: LIGHT + GROUND + VS, fragmentShader: LIGHT + GROUND + FS }); this.depth = new THREE.ShaderMaterial({ ...o, vertexShader: LIGHT + GROUND + VS, fragmentShader: 'precision highp float; in vec3 vW,vN; in vec2 vQ; flat in vec4 vB,vC; flat in float vK; out vec4 o; void main(){ ' + CUT + ' o=vec4(1.); }', colorWrite: false });
    this.mesh = new THREE.Mesh(g, this.material); this.mesh.frustumCulled = false; this.ink = {}; this.whose = new Map(); this.home = [0, this.colour(COLOURS[0])]; emblems(this.page, 256).then(() => { t.needsUpdate = true; }); t.needsUpdate = true;
  }
  colour(c) { return this.ink[c] ??= new THREE.Color(c); }
  /** Who rules where: his own sign at home and in his lands, the tribe's over its own, both where they are one. */
  sync(S) { const mine = this.home = [(S.emblem ?? 0) % 9, this.colour(COLOURS[(S.colour ?? 0) % 7])]; this.whose.clear(); for (const [id, L] of S.regions) { const o = tribeOf(id), k = o && S.tribes?.[o] ? o : null, q = k && S.tribes[k], own = k ? [TRIBES[k].sign % 9, this.colour(TRIBES[k].c)] : null; this.whose.set(id, L.own ? [mine, q?.bond >= 2 ? own : mine] : k ? [own, q?.bond >= 2 ? mine : own] : null); } }
  /** The two flags at the gate of a village; one that belongs to nobody has a sign of its own. */
  at(id, coat) { let l = this.whose.get(id); if (!l) { const o = [Math.floor(luck(id, 'sign') * 9), this.colour(COLOURS[coat % 7])]; l = [o, o]; this.whose.set(id, l); } return l; }
  begin() { this.n = 0; }
  put(x, y, z, turn, tall, cloth, [sign, colour], hang = false) { if (this.n >= this.most) return; const a = this.b.array, i = this.n++ * 12; a[i] = x; a[i + 1] = y; a[i + 2] = z; a[i + 3] = turn; a[i + 4] = tall; a[i + 5] = cloth; a[i + 6] = sign; a[i + 7] = hang ? 1 : 0; a[i + 8] = colour.r; a[i + 9] = colour.g; a[i + 10] = colour.b; a[i + 11] = ((x * 0.37 + z * 0.61) % 1 + 1) % 1; }
  end() { const g = this.mesh.geometry; g.instanceCount = this.n; this.mesh.visible = this.n > 0; if (this.n) { this.b.clearUpdateRanges?.(); this.b.addUpdateRange?.(0, this.n * 12); this.b.needsUpdate = true; } }
}

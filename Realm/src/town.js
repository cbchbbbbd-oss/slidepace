// The buildings: every one from the same file, all drawn at once.
import * as THREE from 'three'; import { U, LIGHT, layers } from './light.js'; import { GROUND } from './land.js'; import { Stock, STOCK, corners } from './stock.js';
const VS = 'precision highp float;' + STOCK + /* glsl */`
in vec4 kind; in vec2 uvs; out vec3 vW,vN,vL; out vec2 vU; flat out float vK; out float vA; flat out float vM; flat out vec4 vC;
void main(){ mat3 m=stand(); vC=iC; vW=placed(m,position); vL=position; vN=m*normal; vU=uvs; vK=kind.x; vA=kind.y/255.; vM=kind.z; gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.); }`;
const FS = LIGHT + GROUND + /* glsl */`
in vec3 vW,vN,vL; in vec2 vU; flat in float vK; in float vA; flat in float vM; flat in vec4 vC; out vec4 o; uniform sampler2DArray uMap,uBump; uniform vec3 uCoats[8];
void main(){ if(vC.a<.999&&vL.y>vC.a*20.) discard;
  float k=floor(vK+.5); vec4 t=texture(uMap,vec3(vU,k)); vec3 c=t.rgb, n=normalize(vN); if(k==18.&&max(c.r,max(c.g,c.b))<.012+.02*clamp(length(fwidth(vU))*60.,0.,1.)) discard; if(!gl_FrontFacing) n=-n; float ao=max(vA*vA*(1.25-.25*vA),.20+.46*vA*vA);
  vec3 dx=dFdx(vW),dy=dFdy(vW); vec2 ux=dFdx(vU),uy=dFdy(vU); vec3 T=dx*uy.y-dy*ux.y; float L=length(T); if(L>1e-9){ vec3 B=cross(n,T/L); T=cross(B,n); vec2 b=texture(uBump,vec3(vU,k)).rg*2.-1.; n=normalize(n+(T*b.x+B*b.y)*.75); }
  bool pool=vM>3.5; if(pool){ vec2 q=vW.xz*.35; float h0=texture(uCloud,q+uTime*.02).r,h1=texture(uCloud,q*1.7-uTime*.024).r; vec2 u=vW.xz; float s0=sin(dot(u,vec2(3.1,2.2))+uTime*1.5+h0*7.), s1=sin(dot(u,vec2(-2.4,3.6))-uTime*1.3+h1*7.), s2=sin(dot(u,vec2(5.3,-1.9))+uTime*2.1+h0*5.), net=pow(1.-abs(s0+s1+s2)/3.,5.)*smoothstep(240.,60.,distance(vW,uEye)); n=normalize(vec3((s0+s2*.7)*.05,1.,(s1-s2*.4)*.05)); c=mix(vec3(.018,.155,.205),vec3(.05,.27,.30),.5+.25*(s0+s1)*.5)+vec3(.05,.17,.16)*net; } else if(vM>2.5) c=vec3(.03,.30,.33)*(.35+2.6*c.r*1.2); else if(vM>.5){ c*=vM<1.5?uCoats[int(mod(vC.r+.5,8.))]:uCoats[7]; } else if(k==8.) c*=mix(vec3(1.),vC.rgb*.35+.65,0.);
  float glow=0.; if(k==14.&&!pool){ glow=uNight; }
  float g=smoothstep(.0,.9,vL.y); c*=mix(vec3(.72,.66,.58),vec3(1.),g);            // earth splashes against the foot of a wall
  float up=smoothstep(.35,.8,normalize(vN).y); c=mix(c,vec3(.62,.68,.78),max(uSnow,cold(vW.xz)*.92)*up*.92); c*=mix(1.,.72,uWet*(.4+.6*up));
  float sh=sunlit(vW,normalize(vN))*cloudy(vW); vec3 r=lit(c,n,vW,ao,sh,0.); vec3 v=normalize(uEye-vW),h=normalize(v+uSun); float gl=(k==9.||k==13.||k==14.||k==19.)?1.:uWet*.6+(k==12.||k==7.?.5:0.); r+=uSunC*pow(max(dot(n,h),0.),48.)*gl*sh*.35; if(pool){ float fr=.10+.75*pow(1.-max(dot(n,v),0.),3.); r=mix(r,uSky*1.25,fr); r+=uSunC*pow(max(dot(n,h),0.),220.)*2.2*sh; } else if(k==14.) r+=vec3(1.,.62,.24)*glow*(.55+.45*t.g)*1.6; o=vec4(film(veil(r,vW)),1.); }`;
const DEPTH = /* glsl */`precision highp float; flat in vec4 vC; in vec3 vL; out vec4 o; void main(){ if(vC.a<.999&&vL.y>vC.a*20.) discard; o=vec4(1.); }`;
export const COATS = ['#ffffff', '#c23b34', '#2f6f8f', '#d9a441', '#3f7d5a', '#7a4a7e', '#d9723c', '#b3263a'].map(c => new THREE.Color(c));
export class Town {
  async load(base, skin = base) {
    const get = (n, k) => fetch(base + n).then(r => r[k]()), [j, b, f, c, map, bump] = await Promise.all([get('town.json', 'json'), get('town.bin', 'arrayBuffer'), get('fleet.json', 'json'), get('fleet.bin', 'arrayBuffer'), layers(skin + 'build.webp', 4, 5, 512), layers(skin + 'build-n.webp', 4, 5, 256, { srgb: false, aniso: 2 })]); this.parts = { ...j.list, ...f.list };
    const uniforms = { ...U, uMap: { value: map }, uBump: { value: bump }, uCoats: { value: COATS } }; this.material = new THREE.ShaderMaterial({ glslVersion: THREE.GLSL3, uniforms, vertexShader: VS, fragmentShader: FS, side: THREE.DoubleSide }); this.depth = new THREE.ShaderMaterial({ glslVersion: THREE.GLSL3, uniforms, vertexShader: VS, fragmentShader: DEPTH, side: THREE.DoubleSide, colorWrite: false });
    const index = new Uint32Array(j.indices + f.indices); index.set(new Uint32Array(b, j.vertices * 24, j.indices)); index.set(new Uint32Array(c, f.vertices * 24, f.indices), j.indices); for (const p of Object.values(j.list)) for (const [s, n] of p.lod) for (let i = s; i < s + n; i++) index[i] += p.v[0]; /* the ships and the engines come after the houses */ for (const p of Object.values(f.list)) for (const l of p.lod) { l[0] += j.indices; for (let i = l[0]; i < l[0] + l[1]; i++) index[i] += j.vertices + p.v[0]; }
    this.stock = new Stock(corners([[b, j.vertices], [c, f.vertices]], true), new THREE.BufferAttribute(index, 1), this.parts, this.material, this.depth); this.group = this.stock.group; return this;
  }
  /** How fine: by its size on the screen in points. */
  static lod(px) { return px > 330 ? 0 : px > 96 ? 1 : px > 44 ? 2 : 3; }
}

// The animals: cows, sheep, hens, fish. All of them lie in one picture of corners, and every one that is drawn picks its own shape out of it: so a whole farm needs no more strokes than a single hen.
import * as THREE from 'three'; import { U, LIGHT } from './light.js'; import { GROUND } from './land.js';
import { BUILD } from './gait.js';
const WIDTH = 44;
const VS = LIGHT + GROUND + /* glsl */`
in vec4 iA,iB,iC,iD,iE,iF,iG,iH,iI,iJ,iK; uniform highp sampler2D uBones; uniform highp usampler2D uShape,uOrder; out vec3 vW,vN,vC; out float vA; flat out vec4 vT; vec4 bones,weights;
vec4 four(uint v){ return vec4(v&255u,(v>>8)&255u,(v>>16)&255u,v>>24); }
mat4 bone(float b,float r){ int x=int(b+.5)*3, y=int(r); float f=fract(r); vec4 a=mix(texelFetch(uBones,ivec2(x,y),0),texelFetch(uBones,ivec2(x,y+1),0),f),d=mix(texelFetch(uBones,ivec2(x+1,y),0),texelFetch(uBones,ivec2(x+1,y+1),0),f),e=mix(texelFetch(uBones,ivec2(x+2,y),0),texelFetch(uBones,ivec2(x+2,y+1),0),f); return transpose(mat4(a,d,e,vec4(0.,0.,0.,1.))); }
mat4 pose(float r){ mat4 m=bone(bones.x,r)*weights.x; if(weights.y>.01) m+=bone(bones.y,r)*weights.y; if(weights.z>.01) m+=bone(bones.z,r)*weights.z; if(weights.w>.01) m+=bone(bones.w,r)*weights.w; return m; }
mat2 swivel(float a){ float c=cos(a),s=sin(a); return mat2(c,-s,s,c); }
void carry(inout vec3 p,inout vec3 n,vec3 at,vec3 normal){
  float leg=abs(iG.z), neck=iG.w; mat4 rest=mat4(1.); vec3 r=p; if(iC.w>=0.){ rest=pose(iC.w); r=(rest*vec4(at,1.)).xyz; }
  float h=r.y/leg, body=smoothstep(.22,1.,h), head=smoothstep(neck-.14*leg,neck+.38*leg,r.z)*body;
  mat2 bank=swivel(iF.x), pitch=swivel(iF.y), spine=swivel(iF.w*clamp(r.z/leg,-1.,1.));
  p.y-=leg; p.xy=bank*p.xy; p.yz=pitch*p.yz; p.xz=spine*p.xz; n.xy=bank*n.xy; n.yz=pitch*n.yz; n.xz=spine*n.xz;
  mat2 look=swivel(head*iG.x), nod=swivel(head*iG.y);
  p.z-=neck; p.xz=look*p.xz; p.yz=nod*p.yz; p.z+=neck; p.y+=leg+iF.z; n.xz=look*n.xz; n.yz=nod*n.yz;
  if(iC.w>=0.&&body<1.){
    bool fore=iG.z>0.&&r.z>0.; vec4 foot=r.x>0.?(fore?iI:iH):(fore?iK:iJ);
    mat2 turn=swivel(foot.w); vec3 fn=mat3(rest)*normal; fn.xz=turn*fn.xz; r.xz=turn*r.xz; r+=foot.xyz;
    r.z+=(fore?1.:-1.)*foot.y*body*(1.-body)*2.;
    p=mix(r,p,body); n=mix(fn,n,body);
  }
}
void main(){ vec3 q=SHAPE.xyz; int i=gl_VertexID; if(float(i)>q.y-.5){ gl_Position=vec4(2.,2.,2.,1.); return; } i+=int(q.x+.5); int v=(int(texelFetch(uOrder,ivec2(i&2047,i>>11),0).r)+int(q.z+.5))*2; uvec4 a=texelFetch(uShape,ivec2(v&2047,v>>11),0),b=texelFetch(uShape,ivec2((v&2047)+1,v>>11),0); vec3 at=uintBitsToFloat(a.xyz),normal=four(a.w).xyz; normal=(normal-256.*step(127.5,normal))/127.; vec4 coat=four(b.x)/255.; bones=four(b.y); weights=four(b.z)/255.;
  mat4 m=pose(iB.x); if(iB.z>.004) m=m*(1.-iB.z)+pose(iB.y)*iB.z; vec4 p=m*vec4(at,1.); p.y=max(p.y-SHAPE.w,min(p.y,.02)); vec3 n=mat3(m)*normal; if(iG.z!=0.) carry(p.xyz,n,at,normal); float c=cos(iA.w), s=sin(iA.w); mat3 R=mat3(c,0.,-s, 0.,1.,0., s,0.,c); vW=iA.xyz+R*p.xyz*iB.w; vN=normalize(R*n); vC=coat.rgb; vA=coat.a; vT=iC; gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.); }`;
const SIEVE = /* glsl */`if(vT.z<.999){ vec2 g=mod(gl_FragCoord.xy,4.); if(mod(dot(floor(g),vec2(5.,3.))+floor(g.x*.5)*4.+floor(g.y*.5)*6.,16.)/16.+.03>vT.z) discard; }`;
const FS = LIGHT + GROUND + /* glsl */`in vec3 vW,vN,vC; in float vA; flat in vec4 vT; out vec4 o; void main(){ ${SIEVE} vec3 n=normalize(vN); if(!gl_FrontFacing) n=-n; vec3 c=unpack(vC)*(vT.x/128.); c*=.93+.14*texture(uCloud,vW.xz*.9+vW.y).r; c*=mix(1.,.8,uWet); float sh=sunlit(vW,n)*cloudy(vW); vec3 r=lit(c,n,vW,vA,sh,.18); vec3 v=normalize(uEye-vW); r+=c*uSky*pow(1.-max(dot(n,v),0.),3.)*.6; if(vW.y<.02&&vT.y>.5){ float d=clamp(-vW.y*1.3,0.,1.); r=mix(r,vec3(.02,.16,.18)*(uSky+uSunC*.4),.25+d*.6); } o=vec4(film(veil(r,vW)),1.); }`;
export class Beasts {
  async load(base) { const [j, b] = await Promise.all([fetch(base + 'beasts.json').then(r => r.json()), fetch(base + 'beasts.bin').then(r => r.arrayBuffer())]); this.clips = j.clips; const t = new THREE.DataTexture(new Uint16Array(b, j.tex, j.rows * j.width * 4), j.width, j.rows, THREE.RGBAFormat, THREE.HalfFloatType); t.minFilter = t.magFilter = THREE.NearestFilter; t.needsUpdate = true;
    // corners and their order, one kind after the other: two points of the picture for a corner
    let corners = 0, count = 0; this.shapes = {}; this.most = [0, 0]; for (const [name, lods] of Object.entries(j.list)) this.shapes[name] = lods.map(([v, n, i, m], l) => { const q = { v, n, i, m, first: count, base: corners }; corners += n; count += m; this.most[l] = Math.max(this.most[l], m); return q; }); const high = n => Math.ceil(n / 2048), P = new Uint32Array(2048 * high(corners * 2) * 4), O = new Uint16Array(2048 * high(count)); for (const l of Object.values(this.shapes)) for (const { v, n, i, m, first, base } of l) { const d = new DataView(b, v, n * 28); for (let q = 0; q < n; q++) { const o = q * 28, k = (base + q) * 8; for (let e = 0; e < 4; e++) P[k + e] = d.getUint32(o + e * 4, true); for (let e = 0; e < 3; e++) P[k + 4 + e] = d.getUint32(o + 16 + e * 4, true); } O.set(new Uint16Array(b.slice(i, i + m * 2)), first); }
    const flat = (data, h, format, type) => { const t = new THREE.DataTexture(data, 2048, h, format, type); t.needsUpdate = true; return { value: t }; }, uniforms = { ...U, uBones: { value: t }, uShape: flat(P, high(corners * 2), THREE.RGBAIntegerFormat, THREE.UnsignedIntType), uOrder: flat(O, high(count), THREE.RedIntegerFormat, THREE.UnsignedShortType) }; this.material = new THREE.ShaderMaterial({ glslVersion: THREE.GLSL3, uniforms, vertexShader: VS.replaceAll('SHAPE', 'iD'), fragmentShader: FS, side: THREE.DoubleSide }); this.depth = new THREE.ShaderMaterial({ glslVersion: THREE.GLSL3, uniforms, vertexShader: VS.replaceAll('SHAPE', 'iE'), fragmentShader: 'precision highp float; flat in vec4 vT; out vec4 o; void main(){ ' + SIEVE + ' o=vec4(1.); }', side: THREE.DoubleSide, colorWrite: false }); return this; }
  /** Near and far, for all kinds together. The shadow of a near one is thrown by the plainer shape. */
  meshes(most = 160) { this.sets = { all: [0, 1].map(lod => { const g = new THREE.InstancedBufferGeometry(), b = new THREE.InstancedInterleavedBuffer(new Float32Array(most * WIDTH), WIDTH, 1); b.setUsage(THREE.DynamicDrawUsage); ['iA', 'iB', 'iC', 'iD', 'iE', 'iF', 'iG', 'iH', 'iI', 'iJ', 'iK'].forEach((k, i) => g.setAttribute(k, new THREE.InterleavedBufferAttribute(b, 4, i * 4))); g.setDrawRange(0, this.most[lod]); g.instanceCount = 0; const m = new THREE.Mesh(g, this.material); m.frustumCulled = false; m.userData.full = [0, this.most[lod]]; m.userData.low = [0, this.most[1]]; return { m, b, most, n: 0 }; }) }; return this.sets.all.map(s => s.m); }
  row(kind, clip, t, once) { const c = this.clips[kind][clip] ?? this.clips[kind].idle ?? Object.values(this.clips[kind])[0], k = once ? Math.min(0.999, t / c[2]) : (t / c[2]) % 1; return c[0] + k * c[1]; }
  /** How fast it goes, metres in a second, with a movement that runs at its own speed. */
  pace(kind, clip, size) { return BUILD[kind][clip === 'run' ? 'run' : 'walk'] * size / this.clips[kind][clip][2]; }
  begin() { for (const s of this.sets.all) s.n = 0; }
  draw(p, lod) { const s = this.sets.all[lod], i = s.n * WIDTH, a = s.b.array, l = this.shapes[p.kind], q = l[lod], w = l[1]; if (s.n >= s.most) return; s.n++; a[i] = p.x; a[i + 1] = p.y; a[i + 2] = p.z; a[i + 3] = p.yaw; a[i + 4] = this.row(p.kind, p.clip, p.t, p.once); a[i + 5] = p.mix > 0 ? this.row(p.kind, p.from, p.ft) : 0; a[i + 6] = p.mix || 0; a[i + 7] = p.size ?? 1; a[i + 8] = p.coat ?? 128; a[i + 9] = p.water ? 1 : 0; a[i + 10] = p.fade ?? 1; a[i + 12] = q.first; a[i + 13] = q.m; a[i + 14] = q.base; a[i + 15] = a[i + 19] = p.low ? p.low * p.low * (3 - 2 * p.low) * (LIE[p.kind] ?? 0) : 0; a[i + 16] = w.first; a[i + 17] = w.m; a[i + 18] = w.base;
    const b = BUILD[p.kind], f = p.feet; a[i + 26] = 0;
    if (b && (f || p.lean || p.pitch || p.rise || p.bend || p.headYaw || p.headPitch)) {
      a[i + 11] = f ? this.clips[p.kind].idle[0] : -1;
      a[i + 20] = p.lean ?? 0; a[i + 21] = p.pitch ?? 0; a[i + 22] = (p.rise ?? 0) / a[i + 7]; a[i + 23] = p.bend ?? 0;
      a[i + 24] = p.headYaw ?? 0; a[i + 25] = p.headPitch ?? 0; a[i + 26] = b.bird ? -b.leg : b.leg; a[i + 27] = b.neck;
      if (f) a.set(f, i + 28);
    }
  }
  end() { for (const s of this.sets.all) { s.m.geometry.instanceCount = s.n; s.m.visible = s.n > 0; if (s.n) { s.b.clearUpdateRanges(); s.b.addUpdateRange(0, s.n * WIDTH); s.b.needsUpdate = true; } } }
}
/** How far down those let themselves who have no picture of lying: the legs go under them. */
const LIE = { cow: 0.57, bull: 0.65, horse: 0.76, horse2: 0.76, donkey: 0.5, dog: 0.25 };

'use strict';
/* ===== Deep Space (dark): nebula, three depths of stars, meteor rain, ringed planet ===== */
worlds['dark'] = () => {
  const far = starField(1, 900, 1, [.4, 1]), near = starField(9, 190, 1, [.8, 2.6]);
  const met = meteorSystem({ angle: 2.18, every: .34, color: '#FFFFFF', tail: '#9DB8FF' });
  const R = Math.min(W, H) * .30, px = W * .985, py = H * .13;
  const planet = layer(R * 4.4, R * 2.6, (x, w, h) => {
    const cx = w / 2, cy = h / 2, tilt = -.36;
    const ring = front => { x.save(); x.translate(cx, cy); x.rotate(tilt); x.beginPath(); x.rect(-w, front ? 0 : -h, w * 2, h); x.clip();
      for (let i = 0; i < 46; i++) { const u = i / 46, rr = R * (1.32 + u * .72), a = (.05 + .38 * Math.abs(Math.sin(u * 23) * Math.cos(u * 7.3))) * (u > .55 && u < .62 ? .08 : 1); x.strokeStyle = `rgba(${214 - u * 40},${206 - u * 30},${232},${a})`; x.lineWidth = R * .017; x.beginPath(); x.ellipse(0, 0, rr, rr * .2, 0, 0, TAU); x.stroke(); } x.restore(); };
    ring(false);
    x.save(); x.beginPath(); x.arc(cx, cy, R, 0, TAU); x.clip();
    x.fillStyle = '#39406E'; x.fillRect(0, 0, w, h); x.translate(cx, cy); x.rotate(tilt); const r = rng(5);
    for (let i = 0; i < 26; i++) { const y = -R + i / 26 * 2 * R; x.fillStyle = `rgba(${90 + r() * 90},${96 + r() * 80},${160 + r() * 70},${.10 + r() * .22})`; x.beginPath(); x.ellipse(0, y, R * 1.2, R * (.03 + r() * .07), 0, 0, TAU); x.fill(); }
    x.rotate(-tilt); let sh = x.createRadialGradient(-R * .45, R * .1, R * .1, R * .25, -R * .1, R * 1.5); sh.addColorStop(0, 'rgba(4,5,16,0)'); sh.addColorStop(.45, 'rgba(4,5,16,.55)'); sh.addColorStop(.8, 'rgba(3,4,12,.97)'); x.fillStyle = sh; x.fillRect(-R, -R, 2 * R, 2 * R);
    x.restore(); ring(true);
  });
  return {
    base: '#05060F', step: dt => met.step(dt),
    shader: `void main(){vec2 u=gl_FragCoord.xy/R;vec2 p=gl_FragCoord.xy/R.y*2.2;float a=t*.006;
      vec2 q=vec2(fbm(p+a),fbm(p+vec2(5.2,1.3)-a));float f=fbm(p+1.9*q+vec2(a,0.));float band=exp(-pow((u.y-.62+(u.x-.5)*.55)*2.3,2.));
      vec3 c=mix(vec3(.012,.015,.040),vec3(.020,.024,.062),u.y);
      c+=band*pow(f,2.2)*vec3(.30,.26,.66)*1.15;c+=band*pow(q.x,3.)*vec3(.50,.16,.44)*.62;c+=pow(max(f-.45,0.),2.)*vec3(.10,.42,.70)*1.1*band;
      c*=1.-.35*smoothstep(.5,.75,fbm(p*1.7+7.))*band;c+=(h1(gl_FragCoord.xy)-.5)/200.;gl_FragColor=vec4(c,1.);}`,
    draw(t, dt) { drawStars(far, t, 1); drawStars(near, t, .35 + .65 * growth); g.globalAlpha = .96; g.drawImage(planet, px - R * 2.2, py - R * 1.3 + Math.sin(t * .05) * 6, R * 4.4, R * 2.6); g.globalAlpha = 1; met.step(dt); met.draw(); },
    pulse(k) { for (let i = 0; i < (k === 'done' ? 22 : 3); i++) met.spawn(k === 'done' ? i % 5 === 0 : i === 0); }
  };
};

/* ===== Clear Morning (light) ===== */
worlds['light'] = () => {
  const back = layer(W, H, (x, w, h) => {
    sky(x, w, h, [[0, '#A9CBEE'], [.32, '#D3E4F4'], [.62, '#F3EEE6'], [1, '#EFE7DA']]);
    glow(x, w * .80, h * .20, h * .62, '#FFF6DF', .95); glow(x, w * .80, h * .20, h * .16, '#FFFFFF', 1);
  }, 1);
  const hills = layer(W, H, (x, w, h) => {
    drawRidge(x, w, h, h * .66, h * .070, 11, vgrad(x, h * .55, h * .9, '#B9CEE2', '#DDE5EA'), 1.2);
    drawRidge(x, w, h, h * .74, h * .062, 23, vgrad(x, h * .66, h * .95, '#97B7CB', '#CBDAD9'), 1);
    drawRidge(x, w, h, h * .84, h * .050, 31, vgrad(x, h * .78, h, '#7DA79F', '#A9C4AC'), .7);
    const y = drawRidge(x, w, h, h * .93, h * .040, 47, vgrad(x, h * .88, h, '#5F8F78', '#7BA581'), .5); const r = rng(3);
    for (let i = 0; i < 46; i++) { const u = r(); pine(x, u * w, y(u) + 4, h * (.035 + r() * .05), hexA('#3F6F5F', .9), r); }
  });
  const clouds = []; const r = rng(77);
  for (let i = 0; i < 8; i++) { const w = W * (.2 + r() * .26), h = w * .34; clouds.push({ s: cloudSprite(100 + i, w, h, '#FFFFFF', '#C9D8E8'), w, h, x: r() * 1.3 - .15, y: .02 + r() * .36, v: .0022 + r() * .0042, a: .75 + r() * .25 }); }
  const birds = []; for (let i = 0; i < 13; i++) birds.push({ dx: -Math.abs(i - 6) * 26 + r() * 9, dy: (i - 6) * 15 + r() * 8, p: r() * TAU });
  return { base: '#EDF2F6',
    draw(t) { g.drawImage(back, 0, 0, W, H);
      for (const c of clouds) { const x = ((c.x + t * c.v) % 1.5) - .3; g.globalAlpha = c.a; g.drawImage(c.s, x * W, c.y * H, c.w, c.h); } g.globalAlpha = 1;
      g.drawImage(hills, 0, 0, W, H);
      const bx = ((t * .016) % 1.5 - .2) * W, by = H * .21 + Math.sin(t * .22) * 26, k = Math.max(.7, S()); g.strokeStyle = 'rgba(52,72,92,.62)'; g.lineWidth = 1.5; g.lineCap = 'round';
      const n = Math.round(4 + growth * 9); for (let i = 0; i < n; i++) { const b = birds[(6 + (i % 2 ? 1 : -1) * Math.ceil(i / 2) + 13) % 13], f = Math.sin(t * 6 + b.p) * 5; const x = bx + b.dx * k, y = by + b.dy * k; g.beginPath(); g.moveTo(x - 9 * k, y - f * k); g.quadraticCurveTo(x - 3 * k, y - 3 * k, x, y); g.quadraticCurveTo(x + 3 * k, y - 3 * k, x + 9 * k, y - f * k); g.stroke(); } } };
};
worlds['system'] = () => (window.matchMedia && matchMedia('(prefers-color-scheme: dark)').matches ? worlds['dark'] : worlds['light'])();

/* ===== Firefly Forest (midnight-green) ===== */
worlds['midnight-green'] = () => {
  const mx = W * .74, my = H * .17;
  const mist = cloudSprite(8, 900, 220, '#8FE3B4', '#2E7A57');
  const back = layer(W, H, (x, w, h) => {
    sky(x, w, h, [[0, '#04100D'], [.5, '#0A2A20'], [.8, '#0C3527'], [1, '#03100B']]);
    glow(x, mx, my, h * .55, '#7FE8B8', .34); glow(x, mx, my, h * .17, '#D9FFE9', .8); dot(x, mx, my, h * .046, '#EAFFF2'); [[-.4,-.2,.26],[.25,.3,.2],[.2,-.42,.15],[-.15,.42,.13],[.52,-.05,.1]].forEach(c => dot(x, mx + c[0] * h * .046, my + c[1] * h * .046, c[2] * h * .046, 'rgba(120,190,155,.28)'));
    const r = rng(4);
    [[.72, .20, '#0C3A2B', 34], [.82, .30, '#08291E', 24]].forEach(([y, hh, c, n]) => { for (let i = 0; i < n; i++) pine(x, (i + r()) / n * w, h * (y + r() * .05) + h * .06, h * hh * (.6 + r() * .7), c, r); x.fillStyle = c; x.fillRect(0, h * (y + .05), w, h); });
    x.globalCompositeOperation = 'lighter'; for (let i = 0; i < 6; i++) { const a = 1.45 + i * .15 + r() * .06, wd = .03 + r() * .05; for (let k = 0; k < 9; k++) { const d = wd * (1 - k / 9); const l = x.createRadialGradient(mx, my, h * .10, mx, my, h * 1.05); l.addColorStop(0, 'rgba(150,255,205,0)'); l.addColorStop(.25, 'rgba(150,255,205,.012)'); l.addColorStop(1, 'rgba(150,255,205,0)'); x.fillStyle = l; x.beginPath(); x.moveTo(mx, my); x.lineTo(mx + Math.cos(a - d) * h * 1.3, my + Math.sin(a - d) * h * 1.3); x.lineTo(mx + Math.cos(a + d) * h * 1.3, my + Math.sin(a + d) * h * 1.3); x.fill(); } }
  });
  const front = layer(W, H, (x, w, h) => {
    const r = rng(12); const trunk = (px, wd) => { x.fillStyle = '#020806'; x.beginPath(); x.moveTo(px - wd * .5, -5); x.bezierCurveTo(px - wd * .35, h * .4, px - wd * .62, h * .8, px - wd * 1.25, h + 5); x.lineTo(px + wd * 1.2, h + 5); x.bezierCurveTo(px + wd * .5, h * .82, px + wd * .4, h * .4, px + wd * .5, -5); x.fill();
      for (let i = 0; i < 4; i++) { const y = h * (.05 + r() * .4), d = r() < .5 ? -1 : 1; x.lineWidth = wd * (.12 + r() * .12); x.strokeStyle = '#020806'; x.lineCap = 'round'; x.beginPath(); x.moveTo(px, y); x.quadraticCurveTo(px + d * wd * 1.4, y - wd * .2, px + d * wd * (2 + r() * 1.6), y - wd * (.5 + r())); x.stroke(); } };
    trunk(w * .012, w * .05); trunk(w * .985, w * .062); trunk(w * .905, w * .021);
    x.strokeStyle = '#020A07'; for (let i = 0; i < 170; i++) { const px = r() * w, hh = h * (.03 + r() * .075) * (1.4 - Math.sin(px / w * Math.PI) * .7), lean = (r() - .5) * hh * 1.1; x.lineWidth = 1.2 + r() * 2; x.beginPath(); x.moveTo(px, h + 4); x.quadraticCurveTo(px + lean * .2, h - hh * .7, px + lean, h - hh); x.stroke(); }
  });
  const flies = field(130, () => ({ x: Math.random() * W, y: H * (.18 + Math.random() * .8), p: Math.random() * TAU, v: .3 + Math.random() * .9, z: .4 + Math.random() * .9, b: Math.random() * TAU }),
    (f, dt) => { f.p += dt * f.v; f.b += dt * (.9 + f.v); f.x += Math.cos(f.p) * 16 * dt + Math.sin(f.p * .37) * 11 * dt; f.y += Math.sin(f.p * 1.3) * 13 * dt - gustV * 60 * dt; return f.y < -30 || f.x < -40 || f.x > W + 40; },
    f => { const a = Math.pow(Math.max(0, Math.sin(f.b)), 2); if (a < .02) return; glow(g, f.x, f.y, 24 * f.z, '#C8FF6A', .75 * a); g.globalAlpha = a; dot(g, f.x, f.y, 1.5 * f.z, '#FBFFE0'); g.globalAlpha = 1; });
  return { base: '#04100D', step: dt => flies.step(dt),
    draw(t, dt) { g.drawImage(back, 0, 0, W, H); for (let i = 0; i < 3; i++) { g.globalAlpha = .13; const x = ((t * (.008 + i * .003) + i * .4) % 1.6 - .5) * W; g.drawImage(mist, x, H * (.56 + i * .11), W * .9, H * .22); } g.globalAlpha = 1; flies.step(dt); flies.draw(.25 + .75 * growth); g.drawImage(front, 0, 0, W, H); },
    pulse() { gust(1); flies.a.forEach((f, i) => { if (i % 3 === 0) f.b = Math.PI / 2; }); } };
};

/* ===== The Abyss (midnight-blue): light shafts, jellyfish, bubbles, a whale passing ===== */
worlds['midnight-blue'] = () => {
  const floor = layer(W, H, (x, w, h) => {
    const r = rng(21); drawRidge(x, w, h, h * .93, h * .05, 5, '#031124', 1.4); drawRidge(x, w, h, h * .985, h * .035, 15, '#010812', 1.2);
    const coral = (px, py, l, a, d, wd) => { if (d < 0 || l < 3) return; const nx = px + Math.cos(a) * l, ny = py + Math.sin(a) * l; x.strokeStyle = '#010812'; x.lineCap = 'round'; x.lineWidth = wd; x.beginPath(); x.moveTo(px, py); x.quadraticCurveTo(px + Math.cos(a + .3) * l * .5, py + Math.sin(a + .3) * l * .5, nx, ny); x.stroke(); for (let i = 0; i < 2 + (r() < .5 ? 1 : 0); i++) coral(nx, ny, l * (.62 + r() * .24), a + (r() - .5) * 1.15, d - 1, wd * .7); };
    for (let i = 0; i < 9; i++) { const u = i < 5 ? r() * .24 : .74 + r() * .26; coral(u * w, h * 1.0, h * (.03 + r() * .03), -Math.PI / 2 + (r() - .5) * .4, 5, h * .007); }
  });
  const jelly = []; const r = rng(33);
  for (let i = 0; i < 7; i++) jelly.push({ x: [.90, .08, .72, .97, .25, .55, .82][i], y: [.30, .55, .78, .72, .86, .16, .10][i], s: (.045 + r() * .05) * Math.min(W, H) * (i === 0 ? 1.8 : 1), p: r() * TAU, v: .7 + r() * .5, c: ['#8FD3FF', '#B8A5FF', '#7FE7FF', '#FF9FD6'][i % 4] });
  const bub = field(80, f => ({ x: Math.random() * W, y: f ? Math.random() * H : H + 20, r: 1 + Math.pow(Math.random(), 3) * 7, p: Math.random() * TAU }), (b, dt) => { b.y -= (14 + b.r * 9) * dt * (1 + gustV * 2); b.p += dt * 2; b.x += Math.sin(b.p) * 9 * dt; return b.y < -20; },
    b => { g.globalAlpha = .5; g.strokeStyle = '#BFE6FF'; g.lineWidth = .8; g.beginPath(); g.arc(b.x, b.y, b.r, 0, TAU); g.stroke(); g.globalAlpha = .75; dot(g, b.x - b.r * .35, b.y - b.r * .35, Math.max(.5, b.r * .2), '#FFFFFF'); g.globalAlpha = 1; });
  const school = []; for (let i = 0; i < 46; i++) school.push({ x: (r() + r() - 1) * .16, y: (r() + r() - 1) * .07, p: r() * TAU });
  function drawJelly(j, t) {
    const b = Math.sin(t * j.v * 1.7 + j.p), s = j.s, x = j.x * W + Math.sin(t * .13 + j.p) * 34, y = j.y * H + Math.sin(t * .21 + j.p) * 26 - Math.max(0, b) * s * .12, rx = s * (1 - .13 * b), ry = s * (.78 + .16 * b);
    glow(g, x, y, s * 2.7, j.c, .28); g.lineCap = 'round';
    for (let i = 0; i < 9; i++) { const u = i / 8 - .5; g.strokeStyle = hexA(j.c, .34); g.lineWidth = i % 3 ? .9 : 2; g.beginPath(); g.moveTo(x + u * rx * 1.6, y); for (let k = 1; k <= 7; k++) { const v = k / 7; g.lineTo(x + u * rx * 1.6 * (1 - v * .3) + Math.sin(t * 1.5 + j.p + v * 4 + i) * s * .13 * v, y + v * s * (i % 3 ? 2.3 : 1.6)); } g.stroke(); }
    const gr = g.createRadialGradient(x, y - ry * .3, 0, x, y - ry * .2, rx * 1.1); gr.addColorStop(0, hexA('#FFFFFF', .55)); gr.addColorStop(.45, hexA(j.c, .34)); gr.addColorStop(1, hexA(j.c, .62)); g.fillStyle = gr;
    g.beginPath(); g.moveTo(x - rx, y); g.bezierCurveTo(x - rx, y - ry * 1.35, x + rx, y - ry * 1.35, x + rx, y); for (let i = 0; i < 6; i++) { const a = x + rx - (i + .5) * rx / 3, c = x + rx - (i + 1) * rx / 3; g.quadraticCurveTo(a, y + s * .12, c, y); } g.fill();
  }
  const whale = layer(520, 220, x => { x.fillStyle = '#04203F'; x.beginPath(); x.moveTo(14, 118); x.bezierCurveTo(30, 60, 150, 44, 262, 66); x.bezierCurveTo(350, 82, 410, 104, 452, 96); x.bezierCurveTo(470, 74, 492, 62, 512, 60); x.bezierCurveTo(500, 82, 494, 96, 484, 106); x.bezierCurveTo(496, 118, 506, 130, 514, 148); x.bezierCurveTo(488, 142, 466, 130, 450, 118); x.bezierCurveTo(390, 140, 330, 156, 250, 164); x.bezierCurveTo(130, 176, 20, 168, 14, 118); x.fill(); x.beginPath(); x.moveTo(170, 150); x.bezierCurveTo(190, 180, 230, 206, 262, 212); x.bezierCurveTo(250, 184, 236, 164, 226, 148); x.fill(); }, 2);
  return { base: '#021026', step: dt => bub.step(dt),
    shader: `void main(){vec2 u=gl_FragCoord.xy/R;float x=(u.x-.62)*R.x/R.y;float d=1.12-u.y;vec3 c=mix(vec3(.004,.022,.060),vec3(.010,.150,.330),pow(u.y,1.7));
      float a=atan(x,d+.25);float s=0.;s+=ns(vec2(a*9.+t*.05,t*.13));s+=.6*ns(vec2(a*21.-t*.08,t*.17+3.));s=pow(s/1.6,2.4);
      c+=s*exp(-d*1.25)*vec3(.30,.72,.95)*1.5;vec2 p=vec2(u.x*R.x/R.y,u.y)*7.;float k=0.;for(int i=0;i<3;i++){float f=float(i);k+=1.-abs(sin(p.x*1.3+f*1.7+t*.5+2.*ns(p*.9+f+t*.22)));}k=pow(k/3.,5.);
      c+=k*smoothstep(.72,1.,u.y)*vec3(.35,.75,.9)*.55;c+=(h1(gl_FragCoord.xy)-.5)/190.;gl_FragColor=vec4(c,1.);}`,
    draw(t, dt) { const wx = 1.25 - ((t * .011) % 1.7); g.globalAlpha = .62; g.drawImage(whale, wx * W, H * .30 + Math.sin(t * .3) * 14, W * .30, W * .127); g.globalAlpha = 1;
      const sx = ((t * .021) % 1.6 - .3) * W, sy = H * (.44 + .06 * Math.sin(t * .17)); g.fillStyle = 'rgba(150,215,255,.62)'; const n = Math.floor(school.length * (.3 + .7 * growth)); for (let i = 0; i < n; i++) { const f = school[i], x = sx + f.x * W + Math.sin(t * .9 + f.p) * 7, y = sy + f.y * H + Math.cos(t * .7 + f.p) * 7, k = 5 + (i % 3) * 1.6, w = Math.sin(t * 9 + f.p) * 1.6; g.beginPath(); g.ellipse(x, y, k, k * .34, 0, 0, TAU); g.fill(); g.beginPath(); g.moveTo(x - k * .8, y); g.lineTo(x - k * 1.6, y - k * .4 + w); g.lineTo(x - k * 1.6, y + k * .4 + w); g.fill(); }
      jelly.slice(0, 3 + Math.round(growth * 4)).forEach(j => drawJelly(j, t)); g.drawImage(floor, 0, 0, W, H); bub.step(dt); bub.draw(1); },
    pulse() { gust(1.4); } };
};

/* ===== Aurora (midnight-violet) ===== */
worlds['midnight-violet'] = () => {
  const st = starField(5, 330, .7); const met = meteorSystem({ angle: 2.3, every: 5, color: '#FFFFFF', tail: '#D9B8FF' });
  const land = layer(W, H, (x, w, h) => {
    const y0 = h * .76; x.save(); x.beginPath(); x.rect(0, 0, w, y0 + 1); x.clip(); peaks(x, w, h, y0, h * .24, 6, vgrad(x, h * .55, y0, '#6A58A8', '#2C2058'), vgrad(x, h * .55, y0, '#3D2F78', '#1D1442'), ['#CFC2F7', '#8674C6'], 6); x.restore();
    drawRidge(x, w, y0 + h * .02, h * .73, h * .05, 18, '#120C28', 1.6, .2);
    const r = rng(2); for (let i = 0; i < 80; i++) { const u = r(); pine(x, u * w, y0 + 4, h * (.03 + r() * .07) * (1.5 - Math.sin(u * Math.PI)), '#0B0719', r); }
    const l = x.createLinearGradient(0, y0, 0, h); l.addColorStop(0, 'rgba(24,14,52,.72)'); l.addColorStop(1, 'rgba(6,3,16,.94)'); x.fillStyle = l; x.fillRect(0, y0, w, h);
  });
  return { base: '#0B0620', step: dt => met.step(dt),
    shader: `float cur(vec2 p,float o){float w=fbm(vec2(p.x*1.6+o+t*.03,t*.05+o))*1.1+.25*sin(p.x*2.2+t*.12+o);return w;}
      vec3 au(vec2 u){float A=R.x/R.y;vec2 p=vec2(u.x*A,u.y);vec3 c=vec3(0.);for(int i=0;i<3;i++){float f=float(i);float base=.50+.11*f+.24*(cur(p,f*3.7)-.5);float d=u.y-base;
      float ray=.55+.45*ns(vec2(p.x*24.+f*9.+t*.35,f+t*.1));float b=smoothstep(0.,.02,d)*exp(-d*(5.2-f))*ray*smoothstep(.1,.5,fbm(vec2(p.x*1.1-t*.02+f*5.,f)));
      vec3 lo=mix(vec3(.18,1.,.62),vec3(.30,.80,1.),f*.4),hi=mix(vec3(.62,.22,1.),vec3(1.,.30,.74),f*.5);c+=mix(lo,hi,clamp(d*3.6,0.,1.))*b*(.80-.12*f);}return c;}
      void main(){vec2 u=gl_FragCoord.xy/R;float w=.24;vec3 c;if(u.y>w){c=mix(vec3(.085,.040,.170),vec3(.016,.010,.050),smoothstep(.24,1.,u.y));c+=au(u)*(.62+.5*G);}
      else{vec2 m=vec2(u.x+(ns(vec2(u.x*50.,u.y*160.-t*1.4))-.5)*.014,2.*w-u.y);c=vec3(.03,.018,.075)+au(m)*(.42+.35*G);}
      c+=(h1(gl_FragCoord.xy)-.5)/190.;gl_FragColor=vec4(c,1.);}`,
    draw(t, dt) { drawStars(st, t); met.step(dt); met.draw(); g.globalAlpha = 1; g.save(); g.drawImage(land, 0, 0, land.width, land.height * .762, 0, 0, W, H * .762); g.globalAlpha = .45; g.drawImage(land, 0, land.height * .76, land.width, land.height * .24, 0, H * .76, W, H * .24); g.restore(); },
    pulse(k) { met.spawn(true); if (k === 'done') for (let i = 0; i < 12; i++) met.spawn(false); } };
};

/* ===== Volcano (ember) ===== */
worlds['ember'] = () => {
  const vx = W * .73, vy = H * .34, bw = Math.max(W * .46, H * .55);
  const back = layer(W, H, (x, w, h) => {
    sky(x, w, h, [[0, '#0A0405'], [.45, '#2A0B0A'], [.75, '#5A170C'], [1, '#170504']]); glow(x, vx, vy, h * .75, '#FF5A1F', .5); glow(x, vx, vy, h * .26, '#FFB25A', .6);
    drawRidge(x, w, h, h * .70, h * .07, 41, '#2B0C0A', 2, .3);
    x.fillStyle = vgrad(x, vy, h, '#1D0807', '#0A0302'); x.beginPath(); x.moveTo(vx - bw, h + 5); x.bezierCurveTo(vx - bw * .42, h * .78, vx - bw * .2, h * .5, vx - h * .062, vy); x.lineTo(vx - h * .03, vy + h * .013); x.lineTo(vx + h * .01, vy + h * .004); x.lineTo(vx + h * .062, vy - h * .006); x.bezierCurveTo(vx + bw * .2, h * .5, vx + bw * .42, h * .78, vx + bw, h + 5); x.fill();
    const r = rng(19); x.save(); x.globalCompositeOperation = 'lighter'; x.lineCap = 'round'; x.lineJoin = 'round';
    for (let k = 0; k < 7; k++) { const lane = (k - 3) / 3.4 + (r() - .5) * .12; let px = vx + lane * h * .045, py = vy + h * .012, wob = r() * TAU; const pts = [[px, py]]; const stop = k % 2 ? h * (.62 + r() * .2) : h * 1.03; while (py < stop) { const d = (py - vy) / (h - vy); wob += .55 + r() * .5; const target = vx + lane * bw * (.10 + .62 * d * d + .16 * d); px = lerp(px, target, .5) + Math.sin(wob) * h * .007; py += h * .021; pts.push([px, py]); }
      [[.022, 'rgba(255,60,10,.10)'], [.011, 'rgba(255,90,20,.26)'], [.0045, 'rgba(255,170,70,.9)'], [.0018, 'rgba(255,240,190,1)']].forEach(([lw, c]) => { x.strokeStyle = c; x.lineWidth = h * lw * (k === 3 ? 1.35 : k % 2 ? .55 : .85); x.beginPath(); pts.forEach((p, i) => i ? x.lineTo(p[0], p[1]) : x.moveTo(p[0], p[1])); x.stroke(); }); }
    x.restore(); drawRidge(x, w, h, h * .95, h * .045, 8, '#050101', 2);
  });
  const smoke = [0, 1, 2, 3].map(i => cloudSprite(60 + i, 460, 260, '#7A2A18', '#1A0807')); const puffs = field(16, f => ({ a: f ? Math.random() * 9 : 0, k: Math.floor(Math.random() * 4), d: (Math.random() - .5) }), (p, dt) => { p.a += dt * (1 + gustV); return p.a > 9; }, p => { const u = p.a / 9, s = H * (.12 + .5 * u); g.globalAlpha = .5 * Math.sin(Math.PI * Math.min(1, u * 1.05)); g.drawImage(smoke[p.k], vx - s / 2 + (p.d * .3 - u * .38) * H, vy - u * H * .52 - s * .3, s, s * .56); g.globalAlpha = 1; });
  const emb = field(230, f => { const src = Math.random() < .55; return { x: src ? vx + (Math.random() - .5) * H * .1 : Math.random() * W, y: f ? Math.random() * H : (src ? vy : H + 10), vx: (Math.random() - .5) * (src ? 90 : 20), vy: -(src ? 60 + Math.random() * 190 : 25 + Math.random() * 60), s: .6 + Math.random() * 1.9, l: f ? Math.random() * 5 : 0, m: 4 + Math.random() * 6, p: Math.random() * TAU }; },
    (e, dt) => { e.l += dt; e.vy += 11 * dt; e.vy -= gustV * 90 * dt; e.p += dt * 3; e.x += (e.vx + Math.sin(e.p) * 18 - 9) * dt; e.y += Math.min(e.vy, 26) * dt; return e.l > e.m || e.y < -20 || e.y > H + 30; }, e => { const a = Math.sin(Math.PI * clamp(e.l / e.m, 0, 1)) * (.6 + .4 * Math.sin(e.p * 4)); glow(g, e.x, e.y, e.s * 6, '#FF7A2A', a * .8); g.globalAlpha = Math.max(0, a); dot(g, e.x, e.y, e.s * .8, '#FFE2A8'); g.globalAlpha = 1; });
  return { base: '#120505', step: dt => { emb.step(dt); puffs.step(dt); }, draw(t, dt) { g.drawImage(back, 0, 0, W, H); puffs.step(dt); puffs.draw(1); glow(g, vx, vy, H * (.19 + .02 * Math.sin(t * 2.1) + .012 * Math.sin(t * 5.3)), '#FF8A3A', .55 + .1 * Math.sin(t * 3)); emb.step(dt); emb.draw(.35 + .65 * growth); }, pulse() { gust(1.2); emb.a.forEach((e, i) => { if (i % 3 === 0) { e.x = vx + (Math.random() - .5) * H * .08; e.y = vy; e.vx = (Math.random() - .5) * 330; e.vy = -200 - Math.random() * 330; e.l = 0; } }); } };
};

/* ===== Golden Dunes (gold) ===== */
worlds['gold'] = () => {
  const mx = W * .79, my = H * .19, mr = H * .085; const st = starField(14, 260, .62, [.4, 1.5], ['#FFFFFF', '#FFE7B8']);
  const back = layer(W, H, (x, w, h) => { sky(x, w, h, [[0, '#0B0A14'], [.35, '#221A22'], [.58, '#6B4A2A'], [.68, '#C48A3E'], [1, '#2A1A0C']]); glow(x, mx, my, h * .5, '#FFE2A0', .28);
    const c = layer(mr * 3, mr * 3, y => { glow(y, mr * 1.5, mr * 1.5, mr * 1.4, '#FFF3CF', .6); dot(y, mr * 1.5, mr * 1.5, mr, '#FFF6DD'); y.globalCompositeOperation = 'destination-out'; dot(y, mr * 1.5 - mr * .42, mr * 1.5 - mr * .20, mr * .88, '#000'); }); x.drawImage(c, mx - mr * 1.5, my - mr * 1.5, mr * 3, mr * 3); }, 1.5);
  const dune = (x, w, h, y, amp, seed, lit, dark, k) => { const n = 260, r = rng(seed), a = r() * TAU, b = r() * TAU; const f = u => y - amp * (Math.pow(Math.abs(Math.sin(u * k + a)), .72) + .35 * Math.sin(u * k * 2.3 + b)); x.beginPath(); x.moveTo(-5, h + 5); for (let i = 0; i <= n; i++) x.lineTo(i / n * w, f(i / n)); x.lineTo(w + 5, h + 5); x.closePath(); x.fillStyle = vgrad(x, y - amp * 1.3, y + h * .16, lit, dark); x.fill();
    x.save(); x.clip(); let from = -1; for (let i = 0; i <= n; i++) { const u = i / n, down = f(u + .004) > f(u); if (down && from < 0) from = i; if ((!down || i === n) && from >= 0) { if (i - from > 4) { const x0 = from / n * w, x1 = i / n * w; const l = x.createLinearGradient(x0, 0, x1 + h * .12, 0); l.addColorStop(0, 'rgba(20,9,3,.50)'); l.addColorStop(1, 'rgba(20,9,3,.10)'); x.fillStyle = l; x.beginPath(); x.moveTo(x0, f(from / n)); for (let j = from; j <= i; j++) x.lineTo(j / n * w, f(j / n)); x.lineTo(x1 + h * .3, h + 5); x.quadraticCurveTo(x0 + h * .16, h * .97, x0, f(from / n)); x.fill(); } from = -1; } } x.restore();
    x.strokeStyle = 'rgba(255,224,150,.5)'; x.lineWidth = 1.3; x.beginPath(); for (let i = 0; i <= n; i++) i ? x.lineTo(i / n * w, f(i / n)) : x.moveTo(0, f(0)); x.stroke(); return f; };
  let ridgeF = null; const d1 = layer(W, H, (x, w, h) => { dune(x, w, h, h * .70, h * .045, 3, '#B27A34', '#5A3617', 6.5); ridgeF = dune(x, w, h, h * .80, h * .065, 12, '#D9A048', '#4A2A12', 4.2); });
  const d2 = layer(W, H, (x, w, h) => { dune(x, w, h, h * .98, h * .085, 27, '#8F5E26', '#1B0E06', 3.1); });
  const camel = layer(120, 100, x => { x.fillStyle = x.strokeStyle = '#1A0D05'; x.lineCap = 'round'; x.beginPath(); x.moveTo(22, 52); x.bezierCurveTo(30, 44, 38, 40, 44, 26); x.bezierCurveTo(50, 20, 56, 26, 60, 40); x.bezierCurveTo(74, 42, 84, 46, 88, 56); x.bezierCurveTo(84, 66, 34, 68, 22, 62); x.fill(); x.lineWidth = 7; x.beginPath(); x.moveTo(26, 56); x.quadraticCurveTo(10, 62, 11, 34); x.stroke(); x.beginPath(); x.ellipse(6, 30, 9, 4.4, .15, 0, TAU); x.fill(); x.lineWidth = 3.4; x.beginPath(); x.moveTo(88, 54); x.lineTo(92, 66); x.stroke(); x.fillRect(42, 12, 7, 15); dot(x, 45.5, 9, 4.6, '#1A0D05'); }, 2);
  const dust = field(170, f => ({ x: f ? Math.random() * W : W + 20, y: H * (.2 + Math.random() * .8), v: 14 + Math.random() * 60, s: .5 + Math.random() * 1.4, p: Math.random() * TAU }), (d, dt) => { d.x -= d.v * (1 + gustV * 4) * dt; d.p += dt; d.y += Math.sin(d.p) * 5 * dt; return d.x < -20; }, d => { const a = .35 + .4 * Math.sin(d.p * 2); glow(g, d.x, d.y, d.s * 5, '#FFD27A', Math.max(0, a)); });
  return { base: '#15100F', step: dt => dust.step(dt), draw(t, dt) { g.drawImage(back, 0, 0, W, H); drawStars(st, t); g.drawImage(d1, 0, 0, W, H);
      const n = 3 + Math.round(growth * 4); for (let i = 0; i < n; i++) { const u = 1.12 - ((t * .0038 + i * .034) % 1.3), k = H * .062; if (u < -.05 || u > 1.05) continue; const y = ridgeF(u), s = (ridgeF(u + .01) - y) / (W * .01); g.save(); g.translate(u * W, y + 1); g.rotate(Math.atan(s) * .7); const ph = t * 2.2 + i * 1.3; g.strokeStyle = '#1A0D05'; g.lineWidth = k * .045; [.28, .36, .62, .70].forEach((q, m) => { g.beginPath(); g.moveTo((q - .5) * k * 1.2, -k * .42); g.lineTo((q - .5) * k * 1.2 + Math.sin(ph + m * 1.6) * k * .09, 0); g.stroke(); }); g.drawImage(camel, -k * .6, -k * 1.02, k * 1.2, k); g.restore(); }
      g.drawImage(d2, 0, 0, W, H); dust.step(dt); dust.draw(1); }, pulse() { gust(1.5); } };
};

// The things that can stand on his desktop and tell the time: a kitchen timer, a flip clock, an hourglass, a candle, a slab of slate.
// The body of each is a photograph-like picture (mini/*.webp); what moves in it is drawn here, to the measures of that picture.
import { useEffect, useRef, useState } from 'preact/hooks'; import { Fmt } from '../model/lang.js';

/** id, name, width and height at normal size. A `free` thing has no fixed shape. */
export const FACES = [
  { id: 'timer', name: 'Timer', w: 224, h: 224 }, { id: 'flip', name: 'Flip clock', w: 316, h: 173 }, { id: 'hourglass', name: 'Hourglass', w: 166, h: 270 }, { id: 'candle', name: 'Candle', w: 190, h: 264 }, { id: 'slate', name: 'Slate', w: 300, h: 100, free: true },
];
/** What he chose among the faces of before becomes the thing that is nearest to it. */
const BEFORE = { disc: 'timer', ring: 'timer', water: 'timer', sand: 'hourglass', flip: 'flip', led: 'flip', neon: 'flip', pixel: 'flip', scene: 'timer', glass: 'slate', clear: 'slate', pill: 'slate', bar: 'slate', note: 'slate', term: 'slate' };
export const faceOf = id => FACES.find(x => x.id === id) ?? FACES.find(x => x.id === BEFORE[id]) ?? FACES[0];
/** What he can choose, and what it is at first. `w` and `h` belong to the slate. */
export const LOOK = { face: 'timer', time: true, name: true, faint: false, w: 300, h: 100 };
export const sizeOf = look => { const F = faceOf(look.face); return F.free ? { w: look.w ?? F.w, h: look.h ?? F.h, free: true } : { w: F.w, h: F.h }; };

/** The state from the main window, as it is at this moment. */
export function moment(s) {
  const L = s.live, now = Date.now(), gone = L.running ? Math.max(0, (now - L.at) / 1000) : 0, active = L.active + gone, lap = L.lap + gone, r = L.rest, restLeft = r && !r.over ? Math.max(0, (r.startedAt + r.length * 1000 - now) / 1000) : 0, target = L.target;
  const left = L.until ? Math.max(0, (L.until - now) / 1000) : target - lap, over = !r && !L.until && ((L.slides && lap >= target) || L.past), up = L.complete && !r && !L.stop, still = !r && L.paused && !L.complete, counts = !r && (L.stop || L.complete);
  const secs = r ? restLeft : counts ? active : over ? lap - target : left, text = r ? Fmt.countdown(restLeft) : counts ? Fmt.clock(active) : over ? '+' + Fmt.clock(lap - target) : Fmt.countdown(left), k = r ? 1 - restLeft / Math.max(1, r.length) : L.stop ? active % 3600 / 3600 : L.until ? 1 - left / Math.max(1, (L.until - L.began) / 1000) : Math.min(1, lap / Math.max(1, target));
  // until its next second there is nothing to draw
  const next = r ? restLeft % 1 : L.until && !L.complete ? left % 1 : L.running ? 1 - (L.slides ? lap : active) % 1 : null;
  return { text, secs: counts || over ? Math.floor(secs) : Math.ceil(secs - 1e-6), full: r ? r.length : L.stop ? 3600 : L.until ? (L.until - L.began) / 1000 : target, over, up, still, rest: !!r, ready: !!r?.over, counts, done: Math.max(0, Math.min(1, k)), left: Math.max(0, Math.min(1, up ? 0 : L.stop && !r ? k : 1 - k)), next, moving: !still && !up && next !== null, L };
}
const TAU = Math.PI * 2, two = n => String(n).padStart(2, '0');

/** A kitchen timer: a full turn is one hour, or two, or four. The paper disc shows what is left, from the zero at the top. */
function Timer({ m, name, quiet, demo }) {
  const turn = m.L.slides && !m.rest ? Math.max(60, m.full) : [3600, 7200, 14400, 28800].find(x => x >= Math.min(28800, m.full) - 1), k = quiet || m.up || m.over ? 0 : Math.min(1, (m.counts ? m.secs % turn : m.secs) / turn), marks = 60, every = turn / 60 / 12;
  // like the real one it is read against the clock: the number of minutes grows to the left, and the disc closes towards the zero
  const a = -TAU * k, R = 37, p = `M50 50V${50 - R}A${R} ${R} 0 ${k > 0.5 ? 1 : 0} 0 ${50 + R * Math.sin(a)} ${50 - R * Math.cos(a)}Z`, long = m.text.length;
  return <><img class="body" src="mini/timer.webp" alt="" draggable={false} /><svg class="full" viewBox="0 0 100 100"><defs><radialGradient id="tpaper"><stop offset=".55" stop-color="#fff" stop-opacity=".09" /><stop offset="1" stop-color="#000" stop-opacity=".13" /></radialGradient><radialGradient id="thub" cx=".42" cy=".34" r=".8"><stop offset="0" stop-color="#fffefb" /><stop offset=".7" stop-color="#f3f0e9" /><stop offset="1" stop-color="#dcd8cf" /></radialGradient><filter id="tsoft" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy=".9" stdDeviation="1.1" flood-color="#1d1408" flood-opacity=".34" /></filter></defs>
    <g transform="translate(50 50) scale(.985) translate(-50 -50)">{k > 0.0005 && (k > 0.9995 ? <><circle cx="50" cy="50" r={R} fill="var(--c)" /><circle cx="50" cy="50" r={R} fill="url(#tpaper)" /></> : <><path d={p} fill="var(--c)" /><path d={p} fill="url(#tpaper)" /></>)}
      {Array.from({ length: marks }, (_, i) => { const big = i % 5 === 0; return <path d={big ? 'M50 11.500v4' : 'M50 11.500v2'} stroke="#26231e" stroke-opacity={big ? 1 : 0.72} stroke-width={big ? 0.8 : 0.34} transform={`rotate(${-i * 360 / marks} 50 50)`} />; })}
      {turn >= 3600 && Array.from({ length: 12 }, (_, i) => { const q = -i * TAU / 12; return <text x={50 + 29.4 * Math.sin(q)} y={50 - 29.4 * Math.cos(q) + 1.75} class="num" fill={i > 0 && i / 12 < k - 0.004 || (i === 0 && k > 0.93) ? '#fff' : '#26231e'}>{i * every}</text>; })}</g>
    <circle cx="50" cy="50" r="20.500" fill="url(#thub)" filter="url(#tsoft)" /><circle cx="50" cy="50" r="20.200" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width=".35" /></svg>
    <div class="hub"><Digits quiet={quiet} demo={demo} text={m.text} cls={long > 6 ? 'xl' : long > 5 ? 'long' : ''} />{name && <span class="nm" dir="auto">{name}</span>}</div></>;
}
const Digits = ({ quiet, demo, text, cls = '' }) => quiet ? <div class="n dots" id={demo ? undefined : 'miniTime'} aria-label="…"><i /><i /><i /></div> : <div class={'n ' + cls} id={demo ? undefined : 'miniTime'} dir="ltr">{text}</div>;

/** One leaf of the flip clock. The upper half falls, the lower half lands. */
function Leaf({ v, still }) {
  const [was, setWas] = useState(v), [turn, setTurn] = useState(0), now = useRef(v);
  useEffect(() => { if (now.current === v) return; setWas(now.current); now.current = v; if (!still) setTurn(n => n + 1); const id = setTimeout(() => setWas(v), 420); return () => clearTimeout(id); }, [v]);
  const old = still ? v : was; return <div class="leaf"><b class="up">{v}</b><b class="lo">{old}</b>{turn > 0 && old !== v && <><b class="up fall" key={'a' + turn}>{old}</b><b class="lo land" key={'b' + turn}>{v}</b></>}<i class="axle" /></div>;
}
function Flip({ m, name, quiet, demo }) {
  const h = Math.floor(m.secs / 3600), parts = quiet ? ['', '', ''] : [String(h), two(Math.floor(m.secs % 3600 / 60)), two(m.secs % 60)];
  return <><img class="body" src="mini/flip.webp" alt="" draggable={false} /><div class="leaves" dir="ltr">{parts.map((v, i) => <Leaf key={i} v={v} still={demo} />)}</div><span class="only" id={demo ? undefined : 'miniTime'} data-quiet={quiet ? 1 : undefined}>{quiet ? '' : m.text}</span>{name && <span class="nm" dir="auto">{name}</span>}</>;
}

// Half the width of the glass from the inside, from the upper plate (0) to the neck (1), as a share of the width of the picture; the lower half is the same, turned over.
const WALL = [0.312, 0.342, 0.360, 0.371, 0.376, 0.377, 0.376, 0.371, 0.362, 0.346, 0.324, 0.296, 0.267, 0.236, 0.202, 0.167, 0.133, 0.087, 0.045, 0.0165], N = 240;
const wall = t => { const x = Math.min(WALL.length - 1.001, Math.max(0, t * (WALL.length - 1))), i = Math.floor(x); return WALL[i] + (WALL[i + 1] - WALL[i]) * (x - i); };
// how much room there is in the upper bulb below a height (0 to 1): sand sinks fast where the glass is narrow
const ROOM = (() => { const l = new Float64Array(N + 1); for (let i = N - 1; i >= 0; i--) l[i] = l[i + 1] + wall((i + 0.5) / N) ** 2; return l.map(x => x / l[0]); })();
const heightOf = v => { let i = 0; while (i < N && ROOM[i] > v) i++; return i / N; };
const FULL = 0.74; // even full of sand there is air above it
/** Real sand in a real glass: what is gone from above lies below, in a heap. */
function Hourglass({ m, name, quiet, demo }) {
  const ref = useRef(null), grains = useRef(null), live = useRef(m); live.current = m;
  useEffect(() => {
    const c = ref.current; if (!c) return; let id = 0, last = 0, stop = false;
    const draw = () => {
      const r = c.getBoundingClientRect(), d = Math.min(3, devicePixelRatio || 1) * (demo ? 1 : 1), W = Math.max(40, Math.round(r.width * d)), H = Math.max(40, Math.round(r.height * d)); if (c.width !== W || c.height !== H) { c.width = W; c.height = H; }
      const g = c.getContext('2d'), M = live.current, sand = '#b98650', top = 0.112 * H, neck = 0.5 * H, bottom = 0.906 * H, mid = 0.4995 * W, part = M.L.stop && !M.rest ? 1 - M.done : M.left, up = quiet ? 0.5 : part;
      g.clearRect(0, 0, W, H); if (!grains.current) grains.current = texture(); const fill = () => { g.fillStyle = sand; g.fill(); g.save(); g.clip(); g.globalCompositeOperation = 'overlay'; g.globalAlpha = 0.55; g.fillStyle = g.createPattern(grains.current, 'repeat'); g.fillRect(0, 0, W, H); g.globalCompositeOperation = 'source-over'; const s = g.createLinearGradient(mid - 0.38 * W, 0, mid + 0.38 * W, 0); s.addColorStop(0, 'rgba(20,10,0,.42)'); s.addColorStop(0.25, 'rgba(20,10,0,.05)'); s.addColorStop(0.42, 'rgba(255,250,235,.22)'); s.addColorStop(0.7, 'rgba(20,10,0,.06)'); s.addColorStop(1, 'rgba(20,10,0,.46)'); g.globalAlpha = 1; g.fillStyle = s; g.fillRect(0, 0, W, H); g.restore(); };
      const X = (t, side) => mid + side * wall(t) * 0.965 * W, Y = t => top + (neck - top) * t, YY = t => bottom - (bottom - neck) * t;
      if (up > 0.002) { const t0 = heightOf(up * FULL), w = wall(t0) * 0.965 * W, dip = Math.min((neck - Y(t0)) * 0.55, w * 0.42) * (up < 0.995 ? 1 : 0.15); g.beginPath(); g.moveTo(mid - w, Y(t0)); g.bezierCurveTo(mid - w * 0.55, Y(t0) + dip * 0.12, mid - w * 0.22, Y(t0) + dip * 0.8, mid, Y(t0) + dip); g.bezierCurveTo(mid + w * 0.22, Y(t0) + dip * 0.8, mid + w * 0.55, Y(t0) + dip * 0.12, mid + w, Y(t0)); for (let t = t0; t <= 1; t += 0.02) g.lineTo(X(t, 1), Y(t)); g.lineTo(X(1, 1), neck); g.lineTo(X(1, -1), neck); for (let t = 1; t >= t0; t -= 0.02) g.lineTo(X(t, -1), Y(t)); g.closePath(); fill(); }
      const low = 1 - up; let peak = bottom; if (low > 0.002) {
        // the lower bulb fills from its floor: the level where the room above it is what is still empty, and on it a heap
        const v = 1 - low * FULL, level = heightDown(v), w = wall(level) * 0.965 * W, heap = Math.min(w * 0.36, (bottom - neck) * 0.3) * Math.min(1, 0.45 + low); peak = YY(level) - heap; const edge = Math.max(0, level - heap / (bottom - neck) * 0.12), we = wall(edge) * 0.965 * W; g.beginPath(); g.moveTo(mid - we, YY(edge)); g.quadraticCurveTo(mid - we * 0.35, peak + heap * 0.18, mid, peak); g.quadraticCurveTo(mid + we * 0.35, peak + heap * 0.18, mid + we, YY(edge)); for (let t = edge; t >= 0; t -= 0.02) g.lineTo(X(Math.max(0, t), 1), YY(Math.max(0, t))); g.lineTo(X(0, 1), bottom); g.lineTo(X(0, -1), bottom); for (let t = 0; t <= edge; t += 0.02) g.lineTo(X(t, -1), YY(t)); g.closePath(); fill();
      }
      if (M.moving && !quiet && up > 0.002) { const n = 46, w = Math.max(1, 0.0075 * W), now = performance.now() / 1000; g.fillStyle = sand; g.globalAlpha = 0.55; g.fillRect(mid - w * 0.42, neck - 2, w * 0.84, peak - neck + 2); g.globalAlpha = 1; for (let i = 0; i < n; i++) { const f = (i * 0.61803 + now * 1.45) % 1, y = neck + (peak - neck) * f * f, x = mid + Math.sin(i * 12.9898) * w * (0.55 + f * 0.9); g.fillStyle = i % 5 ? sand : 'rgba(255,246,222,.85)'; const s = Math.max(1, 0.0052 * W * (0.7 + (i % 3) * 0.28)); g.fillRect(x - s / 2, y, s, s * 1.35); } for (let i = 0; i < 7; i++) { const f = (i * 0.37 + now * 2.1) % 1, side = i % 2 ? 1 : -1; g.globalAlpha = 1 - f; g.fillStyle = sand; const s = Math.max(1, 0.005 * W); g.fillRect(mid + side * f * 0.055 * W, peak + (f * f * 0.03 - f * 0.018) * H, s, s); } g.globalAlpha = 1; }
    };
    const loop = t => { if (stop) return; if (t - last > 45) { last = t; draw(); } if (!demo && live.current.moving && !quiet) id = requestAnimationFrame(loop); }; draw(); if (!demo && m.moving && !quiet) id = requestAnimationFrame(loop); const o = new ResizeObserver(draw); o.observe(c); return () => { stop = true; cancelAnimationFrame(id); o.disconnect(); };
  }, [m.moving, quiet, demo, m.moving ? 0 : m.secs, m.up, m.L.at]);
  return <><canvas ref={ref} class="sand" /><img class="body" src="mini/hourglass.webp" alt="" draggable={false} />{name && <span class="nm" dir="auto">{name}</span>}<Digits quiet={quiet} demo={demo} text={m.text} /></>;
}
/** The height (0 floor to 1 neck) at which the lower bulb has the share `v` of its room still empty above it. */
const heightDown = v => { let i = N; while (i > 0 && ROOM[i] < v) i--; return Math.max(0, i / N); };
function texture() { const c = document.createElement('canvas'); c.width = c.height = 96; const g = c.getContext('2d'), p = g.createImageData(96, 96); let q = 7; for (let i = 0; i < p.data.length; i += 4) { q = (q * 16807) % 2147483647; const v = 70 + (q % 120); p.data[i] = p.data[i + 1] = p.data[i + 2] = v; p.data[i + 3] = 255; } g.putImageData(p, 0, 0); return c; }

/** A candle that burns down while he studies. Paused, it is out, and smokes a little. */
function Candle({ m, name, quiet, demo }) {
  const k = quiet ? 0.6 : m.L.stop && !m.rest ? 1 - m.done * 0.5 : m.left, melt = (1 - k) * 0.6, lit = !m.still && !m.up;
  return <div class={'wax ' + (lit ? 'lit' : 'out')} style={{ '--melt': melt }}><img class="body dish" src="mini/candle.webp" alt="" draggable={false} /><img class="body stem" src="mini/candle.webp" alt="" draggable={false} /><img class="body rim" src="mini/candle.webp" alt="" draggable={false} /><i class="glow" />{lit ? <div class="flame"><svg viewBox="0 0 40 84"><defs><radialGradient id="fl1" cx=".5" cy=".74" r=".72"><stop offset="0" stop-color="#fffbe6" /><stop offset=".34" stop-color="#ffe08a" /><stop offset=".68" stop-color="#ff9d2e" /><stop offset="1" stop-color="#f2590d" stop-opacity="0" /></radialGradient><radialGradient id="fl2" cx=".5" cy=".8" r=".6"><stop offset="0" stop-color="#5b8dff" stop-opacity=".75" /><stop offset="1" stop-color="#5b8dff" stop-opacity="0" /></radialGradient></defs><path d="M20 2C23 20 35 37 35 57 35 72 28.500 81 20 81S5 72 5 57C5 37 17 20 20 2Z" fill="url(#fl1)" /><path d="M20 30C22 41 27.500 50 27.500 61 27.500 71 24.500 77 20 77S12.500 71 12.500 61C12.500 50 18 41 20 30Z" fill="#fffdf2" opacity=".88" /><ellipse cx="20" cy="76" rx="9" ry="7" fill="url(#fl2)" /></svg></div> : m.still && <svg class="smoke" viewBox="0 0 40 90"><path d="M20 88C14 74 27 66 20 52S13 32 21 20 22 6 19 2" /></svg>}
    {name && <span class="nm" dir="auto">{name}</span>}<Digits quiet={quiet} demo={demo} text={m.text} /></div>;
}

/** Cut into stone, the groove below filled with the colour of the subject. */
const Slate = ({ m, name, quiet, demo }) => <><div class="stone" /><div class="cut"><Digits quiet={quiet} demo={demo} text={m.text} />{name && <span class="nm" dir="auto">{name}</span>}</div>{!quiet && <div class="groove"><i style={{ width: (m.up ? 1 : m.left) * 100 + '%' }} /></div>}</>;

const THINGS = { timer: Timer, flip: Flip, hourglass: Hourglass, candle: Candle, slate: Slate };
/** `s`: what the main window says. `look`: his choices. `demo`: a picture in the settings. */
export function Face({ s, look, demo }) {
  const m = moment(s), F = faceOf(look.face), Thing = THINGS[F.id], quiet = !look.time && !m.up, say = m.rest ? s.words.rest : m.still ? s.words.paused : m.up ? s.words.done : look.name ? s.name : '';
  return <div class="mfbox"><div class={`mf f-${F.id} ${m.over && !m.up ? 'over' : ''} ${m.up ? 'up' : ''} ${m.still ? 'still' : ''} ${quiet ? 'quiet' : ''} ${demo ? 'demo' : ''}`} style={{ '--c': m.over && !m.up ? '#e0523f' : m.rest ? '#3fae97' : s.accent ?? s.color }}><Thing m={m} name={say} quiet={quiet} demo={demo} /></div></div>;
}

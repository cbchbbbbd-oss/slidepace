// The things that can stand on his desktop and tell the time: a kitchen timer, a flip clock, an hourglass, a candle, a slab of slate,
// a record player, the moon, a glass of coffee, a sky of brass planets and a cherry tree. Five more are in minimore.jsx.
// The body of each is a photograph-like picture (mini/*.webp); what moves in it is drawn here, to the measures of that picture.
import { useEffect, useRef, useState } from 'preact/hooks'; import { Fmt } from '../model/lang.js'; import { Song, Tape, Drip, Ship, Jar } from './minimore.jsx'; import { World, WORLDS, worldOf, boxOf } from './miniworlds.jsx';

/** id, name, width and height at normal size. A `free` thing has no fixed shape. Nothing is written on it: the words stand beside it. Only the player of songs has them `inside`. */
export const FACES = [
  { id: 'timer', name: 'Timer', w: 224, h: 224 }, { id: 'flip', name: 'Flip clock', w: 316, h: 173 }, { id: 'hourglass', name: 'Hourglass', w: 166, h: 270 }, { id: 'candle', name: 'Candle', w: 190, h: 264 }, { id: 'slate', name: 'Slate', w: 300, h: 100, free: true },
  { id: 'record', name: 'Record player', w: 264, h: 233 }, { id: 'moon', name: 'Moon', w: 210, h: 210 }, { id: 'coffee', name: 'Coffee', w: 232, h: 238 }, { id: 'planets', name: 'Planets', w: 226, h: 226 }, { id: 'tree', name: 'Cherry tree', w: 212, h: 261 },
  { id: 'song', name: 'Now playing', w: 236, h: 438, inside: true }, { id: 'tape', name: 'Cassette', w: 284, h: 181 }, { id: 'drip', name: 'Infusion', w: 100, h: 289 }, { id: 'ship', name: 'Ship in a bottle', w: 306, h: 146 }, { id: 'jar', name: 'Jar of fireflies', w: 135, h: 272 },
];
/** What he chose among the faces of before becomes the thing that is nearest to it. */
const BEFORE = { disc: 'timer', ring: 'timer', water: 'timer', sand: 'hourglass', flip: 'flip', led: 'flip', neon: 'flip', pixel: 'flip', scene: 'timer', glass: 'slate', clear: 'slate', pill: 'slate', bar: 'slate', note: 'slate', term: 'slate' };
/** On a journey, unless he wants it otherwise, the thing is the small world of that journey (`world:sea`). */
export const faceOn = (look, road) => { const w = look.journey !== false && worldOf(road); return w ? 'world:' + w : look.face; };
const worldFace = id => { const w = String(id ?? '').startsWith('world:') && id.slice(6); return w && WORLDS[w] ? { id, world: w, name: 'The journey', ...boxOf(w) } : null; };
export const faceOf = id => worldFace(id) ?? FACES.find(x => x.id === id) ?? FACES.find(x => x.id === BEFORE[id]) ?? FACES[0];
/** What he can choose, and what it is at first. `w` and `h` belong to the slate. */
export const LOOK = { face: 'timer', journey: true, time: true, name: true, faint: false, info: 'always', side: 'auto', w: 300, h: 100 };
/** The room for the words beside the thing, the air between the two, and the height they need. */
export const PLATE = 172, AIR = 14, TALL = 214;
export const sizeOf = look => { const F = faceOf(look.face); return { ...(F.free ? { w: look.w ?? F.w, h: look.h ?? F.h, free: true } : { w: F.w, h: F.h }), ...(F.inside ? { wing: 0, tall: 0 } : { wing: PLATE + AIR, tall: TALL }) }; };

/** The state from the main window, as it is at this moment. */
export function moment(s) {
  const L = s.live, now = Date.now(), gone = L.running ? Math.max(0, (now - L.at) / 1000) : 0, active = L.active + gone, lap = L.lap + gone, r = L.rest, restLeft = r && !r.over ? Math.max(0, (r.startedAt + r.length * 1000 - now) / 1000) : 0, target = L.target;
  const left = L.until ? Math.max(0, (L.until - now) / 1000) : target - lap, over = !r && !L.until && ((L.slides && lap >= target) || L.past), up = L.complete && !r && !L.stop, still = !r && L.paused && !L.complete, counts = !r && (L.stop || L.complete);
  const secs = r ? restLeft : counts ? active : over ? lap - target : left, text = r ? Fmt.countdown(restLeft) : counts ? Fmt.clock(active) : over ? '+' + Fmt.clock(lap - target) : Fmt.countdown(left), k = r ? 1 - restLeft / Math.max(1, r.length) : L.stop ? active % 3600 / 3600 : L.until ? 1 - left / Math.max(1, (L.until - L.began) / 1000) : Math.min(1, lap / Math.max(1, target));
  // until its next second there is nothing to draw
  const next = r ? restLeft % 1 : L.until && !L.complete ? left % 1 : L.running ? 1 - (L.slides ? lap : active) % 1 : null;
  return { text, secs: counts || over ? Math.floor(secs) : Math.ceil(secs - 1e-6), full: r ? r.length : L.stop ? 3600 : L.until ? (L.until - L.began) / 1000 : target, over, up, still, rest: !!r, ready: !!r?.over, counts, done: Math.max(0, Math.min(1, k)), left: Math.max(0, Math.min(1, up ? 0 : L.stop && !r ? k : 1 - k)), next, moving: !still && !up && next !== null, act: r ? r.length - restLeft : active, L };
}
const TAU = Math.PI * 2, two = n => String(n).padStart(2, '0');

/** A kitchen timer: a full turn is one hour, or two, or four. The paper disc shows what is left, from the zero at the top. */
function Timer({ m, quiet }) {
  const turn = m.L.slides && !m.rest ? Math.max(60, m.full) : [3600, 7200, 14400, 28800].find(x => x >= Math.min(28800, m.full) - 1), k = quiet || m.up || m.over ? 0 : Math.min(1, (m.counts ? m.secs % turn : m.secs) / turn), marks = 60, every = turn / 60 / 12;
  // like the real one it is read against the clock: the number of minutes grows to the left, and the disc closes towards the zero
  const a = -TAU * k, R = 37, p = `M50 50V${50 - R}A${R} ${R} 0 ${k > 0.5 ? 1 : 0} 0 ${50 + R * Math.sin(a)} ${50 - R * Math.cos(a)}Z`;
  return <><img class="body" src="mini/timer.webp" alt="" draggable={false} /><Tint of="timer" /><svg class="full" viewBox="0 0 100 100"><defs><radialGradient id="tpaper"><stop offset=".55" stop-color="#fff" stop-opacity=".09" /><stop offset="1" stop-color="#000" stop-opacity=".13" /></radialGradient><radialGradient id="thub" cx=".42" cy=".34" r=".8"><stop offset="0" stop-color="#fffefb" /><stop offset=".7" stop-color="#f3f0e9" /><stop offset="1" stop-color="#dcd8cf" /></radialGradient><filter id="tsoft" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy=".9" stdDeviation="1.1" flood-color="#1d1408" flood-opacity=".34" /></filter></defs>
    <g transform="translate(50 50) scale(.985) translate(-50 -50)">{k > 0.0005 && (k > 0.9995 ? <><circle cx="50" cy="50" r={R} fill="var(--c)" /><circle cx="50" cy="50" r={R} fill="url(#tpaper)" /></> : <><path d={p} fill="var(--c)" /><path d={p} fill="url(#tpaper)" /></>)}
      {Array.from({ length: marks }, (_, i) => { const big = i % 5 === 0; return <path d={big ? 'M50 11.5v4' : 'M50 11.5v2'} stroke="#26231e" stroke-opacity={big ? 1 : 0.72} stroke-width={big ? 0.8 : 0.34} transform={`rotate(${-i * 360 / marks} 50 50)`} />; })}
      {turn >= 3600 && Array.from({ length: 12 }, (_, i) => { const q = -i * TAU / 12; return <text x={50 + 29.4 * Math.sin(q)} y={50 - 29.4 * Math.cos(q) + 1.75} class="num" fill={i > 0 && i / 12 < k - 0.004 || (i === 0 && k > 0.93) ? '#fff' : '#26231e'}>{i * every}</text>; })}</g>
    <circle cx="50" cy="50" r="20.5" fill="url(#thub)" filter="url(#tsoft)" /><circle cx="50" cy="50" r="20.2" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width=".35" /><g transform={`rotate(${-360 * k} 50 50)`}><path d="M50 32.5v9" stroke="#26231e" stroke-width="1.5" stroke-linecap="round" /><path d="M50.7 32.7v8.7" stroke="#fff" stroke-opacity=".7" stroke-width=".35" /></g><circle cx="50" cy="50" r="12.5" fill="url(#thub)" stroke="#000" stroke-opacity=".07" stroke-width=".4" /></svg></>;
}
export const Digits = ({ quiet, demo, text, cls = '' }) => quiet ? <div class="n dots" id={demo ? undefined : 'miniTime'} aria-label="…"><i /><i /><i /></div> : <div class={'n ' + cls} id={demo ? undefined : 'miniTime'} dir="ltr">{text}</div>;

/** One leaf of the flip clock. The upper half falls, the lower half lands. */
function Leaf({ v, still }) {
  const [was, setWas] = useState(v), [turn, setTurn] = useState(0), now = useRef(v);
  useEffect(() => { if (now.current === v) return; setWas(now.current); now.current = v; if (!still) setTurn(n => n + 1); const id = setTimeout(() => setWas(v), 420); return () => clearTimeout(id); }, [v]);
  const old = still ? v : was; return <div class="leaf"><b class="up">{v}</b><b class="lo">{old}</b>{turn > 0 && old !== v && <><b class="up fall" key={'a' + turn}>{old}</b><b class="lo land" key={'b' + turn}>{v}</b></>}<i class="axle" /></div>;
}
function Flip({ m, quiet, demo }) {
  const h = Math.floor(m.secs / 3600), parts = quiet ? ['', '', ''] : [String(h), two(Math.floor(m.secs % 3600 / 60)), two(m.secs % 60)];
  return <><img class="body" src="mini/flip.webp" alt="" draggable={false} /><Tint of="flip" /><div class="leaves" dir="ltr">{parts.map((v, i) => <Leaf key={i} v={v} still={demo} />)}</div></>;
}

// Half the width of the glass from the inside, from the upper plate (0) to the neck (1), as a share of the width of the picture; the lower half is the same, turned over.
const WALL = [0.312, 0.342, 0.360, 0.371, 0.376, 0.377, 0.376, 0.371, 0.362, 0.346, 0.324, 0.296, 0.267, 0.236, 0.202, 0.167, 0.133, 0.087, 0.045, 0.0165], N = 240;
const wall = t => { const x = Math.min(WALL.length - 1.001, Math.max(0, t * (WALL.length - 1))), i = Math.floor(x); return WALL[i] + (WALL[i + 1] - WALL[i]) * (x - i); };
// how much room there is in the upper bulb below a height (0 to 1): sand sinks fast where the glass is narrow
const ROOM = (() => { const l = new Float64Array(N + 1); for (let i = N - 1; i >= 0; i--) l[i] = l[i + 1] + wall((i + 0.5) / N) ** 2; return l.map(x => x / l[0]); })();
const heightOf = v => { let i = 0; while (i < N && ROOM[i] > v) i++; return i / N; };
const FULL = 0.74; // even full of sand there is air above it
/** Real sand in a real glass: what is gone from above lies below, in a heap. */
function Hourglass({ m, quiet, demo }) {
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
  return <><canvas ref={ref} class="sand" /><img class="body" src="mini/hourglass.webp" alt="" draggable={false} /><Tint of="hourglass" /></>;
}
/** The height (0 floor to 1 neck) at which the lower bulb has the share `v` of its room still empty above it. */
const heightDown = v => { let i = N; while (i > 0 && ROOM[i] < v) i--; return Math.max(0, i / N); };
function texture() { const c = document.createElement('canvas'); c.width = c.height = 96; const g = c.getContext('2d'), p = g.createImageData(96, 96); let q = 7; for (let i = 0; i < p.data.length; i += 4) { q = (q * 16807) % 2147483647; const v = 70 + (q % 120); p.data[i] = p.data[i + 1] = p.data[i + 2] = v; p.data[i + 3] = 255; } g.putImageData(p, 0, 0); return c; }

/** A candle that burns down while he studies. Paused, it is out, and smokes a little. */
function Candle({ m, quiet }) {
  const k = quiet ? 0.6 : m.L.stop && !m.rest ? 1 - m.done * 0.5 : m.left, melt = (1 - k) * 0.6, lit = !m.still && !m.up;
  return <div class={'wax ' + (lit ? 'lit' : 'out')} style={{ '--melt': melt }}><img class="body dish" src="mini/candle.webp" alt="" draggable={false} /><img class="body stem" src="mini/candle.webp" alt="" draggable={false} /><Tint of="candle" cls="stem" /><img class="body rim" src="mini/candle.webp" alt="" draggable={false} /><Tint of="candle" cls="rim" /><i class="glow" />{lit ? <div class="flame"><svg viewBox="0 0 40 84"><defs><radialGradient id="fl1" cx=".5" cy=".74" r=".72"><stop offset="0" stop-color="#fffbe6" /><stop offset=".34" stop-color="#ffe08a" /><stop offset=".68" stop-color="#ff9d2e" /><stop offset="1" stop-color="#f2590d" stop-opacity="0" /></radialGradient><radialGradient id="fl2" cx=".5" cy=".8" r=".6"><stop offset="0" stop-color="#5b8dff" stop-opacity=".75" /><stop offset="1" stop-color="#5b8dff" stop-opacity="0" /></radialGradient></defs><path d="M20 2C23 20 35 37 35 57 35 72 28.5 81 20 81S5 72 5 57C5 37 17 20 20 2Z" fill="url(#fl1)" /><path d="M20 30C22 41 27.5 50 27.5 61 27.5 71 24.5 77 20 77S12.5 71 12.5 61C12.5 50 18 41 20 30Z" fill="#fffdf2" opacity=".88" /><ellipse cx="20" cy="76" rx="9" ry="7" fill="url(#fl2)" /></svg></div> : m.still && <svg class="smoke" viewBox="0 0 40 90"><path d="M20 88C14 74 27 66 20 52S13 32 21 20 22 6 19 2" /></svg>}</div>;
}

/** Cut into stone, the groove below filled with the colour of his theme. */
const Slate = ({ m, quiet }) => <><div class="stone" /><i class="tint" /><div class="cut"><Digits quiet={quiet} demo text={m.text} /></div>{!quiet && <div class="groove"><i style={{ width: (m.up ? 1 : m.left) * 100 + '%' }} /></div>}</>;

/** The part of a thing that takes the colour of his theme: the same picture as a stencil, over it. `cls` says which part. */
export const Tint = ({ of, cls = '' }) => <i class={'tint ' + cls} style={{ '--of': `url(mini/${of}.webp)` }} />;

/** A record that plays while he studies. The arm wanders from the first groove to the last; paused, it goes back to its rest. */
function Record({ m, quiet, demo }) {
  const part = quiet ? 0.4 : m.done, on = !m.still && !m.up;
  return <div class={'deck ' + (on && !demo ? 'on' : '')}><img class="body" src="mini/player.webp" alt="" draggable={false} /><div class="disc"><i class="grooves" /><div class="turn"><svg viewBox="-50 -50 100 100"><defs><radialGradient id="rsheen" cx=".36" cy=".3" r=".9"><stop offset="0" stop-color="#fff" stop-opacity=".3" /><stop offset=".55" stop-color="#fff" stop-opacity="0" /><stop offset="1" stop-color="#000" stop-opacity=".28" /></radialGradient></defs><circle r="50" fill="var(--c)" /><g fill="none" stroke="var(--on)"><circle r="45.5" stroke-opacity=".35" stroke-width=".8" /><circle r="17" stroke-opacity=".28" stroke-width=".7" /><path d="M-31-17h20M-31-12.5h13M11 14h20M11 18.5h14M11 23h17" stroke-opacity=".55" stroke-width="1.9" /></g><path d="M0-36l2.6 5.3 5.800.800-4.2 4.1 1 5.800L0-22.700-5.200-20l1-5.800-4.200-4.1 5.800-.800Z" fill="var(--on)" fill-opacity=".5" /><circle r="50" fill="url(#rsheen)" /></svg></div><i class="sheen" /><i class="pin" /></div>
    <img class="arm" src="mini/arm.webp" alt="" draggable={false} style={{ transform: `rotate(${on ? 19.6 + 18.6 * part : 1.5}deg)` }} /></div>;
}

/** The moon of his own month: a thin crescent when he begins, and full when the time is up. */
function Moon({ m, quiet }) {
  const f = quiet ? 0.62 : m.up ? 1 : 0.03 + 0.97 * m.done, rx = Math.abs(1 - 2 * f) * 50.6;
  return <><i class="halo" style={{ opacity: 0.25 + 0.75 * f }} /><img class="body" src="mini/moon.webp" alt="" draggable={false} /><Tint of="moon" /><svg class="full" viewBox="0 0 100 100"><defs><clipPath id="mdisc"><circle cx="50" cy="50" r="50" /></clipPath><filter id="msoft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="1.15" /></filter><radialGradient id="mball" cx=".44" cy=".4" r=".62"><stop offset=".55" stop-color="#05070d" stop-opacity="0" /><stop offset="1" stop-color="#05070d" stop-opacity=".5" /></radialGradient></defs><g clip-path="url(#mdisc)"><circle cx="50" cy="50" r="50" fill="url(#mball)" />{f < 0.999 && <path d={`M50-.6A50.6 50.6 0 0 0 50 100.600A${rx.toFixed(2)} 50.6 0 0 ${f < 0.5 ? 0 : 1} 50-.6Z`} fill="#0b0c12" fill-opacity=".92" filter="url(#msoft)" />}</g></svg></>;
}

// the inside of the glass in the picture: its width at the rim and at the bottom, as shares of a picture 1000 wide and 886 high
const cupX = (y, side) => side < 0 ? 176 + (y - 40) * 0.1 : 777 - (y - 40) * 0.076;
/** A glass of coffee. It is hot at the beginning, and the last sip comes with the last minute. */
function Coffee({ m, quiet, demo }) {
  const k = quiet ? 0.55 : m.L.stop && !m.rest ? 1 - m.done : m.left, y = 690 - 548 * k, a = cupX(y, -1), b = cupX(y, 1), c = (a + b) / 2, rx = (b - a) / 2, ry = 17 + y * 0.016, l = cupX(690, -1), r = cupX(690, 1), hot = !m.still && !m.up && k > 0.04;
  return <><div class="cup"><img class="body" src="mini/cup.webp" alt="" draggable={false} /><Tint of="cup" />{k > 0.004 && <><svg class="full" viewBox="0 0 1000 886" preserveAspectRatio="none"><defs><linearGradient id="cbody"><stop offset="0" stop-color="#7a3d17" /><stop offset=".09" stop-color="#3d1b0a" /><stop offset=".45" stop-color="#241006" /><stop offset=".86" stop-color="#351708" /><stop offset="1" stop-color="#8a4a1f" /></linearGradient><linearGradient id="cdeep" x2="0" y2="1"><stop offset="0" stop-color="#a8672f" stop-opacity=".85" /><stop offset=".07" stop-color="#6d3917" stop-opacity=".5" /><stop offset=".22" stop-color="#000" stop-opacity="0" /><stop offset=".9" stop-color="#a55a22" stop-opacity="0" /><stop offset="1" stop-color="#a55a22" stop-opacity=".6" /></linearGradient><radialGradient id="ccrema" cx=".42" cy=".3" r=".75"><stop offset="0" stop-color="#e2ba83" /><stop offset=".6" stop-color="#c08a4f" /><stop offset="1" stop-color="#8b5728" /></radialGradient></defs>
      <path d={`M${a} ${y}L${l} 672Q${l + 6} 712 ${(l + r) / 2} 714Q${r - 6} 712 ${r} 672L${b} ${y}A${rx} ${ry} 0 0 1 ${a} ${y}Z`} fill="url(#cbody)" /><path d={`M${a} ${y}L${l} 672Q${l + 6} 712 ${(l + r) / 2} 714Q${r - 6} 712 ${r} 672L${b} ${y}A${rx} ${ry} 0 0 1 ${a} ${y}Z`} fill="url(#cdeep)" /><ellipse cx={c} cy={y} rx={rx} ry={ry} fill="url(#ccrema)" /><ellipse cx={c} cy={y} rx={rx - 3} ry={ry - 2} fill="none" stroke="#f3d6a8" stroke-opacity=".55" stroke-width="3" /></svg><img class="body over" src="mini/cup.webp" alt="" draggable={false} style={{ clipPath: `polygon(${a / 10}% ${y / 8.86}%,${b / 10}% ${y / 8.86}%,${r / 10}% 79%,${l / 10}% 79%)` }} /></>}</div>
    {hot && !demo && <svg class="steam" viewBox="0 0 200 120"><path d="M58 118C36 92 78 78 56 50S48 18 64 4" /><path d="M102 118C124 90 82 76 104 44S114 14 96 0" /><path d="M146 118C126 96 164 78 144 54S140 24 154 10" /></svg>}</>;
}

/** A sky of brass. The outer planet goes round once in the whole time, the middle one in an hour, the small one in a minute. */
function Planets({ m, quiet, demo }) {
  const go = quiet ? 0 : m.up ? 0 : m.done, sec = Math.floor(m.act), rings = [['far', go * 360, 37.600], ['mid', m.up ? 0 : sec / 10, 27.900], ['near', m.up ? 0 : sec * 6, 18.500]], R = 37.6, a = go * TAU, arc = go > 0.002 && !quiet;
  return <><img class="body" src="mini/orrery.webp" alt="" draggable={false} /><Tint of="orrery" /><svg class="full" viewBox="0 0 100 100">{(arc || m.up) && (go > 0.998 || m.up ? <circle cx="50" cy="50" r={R} class="way" /> : <path class="way" d={`M50 ${50 - R}A${R} ${R} 0 ${go > 0.5 ? 1 : 0} 1 ${50 + R * Math.sin(a)} ${50 - R * Math.cos(a)}`} />)}</svg>
    {rings.map(([id, q, r]) => <div class={'orbit ' + id} style={{ transform: `rotate(${q}deg)`, transition: demo ? 'none' : undefined }}><i style={{ top: 50 - r + '%', transform: `translate(-50%,-50%) rotate(${-q}deg)`, transition: demo ? 'none' : undefined }} /></div>)}</>;
}

const step = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); }, TW = 440, TH = 542, FOOT = [0.512, 0.728];
let grown = null; // the picture of the tree, taken apart once: how far each point is from the root, whether it is blossom, and when it opens
function tree() {
  return grown ??= new Promise((ok, no) => { const i = new Image(); i.onerror = no; i.onload = () => {
    const c = document.createElement('canvas'); c.width = TW; c.height = TH; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(i, 0, 0, TW, TH); const p = g.getImageData(0, 0, TW, TH).data, n = TW * TH, far = new Float32Array(n), bloom = new Float32Array(n), at = new Float32Array(n);
    const cell = 26, cw = Math.ceil(TW / cell) + 2, dice = Float32Array.from({ length: cw * (Math.ceil(TH / cell) + 2) }, (_, i) => { const x = Math.sin(i * 127.1 + 11.7) * 43758.5453; return x - Math.floor(x); }), smooth = (x, y) => { const X = x / cell, Y = y / cell, a = Math.floor(X), b = Math.floor(Y), u = step(0, 1, X - a), v = step(0, 1, Y - b), d = (q, w) => dice[(b + w) * cw + a + q]; return (d(0, 0) * (1 - u) + d(1, 0) * u) * (1 - v) + (d(0, 1) * (1 - u) + d(1, 1) * u) * v; };
    for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) { const k = y * TW + x, r = p[k * 4], gr = p[k * 4 + 1], b = p[k * 4 + 2], q = smooth(x, y); far[k] = Math.hypot((x / TW - FOOT[0]) * TW, (y / TH - FOOT[1]) * TH) / (0.735 * TH) + (q - 0.5) * 0.12; bloom[k] = step(0.84, 0.95, b / Math.max(1, gr)) * step(78, 122, (r + gr + b) / 3); at[k] = 0.42 + 0.5 * smooth(y + 60, x); }
    ok({ p, far, bloom, at });
  }; i.src = 'mini/treefull.webp'; });
}
/** A cherry tree. It stands there as a sprout, puts out leaves, and blossoms branch by branch until it is all in flower. */
function Tree({ m, quiet, demo }) {
  const ref = useRef(null), k = quiet || m.up ? 1 : m.done, shown = Math.round(k * 700) / 700;
  useEffect(() => { let off = false; tree().then(({ p, far, bloom, at }) => {
    const c = ref.current; if (off || !c) return; if (c.width !== TW) { c.width = TW; c.height = TH; } const g = c.getContext('2d'), out = g.createImageData(TW, TH), o = out.data, reach = 0.2 + 0.98 * Math.pow(shown, 0.75), last = Math.floor(TH * 0.728);
    for (let i = 0, y = 0; y <= last; y++) for (let x = 0; x < TW; x++, i++) { const q = i * 4, A = p[q + 3]; if (!A) continue; const v = 1 - step(reach - 0.07, reach, far[i]); if (v <= 0) continue; let r = p[q], G = p[q + 1], b = p[q + 2]; const w = bloom[i] * (1 - step(at[i], at[i] + 0.07, shown)); if (w > 0) { const L = Math.max(0, Math.min(1, ((r + G + b) / 3 - 96) / 150)), t = L * L; r += (58 + 96 * t - r) * w; G += (82 + 98 * t - G) * w; b += (30 + 46 * t - b) * w; } o[q] = r; o[q + 1] = G; o[q + 2] = b; o[q + 3] = A * v; }
    g.putImageData(out, 0, 0);
  }).catch(() => { }); return () => { off = true; }; }, [shown]);
  const size = 0.34 + 0.66 * Math.pow(k, 0.62), young = k < 0.045;
  return <div class={'plant ' + (m.still || m.up || demo ? 'calm' : '')}><img class="body pot" src={young ? 'mini/pot.webp' : 'mini/treefull.webp'} alt="" draggable={false} /><Tint of="treefull" /><div class="grow" style={{ transform: `scale(${size})`, opacity: young ? 0 : 1 }}><canvas ref={ref} /></div>{!demo && k > 0.72 && !m.still && Array.from({ length: m.up ? 7 : 2 }, (_, i) => <i class="petal" key={i} style={{ left: 22 + i * 37 % 58 + '%', top: 16 + i * 23 % 34 + '%', animationDelay: -i * 2.7 + 's', animationDuration: 6.5 + i % 3 * 1.7 + 's' }} />)}</div>;
}

/** How much of the road he is on lies behind him, carried on from what the main window said last. */
const wayOf = (s, m) => { const w = s.way; if (!w) return undefined; const gone = m.rest || !s.live.running ? 0 : Math.max(0, m.act - s.live.active); return w.each > 0 ? Math.min(1, w.share + gone / w.each) : w.share; };
const THINGS = { timer: Timer, flip: Flip, hourglass: Hourglass, candle: Candle, slate: Slate, record: Record, moon: Moon, coffee: Coffee, planets: Planets, tree: Tree, song: Song, tape: Tape, drip: Drip, ship: Ship, jar: Jar };
const tone = (s, m) => m.over && !m.up ? '#e0523f' : m.rest ? '#3fae97' : s.accent ?? s.color, light = c => { const [r, g, b] = (/^#?(..)(..)(..)/.exec(c) ?? [0, '80', '80', '80']).slice(1).map(x => parseInt(x, 16)); return r * 0.299 + g * 0.587 + b * 0.114; };
/** What stands beside the thing: the time, what he is studying, and its few buttons (`children`). It wears the colours of his theme. */
export function Plate({ s, look, demo, children }) {
  const m = moment(s), W = s.words, B = s.beside ?? {}, back = s.plate ?? (s.light ? '#ffffff' : '#1b1c21'), dark = light(back) < 128, quiet = !look.time && !m.up, state = m.rest ? W.rest : m.still ? W.paused : m.up ? W.done : '', rows = [[W.slides, B.slides], [W.ends, quiet || m.still || m.up ? '' : B.ends], [W.today, quiet ? '' : B.today, s.dir]].filter(x => x[1]);
  return <div class="plate" dir={s.dir} data-dark={dark ? 1 : undefined} style={{ '--back': back, '--ink': dark ? '#f3f3f5' : '#191a1f', '--c': tone(s, m), '--onc': light(tone(s, m)) > 140 ? '#17151a' : '#fff' }}><Digits quiet={quiet} demo={demo} text={m.text} cls={(m.text.length > 7 ? 'xl' : m.text.length > 5 ? 'long' : '') + (m.over && !m.up ? ' late' : '') + (m.still ? ' halted' : '')} />
    {(state || look.name) && <div class="who">{state && <em>{state}</em>}{look.name && <b dir="auto">{s.name}</b>}{look.name && B.lecture && <span dir="auto">{B.lecture}</span>}</div>}{rows.length > 0 && <dl>{rows.map(([k, v, d]) => <div><dt>{k}</dt><dd dir={d ?? 'ltr'}>{v}</dd></div>)}</dl>}{children}</div>;
}
/** `s`: what the main window says. `look`: his choices. `demo`: a picture in the settings. `act`: what the buttons do that a thing has on itself. */
export function Face({ s, look, demo, act }) {
  const m = moment(s), F = faceOf(look.face), Thing = F.world ? World : THINGS[F.id], quiet = !look.time && !m.up;
  const c = tone(s, m);
  return <div class="mfbox"><div class={`mf ${F.world ? 'f-world w-' + F.world : 'f-' + F.id} ${m.over && !m.up ? 'over' : ''} ${m.up ? 'up' : ''} ${m.still ? 'still' : ''} ${quiet ? 'quiet' : ''} ${demo ? 'demo' : ''}`} style={{ '--c': c, '--on': light(c) > 140 ? '#17151a' : '#fff' }}><Thing m={m} quiet={quiet} demo={demo} s={s} look={look} act={act} {...(F.world ? { id: F.world, road: s.way?.id, share: wayOf(s, m) } : {})} /></div></div>;
}

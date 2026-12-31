// What the app has to say for a moment. It falls from the edge as a small drop, opens into a pane of glass, and closes the same way.
// More than one lie behind each other; the mouse over them spreads them out. Pushed upwards, or clicked, one is gone.
import { useEffect, useLayoutEffect, useRef, useState } from 'preact/hooks'; import { Icon } from './kit.jsx';

/** A spring as a curve for the browser: z is how much it is held back, w how quick it is. */
const spring = (z, w, n = 44) => { const d = w * Math.sqrt(1 - z * z); return `linear(${Array.from({ length: n + 1 }, (_, i) => { const t = i / n; return +(i === n ? 1 : 1 - Math.exp(-z * w * t) * (Math.cos(d * t) + z * w / d * Math.sin(d * t))).toFixed(4); }).join(',')})`; };
export const FALLS = spring(0.78, 9.5), OPENS = spring(0.86, 9), still = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
const GONE = 420, GAP = 10, PEEK = 9;

/** The part of the day that is done: it runs from where it stood to where it stands now, and is ticked at the end. */
function Ring({ from = 0, to = 1, full }) {
  const r = 24, L = 2 * Math.PI * r, a = useRef(null), at = v => L * (1 - Math.max(0, Math.min(1, v)));
  useEffect(() => { if (!still()) a.current.animate([{ strokeDashoffset: at(from) }, { strokeDashoffset: at(to) }], { duration: 1100, delay: 420, easing: 'cubic-bezier(.3,.05,.15,1)', fill: 'backwards' }); }, []);
  return <svg class={'nt-ring' + (full ? ' nt-done' : '')} viewBox="0 0 56 56" width="56" height="56" fill="none" stroke-linecap="round"><circle cx="28" cy="28" r={r} stroke="currentColor" stroke-opacity=".18" stroke-width="5" /><circle ref={a} cx="28" cy="28" r={r} stroke="currentColor" stroke-width="5" stroke-dasharray={L} stroke-dashoffset={at(to)} transform="rotate(-90 28 28)" /><path class="nt-tick" d="M19.500 28.500l6 6 11.500-12.500" stroke="currentColor" stroke-width="4.200" stroke-linejoin="round" pathLength="1" /></svg>;
}
const TINT = { check: 'var(--ok)', alert: 'var(--warn)', moon: '#6f6bf0', tree: '#3fa35b', copy: 'var(--accent)' };
const Mark = ({ x, pic }) => x.ring ? <Ring {...x.ring} /> : pic ? <span class="nt-pic">{pic}</span> : <span class="nt-sign" style={{ background: TINT[x.icon] ?? 'var(--accent)', color: ['copy', 'info', undefined].includes(x.icon) ? 'var(--on)' : '#fff' }}>{x.icon === 'check' ? <svg viewBox="0 0 20 20" width="19" height="19" fill="none" stroke="currentColor" stroke-width="2.600" stroke-linecap="round" stroke-linejoin="round"><path class="nt-tick" d="M4.600 10.600l3.700 3.700 7.200-8" pathLength="1" /></svg> : <Icon n={x.icon ?? 'info'} s={18} />}</span>;

function One({ x, pic, lie, leaving, front, spread, onDrop, onTap, onButton, size }) {
  const box = useRef(null), inner = useRef(null), glass = useRef(null), mark = useRef(null), words = useRef(null), pull = useRef(null), slim = !!x.plain && !x.ring;
  useLayoutEffect(() => {
    const measure = () => size(x.id, box.current?.offsetWidth ?? 0, box.current?.offsetHeight ?? 0); measure(); const o = new ResizeObserver(measure); o.observe(box.current);
    if (still()) inner.current.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 200 }); else {
      const w = box.current.offsetWidth, h = box.current.offsetHeight, m = mark.current, d = Math.min(h, m.offsetHeight + 16), side = (w - d) / 2, off = w / 2 - (m.offsetLeft + m.offsetWidth / 2), up = (h - d) / 2, moves = { fill: 'backwards' };
      inner.current.animate([{ transform: 'translateY(-150px) scale(.72)' }, { transform: 'none' }], { ...moves, duration: 720, easing: FALLS });
      glass.current.animate([{ clipPath: `inset(${up}px ${side}px round ${d / 2}px)` }, { clipPath: `inset(0px 0px round ${slim ? h / 2 : 28}px)` }], { ...moves, duration: 760, delay: 210, easing: OPENS });
      m.animate([{ transform: `translateX(${off}px)` }, { transform: 'none' }], { ...moves, duration: 760, delay: 210, easing: OPENS });
      words.current.animate([{ opacity: 0, filter: 'blur(8px)', transform: `translateX(${off > 0 ? 18 : -18}px)` }, { opacity: 1, filter: 'blur(0)', transform: 'none' }], { ...moves, duration: 460, delay: 380, easing: 'cubic-bezier(.2,.7,.2,1)' });
      box.current.querySelector('.nt-shade').animate([{ opacity: 0 }, { opacity: 1 }], { ...moves, duration: 420, delay: 400, easing: 'ease-out' });
    }
    return () => o.disconnect();
  }, []);
  useLayoutEffect(() => {
    if (!leaving) return; const keep = { fill: 'forwards' }; if (still()) { inner.current.animate([{ opacity: 1 }, { opacity: 0 }], { ...keep, duration: 180 }); return; }
    const w = box.current.offsetWidth, h = box.current.offsetHeight, m = mark.current, d = Math.min(h, m.offsetHeight + 16), y = pull.current?.y ?? 0, ease = 'cubic-bezier(.5,0,.75,.3)';
    words.current.animate([{ opacity: 1, filter: 'blur(0)' }, { opacity: 0, filter: 'blur(6px)' }], { ...keep, duration: 150 }); box.current.querySelector('.nt-shade').animate([{ opacity: 1 }, { opacity: 0 }], { ...keep, duration: 160 });
    glass.current.animate([{ clipPath: `inset(0px 0px round ${slim ? h / 2 : 28}px)` }, { clipPath: `inset(${(h - d) / 2}px ${(w - d) / 2}px round ${d / 2}px)` }], { ...keep, duration: 300, easing: 'cubic-bezier(.4,0,.2,1)' }); m.animate([{ transform: 'none' }, { transform: `translateX(${w / 2 - (m.offsetLeft + m.offsetWidth / 2)}px)` }], { ...keep, duration: 300, easing: 'cubic-bezier(.4,0,.2,1)' });
    inner.current.animate([{ transform: `translateY(${y}px)`, opacity: 1 }, { opacity: 1, offset: 0.7 }, { transform: `translateY(${y - 150}px) scale(.7)`, opacity: 0 }], { ...keep, duration: GONE - 20, easing: ease });
  }, [leaving]);
  const down = e => { if (e.button || e.target.closest('button')) return; pull.current = { at: e.clientY, y: 0, t: performance.now() }; box.current.setPointerCapture(e.pointerId); };
  const move = e => { const p = pull.current; if (!p || p.done) return; const d = e.clientY - p.at; p.y = d < 0 ? d : 14 * (1 - Math.exp(-d / 40)); if (Math.abs(d) > 4) p.moved = true; inner.current.style.transform = `translateY(${p.y}px)`; inner.current.style.transition = 'none'; };
  const up = e => { const p = pull.current; if (!p || p.done) return; if (e.type === 'pointerup' && !p.moved) { pull.current = null; return onTap(x); } if (p.y < -22 || p.y / Math.max(1, performance.now() - p.t) < -0.35) { p.done = true; return onDrop(x.id); } pull.current = null; inner.current.style.transition = `transform .5s ${FALLS}`; inner.current.style.transform = ''; };
  return <div ref={box} class={'toast ' + (slim ? 'nt-slim' : 'nt-full') + (x.kind ? ' nt-' + x.kind : '') + (front || spread ? '' : ' nt-behind') + (leaving ? ' nt-leaving' : '')} role="status" style={{ transform: `translate(-50%,${lie.y}px) scale(${lie.s})`, zIndex: 50 - lie.i, opacity: lie.o, transitionTimingFunction: OPENS }} onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={up}>
    <div class="nt-in" ref={inner}><div class="nt-shade" style={{ inset: `${lie.cy}px ${lie.cx}px 0` }} /><div class="nt-glass" ref={glass} style={{ clipPath: `inset(${lie.cy}px ${lie.cx}px 0px round ${slim ? 99 : 28}px)` }}><div class="nt-body"><div class="nt-mark" ref={mark}><Mark x={x} pic={pic} /></div>
      <div class="nt-words" ref={words}>{x.label && <div class="nt-label">{x.label}</div>}<div class="nt-title">{x.title}</div>{x.text && <div class="nt-text">{x.text}</div>}{x.more && <div class="nt-more">{x.more}</div>}{x.buttons?.length > 0 && <div class="nt-keys">{x.buttons.map((b, i) => <button type="button" key={i} class={i ? '' : 'first'} onClick={() => onButton?.(x, i)}>{b.text}</button>)}</div>}</div></div>{(x.kind === 'won' || x.ring?.full) && <i class="nt-gleam" />}</div></div></div>;
}

/** list: the oldest first. picture(x) gives the picture of one, or nothing. */
export function Notices({ list, picture, onDrop, onTap, onButton, onHold }) {
  const [gone, setGone] = useState([]), [sizes, setSizes] = useState({}), [spread, setSpread] = useState(false), was = useRef([]), rest = useRef(0);
  const left = was.current.filter(x => !list.some(y => y.id === x.id)); was.current = list;
  if (left.length) { const add = left.filter(x => !gone.some(g => g.id === x.id)); if (add.length) { gone.push(...add); setTimeout(() => setGone(l => l.filter(g => !add.some(a => a.id === g.id))), GONE); } }
  const size = (id, w, h) => setSizes(s => s[id]?.w === w && s[id]?.h === h ? s : { ...s, [id]: { w, h } }), hold = v => { clearTimeout(rest.current); if (v) { setSpread(true); onHold?.(true); } else rest.current = setTimeout(() => { setSpread(false); onHold?.(false); }, 260); };
  useEffect(() => { if (!list.length && spread) { setSpread(false); onHold?.(false); } }, [list.length]);
  const live = [...list].reverse().slice(0, 4), front = sizes[live[0]?.id] ?? { w: 0, h: 0 }; let y = 0;
  const lies = new Map(live.map((x, i) => { const z = sizes[x.id] ?? front; if (spread) { const l = { i, y, s: 1, cx: 0, cy: 0, o: i > 3 ? 0 : 1 }; y += z.h + GAP; return [x.id, l]; } const s = 1 - i * 0.055, cy = i ? Math.max(0, z.h - front.h / s) : 0, cx = i ? Math.max(0, (z.w - front.w) / 2) : 0; return [x.id, { i, s, cx, cy, y: i ? front.h + i * PEEK - z.h * s : 0, o: i > 2 ? 0 : 1 }]; }));
  const all = [...live.map(x => [x, false]), ...gone.filter(g => !list.some(x => x.id === g.id)).map(x => [x, true])].sort((a, b) => a[0].id - b[0].id);
  return <div class="toasts" onPointerEnter={() => hold(true)} onPointerLeave={() => hold(false)}>{all.map(([x, leaving]) => <One key={x.id} x={x} pic={picture?.(x)} leaving={leaving} front={live[0]?.id === x.id || leaving} spread={spread} lie={lies.get(x.id) ?? { i: -1, y: 0, s: 1, cx: 0, cy: 0, o: 1 }} size={size} onDrop={onDrop} onTap={onTap} onButton={onButton} />)}</div>;
}

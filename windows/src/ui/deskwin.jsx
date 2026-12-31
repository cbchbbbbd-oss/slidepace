// The cards on the desktop. One touch does what it says; held and pulled they go along; the other button has the rest.
import { render } from 'preact'; import { useEffect, useLayoutEffect, useRef, useState } from 'preact/hooks'; import { Icon } from './kit.jsx';
const pc = window.pc, box = document.getElementById('d'), two = n => String(n).padStart(2, '0');
const clockOf = s => { s = Math.max(0, Math.ceil(s)); return s >= 3600 ? `${Math.floor(s / 3600)}:${two(Math.floor(s / 60) % 60)}:${two(s % 60)}` : `${Math.floor(s / 60)}:${two(s % 60)}`; };
const act = w => () => pc.deskDo(w);

/** A touch that turns into a pull is no touch. */
function carry() {
  let from = null, going = false, due = 0; const step = () => { due = 0; if (going) pc.deskMove('go'); };
  box.addEventListener('pointerdown', e => { if (e.button === 0) { from = [e.screenX, e.screenY]; going = false; } });
  addEventListener('pointermove', e => { if (!from) return; if (!going) { if (Math.hypot(e.screenX - from[0], e.screenY - from[1]) < 6) return; going = true; box.setPointerCapture(e.pointerId); box.classList.add('carried'); pc.deskMove('take'); } if (!due) due = requestAnimationFrame(step); });
  const off = () => { if (!from) return; from = null; if (!going) return; cancelAnimationFrame(due); due = 0; pc.deskMove('put'); box.classList.remove('carried'); setTimeout(() => { going = false; }, 0); }; addEventListener('pointerup', off); addEventListener('pointercancel', off);
  addEventListener('click', e => { if (going) { e.stopPropagation(); e.preventDefault(); } }, true); addEventListener('contextmenu', e => { e.preventDefault(); pc.deskMenu(); });
}
function Pic({ n, s, pixel }) { const [other, set] = useState(false), q = pixel !== other; useEffect(() => set(false), [n, pixel]); return <img src={`art/${q ? 'pixel' : 'painted'}/${n}.${q ? 'png' : 'webp'}`} width={s} height={s} alt="" onError={() => !other && set(true)} style={{ objectFit: 'contain', flex: 'none', imageRendering: q ? 'pixelated' : 'auto' }} />; }
/** A clock that moves by itself, on the second. */
function Tick({ to, from, text }) { const [, go] = useState(0), left = () => to ? to - Date.now() / 1000 : Date.now() / 1000 - from; useEffect(() => { if (text) return; let id; const next = () => { const x = left(), part = to ? x - Math.floor(x) : Math.ceil(x) - x; id = setTimeout(() => { go(n => n + 1); next(); }, Math.max(40, part * 1000 + 12)); }; next(); return () => clearTimeout(id); }, [to, from, text]); return <span class="num" dir="ltr">{text ?? (to ? clockOf(left()) : clockOf(Math.floor(left())))}</span>; }
function Ring({ share, s, w, color = 'var(--heat)', children }) { const r = (s - w) / 2, c = 2 * Math.PI * r; return <div class="d-ring" style={{ width: s, height: s }}><svg width={s} height={s}><circle cx={s / 2} cy={s / 2} r={r} fill="none" stroke={color} stroke-opacity=".2" stroke-width={w} />{share > 0 && <circle cx={s / 2} cy={s / 2} r={r} fill="none" stroke={color} stroke-width={w} stroke-linecap="round" stroke-dasharray={`${c * Math.min(1, share)} ${c}`} transform={`rotate(-90 ${s / 2} ${s / 2})`} />}</svg><b class="num">{children}</b></div>; }
const Bar = ({ share, color = 'var(--accent)' }) => <i class="d-bar" style={{ '--c': color }}><i style={{ width: Math.min(100, share * 100) + '%' }} /></i>;

function Start({ s, W }) {
  const r = s.run, back = <img class="d-paint" src={`roads/${s.journey.picture}-small.webp`} alt="" />;
  if (r) return <div class="d-card d-wide paint" id="desk-start">{back}<button type="button" class="d-now" onClick={act('open')} id="desk-open"><span class="d-sub"><i class="d-dot" style={{ background: r.color }} />{r.title}</span><b class="d-clock"><Tick {...r} /></b><span class="d-sub">{r.paused ? W.paused : r.rest ? W.rest : r.place || W.pomodoro}</span></button><button type="button" class="d-round" onClick={act('toggle')} id="desk-toggle" aria-label={r.paused || r.rest ? W.resume : W.pause} title={r.paused || r.rest ? W.resume : W.pause}><Icon n={r.paused || r.rest ? 'play' : 'pause'} s={22} fill /></button></div>;
  const tile = (w, icon, title, large) => <button type="button" class="d-tile" onClick={act(w)} id={'desk-' + w.split(':')[0]}><Icon n={icon} s={15} w={2.2} /><span><small>{title}</small><b dir="auto">{large}</b></span></button>;
  return <div class="d-card d-wide paint" id="desk-start">{back}<button type="button" class="d-now" onClick={act('pomodoro:90')} id="desk-pomodoro"><span class="d-round play"><Icon n="play" s={18} fill /></span><span class="grow" /><span class="d-sub">{W.pomodoro}</span><b class="d-clock num" dir="ltr">1:30</b></button>
    <div class="d-tiles">{s.next ? tile('lecture', 'read', W.next, s.next) : tile('stopwatch', 'clock', W.watch, '0:00')}{s.call && tile('prayer', 'moon', W.until, <span class="num">{two(new Date(s.call.at).getHours())}:{two(new Date(s.call.at).getMinutes())}</span>)}{tile('journey', 'tent', s.journey.name, W.stage)}</div></div>;
}
const Today = ({ s, W }) => <button type="button" class="d-card" onClick={act('open')} id="desk-today"><div class="d-row"><Ring share={s.seconds / Math.max(1, s.goal)} s={66} w={8}>{Math.min(999, Math.floor(s.seconds / Math.max(1, s.goal) * 100))}<small>%</small></Ring><span class="grow" />{s.streak > 0 && <span class="d-flame"><Pic n="flame" s={22} pixel={s.look.pixel} /><b class="num">{s.streak}</b></span>}</div><span class="grow" /><small>{W.today}</small><b class="d-big num">{W.time}</b><small>{s.seconds >= s.goal ? W.reached : W.of}</small></button>;
function Coffee({ s, W }) {
  const top = Math.max(3, ...s.week); return <button type="button" class="d-card coffee" onClick={act('coffee')} id="desk-coffee" title={W.last}><div class="d-row"><Pic n="coffee" s={46} pixel={s.look.pixel} /><span class="grow" /><span class="d-plus"><Icon n="plus" s={17} w={2.8} /></span></div><span class="grow" /><div class="d-row base"><b class="d-huge num" key={s.cups}>{s.cups}</b><small>{W.cups}</small></div><div class="d-week" dir="ltr">{s.week.map((n, i) => <i key={i} class={n ? i === 6 ? 'now' : '' : 'none'} style={{ height: n ? Math.max(4, n / top * 18) : 4 }} />)}</div></button>;
}
function Quests({ s, W }) {
  const won = s.quests.filter(q => q.done).length, l = [...s.quests.filter(q => !q.done), ...s.quests.filter(q => q.done)].slice(0, 4);
  return <div class="d-card d-wide d-tall" id="desk-quests"><button type="button" class="d-head" onClick={act('open')}><b>{W.quests}</b><span class="grow" />{s.quests.length > 0 && <small class="num" dir={won === s.quests.length ? undefined : 'ltr'}>{won === s.quests.length ? W.won : `${won} / ${s.quests.length}`}</small>}</button>
    {l.length ? l.map(q => <div class={'d-quest ' + (q.done ? 'won' : '')} key={q.id}><Pic n={q.art} s={26} pixel={s.look.pixel} /><div class="grow"><div class="d-row"><span class="one grow" dir="auto">{q.title}</span>{q.done ? <Icon n="check" s={15} w={3} style={{ color: 'var(--ok)' }} /> : <small class="num">{q.of}</small>}</div><Bar share={q.share} color={q.done ? 'var(--ok)' : undefined} /></div></div>) : <small>{W.free}</small>}
    {s.lessons.length > 0 && <div class="d-lessons">{s.lessons.map(p => <button type="button" key={p.id} class={p.done ? 'over' : ''} role="checkbox" aria-checked={p.done} onClick={act('lesson:' + p.id)} style={{ '--hue': p.color }}><i class={'d-tick ' + (p.done ? 'on' : '')}>{p.done && <Icon n="check" s={11} w={3.4} />}</i><span class="one" dir="auto">{p.name}</span></button>)}</div>}</div>;
}
const Exam = ({ s, W }) => { const e = s.exam; return <button type="button" class="d-card" onClick={act('open')} id="desk-exam"><div class="d-row"><Pic n="exam" s={32} pixel={s.look.pixel} /><b class="two" dir="auto">{e?.name ?? W.exam}</b></div><span class="grow" />{e && e.days > 0 ? <div class="d-row base"><b class="d-huge num">{e.days}</b><small>{W.day}</small></div> : <b>{e?.days === 0 ? W.examToday : W.noExam}</b>}{e?.all > 0 && <><small class="num">{W.lectures}</small><Bar share={e.done / e.all} /></>}</button>; };
const Prayer = ({ s, W }) => <button type="button" class="d-card dusk" onClick={act(s.run ? 'open' : 'prayer')} id="desk-prayer"><div class="d-row"><Icon n="moon" s={19} w={2.2} /><span class="grow" />{s.call && <b class="num" dir="ltr">{two(new Date(s.call.at).getHours())}:{two(new Date(s.call.at).getMinutes())}</b>}</div><span class="grow" /><b class="d-name">{s.call?.name ?? W.prayer}</b>{s.call && <b class="d-left"><Tick to={s.call.at / 1000} /></b>}<small>{W.study}</small></button>;
const FACES = { start: Start, today: Today, coffee: Coffee, quests: Quests, exam: Exam, prayer: Prayer };

/** Drawn in the settings as well, so that he sees what he chooses. */
/** One beside the other when they would be higher than the screen. */
const broad = s => { const small = s.cards.filter(k => !['start', 'quests'].includes(k)).length, high = (s.cards.includes('start') ? 180 : 0) + Math.ceil(small / 2) * 180 + (s.cards.includes('quests') ? 200 + Math.min(4, s.quests.length) * 14 + s.lessons.length * 30 : 0) + 40; return s.cards.length > 2 && high * s.size > screen.availHeight; };
export const Board = ({ s, flat }) => <div class={'d-board ' + (flat ? 'd-broad' : '')} style={{ zoom: s.size }}>{s.cards.map(k => { const F = FACES[k]; return <F key={k} s={s} W={s.words} />; })}</div>;
function Desk() {
  const [s, set] = useState(null), at = useRef(null); useEffect(() => { carry(); pc.onDesk(set); pc.deskReady(); }, []);
  useLayoutEffect(() => { if (!s) return; const r = document.documentElement, L = s.look; r.lang = L.lang; r.dir = L.dir; r.classList.toggle('light', L.light); for (const k of ['card', 'accent', 'on', 'heat']) if (L[k]) r.style.setProperty('--' + k, L[k]); }, [s]);
  useEffect(() => { if (!at.current) return; const o = new ResizeObserver(() => { const b = at.current?.getBoundingClientRect(); if (b?.width) pc.deskSize(b.width, b.height); }); o.observe(at.current); return () => o.disconnect(); }, [!!s]); return s && <div class="d-room" ref={at}><Board s={s} flat={broad(s)} /></div>;
}
if (box) render(<Desk />, box);

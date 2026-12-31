// The small window that stays above everything else. A click opens the program, and it is gone; held and pulled it goes along; its corners make it bigger; the other button has all the rest.
import { render } from 'preact'; import { useEffect, useRef, useState } from 'preact/hooks'; import { Icon } from './kit.jsx'; import { Face, Plate, FACES, faceOf, sizeOf, moment, LOOK, PLATE } from './minifaces.jsx';
const pc = window.pc, box = document.getElementById('m');
const leave = (then, how = 'gone') => { if (box.classList.contains(how)) return; box.classList.add(how); setTimeout(then, 110); };
const open = () => leave(() => pc.miniDo('show'), 'opening'), away = () => leave(() => pc.mini(false));
/** A window that the system drags hears nothing of the mouse, so it is moved here. At most once a picture. */
function carry(menu) {
  let from = null, going = false, corner = null, due = 0; const step = () => { due = 0; if (from) pc.miniMove('go'); };
  box.addEventListener('pointerdown', e => { if (e.button !== 0 || e.target.closest('button')) return; corner = e.target.closest('[data-pull]')?.dataset.pull ?? null; from = [e.screenX, e.screenY]; going = false; box.setPointerCapture(e.pointerId); box.classList.add('hold'); pc.miniMove('take', corner); });
  box.addEventListener('pointermove', e => { if (!from) return; if (!going && Math.hypot(e.screenX - from[0], e.screenY - from[1]) < 4) return; if (!going) { going = true; box.classList.add('carried'); } if (!due) due = requestAnimationFrame(step); });
  const off = e => { if (!from) return; const clicked = !going && !corner && e.type === 'pointerup'; cancelAnimationFrame(due); due = 0; pc.miniMove(going ? 'put' : 'let'); from = null; going = false; box.classList.remove('hold', 'carried'); if (clicked) open(); }; box.addEventListener('pointerup', off); box.addEventListener('pointercancel', off);
  box.addEventListener('pointerenter', () => box.classList.add('near')); box.addEventListener('pointerleave', () => box.classList.remove('near')); pc.onMiniNear(v => box.classList.toggle('near', v));
  let turned = 0; box.addEventListener('wheel', e => { e.preventDefault(); turned += e.deltaY; if (Math.abs(turned) < 40) return; pc.miniMove(turned < 0 ? 'bigger' : 'smaller'); turned = 0; }, { passive: false }); addEventListener('contextmenu', e => { e.preventDefault(); menu(); });
}
/** The menu of the other button. */
async function menu(s) {
  const W = s.words, L = s.live, look = { ...LOOK, ...s.look }, F = faceOf(look.face), more = L.banked || L.more, got = await pc.miniMenu([
    { id: 'show', label: W.open }, '-', ...(L.banked ? [{ id: 'done', label: W.done }] : [{ id: 'toggle', label: L.paused || L.rest ? W.resume : W.pause }]), ...(L.slides || L.count ? [{ id: 'next', label: W.next }] : []), ...(more && !L.rest ? [{ label: W.add, sub: [5, 10, 15, 30, 60].map(n => ({ id: 'add:' + n, label: W.minutes[n] })) }] : []), '-',
    { label: W.look, sub: [...(s.way?.world ? [{ id: 'look:journey', label: W.journey, one: true, on: !!F.world }, '-'] : []), ...FACES.map(x => ({ id: 'look:' + x.id, label: W.faces[x.id], one: true, on: x.id === F.id }))] }, ...(F.free ? [] : [{ label: W.size, sub: W.sizes.map(([k, label]) => ({ id: 'size:' + k, label, one: true, on: Math.abs(+k - (s.scale || 1)) < 0.06 })) }]), { label: W.info, sub: [...W.infos.map(([k, label]) => ({ id: 'info:' + k, label, one: true, on: k === look.info })), ...(F.inside ? [] : ['-', ...W.sides.map(([k, label]) => ({ id: 'side:' + k, label, one: true, on: k === look.side }))])] }, { id: 'eye', label: W.hide, on: !look.time }, { id: 'faint', label: W.faint, on: !!look.faint }, { id: 'look', label: W.set }, '-', { id: 'away', label: W.away }, ...(L.banked ? [] : [{ id: 'end', label: W.end }]),
  ]);
  if (got === 'away') away(); else if (got === 'show') open(); else if (got) pc.miniDo(got);
}
function Mini() {
  const [s, set] = useState(null), [side, setSide] = useState('right'), [, go] = useState(0), live = useRef(null); live.current = s;
  useEffect(() => { carry(() => live.current && menu(live.current)); const off = pc.onState(set), bye = pc.onMiniLeave(() => box.classList.add('gone')), hand = pc.onMiniSide(setSide); pc.miniReady(); return () => { off(); bye(); hand?.(); }; }, []);
  // it is drawn once a second, on the second; and only now and then while nothing in it moves
  useEffect(() => { if (!s) return; let id; const next = () => { const m = moment(s); id = setTimeout(() => { go(n => n + 1); next(); }, m.next === null ? 2000 : Math.max(30, m.next * 1000 + 12)); }; next(); return () => clearTimeout(id); }, [s]);
  const loud = !!s && moment(s).up; useEffect(() => { pc.miniSaid(loud); }, [loud]);
  useEffect(() => { if (s) document.documentElement.dir = s.dir; }, [s?.dir]); useEffect(() => { if (s) requestAnimationFrame(() => box.classList.add('here')); }, [!!s]); if (!s) return null;
  const look = { ...LOOK, ...s.look }, m = moment(s), W = s.words, L = s.live, F = faceOf(look.face); box.classList.toggle('faint', !!look.faint && !m.up); box.classList.toggle('bell', m.up); box.dataset.face = F.id;
  const press = (w, id, icon, label, cls = '') => <button type="button" id={id} class={cls} title={label} aria-label={label} onClick={() => pc.miniDo(w)}>{icon}</button>;
  const keys = m.up ? <>{press('done', 'miniSave', <Icon n="check" s={16} w={2.6} />, W.done)}{L.banked && <>{press('add:5', 'miniMore5', <b>+5</b>, W.minutes[5])}{press('add:30', 'miniLonger', <b>+30</b>, W.minutes[30], 'opt')}</>}</> : <>{press('toggle', 'miniToggle', <Icon n={L.paused || m.rest ? 'play' : 'pause'} s={15} fill />, L.paused || m.rest ? W.resume : W.pause)}{(L.slides || L.count) && !m.rest && press('next', 'miniNext', <Icon n="next" s={15} fill />, W.next)}</>;
  const shut = <button type="button" class="shut" id="miniAway" title={W.away} aria-label={W.away} onClick={away}><Icon n="x" s={12} w={2.6} /></button>, Z = sizeOf(look), all = Z.w + 2 * Z.wing, high = Math.max(Z.h, Z.tall), rise = (high - Z.h) / 2 / high * 100 + '%', pin = look.info !== 'hover', part = x => x / all * 100 + '%'; box.dataset.info = look.info;
  return <><div class="obj" style={{ insetInline: part(Z.wing), insetBlock: rise }}><div class="thing"><Face s={s} look={look} act={F.inside && { press: pc.miniDo, away, menu: () => menu(s) }} /></div>{['nw', 'ne', 'sw', 'se'].map(k => <i class={'pull ' + k} data-pull={k} />)}</div>
    {!F.inside && <div class={'aside ' + side} key={side} style={{ width: part(PLATE) }}><Plate s={s} look={look}>{shut}<div class="row" dir="ltr">{keys}<i />{press('side:' + (side === 'left' ? 'right' : 'left'), 'miniSwap', <Swap />, W.swap, 'q')}{press(pin ? 'info:hover' : 'info:always', 'miniPin', <Pin on={pin} />, pin ? W.infos[1][1] : W.infos[0][1], 'q')}</div></Plate></div>}</>;
}
const Swap = () => <svg viewBox="0 0 20 20" width="1.7em" height="1.7em" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 7h12.5M13 4l3 3-3 3M16.5 13.5H4M7 10.5l-3 3 3 3" /></svg>;
const Pin = ({ on }) => <svg viewBox="0 0 20 20" width="1.7em" height="1.7em" fill={on ? 'currentColor' : 'none'} stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M7 3h6l-.7 5.2 2.7 2.6v1.2H5v-1.2l2.7-2.6Z" /><path d="M10 12v5.5" /></svg>;
render(<Mini />, box);

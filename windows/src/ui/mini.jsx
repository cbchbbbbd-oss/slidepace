// The small window that stays above everything else. A click opens the program, and it is gone; held and pulled it goes along; its corners make it bigger; the other button has all the rest.
import { render } from 'preact'; import { useEffect, useRef, useState } from 'preact/hooks'; import { Icon } from './kit.jsx'; import { Face, FACES, faceOf, moment, LOOK } from './minifaces.jsx';
const pc = window.pc, box = document.getElementById('m');
const leave = (then, how = 'gone') => { if (box.classList.contains(how)) return; box.classList.add(how); setTimeout(then, 110); };
const open = () => leave(() => pc.miniDo('show'), 'opening'), away = () => leave(() => pc.mini(false));
/** A window that the system drags hears nothing of the mouse, so it is moved here. At most once a picture. */
function carry(menu) {
  let from = null, going = false, corner = null, due = 0; const step = () => { due = 0; if (from) pc.miniMove('go'); };
  box.addEventListener('pointerdown', e => { if (e.button !== 0 || e.target.closest('button')) return; corner = e.target.closest('[data-pull]')?.dataset.pull ?? null; from = [e.screenX, e.screenY]; going = false; box.setPointerCapture(e.pointerId); box.classList.add('hold'); pc.miniMove('take', corner); });
  box.addEventListener('pointermove', e => { if (!from) return; if (!going && Math.hypot(e.screenX - from[0], e.screenY - from[1]) < 4) return; if (!going) { going = true; box.classList.add('carried'); } if (!due) due = requestAnimationFrame(step); });
  const off = e => { if (!from) return; const clicked = !going && !corner && e.type === 'pointerup'; cancelAnimationFrame(due); due = 0; if (going) pc.miniMove('put'); from = null; going = false; box.classList.remove('hold', 'carried'); if (clicked) open(); }; box.addEventListener('pointerup', off); box.addEventListener('pointercancel', off);
  let turned = 0; box.addEventListener('wheel', e => { e.preventDefault(); turned += e.deltaY; if (Math.abs(turned) < 40) return; pc.miniMove(turned < 0 ? 'bigger' : 'smaller'); turned = 0; }, { passive: false }); addEventListener('contextmenu', e => { e.preventDefault(); menu(); });
}
/** The menu of the other button. */
async function menu(s) {
  const W = s.words, L = s.live, look = { ...LOOK, ...s.look }, F = faceOf(look.face), more = L.banked || L.more, got = await pc.miniMenu([
    { id: 'show', label: W.open }, '-', ...(L.banked ? [{ id: 'done', label: W.done }] : [{ id: 'toggle', label: L.paused || L.rest ? W.resume : W.pause }]), ...(L.slides || L.count ? [{ id: 'next', label: W.next }] : []), ...(more && !L.rest ? [{ label: W.add, sub: [5, 10, 15, 30, 60].map(n => ({ id: 'add:' + n, label: W.minutes[n] })) }] : []), '-',
    { label: W.look, sub: FACES.map(x => ({ id: 'look:' + x.id, label: W.faces[x.id], one: true, on: x.id === F.id })) }, ...(F.free ? [] : [{ label: W.size, sub: W.sizes.map(([k, label]) => ({ id: 'size:' + k, label, one: true, on: Math.abs(+k - (s.scale || 1)) < 0.06 })) }]), { id: 'eye', label: W.hide, on: !look.time }, { id: 'faint', label: W.faint, on: !!look.faint }, { id: 'look', label: W.set }, '-', { id: 'away', label: W.away }, ...(L.banked ? [] : [{ id: 'end', label: W.end }]),
  ]);
  if (got === 'away') away(); else if (got === 'show') open(); else if (got) pc.miniDo(got);
}
function Mini() {
  const [s, set] = useState(null), [, go] = useState(0), live = useRef(null); live.current = s;
  useEffect(() => { carry(() => live.current && menu(live.current)); const off = pc.onState(set), bye = pc.onMiniLeave(() => box.classList.add('gone')); pc.miniReady(); return () => { off(); bye(); }; }, []);
  // it is drawn once a second, on the second; and only now and then while nothing in it moves
  useEffect(() => { if (!s) return; let id; const next = () => { const m = moment(s); id = setTimeout(() => { go(n => n + 1); next(); }, m.next === null ? 2000 : Math.max(30, m.next * 1000 + 12)); }; next(); return () => clearTimeout(id); }, [s]);
  useEffect(() => { if (s) document.documentElement.dir = s.dir; }, [s?.dir]); useEffect(() => { if (s) requestAnimationFrame(() => box.classList.add('here')); }, [!!s]); if (!s) return null;
  const look = { ...LOOK, ...s.look }, m = moment(s), W = s.words, L = s.live, F = faceOf(look.face); box.classList.toggle('faint', !!look.faint && !m.up); box.classList.toggle('bell', m.up); box.dataset.face = F.id;
  const press = (w, id, icon, label, cls = '') => <button type="button" id={id} class={cls} title={label} aria-label={label} onClick={() => pc.miniDo(w)}>{icon}</button>;
  return <><div class="thing"><Face s={s} look={look} /></div>{['nw', 'ne', 'sw', 'se'].map(k => <i class={'pull ' + k} data-pull={k} />)}
    <button type="button" class="shut" id="miniAway" title={W.away} aria-label={W.away} onClick={away}><Icon n="x" s={12} w={2.6} /></button>
    <div class="keys" dir="ltr">{m.up ? <>{press('done', 'miniSave', <Icon n="check" s={16} w={2.6} />, W.done)}{L.banked && <>{press('add:5', 'miniMore5', <b>+5</b>, W.minutes[5])}{press('add:30', 'miniLonger', <b>+30</b>, W.minutes[30], 'opt')}</>}</> : <>{press('toggle', 'miniToggle', <Icon n={L.paused || m.rest ? 'play' : 'pause'} s={15} fill />, L.paused || m.rest ? W.resume : W.pause)}{(L.slides || L.count) && !m.rest && press('next', 'miniNext', <Icon n="next" s={15} fill />, W.next)}</>}</div></>;
}
render(<Mini />, box);

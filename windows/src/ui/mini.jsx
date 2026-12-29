// The small window that stays above everything else. Its face is one of many (minifaces.jsx); it is carried with the mouse, and the wheel makes it bigger or smaller.
import { render } from 'preact'; import { useEffect, useState } from 'preact/hooks'; import { Face, moment, LOOK } from './minifaces.jsx';
const pc = window.pc, box = document.getElementById('m');
/** A window whose whole ground can be dragged by the system hears nothing of the mouse, so it is moved here: held and pulled it goes along, a plain click stays a click. */
function carry() {
  let from = null, going = false;
  box.addEventListener('pointerdown', e => { if (e.button !== 0 || e.target.closest('button')) return; from = [e.screenX, e.screenY]; going = false; box.setPointerCapture(e.pointerId); pc.miniMove('take'); });
  box.addEventListener('pointermove', e => { if (!from) return; if (!going && Math.hypot(e.screenX - from[0], e.screenY - from[1]) < 3) return; going = true; pc.miniMove('go'); });
  const off = () => { if (from && going) pc.miniMove('put'); from = null; going = false; }; box.addEventListener('pointerup', off); box.addEventListener('pointercancel', off); box.addEventListener('dblclick', e => { if (!e.target.closest('button')) pc.miniDo('show'); });
  let turned = 0; box.addEventListener('wheel', e => { e.preventDefault(); turned += e.deltaY; if (Math.abs(turned) < 40) return; pc.miniMove(turned < 0 ? 'bigger' : 'smaller'); turned = 0; }, { passive: false });
}
function Mini() {
  const [s, set] = useState(null), [, go] = useState(0); useEffect(() => { carry(); const off = pc.onState(set); pc.miniReady(); return off; }, []);
  // it is drawn once a second, on the second; and only now and then while nothing in it moves
  useEffect(() => { if (!s) return; let id; const next = () => { const m = moment(s), quiet = s.look && !s.look.time; id = setTimeout(() => { go(n => n + 1); next(); }, m.next === null ? 2000 : quiet ? 4000 : Math.max(30, m.next * 1000 + 12)); }; next(); return () => clearTimeout(id); }, [s]);
  useEffect(() => { if (!s) return; document.documentElement.style.setProperty('--face', s.face); document.documentElement.dir = s.dir; }, [s?.face, s?.dir]); if (!s) return null; const look = { ...LOOK, ...s.look }, m = moment(s); box.classList.toggle('up', m.up); box.classList.toggle('round', ['ring', 'disc', 'water'].includes(look.face));
  return <Face s={s} look={look} act={w => pc.miniDo(w)} />;
}
render(<Mini />, box);

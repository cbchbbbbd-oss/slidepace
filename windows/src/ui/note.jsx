// The same panes of glass on the desktop, while he works in another program. This window lies above everything, lets the mouse through where nothing stands, and is gone with the last of them.
import { render } from 'preact'; import { useEffect, useRef, useState } from 'preact/hooks'; import { Notices } from './toast.jsx';
const pc = window.pc;
function Notes() {
  const [list, set] = useState([]), [held, hold] = useState(false), front = list.at(-1), drop = id => set(l => l.filter(x => x.id !== id));
  useEffect(() => { pc.onNote(x => {
    const r = document.documentElement, L = x.look ?? {}; r.lang = L.lang ?? 'en'; r.dir = L.dir ?? 'ltr'; r.classList.toggle('light', !!L.light); for (const k of ['card', 'accent', 'on']) if (L[k]) r.style.setProperty('--' + k, L[k]);
    set(l => [...l.filter(y => !(x.bell && y.bell)), x].slice(-5));
  }); pc.onNoteHush(() => set(l => l.filter(x => !x.bell))); pc.noteReady(); }, []);
  useEffect(() => { if (!front || front.stays || held) return; const k = setTimeout(() => drop(front.id), 7000); return () => clearTimeout(k); }, [front?.id, held]);
  const had = useRef(false); useEffect(() => { if (list.length) { had.current = true; return; } if (!had.current) return; const k = setTimeout(() => pc.noteOver(), 520); return () => clearTimeout(k); }, [list.length]);
  const tap = (x, i) => { drop(x.id); pc.noteTap(x.id, i ?? null); };
  return <Notices list={list} picture={x => <img src={x.picture ?? 'icon.png'} alt="" />} onDrop={drop} onTap={x => tap(x)} onButton={tap} onHold={v => { hold(v); pc.noteHeld(v); }} />;
}
render(<Notes />, document.getElementById('n'));

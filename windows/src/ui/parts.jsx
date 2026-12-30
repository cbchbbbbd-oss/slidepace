// Small parts of our own, for every page and for everything that opens: an amount that is typed, a time that is typed, a panel that grows out of what was pressed, a link among words.
import { Icon, useState, useEffect, useLayoutEffect, useRef } from './kit.jsx'; import { t } from './core.js'; import { isArabic } from '../model/lang.js';

const plain = s => String(s).replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/٫/g, '.').replace(/[٬,\s]/g, '').toLowerCase();
/** What somebody types for a number: "2.5", "٢٫٥". */
export const numberOf = s => { const x = plain(s); return /^\d*\.?\d+$|^\d+\.$/.test(x) ? parseFloat(x) : null; };
/** What somebody types for a time, in minutes: "1:30", "1.5" and "2" are hours, "45" can only be minutes, "1h 20m" says it itself. */
export function minutesOf(s) {
  const x = plain(s); let m = /^(\d{1,2}):([0-5]?\d)?$/.exec(x); if (m) return +m[1] * 60 + +(m[2] ?? 0); m = /^(?:(\d+(?:\.\d+)?)(?:h|س)[^\d]*)?(?:(\d+)(?:m|د)[^\d]*)?$/.exec(x); if (x && m && (m[1] || m[2])) return Math.round((+m[1] || 0) * 60 + (+m[2] || 0));
  const n = numberOf(x); return n === null ? null : n > 16 ? Math.round(n) : Math.round(n * 60);
}
export const timeText = m => `${Math.floor(Math.round(m) / 60)}:${String(Math.round(m) % 60).padStart(2, '0')}`;

/** An amount in one frame: less, the number itself, more. It is typed or stepped, and what stands there counts at once. */
export function Amount({ value, onChange, step = 1, min = 0, max = 9999, show = String, read = numberOf, w = 52, label, id, none = '', auto }) {
  const [text, set] = useState(null), at = useRef(null), put = n => onChange(Math.round(Math.min(max, Math.max(min, n)) * 100) / 100), by = k => { set(null); put(value === null ? k > 0 ? Math.max(min, step) : min : k > 0 ? Math.floor(value / step + 1e-6) * step + step : Math.ceil(value / step - 1e-6) * step - step); }; useEffect(() => { if (auto) at.current?.select(); }, []);
  return <span class="p-amount" dir="ltr"><button type="button" tabindex="-1" aria-label={t('Less')} disabled={value === null || value <= min} onClick={() => by(-1)}><Icon n="minus" s={13} /></button><input ref={at} id={id} aria-label={label} inputmode="decimal" autocomplete="off" style={{ width: w }} placeholder={none} value={text ?? (value === null || value === undefined ? '' : show(value))}
    onFocus={e => e.target.select()} onInput={e => { set(e.target.value); const n = read(e.target.value); if (n !== null) put(n); else if (!e.target.value.trim() && none) onChange(null); }} onBlur={() => set(null)} onKeyDown={e => { if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); by(e.key === 'ArrowUp' ? 1 : -1); } }} /><button type="button" tabindex="-1" aria-label={t('More')} disabled={value !== null && value >= max} onClick={() => by(1)}><Icon n="plus" s={13} /></button></span>;
}
/** The same for a time of day or of work: it reads "1:30". */
export const Time = o => <Amount step={15} max={16 * 60} show={timeText} read={minutesOf} w={48} {...o} />;

/** Something to press among words. */
export const Link = ({ children, ...o }) => <button type="button" class="p-link" {...o}>{children}</button>;
/** A quiet button: a word, and a mark before it if it helps. */
export const Quiet = ({ icon, children, on, cls = '', ...o }) => <button type="button" class={`p-quiet ${on ? 'on' : ''} ${cls}`} {...o}>{icon && <Icon n={icon} s={15} />}{children}</button>;

/** A small panel that comes out of what was pressed, and goes back into it. */
export function Pop({ face, children, cls = '', label, id, w = 252, ...o }) {
  const [box, set] = useState(null), [going, go] = useState(false), at = useRef(null), panel = useRef(null), shut = () => { if (panel.current && !going) { go(true); setTimeout(() => { set(null); go(false); at.current?.focus({ preventScroll: true }); }, matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 110); } };
  useLayoutEffect(() => { if (!box || !panel.current) return; const p = panel.current, r = at.current.getBoundingClientRect(), W = p.offsetWidth, H = p.offsetHeight, up = innerHeight - r.bottom < H + 16 && r.top > H + 16, mid = r.left + r.width / 2, x = Math.max(10, Math.min(innerWidth - W - 10, mid - W / 2)), y = up ? r.top - H - 8 : Math.min(r.bottom + 8, innerHeight - H - 10); Object.assign(p.style, { left: x + 'px', top: Math.max(8, y) + 'px', transformOrigin: `${mid - x}px ${up ? '100%' : '0'}`, visibility: 'visible' }); (p.querySelector('input') ?? p.querySelector('button'))?.focus({ preventScroll: true }); }, [box]);
  useEffect(() => { if (!box) return; const off = e => { if (!panel.current?.contains(e.target) && !at.current?.contains(e.target) && !e.target.closest?.('.menu')) shut(); }, key = e => { if (e.key === 'Escape') { e.stopPropagation(); e.preventDefault(); shut(); } }; addEventListener('pointerdown', off, true); addEventListener('keydown', key, true); addEventListener('resize', off); return () => { removeEventListener('pointerdown', off, true); removeEventListener('keydown', key, true); removeEventListener('resize', off); }; }, [box, going]);
  return <><button type="button" ref={at} class={cls} id={id} aria-label={label} aria-haspopup="dialog" aria-expanded={!!box} onClick={() => box ? shut() : set({})} {...o}>{face}</button>{box && <div class={'p-pop ' + (going ? 'going' : '')} role="dialog" aria-label={label} ref={panel} dir={isArabic() ? 'rtl' : 'ltr'} style={{ width: w, visibility: 'hidden' }}>{children(shut)}</div>}</>;
}

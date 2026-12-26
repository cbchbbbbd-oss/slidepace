// Days, weeks and clocks, in the time zone of this computer. Everything here works in milliseconds.
export const MIN = 60e3, HOUR = 3600e3, DAY = 86400e3;
/** What the time is. Tests turn this clock themselves. */
export const clock = { now: () => Date.now() };
/** 2: the week begins on Monday, 1 Sunday, 7 Saturday (as in the iPad app). */
export const calendar = { weekStart: 2 };

export const ms = s => typeof s === 'number' ? s : s ? Date.parse(s) : NaN;
/** As the iPad writes and reads dates: whole seconds, in UTC. */
export const iso = t => new Date(t).toISOString().replace(/\.\d{3}Z$/, 'Z');
export const dayOf = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return +d; };
export const hourOf = t => { const d = new Date(t); d.setMinutes(0, 0, 0); return +d; };
export const addDays = (t, n) => { const d = new Date(t); d.setDate(d.getDate() + n); return +d; };
export const nextHour = t => { const h = hourOf(t); let n = h + HOUR; if (hourOf(n) === h) n += HOUR; return hourOf(n); };
export const hour = t => new Date(t).getHours();
/** Whole days from the day of `a` to the day of `b`, whatever the clocks did in between. */
export const daysBetween = (a, b) => Math.round((dayOf(b) - dayOf(a)) / DAY);
export const sameDay = (a, b) => dayOf(a) === dayOf(b);
const two = n => String(n).padStart(2, '0');
/** "2026-12-25" */
export const stamp = t => { const d = new Date(t); return `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}`; };
export const fromStamp = s => { const p = String(s || '').split('-').map(Number); return p.length === 3 && p.every(Number.isFinite) ? +new Date(p[0], p[1] - 1, p[2]) : null; };
export const day = t => ({ start: dayOf(t), end: addDays(dayOf(t), 1) });
export const week = t => { const d = dayOf(t), w = new Date(d).getDay() + 1, s = addDays(d, -((w - calendar.weekStart + 7) % 7)); return { start: s, end: addDays(s, 7) }; };
export const month = t => { const d = new Date(t); return { start: +new Date(d.getFullYear(), d.getMonth(), 1), end: +new Date(d.getFullYear(), d.getMonth() + 1, 1) }; };
export const year = t => { const y = new Date(t).getFullYear(); return { start: +new Date(y, 0, 1), end: +new Date(y + 1, 0, 1) }; };
export const inside = (r, t) => t >= r.start && t < r.end;
export const hhmm = t => { const d = new Date(t); return `${two(d.getHours())}:${two(d.getMinutes())}`; };
/** Days since the year 1, as the iPad counts them: the same day has the same line and the same challenges on both. */
export const dayNumber = t => { const d = new Date(t); return Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / DAY) + 719163; };
export const minutesOf = s => { const p = String(s).split(':').map(Number); return (p[0] || 0) * 60 + (p[1] || 0); };
export const uuid = () => crypto.randomUUID().toUpperCase();

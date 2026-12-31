// The study log as a table, column for column as on the iPad, and the day as blocks for a calendar.
import { Store } from './store.js'; import { slides, isDone } from './records.js'; import { stamp, ms, iso } from './time.js'; import { t, line } from './lang.js';
const COLUMNS = ['id', 'kind', 'source', 'date', 'start', 'end', 'minutes', 'active_seconds', 'subject', 'lesson', 'mode', 'pages_planned', 'pages_done', 'slides', 'target_seconds', 'avg_seconds_per_slide', 'laps', 'withered', 'forest_id', 'note', 'ref_id', 'subject_id', 'committee', 'committee_id', 'method', 'files', 'expected_seconds', 'pauses', 'sitting'];
const quote = x => { const s = String(x ?? ''); return /[",\n\r]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s; }, json = v => v === null || v === undefined ? '' : JSON.stringify(v);
const more = {
  csv() {
    const rows = [COLUMNS]; for (const s of [...this.sessions].sort((a, b) => a._s - b._s)) { const l = s.laps ?? []; rows.push([s.id, 'session', s.source ?? 'app', stamp(s._s), s.startedAt, s.endedAt, (s.activeSeconds / 60).toFixed(1), s.activeSeconds.toFixed(1), s.subjectName, s.fileName, s.mode, s.pagesPlanned, s.pagesDone, slides(s), s.targetSeconds, l.length ? Math.round(l.reduce((a, b) => a + b, 0) / l.length) : '', l.map(x => x.toFixed(1)).join('|'), s.withered ? 1 : 0, s.forestPlantID, s.note, s.about ?? '', s.subjectID, this.committee(s.committeeID)?.name, s.committeeID, s.method, json(s.parts), s.expectedSeconds, json(s.pauses), json(s.sitting)]); }
    for (const n of [...this.notes].sort((a, b) => ms(a.createdAt) - ms(b.createdAt))) { const r = Array(COLUMNS.length).fill(''); Object.assign(r, { 0: n.id, 1: 'note', 2: 'app', 3: stamp(ms(n.createdAt)), 4: n.createdAt, 19: n.text, 20: n.sessionID }); rows.push(r); } return rows.map(r => r.map(quote).join(',')).join('\n') + '\n';
  },
  /** Back to back from the next quarter of an hour, with ten minutes between the lectures. */
  dayBlocks(now) {
    const c = this.challenge(now), out = [], q = 9e5; let at = Math.ceil(Math.floor(now / 6e4) * 6e4 / q) * q; const l = (c?.lessonIDs ?? []).map(i => this.lesson(i)).filter(p => p && !isDone(p) && !p.cancelled && !p.dropped);
    if (!l.length) return [{ title: line(['SlidePace', t('Study')]), start: at, end: at + Math.max(0.5, c?.hours ?? 2) * 36e5 }]; for (const p of l) { const end = at + Math.max(15, Math.ceil(this.estimate(p).remaining / 900) * 15) * 6e4; out.push({ title: line([this.subject(p.subjectID)?.name, p.name].filter(Boolean)), start: at, end }); at = end + 6e5; } return out;
  },
};
const utc = x => iso(x).replace(/[-:]|\.\d+/g, ''), clean = s => String(s).replace(/\\/g, '\\\\').replace(/([,;])/g, '\\$1').replace(/\n/g, '\\n');
/** Lines of a calendar file are at most 75 bytes long. */
const fold = s => { const b = new TextEncoder().encode(s); if (b.length < 75) return s; let out = '', n = 0; for (const c of s) { const w = new TextEncoder().encode(c).length; if (n + w > 73) { out += '\r\n '; n = 1; } out += c; n += w; } return out; };
/** One file for Outlook, the calendar of Windows, or any other. */
export const icsOf = (l, notes, now) => ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//SlidePace//EN', ...l.flatMap(b => ['BEGIN:VEVENT', `UID:${b.start}-${b.end}@slidepace`, `DTSTAMP:${utc(now)}`, `DTSTART:${utc(b.start)}`, `DTEND:${utc(b.end)}`, `SUMMARY:${clean(b.title)}`, `DESCRIPTION:${clean(notes)}`, 'END:VEVENT']), 'END:VCALENDAR'].map(fold).join('\r\n') + '\r\n';
/** The way into Google Calendar: the whole block, filled in, only to be saved. */
export const googleLink = (title, start, end, notes) => `https://calendar.google.com/calendar/render?${new URLSearchParams({ action: 'TEMPLATE', text: title, dates: `${utc(start)}/${utc(end)}`, details: notes })}`;
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

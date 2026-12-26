// Turns tables, text or JSON into a timetable that can be looked over before it goes into the plan. (The iPad's: SlidePace/Schedule/ScheduleReader.swift)
// A timetable: { name, detail, examDay, examStart, lectures: [{ day, start, end, subject, title, lecturer, online, cancelled, pages, hours, include }], notes: [{ key, args }] }
import { rx, fold, dates, weekday, times, plus, weekdayOf, resolve, schoolYearIn, minutes, clockOf, plain, subjectOfLine, guess, trim, linesOf } from './words.js'; import { cell, columns, docx, xlsx, csv } from './tables.js'; import { schedulePrompt } from '../../shared.js';

export { schedulePrompt }; export class NothingFound extends Error {}
const SKIP = rx('^(independent |self |free )?(study|studying)( hours?| time)?$|^free( hours?| time)?$|^midday.*$|^lunch.*$|^break$|^ogle.*$|^serbest.*$|^bos$|^no (class|classes|lecture|lectures)$|^x+$|^self learning$|^independent learning$|^استراحه$|^بريك$'); export const isBreak = s => SKIP.test(plain(s));
const HOLIDAY = rx('holiday|christmas|new year|bayram|tatil|republic day|national day|\\beid\\b|ramadan|yilbasi|عطله|اجازه|عيد'), EXAM = rx('\\b(exam|exams|examination|sinav|sinavi)\\b|امتحان|اختبار'), EXAM_NOT = rx('system examination|examination of|physical examination|clinical examination|examination methods|cvs examination|review');
const ONLINE = '\\(?\\bon ?-? ?line\\b\\)?|\\(?\\bzoom\\b\\)?|\\(?\\bms teams\\b\\)?|اونلاين', CANCELLED = '\\(?\\b(cancelled|canceled|iptal)\\b\\)?|ملغي|الغيت', ROOM = rx('^(library|lecture|class|class ?room|hall|amphi|amphitheatre|derslik|room|rm|lab|laboratory|conference|faculty|location|place)\\b.{0,34}$', 'i'), online = rx(ONLINE, 'i'), cancelled = rx(CANCELLED, 'i'), off = p => s => s.replace(rx(p, 'gi'), '');
const notOnline = off(ONLINE), notCancelled = off(CANCELLED), TITLED = rx('(^|[\\s(,])(prof|assoc|assist|asst|doç|doc|dr|uzm|yrd|öğr|spec|lecturer|md)\\b\\.?', 'i'), titled = s => s.length < 80 && TITLED.test(s), TITLES = rx('(^|\\s|,|\\()(prof|assoc|assist|asst|doç|doc|dr|uzm|yrd|öğr|üyesi|gör|spec|lecturer|professor|md|phd|msc)\\b\\.?', 'i');
const TAIL = rx('[,(–—\\-]?\\s*((prof|assoc|assist|asst|doc|doç|dr|uzm|yrd|öğr|üyesi|gör|spec|lecturer|md)\\.?\\s*)+\\)?\\s*$', 'i'), LAST = rx('[,(–—\\-]?\\s*\\b(prof|assoc|assist|asst|doç|dr|uzm|yrd)\\b\\.?.{4,60}$', 'i'), EDGE = '·•-–—|', letters = s => (s.match(/\p{L}/gu) ?? []).length;
const COMMON = new Set(`liver failure disease diseases disorders disorder syndrome syndromes system systems drugs drug treatment tract tumors tumours cancer cancers lung heart small large intestine stomach portal hypertension
hypotension introduction approach clinical medical general acute chronic infection infections viral bacterial fungal congenital acquired methods imaging function functions structure group groups grp panel student
case cases study studies hour hours practical lab laboratory review question questions sample part session skills training history physical examination nervous endocrine immune blood bone skin kidney renal
cardiac pulmonary respiratory gastric peptic ulcer hepatic biliary pancreatic exocrine pancreas gallbladder colon rectum oral cavity salivary glands vascular metabolic autoimmune inflammatory bowel gene therapy
genetic genetics cell cells tissue repair injury inflammation neoplasia neoplasms edema shock wound healing health public primary care emergency basic advanced principles overview evaluation diagnosis management
radiology pathology pharmacology microbiology surgery medicine pediatrics cardiology hall library room class online faculty topic topics other all committee week english turkish`.split(/\s+/)), ENDS = ['itis', 'osis', 'emia', 'aemia', 'ology', 'opathy', 'oma', 'omas', 'ectomy', 'graphy', 'scopy', 'ics', 'tion', 'tions', 'ment', 'ide', 'ides'], SMALL = new Set(['of', 'and', 'the', 'in', 'for', 'to', 'with', 'on', 'ii', 'iii', 'iv', 'vs']);

export function cleanName(s) { let t = s, was; do { was = t; t = t.replace(TITLES, ' '); } while (t !== was); t = trim(t.split(' ').filter(Boolean).join(' '), '.,()-–·'); return t || s; }
/** Takes the dirt off the ends of a piece of a cell. */
function tidy(s) { let t = trim(s, '\t·•-–—|/,;:*'); if (t.startsWith('(') && t.endsWith(')') && !t.slice(1, -1).includes('(')) t = t.slice(1, -1); if ((t.match(/\(/g) ?? []).length !== (t.match(/\)/g) ?? []).length) t = trim(t, '\t·•-–—|/,;:*()'); return t; }
/** Where `part` stands last in `s`, whatever its accents and capitals: [from, to]. */
function lastOf(s, part) { const bare = x => { const at = []; let out = '', i = 0; for (const ch of x) { const f = ch.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase(); for (const c of f) { out += c; at.push(i); } i += ch.length; } at.push(i); return [out, at]; }, [a, at] = bare(s), [b] = bare(part), i = b ? a.lastIndexOf(b) : -1; return i < 0 ? null : [at[i], at[i + b.length]]; }

export class Reader {
  /** `lecturers`: who teaches what, learned from the lectures that are already in the plan. */
  constructor({ today, fileName = '', lecturers = {} }) { this.today = today; this.fileName = fileName; this.schoolYear = null; this.people = new Set(); this.teaches = new Map(); this.photo = false; // from a photo: an İ is easily read as an i
    for (const [n, s] of Object.entries(lecturers)) { this.teaches.set(plain(n), s); this.people.add(n); } }
  day(f) { return resolve(f, this.schoolYear, this.today); }
  note(d, key, ...args) { if (!d.notes.some(n => n.key === key && JSON.stringify(n.args) === JSON.stringify(args))) d.notes.push({ key, args }); }

  /** Word, Excel, CSV, text or JSON. (PDF and pictures come as tables: `tables()`.) */
  bytes(b) {
    const ext = this.fileName.toLowerCase().split('.').pop(); if (ext === 'docx' || ext === 'xlsx' || (b[0] === 0x50 && b[1] === 0x4B)) { const w = docx(b) ?? xlsx(b); if (!w) throw new NothingFound(); return this.tables(w.grids, w.text); }
    const wide = (b[0] === 0xFF && b[1] === 0xFE) || (b[0] === 0xFE && b[1] === 0xFF); let text; try { text = new TextDecoder(wide ? (b[0] === 0xFF ? 'utf-16le' : 'utf-16be') : 'utf-8', { fatal: true }).decode(b); } catch { text = new TextDecoder('windows-1254').decode(b); } return ext === 'csv' || ext === 'tsv' ? this.tables([csv(text)], text) : this.text(text);
  }
  /** JSON (from ChatGPT, Sanad or SlidePace itself), a table pasted as text, or plain lines. */
  text(text) {
    const o = jsonIn(text); if (o) return this.json(o); const lines = linesOf(text), piped = lines.filter(l => l.includes('|'));
    if (piped.length >= 3) { let id = 0; const rows = piped.filter(l => /[^|\-: \t]/.test(l)).map(l => { const p = l.split('|').map(x => x.trim()); if (p[0] === '') p.shift(); if (p[p.length - 1] === '') p.pop(); return p.map(x => ({ text: x.replaceAll('<br>', '\n'), id: ++id })); }); try { return this.tables([{ rows, before: '' }], text); } catch { /* then line by line */ } }
    if (lines.filter(l => l.includes('\t')).length >= 3) { try { return this.tables([csv(text)], text); } catch { /* then line by line */ } } return this.lines(lines, text);
  }
  tables(grids, text) {
    this.schoolYear = schoolYearIn(fold(text + '\n' + this.fileName)); this.learn(grids); const d = { name: '', detail: '', examDay: null, examStart: null, lectures: [], notes: [] };
    for (const g of grids) if (g.rows.length > 1 && !this.weekly(g, d)) { const n = columns(g), t = { rows: Array.from({ length: n }, (_, c) => g.rows.map((_, r) => cell(g, r, c))), before: g.before }; if (!this.weekly(t, d)) this.list(g, d); }
    if (!d.lectures.length) return this.lines(linesOf(text), text); return this.finish(d, text);
  }

  // MARK: a week: days across the top, hours down the side

  weekly(g, d) {
    let found = false, r = 0; while (r < g.rows.length) {
      const head = this.dayHeader(g, r, d); if (!head) { r++; continue; } let end = r + 1; while (end < g.rows.length && !this.dayHeader(g, end, null)) end++; const cols = [...head.keys()].sort((a, b) => a - b), first = cols[0] ?? 1;
      // the hours are in the first column that has them
      let at = 0, most = -1; for (let c = 0; c < Math.max(1, first); c++) { const n = this.hoursIn(g, c, r + 1, end); if (n >= most) { most = n; at = c; } } if (most < 1) { r++; continue; } found = true; const slots = new Map(); let guessed = false, before = null;
      for (let row = r + 1; row < end; row++) { const t = times(fold(cell(g, row, at).text)); if (t.length) { before = [t[0].start, t[0].end ?? (t.length > 1 ? t[1].start : clockOf(minutes(t[0].start) + 50))]; slots.set(row, before); } else if (before && cols.some(c => cell(g, row, c).text)) { const s = minutes(before[1]) + 10; before = [clockOf(s), clockOf(s + 50)]; slots.set(row, before); guessed = true; } }
      if (guessed) this.note(d, 'Some rows have no hours in the file, so they were guessed from the row above.');
      for (const c of cols) { const day = head.get(c); let last = -2; for (let row = r + 1; row < end; row++) { const x = cell(g, row, c), slot = slots.get(row); if (!x.text || x.id === last || !slot) { const l = d.lectures[d.lectures.length - 1]; if (x.id === last && slot && l?.day === day) { l.end = slot[1]; l.hours++; } continue; } last = x.id; if (!this.take(x.text, day, slot, d)) last = -2; } } r = end;
    } return found;
  }
  hoursIn(g, c, a, b) { let n = 0; for (let r = a; r < b; r++) if (times(fold(cell(g, r, c).text)).length) n++; return n; }
  /** Which column is which day, or null when this row is no heading. A date that breaks the run of the days is put right. */
  dayHeader(g, r, d) {
    if (r >= g.rows.length) return null; const on = new Map(), names = new Map(), seen = new Set(); g.rows[r].forEach((x, c) => { if (!x.text || x.text.length >= 60 || seen.has(x.id)) return; seen.add(x.id); const f = fold(x.text); if (times(f).length) return; const ds = dates(f), s = ds.length === 1 && this.day(ds[0]); if (s) on.set(c, s); const w = weekday(f)[0]; if (w) names.set(c, w[0]); });
    if (on.size >= 2 || (on.size === 1 && names.size >= 2)) {
      // the days follow each other: the columns vote for the first one, then the odd one out is corrected
      const cols = [...new Set([...on.keys(), ...names.keys()])].sort((a, b) => a - b), votes = new Map(); cols.forEach((c, i) => { if (on.has(c)) { const k = plus(-i, on.get(c)); votes.set(k, (votes.get(k) ?? 0) + 1); } }); const best = [...votes].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1))[0];
      if (best && (best[1] * 2 > on.size || on.size === 1)) { const out = new Map(); cols.forEach((c, i) => { const right = plus(i, best[0]), s = on.get(c); if (d && s && s !== right) this.note(d, "A date didn't fit its week and was corrected: %@ → %@", s, right); out.set(c, right); }); return out; } return on;
    }
    if (names.size < 3) return null;
    // only the names of the days: the dates of the week are written above ("19 - 23 October 2026")
    let above = g.before ?? ''; for (let k = r - 1; k >= Math.max(0, r - 4); k--) { const s = new Set(); above += '\n' + g.rows[k].filter(x => !s.has(x.id) && s.add(x.id)).map(x => x.text).join(' '); } const line = fold(above).split('\n').filter(l => dates(l).length).pop() ?? '', last = dates(line).pop(), s = last && this.day(last); if (!s) return null; const monday = plus(-((weekdayOf(s) + 5) % 7), s), out = new Map(); for (const [c, w] of names) out.set(c, plus((w + 5) % 7, monday)); return out;
  }

  // MARK: one cell

  /** false when it is not a lecture. */
  take(raw, day, slot, d) {
    const f = plain(raw); if (!f || SKIP.test(f)) return false; if (raw.includes('\n') && raw.split('\n').every(l => SKIP.test(plain(l)))) return false; if (EXAM.test(f) && !EXAM_NOT.test(f) && f.length < 70) { if (!d.examDay || day > d.examDay) { d.examDay = day; d.examStart = slot[0]; } return false; } if (f.length < 60 && HOLIDAY.test(f)) return false;
    const l = this.lecture(raw); if (!l) return false; l.day = day; l.start = slot[0]; l.end = slot[1]; const last = d.lectures[d.lectures.length - 1]; if (last && last.day === day && last.title.toLowerCase() === l.title.toLowerCase() && (last.lecturer === l.lecturer || !l.lecturer)) { last.end = slot[1]; last.hours++; } else d.lectures.push(l); return true;
  }
  /** Splits a cell into subject, title, lecturer and "on-line". */
  lecture(raw) {
    const l = { day: null, start: null, end: null, subject: '', title: '', lecturer: null, online: false, cancelled: false, pages: null, hours: 1, include: true }; let text = raw; if (online.test(text)) { l.online = true; text = notOnline(text); } if (cancelled.test(text)) { l.cancelled = true; text = notCancelled(text); }
    let lines = text.split('\n').map(x => trim(x, EDGE)).filter(x => /[\p{L}\p{N}]/u.test(x)); if (lines.length > 1) { const kept = lines.filter(x => !ROOM.test(x)); if (kept.length) lines = kept; }
    // "Pathology: Cirrhosis"
    const colon = lines[0]?.indexOf(':') ?? -1, named = colon >= 0 && subjectOfLine(lines[0].slice(0, colon)); if (named) { l.subject = named.name; lines[0] = tidy(lines[0].slice(colon)); if (!lines[0]) lines.shift(); }
    // a subject written over two lines
    if (!l.subject && lines.length > 2) { const s = subjectOfLine(lines[0] + ' ' + lines[1]); if (s) { l.subject = s.name; lines.splice(0, 2); } } if (!l.subject && lines.length > 1) { const i = lines.findIndex(x => subjectOfLine(x)); if (i >= 0) { l.subject = subjectOfLine(lines[i]).name; lines.splice(i, 1); } }
    // the lecturer is on the last lines
    if (lines.length >= 2) { const last = tidy(lines[lines.length - 1]); if (this.isPerson(last)) { l.lecturer = cleanName(last); lines.pop(); } else if (titled(lines[0])) { l.lecturer = cleanName(lines[0]); lines.shift(); } } let title = lines.join(' ');
    if (!l.lecturer) {
      // "Cirrhosis – Prof. Dr. X", or a name that is known from elsewhere in the file
      for (const p of [...this.people].sort((a, b) => b.length - a.length)) { if (p.length <= 5) continue; const r = lastOf(title, p); if (r && r[0] > 3) { l.lecturer = p; title = (title.slice(0, r[0]) + title.slice(r[1])).replace(TAIL, ''); break; } } if (!l.lecturer) { const m = LAST.exec(title); if (m && m.index > 3) { l.lecturer = cleanName(tidy(m[0])); title = title.slice(0, m.index); } }
    }
    title = tidy(title.split(' ').filter(Boolean).join(' ')); if (letters(title) < 3) return null; l.title = title; return l;
  }
  /** "Ayşe Nur Eğridere", "Prof. Dr. X Y": two to five words with capitals, none of them an ordinary word of a lecture. */
  isPerson(s) {
    if (titled(s) || this.people.has(cleanName(s))) return true; const words = s.replaceAll('.', ' ').split(/[ ,/&]+/).filter(Boolean); if (words.length < 2 || words.length > 6 || /\p{N}/u.test(s)) return false;
    for (const w of words) { const c = [...w][0]; if (!(this.photo && /[iıl]/.test(c) && words.some(x => /^\p{Lu}/u.test(x))) && !(/\p{Lu}/u.test(c) || (/\p{L}/u.test(c) && !/\p{Ll}/u.test(c)))) return false; const p = plain(w); if (COMMON.has(p) || ENDS.some(e => p.length > e.length + 2 && p.endsWith(e)) || SMALL.has(p)) return false; } return true;
  }
  /** The staff table says who teaches what; names also come from lines like "Prof. Dr. …". */
  learn(grids) {
    const count = new Map(); for (const g of grids) for (const row of g.rows) { const seen = new Set(), cells = row.filter(c => !seen.has(c.id) && seen.add(c.id) && c.text), s = cells.length >= 2 && cells.length <= 5 && cells.slice(0, 2).map(c => subjectOfLine(c.text)).find(Boolean);
      if (s) for (const c of cells) for (const x of c.text.split(/[\n,;/]/)) if (!subjectOfLine(x) && this.isPerson(x.trim())) { const n = cleanName(x); this.people.add(n); this.teaches.set(plain(n), s.name); }
      for (const c of cells) { const l = c.text.split('\n').filter(x => !online.test(x) || x.length > 12), last = l[l.length - 1]; if (l.length < 2) continue; const n = cleanName(trim(notOnline(last), '·-–()')); if (titled(last)) this.people.add(n); else if (this.isPerson(n)) count.set(n, (count.get(n) ?? 0) + 1); } } for (const [n, k] of count) if (k >= 2) this.people.add(n);
  }

  // MARK: lists: one lecture in each row (Excel, CSV, a table from ChatGPT)

  list(g, d) {
    const HEADS = ['date', 'day', 'tarih', 'title', 'topic', 'lecture', 'lesson', 'subject', 'konu', 'ders', 'time', 'hour', 'saat', 'التاريخ', 'اليوم', 'الدرس', 'الموضوع', 'الماده', 'الوقت'], head = g.rows.slice(0, 6).findIndex(r => r.filter(c => HEADS.includes(plain(c.text))).length >= 2); let day = null; if (head < 0) { for (const r of g.rows) day = this.row(r.map(c => c.text), null, day, d); return; }
    const KIND = [['day', 'date tarih التاريخ day اليوم'], ['time', 'time hour hours saat start الوقت from'], ['end', 'end to until'], ['subject', 'subject department ders course الماده'], ['title', 'title topic lecture lesson konu name الدرس الموضوع المحاضره pdf file'], ['lecturer', 'lecturer teacher instructor doctor الدكتور professor'], ['pages', 'pages slides page الصفحات صفحات'], ['extra', 'online type notes']].map(([k, w]) => [k, new Set(w.split(' '))]), kinds = g.rows[head].map(c => { const p = plain(c.text); return p === 'ogretim uyesi' ? 'lecturer' : KIND.find(([, w]) => w.has(p))?.[0] ?? ''; });
    for (const r of g.rows.slice(head + 1)) day = this.row(r.map(c => c.text), kinds, day, d);
  }
  row(cells, kinds, was, d) {
    let day = was, time = null; const l = { day: null, start: null, end: null, subject: '', title: '', lecturer: null, online: false, cancelled: false, pages: null, hours: 1, include: true }, rest = [];
    cells.forEach((c, i) => {
      if (!c) return; const kind = kinds ? kinds[i] ?? '' : '', f = fold(c); if (kind === 'title') { rest.push(c); return; } if (kind === 'pages') { l.pages = parseInt(c.replace(/\D/g, ''), 10) || null; return; } if (kind === 'lecturer') { l.lecturer = cleanName(c); return; } if (kind === 'subject') { l.subject = subjectOfLine(c)?.name ?? c; return; } const t = times(f)[0]; if (kind === 'end') { if (t) time = [time?.[0] ?? t.start, t.start]; return; }
      if (c.length < 50) { const x = dates(f)[0], s = x && this.day(x); if (s) { day = s; if (t) time = [t.start, t.end]; return; } } if (c.length < 40 && t) { time = [t.start, t.end]; return; } if (kind === 'extra') { if (online.test(c)) l.online = true; if (cancelled.test(c)) l.cancelled = true; return; } if (kind === 'day') return;
      if (!l.subject) { const s = subjectOfLine(c); if (s) { l.subject = s.name; return; } } if (!kinds && !l.lecturer && rest.length && this.isPerson(c)) { l.lecturer = cleanName(c); return; } if (online.test(c)) l.online = true; else rest.push(c);
    });
    if ((!day && !kinds) || !rest.length) return day; const longest = rest.reduce((a, b) => b.length > a.length ? b : a), f = plain(longest); if (SKIP.test(f)) return day; if (f.length < 60 && EXAM.test(f) && !EXAM_NOT.test(f)) { if (day) { d.examDay = day; d.examStart = time?.[0] ?? null; } return day; } if (f.length < 40 && HOLIDAY.test(f)) return day; const q = this.lecture(longest); if (!q) return day;
    d.lectures.push({ ...l, title: q.title, subject: l.subject || q.subject, lecturer: l.lecturer ?? q.lecturer, online: l.online || q.online, cancelled: l.cancelled || q.cancelled, day, start: time?.[0] ?? null, end: time?.[1] ?? null }); return day;
  }

  // MARK: plain lines: a date, then its lectures

  lines(list, text) {
    this.schoolYear = schoolYearIn(fold(text + ' ' + this.fileName)); const d = { name: '', detail: '', examDay: null, examStart: null, lectures: [], notes: [] }; let day = null, subject = '';
    for (const raw of list) {
      const line = trim(raw, '\t-•*#▪️'); if ([...line].length <= 2) continue; const f = fold(line), ds = dates(f), ts = times(f), s = ds[0] && this.day(ds[0]); if (s) { day = s; if (!ts.length && line.length < 45 && !EXAM.test(f)) { subject = ''; continue; } }
      // the date and the hours are taken out of the line
      let body = line.replace(/\d{1,2}[.:]\d{2}\s*([-–—]\s*\d{1,2}[.:]\d{2})?/gu, ' '); if (ds.length) body = body.replace(/^\D{0,14}\d{1,2}[\s./-]+(\p{L}+|\d{1,2})([\s./-]+20\d\d)?/u, ' '); if (!ts.length) { const q = subjectOfLine(body); if (q) { subject = q.name; continue; } } if (!day) continue;
      const p = plain(body); if (!p || SKIP.test(p)) continue; if (EXAM.test(p) && !EXAM_NOT.test(p) && p.length < 60) { d.examDay = day; d.examStart = ts[0]?.start ?? null; continue; } const l = this.lecture(body.split(/[|–—]/).flatMap(x => x.split(' - ')).map(x => x.trim()).filter(Boolean).join('\n')); if (!l) continue; if (!l.subject) l.subject = subject; l.day = day; l.start = ts[0]?.start ?? null; l.end = ts[0]?.end ?? null; d.lectures.push(l);
    }
    if (!d.lectures.length) throw new NothingFound(); return this.finish(d, text);
  }

  // MARK: JSON

  json(o) {
    const d = { name: '', detail: '', examDay: null, examStart: null, lectures: [], notes: [] }, str = x => typeof x === 'string' && x.trim() ? x.trim() : null, day = x => { const f = str(x) && dates(fold(x))[0]; return f ? resolve(f, null, this.today) : null; }, first = (x, k) => str(x) ? times(fold(x))[0]?.[k] ?? null : null; d.name = str(o.committee) ?? str(o.name) ?? str(o.id) ?? ''; d.examDay = day(o.exam_date ?? o.exam); d.examStart = str(o.exam_start);
    const add = (m, dy) => { const t = str(m.title) ?? str(m.lecture) ?? str(m.name); if (!t) return; d.lectures.push({ day: dy ?? day(m.date ?? m.day), title: t, start: first(m.start, 'start') ?? first(m.time, 'start'), end: first(m.end, 'start') ?? first(m.time, 'end'), subject: str(m.subject) ? subjectOfLine(m.subject)?.name ?? str(m.subject) : '', lecturer: str(m.lecturer) ?? str(m.teacher), online: m.online === true, cancelled: m.cancelled === true, pages: Number.isFinite(m.pages) ? Math.trunc(m.pages) : null, hours: 1, include: true }); };
    if (o.days && typeof o.days === 'object') for (const k of Object.keys(o.days).sort()) if (Array.isArray(o.days[k])) o.days[k].forEach(m => add(m, day(k))); if (Array.isArray(o.lectures)) o.lectures.forEach(m => m && add(m, null)); if (!d.lectures.length) throw new NothingFound(); return this.finish(d, d.name);
  }

  // MARK: the last pass

  finish(d, text) {
    const from = this.fileName + '\n' + text;
    if (!d.name || d.name.length > 24) {
      const source = d.name ? d.name + '\n' + from : from, m = rx('\\bMED[\\s_\\-]*\\d{3}\\b', 'i').exec(source), c = !m && rx('\\bcommittee\\s*\\d{1,3}\\b', 'i').exec(source);
      if (m) { const after = source.slice(m.index + m[0].length, m.index + m[0].length + 90).split(/[\n|(—]/)[0], NO = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december', 'week', 'programme', 'program', 'schedule', 'last', 'taslak', 'starred', 'draft', ':']; d.detail = after.replace(/\b(phase|group|week)\b.*/i, '').replace(/[_-]+/g, ' ').replace(/\.(pdf|docx|xlsx|json|csv|txt|png|jpe?g).*/i, '').split(' ').filter(w => w && !NO.includes(w.toLowerCase()) && !w.toLowerCase().startsWith('ver') && !/\p{N}/u.test(w)).slice(0, 7).join(' '); d.name = 'MED ' + m[0].replace(/\D/g, ''); }
      else if (c) d.name = c[0].toLowerCase().replace(/^\p{L}/u, x => x.toUpperCase());
    }
    // the same lecturer teaches one subject
    const tally = () => { const v = new Map(); for (const l of d.lectures) if (l.subject && l.lecturer) { const k = plain(l.lecturer), m = v.get(k) ?? new Map(); m.set(l.subject, (m.get(l.subject) ?? 0) + 1); v.set(k, m); } return new Map([...v].map(([k, m]) => [k, [...m].reduce((a, b) => b[1] > a[1] ? b : a)[0]])); }; for (const [k, s] of tally()) if (!this.teaches.has(k)) this.teaches.set(k, s);
    for (const l of d.lectures) if (!l.subject) l.subject = (l.lecturer && this.teaches.get(plain(l.lecturer))) || guess(l.title)?.name || '';
    // a lecturer whose other lectures gave the subject away
    const second = tally(); for (const l of d.lectures) if (!l.subject && l.lecturer) l.subject = second.get(plain(l.lecturer)) ?? ''; const n = d.lectures.filter(l => !l.subject).length; if (n) this.note(d, 'Lectures without a subject in the file: %@. Choose it below.', String(n));
    d.lectures = d.lectures.map((l, i) => [l, i]).sort(([a, i], [b, j]) => { const x = (a.day ?? '9') + '\u0001' + (a.start ?? ''), y = (b.day ?? '9') + '\u0001' + (b.start ?? ''); return x < y ? -1 : x > y ? 1 : i - j; }).map(x => x[0]); return d;
  }
}
export function jsonIn(text) {
  const get = s => { try { return JSON.parse(s); } catch { return null; } }, all = [text], a = text.indexOf('{'), b = text.lastIndexOf('}'); if (a >= 0 && a < b) all.push(text.slice(a, b + 1)); for (const s of all) { const o = get(s); if (o && typeof o === 'object' && !Array.isArray(o) && (o.lectures !== undefined || o.days !== undefined)) return o; }
  const c = text.indexOf('['), e = text.lastIndexOf(']'); if (c >= 0 && c < e) { const o = get(text.slice(c, e + 1)); if (Array.isArray(o) && o[0]?.title) return { lectures: o }; } return null;
}

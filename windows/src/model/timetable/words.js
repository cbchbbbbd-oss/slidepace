// Dates, hours and subjects as people write them, in English, Turkish or Arabic. (The iPad's: SlidePace/Schedule/ScheduleDates.swift and MedSubjects.swift)
import { medSubjects } from '../../shared.js';

/** A word border that also knows letters with accents, as the iPad's does. */
const W = '[\\p{L}\\p{M}\\p{N}_]', B = `(?:(?<!${W})(?=${W})|(?<=${W})(?!${W}))`;
export const rx = (p, flags = '') => new RegExp(p.replaceAll('\\b', B), 'u' + flags);

const ONE = new Map([[0x0622, 'ا'], [0x0623, 'ا'], [0x0625, 'ا'], [0x0671, 'ا'], [0x0629, 'ه'], [0x0649, 'ي'], [0x06CC, 'ي'], [0x0624, 'و'], [0x0626, 'ي'], [0x0131, 'i'], [0x0130, 'i'], [0x2013, '-'], [0x2014, '-'], [0x2212, '-'], [0x2010, '-'], [0x2011, '-'], [0x00A0, ' ']]);
/** Lower case, no accents, one kind of alef, ya and ta marbuta, western digits. */
export function fold(s) {
  let out = ''; for (const ch of String(s).normalize('NFD')) { const u = ch.codePointAt(0);
    if ((u >= 0x0300 && u <= 0x036F) || (u >= 0x064B && u <= 0x065F) || u === 0x0670 || u === 0x0640 || u === 0x200E || u === 0x200F || (u >= 0x202A && u <= 0x202E) || (u >= 0x2066 && u <= 0x2069)) continue;
    if (u >= 0x0660 && u <= 0x0669) out += String.fromCharCode(48 + u - 0x0660); else if (u >= 0x06F0 && u <= 0x06F9) out += String.fromCharCode(48 + u - 0x06F0); else out += ONE.get(u) ?? ch; }
  return out.toLowerCase();
}

const LISTS = [
  ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'], ['ocak', 'subat', 'mart', 'nisan', 'mayis', 'haziran', 'temmuz', 'agustos', 'eylul', 'ekim', 'kasim', 'aralik'],
  ['يناير', 'فبراير', 'مارس', 'ابريل', 'مايو', 'يونيو', 'يوليو', 'اغسطس', 'سبتمبر', 'اكتوبر', 'نوفمبر', 'ديسمبر'], ['كانون الثاني', 'شباط', 'اذار', 'نيسان', 'ايار', 'حزيران', 'تموز', 'اب', 'ايلول', 'تشرين الاول', 'تشرين الثاني', 'كانون الاول'],
  ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'], ['جانفي', 'فيفري', 'مارس', 'افريل', 'ماي', 'جوان', 'جويليه', 'اوت', 'سبتمبر', 'اكتوبر', 'نوفمبر', 'ديسمبر']];
const longest = l => l.map((x, i) => [x, i]).sort((a, b) => [...b[0][0]].length - [...a[0][0]].length || a[1] - b[1]).map(x => x[0]), months = longest(LISTS.flatMap(l => l.map((n, i) => [n, i + 1])));
/** Sunday is 1. */
const weekdays = longest([['sunday', 1], ['monday', 2], ['tuesday', 3], ['wednesday', 4], ['thursday', 5], ['friday', 6], ['saturday', 7], ['pazartesi', 2], ['sali', 3], ['carsamba', 4], ['persembe', 5], ['cuma', 6], ['cumartesi', 7], ['pazar', 1],
  ['الاحد', 1], ['الاثنين', 2], ['الاتنين', 2], ['الثلاثاء', 3], ['الثلاثا', 3], ['الاربعاء', 4], ['الاربعا', 4], ['الخميس', 5], ['الجمعه', 6], ['السبت', 7], ['mon', 2], ['tue', 3], ['tues', 3], ['wed', 4], ['thu', 5], ['thur', 5], ['thurs', 5], ['fri', 6], ['sat', 7], ['sun', 1]]);
const M = months.map(x => x[0]).join('|'), D = weekdays.map(x => x[0]).join('|'), L = '(?<![\\p{L}\\d])', R = '(?![\\p{L}\\d])', AP = 'am|pm|a\\.m|p\\.m|ص|م(?!\\p{L})|صباحا|مساء|الصبح|العصر|الظهر';
const ISO = rx('(?<!\\d)(20\\d\\d)-(\\d{1,2})-(\\d{1,2})(?!\\d)', 'g'), DAY_MONTH = rx(`(?<![\\d.:])(\\d{1,2})(?:st|nd|rd|th)?\\s*(?:of\\s+)?[-./ ]?\\s*(${M})${R}(?:\\s*[,.\\-/]?\\s*(20\\d\\d))?`, 'g'), MONTH_DAY = rx(`${L}(${M})\\s+(\\d{1,2})(?:st|nd|rd|th)?(?![\\d:.]\\d)(?:\\s*,?\\s*(20\\d\\d))?`, 'g'),
  NUMERIC = rx('(?<![\\d.:/\\-])(\\d{1,2})\\s*([./])\\s*(\\d{1,2})\\s*\\2\\s*(20\\d\\d|\\d\\d)(?!\\d)', 'g'), SHORT = rx('(?<![\\d.:/\\-])(\\d{1,2})\\s*/\\s*(\\d{1,2})(?![\\d/])', 'g'), WEEKDAY = rx(`${L}(?:و|ل|ب)?(${D})${R}`, 'g'),
  RANGE = rx('(?<![\\d./])(\\d{1,2})\\s*[.:]\\s*(\\d{2})\\s*(?:-|to|الي|حتي)\\s*(\\d{1,2})\\s*[.:]\\s*(\\d{2})(?![\\d.])', 'g'), ONE_TIME = rx(`(?<![\\d./])(\\d{1,2})\\s*[.:]\\s*(\\d{2})(?![\\d/]|\\.\\d)\\s*(${AP})?`, 'g'),
  CLOCK = rx('(?:الساعه|ساعه|at|saat|@)\\s*(\\d{1,2})(?![\\d:./])\\s*(ونص|و نص|ونصف|وربع|و ربع)?\\s*(am|pm|ص|م(?!\\p{L})|صباحا|مساء|الصبح|العصر|الظهر)?', 'g'), AMPM = rx('(?<![\\d.:/])(\\d{1,2})\\s*(am|pm)(?!\\p{L})', 'g'), YEARS = rx('(?<!\\d)(20\\d\\d)\\s*[-/]\\s*(20)?(\\d\\d)(?!\\d)', 'g');
const two = n => String(n).padStart(2, '0'), overlaps = (a, b) => a[0] < b[1] && b[0] < a[1], num = x => x === undefined ? null : +x;

/** Dates in folded text, in the order they are written: { day, month, year, range: [from, to] }. */
export function dates(s) {
  const out = [], add = (d, m, y, at) => { if (!(d >= 1 && d <= 31 && m >= 1 && m <= 12)) return; const range = [at.index, at.index + at[0].length]; if (out.some(x => overlaps(x.range, range))) return; out.push({ day: d, month: m, year: y === null ? null : y < 100 ? 2000 + y : y, range }); }, month = n => months.find(x => x[0] === n)?.[1];
  for (const m of s.matchAll(ISO)) add(+m[3], +m[2], +m[1], m); for (const m of s.matchAll(NUMERIC)) add(+m[1], +m[3], +m[4], m); for (const m of s.matchAll(DAY_MONTH)) add(+m[1], month(m[2]), num(m[3]), m); for (const m of s.matchAll(MONTH_DAY)) add(+m[2], month(m[1]), num(m[3]), m); for (const m of s.matchAll(SHORT)) add(+m[1], +m[2], null, m);
  return out.sort((a, b) => a.range[0] - b.range[0]);
}
/** Days of the week in folded text: [day, [from, to]]. */
export const weekday = s => [...s.matchAll(WEEKDAY)].map(m => [weekdays.find(x => x[0] === m[1])?.[1], [m.index, m.index + m[0].length]]).filter(x => x[0]);
/** Hours in folded text: { start: "08:30", end: "09:20" or null, range }. */
export function times(s) {
  const taken = dates(s).map(d => d.range), out = [], hm = (h, m) => `${two(h)}:${two(m)}`, free = m => { const x = [m.index, m.index + m[0].length]; return taken.some(r => overlaps(r, x)) || out.some(o => overlaps(o.range, x)) ? null : x; };
  const half = (h, mark) => { if (!mark) return h; if (['pm', 'p.m', 'م', 'مساء', 'العصر'].includes(mark) || (mark === 'الظهر' && h < 11)) return h < 12 ? h + 12 : h; return ['am', 'a.m'].includes(mark) && h === 12 ? 0 : h; }, late = (h, mark) => !mark && h >= 1 && h < 7 ? h + 12 : h; // no lectures at 2 in the night
  for (const m of s.matchAll(RANGE)) { const r = free(m), [a, b, c, d] = [+m[1], +m[2], +m[3], +m[4]]; if (r && a < 24 && b < 60 && c < 24 && d < 60) out.push({ start: hm(a, b), end: hm(c, d), range: r }); }
  for (const m of s.matchAll(ONE_TIME)) { const r = free(m), a = +m[1], b = +m[2]; if (r && a < 24 && b < 60) out.push({ start: hm(late(half(a, m[3]), m[3]), b), end: null, range: r }); }
  for (const m of s.matchAll(CLOCK)) { const r = free(m), a = +m[1]; if (r && a < 24) out.push({ start: hm(late(half(a, m[3]), m[3]), !m[2] ? 0 : m[2].includes('ربع') ? 15 : 30), end: null, range: r }); }
  for (const m of s.matchAll(AMPM)) { const r = free(m), a = +m[1]; if (r && a < 13) out.push({ start: hm(half(a, m[2]), 0), end: null, range: r }); } return out.sort((a, b) => a.range[0] - b.range[0]);
}

// MARK: days as "2026-12-31", without any time zone

const noon = stamp => { const p = String(stamp).split('-').map(Number); return p.length === 3 && p.every(Number.isFinite) ? Date.UTC(p[0], p[1] - 1, p[2], 12) : null; };
export const utcStamp = t => { const d = new Date(t); return `${d.getUTCFullYear()}-${two(d.getUTCMonth() + 1)}-${two(d.getUTCDate())}`; };
export const plus = (n, stamp) => { const t = noon(stamp); return t === null ? stamp : utcStamp(t + n * 864e5); };
/** Sunday is 1. */
export const weekdayOf = stamp => { const t = noon(stamp); return t === null ? 0 : new Date(t).getUTCDay() + 1; };
const apart = (a, b) => Math.round((noon(b) - noon(a)) / 864e5);
/** Fills in the year: from the school year in the document ("2026-27"), or the one closest to today. */
export function resolve(f, schoolYear, today) {
  const make = y => { const s = `${String(y).padStart(4, '0')}-${two(f.month)}-${two(f.day)}`; return new Date(noon(s)).getUTCDate() === f.day ? s : null; }; if (f.year) return make(f.year); if (schoolYear) return make(f.month >= 8 ? schoolYear : schoolYear + 1);
  const y = +today.slice(0, 4) || 2026; return [y - 1, y, y + 1].map(make).filter(Boolean).reduce((a, b) => a === null || Math.abs(apart(today, b)) < Math.abs(apart(today, a)) ? b : a, null);
}
export function schoolYearIn(folded) { for (const m of folded.matchAll(YEARS)) if ((+m[1] + 1) % 100 === +m[3]) return +m[1]; return null; }
export const minutes = hm => { const p = String(hm).split(':').map(Number); return p.length === 2 ? p[0] * 60 + p[1] : 0; }, clockOf = m => `${two(Math.floor(m / 60) % 24)}:${two(m % 60)}`;

// MARK: subjects

export const plain = s => fold(s).replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
const FILLER = new Set(['medical', 'clinical', 'clin', 'department', 'dept', 'of', 'and', 'the', 'diseases', 'disease', 'dis', 'general', 'lecture', 'course', 've', 'tibbi', 'anabilim', 'dali', 'a', 'd', 'medicine', 'practical', 'lab']), core = p => p.split(' ').filter(w => w && !FILLER.has(w));
/** The subject, when the whole line is a subject's name ("Medical Pathology"); null for anything longer. */
export function subjectOfLine(line) { const p = plain(line); if (!p || p.length >= 60) return null; const s = medSubjects.find(x => x.names.includes(p)); if (s) return s; const w = core(p); if (!w.length || w.length > 4) return null; const c = w.join(' '); return medSubjects.find(x => x.names.some(n => core(n).join(' ') === c)) ?? null; }
/** The same subject under any of its names: "Medical Pathology", "Patho" and "باثو" are one. */
export function keyFor(name) { const s = subjectOfLine(name); if (s) return s.key; const p = plain(name), t = medSubjects.find(x => x.spoken.includes(p)); if (t) return t.key; const w = p.split(' ').filter(x => !/^\d+$/.test(x) && !['committee', 'med'].includes(x)).join(' '); return w !== p && w ? keyFor(w) : p; }
/** A guess from the title, when the document does not say the subject. */
export function guess(title) { const p = plain(title); if (p.includes('surgical treatment') || p.startsWith('surgery of')) return medSubjects.find(s => s.key === 'surgery'); return medSubjects.find(s => s.hints.some(h => p.includes(h))) ?? null; }
/** Subjects named anywhere in a message, the longest names first. */
export function mentioned(folded) { const text = ` ${plain(folded)} `, hits = []; for (const s of medSubjects) { const l = [...s.spoken, ...s.names].filter(n => text.includes(` ${n} `) || (n[0] >= '\u0600' && ['و', 'ال', 'بال', 'لل', 'حق ال', 'ب', 'ل'].some(a => text.includes(` ${a}${n} `)))); if (l.length) hits.push([s, Math.max(...l.map(n => [...n].length))]); } return hits.map((x, i) => [x, i]).sort((a, b) => b[0][1] - a[0][1] || a[1] - b[1]).map(x => x[0][0]); }
/** Takes these characters (and spaces) off both ends. */
export function trim(s, chars = '') { const set = new Set(chars), off = c => set.has(c) || (/\s/.test(c) && c !== '\n'), a = [...s]; let i = 0, j = a.length; while (i < j && off(a[i])) i++; while (j > i && off(a[j - 1])) j--; return a.slice(i, j).join(''); }
export const linesOf = s => s.split(/\r\n|[\n\r\u2028\u2029\u0085\u000b\u000c]/);

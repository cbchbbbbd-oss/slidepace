// Understands "the schedule changed" messages from the class group, in Arabic, English or Turkish, without the internet. (The iPad's: SlidePace/Schedule/ScheduleMessage.swift)
// A change: { id, kind: 'cancel' | 'move' | 'online' | 'add' | 'exam', day, start, end, on, subject, title, lecturer, items: [lesson ids], source, guessed }
import { rx, fold, dates, times, weekday, plus, weekdayOf, resolve, minutes, clockOf, plain, keyFor, mentioned, trim, linesOf } from './words.js';

const CANCEL = ['الغ', 'ملغ', 'تلغ', 'يلغ', 'كنسل', 'تكنسل', 'مافي', 'ما في', 'ما فيه', 'مافيه', 'ماكو', 'لن تكون', 'لا يوجد', 'لا توجد', 'ما راح يكون', 'cancel', 'will not be held', "won't be", 'wont be', 'no lecture', 'no class', 'not take place', 'iptal', 'yapilmayacak'],
  MOVE = ['تاجل', 'تتاجل', 'موجل', 'تاجيل', 'اجلو', 'اجلت', 'انتقل', 'تنتقل', 'انتقال', 'نقل', 'تنقل', 'اتنقل', 'تغير', 'تغيير', 'تعدل', 'تعديل', 'صار', 'صارت', 'تصير', 'بيصير', 'بتصير', 'قدمو', 'تقدم', 'تبكير', 'postpon', 'reschedul', 'moved', 'move to', 'shift', 'delay', 'changed', 'change to', 'will be on ', 'will be held', 'instead', 'ertelen', 'alindi', 'tasindi', 'degisti'],
  ADD = ['اضاف', 'انضاف', 'اضيف', 'زاد', 'زياده', 'تعويض', 'extra', 'additional', 'added', 'add ', 'make-up', 'makeup', 'make up', 'compensat', 'new lecture', 'eklen', 'telafi'], LINE = ['اونلاين', 'اون لاين', 'عن بعد', 'on-line', 'online', 'on line', 'zoom', 'زوم', 'teams', 'تيمز', 'cevrimici'], FACE = ['حضوري', 'face to face', 'face-to-face', 'in person', 'in-person', 'yuz yuze'],
  EXAM = ['امتحان', 'الامتحان', 'اختبار', 'الاختبار', 'exam', 'sinav'], ALL = ['كل ', 'كلها', 'جميع', 'دوام', 'all ', 'every', 'whole day', 'tum ', 'butun'], has = (s, w) => w.some(x => s.includes(x)), VERBS = [...CANCEL, ...MOVE, ...ADD];
const NOISE = new Set('lecture lectures lesson class hour hours diseases disease drugs system and the for with from will been has have was are treatment used pathology introduction today tomorrow instead time room prof assoc our your dear students that this held change changed schedule'.split(' '));
const SOUND = { ب: 'b', پ: 'b', p: 'b', ت: 't', ط: 't', ث: 't', ج: 'g', غ: 'g', ق: 'k', ك: 'k', q: 'k', c: 'k', ح: 'h', خ: 'h', ه: 'h', د: 'd', ض: 'd', ذ: 'z', ز: 'z', ظ: 'z', ر: 'r', س: 's', ص: 's', ش: 's', ف: 'f', v: 'f', ل: 'l', م: 'm', ن: 'n', چ: 'k', گ: 'g', ڤ: 'f', j: 'g', x: 'k' };
/** Consonants only, so that "ايجريدره" and "Eğridere" look alike. */
export function skeleton(s) { const f = fold(s); let out = ''; for (const ch of f) { const c = SOUND[ch] ?? ('bdfghklmnrstz'.includes(ch) ? ch : null); if (c && !out.endsWith(c)) out += c; } if (out.endsWith('h') && f.endsWith('ه')) out = out.slice(0, -1); return out; }
const STOP = rx('(?<=[\\p{L}\\d)])\\.(?=\\s+\\p{L})(?<!\\b(Dr|dr|Prof|prof|Doc|Assoc|Assist|Lec|vs)\\.)', 'g'), AND = rx('(،\\s*و|,?\\s+and\\s+|\\s+و(?=(ال)?\\p{L}{3,}))');
export function sentences(m) {
  const out = []; for (const p of linesOf(m).flatMap(l => l.replace(STOP, '\u0001').replace(/[؛;!]/g, '\u0001').split('\u0001'))) {
    // "X cancelled and Y moved to …": two changes in one line
    const f = fold(p), r = VERBS.filter(v => f.includes(v)).length >= 2 && AND.exec(p); if (r) { const a = p.slice(0, r.index), b = p.slice(r.index + r[0].length); if (has(fold(a), VERBS) && has(fold(b), VERBS)) { out.push(a, b); continue; } } out.push(p);
  } return out.map(x => x.trim()).filter(Boolean);
}
/** The lecture's name, when the message writes it in quotes, brackets or after a colon. */
export function quoted(s) { for (const p of [/["“”«»']([^"“”«»']{4,90})["“”«»']/, /\(([A-Za-z][^()]{5,90})\)/, /:\s*([A-Za-z][^:.،,()]{5,90})\s*$/]) { const m = p.exec(s); if (!m) continue; const t = trim(m[0], '"“”«»\'():'), f = fold(t); if (!times(f).length && !dates(f).length) return t; } return null; }

export class Message {
  /** `items`: the lectures of the plan, { id, title, subject, lecturer, day, start, end, done }. */
  constructor(today, items) { this.today = today; this.items = items; }
  read(message) {
    const out = []; let day = null, op = null;
    for (const part of sentences(message)) {
      const f = fold(part); if (!/[\p{L}\p{N}]/u.test(f)) continue; const days = this.days(f), ts = times(f), subjects = mentioned(f), named = this.titles(f); let ops = [[ADD, 'add'], [MOVE, 'move'], [CANCEL, 'cancel'], [LINE, 'online'], [FACE, 'inPerson'], [EXAM, 'exam']].filter(([w]) => has(f, w)).map(x => x[1]);
      // a heading such as "Tuesday 22 December:" sets the day for the lines under it
      if (!ops.length && !ts.length && !subjects.length && !named.length && !this.lecturers(f).length) { if (days.length) day = days[0].day; continue; } if (!ops.length && op && (subjects.length || named.length)) ops = [op]; if (!ops.length && days.length && (subjects.length || named.length) && has(f, ['بدل', 'instead', '->', '→', 'الي', 'ل ', ' to '])) ops = ['move']; if (!ops.length) continue;
      const made = this.change(part, f, ops, days, ts, subjects, day); if (ops.some(o => ['cancel', 'move', 'online'].includes(o))) op = made.length ? null : ops[0]; out.push(...made);
    }
    // the same change said twice (Arabic, then English) counts once
    const same = c => JSON.stringify([c.kind, c.day, c.start, c.end, c.on, c.subject, c.title, c.lecturer, [...(c.items ?? [])].sort()]), seen = new Set(); return out.filter(c => !seen.has(same(c)) && seen.add(same(c))).map((c, i) => ({ id: i + 1, items: [], guessed: false, ...c }));
  }

  // MARK: days

  /** Every day in the sentence, in order, with "to …" and "from …" marked. */
  days(f) {
    const found = dates(f).map(d => [resolve(d, null, this.today), d.range]).filter(x => x[0]), clash = r => found.some(x => x[1][0] < r[1] && r[0] < x[1][1]), words = (list, off) => { for (const w of list) for (let i = f.indexOf(w); i >= 0; i = f.indexOf(w, i + w.length)) { const r = [i, i + w.length]; if (/\p{L}/u.test(f[r[1]] ?? ' ') || clash(r)) continue; found.push([plus(off, this.today), r]); } };
    words(['بعد بكره', 'بعد بكرا', 'بعد غد', 'day after tomorrow', 'obur gun'], 2); words(['بكره', 'بكرا', 'باكر', 'غدا', 'tomorrow', 'yarin'], 1); words(['اليوم', 'today', 'tonight', 'الليله', 'bugun'], 0); const bare = new Set();
    // a weekday next to a date is the same day
    for (const [w, r] of weekday(f)) { if (found.some(x => Math.abs(x[1][0] - r[1]) < 8 || Math.abs(r[0] - x[1][1]) < 8)) continue; let ahead = (w - weekdayOf(this.today) + 7) % 7; if (ahead === 0 && has(f.slice(Math.max(0, r[0] - 12), r[1] + 14), ['الجاي', 'القادم', 'next', 'المقبل'])) ahead = 7; found.push([plus(ahead, this.today), r]); if (ahead < 7) bare.add(r[0]); }
    return found.sort((a, b) => a[1][0] - b[1][0]).map(([day, r]) => { const b = f.slice(Math.max(0, r[0] - 14), r[0]).trim(), own = f.slice(r[0], r[0] + 2), ends = l => l.some(x => b === x || b.endsWith(' ' + x)), source = ends(['من', 'من يوم', 'from', 'from the', 'بدل', 'بدل يوم', 'instead of', 'بدال', 'حق', 'حق يوم', 'تبع', 'of']), target = ends(['الي', 'الي يوم', 'ليوم', 'ل يوم', 'يوم ال', 'to', 'to the', 'until', 'onto', '->', '→', 'صارت', 'صار', 'صارت يوم', 'صار يوم', 'بيوم', 'on', 'to be on', 'held on', 'will be on']) || own.startsWith('لل') || b.endsWith('ليوم') || own.startsWith('لي'); return { day, at: r[0], target: target && !source, source, bare: bare.has(r[0]) }; });
  }

  // MARK: which lecture

  /** Lectures whose title is (mostly) in the message. */
  titles(f) {
    const text = plain(f), words = new Set(text.split(' ')), hits = []; for (const i of this.items) {
      const p = plain(i.title), title = p.split(' '), key = title.filter(w => w.length > 3 && !NOISE.has(w)); if (!key.length) continue; let n = key.filter(k => [...words].some(w => w === k || (w.length > 5 && k.length > 5 && w.slice(0, 5) === k.slice(0, 5)))).length / key.length; if (` ${text} `.includes(` ${p} `)) n = 2;
      // "Stomach Diseases II" is not "Stomach Diseases I"
      const last = title[title.length - 1]; if (n >= 0.6 && ['i', 'ii', 'iii', 'iv', 'v', '1', '2', '3'].includes(last)) n += words.has(last) ? 0.2 : -0.05; if (n >= 0.6) hits.push([i, n]);
    } const best = Math.max(0, ...hits.map(h => h[1])); return hits.filter(h => h[1] >= best - 0.01).map(h => h[0]);
  }
  /** Lecturers named in the message, by surname, first name after "Dr", or the same sounds in Arabic. */
  lecturers(f) {
    const tokens = f.split(/[^\p{L}]+/u).filter(Boolean), TITLE = new Set(['د', 'دكتور', 'الدكتور', 'دكتوره', 'الدكتوره', 'بروف', 'البروف', 'دكتورنا', 'استاذ']), arabic = tokens.filter((t, i) => i > 0 && t[0] >= '\u0600' && TITLE.has(tokens[i - 1])).map(skeleton), latin = new Set(tokens.map(plain));
    return [...new Set(this.items.map(i => i.lecturer).filter(Boolean))].filter(name => { const parts = plain(name).split(' ').filter(p => p.length > 2), last = parts[parts.length - 1]; return (last && latin.has(last)) || (parts.some(p => p.length > 3 && latin.has(p)) && ['dr', 'prof', 'hoca', 'doctor', 'assoc'].some(x => latin.has(x))) || arabic.some(a => a.length >= 2 && parts.some(p => skeleton(p) === a)); }).sort();
  }
  /** The lectures a sentence is about: [items, guessed]. */
  pick(f, subjects, day) {
    const open = this.items.filter(i => !i.done), named = this.titles(f).filter(i => !i.done), who = new Set(this.lecturers(f)), keys = new Set(subjects.map(s => s.key)), ofSubject = l => keys.size ? l.filter(i => keys.has(keyFor(i.subject))) : l, ofLecturer = l => who.size ? l.filter(i => i.lecturer && who.has(i.lecturer)) : l;
    if (named.length) { const on = named.filter(i => !day || i.day === day); return [on.length ? on : named, false]; }
    if (keys.size || who.size) { let l = ofLecturer(ofSubject(open)); if (!l.length) l = who.size ? ofLecturer(open) : ofSubject(open); if (day) return [l.filter(i => i.day === day), false]; const next = l.map(i => i.day).filter(d => d && d >= this.today).sort()[0]; return [l.filter(i => next && i.day === next), true]; }
    if (day && (has(f + ' ', ALL) || has(f, ['محاضرات', 'lectures', 'classes', 'dersler', 'محاضره اليوم', 'المحاضره']))) return [open.filter(i => i.day === day), !has(f + ' ', ALL)]; return [[], true];
  }

  // MARK: put together

  change(part, f, ops, days, ts, subjects, heading) {
    const time = ts[ts.length - 1], end = time ? time.end ?? clockOf(minutes(time.start) + 50) : null, on = o => ops.includes(o), who = this.lecturers(f), named = this.titles(f).length > 0 || who.length > 0, source = part, ids = l => l.map(i => i.id);
    if (on('exam') && !named && (!subjects.length || has(f, ['committee', 'الكوميتي', 'كوميتي', 'اللجنه'])) && days.length) return [{ kind: 'exam', day: days[days.length - 1].day, start: time?.start ?? null, source }];
    if (on('add') && !(on('move') && days.length > 1)) {
      const day = days[days.length - 1]?.day ?? heading, s = subjects[0], subject = (s ? this.items.find(i => keyFor(i.subject) === s.key)?.subject ?? s.name : who.length ? this.items.find(i => i.lecturer === who[0])?.subject : '') ?? '', q = quoted(part); if (!day && !subject) return [];
      return [{ kind: 'add', day: day ?? null, start: time?.start ?? null, end, subject, title: q || (subject ? `${subject} – extra lecture` : 'Extra lecture'), lecturer: who[0] ?? null, source, guessed: !day || !q }];
    }
    if (on('cancel') && !(on('move') && days.some(d => d.target))) {
      const day = days.find(d => !d.target)?.day ?? days[0]?.day ?? heading, [l, guessed] = this.pick(f, subjects, day); if (l.length) return [{ kind: 'cancel', items: ids(l), source, guessed }];
      // "no lectures tomorrow"
      if (day && !subjects.length && !named) { const x = this.items.filter(i => i.day === day && !i.done); return x.length ? [{ kind: 'cancel', items: ids(x), source }] : []; } return [];
    }
    if (on('move') || (on('cancel') && days.some(d => d.target))) {
      let from = null, to = null; const lastOf = p => { const l = days.filter(p); return l[l.length - 1]?.day ?? null; };
      if (days.length >= 2) { to = lastOf(d => d.target) ?? lastOf(d => !d.source); from = days.find(d => d.source)?.day ?? days.find(d => d.day !== to)?.day ?? null; } else if (days.length) { const d = days[0]; if (d.target) to = d.day; else if (d.source) from = d.day; else if (this.pick(f, subjects, d.day)[0].length) from = d.day; else to = d.day; } else from = heading;
      let [l, guessed] = this.pick(f, subjects, from);
      // "Monday's lecture", written on Tuesday, is about yesterday
      if (!l.length && from && days.some(d => d.day === from && d.bare)) { const b = this.pick(f, subjects, plus(-7, from)); if (b[0].length) { [l, guessed] = b; from = plus(-7, from); } } if (!l.length && from) { [l] = this.pick(f, subjects, null); guessed = true; } if (!l.length) return []; const start = time?.start ?? null;
      // only the name of a day: the one in the lecture's own week, or the next one when it is pushed back
      const first = l.map(i => i.day).filter(Boolean).sort()[0]; if (to && first && days.some(d => d.day === to && d.bare)) { const monday = plus(-((weekdayOf(first) + 5) % 7), first), later = has(f, ['تاجل', 'اجل', 'موجل', 'تاجيل', 'postpon', 'delay', 'ertelen']); let d = plus((weekdayOf(to) + 5) % 7, monday); while (d < this.today || (later && d <= first)) d = plus(7, d); to = d; }
      // only the hour changes
      if (!to && start) to = from ?? l[0]?.day ?? null;
      // several lectures move together and keep their order
      if (start && l.length > 1) return [...l].sort((a, b) => (a.day ?? '') + (a.start ?? '') < (b.day ?? '') + (b.start ?? '') ? -1 : 1).map((i, n) => { const s = minutes(start) + n * 60; return { kind: 'move', day: to, start: clockOf(s), end: clockOf(s + 50), items: [i.id], source, guessed }; }); return [{ kind: 'move', day: to, start, end, items: ids(l), source, guessed }];
    }
    if (on('online') || on('inPerson')) { const [l, guessed] = this.pick(f, subjects, days[0]?.day ?? heading); return l.length ? [{ kind: 'online', on: !on('inPerson'), items: ids(l), source, guessed }] : []; } return [];
  }
}

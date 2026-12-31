// What a day, a week and a year ago ask of him. The iPad follows the same rules (SlidePace/Model/Quests.swift); both are tried out with the same story.
// A week and a month are kept beside the days, under a name of their own ("week:2026-12-28", "month:2026-12-01"), so they travel and are backed up like them.
import { clock, dayOf, addDays, day, week, month, stamp, fromStamp, inside, hour, ms, iso, dayNumber, daysBetween, DAY } from './time.js';
import { sum, earns, finishedCountdown, finishedLength, sittingID, isDone, spans, slides, GENERAL, low } from './records.js';
import { t, f, Fmt } from './lang.js'; import { Store } from './store.js'; import './marks.js';

export const QUEST = 'quest:'; const SEAM = 5000, counts = p => !p.dropped && !p.cancelled, max = l => l.length ? Math.max(...l) : 0, clamp = (v, a, b) => Math.min(b, Math.max(a, v)), five = v => Math.max(5, Math.round(v / 5) * 5);
/** "day", "week" or "month": what a record speaks of. */
export const spanOf = c => c.day.startsWith('week:') ? 'week' : c.day.startsWith('month:') ? 'month' : 'day';
const firstDay = c => c.day.slice(c.day.indexOf(':') + 1), range = c => { const k = spanOf(c), d = fromStamp(firstDay(c)); return k === 'week' ? { start: d, end: addDays(d, 7) } : k === 'month' ? month(d) : day(d); };
export const questKey = (q, c) => { const k = c ? spanOf(c) : 'day'; return QUEST + (k === 'day' ? '' : k + '-') + q.kind; };
/** Under which date an award for it is written down. */
export const questDate = c => firstDay(c);

// MARK: what they are called

export const LOOK = { lessons: ['Lectures done', 'notebook'], hours: ['Hours done', 'hourglass'], countdown: ['Straight to the bell', 'alarm'], bells: ['Bell after bell', 'alarm'], subjects: ['Well mixed', 'brain'], early: ['Early start', 'sun'], slides: ['Slides flipped', 'exam'],
  evening: ['Evening shift', 'moon'], half: ['Half before the afternoon', 'sun'], stretch: ['In one go', 'hourglass'], sittings: ['Sitting after sitting', 'notebook'], both: ['Morning and evening', 'sun'], subject: ['Not forgotten', 'brain'], questions: ['Questions answered', 'exam'], more: ['More than before', 'medal'], read: ['A few pages', 'books'], pile: ['The pile is smaller', 'books'], same: ['On the very day', 'calendar'], self: ['Better than a year ago', 'trophy'],
  days: ['Day after day', 'calendar'], mornings: ['Early mornings', 'sun'], evenings: ['Evenings at the desk', 'moon'], best: ['One big day', 'medal'], stretches: ['Long breath', 'hourglass'], wins: ['Whole days won', 'trophy'], weekend: ['To the end of the week', 'medal'], finish: ['Lectures finished', 'notebook'] };
const time = m => Fmt.duration(m * 60), n_ = n => Fmt.num(n);
export function questTitle(q, S, c) {
  const n = n_(q.target), d = time(q.target), e = time(q.each ?? 0), two = (k, many) => q.target === 2 ? t(k) : f(many, n);
  switch (q.kind) {
    case 'lessons': return q.target === 1 ? t("Finish today's lecture") : two('Finish 2 lectures', 'Finish %@ lectures');
    case 'hours': return f('Study %@', d); case 'countdown': return f('One countdown of %@', d); case 'bells': return two('Reach the bell twice', 'Reach the bell %@ times'); case 'subjects': return two('Study 2 subjects', 'Study %@ subjects');
    case 'early': return f('%@ in the morning', d); case 'slides': return f('Study %@ slides', n); case 'evening': return f('%@ in the evening', d); case 'half': return f('%@ before %@', d, q.at + ':00'); case 'stretch': return f('%@ in one go', d);
    case 'sittings': return two('Sit down twice', 'Sit down %@ times'); case 'both': return t('Morning and evening'); case 'subject': return f('%@ of %@', d, S?.displayName(q.of, '?') ?? '?'); case 'questions': return f('%@ of questions', d);
    case 'more': return q.each ? t('More than last week') : t('More than yesterday'); case 'read': return f('Read a book for %@', d); case 'pile': return q.target === 1 ? t('One lecture off the pile') : two('Two lectures off the pile', '%@ lectures off the pile');
    case 'same': return t("Finish one of today's lectures today"); case 'self': return t({ day: 'Beat this day a year ago', week: 'Beat this week a year ago', month: 'Beat this month a year ago' }[c ? spanOf(c) : 'day']); case 'days': return f('Study on %@ days', n); case 'mornings': return two('Two early mornings', '%@ early mornings'); case 'evenings': return two('Two evenings', '%@ evenings');
    case 'best': return f('One day of %@', d); case 'stretches': return two('Two long stretches', '%@ long stretches'); case 'wins': return two('Win two whole days', 'Win %@ whole days'); case 'weekend': return f('%@ on the last two days of the week', d); case 'finish': return two('Finish 2 lectures', 'Finish %@ lectures'); default: return '';
  }
}
export function questDetail(q) {
  const e = time(q.each ?? 0); switch (q.kind) {
    case 'days': return f('%@ or more on each', e); case 'stretches': return f('%@ or more without stopping', e); case 'subjects': return q.each ? f('%@ or more of each', e) : t('20 minutes or more of each'); case 'more': return f('Then it was %@', time(q.target - 1)); case 'self': return f('Then it was %@', time(q.target - 1));
    default: return t({ lessons: 'Picked to fit the hours you have', hours: 'All subjects together', countdown: 'No stopping before the bell', bells: 'Any length counts', early: 'Between 5 and 12', slides: 'All subjects together', evening: 'After 18:00', half: 'All subjects together', stretch: 'Without stopping', sittings: '30 minutes or more each time', both: '30 minutes of each', subject: 'It has waited the longest', questions: 'Marked as questions', read: 'Any book from your library', pile: 'From the days before', same: 'While it is still fresh', mornings: '30 minutes before 10', evenings: '45 minutes after 18:00', best: 'All subjects together', wins: 'Every challenge of the day', weekend: 'All subjects together', finish: 'Any subject' }[q.kind] ?? '');
  }
}
/** Counted in minutes of study, so it is shown as a time. */
export const isTime = q => ['hours', 'early', 'evening', 'half', 'stretch', 'subject', 'questions', 'more', 'read', 'self', 'best', 'weekend'].includes(q.kind);

// MARK: which ones a day or a week gets

/** The same number on both devices, and no two days alike. */
export function luck(seed, i) { let x = (Math.imul(seed, 7919) + Math.imul(i + 1, 104729)) | 0; x ^= x >>> 15; x = Math.imul(x, 0x2c1b3c6d); x ^= x >>> 12; x = Math.imul(x, 0x297a2d39); x ^= x >>> 15; return x >>> 0; }
const DAILY = [
  (c, k) => c.hours >= 1 && { kind: 'countdown', target: Math.min([45, 60, 90, 60, 120][k % 5], c.hours < 1.5 ? 25 : c.hours < 3 ? 45 : c.hours < 5 ? 90 : 120) },
  (c, k) => ({ kind: 'bells', target: c.hours >= 5 ? 3 + k % 2 : 2 }),
  (c, k) => c.subjects >= 2 && c.hours >= 2 && { kind: 'subjects', target: c.hours >= 4 ? Math.min(3, c.subjects) : 2 },
  (c, k) => c.hour < 10 && { kind: 'early', target: c.hours >= 5 ? [45, 60, 90][k % 3] : 30 },
  (c, k) => c.pages > 0 && { kind: 'slides', target: clamp(five(c.pages * [1, 1.1, 1.2][k % 3]), 10, 120) },
  (c, k) => c.hour < 20 && c.hours >= 2 && { kind: 'evening', target: c.hours >= 5 ? [45, 60, 90][k % 3] : 30 },
  (c, k) => c.hour < 12 && c.hours >= 3 && { kind: 'half', target: five(c.hours * 30), at: 15 + k % 3 },
  (c, k) => c.hours >= 1.5 && { kind: 'stretch', target: c.hours >= 5 ? [50, 60, 75, 90][k % 4] : [30, 40, 45][k % 3] },
  (c, k) => c.hours >= 2 && { kind: 'sittings', target: c.hours >= 5 ? 4 : c.hours >= 3 ? 3 : 2 },
  (c, k) => c.hour < 10 && c.hours >= 2 && { kind: 'both', target: 2 },
  (c, k) => c.left && c.hours >= 1.5 && { kind: 'subject', target: c.hours >= 5 ? [45, 60, 90][k % 3] : 30, of: c.left },
  (c, k) => c.asked && { kind: 'questions', target: c.hours >= 5 ? [30, 45, 60][k % 3] : 20 },
  (c, k) => c.before >= 60 && c.before <= c.hours * 70 && { kind: 'more', target: c.before + 1 },
  (c, k) => c.book && { kind: 'read', target: [10, 15, 20][k % 3] },
  (c, k) => c.pile > c.lessons && c.hours >= 2 && { kind: 'pile', target: c.pile > 6 && c.hours >= 6 ? 2 : 1 },
  (c, k) => c.given > 0 && c.hours >= 2 && { kind: 'same', target: 1 },
];
const WEEKLY = [
  (c, k) => ({ kind: 'days', target: 5 + k % 2, each: c.hours >= 25 ? 120 : 60 }),
  (c, k) => ({ kind: 'bells', target: clamp(Math.round(c.hours / 2.5), 3, 24) }),
  (c, k) => c.pile > 2 && { kind: 'finish', target: clamp(Math.round(c.hours / 4), 2, Math.min(12, c.pile)) },
  (c, k) => ({ kind: 'mornings', target: 2 + k % 3 }),
  (c, k) => ({ kind: 'evenings', target: 2 + k % 3 }),
  (c, k) => c.subjects >= 3 && { kind: 'subjects', target: Math.min(3 + k % 3, c.subjects), each: 60 },
  (c, k) => ({ kind: 'best', target: clamp(Math.round(c.hours / 7 * 1.5), 1, 10) * 60 }),
  (c, k) => ({ kind: 'stretches', target: c.hours >= 25 ? 4 + k % 3 : 2, each: [60, 75, 90][k % 3] }),
  (c, k) => c.pages > 0 && { kind: 'slides', target: clamp(five(c.pages * 1.1), 30, 600) },
  (c, k) => ({ kind: 'wins', target: 2 + k % 2 }),
  (c, k) => c.before >= 300 && c.before <= c.hours * 72 && { kind: 'more', target: c.before + 1, each: 7 },
  (c, k) => ({ kind: 'weekend', target: five(c.hours * 60 * 2 / 7) }),
  (c, k) => c.left && { kind: 'subject', target: c.hours >= 25 ? 180 : 90, of: c.left },
  (c, k) => c.asked && { kind: 'questions', target: c.hours >= 25 ? 120 : 60 },
  (c, k) => c.book && { kind: 'read', target: 60 },
];
const drawn = (pool, c, seed, not) => pool.map((make, i) => [luck(seed, i), make(c, luck(seed, i + 100) >>> 3)]).filter(x => x[1] && !not.has(x[1].kind)).sort((a, b) => a[0] - b[0]).map(x => x[1]);
/** `c`: how things stand; `lately`: the kinds of the last two days; `old`: what was handed out this morning already. */
export function pickQuests(c, lately = [], old = null) {
  const out = []; if (c.lessons > 0) out.push({ kind: 'lessons', target: c.lessons }); out.push({ kind: 'hours', target: Math.max(30, Math.round(c.hours * 60)) });
  const kept = (old ?? []).filter(q => q.kind !== 'lessons' && q.kind !== 'hours'), want = c.hours < 2 ? 2 : 3; if (kept.length) return [...out, ...kept];
  const fresh = drawn(DAILY, c, c.day, new Set(lately)), rest = drawn(DAILY, c, c.day, new Set(fresh.map(q => q.kind))); return [...out, ...[...fresh, ...rest].slice(0, want)];
}
export const pickWeek = (c, have, n) => drawn(WEEKLY, c, c.day, new Set(have.map(q => q.kind))).slice(0, n);

const more = {
  // MARK: how much a day has to have

  /** A day with lectures in the timetable. */
  isClassDay(at = clock.now()) { const d = stamp(at); return this.lessons.some(p => p.day === d && p.scheduled && counts(p)); },
  /** The least he wants to study on that day: less when there are lectures. */
  leastHours(at = clock.now()) { return this.isClassDay(at) ? this.settings.classDayHours ?? 3 : this.settings.dailyGoalHours ?? 6; },

  // MARK: where he stands

  /** What earns an award, hour by hour. */
  earnedHours() { return this.once('earnedHours', () => this.hourSeconds(earns)); },
  earnedMinutes(r, from = 0, to = 24) { let n = 0; for (const [h, v] of this.earnedHours()) if (inside(r, h) && hour(h) >= from && hour(h) < to) n += v; return n / 60; },
  /** Without stopping: what follows on without a gap is one stretch. In minutes, each on the day it began. */
  stretchesIn(r) { const l = []; for (const s of this.sessions) { if (s._e < r.start || s._s >= r.end || s.source === 'manual' || s.withered || !earns(s)) continue; if (s.source === 'forest') l.push([s._s, s._s + s.activeSeconds * 1000]); else l.push(...spans(s)); } l.sort((a, b) => a[0] - b[0]); const out = []; for (const [a, b] of l) { const o = out.at(-1); if (o && a - o[1] <= SEAM) o[1] = Math.max(o[1], b); else out.push([a, b]); } return out.filter(x => inside(r, x[0])).map(x => (x[1] - x[0]) / 60e3); },
  questProgress(q, c, now = clock.now()) {
    const r = range(c), l = () => this.sessions.filter(s => earns(s) && inside(r, s._s)), days = () => { const m = new Map(); for (const [h, v] of this.earnedHours()) if (inside(r, h)) { const d = dayOf(h); m.set(d, (m.get(d) ?? 0) + v / 60); } return [...m.values()]; }, some = (from, to, least) => { let n = 0; for (let d = r.start; d < r.end; d = addDays(d, 1)) if (this.earnedMinutes(day(d), from, to) >= least) n++; return n; }, done = is => this.lessons.filter(p => counts(p) && p.doneAt && inside(r, ms(p.doneAt)) && is(p)).length;
    switch (q.kind) {
      case 'lessons': { const x = c.lessonIDs.map(i => this.lesson(i)).filter(p => p && counts(p)); return x.every(isDone) ? q.target : x.filter(isDone).length; }
      case 'hours': case 'self': case 'more': return this.earnedMinutes(r); case 'early': return this.earnedMinutes(r, 5, 12); case 'evening': return this.earnedMinutes(r, 18); case 'half': return this.earnedMinutes(r, 0, q.at);
      case 'countdown': return this.sessions.some(s => inside(r, s._e) && (finishedLength(s) ?? 0) >= q.target * 60) ? q.target : 0; case 'bells': return new Set(this.sessions.filter(s => finishedCountdown(s) && inside(r, s._e)).map(sittingID)).size;
      case 'subjects': { const m = new Map(); for (const s of l()) if (s.subjectID !== GENERAL) m.set(s.subjectID, (m.get(s.subjectID) ?? 0) + s.activeSeconds); return [...m.values()].filter(x => x >= (q.each ?? 20) * 60).length; }
      case 'slides': return sum(l(), s => Math.max(slides(s), s.pagesDone ?? 0)); case 'subject': return sum(l().filter(s => s.subjectID === q.of), s => s.activeSeconds) / 60; case 'questions': return sum(l().filter(isQuestions), s => s.activeSeconds) / 60;
      case 'stretch': return max(this.stretchesIn(r)); case 'stretches': return this.stretchesIn(r).filter(x => x >= q.each).length; case 'sittings': { const m = new Map(); for (const s of l()) m.set(sittingID(s), (m.get(sittingID(s)) ?? 0) + s.activeSeconds); return [...m.values()].filter(x => x >= 1800).length; }
      case 'both': return (this.earnedMinutes(r, 5, 12) >= 30 ? 1 : 0) + (this.earnedMinutes(r, 18) >= 30 ? 1 : 0); case 'read': return sum(this.readings.filter(x => inside(r, ms(x.startedAt))), x => x.seconds) / 60;
      case 'pile': { const d = stamp(r.start); return done(p => p.day && p.day < d); } case 'same': return done(p => p.day && p.day === stamp(ms(p.doneAt))); case 'finish': return done(() => true);
      case 'days': return days().filter(x => x >= q.each).length; case 'best': return max(days()); case 'mornings': return some(5, 10, 30); case 'evenings': return some(18, 24, 45); case 'weekend': return this.earnedMinutes({ start: addDays(r.end, -2), end: r.end });
      case 'wins': return this.achievements.filter(a => a.key === 'quest-day' && inside(r, fromStamp(a.detail) ?? NaN)).length; default: return 0;
    }
  },
  questDone(q, c, now = clock.now()) { return this.hasAward(questKey(q, c), questDate(c)) || this.questProgress(q, c, now) >= q.target; },

  // MARK: how things stand when they are handed out

  /** `at`: the day; `span`: how many days a slide count speaks of. */
  standing(now, hours, span) {
    const today = dayOf(now), r = { start: addDays(today, -28), end: today }, recent = this.sessions.filter(s => earns(s) && inside(r, s._s)), days = new Set(recent.filter(s => slides(s) || s.pagesDone).map(s => dayOf(s._s))).size, d = stamp(today), last = new Map(); for (const s of this.sessions) if (s.subjectID !== GENERAL) last.set(s.subjectID, Math.max(last.get(s.subjectID) ?? 0, s._s));
    const mine = this.lessons.filter(p => p.committeeID === this.currentCommitteeID && this.currentCommitteeID && counts(p)), waiting = this.activeSubjects.filter(s => (last.has(s.id) ? daysBetween(last.get(s.id), today) >= 3 : false) && (mine.some(p => p.subjectID === s.id && !isDone(p)) || daysBetween(last.get(s.id), today) <= 60)).sort((a, b) => last.get(a.id) - last.get(b.id) || (a.id < b.id ? -1 : 1));
    return { day: dayNumber(now), hour: hour(now), hours, subjects: this.activeSubjects.length, pages: days ? sum(recent, s => Math.max(slides(s), s.pagesDone ?? 0)) / days * span : 0, left: waiting[0]?.id ?? null, asked: recent.some(isQuestions), book: this.books.some(b => !b.done && b.gone !== true && this.readings.some(x => x.book === b.id)), pile: mine.filter(p => !isDone(p) && (!p.day || p.day < d)).length, given: mine.filter(p => !isDone(p) && p.day === d).length, lessons: 0, before: 0 };
  },
  dayStanding(now, hours, lessons) { const y = addDays(dayOf(now), -1); return { ...this.standing(now, hours, 1), lessons, before: Math.floor(this.earnedMinutes(day(y))) }; },
  /** The kinds of the last two days: they get a rest. */
  latelyAsked(now) { const l = [stamp(addDays(dayOf(now), -1)), stamp(addDays(dayOf(now), -2))]; return this.dailyChallenges.filter(c => l.includes(c.day)).flatMap(c => (c.quests ?? []).map(q => q.kind)); },

  // MARK: the week

  weekKey(now = clock.now()) { return 'week:' + stamp(week(now).start); }, monthKey(now = clock.now()) { return 'month:' + stamp(month(now).start); },
  span(key) { return this.dailyChallenges.find(c => c.day === key) ?? null; },
  /** This week's, once he has said his hours. */
  weekChallenge(now = clock.now()) { return this.span(this.weekKey(now)); },
  weekGoal(now = clock.now()) { return this.weekChallenge(now)?.hours ?? this.settings.weeklyGoalHours ?? 30; },
  putChallenge(c) { this.dailyChallenges = [...this.dailyChallenges.filter(x => x.day !== c.day), c].slice(-4000); this.save(); this.evaluate(!this.quietly); return c; },
  weekStanding(now, hours) { const w = week(now); return { ...this.standing(w.start, hours, 5), day: dayNumber(w.start), before: Math.floor(this.earnedMinutes(week(addDays(w.start, -7)))) }; },
  /** His hours for this week. Said once, they stand until the week is over. */
  fixWeek(hours, now = clock.now()) { const old = this.weekChallenge(now); if (old?.hours > 0) return old; const h = clamp(Math.round(hours), 5, 100), kept = old?.quests ?? []; return this.putChallenge({ day: this.weekKey(now), lessonIDs: [], hours: h, createdAt: iso(now), quests: [...pickWeek(this.weekStanding(now, h), kept, 5), ...kept] }); },
  canAskMore(now = clock.now()) { const c = this.weekChallenge(now); return !!c?.hours && pickWeek(this.weekStanding(now, c.hours), c.quests, 1).length > 0; },
  /** One more for this week. */
  oneMore(now = clock.now()) { const c = this.weekChallenge(now); if (!c?.hours) return c; const [q] = pickWeek(this.weekStanding(now, c.hours), c.quests, 1); return q ? this.putChallenge({ ...c, createdAt: iso(now), quests: [...c.quests, q] }) : c; },

  // MARK: himself, a year ago

  /** The same day, week and month of last year, and now. In minutes. */
  yearAgo(now = clock.now()) {
    const d = new Date(dayOf(now)), back = +new Date(d.getFullYear() - 1, d.getMonth(), Math.min(d.getDate(), new Date(d.getFullYear() - 1, d.getMonth() + 1, 0).getDate())), all = r => Math.floor(this.earnedMinutes(r));
    const l = [['day', day(back), day(now), stamp(now)], ['week', week(addDays(week(now).start, -364)), week(now), this.weekKey(now)], ['month', month(back), month(now), this.monthKey(now)]];
    return l.map(([span, then, today, key]) => { const c = this.span(key), q = c?.quests?.find(x => x.kind === 'self') ?? null; return { span, from: then.start, then: all(then), now: Math.floor(this.earnedMinutes(today)), taken: !!q, won: !!q && this.questDone(q, c, now), over: today.end }; });
  },
  /** He takes it on: it joins the challenges of the day, the week or the month. */
  takeOn(span, now = clock.now()) {
    const x = this.yearAgo(now).find(y => y.span === span); if (!x || x.taken || x.then < 10) return null; const q = { kind: 'self', target: x.then + 1 }, key = span === 'day' ? stamp(now) : span === 'week' ? this.weekKey(now) : this.monthKey(now), c = this.span(key) ?? (span === 'day' ? this.makeChallenge(this.leastHours(now), now) : { day: key, lessonIDs: [], hours: 0, createdAt: iso(now), quests: [] });
    return this.putChallenge({ ...c, createdAt: iso(Math.max(now, ms(c.createdAt) + 1000)), quests: [...(c.quests ?? []), q] });
  },
  /** Weeks and months: what was won is written down once. */
  spansWon(now, unlock) { for (const c of this.dailyChallenges) { if (spanOf(c) === 'day' || !inside(range(c), now)) continue; for (const q of c.quests ?? []) if (this.questProgress(q, c, now) >= q.target) unlock(questKey(q, c), questDate(c)); } },
};
const isQuestions = s => String(s.method ?? '').split(',').some(x => /^(questions|أسئلة)$/i.test(x.trim()));
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));

// What the cards on the desktop are told, and what a touch on them does. The iPad's widgets on the Home Screen say the same (SlidePace/Engine/WidgetSync.swift).
import { t, f, Fmt, at, prayerName } from './core.js'; import { isArabic } from '../model/lang.js'; import { color, part } from '../model/records.js'; import { questTitle, isTime } from '../model/quests.js'; import { focusOf, planOf } from '../model/pomodoro.js';
import { LONG, dayPlan, longOf } from '../model/roads.js'; import { addDays, dayOf, stamp } from '../model/time.js';

/** The cards there are, how many fields each is wide, and its name. */
export const CARDS = [['start', 2, 'Start studying'], ['today', 1, 'Today'], ['coffee', 1, 'Coffee'], ['quests', 2, "Today's challenges"], ['exam', 1, 'Exam'], ['prayer', 1, 'Next prayer']];
export const DESK = { on: false, cards: ['start', 'today', 'coffee', 'quests'], size: 1 };
const ART = { lessons: 'notebook', hours: 'hourglass', countdown: 'alarm', bells: 'alarm', subjects: 'brain', early: 'sun', slides: 'exam', evening: 'moon', half: 'sun', stretch: 'hourglass', sittings: 'notebook', both: 'sun', subject: 'brain', questions: 'exam', more: 'medal', read: 'books', pile: 'books', same: 'calendar', self: 'trophy', days: 'calendar', mornings: 'sun', evenings: 'moon', best: 'medal', stretches: 'hourglass', wins: 'trophy', weekend: 'medal', finish: 'notebook' };
const open = p => p && !p.dropped && !p.cancelled;

/** The day's lectures and what piled up; without a timetable, those of today's challenge. */
export function dueOf(app) {
  const S = app.store, d = stamp(app.now), l = app.settings.scheduleOn ? [...S.lecturesOn(d).filter(open), ...S.piles(d).flatMap(p => p.lessons)] : [];
  return l.length ? l.slice(0, 8) : (S.challenge(app.now)?.lessonIDs ?? []).map(i => S.lesson(i)).filter(open);
}
const dayWord = n => !isArabic() ? (n === 1 ? 'day' : 'days') : n === 2 ? 'يومين' : n % 100 >= 3 && n % 100 <= 10 ? 'أيام' : 'يوم';
const standing = (q, v) => q.kind === 'self' ? f('%@ left', Fmt.duration(Math.max(1, q.target - v) * 60)) : isTime(q) ? f('%@ of %@', Fmt.duration(v * 60), Fmt.duration(q.target * 60)) : q.kind === 'countdown' ? '' : f('%@ of %@', Fmt.num(Math.min(Math.floor(v), q.target)), Fmt.num(q.target));
/** The next call he can still study until. */
const callOf = app => { const early = app.settings.prayerEarly * 60e3, l = app.calls(6).filter(c => c.at - early - app.now > 60e3); return l.find(c => c.at - early - app.now >= 600e3) ?? l[0]; };

/** Everything the cards show. Their clocks move by themselves: only moments are handed over. */
export function deskOf(app) {
  const S = app.store, set = { ...DESK, ...app.settings.desk }, x = app.theme, r = document.documentElement, c = S.challenge(app.now), now = app.now, com = S.currentCommittee, days = com ? S.daysToExam(com, now) : null, plan = com ? S.lessons.filter(p => p.committeeID === com.id && open(p)) : [];
  const j = longOf(app.settings.longPick) ?? LONG[0], i = S.longAt(j.id).stage % j.stages.length, call = callOf(app), due = dueOf(app), today = dayOf(now), last = S.coffee.filter(k => k.delta > 0 && dayOf(new Date(k.date)) === today).at(-1);
  return {
    look: { lang: r.lang, dir: r.dir, light: x.scheme === 'light', card: x.card, accent: x.accent, on: r.style.getPropertyValue('--on'), heat: r.style.getPropertyValue('--heat'), pixel: app.pixel }, cards: CARDS.filter(k => set.cards.includes(k[0])).map(k => k[0]), size: set.size,
    seconds: Math.floor(S.todaySeconds(null, now) / 60) * 60, goal: S.leastHours(now) * 3600, streak: S.streak(now), cups: S.cups(now), week: Array.from({ length: 7 }, (_, k) => S.cups(addDays(today, k - 6))), last: last ? at(+new Date(last.date)) : '',
    quests: (c?.quests ?? []).map(q => { const v = S.questProgress(q, c, now), done = S.questDone(q, c, now); return { id: q.kind + (q.of ?? ''), title: questTitle(q, S, c), of: done ? '' : standing(q, v), share: done ? 1 : Math.min(1, Math.max(0, v / Math.max(1, q.target))), done, art: ART[q.kind] ?? 'target' }; }),
    lessons: due.slice(0, 3).map(p => ({ id: p.id, name: p.name, color: color(S.subject(p.subjectID)?.colorIndex ?? 0), done: !!p.doneAt })), next: due.find(p => !p.doneAt)?.name ?? '',
    exam: com ? { name: com.name, days, done: plan.filter(p => p.doneAt).length, all: plan.length } : null, call: call ? { name: prayerName(call), at: call.at } : null, journey: { name: isArabic() ? j.ar : j.en, stage: i + 1, of: j.stages.length, picture: j.stages[i].id.replace('.', '') }, run: runOf(app),
    words: { pomodoro: t('Pomodoro'), next: t('Next lecture'), until: call ? f('Until %@', prayerName(call)) : '', journey: t('A long journey'), stage: f('Stage %@ of %@', Fmt.num(i + 1), Fmt.num(j.stages.length)), watch: t('Stopwatch'), start: t('Start studying'), today: t('Today'), of: f('of %@', Fmt.duration(S.leastHours(now) * 3600)), reached: t('Goal reached'), time: Fmt.duration(Math.floor(S.todaySeconds(null, now) / 60) * 60),
      coffee: t('Coffee'), cups: t('Coffee today'), last: last ? f('Last one at %@', at(+new Date(last.date))) : t('Tap for a cup'), less: t('One less'), quests: t("Today's challenges"), won: t('All of them won'), free: t('The day is yours.'), exam: t('Exam'), day: dayWord(days), examToday: t('The exam is today'), noExam: t('No exam date yet'), lectures: f('%@ of %@ lectures', Fmt.num(plan.filter(p => p.doneAt).length), Fmt.num(plan.length)),
      prayer: t('Next prayer'), study: t('Study until then'), pause: t('Pause'), resume: t('Go on'), paused: t('Paused'), rest: t('Break'), open: t('Open Trace'), hide: t('Hide the cards'), choose: t('Choose the cards') }
  };
}
/** The session that is on: its clock, and where it is. */
function runOf(app) {
  const s = app.session, e = s?.engine; if (!s || s.banked || e.complete && !s.rest) return null; const now = Date.now(), up = !s.rest && (e.stopwatch || e.past || e.over), o = { title: s.reading?.title ?? (s.current?.name || (app.store.displayName(e.subject.id, e.subject.name))), color: color(app.store.subject(e.subject.id)?.colorIndex ?? e.subject.colorIndex ?? 0), rest: !!s.rest, paused: !!e.paused && !s.rest, place: s.pomodoro ? f(...roundOf(s)) : '' };
  if (o.paused || s.rest?.over) return { ...o, paused: true, text: s.rest ? Fmt.clock(0) : e.text }; if (s.rest) return { ...o, to: Math.round((now + s.restLeft * 1000) / 1000) }; return up ? { ...o, from: Math.round((now - (e.stopwatch ? e.active : e.overtime) * 1000) / 1000) } : { ...o, to: Math.round((now + e.remaining * 1000) / 1000) };
}
const roundOf = s => { const n = s.round + (s.rest ? 1 : 0), all = s.pomodoro.rounds; return all > 0 ? ['Round %@ of %@', Fmt.num(n), Fmt.num(all)] : ['Round %@', Fmt.num(n)]; };

/** What was touched on a card, in the taskbar's list or in the tray: "pomodoro:90", "coffee", "lesson:<id>". */
export function deskDo(app, what) {
  const [w, x] = String(what).split(/:(.*)/s), S = app.store, P = app.settings, minutes = Math.min(180, Math.max(5, +x || 90)), general = S.general();
  if (w === 'coffee') { S.addCoffee(); return; } if (w === 'uncoffee') { S.addCoffee(undefined, -1); return; } if (w === 'lesson') { const p = S.lesson(x); if (p) S.setLessonDone(p.id, !p.doneAt); return; }
  if (w === 'toggle') return app.do('toggle'); if (w === 'hide') { app.set('desk', { ...DESK, ...P.desk, on: false }); return app.push(); } if (w === 'choose') { app.go('settings', 'laptop'); return; }
  if (app.session || !BEGIN.includes(w)) return; const begin = o => app.begin({ subject: general, mode: 'countdown', ways: [], ...o }), pomodoro = (o = {}) => begin({ countdown: minutes * 60, pomodoro: planOf(P, minutes), ...o });
  if (w === 'pomodoro') return pomodoro(); if (w === 'countdown') return begin({ countdown: minutes * 60 }); if (w === 'stopwatch') return begin({ mode: 'stopwatch' });
  if (w === 'lecture') { const p = dueOf(app).find(y => !y.doneAt), s = p && S.subject(p.subjectID); return s ? pomodoro({ subject: s, parts: [part(p.name, p)], pages: p.pages ?? null }) : pomodoro(); }
  if (w === 'prayer') { const c = callOf(app); return c ? begin({ until: c.at - P.prayerEarly * 60e3, prayer: { id: c.id, friday: c.friday, at: c.at, early: P.prayerEarly } }) : pomodoro(); }
  const plan = dayPlan(P.longHours, (longOf(P.longPick) ?? LONG[0]).id, S.longAt((longOf(P.longPick) ?? LONG[0]).id).stage, P.longRest); begin({ countdown: focusOf(plan, 1), pomodoro: plan });
}
export const BEGIN = ['pomodoro', 'countdown', 'lecture', 'prayer', 'journey', 'stopwatch'];

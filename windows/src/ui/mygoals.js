// His goals as they stand at this minute, for every page and for the clock of the program. The rules are in model/goals.js and model/goalplan.js.
import { t, f, Fmt } from './core.js'; import { isDone } from '../model/records.js'; import { ms, stamp } from '../model/time.js'; import { isArabic } from '../model/lang.js'; import { goalsOf, weekGoals, amountText, moneyText } from '../model/goals.js';

/** What his studying says to the goals: the exams, the hours and lectures of every day, his subjects and the hours his lectures take. */
export function factsOf(app) {
  const S = app.store, s = app.settings, days = new Map(), at = (ms, id) => { const day = stamp(ms), k = day + id; let x = days.get(k); if (!x) days.set(k, x = { day, subject: id, hours: 0, lectures: 0 }); return x; }; for (const [h, o] of S.hours) for (const [id, v] of o) at(h, id).hours += v / 3600; for (const p of S.lessons) if (isDone(p) && !p.dropped) at(ms(p.doneAt), p.subjectID).lectures++;
  return { exams: S.committees.filter(c => c.examDate).map(c => ({ id: c.id, name: c.name, day: stamp(ms(c.examDate)) })), study: [...days.values()], subjects: S.activeSubjects.map(x => ({ id: x.id, name: x.name })), studyHours: () => s.dailyGoalHours, lecture: s.defaultLessonHours, weekStart: s.weekStart };
}
export function goalsNow(app) {
  const S = app.store, day = stamp(app.now), s = app.settings, k = `${day} ${s.dailyGoalHours} ${s.defaultLessonHours} ${s.weekStart}`, facts = S.once('goalfacts' + k, () => factsOf(app)); return { G: S.once('goals' + k, () => goalsOf(S.goalEvents, day, facts)), day, facts, k };
}
/** What the week asks of each goal, and what is done of it. */
export const weekNow = app => { const { G, facts, k } = goalsNow(app); return app.store.once('goalweek' + k, () => weekGoals(app.store.goalEvents, G, facts)); };
/** The goals that stand on today: what is still asked, and what is done already. */
export const daysGoals = G => [...G.on.filter(g => g.state !== 'exam' && (g.wants > 0 || g.today > 0)), ...G.done.filter(g => g.today > 0 && g.doneOn === G.today)];
/** In the evening, once: what today still asks. Nothing if nothing is left. */
export function eveningCall(app, now = app.now) {
  const s = app.settings, d = new Date(now), day = stamp(now); if (!s.goalCall || s.goalCalled === day || d.getHours() * 60 + d.getMinutes() < s.goalCallAt) return null; const l = daysGoals(goalsNow(app).G).filter(g => g.wants > 0); if (!l.length) return null;
  const part = g => g.unit === 'weekly' || g.unit === 'done' ? g.name : `${g.name} (${g.unit === 'money' ? moneyText(g.wants) : amountText(g.unit, g.wants)})`; return { title: f('%@ {goal is|goals are} left for today', Fmt.num(l.length)), body: l.slice(0, 3).map(part).join(isArabic() ? '، ' : ', ') + (l.length > 3 ? ' ' + f('and %@ more', Fmt.num(l.length - 3)) : '') };
}

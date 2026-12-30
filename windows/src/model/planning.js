// Plans and what comes of them: committees, lectures, forecasts, the day's challenges, coffee, achievements. The same rules as on the iPad.
import { clock, ms, iso, dayOf, hour, addDays, day, week, stamp, fromStamp, inside, daysBetween, dayNumber, uuid } from './time.js';
import { sum, has, same, low, slides, shares, share, fileNames, earns, stoppedEarly, finishedCountdown, finishedLength, sittingID, isDone, spread, clean, GENERAL } from './records.js';
import { t, f, line, Fmt } from './lang.js';
import { awards as AWARDS, kingdom as KINGDOM, feats as FEATS } from '../shared.js';
import { Store } from './store.js'; import './marks.js';

const REPEAT = new Set(['daily-challenge', 'weekly-challenge', 'lesson-done', 'committee-done', 'quest-day']), QUEST = 'quest:', SEASON = +new Date(2026, 11, 25);
const counts = p => !p.dropped && !p.cancelled, after = (d, n) => addDays(d, n), max = l => l.length ? Math.max(...l) : 0;

// MARK: the day's challenges

export const questLook = { lessons: ['Lectures done', 'notebook'], hours: ['Hours done', 'hourglass'], countdown: ['Straight to the bell', 'alarm'], bells: ['Bell after bell', 'alarm'], subjects: ['Well mixed', 'brain'], early: ['Early start', 'sun'], slides: ['Slides flipped', 'exam'] };
export function questTitle(q) {
  const n = Fmt.num(q.target), d = Fmt.duration(q.target * 60);
  return { lessons: () => q.target === 1 ? t("Finish today's lecture") : q.target === 2 ? t('Finish 2 lectures') : f('Finish %@ lectures', n), hours: () => f('Study %@', d), countdown: () => f('One countdown of %@', d), bells: () => q.target === 2 ? t('Reach the bell twice') : f('Reach the bell %@ times', n), subjects: () => q.target === 2 ? t('Study 2 subjects') : f('Study %@ subjects', n), early: () => f('%@ in the morning', d), slides: () => f('Flip %@ slides', n) }[q.kind]?.() ?? '';
}
export const questDetail = q => t({ lessons: 'Picked to fit the hours you have', hours: 'All subjects together', countdown: 'No stopping before the bell', bells: 'Any length counts', subjects: '20 minutes or more of each', early: 'Between 5 and 12', slides: 'With the slide timer' }[q.kind] ?? '');
/** The same day always gives the same ones; `old` keeps those already handed out. */
export function pickQuests({ day, hour, hours, lessons, subjects, slides, old = null }) {
  const out = []; if (lessons > 0) out.push({ kind: 'lessons', target: lessons }); out.push({ kind: 'hours', target: Math.max(30, Math.round(hours * 60)) });
  const c = old?.find(q => q.kind === 'countdown'), length = [60, 90, 45, 60, 120, 60, 90][day % 7]; out.push(c ?? { kind: 'countdown', target: hours < 1.5 ? 25 : hours < 3 ? Math.min(45, length) : hours < 5 ? Math.min(90, length) : length });
  const pool = [{ kind: 'bells', target: 2 }]; if (subjects >= 2) pool.push({ kind: 'subjects', target: hours >= 4 ? Math.min(3, subjects) : 2 }); if (hour < 10) pool.push({ kind: 'early', target: 30 }); if (slides) pool.push({ kind: 'slides', target: hours >= 5 ? 40 : 20 });
  out.push(old?.find(q => !['lessons', 'hours', 'countdown'].includes(q.kind)) ?? pool[day % pool.length]); return out;
}

const more = {
  // MARK: committees

  get currentCommittee() { return this.committee(this.currentCommitteeID); },
  committee(id) { return id ? this.committees.find(c => c.id === id) ?? null : null; },
  addCommittee(name, examDate = null, current = true) { const c = clean({ id: uuid(), name: name.trim() || f('Committee %d', this.committees.length + 1), createdAt: iso(clock.now()), examDate }); this.committees.push(c); this.write([{ committee: c }]); this.save(); if (current || !this.currentCommitteeID) this.setCurrentCommittee(c.id); return c; },
  updateCommittee(id, patch) { const p = { ...patch }; if ('name' in p && !p.name?.trim()) delete p.name; return this.edit('committee', id, p); },
  setCurrentCommittee(id) { if (!this.committees.some(c => c.id === id) || id === this.currentCommitteeID) return; this.currentCommitteeID = id; const e = { at: Math.round(clock.now()) / 1000, current: id }; this.edits.set('current', e); this.write([{ edit: e }]); this.save(); },
  daysToExam(c = this.currentCommittee, now = clock.now()) { return c?.examDate ? daysBetween(now, ms(c.examDate)) : null; },

  // MARK: lectures

  lesson(id) { return this.lessons.find(p => p.id === id) ?? null; },
  /** In the order of the timetable, then as they were added. */
  planned(subjectID, committeeID = this.currentCommitteeID) { return !committeeID ? [] : this.lessons.filter(p => p.subjectID === subjectID && p.committeeID === committeeID && counts(p)).map((p, i) => [p, i]).sort(([a, i], [b, j]) => cmp(a.day ?? '', b.day ?? '') || cmp(a.start ?? '', b.start ?? '') || i - j).map(x => x[0]); },
  addLesson(subjectID, name, pages = null, committeeID = this.currentCommitteeID, o = {}) {
    const n = name.trim(); if (!n || !committeeID) return null; const have = this.planned(subjectID, committeeID).find(p => same(p.name, n)); if (have) return have;
    const p = clean({ id: uuid(), subjectID, committeeID, name: n, pages: pages > 0 ? pages : null, createdAt: iso(clock.now()), dropped: false, online: false, cancelled: false, scheduled: false, revisedAt: [], ...o }); this.lessons.push(p); this.write([{ lesson: p }]); this.save(); return p;
  },
  updateLesson(id, patch) { const old = this.lesson(id); if (!old) return null; const p = { ...patch }; if ('name' in p && !p.name?.trim()) delete p.name; const was = isDone(old), n = this.edit('lesson', id, p); if (!was && isDone(n)) this.evaluate(!this.quietly, true); return n; },
  setLessonDone(id, done, at = clock.now()) { const p = this.lesson(id); if (!p || isDone(p) === done) return; this.updateLesson(id, { doneAt: done ? iso(at) : null }); },
  dropLesson(id) { this.updateLesson(id, { dropped: true }); },
  completeLesson(name, subjectID, pages = null, at = clock.now()) { if (!this.currentCommitteeID || !name.trim()) return; const p = this.addLesson(subjectID, name, this.knownPages(name, subjectID) ?? pages); if (p) this.setLessonDone(p.id, true, at); },
  matches(s, p) { return s.subjectID === p.subjectID && fileNames(s).some(n => same(n, p.name)) && (!s.committeeID || s.committeeID === p.committeeID); },
  studiedSeconds(p) { return sum(this.sessions, s => s.subjectID === p.subjectID && (!s.committeeID || s.committeeID === p.committeeID) ? share(s, p.name)?.seconds ?? 0 : 0); },
  /** What a lecture really cost. */
  cost(p) { const l = this.sessions.filter(s => this.matches(s, p)), pages = sum(l, s => !s.parts ? s.pagesDone ?? 0 : share(s, p.name)?.pages ?? 0); return { seconds: sum(l, s => share(s, p.name)?.seconds ?? 0), pages: p.pages ?? (pages > 0 ? pages : null), sessions: l.length }; },
  averageLesson(subjectID) { const l = this.lessons.filter(p => p.subjectID === subjectID && isDone(p) && !p.dropped).map(p => this.studiedSeconds(p)).filter(x => x > 600); return l.length >= 2 ? sum(l) / l.length : null; },
  estimate(p) {
    return this.once('estimate' + p.id, () => { const studied = this.studiedSeconds(p), rate = p.pages ? this.secondsPerPage(p.subjectID, p.name) : null, avg = rate ? null : this.averageLesson(p.subjectID), total = rate ? rate * p.pages : avg ?? Math.max(0.25, this.settings.defaultLessonHours ?? 2) * 3600, remaining = Math.max(0, total - studied);
      return { studied, total, remaining, basis: rate ? 'pages' : avg ? 'lessons' : 'standard', almost: remaining < 300, left: remaining < 300 ? t('almost done, tick it when finished') : f('about %@ left', Fmt.duration(remaining)) }; });
  },
  /** "I studied this", with time studied away from the clock. */
  finishLesson(id, pages = null, extra = 0, now = clock.now()) {
    let p = this.lesson(id); if (!p) return; const before = this.studiedSeconds(p), s = this.subject(p.subjectID), n = pages > 0 ? pages : p.pages ?? null;
    if (extra >= 60 && s) this.addSessions([clean({ id: uuid(), subjectID: s.id, subjectName: s.name, fileName: p.name, startedAt: iso(now - extra * 1000), endedAt: iso(now), activeSeconds: extra, laps: [], targetSeconds: s.secondsPerSlide, mode: 'stopwatch', pagesPlanned: n, pagesDone: before < 60 ? n : null, note: '', source: 'manual', withered: false, committeeID: p.committeeID })]);
    this.updateLesson(id, { ...(pages > 0 ? { pages } : {}), ...(isDone(p) ? { revisedAt: [...(p.revisedAt ?? []), iso(now)] } : { doneAt: iso(now) }) });
  },

  // MARK: day by day

  /** The subjects of now, the one with the most lectures in this committee first, then the one with the most hours. */
  get bySize() { return this.once('bySize', () => { const c = this.currentCommitteeID; return this.activeSubjects.map((s, i) => [s, i, this.planned(s.id, c).length, this.committeeSeconds(s.id, c)]).sort((a, b) => b[2] - a[2] || Math.round(b[3] / 60) - Math.round(a[3] / 60) || a[1] - b[1]).map(x => x[0]); }); },
  get timetable() { const c = this.currentCommitteeID; return c ? this.lessons.filter(p => p.committeeID === c && p.scheduled && !p.dropped) : []; },
  lecturesOn(d) { return this.timetable.filter(p => p.day === d).sort((a, b) => cmp(a.start ?? '', b.start ?? '')); },
  /** Lectures of earlier days that are not studied yet, subject by subject, the biggest pile first. */
  piles(before = stamp(clock.now())) { const m = new Map(); for (const p of this.timetable.filter(p => counts(p) && !isDone(p) && (p.day ?? '9') < before).sort((a, b) => cmp(a.day ?? '', b.day ?? '') || cmp(a.start ?? '', b.start ?? ''))) { if (!m.has(p.subjectID)) m.set(p.subjectID, []); m.get(p.subjectID).push(p); } return [...m].map(([id, lessons]) => ({ id, lessons })).sort((a, b) => b.lessons.length - a.lessons.length || cmp(this.subject(a.id)?.name ?? '', this.subject(b.id)?.name ?? '')); },
  lectureDays(through = stamp(clock.now())) { return [...new Set(this.timetable.map(p => p.day).filter(d => d && d <= through))].sort(); },
  nextLectureDay(d) { return this.timetable.filter(p => counts(p) && (p.day ?? '') > d).map(p => p.day).sort()[0] ?? null; },
  get undated() { return this.timetable.filter(p => counts(p) && !isDone(p) && !p.day); },

  // MARK: once more, before the exam

  firstTime(p) { if (!p.doneAt) return [this.studiedSeconds(p), 0]; const d = ms(p.doneAt); let a = 0, b = 0; for (const s of this.sessions) if (this.matches(s, p)) s._s <= d ? a += s.activeSeconds : b += s.activeSeconds; return [a, b]; },
  revision(committeeID = this.currentCommitteeID, speed = null) {
    const mine = this.lessons.filter(p => p.committeeID === committeeID && counts(p)), r = this.lessons.filter(p => counts(p) && p.revisedAt?.length).map(p => { const [a, b] = this.firstTime(p); return a > 300 && b > 60 ? b / p.revisedAt.length / a : null; }).filter(has).sort((a, b) => a - b), learned = r.length >= 3 ? Math.min(1.5, Math.max(0.05, r[Math.floor((r.length - 1) / 2)] + (r[Math.ceil((r.length - 1) / 2)] - r[Math.floor((r.length - 1) / 2)]) * 0.5)) : null, k = speed ?? learned ?? 0.5, out = { rows: [], lessons: 0, pages: 0, first: 0, again: 0, spent: 0, guessed: 0, learned, speed: k };
    for (const s of this.subjects) { const l = mine.filter(p => p.subjectID === s.id); if (!l.length) continue; const row = { id: s.id, name: s.name, lessons: l.length, measured: 0, first: 0, again: 0, spent: 0 }; for (const p of l) { const c = this.firstTime(p)[0]; row.spent += c; let x = c; if (c >= 300) row.measured++; else { x = this.estimate(p).total; out.guessed++; } row.first += x; row.again += x * k; out.pages += p.pages ?? 0; } out.rows.push(row); out.lessons += l.length; for (const q of ['first', 'again', 'spent']) out[q] += row[q]; }
    out.rows.sort((a, b) => b.again - a.again); return out;
  },
  setRevision(on, id = this.currentCommitteeID) { this.updateCommittee(id, { revisionStartedAt: on ? iso(clock.now()) : null }); },
  isRevised(p) { const c = this.committee(p.committeeID)?.revisionStartedAt, l = p.revisedAt?.at(-1); return !!c && !!l && ms(l) >= ms(c); },
  setRevised(id, on) { const p = this.lesson(id); if (!p) return; if (on) this.updateLesson(id, { revisedAt: [...(p.revisedAt ?? []), iso(clock.now())] }); else if (this.isRevised(p)) this.updateLesson(id, { revisedAt: p.revisedAt.slice(0, -1) }); },

  // MARK: forecasts

  committeeSeconds(subjectID, committeeID) { return sum(this.sessions, s => (!subjectID || s.subjectID === subjectID) && (s.committeeID ?? null) === (committeeID ?? null) ? s.activeSeconds : 0); },
  dailyPace(subjectID = null, days = 14, now = clock.now()) { const a = addDays(dayOf(now), -(days - 1)); return sum(this.sessions, s => s._s >= a && (!subjectID || s.subjectID === subjectID) ? s.activeSeconds : 0) / days; },
  forecast(subjectID, committeeID = this.currentCommitteeID, now = clock.now()) {
    const plan = this.planned(subjectID, committeeID), left = plan.filter(p => !isDone(p)), remaining = sum(left, p => this.estimate(p).remaining), pace = this.dailyPace(subjectID, 14, now), days = this.daysToExam(this.committee(committeeID), now), needed = days !== null && remaining > 0 ? remaining / Math.max(1, days) : null;
    return { studied: this.committeeSeconds(subjectID, committeeID), left: left.length, done: plan.length - left.length, remaining, pace, finish: remaining <= 0 ? (!left.length && plan.length ? now : null) : pace > 60 ? now + Math.ceil(remaining / pace) * 864e5 : null, days, needed, onTrack: needed === null ? null : pace >= needed * 0.95 };
  },
  bestHours(top = 3) { const h = new Array(24).fill(0); for (const [k, o] of this.hours) h[hour(k)] += sum([...o.values()]); return h.map((seconds, hour) => ({ hour, seconds })).filter(x => x.seconds > 0).sort((a, b) => b.seconds - a.seconds).slice(0, top); },

  // MARK: challenges

  challenge(now = clock.now()) { const d = stamp(now); return this.dailyChallenges.find(c => c.day === d) ?? null; },
  makeChallenge(hours, now = clock.now()) {
    const today = stamp(now), l = this.lessons.filter(p => p.committeeID === this.currentCommitteeID && this.currentCommitteeID && !isDone(p) && counts(p) && (p.day ?? today) <= today).map(p => [p, this.estimate(p)]), picked = []; let budget = Math.max(0.5, hours) * 3600;
    for (const [p, e] of [...l.filter(x => x[1].studied > 0), ...l.filter(x => x[1].studied <= 0)]) { const cost = Math.max(e.remaining, 900); if (!picked.length || cost <= budget) { picked.push(p.id); budget -= cost; } if (budget <= 0 || picked.length >= 4) break; }
    const a = this.activeSubjects, c = { day: today, lessonIDs: picked, hours, createdAt: iso(now), quests: pickQuests({ day: dayNumber(now), hour: hour(now), hours, lessons: picked.length, subjects: a.length, slides: a.some(s => s.preferredMode === 'slides'), old: this.challenge(now)?.quests }) };
    this.dailyChallenges = [...this.dailyChallenges.filter(x => x.day !== today), c].slice(-400); this.save(); this.evaluate(!this.quietly); return c;
  },
  challengeDone(c, now = clock.now()) { return c.lessonIDs.length ? c.lessonIDs.every(id => { const p = this.lesson(id); return p ? isDone(p) : true; }) : this.awardToday(now) >= c.hours * 3600; },
  get awardSessions() { return this.sessions.filter(earns); },
  awardDays() { return this.sessions.some(stoppedEarly) ? this.byDay(this.hourSeconds(earns)) : this.daySeconds(); },
  awardToday(now = clock.now()) { const d = day(now), lost = sum([...this.hourSeconds(s => stoppedEarly(s) && s._e >= d.start && s._s < d.end)], ([h, v]) => inside(d, h) ? v : 0); return Math.max(0, this.todaySeconds(null, now) - lost); },
  awardWeek(now = clock.now()) { return sum(this.within(week(now)).filter(earns), s => s.activeSeconds); },
  questProgress(q, c, now = clock.now()) {
    const d = day(now); switch (q.kind) {
      case 'lessons': { const l = c.lessonIDs.map(i => this.lesson(i)).filter(p => p && counts(p)); return l.every(isDone) ? q.target : l.filter(isDone).length; }
      case 'hours': return this.awardToday(now) / 60;
      case 'countdown': return this.sessions.some(s => inside(d, s._e) && (finishedLength(s) ?? 0) >= q.target * 60) ? q.target : 0;
      case 'bells': return new Set(this.sessions.filter(s => finishedCountdown(s) && inside(d, s._e)).map(sittingID)).size;
      case 'subjects': { const m = new Map(); for (const s of this.sessions) if (earns(s) && s.subjectID !== GENERAL && inside(d, s._s)) m.set(s.subjectID, (m.get(s.subjectID) ?? 0) + s.activeSeconds); return [...m.values()].filter(x => x >= 1200).length; }
      case 'early': return sum([...this.hourSeconds(s => earns(s) && s._e >= d.start && s._s < d.end)], ([h, v]) => inside(d, h) && hour(h) >= 5 && hour(h) < 12 ? v : 0) / 60;
      case 'slides': return sum(this.within(d).filter(earns), slides); default: return 0;
    }
  },
  questDone(q, c, now = clock.now()) { return this.hasAward(QUEST + q.kind, c.day) || this.questProgress(q, c, now) >= q.target; },
  questWeek(now = clock.now()) { const today = dayOf(now); return [6, 5, 4, 3, 2, 1, 0].map(back => { const d = addDays(today, -back), k = stamp(d), c = this.dailyChallenges.find(x => x.day === k), q = c?.quests; if (!q?.length) return { day: d, share: 0, conquered: false }; const n = q.filter(x => back ? this.hasAward(QUEST + x.kind, k) : this.questDone(x, c, now)).length; return { day: d, share: n / q.length, conquered: this.hasAward('quest-day', k) }; }); },

  // MARK: coffee

  addCoffee(at = clock.now(), delta = 1) { if (delta < 0 && this.cups(at) < 1) return; const e = { id: uuid(), date: iso(at), delta }; this.coffee.push(e); this.write([{ coffee: e }]); this.save(); if (delta > 0) this.evaluate(!this.quietly); },
  cups(at = clock.now()) { return this.cupsByDay().get(dayOf(at)) ?? 0; },
  cupsByDay() { return this.once('cups', () => { const m = new Map(); for (const e of this.coffee) { const d = dayOf(ms(e.date)); m.set(d, (m.get(d) ?? 0) + (e.delta ?? 1)); } for (const [k, v] of m) if (v <= 0) m.delete(k); return m; }); },

  // MARK: achievements

  hasAward(key, detail = null) { return this.achievements.some(a => a.key === key && (detail === null || (a.detail ?? '') === detail)); },
  times(key) { return this.achievements.filter(a => a.key === key).length; },
  longestStreak(days, least = 900) { const good = new Set([...days].filter(([, v]) => v >= least).map(x => x[0])); let best = 0; for (const d of good) { if (good.has(addDays(d, -1))) continue; let n = 1, c = d; while (good.has(c = addDays(c, 1))) n++; best = Math.max(best, n); } return best; },
  /** Everything the second season needs, counted from the day it began. */
  tally(now = clock.now(), since = SEASON) {
    return this.once('tally' + stamp(now), () => {
      const T = { hours: 0, bestDay: 0, streak: 0, goalRun: 0, bells: 0, longestBell: 0, bestSlides: 0, slides: 0, lectures: 0, sameDay: 0, clear: 0, subjectsInADay: 0, dawns: 0, midnights: 0, comebacks: 0, eves: 0, dryDay: 0, morning: 0, bySubject: new Map() }, mine = this.sessions.filter(s => earns(s) && s._s >= since), done = this.lessons.filter(p => counts(p) && p.doneAt && ms(p.doneAt) >= since); if (!mine.length && !done.length) return T;
      T.hours = sum(mine, s => s.activeSeconds) / 3600; const days = new Map(), mornings = new Map(); for (const [h, v] of this.hourSeconds(s => earns(s) && s._s >= since)) { const d = dayOf(h); days.set(d, (days.get(d) ?? 0) + v); if (hour(h) >= 4 && hour(h) < 12) mornings.set(d, (mornings.get(d) ?? 0) + v); }
      T.bestDay = max([...days.values()]) / 3600; T.morning = max([...mornings.values()]) / 3600; T.streak = this.longestStreak(days); T.goalRun = this.longestStreak(days, this.goal); const bells = mine.filter(finishedCountdown); T.bells = new Set(bells.map(sittingID)).size; T.longestBell = max(bells.map(finishedLength).filter(has)) / 3600; T.slides = sum(mine, slides);
      const per = new Map(), sub = new Map(); for (const s of mine) { const d = dayOf(s._s); per.set(d, (per.get(d) ?? 0) + slides(s)); if (s.subjectID === GENERAL) continue; T.bySubject.set(s.subjectID, (T.bySubject.get(s.subjectID) ?? 0) + s.activeSeconds / 3600); if (!sub.has(d)) sub.set(d, new Map()); const m = sub.get(d); m.set(s.subjectID, (m.get(s.subjectID) ?? 0) + s.activeSeconds); } T.bestSlides = max([...per.values()]); T.subjectsInADay = max([...sub.values()].map(m => [...m.values()].filter(x => x >= 1200).length));
      const own = mine.filter(s => s.source !== 'forest' && s.activeSeconds >= 600); T.dawns = new Set(own.filter(s => hour(s._s) >= 4 && hour(s._s) < 6).map(s => dayOf(s._s))).size; T.midnights = new Set(own.filter(s => hour(s._s) < 4 || (dayOf(s._s) !== dayOf(s._e) && hour(s._e) < 6)).map(s => dayOf(s._e))).size;
      let last = null; for (const s of this.sessions) if (s._s < since) last = Math.max(last ?? 0, dayOf(s._e)); for (const d of [...days].filter(x => x[1] >= 900).map(x => x[0]).sort((a, b) => a - b)) { if (last !== null && daysBetween(last, d) > 3 && days.get(d) >= 3600) T.comebacks++; last = d; }
      for (const c of this.committees) if (c.examDate) { const e = addDays(dayOf(ms(c.examDate)), -1); if (e >= since && (days.get(e) ?? 0) >= 5 * 3600) T.eves++; } const cups = this.cupsByDay(); T.dryDay = max([...days].filter(([d]) => !(cups.get(d) > 0)).map(x => x[1])) / 3600;
      T.lectures = done.length; T.sameDay = done.filter(p => p.day && p.day === stamp(ms(p.doneAt))).length; const today = stamp(now); for (const c of this.committees) { const past = this.lessons.filter(p => p.committeeID === c.id && counts(p) && p.day && p.day < today); if (past.length >= 10 && past.every(isDone) && past.some(p => ms(p.doneAt) >= since)) T.clear++; } return T;
    });
  },
  /** The season's achievements, with where he stands in each. */
  feats(now = clock.now()) {
    const T = this.tally(now), out = [...KINGDOM.map(k => ({ key: k.key, title: t(k.title), detail: f('Study %@ in this season', Fmt.duration(k.hours * 3600)), image: k.image, target: k.hours, value: T.hours, unit: 'hours' })), ...FEATS.map(x => ({ key: x.key, title: t(x.title), detail: t(x.detail), image: x.image, target: x.target, value: T[x.value] ?? 0, unit: x.unit }))];
    for (const s of this.activeSubjects) for (const n of [15, 50]) out.push({ key: `subject-${n}-${s.id}`, title: line([s.name, Fmt.duration(n * 3600)]), detail: f(n < 50 ? 'Study %@ for 15 hours' : 'Study %@ for 50 hours', s.name), image: null, of: s.id, target: n, value: T.bySubject.get(s.id) ?? 0, unit: 'hours', subject: true });
    return out;
  },
  get goal() { return (this.settings.dailyGoalHours ?? 6) * 3600; },
  /** What an achievement is called, and what for. */
  award(key) {
    if (key.startsWith(QUEST)) { const k = questLook[key.slice(QUEST.length)]; return k ? { key, title: t(k[0]), detail: t("One of today's challenges"), image: k[1] } : null; } const a = AWARDS.find(x => x.key === key); if (a) return { ...a, title: t(a.title), detail: t(a.detail) };
    const e = [...(this.content?.achievements ?? []), ...(this.content?.challenges ?? [])].find(x => 'pack:' + x.id === key); if (e) return { key, title: this.settings.language === 'ar' && e.title_ar ? e.title_ar : e.title, detail: (this.settings.language === 'ar' && e.detail_ar ? e.detail_ar : e.detail) ?? '', image: e.image };
    const x = this.feats().find(y => y.key === key); if (x) return x; const p = /^subject-(\d+)-(.+)$/.exec(key), s = p && this.subject(p[2]); return s ? { key, title: line([s.name, Fmt.duration(+p[1] * 3600)]), detail: '', of: s.id } : null;
  },
  // MARK: achievements and challenges that came in a content file, on the iPad

  /** The timed ones that are running today. */
  activeChallenges(now = clock.now()) { const d = stamp(now); return (this.content?.challenges ?? []).filter(g => (!g.from || g.from <= d) && (!g.to || d <= g.to)); },
  /** Where he stands on one of them, in the unit of its target. */
  goalProgress(g) {
    const from = g.from ? fromStamp(g.from) : -Infinity, to = g.to ? addDays(fromStamp(g.to), 1) : Infinity, s0 = g.subject ? this.subjects.find(s => low(s.name) === low(g.subject)) : null; if (g.subject && !s0) return 0; const inside = x => x >= from && x < to, l = this.awardSessions.filter(s => inside(s._s) && (!s0 || s.subjectID === s0.id)), days = new Map(); for (const s of l) days.set(dayOf(s._s), (days.get(dayOf(s._s)) ?? 0) + s.activeSeconds); const cups = this.coffee.filter(c => inside(ms(c.date))), awards = k => this.achievements.filter(a => a.key === k && inside(ms(a.date))).length;
    switch (g.metric) {
      case 'totalHours': return sum(l, s => s.activeSeconds) / 3600; case 'dayHours': return max([...days.values()]) / 3600; case 'weekHours': { const w = new Map(); for (const s of l) { const k = week(s._s).start; w.set(k, (w.get(k) ?? 0) + s.activeSeconds); } return max([...w.values()]) / 3600; } case 'sessionHours': return max(l.map(s => s.activeSeconds)) / 3600;
      case 'streakDays': return this.longestStreak(days); case 'daysStudied': return [...days.values()].filter(v => v >= 900).length; case 'slides': return sum(l, slides); case 'pages': return sum(l, s => s.pagesDone ?? 0); case 'coffeeTotal': return Math.max(0, sum(cups, c => c.delta ?? 1)); case 'coffeeDay': { const d = new Map(); for (const c of cups) d.set(dayOf(ms(c.date)), (d.get(dayOf(ms(c.date))) ?? 0) + (c.delta ?? 1)); return max([...d.values()]); }
      case 'lessonsDone': return this.lessons.filter(p => p.doneAt && inside(ms(p.doneAt)) && (!s0 || p.subjectID === s0.id)).length; case 'committeesDone': return awards('committee-done'); case 'challengesDone': return awards('daily-challenge');
      case 'startedBeforeHour': return l.some(s => s.activeSeconds >= 600 && hour(s._s) < g.target) ? g.target : 0; case 'startedAfterHour': return l.some(s => s.activeSeconds >= 600 && hour(s._s) >= g.target) ? g.target : 0; default: return 0;
    }
  },
  /** Checks every rule and writes down what is new. A countdown stopped before the bell counts as time, but never here. */
  evaluate(announce, justDone = false, now = clock.now()) {
    const fresh = [], unlock = (key, detail = '', tell = announce) => { if (REPEAT.has(key) || key.startsWith(QUEST) ? this.hasAward(key, detail) : this.hasAward(key)) return; const a = { id: uuid(), key, date: iso(now), detail }; this.achievements.push(a); fresh.push(a); if (tell) this.celebrations.push(a); };
    const earned = this.awardSessions, total = sum(earned, s => s.activeSeconds), mine = earned.filter(s => s.source !== 'forest'), days = this.awardDays(), best = max([...days.values()]); if (earned.length) unlock('first-session'); if (best >= 3600) unlock('hour-day'); if (best >= this.goal) unlock('goal-day'); const st = this.longestStreak(days); for (const n of [3, 7, 30, 100]) if (st >= n) unlock('streak-' + n); for (const h of [10, 100, 500, 1000]) if (total >= h * 3600) unlock('total-' + h);
    if (mine.some(s => { let run = 0; for (const l of s.laps) { run = l <= s.targetSeconds ? run + 1 : 0; if (run >= 10) return true; } return false; })) unlock('on-pace'); if (mine.some(s => hour(s._s) < 7 && hour(s._s) >= 4 && s.activeSeconds >= 600)) unlock('early-bird'); if (mine.some(s => s.activeSeconds >= 600 && (hour(s._s) < 3 || (dayOf(s._s) !== dayOf(s._e) && hour(s._e) < 5)))) unlock('night-owl');
    const bells = earned.filter(finishedCountdown); if (bells.length) unlock('bell-1'); if (bells.some(s => (finishedLength(s) ?? 0) >= 5400)) unlock('bell-90'); if (bells.length >= 25) unlock('bell-25'); if (earned.some(s => s.activeSeconds >= 10800)) unlock('marathon'); const cups = [...this.cupsByDay().values()]; if (sum(cups) > 0) unlock('coffee-first'); if (max(cups) >= 4) unlock('coffee-4');
    for (const p of this.lessons) if (isDone(p) && !p.dropped) unlock('lesson-done', p.id, announce && justDone); for (const c of this.committees) { const l = this.lessons.filter(p => p.committeeID === c.id && counts(p)); if (l.length >= 3 && l.every(isDone)) unlock('committee-done', c.id); }
    const ch = this.challenge(now); if (ch && this.challengeDone(ch, now)) unlock('daily-challenge', ch.day); if (ch?.quests?.length) { for (const q of ch.quests) if (this.questProgress(q, ch, now) >= q.target) unlock(QUEST + q.kind, ch.day, announce && !(q.kind === 'lessons' || (q.kind === 'hours' && !ch.lessonIDs.length))); if (ch.quests.every(q => this.hasAward(QUEST + q.kind, ch.day))) unlock('quest-day', ch.day); if (this.times('quest-day') >= 7) unlock('quest-7'); }
    const goal = (this.settings.weeklyGoalHours ?? 30) * 3600; if (goal > 0 && this.awardWeek(now) >= goal) unlock('weekly-challenge', stamp(week(now).start)); for (const x of this.feats(now)) if (x.value >= x.target) unlock(x.key); for (const g of [...(this.content?.achievements ?? []), ...(this.content?.challenges ?? [])]) if (g.target > 0 && this.goalProgress(g) >= g.target) unlock('pack:' + g.id);
    if (!fresh.length) return; this.write(fresh.map(achievement => ({ achievement }))); this.save();
  },

  /** The whole situation in words, to paste into ChatGPT. */
  prompt(available, now = clock.now()) {
    const h = x => (x / 3600).toFixed(1) + 'h'; let s = "I'm a medical student. Here is my real study data from my SlidePace app. Estimate when I will finish each subject at my current pace, whether I'll be ready for the exam, and give me a realistic plan for today and this week.\n\n"; const c = this.currentCommittee; if (c) { const d = this.daysToExam(c, now); s += `Current committee: ${c.name}${d !== null ? ` — exam in ${d} days` : ''}\n`; }
    s += `Hours I can study today: ${available.toFixed(1)}\nAverage per day (last 14 days): ${h(this.dailyPace(null, 14, now))}\nThis week so far: ${h(this.weekSeconds(now))} (goal ${this.settings.weeklyGoalHours ?? 30}h)\nCurrent streak: ${this.streak(now)} days\n`; const b = this.bestHours().map(x => String(x.hour).padStart(2, '0') + ':00').join(', '); if (b) s += `I usually study best at: ${b}\n`; s += '\n';
    for (const x of this.activeSubjects) { const q = this.forecast(x.id, this.currentCommitteeID, now), r = this.secondsPerPage(x.id); s += `## ${x.name}\nStudied this committee: ${h(q.studied)}; all time: ${h(this.seconds(null, x.id))}\n${r ? `My pace: ${(r / 60).toFixed(1)} min per page\n` : ''}Last 14 days: ${h(q.pace)} per day\n`; for (const p of this.planned(x.id)) { const e = this.estimate(p); s += `- ${p.name}${p.pages ? ` (${p.pages} pages)` : ''}: ${isDone(p) ? 'DONE' : `studied ${h(e.studied)}, about ${h(e.remaining)} left`}\n`; } s += '\n'; } return s;
  },

  // MARK: books beside the lectures

  book(id) { return this.books.find(b => b.id === id) ?? null; },
  readingsOf(id) { return this.readings.filter(r => r.book === id); },
  get shelf() { return this.once('shelf', () => { const last = new Map(); for (const r of this.readings) last.set(r.book, Math.max(last.get(r.book) ?? 0, ms(r.endedAt))); const at = b => Math.max(last.get(b.id) ?? 0, ms(b.added)); return this.books.filter(b => b.gone !== true).sort((a, b) => at(b) - at(a)); }); },
  get readingNow() { return this.shelf.find(b => !b.done) ?? null; },
  /** Writes a book's card: the newer one counts, on both devices. */
  saveBook(b) { const n = clean({ ...b, title: String(b.title ?? '').trim(), author: String(b.author ?? '').trim(), changed: b.changed ?? iso(clock.now()) }); if (!n.title) return null; const i = this.books.findIndex(x => x.id === n.id); if (i >= 0) this.books[i] = n; else this.books.push(n); this.books.sort((a, c) => cmp(a.added, c.added)); this.write([{ book: n }]); this.mine.add(n.id); this.save(); return n; },
  takeOff(id) { const b = this.book(id); if (b) this.saveBook({ ...b, gone: true, changed: iso(clock.now()) }); },
  addReading(r) { if (this.readings.some(x => x.id === r.id)) return; this.readings.push(clean(r)); this.readings.sort((a, b) => cmp(a.startedAt, b.startedAt)); this.write([{ reading: clean(r) }]); this.save(); },
  bookRecord(id) { const l = this.readingsOf(id), known = l.filter(r => has(r.from) && has(r.to) && r.to > r.from && r.seconds >= 60), time = sum(known, r => r.seconds), at = l.map(r => r.to).filter(has), pages = this.book(id)?.pages, pace = time >= 600 ? sum(known, r => r.to - r.from) / (time / 3600) : null, p = at.length ? Math.max(...at) : null; return { seconds: sum(l, r => r.seconds), sittings: l.length, days: new Set(l.map(r => dayOf(ms(r.startedAt)))).size, at: p, pace, left: pages && pace && p && p < pages ? (pages - p) / pace * 3600 : null }; },
  readingSeconds(r) { return sum(this.readings, x => { const a = ms(x.startedAt), e = Math.max(ms(x.endedAt), a + 1000), from = Math.max(a, r.start), to = Math.min(e, r.end); return to > from ? x.seconds * (to - from) / (e - a) : 0; }); },
};
const cmp = (a, b) => a < b ? -1 : a > b ? 1 : 0;
Object.defineProperties(Store.prototype, Object.getOwnPropertyDescriptors(more));
export { counts, QUEST, fromStamp, low, shares, spread, after };

// Three quiet views, each a card of its own: the day in cells of ten minutes, the year on one line, and what is coming. The rules are in model/ledger.js.
import { useApp, useState, useMemo } from './kit.jsx'; import { t, f, Fmt, at, line } from './core.js';
import { color } from '../model/records.js'; import { dayOf, addDays, week, ms, stamp, daysBetween } from '../model/time.js'; import { studiedOn, plannedOn, hoursOf, yearLine, brief, ahead, shade } from '../model/ledger.js';

const short = d => Fmt.date(d, { day: 'numeric', month: 'short' }), long = d => Fmt.date(d, { weekday: 'long', day: 'numeric', month: 'long' });

// MARK: a day in cells

/** The plan on one side, what he really studied on the other, an hour to a row. `day`: the beginning of the day that is shown, today if nothing is said. */
export function DayLedger({ day }) {
  const app = useApp(), S = app.store, d = day ?? dayOf(app.now), [had, plan] = useMemo(() => [studiedOn(S.sessions, d), plannedOn(d, { challenges: S.dailyChallenges, lessons: S.lessons, sessions: S.sessions, total: p => S.estimate(p).total })], [S.rev, d]);
  const hours = hoursOf(plan, had), rows = Array.from({ length: hours.to - hours.from }, (_, i) => hours.from + i), now = dayOf(app.now) === d ? new Date(app.now).getHours() : -1, hue = id => id ? color(S.colorIndex(id)) : 'var(--ink2)', named = id => id ? S.displayName(id, '?') : t('Any subject');
  const what = i => plan.blocks.filter(b => at(b.start) < clock(i + 1) && (b.end >= addDays(d, 1) || at(b.end) > clock(i))).map(b => S.lesson(b.lesson)?.name).filter(Boolean), subjects = [...new Set([...had.subjects, ...plan.subjects].map(x => x.id))].map(id => ({ id, had: had.subjects.find(x => x.id === id)?.seconds ?? 0, of: plan.subjects.find(x => x.id === id)?.seconds ?? 0 })).filter(x => x.had >= 60 || x.of >= 60);
  const cells = (side, h, planned) => <div class="led-cells">{Array.from({ length: 6 }, (_, k) => { const i = h * 6 + k, c = side.cells[i]; return <i key={k} style={c && { background: `color-mix(in srgb,${hue(c.id)} ${planned ? 48 : Math.round(46 + 54 * Math.min(1, c.seconds / 600))}%,transparent)` }} title={c ? line([clock(i), named(c.id), ...(planned ? what(i) : [Fmt.duration(c.seconds)])]) : undefined} />; })}</div>;
  return <section class="card ledger" id="ledgerDay"><h2 class="h">{t('Planned and studied')}</h2>
    <div class="led-row led-head"><Side name={t('Planned')} seconds={plan.seconds} sub={plan.from === null ? t('No plan for this day') : plan.from === 'timetable' ? t('from the timetable') : null} /><span /><Side name={t('Studied')} seconds={had.seconds} /></div>
    <div role="img" aria-label={line([f('%@ planned', Fmt.duration(plan.seconds)), f('%@ studied', Fmt.duration(had.seconds))])}>{rows.map(h => <div class="led-row" key={h}>{cells(plan, h, true)}<span class={'xs num mid ' + (h === now ? 'acc b' : 'ter')}>{String(h).padStart(2, '0')}</span>{cells(had, h)}</div>)}</div>
    {subjects.length > 0 && <ul class="led-key s">{subjects.map(x => <li key={x.id}><i class="led-dot" style={{ background: hue(x.id) }} /><span class="one" dir="auto">{named(x.id)}</span><span class="sec num">{x.of >= 60 ? f('%@ of %@', Fmt.duration(x.had), Fmt.duration(x.of)) : Fmt.duration(x.had)}</span></li>)}</ul>}</section>;
}
const clock = i => `${String(Math.floor(i / 6)).padStart(2, '0')}:${i % 6}0`;
const Side = ({ name, seconds, sub }) => <div><span class="s sec">{name}</span><b class="num">{seconds >= 60 ? Fmt.duration(seconds) : '–'}</b>{sub && <span class="xs ter">{sub}</span>}</div>;

// MARK: the year on one line

/** Every committee of this year as a bar: what is done of its lectures, what is left, its exam, and today. */
export function YearLedger() {
  const app = useApp(), S = app.store, today = dayOf(app.now), Y = useMemo(() => yearLine(today, { committees: S.committees, lessons: S.lessons, sessions: S.sessions, current: S.currentCommitteeID }), [S.rev, today]), [id, pick] = useState(null), b = Y.bars.find(x => x.id === id) ?? Y.bars.find(x => x.id === S.currentCommitteeID) ?? Y.bars.at(-1), c = b && S.committee(b.id);
  const pc = n => n / Y.days * 100 + '%', room = x => (Math.min(Y.days, ...Y.bars.filter(o => o.lane === x.lane && o.from > x.from).map(o => o.from)) - x.from) / (x.to - x.from) * 100 + '%', months = Array.from({ length: 12 }, (_, i) => +new Date(new Date(Y.start).getFullYear(), 8 + i, 1)), left = c && S.daysToExam(c, app.now), last = addDays(Y.start, Y.days - 1), names = brief(Y.bars.map(x => S.committee(x.id).name));
  return <section class="card ledger" id="ledgerYear"><header class="row"><h2 class="h grow one">{t('Committees of the year')}</h2><span class="s sec num">{new Date(Y.start).getFullYear()} – {new Date(last).getFullYear()}</span></header>
    <div class="led-line" style={{ '--lanes': Math.max(1, Y.lanes) }}>{months.map((m, i) => <span class="led-month xs ter" key={i} style={{ insetInlineStart: pc(daysBetween(Y.start, m)) }}>{Fmt.date(m, { month: 'short' })}</span>)}
      {Y.bars.map((x, i) => { const k = S.committee(x.id); return <button type="button" key={x.id} class={'led-bar ' + (x === b ? 'on' : '')} aria-pressed={x === b} onClick={() => pick(x.id)} title={k.name} aria-label={line([k.name, f('%@ of %@ lectures done', Fmt.num(x.done), Fmt.num(x.total))])} style={{ insetInlineStart: pc(x.from), width: pc(x.to - x.from), '--lane': x.lane }} id={'ledger-' + k.name}><span class={'led-fill ' + (x.exam === null ? '' : 'exam')}><i style={{ width: x.total ? x.done / x.total * 100 + '%' : 0 }} /></span><b class="one xs" style={{ maxWidth: room(x) }} dir="auto">{names[i]}</b></button>; })}
      <span class="led-today" style={{ insetInlineStart: pc(Y.today + 0.5) }}><small class="xs b">{t('Today')}</small></span></div>
    {b ? <p class="led-say s" id="ledgerSay"><b dir="auto">{c.name}</b><span class="sec num">{b.total ? f('%@ of %@ lectures done', Fmt.num(b.done), Fmt.num(b.total)) : t('No lectures yet')}</span><span class="sec num">{!c.examDate ? t('No exam date yet') : line([left > 0 ? f('Exam in %@ {day|days}', Fmt.num(left)) : left === 0 ? t('Exam today') : t('The exam is over'), short(ms(c.examDate))])}</span></p> : <p class="led-say s sec">{t('No committee in this year yet.')}</p>}</section>;
}

// MARK: what is coming

/** The days after today, darker the more work stands on them. A day he taps tells its lectures. */
export function AheadLedger() {
  const app = useApp(), S = app.store, today = dayOf(app.now), A = useMemo(() => ahead(today, { lessons: S.lessons, committees: S.committees, left: p => S.estimate(p).remaining }), [S.rev, today]), [pick, setPick] = useState(null), shown = A.days.find(x => x.day === pick), full = app.settings.dailyGoalHours * 3600;
  const first = week(addDays(today, 1)).start, lead = Array.from({ length: daysBetween(first, addDays(today, 1)) }, (_, i) => addDays(first, i)), exam = A.days.find(x => x.exams.length), names = x => line(x.exams.map(id => S.committee(id).name)), work = x => line([x.seconds >= 60 && Fmt.duration(x.seconds), f('%@ {lecture|lectures}', Fmt.num(x.lessons.length))].filter(Boolean)), strong = app.theme.scheme === 'light' ? 0.75 : 0.45;
  const facts = [A.lessons.length > 0 && [t('In all'), work(A)], A.heaviest && [t('The heaviest day'), line([long(A.heaviest), Fmt.duration(A.days.find(x => x.day === A.heaviest).seconds)])], exam && [f('Exam of %@', names(exam)), line([long(exam.day), f('in %@ {day|days}', Fmt.num(daysBetween(today, exam.day)))])], A.waiting.lessons.length > 0 && [t('Left over, on no day yet'), work(A.waiting)]].filter(Boolean);
  return <section class="card ledger" id="ledgerAhead"><h2 class="h">{t('What is coming')}</h2><div class="led-two">
    <div class="cal led-cal">{Array.from({ length: 7 }, (_, i) => <span class="xs ter mid" key={i}>{Fmt.date(addDays(first, i), { weekday: 'short' })}</span>)}{lead.map(d => <span class="led-past xs ter num mid" key={d}>{new Date(d).getDate()}</span>)}
      {A.days.map(x => { const v = shade(x.seconds, full), D = new Date(x.day).getDate(); return <button type="button" key={x.day} class={(x.day === pick ? 'on ' : '') + (x.exams.length ? 'exam' : '')} aria-pressed={x.day === pick} onClick={() => setPick(x.day === pick ? null : x.day)} id={'ahead-' + stamp(x.day)} title={line([long(x.day), x.exams.length && f('Exam of %@', names(x)), x.lessons.length && work(x)].filter(Boolean))} style={{ background: v ? `color-mix(in srgb,var(--accent) ${Math.round(16 + 84 * v)}%,transparent)` : undefined, color: v > strong ? 'var(--on)' : undefined }}><b class="num one">{D === 1 ? short(x.day) : D}</b><span class="num one">{x.exams.length ? t('Exam') : x.seconds >= 60 ? Fmt.duration(x.seconds) : ''}</span></button>; })}</div>
    <div class="led-side">{shown ? <><b>{long(shown.day)}</b>{shown.exams.length > 0 && <span class="acc s" dir="auto">{f('Exam of %@', names(shown))}</span>}{shown.lessons.map(p => <div class="led-lec s" key={p.id}><i class="led-dot" style={{ background: color(S.colorIndex(p.subjectID)) }} /><span class="grow two" dir="auto">{p.name}</span><span class="sec num">{Fmt.duration(S.estimate(p).remaining)}</span></div>)}{!shown.lessons.length && <span class="s sec">{t('Nothing stands on this day.')}</span>}</>
      : !facts.length ? <span class="s sec">{t('Nothing is coming yet.')}</span> : facts.map(([a, b]) => <div key={a}><div class="xs sec" dir="auto">{a}</div><div class="num" style="font-weight:600">{b}</div></div>)}</div></div></section>;
}

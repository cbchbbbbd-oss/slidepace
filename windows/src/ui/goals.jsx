// His goals as a page of a planner: a column for every day with the time he is free on it, a line for every goal with what it asks of that day, and at the end of the line the day on which it is done.
// The records are the store's (`goalEvents`, `addGoalEvents`); every rule is in model/goals.js and model/goalplan.js. What opens over the page is in goalsheets.jsx.
import { useApp, Icon, Btn, Round, Menu, useState } from './kit.jsx'; import { t, f, Fmt, clock } from './core.js'; import { Amount, Time, Link, Quiet, Pop, timeText } from './parts.jsx'; import { Head } from './pages.jsx'; import { color, isDone } from '../model/records.js'; import { ms, stamp, fromStamp, uuid } from '../model/time.js'; import { lang, isArabic } from '../model/lang.js';
import { arabic, goalsOf, penOf, say, amountText, moneyText, shortText, dayText, whereText, lineText, loadLine, todayLine, waysOut, weekdayName } from '../model/goals.js';

for (const [k, v] of Object.entries(arabic)) lang.ar[k] ??= v;
const DAY = 864e5; export const dayAt = n => new Date(n * DAY).toISOString().slice(0, 10), numAt = s => Date.parse(s + 'T00:00:00Z') / DAY, date = (n, o) => Fmt.date(fromStamp(dayAt(n)), o), weekday = d => (d + 4) % 7 + 1;
/** A subject keeps its own colour everywhere. What is not studying has these. */
const HUES = { body: '#e0795a', faith: '#5fa777', people: '#d9a441', money: '#8a97a8', self: '#6c9bd1', study: 'var(--accent)' };
export const hue = (app, g) => g.subject && app.store.subject(g.subject) ? color(app.store.colorIndex(g.subject)) : HUES[g.part] ?? 'var(--accent)', amountOf = (g, n) => g.unit === 'money' ? moneyText(n) : amountText(g.unit, n);

/** What his studying says to the goals: the exams, the hours and lectures of every day, his subjects and the hours his lectures take. */
export function factsOf(app) {
  const S = app.store, s = app.settings, days = new Map(), at = (ms, id) => { const day = stamp(ms), k = day + id; let x = days.get(k); if (!x) days.set(k, x = { day, subject: id, hours: 0, lectures: 0 }); return x; }; for (const [h, o] of S.hours) for (const [id, v] of o) at(h, id).hours += v / 3600; for (const p of S.lessons) if (isDone(p) && !p.dropped) at(ms(p.doneAt), p.subjectID).lectures++;
  return { exams: S.committees.filter(c => c.examDate).map(c => ({ id: c.id, name: c.name, day: stamp(ms(c.examDate)) })), study: [...days.values()], subjects: S.activeSubjects.map(x => ({ id: x.id, name: x.name })), studyHours: () => s.dailyGoalHours, lecture: s.defaultLessonHours, weekStart: s.weekStart };
}
/** The goals as they stand, and the way to write something down. */
export function useGoals() {
  const app = useApp(), S = app.store, day = stamp(app.now), s = app.settings, k = `${day} ${s.dailyGoalHours} ${s.defaultLessonHours} ${s.weekStart}`, facts = S.once('goalfacts' + k, () => factsOf(app)), G = S.once('goals' + k, () => goalsOf(S.goalEvents, day, facts)), pen = () => penOf(G, clock.now(), uuid);
  return { app, G, pen, write: make => S.addGoalEvents(make(pen())), asIf: events => goalsOf([...S.goalEvents, ...events], day, facts) };
}

// MARK: the days

/** His free time on one day: for this day alone, or for every such weekday. */
function FreeDay({ d, G, write }) {
  const x = G.plan.on(d), name = weekdayName(weekday(d)), own = G.time.days.has(d), off = G.offs.includes(d), full = x && x.open > 0 ? Math.min(1, x.used / x.open) : 0;
  return <Pop cls="g-free" id={'free-' + (d - G.today)} label={f('Free time on %@', date(d, { weekday: 'long', day: 'numeric', month: 'long' }))} face={<><span class="num">{off ? t('off') : timeText(x.free)}</span><i class="g-load"><b class={x.used > x.open + 1 ? 'over' : ''} style={{ width: full * 100 + '%' }} /></i></>}>{shut => <FreePanel {...{ d, G, write, shut, name, own, off, x }} />}</Pop>;
}
function FreePanel({ d, G, write, shut, name, own, off, x }) {
  const [m, set] = useState(off ? 0 : x.free), week = () => { write(p => [...say.week(G.time.week.map((h, i) => i + 1 === weekday(d) ? m / 60 : h), p), ...(own ? say.hours(dayAt(d), null, p) : [])]); shut(); };
  return <form onSubmit={e => { e.preventDefault(); write(p => say.hours(dayAt(d), m / 60, p)); shut(); }}><p class="g-poptitle">{date(d, { weekday: 'long', day: 'numeric', month: 'long' })}</p><div class="p-line"><span class="grow">{t('I am free for')}</span><Time value={m} onChange={set} auto id="freeDay" /></div>{x.used > 0 && <p class="p-note">{f('%@ of it are planned.', Fmt.duration(x.used * 60))}</p>}
    <div class="p-acts"><button type="submit" class="p-do" id="freeOnly">{t('Only this day')}</button><button type="button" class="p-do" onClick={week} id="freeEvery">{f('Every %@', name)}</button></div>{own && <Link onClick={() => { write(p => say.hours(dayAt(d), null, p)); shut(); }}>{f('Again like every %@', name)}</Link>}<Link id="freeOff" onClick={() => { write(p => say.off(dayAt(d), dayAt(d), !off, p)); shut(); }}>{off ? t('Not a day off after all') : t('Take the whole day off')}</Link></form>;
}

// MARK: what one goal asks of one day

const single = g => g.unit === 'weekly' || (g.unit === 'done' && g.target === 1), amountInput = g => g.unit === 'hours' ? { C: Time, to: n => n * 60, from: m => m / 60 } : { C: Amount, to: n => n, from: n => n };
/** What was done on a day: more of it, or something of it taken back. */
function DidPanel({ g, d, G, write, shut }) {
  const { C, to, from } = amountInput(g), l = g.dids.filter(x => x.day === d && x.amount > 0), [n, set] = useState(single(g) ? 1 : to(d === G.today && g.tap ? g.tap : g.usual ?? g.tap ?? 1));
  return <form onSubmit={e => { e.preventDefault(); if (n > 0) write(p => say.did(g.id, from(n), p, dayAt(d))); shut(); }}><p class="g-poptitle">{date(d, { weekday: 'long', day: 'numeric', month: 'long' })}</p>{l.map(x => <div class="p-line"><span class="grow num">{single(g) ? t('Done') : amountOf(g, x.amount)}</span><Link onClick={() => write(p => say.undo(g.id, x.id, p))}>{t('Take it back')}</Link></div>)}
    {g.auto && g.subject ? <p class="p-note">{t('It counts by itself from what you study.')}</p> : !(single(g) && l.length) && <><div class="p-line"><span class="grow">{single(g) ? g.name : t('I did')}</span>{!single(g) && <C value={n} onChange={set} auto step={g.unit === 'lectures' ? 0.5 : g.unit === 'hours' ? 15 : 1} max={g.unit === 'hours' ? 960 : 99999} id="didAmount" />}</div><div class="p-acts"><button type="submit" class="p-do" id="didSave">{single(g) ? t('It is done') : t('Write it down')}</button></div></>}</form>;
}
function Cell({ g, d, G, app, write }) {
  const p = G.plan.by.get(g.id), did = g.byDay.get(d) ?? 0, asleep = g.naps.some(([a, b]) => a <= d && d < b), cls = 'g-cell ' + (d === G.today ? 'now ' : '') + (asleep ? 'nap ' : ''), day = date(d, { weekday: 'long', day: 'numeric', month: 'long' });
  if (d > G.today) { const n = p?.amounts.get(d); return <div class={cls} title={n ? `${day}: ${single(g) ? g.name : amountOf(g, n)}` : undefined}>{n ? single(g) ? <i class="g-ring" /> : <span class="num plan">{shortText(g.unit, n)}</span> : null}</div>; }
  const face = did ? single(g) ? <Icon n="check" s={16} w={2.6} /> : <span class="num did">{shortText(g.unit, did)}</span> : <Icon n="plus" s={13} />;
  if (d < G.today) return <div class={cls}><Pop cls={'g-did ' + (did ? 'has' : '')} label={`${g.name}, ${day}`} face={face} id={`did-${g.id}-${G.today - d}`}>{shut => <DidPanel {...{ g, d, G, write, shut }} />}</Pop></div>;
  // today: one press says that it is done, another takes it back
  const next = g.unit === 'done' ? g.steps.find(s => s.done === null) : null, want = g.wants > 0 ? g.wants : 0, over = did > 0 && !want, auto = g.auto && g.subject, tell = () => over ? g.said && write(p => say.undo(g.id, g.said.id, p)) : write(p => next ? say.tick(g.id, next.id, true, p) : say.did(g.id, g.unit === 'done' ? 1 : g.tap, p));
  if (!want && !did) return <div class={cls}>{!asleep && <Pop cls="g-did" label={`${g.name}, ${day}`} face={face} id={`did-${g.id}-0`}>{shut => <DidPanel {...{ g, d, G, write, shut }} />}</Pop>}</div>;
  return <div class={cls}>{auto ? <button type="button" class={'g-tick play ' + (over ? 'on' : '')} title={t('Study')} aria-label={t('Study')} onClick={() => app.open('new', { subject: g.subject })}><Icon n={over ? 'check' : 'play'} s={over ? 13 : 10} w={3} fill={!over} /></button> : <button type="button" class={'g-tick ' + (over ? 'on' : '')} role="checkbox" aria-checked={over} aria-label={next ? next.name : g.name} title={next?.name} onClick={tell} id={'tick-' + g.id}><svg width="13" height="13" viewBox="0 0 13 13"><path d="M2.800 6.900l2.600 2.600 4.900-5.800" /></svg></button>}
    {!single(g) && <Pop cls="g-today" label={`${g.name}, ${day}`} id={`did-${g.id}-0`} face={<b class="num">{shortText(g.unit, want || did)}</b>}>{shut => <DidPanel {...{ g, d, G, write, shut }} />}</Pop>}</div>;
}
/** The end of the line: the day it is done, and how it stands. */
function End({ g, G }) {
  const p = G.plan.by.get(g.id), bad = p && !p.fits, at = lineText(g, G), warn = ['behind', 'late'].includes(g.state); return <div class="g-end"><b class="num">{g.state === 'exam' ? t('Asleep') : bad ? t('Does not fit') : p?.ends ? dayText(p.ends, G.today) : g.unit === 'weekly' ? t('Every week') : g.end !== null ? dayText(g.end, G.today) : t('Open')}</b><small class={bad || warn ? 'warn' : ''}>{bad ? p.short ? f('%@ missing', Fmt.duration(p.short * 60)) : '' : at || (g.end !== null ? f('until %@', dayText(g.end, G.today)) : '')}</small></div>;
}
function waits(g, G, write) { const until = d => () => write(p => say.later(g.id, d && dayAt(d), p)); return [{ cap: t('Let it wait') }, { title: t('Until I take it back'), act: until(null) }, { title: t('For a week'), act: until(G.today + 7) }, { title: t('For a month'), act: until(G.today + 30) }, G.exam && { title: f('Until %@ is over', G.exam.name), act: until(G.exam.day + 1) }]; }
function Goal({ g, G, days, app, write, grid }) {
  return <div class={'g-row ' + (g.state === 'exam' ? 'sleeps' : '')} style={{ ...grid, '--hue': hue(app, g) }} id={'goal-' + g.id}><div class="g-what"><button type="button" onClick={() => app.open('goal', { goal: g.id })}><i class="g-dot" /><span><b class="two" dir="auto">{g.name}</b><small class="num">{whereText(g)}</small></span></button>
    <Menu cls="g-more" label={t('More')} id={'more-' + g.id} items={[{ title: t('Open it'), icon: 'pencil', act: () => app.open('goal', { goal: g.id }) }, g.state === 'exam' && { title: t('Wake it'), icon: 'sun', act: () => write(p => say.wake(g.id, p)) }, { hr: true }, ...waits(g, G, write), { hr: true }, { title: t('Let it go'), icon: 'x', act: () => write(p => say.drop(g.id, p)) }]}><Icon n="more" s={16} /></Menu></div>
    {days.map(d => <Cell key={d} {...{ g, d, G, app, write }} />)}<End g={g} G={G} /></div>;
}

// MARK: the page

/** What he should know before he reads the days: his free time is not said yet, something does not fit, an exam is near, a week is over. */
function Notes({ G, app, write }) {
  const load = G.load, short = loadLine(G), l = []; if (!G.time.said && G.on.length) l.push(<li id="goalSay"><span>{t('The plan counts on three free hours a day. Say how long you are really free, and it fits you.')}</span><Link onClick={() => app.open('goalFree')}>{t('Set my free time')}</Link></li>);
  if (short) l.push(<li class="warn" id="goalLoad"><span>{short}</span>{waysOut(load.plan, G).map((w, i) => <Link onClick={() => write(p => say.change(load.plan.g.id, w.change, p))} id={'way-' + i}>{w.text}</Link>)}{load.wait && <Link onClick={() => write(p => say.later(load.wait.id, null, p))} id="goalWait">{f('Let “%@” wait', load.wait.name)}</Link>}</li>);
  if (G.back) l.push(<li><span>{G.back === 'week' ? t('The week is over.') : t('The month is over.')}</span><Link onClick={() => app.open('goalBack', { kind: G.back })}>{t('Look back')}</Link></li>); return l.length ? <ul class="g-notes">{l}</ul> : null;
}
function NewLine({ app, any }) {
  const [line, set] = useState(''), go = e => { e.preventDefault(); app.open('goal', { line }); set(''); };
  return <form class="g-new" onSubmit={go}><Icon n="plus" s={16} /><input value={line} onInput={e => set(e.target.value)} dir={line ? 'auto' : undefined} placeholder={any ? t('What do you want to reach?') : t('Write a goal, for example: read Robbins, 600 pages by 1 March')} aria-label={t('New goal')} id="goalLine" autocomplete="off" /><button type="submit" class="p-do" id="goalNew">{line.trim() ? t('Go on') : t('New goal')}</button></form>;
}
/** What waits, what is reached and what he let go: three words under the page, each opens its list. */
function Shelf({ G, write }) {
  const [open, set] = useState(null), l = [['later', t('Waiting'), G.later], ['done', t('Reached'), G.done], ['gone', t('Let go'), G.dropped]].filter(x => x[2].length), at = l.find(x => x[0] === open); if (!l.length) return null;
  return <section class="g-shelf"><div>{l.map(([k, name, x]) => <Quiet on={open === k} onClick={() => set(open === k ? null : k)} aria-expanded={open === k} id={'shelf-' + k}>{name}<span class="num">{Fmt.num(x.length)}</span></Quiet>)}</div>{at && <ul key={open}>{at[2].map(g => <li key={g.id}><span class="grow one" dir="auto">{g.name}</span><span class="num">{open === 'later' ? g.until ? f('Comes back on %@', dayText(g.until, G.today)) : '' : open === 'done' ? dayText(g.doneOn, G.today) : ''}</span>{open === 'later' ? <Link onClick={() => write(p => say.wake(g.id, p))}>{t('Take it back')}</Link> : open === 'done' ? !g.auto && <Link onClick={() => write(p => say.reopen(g, p))}>{t('Undo')}</Link> : <Link onClick={() => write(p => say.back(g.id, p))}>{t('Bring back')}</Link>}</li>)}</ul>}</section>;
}
export function Goals() {
  const { app, G, write } = useGoals(), [at, setAt] = useState(0), first = G.today - 1 + at * 7, days = Array.from({ length: 7 }, (_, i) => first + i), any = G.on.length > 0, grid = { gridTemplateColumns: `minmax(196px,1.9fr) ${days.map(d => d === G.today ? 'minmax(98px,1.15fr)' : 'minmax(54px,.8fr)').join(' ')} minmax(112px,1fr)` }, far = G.plan.days.length, order = [...G.plan.by.keys()], rows = [...G.on].sort((a, b) => (order.indexOf(a.id) + 1 || 99) - (order.indexOf(b.id) + 1 || 99)), of = d => G.plan.on(d);
  return <div class="page" id="goals"><div class="g-page"><Head title={t('Goals')} sub={todayLine(G)}><div class="g-tools"><Quiet onClick={() => app.open('goalAsk')} id="goalAskOpen">{t('With ChatGPT')}</Quiet><Quiet onClick={() => app.open('goalFree')} id="goalFreeOpen">{t('My free time')}</Quiet><Quiet onClick={() => app.open('goalBack', { kind: 'week' })} id="goalBackOpen">{t('Look back')}</Quiet></div></Head>
    <section class="g-sheet"><div class="g-row g-days" style={grid}><div class="g-nav"><button type="button" aria-label={t('A week earlier')} onClick={() => setAt(at - 1)} id="weekBefore"><Icon n={isArabic() ? 'right' : 'left'} s={16} /></button><button type="button" class="g-week num" onClick={() => setAt(0)} disabled={!at} title={at ? t('Back to today') : undefined}>{f('%@ to %@', date(days[0], { day: 'numeric', month: 'short' }), date(days[6], { day: 'numeric', month: 'short' }))}</button><button type="button" aria-label={t('A week later')} disabled={first + 14 > G.today + far} onClick={() => setAt(at + 1)} id="weekAfter"><Icon n={isArabic() ? 'left' : 'right'} s={16} /></button></div>
      {days.map(d => { const x = G.exams.find(e => e.day === d); return <div class={'g-cell g-date ' + (d === G.today ? 'now' : '')}><span>{d === G.today ? t('Today') : date(d, { weekday: 'short' })}</span><b class="t num">{date(d, { day: 'numeric' })}</b>{x && <em class="one" title={x.name}>{x.name}</em>}</div>; })}<div class="g-end g-ends">{any && t('Done on')}</div></div>
      <div class="g-row g-frees" style={grid}><div class="g-what"><span class="g-label">{t('I am free for')}</span></div>{days.map(d => <div class={'g-cell ' + (d === G.today ? 'now' : '')}>{of(d) ? <FreeDay key={d} d={d} G={G} write={write} /> : null}</div>)}<div class="g-end" /></div>
      <Notes G={G} app={app} write={write} />{rows.map(g => <Goal key={g.id} {...{ g, G, days, app, write, grid }} />)}
      {any && <div class="g-row g-left" style={grid}><div class="g-what"><span class="g-label">{t('Left over')}</span></div>{days.map(d => <div class={'g-cell ' + (d === G.today ? 'now' : '')}>{of(d) && <span class="num">{G.offs.includes(d) ? '' : of(d).left >= 5 ? timeText(of(d).left) : t('full')}</span>}</div>)}<div class="g-end" /></div>}<NewLine app={app} any={any} /></section>
    <Shelf G={G} write={write} /></div></div>;
}

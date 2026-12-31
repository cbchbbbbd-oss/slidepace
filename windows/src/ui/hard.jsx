// Slides that were hard: one key marks them while he studies, and before the exam they stand in one list. Beside it the thoughts he wrote down. The rules are in model/hard.js.
// `events` are the store's, and `onAdd` takes the new ones as a list. Nothing here opens anything or touches the clock.
import { useApp, Icon, Btn, Round, Step, useState, useEffect, useMemo, useRef } from './kit.jsx'; import { t, f, Fmt, line } from './core.js'; import { Fold, Turn } from './today.jsx';
import { color, partID } from '../model/records.js'; import { clock, dayOf, uuid } from '../model/time.js'; import { slidesOf, hardList, jotsOf, slideNow, flipped, press, tick, tickJot } from '../model/hard.js';

const short = d => Fmt.date(d, { day: 'numeric', month: 'short' }), FEW = 8;

// MARK: while he studies

/** The slide he is at, and whether it is hard. It follows the slides he counts; if he does not count them, he sets the number here and it goes on from there. */
export function HardMark({ events, onAdd }) {
  const app = useApp(), S = app.store, s = app.session, p = s && !s.reading && !s.banked && !s.rangOut ? s.current : null, subject = p?.subject ?? s?.engine.subject.id, key = p ? partID({ ...p, subject }) : null, [own, setOwn] = useState({ key: null, by: 0 }), all = useMemo(() => slidesOf(events), [events, events.length]), mark = useRef(null);
  const lesson = p?.name ? S.lectureOf(p.name, subject) : null, pages = p?.name ? S.knownPages(p.name, subject) : null, now = p ? slideNow({ before: S.pagesDone(p.name, subject), done: s.engine.hasSlides ? flipped(s.engine.marks, s.legs) : s.counted, pages }) : 1, last = pages > 0 ? pages : 9999, at = Math.max(1, Math.min(last, now + (own.key === key ? own.by : 0)));
  // a file that stands in no plan gets its lecture with the first mark, as it does when he finishes it
  mark.current = p?.name && (lesson || S.currentCommitteeID) ? () => { const id = (lesson ?? S.addLesson(subject, p.name, pages))?.id; if (id) onAdd([press(all, id, at, clock.now(), uuid())]); app.tell(); } : null;
  useEffect(() => { const down = e => { if (e.repeat || app.sheet || /INPUT|TEXTAREA/.test(document.activeElement?.tagName) || e.ctrlKey || e.metaKey || e.altKey || e.code !== 'KeyH' || !mark.current) return; e.preventDefault(); mark.current(); }; addEventListener('keydown', down); return () => removeEventListener('keydown', down); }, []);
  if (!mark.current) return null; const hard = all.filter(x => x.lesson === lesson?.id && !x.seen).map(x => x.slide).sort((a, b) => a - b), on = hard.includes(at), go = n => setOwn({ key, by: n - now });
  return <section class="card col" style="gap:11px" id="hardMark"><div class="row" style="gap:10px"><span class="s sec grow">{t('Hard slides')}</span><kbd>H</kbd></div>
    <div class="row" style="gap:10px"><Step value={Fmt.num(at)} onMinus={() => go(at - 1)} onPlus={() => go(at + 1)} less={at > 1} more={at < last} id="hardSlide" w={40} /><Btn small icon={on ? 'check' : undefined} cls={'grow ' + (on ? 'hard-on' : '')} aria-pressed={on} onClick={() => mark.current()} id="hardNow"><span class="one">{on ? t('Marked as hard') : t('Mark as hard')}</span></Btn></div>
    <div class="xs sec num two" aria-live="polite" id="hardHere">{hard.length > 0 && f('Hard in this lecture: %@', line(hard.map(Fmt.num)))}</div></section>;
}

// MARK: before the exam

/** Every hard slide in one list: the committee, its lectures at the side, and a row for each slide. The one with the nearest exam lies open. What he ticks stays where it is until he comes back, so that a second tap can take it back. */
export function HardSlides({ events, onAdd }) {
  const app = useApp(), S = app.store, day = dayOf(app.now), all = useMemo(() => hardList(events, S, day), [events, events.length, S.rev, day]), [folds, setFolds] = useState({}), [seen, setSeen] = useState({}), [fresh] = useState(() => new Set());
  const flip = x => { fresh.add(x.id); onAdd([tick(x, clock.now(), uuid())]); app.tell(); }, exam = c => c.days === null ? t('No exam date yet') : c.days > 0 ? f('Exam in %@ {day|days}', Fmt.num(c.days)) : c.days === 0 ? t('Exam today') : t('The exam is over');
  return <section class="card hard" id="hardSlides"><h2 class="h">{t('Hard slides')}</h2>{!all.length && <p class="s sec hard-none">{t('Nothing is marked yet. While you study, one tap marks the slide you are at, and it waits for you here.')}</p>}
    {all.map((c, i) => {
      const k = c.committee ?? '', name = S.committee(c.committee)?.name, shut = folds[k] ?? i > 0, show = x => !x.seen || seen[k] || fresh.has(x.id), done = c.lessons.flatMap(l => l.slides).filter(x => x.seen && !fresh.has(x.id)).length, l = c.lessons.map(l => ({ ...l, p: S.lesson(l.lesson), slides: l.slides.filter(show) })).filter(l => l.slides.length);
      return <div class="hard-com" key={k}><button type="button" class="foldline" aria-expanded={!shut} onClick={() => setFolds({ ...folds, [k]: !shut })} id={'hard-' + (name ?? '')}><b class="one" dir="auto">{name ?? t('No date yet')}</b><span class="s sec num one grow">{exam(c)}</span><span class="s num sec">{c.open ? f('%@ {slide|slides} to see again', Fmt.num(c.open)) : t('All seen again')}</span><Turn shut={shut} /></button>
        <Fold shut={shut}>{l.map(({ p, slides }) => <div class="hard-lec" key={p.id}><header><i class="hard-dot" style={{ background: color(S.colorIndex(p.subjectID)) }} /><span class="two grow" dir="auto" title={p.name}>{p.name}</span>{app.placeOf(p.name) && <Round icon="file" cls="s28 bare" s={15} label={t('Open the file')} onClick={() => window.pc.openFile(app.placeOf(p.name))} />}</header>
          <div>{slides.map(x => <Row key={x.slide} on={x.seen} onFlip={() => flip(x)} side={short(x.at)} id={`hard-${p.name}-${x.slide}`}>{f('Slide %@', Fmt.num(x.slide))}</Row>)}</div></div>)}
          {done > 0 && <button type="button" class="p-link s hard-more" onClick={() => setSeen({ ...seen, [k]: !seen[k] })} id={'hardSeen-' + (name ?? '')}>{seen[k] ? t('Hide what you have seen') : f('Show what you have seen (%@)', Fmt.num(done))}</button>}</Fold></div>;
    })}</section>;
}
/** One thing to tick off. The whole row takes the tap. */
const Row = ({ on, onFlip, side, id, children }) => <button type="button" class="hard-row" role="checkbox" aria-checked={on} onClick={onFlip} id={id}><span class={'tick ' + (on ? 'on' : '')}>{on && <Icon n="check" s={14} w={3} />}</span><span class={'grow num ' + (on ? 'done' : '')}>{children}</span><span class="xs ter num">{side}</span></button>;

// MARK: thoughts

/** What came to his mind while he studied, the newest first, to be ticked off. */
export function Thoughts({ events, onAdd }) {
  const app = useApp(), S = app.store, all = useMemo(() => jotsOf(events, S), [events, events.length, S.rev]), [fresh] = useState(() => new Set()), [more, setMore] = useState(false), [seen, setSeen] = useState(false);
  const open = all.filter(j => !j.done || fresh.has(j.id)), done = all.length - open.length, l = seen ? all : open, flip = j => { fresh.add(j.id); onAdd([tickJot(j, clock.now(), uuid())]); app.tell(); };
  return <section class="card hard" id="thoughts"><h2 class="h">{t('Thoughts')}</h2>{!l.length && <p class="s sec hard-none">{t('What you write down while you study waits for you here.')}</p>}
    {l.length > 0 && <div class="hard-thoughts">{l.slice(0, more ? l.length : FEW).map(j => <Row key={j.id} on={j.done} onFlip={() => flip(j)} side={line([short(j.at), j.clock])} id={'thought-' + j.id}><span class="hard-text" dir="auto">{j.text}</span></Row>)}</div>}
    <div class="row hard-foot">{l.length > FEW && <button type="button" class="p-link s" onClick={() => setMore(!more)} id="thoughtsMore">{more ? t('Show less') : f('Show all (%@)', Fmt.num(l.length))}</button>}{done > 0 && <button type="button" class="p-link s" onClick={() => setSeen(!seen)} id="thoughtsSeen">{seen ? t('Hide what is done') : f('Show what is done (%@)', Fmt.num(done))}</button>}</div></section>;
}

/** The list and, beside it where there is room, the thoughts. */
export const Again = o => <div class="hard-two"><HardSlides {...o} /><Thoughts {...o} /></div>;

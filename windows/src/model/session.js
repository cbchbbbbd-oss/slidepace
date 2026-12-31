// Runs one study session: the clock, the files on it, stops, thoughts, and study and rest by turns.
import { Engine } from './engine.js';
import { PaceModel } from './pace.js';
import { bells as ahead, isLast, restAfter, focusOf, stagesOf } from './pomodoro.js';
import { clock, ms, iso, hhmm, day, uuid } from './time.js';
import { part, partID, isAgain, AGAIN, partsPages, same, split, clean, wake, has, low, GENERAL } from './records.js';

const TOO_LONG_ALONE = 8 * 3600e3, ASK_FIRST = 120e3;

/** The next sitting goes on to the next road. */
const onward = l => l?.length ? [...l.slice(1), l[0]] : null;
/** One stretch of the sitting: this file, from here on. */
const leg = (s, p, from, startedAt) => ({ subject: s.id, subjectName: s.name, file: p?.name ?? '', ...(p?.again ? { again: true } : {}), from, startedAt });
export class Session {
  /** o: { subject, mode, parts, pages, countdown, ways, pomodoro, forecast, goesPast, intent } */
  constructor({ store, settings, outside = {} }, o) {
    this.store = store; this.settings = settings; this.out = outside; this.muted = false; this.coming = []; this.round = 1; this.rest = null; this.question = null; this.idle = null; this.jots = []; this.intent = String(o.intent ?? '').trim(); this.earlier = 0; this.saved = 0; this.byItself = false; this.paces = new Map(); this.passed = new Set(); this.justFinished = null; this.ending = false; this.lastSave = 0; this.loose = 0; this.banked = null; this.closing = false; this.extra = 0; this.id = Math.random().toString(36).slice(2);
    if (o.live) return this.wakeUp(o.live); if (o.reading) return this.sit(o.reading, o);
    const { subject, mode = 'slides', ways = [], pomodoro = null, forecast = null, goesPast = false } = o; let files = (o.parts ?? []).map(p => ({ ...p })); if (!files.length && forecast && o.pages) files = [part('', { pages: o.pages })];
    for (const p of files) { p.subject = p.subject ?? subject.id; p.subjectName = p.subjectName ?? subject.name; } const pages = partsPages(files) ?? o.pages ?? null;
    const e = new Engine({ subject, file: files[0]?.name ?? '', mode, pages, estimate: files.length > 1 ? store.estimateParts(files, subject.id) : pages ? store.estimatePages(pages, subject.id, files[0]?.name) : null, countdown: pomodoro ? focusOf(pomodoro, 1) : o.countdown ?? null });
    e.committeeID = store.currentCommitteeID; e.ways = ways; if (forecast && mode === 'countdown') { e.expected = forecast.seconds; e.goesPast = goesPast; }
    if (o.until && mode === 'countdown') e.aim(o.until, o.prayer);
    this.begin(e, files, null, mode === 'countdown' ? pomodoro : null); if (this.perSlide) for (const p of files) this.paces.set(partID(p), this.perSlide);
  }
  /** Sitting down with a book: the same clock, up or down, but it never counts as study. */
  sit(b, { from = null, countdown = null }) { this.reading = b; this.fromPage = from; const e = new Engine({ subject: asSubject(b), mode: countdown ? 'countdown' : 'stopwatch', countdown }); this.begin(e, [], null, null); }
  wakeUp(s) {
    if (s.book) { this.reading = this.store.book(s.book) ?? { id: s.book, title: s.subjectName }; this.fromPage = s.fromPage ?? null; this.begin(Engine.resume(s, asSubject(this.reading), []), [], null, null); this.seen = clock.now(); return; }
    const subject = this.store.subject(s.subjectID) ?? { id: s.subjectID, name: s.subjectName, colorIndex: 0, secondsPerSlide: 300 }, files = s.parts ?? (s.fileName ? [part(s.fileName, { pages: s.pagesPlanned, subject: subject.id, subjectName: subject.name })] : []);
    this.round = s.round ?? 1; this.rest = s.rest ? { startedAt: ms(s.rest.startedAt), length: s.rest.length, over: !!s.rest.over } : null; this.begin(Engine.resume(s, subject, this.settings.ownWays), files, s.legs, s.pomodoro ?? null); this.seen = ms(s.savedAt); this.byItself = !!s.byItself; this.jots = s.jots ?? []; this.intent = s.intent ?? ''; this.loose = s.loose ?? 0; this.saved = this.round - 1; this.advance(); if (this.rangOut) this.bank(); this.seen = clock.now();
  }
  begin(e, parts, legs, pomodoro) {
    this.engine = e; this.parts = parts; this.legs = legs ?? [leg(e.subject, parts[0], 0, iso(e.startedAt))]; this.pomodoro = pomodoro; this.seen = clock.now(); const n = partsPages(parts) ?? e.pages; this.perSlide = e.expected && n > 0 ? e.expected / n : null; this.todayBefore = this.reading ? this.store.readingSeconds(day(clock.now())) : this.store.todaySeconds(); this.hook(e); this.save();
  }
  hook(e) { e.repeat = this.settings.repeatSeconds || 0; e.onAlert = () => this.alert(); e.onChange = () => this.changed(); }
  get today() { return this.todayBefore + this.earlier + this.engine.active; }
  get untilNextSecond() { return !this.rest ? this.engine.untilNextSecond : this.rest.over || this.ending ? null : 1 - Math.max(0, (clock.now() - this.rest.startedAt) / 1000) % 1; }
  tick() { if (!this.rest) this.engine.tick(); this.advance(); if (this.rangOut) this.bank(); if (!this.engine.paused && clock.now() - this.lastSave > 20e3) this.save(); }

  // MARK: the file that is on

  at(l) { const i = this.parts.findIndex(p => (p.subject ?? l.subject) === l.subject && !!p.again === !!l.again && same(p.name, l.file)); return i; }
  get here() { return this.at(this.legs.at(-1)); }
  get current() { return this.parts[this.here] ?? null; }
  /** Files he chose and has not come to yet. */
  get queue() { const h = this.here; return this.parts.filter((p, i) => i !== h && !p.finished && !this.legs.some(l => this.at(l) === i)); }
  legSeconds(i) { return Math.max(0, (this.legs[i + 1]?.from ?? this.engine.active) - this.legs[i].from); }
  secondsOn(p) { return this.legs.reduce((n, l, i) => { const k = this.at(l); return n + (k >= 0 && partID(this.parts[k]) === partID(p) ? this.legSeconds(i) : 0); }, 0); }
  get secondsHere() { const c = this.current; return c ? this.secondsOn(c) : Math.max(0, this.engine.active - (this.legs.at(-1)?.from ?? 0)); }
  get measured() { return this.legs.length > 1; }
  get alone() { return this.legs.reduce((n, l, i) => n + (this.at(l) < 0 ? this.legSeconds(i) : 0), 0); }
  get subjects() { return new Set(this.legs.map(l => l.subject)).size; }
  /** The files to ask about at the end. Measured: the ones that were on. Otherwise he may have been in any of this subject. */
  get asked() { return this.measured ? this.parts.filter((p, i) => p.finished || this.legs.some(l => this.at(l) === i)) : this.parts.filter(p => (p.subject ?? this.engine.subject.id) === this.engine.subject.id); }

  /** How far the file that is on got: all of it, some slides, or nothing said. */
  say(done, finished) { const p = this.current; if (!p) return; const d = finished ? p.pages ?? done : done; if (has(d)) p.done = d; else delete p.done; p.finished = finished; if (finished && p.name) this.justFinished = p; this.changed(); }
  /** The file that is on is done. With others waiting the next one begins at once; otherwise he is asked what comes next (true). */
  finishFile() { if (!this.current) return true; this.seen = clock.now(); if (this.perSlide && this.slides > 0) { this.count(this.slides); return false; } this.say(null, true); const n = this.queue[0]; if (!n) return true; this.turn(n); return false; }
  hadSlides(n) { const p = this.current; if (!(n > 0) || !p) return; p.pages = n; if (p.finished) { p.done = n; this.justFinished = p; } this.changed(); }
  /** Goes over to another file, of the same subject or another one, or to none. The clock never stops for it. */
  turn(next, other = null) {
    const e = this.engine; if (e.finished) return; this.seen = clock.now(); const s = other ?? this.store.subject(next?.subject) ?? e.subject; let file = '', again = false;
    if (next && next.name.trim()) { again = !!next.again; const n = { ...next, name: next.name.trim(), subject: s.id, subjectName: s.name }, q = this.parts.find(p => partID(p) === partID(n)); if (q) { q.finished = false; if (n.pages) q.pages = n.pages; file = q.name; } else { this.parts.push(n); file = n.name; } }
    const here = x => x.subject === s.id && !!x.again === again && same(x.file, file), l = this.legs.at(-1); if (here(l)) return; const active = e.active, on = leg(s, { name: file, again }, active, iso(clock.now()));
    // nothing was studied since the last change: this one takes its place
    if (active - l.from < 1) { this.legs[this.legs.length - 1] = { ...on, from: l.from, startedAt: l.startedAt }; const q = this.legs.at(-2); if (q && here(q)) this.legs.pop(); } else this.legs.push(on);
    // a file he only opened by mistake leaves no trace
    const now = this.current; this.parts = this.parts.filter((p, i) => !( !p.finished && !has(p.done) && p !== now && !this.legs.some(l => this.at(l) === i) && this.passed.has(partID(p)))); if (this.current) this.passed.add(partID(this.current));
    e.change(s, file, partsPages(this.parts)); const left = this.left; if (e.stopwatch) e.estimate = left !== null ? active + left : null;
    if (this.perSlide && e.complete && left > 0) { this.out.quiet?.(); e.reopen(active + left); } else this.moveEnd(); this.changed();
  }
  /** Time the slides still to do will take, over all files that aren't finished (null: no slides were given). */
  get left() { let n = 0, any = false; const h = this.here; this.parts.forEach((p, i) => { if (p.finished || !(p.pages > 0)) return; any = true; const per = this.pace(p); n += i === h ? PaceModel.left(per, p.done ?? 0, p.pages, this.secondsOn(p)) : Math.max(0, p.pages - (p.done ?? 0)) * per; }); return any ? n : null; }
  pace(p) { const k = partID(p); if (!this.paces.has(k)) { const s = this.store.subject(p.subject) ?? this.engine.subject; this.paces.set(k, Math.exp(this.store.paceModel.pace(s.id, p.name, new Set([...this.engine.ways.map(w => w.name), ...(p.again ? [AGAIN] : [])]), s.secondsPerSlide).log)); } return this.paces.get(k); }

  // MARK: by his own pace

  get slides() { return this.current?.pages ?? 0; }
  get done() { return this.current?.done ?? 0; }
  moveEnd() { const left = this.left; if (!this.perSlide || left === null) return; const e = this.engine; e.move(this.done === 0 && this.legs.length === 1 && !this.parts.some(p => p.finished) ? e.expected ?? e.target : e.active + left); }
  count(n) {
    const p = this.current, e = this.engine; if (!this.perSlide || !p || !(this.slides > 0) || e.finished) return; this.seen = clock.now(); const to = Math.min(this.slides, Math.max(0, n)); if (to === this.done) return; if (to > 0) p.done = to; else delete p.done; p.finished = to === this.slides; if (p.finished && p.name) this.justFinished = p; const next = this.queue[0];
    if (p.finished && next) this.turn(next); else if (p.finished) { e.completeNow(); if (!this.muted) this.out.ring?.(); } else if (e.complete) { this.out.quiet?.(); e.reopen(e.active + (this.left ?? 0)); } else this.moveEnd(); this.changed();
  }

  /** Slides are counted on every clock, not only on the one that turns with them. */
  get counted() { return this.engine.hasSlides ? this.engine.marks.length : this.current ? this.done : this.loose; }
  get slidesHere() { const e = this.engine; return e.hasSlides ? e.laps.length : this.parts.reduce((n, p) => n + (p.done ?? 0), 0) + this.loose; }
  tally(n) {
    if (this.perSlide) return this.count(n); if (this.engine.hasSlides || this.reading || this.over) return; const p = this.current, to = Math.max(0, Math.min(p?.pages > 0 ? p.pages : 9999, Math.trunc(n) || 0)); this.seen = clock.now();
    if (!p) this.loose = to; else { if (to > 0) p.done = to; else delete p.done; if (p.finished && to < p.pages) p.finished = false; else if (p.pages > 0 && to === p.pages) { p.finished = true; if (p.name) this.justFinished = p; } } this.changed();
  }

  // MARK: the time is up

  /** A countdown that has run out, with nothing more to come by itself. */
  /** A break comes after this round. */
  get restNext() { return !!this.pomodoro && !isLast(this.pomodoro, this.round); }
  get rangOut() { const e = this.engine; return e.countdown && e.complete && !e.finished && !this.over && !this.closing && !this.reading && !this.rest && (!this.pomodoro || isLast(this.pomodoro, this.round)); }
  /** Studying without a subject: for two minutes he can still say what it was before it is written down. */
  get wantsSubject() { return !this.banked && this.engine.subject.id === GENERAL && !this.parts.length && clock.now() - (this.engine.completedAt ?? 0) < ASK_FIRST; }
  /** The bell has rung: what was studied is written down at once, sent to the other device and planted. He need not press anything for it, and nothing goes on by itself. */
  bank(subject = null, now = false) {
    if (this.banked || !this.rangOut || (!subject && !now && this.wantsSubject)) return false; const e = this.engine, said = this.parts.map(p => ({ ...p })), s = e.finish(); s.note = ''; s.pagesDone = said.length ? null : this.loose || null;
    if (subject) { s.subjectID = subject.id; s.subjectName = subject.name; e.subject = subject; for (const l of this.legs) if (l.subject === GENERAL) { l.subject = subject.id; l.subjectName = subject.name; } }
    this.banked = { seconds: s.activeSeconds, records: this.keep(s, said), parts: said, loose: this.loose }; this.saved++; this.store.clearLive(); this.out.sent?.(); this.out.changed?.(); return true;
  }
  /** What he says about it afterwards. What was written down stays as it is: what is new stands beside it, as a word about that record. */
  settle({ parts = null, loose = null, note = '' } = {}) {
    const b = this.banked; if (!b) return; const said = parts ?? this.parts, words = [], now = clock.now();
    for (const r of b.records) {
      const files = (r.parts ?? [{ name: r.fileName }]).map(q => { const id = p => (p.subject ?? r.subjectID) === r.subjectID && same(p.name, q.name), its = l => l.find(p => id(p) && !!p.again === isAgain(r)) ?? l.find(id), a = its(said), was = its(b.parts), more = (a?.done ?? 0) - (was?.done ?? 0); if (a?.finished && !was?.finished && a.name) this.written(a, r.subjectID); return { name: q.name, more }; }).filter(x => x.more), extra = !b.parts.length && loose !== null ? loose - b.loose : 0; if (!files.length && !extra) continue;
      const at = iso(ms(r.endedAt ?? r.startedAt)), many = !!r.parts; words.push(wake(clean({ id: uuid(), about: r.id, subjectID: r.subjectID, subjectName: r.subjectName, fileName: r.fileName, startedAt: at, endedAt: at, activeSeconds: 0, laps: [], targetSeconds: 0, mode: 'stopwatch', pagesDone: extra || files.reduce((n, x) => n + x.more, 0), parts: many ? files.map(x => part(x.name, { done: x.more, seconds: 0 })) : null, note: '', source: 'app', withered: false, committeeID: r.committeeID })));
    }
    if (words.length) this.store.addSessions(words); if (note.trim()) this.store.addNote(note, b.records.at(-1).id); b.parts = said.map(p => ({ ...p })); if (loose !== null) b.loose = loose; if (parts) this.parts = parts; if (words.length || note.trim()) this.out.sent?.(); this.out.changed?.(); return now;
  }
  /** He goes on, because he said so: for so many minutes, or without an end. It is a sitting of its own; the one before stays as it is. */
  more(minutes = null) {
    if (!this.banked && !this.bank(null, true)) return false; this.out.quiet?.(); const was = this.engine, now = clock.now(), on = this.current && !this.current.finished ? partID(this.current) : null; this.earlier += this.banked.seconds;
    this.parts = this.parts.filter(p => !p.finished).map(p => part(p.name, { pages: p.pages > 0 ? Math.max(1, p.pages - (p.done ?? 0)) : null, subject: p.subject, subjectName: p.subjectName, again: p.again })); const next = this.parts.find(p => partID(p) === on) ?? this.parts[0] ?? null, subject = this.store.subject(next?.subject) ?? was.subject, e = new Engine({ subject, file: next?.name ?? '', mode: minutes ? 'countdown' : 'stopwatch', pages: partsPages(this.parts), countdown: minutes ? minutes * 60 : null, from: now }); e.road = onward(was.road); e.committeeID = was.committeeID; e.ways = was.ways;
    this.banked = null; this.pomodoro = null; this.perSlide = null; this.loose = 0; this.passed = new Set(); this.question = null; this.justFinished = null; this.extra++; this.seen = now; this.legs = [leg(subject, next, 0, iso(now))]; this.engine = e; this.hook(e); this.changed(); return true;
  }
  /** Everything is written down already: the page is only closed. */
  leave(said = {}) { if (!this.banked) this.bank(null, true); this.settle(said); this.shut(); }

  // MARK: stops and thoughts

  stopFor(name) { const e = this.engine; if (!e.pausedAt) { const p = e.pauses.at(-1); if (p && !p.reason) { this.question = null; e.say(name, p.start); } return; } e.say(e.pausedFor === name ? null : name); }
  answer(name) { const q = this.question; if (!q) return; this.question = null; if (name) this.engine.say(name, q.start); this.changed(); }
  /** The laptop lay untouched while the clock ran. Whether that was study he says himself, and until he does it counts. */
  untouched(from, to) { const e = this.engine; if (this.rest || e.paused || e.finished || e.since === null) return; const a = Math.max(from, e.since); this.idle = { engine: e, from: a, to, seconds: (to - a) / 1000 }; this.changed(); }
  get ranOn() { const a = this.idle; return a && a.engine === this.engine && !this.rest && !this.ending && !a.engine.paused && a.engine.since <= a.from ? a : null; }
  /** `keep`: the seconds of it that were study, the first ones; null is all of it. */
  settleLeft(keep = null) { const a = this.ranOn; this.idle = null; if (a && keep !== null) { const n = a.engine.pauses.length; if (a.engine.leaveOut(a.from + Math.max(0, keep) * 1000, a.to)) this.resumed(n); } this.changed(); }
  resumed(before) { const p = this.engine.pauses.at(-1), m = this.settings.askAfterMinutes; this.question = m > 0 && this.engine.pauses.length > before && !p.reason && p.seconds >= (this.settings.askAfterSeconds ?? m * 60 - 1) ? p : null; }
  park(text) { if (!text.trim()) return; if (this.banked) return this.settle({ note: `${hhmm(clock.now())} ${text.trim()}` }); this.jots.push({ text: text.trim(), at: iso(clock.now()) }); this.changed(); }
  drop(j) { this.jots = this.jots.filter(x => x !== j); this.changed(); }

  // MARK: study and rest by turns

  /** Goes on to the break or to the next round when its time has come. The laptop may have slept through several of them. */
  advance() {
    const plan = this.pomodoro; if (!plan) return;
    for (let i = 0; i < 50; i++) {
      if (this.ending || this.engine.finished) return; const now = clock.now(), r = this.rest;
      if (r) { const over = r.startedAt + r.length * 1000; if (r.over || now < over) return; if (plan.goesOn && over - this.seen < TOO_LONG_ALONE) this.nextRound(over, true); else { r.over = true; this.ring(over, 'ready'); this.changed(); return; } }
      else { this.engine.tick(); if (!this.engine.complete || isLast(plan, this.round) || !this.engine.completedAt) return; this.rest = { startedAt: this.engine.completedAt, length: restAfter(plan, this.round), over: false }; this.changed(); }
    }
  }
  nextRound(at, byItself) {
    const plan = this.pomodoro, was = this.engine, s = was.finish(); this.keep(s, this.parts); this.saved++; this.earlier += s.activeSeconds; const on = this.current && !this.current.finished ? partID(this.current) : null;
    this.parts = this.parts.filter(p => !p.finished).map(p => part(p.name, { pages: p.pages, subject: p.subject, subjectName: p.subjectName, again: p.again })); for (const c of this.coming) { const p = part(c.name, { pages: c.pages, subject: c.subject ?? was.subject.id, subjectName: c.subjectName ?? was.subject.name }); if (!this.parts.some(q => partID(q) === partID(p))) this.parts.push(p); } this.coming = [];
    const next = this.parts.find(p => partID(p) === on) ?? this.parts[0] ?? null, subject = this.store.subject(next?.subject) ?? was.subject, e = new Engine({ subject, file: next?.name ?? '', mode: 'countdown', pages: partsPages(this.parts), countdown: focusOf(plan, this.round + 1), from: at }); e.road = plan.road ? this.store.roadsFor('road', at, plan.road) : onward(was.road); if (plan.road) e.stages = stagesOf(plan, this.round + 1); e.committeeID = was.committeeID; e.ways = was.ways;
    this.legs = [leg(subject, next, 0, iso(at))]; this.passed = new Set(); this.question = null; this.round++; this.rest = null; this.byItself = byItself; this.engine = e; this.hook(e); if (byItself) this.ring(at, 'study'); this.changed(); this.out.sent?.();
  }
  get restLeft() { const r = this.rest; return !r || r.over ? 0 : Math.max(0, (r.startedAt + r.length * 1000 - clock.now()) / 1000); }
  get nextOne() { return this.rest ? this.round + 1 : this.round; }
  /** Every bell still ahead. */
  get bells() { const now = clock.now(), e = this.engine, plan = this.pomodoro; if (plan) { const alone = this.seen + TOO_LONG_ALONE, r = this.rest; if (r) return r.over ? [] : ahead(plan, { round: this.round, restEnds: r.startedAt + r.length * 1000, alone }).filter(b => b.date > now); return e.paused || e.complete ? [] : ahead(plan, { round: this.round, studyEnds: now + Math.max(0, e.remaining) * 1000, alone }); } return e.ringsAt ? [{ date: e.ringsAt, kind: e.goesPast ? 'past' : 'end', round: 1 }] : []; }
  endRest() { if (!this.rest || this.ending) return; this.out.quiet?.(); this.seen = clock.now(); this.nextRound(clock.now(), false); }
  extendRest(minutes) { const r = this.rest; if (!r) return; this.out.quiet?.(); this.seen = clock.now(); this.rest = r.over ? { startedAt: clock.now(), length: minutes * 60, over: false } : { ...r, length: r.length + minutes * 60 }; this.changed(); }
  ring(at, kind) { if (this.muted || Math.abs(clock.now() - at) > 5000) return; this.out.ring?.(kind); }

  // MARK: his hands

  next() { this.seen = clock.now(); return this.engine.next(); }
  undo() { this.engine.undo(); }
  toggle() { this.seen = clock.now(); if (this.rest) return this.endRest(); const n = this.engine.pauses.length; this.engine.toggle(); if (this.engine.paused) this.question = null; else this.resumed(n); this.changed(); }
  extend(minutes) { this.out.quiet?.(); this.engine.extend(minutes * 60); }
  setTarget(s) { if (!this.engine.hasSlides) return; this.engine.setTarget(s); this.store.setTarget(this.engine.target, this.engine.subject.id); }
  /** Stops the clock for the last step (studying can still go on). */
  hold() { this.ending = true; if (!this.engine.paused) this.engine.pause(false); }
  goOn(resume) { this.ending = false; if (resume && !this.rest) this.engine.resume(); this.advance(); this.changed(); }

  /** Ends and saves. Every session is kept; later it can only get notes. */
  end({ note = '', subject = null, lesson = null, parts = null, ways = null, leaveOutPast = false, reasons = {} } = {}) {
    this.closing = true; const e = this.engine; if (leaveOutPast) e.leaveOutPast(); for (const [stop, reason] of Object.entries(reasons)) e.say(reason, stop); let said = (parts ?? this.parts).map(p => ({ ...p }));
    // by his own pace, being done is what counts, not the clock
    if (this.perSlide && said.length && said.every(p => p.finished || (p.pages > 0 && (p.done ?? 0) >= p.pages))) e.completeNow(); if (ways) e.ways = ways;
    const s = e.finish(); s.note = note.trim(); s.pagesDone = said.length ? null : this.loose || null;
    if (subject) { const before = s.subjectID, his = x => x === GENERAL || x === before; s.subjectID = subject.id; s.subjectName = subject.name; for (const l of this.legs) if (his(l.subject)) { l.subject = subject.id; l.subjectName = subject.name; } for (const p of said) if (his(p.subject)) { p.subject = subject.id; p.subjectName = subject.name; } }
    if (lesson && lesson.trim()) { s.fileName = lesson.trim(); if (!said.length) said = [part(lesson.trim(), { pages: s.pagesPlanned, subject: s.subjectID, subjectName: s.subjectName })]; }
    const l = this.keep(s, said); this.shut(); this.out.sent?.(); return l;
  }
  /** The book is closed again: how far he got, and what he thinks of it. */
  endReading({ page = null, note = '', finished = false, rating = 0, words = '', reasons = {} } = {}) {
    const b = this.reading, e = this.engine; if (!b) return null; for (const [stop, reason] of Object.entries(reasons)) e.say(reason, stop); const s = e.finish(), text = [note.trim(), ...this.jots.map(j => `${hhmm(ms(j.at))} ${j.text}`)].filter(Boolean).join('\n'); this.jots = []; const now = this.store.book(b.id), to = finished ? now?.pages ?? page : page;
    const r = clean({ id: s.id, book: b.id, title: b.title, startedAt: s.startedAt, endedAt: s.endedAt, seconds: s.activeSeconds, from: this.fromPage, to, note: text, mode: s.mode, target: s.mode === 'countdown' ? s.targetSeconds : null, pauses: s.pauses.length ? s.pauses : null }); this.store.addReading(r); if (finished && now) this.store.saveBook({ ...now, done: now.done ?? s.endedAt, rating: rating > 0 ? rating : now.rating ?? 0, words: words.trim() || (now.words ?? ''), changed: iso(clock.now()) }); this.shut(); this.out.sent?.(); return r;
  }
  keep(s, said) {
    this.out.before?.();
    const l = split(s, this.legs, said); for (const j of this.jots) { let i = l.findLastIndex(r => ms(r.startedAt) <= ms(j.at)); if (i < 0) i = 0; const x = `${hhmm(ms(j.at))} ${j.text}`; l[i].note = l[i].note ? l[i].note + '\n' + x : x; } this.jots = [];
    const out = l.map(r => wake(clean(r))); this.store.addSessions(out); for (const p of said) if (p.finished && p.name) this.written(p, p.subject ?? s.subjectID); return out;
  }
  /** Finished for the first time, or gone through once more. */
  written(p, subject) { if (p.again) this.store.revisedFile(p.name, subject); else this.store.completeLesson(p.name, subject, p.pages); }
  /** What he finished in this sitting and what is not in his records yet: it is finished all the same. */
  finishedHere(subject) { return this.parts.filter(p => p.finished && p.name && !p.again && (p.subject ?? this.engine.subject.id) === subject); }
  /** Started by mistake, or a round that began without him: leaves without a record of it. */
  get canDiscard() { return this.byItself || (this.engine.active < 60 && !this.engine.complete); }
  discard() { if (!this.canDiscard) return false; this.engine.finish(); this.shut(); return true; }
  shut() { this.over = true; this.store.clearLive(); this.out.quiet?.(); this.out.over?.(); }

  alert() { if (this.engine.countdown) { if (!((this.engine.sinceCompletion ?? 0) > 5) && !this.muted) this.out.ring?.(this.engine.past ? 'past' : this.pomodoro && !isLast(this.pomodoro, this.round) ? 'rest' : 'end'); } else if (!this.muted) this.out.beep?.(); }
  changed() { if (this.over) return; if (this.rangOut && this.bank()) return; this.save(); this.out.changed?.(); }
  save() {
    if (this.engine.finished) return; this.lastSave = clock.now(); const s = this.engine.snapshot(); if (this.parts.length) s.parts = this.parts; if (this.pomodoro) { s.pomodoro = this.pomodoro; s.round = this.round; s.rest = this.rest ? { ...this.rest, startedAt: new Date(this.rest.startedAt).toISOString() } : null; s.byItself = this.byItself; } s.legs = this.legs; if (this.reading) { s.book = this.reading.id; s.fromPage = this.fromPage; delete s.legs; } if (this.jots.length) s.jots = this.jots; if (this.intent) s.intent = this.intent; if (this.loose) s.loose = this.loose; this.store.saveLive(clean(s));
  }
}
const asSubject = b => ({ id: b.id, name: b.title, colorIndex: 7, secondsPerSlide: 300, tint: b.cloth ?? '#7a3b1e', icon: 'books', isBook: true });
export { low };

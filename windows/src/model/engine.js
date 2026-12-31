// The clock of one study session: slides, stopwatch or countdown. Line for line the rules of the iPad app.
import { clock, ms, iso, uuid } from './time.js';
import { clampTarget, waysText, readWays, has } from './records.js';
import { Fmt } from './lang.js';
import { travelled } from './roads.js';

const MIN_LAP = 1, SHORTEST_STOP = 10, MOST = 180 * 60;

export class Engine {
  constructor({ subject, file = '', mode = 'slides', pages = null, estimate = null, countdown = null, from = null }) {
    const now = from ?? clock.now(); Object.assign(this, { subject, file, mode, pages, estimate, startedAt: now, target: mode === 'countdown' ? countdown ?? 3600 : subject.secondsPerSlide, committeeID: null, ways: [], expected: null, goesPast: false,
      paused: false, marks: [], complete: false, past: false, completedAt: null, pastSince: null, reached: null, finished: false, gap: null, road: null, stages: 0, pauses: [], pausedAt: null, pausedFor: null, repeat: 0, onAlert: null, onChange: null, acc: 0, since: now, alertedLap: -1, alertedStep: -1, beeped: new Set(), frame: 0, until: null, prayer: null });
  }
  /** Until an hour of the day and not for a length: the call to prayer. A stop does not move it. */
  aim(until, prayer = null) { this.until = until; this.prayer = prayer; this.target = Math.max(1, this.acc + (until - (this.since ?? clock.now())) / 1000); }
  /** Picks a session up again after the app was closed: the clock never stopped for it, unless it was paused. */
  static resume(s, subject, own) {
    const e = new Engine({ subject, file: s.fileName, mode: s.mode ?? 'countdown', pages: s.pagesPlanned ?? null, countdown: s.targetSeconds, from: ms(s.startedAt) }), saved = ms(s.savedAt);
    Object.assign(e, { committeeID: s.committeeID ?? null, ways: readWays(s.method, own), target: s.targetSeconds, reached: s.reachedTarget ?? null, road: s.road ?? null, stages: s.stages ?? 0, acc: s.activeSeconds, marks: [...(s.lapMarks ?? [])], pauses: [...(s.pauses ?? [])], expected: s.expected ?? null, goesPast: !!s.goesPast, since: null, until: s.until ? ms(s.until) : null, prayer: s.prayer ?? null });
    if (s.paused) { e.pausedAt = s.pausedAt ? ms(s.pausedAt) : null; e.pausedFor = s.pausedFor ?? null; }
    if (e.goesPast && s.activeSeconds >= s.targetSeconds) { e.past = true; if (s.paused) e.paused = true; else e.since = saved; }
    else if (e.mode === 'countdown' && s.activeSeconds >= s.targetSeconds) { e.paused = e.complete = true; e.completedAt = ms(s.completedAt ?? s.savedAt); }
    else if (s.paused) e.paused = true;
    else { e.since = saved; const away = (clock.now() - saved) / 1000; if (e.mode !== 'countdown' && away > 60) e.gap = away; }
    return e;
  }
  /** The time the app was closed was study time; or it wasn't. */
  keepGap() { this.gap = null; }
  /** `keep`: the seconds of it that were study, the first ones. */
  dropGap(keep = 0) { if (this.gap === null || this.since === null) { this.gap = null; return; } this.acc += Math.min(this.gap, Math.max(0, keep)); this.gap = null; this.since = clock.now(); this.quiet(); this.changed(); }
  /** He had got up and the clock ran on: that stretch becomes a stop like any other. */
  leaveOut(from, to) {
    if (this.finished || this.complete || this.since === null) return false; const now = clock.now(), a = Math.max(from, this.since), s = (Math.min(to, now) - a) / 1000; if (!(s >= SHORTEST_STOP)) return false;
    const at = this.acc + (a - this.since) / 1000; this.acc = this.active - s; this.since = now; this.marks = this.marks.map(m => m > at ? Math.max(at, m - s) : m); this.pauses.push({ start: iso(a), seconds: s, after: at });
    if (this.past && this.acc < this.target) { this.past = false; this.pastSince = null; if (this.reached === this.target) this.reached = null; } if (this.waiting) this.target = Math.max(1, this.acc + (this.until - now) / 1000); this.quiet(); this.changed(); return true;
  }

  // MARK: what the clock shows

  get active() { return this.acc + (this.since !== null ? Math.max(0, (clock.now() - this.since) / 1000) : 0); }
  get slide() { return this.marks.length + 1; }
  get laps() { let p = 0; return this.marks.map(m => { const l = m - p; p = m; return l; }); }
  get stopwatch() { return this.mode === 'stopwatch'; }
  get countdown() { return this.mode === 'countdown'; }
  get hasSlides() { return this.mode === 'slides'; }
  get lap() { return Math.max(0, this.active - (this.marks.at(-1) ?? 0)); }
  get remaining() { return this.stopwatch ? Infinity : this.waiting ? Math.max(0, (this.until - clock.now()) / 1000) : this.target - this.lap; }
  /** An hour is waited for and has not come. */
  get waiting() { return this.until !== null && !this.complete && !this.finished; }
  get over() { return this.hasSlides && this.lap >= this.target; }
  get overtime() { return this.hasSlides || this.past ? Math.max(0, this.lap - this.target) : 0; }
  get missing() { return this.waiting ? this.remaining : this.countdown && !this.complete && this.reached === null ? Math.max(0, this.target - this.active) : 0; }
  get ringsAt() { return this.waiting ? this.until : this.countdown && !this.paused && !this.complete && !this.past ? clock.now() + Math.max(0, this.remaining) * 1000 : null; }
  get sinceCompletion() { const d = this.completedAt ?? this.pastSince; return d ? (clock.now() - d) / 1000 : null; }
  get standing() { return this.pausedAt ? Math.max(0, (clock.now() - this.pausedAt) / 1000) : 0; }
  get pausedSeconds() { return this.pauses.reduce((n, p) => n + p.seconds, 0); }
  get progress() { if (this.stopwatch) return this.estimate > 0 ? Math.min(1, this.active / this.estimate) : this.active % 3600 / 3600; const all = this.waiting ? this.active + this.remaining : this.target; return all > 0 ? Math.min(1, this.lap / all) : 1; }
  get expectedFinish() { return this.stopwatch && this.estimate && !this.paused ? clock.now() + Math.max(0, this.estimate - this.active) * 1000 : null; }
  get lastLap() { return this.laps.at(-1) ?? null; }
  get averageLap() { return this.marks.length ? this.marks.at(-1) / this.marks.length : null; }
  get text() { return this.stopwatch || this.complete ? Fmt.clock(this.active) : this.over || this.past ? '+' + Fmt.clock(this.overtime) : Fmt.countdown(this.remaining); }
  /** Until the big clock shows another second (null while it stands still). */
  get untilNextSecond() { return this.finished ? null : this.waiting ? (this.remaining % 1 > 0.02 ? this.remaining % 1 : 1) : this.since === null ? null : 1 - (this.hasSlides ? this.lap : this.active) % 1; }
  get canExtend() { return this.countdown && !this.waiting && !this.past && this.target < MOST; }

  // MARK: what he does

  next() {
    if (this.finished || this.complete) return false; if (this.paused) { this.resume(); return false; } if (!this.hasSlides) return false; const a = this.active; if (a - (this.marks.at(-1) ?? 0) < MIN_LAP) return false;
    this.marks.push(a); this.alertedLap = this.alertedStep = -1; this.beeped = new Set([...this.beeped].filter(n => n < this.marks.length)); this.changed(); return true;
  }
  undo() { if (this.finished || !this.marks.length) return; this.marks.pop(); this.quiet(); if (this.over && !this.beeped.has(this.marks.length)) this.alertedLap = this.alertedStep = -1; this.changed(); }
  /** counted: it is a stop of his, not the clock waiting for the last step. */
  pause(counted = true) { this.due(); if (this.finished || this.paused || this.since === null) return; this.acc += Math.max(0, (clock.now() - this.since) / 1000); this.since = null; this.paused = true; this.pausedAt = counted ? clock.now() : null; this.pausedFor = null; this.changed(); }
  closePause() { if (this.pausedAt) { const s = (clock.now() - this.pausedAt) / 1000; if (s >= SHORTEST_STOP) this.pauses.push({ start: iso(this.pausedAt), seconds: s, after: this.acc, ...(this.pausedFor ? { reason: this.pausedFor } : {}) }); } this.pausedAt = null; this.pausedFor = null; }
  /** What the stop that is on is for; or, given a stop, what that one was for. */
  say(reason, stop = null) { if (stop) { const p = this.pauses.find(p => p.start === stop); if (!p) return; if (reason) p.reason = reason; else delete p.reason; } else { if (!this.pausedAt) return; this.pausedFor = reason; } this.changed(); }
  change(subject, file, pages) { if (this.hasSlides && subject.id !== this.subject.id) { this.target = subject.secondsPerSlide; this.quiet(); } this.subject = subject; this.file = file; this.pages = pages; this.changed(); }
  resume() { if (this.finished || !this.paused || this.complete) return; this.closePause(); this.since = clock.now(); this.paused = false; if (this.waiting) this.target = Math.max(1, this.acc + (this.until - this.since) / 1000); this.changed(); }
  toggle() { this.paused ? this.resume() : this.pause(); }
  setTarget(s) { this.target = clampTarget(s); this.quiet(); this.changed(); }
  /** Longer, never shorter, so that the length he chose means something. What was reached stays reached. */
  extend(seconds) { const to = Math.min(Math.max(this.target, MOST), this.target + seconds); if (!this.countdown || this.waiting || this.finished || to <= this.target) return; this.until = null; if (this.complete) { this.reached = this.target; this.complete = false; this.completedAt = null; this.paused = false; this.since = clock.now(); } this.target = to; this.changed(); }
  /** By his own pace: the end moves with how it is really going. */
  move(end) { if (!(this.goesPast || this.expected !== null) || !this.countdown || this.complete || this.finished) return; if (this.past) { if (!(end > this.active + 30)) return; this.past = false; this.pastSince = null; } this.target = Math.max(Math.ceil(this.active) + 1, end); this.changed(); }
  completeNow() { if (!this.countdown || this.complete || this.finished) return; if (this.since !== null) this.acc += Math.max(0, (clock.now() - this.since) / 1000); this.since = null; this.pausedAt = null; if (!this.past) this.target = Math.max(1, this.acc); this.paused = this.complete = true; this.completedAt = clock.now(); this.changed(); }
  reopen(end) { if (!this.complete || this.finished) return; this.complete = false; this.completedAt = null; this.paused = false; this.since = clock.now(); if (!this.past) this.target = Math.max(this.acc + 1, end); this.changed(); }
  /** Nobody studied beyond the end: the session stops where the bell rang. */
  leaveOutPast() { if (!this.past || this.finished) return; this.completedAt = this.pastSince ?? clock.now() - this.overtime * 1000; this.acc = this.target; this.since = null; this.past = false; this.paused = this.complete = true; }
  /** Zero: the time studied is exactly the length he chose, however late the app notices. */
  due() {
    // the hour came while the clock stood still: what was studied until then is what it is
    if (this.waiting && this.since === null) { if (clock.now() < this.until) return; const last = this.pausedAt; this.closePause(); if (last && this.pauses.length && this.pauses.at(-1).start === iso(last)) this.pauses.at(-1).seconds = Math.max(1, (this.until - last) / 1000); this.target = Math.max(1, this.acc); this.completedAt = this.until; this.paused = this.complete = true; this.fire(); this.changed(); return; }
    if (!this.countdown || this.complete || this.past || this.finished || this.since === null || this.active < this.target) return; const at = this.since + Math.max(0, this.target - this.acc) * 1000;
    if (this.goesPast) { this.reached = this.target; this.past = true; this.pastSince = at; this.fire(); this.changed(); return; }
    this.completedAt = at; this.acc = this.target; this.since = null; this.paused = this.complete = true; this.fire(); this.changed();
  }
  get step() { return this.repeat > 0 ? Math.floor(this.overtime / this.repeat) : 0; }
  tick() { this.frame++; this.due(); if (this.paused || this.finished || this.gap !== null || !this.over) return; const lap = this.marks.length, s = this.step; if (this.alertedLap !== lap) { this.alertedLap = lap; this.alertedStep = s; this.fire(); } else if (this.repeat > 0 && s > this.alertedStep) { this.alertedStep = s; this.fire(); } }

  finish(now = null) {
    this.meant = this.waiting ? this.active + this.remaining : null; if (!this.paused) this.pause(false); const left = this.pausedAt, laps = this.laps, tail = this.lap; if (this.hasSlides && tail >= 5) laps.push(tail); this.finished = true; const length = this.meant ?? (this.countdown && !this.complete ? this.reached ?? this.target : this.target);
    return { ...(this.road ? { road: travelled(this) } : {}), id: uuid(), subjectID: this.subject.id, subjectName: this.subject.name, fileName: this.file, startedAt: iso(this.startedAt), endedAt: iso(this.completedAt ?? now ?? left ?? clock.now()), activeSeconds: this.active, laps: this.hasSlides ? laps : [], targetSeconds: Math.trunc(length), mode: this.mode, pagesPlanned: this.pages, note: '', source: 'app', withered: false,
      committeeID: this.committeeID, method: waysText(this.ways), expectedSeconds: has(this.expected) ? Math.trunc(this.expected) : null, pauses: [...this.pauses] };
  }
  snapshot() { return { subjectID: this.subject.id, subjectName: this.subject.name, fileName: this.file, startedAt: iso(this.startedAt), targetSeconds: Math.trunc(this.target), activeSeconds: this.active, lapMarks: this.marks, savedAt: new Date(clock.now()).toISOString(), mode: this.mode, pagesPlanned: this.pages, committeeID: this.committeeID, reachedTarget: has(this.reached) ? Math.trunc(this.reached) : null, paused: this.paused, method: waysText(this.ways), completedAt: this.completedAt ? iso(this.completedAt) : null, expected: this.expected, goesPast: this.goesPast || null, pauses: this.pauses.length ? this.pauses : null, pausedAt: this.pausedAt ? new Date(this.pausedAt).toISOString() : null, pausedFor: this.pausedFor, until: this.until ? iso(this.until) : null, prayer: this.prayer, ...(this.road ? { road: this.road, ...(this.stages > 0 ? { stages: this.stages } : {}) } : {}) }; }

  quiet() { if (this.over) { this.alertedLap = this.marks.length; this.alertedStep = this.step; } else this.alertedLap = this.alertedStep = -1; }
  fire() { this.beeped.add(this.marks.length); this.onAlert && this.onAlert(); }
  changed() { this.onChange && this.onChange(); }
}

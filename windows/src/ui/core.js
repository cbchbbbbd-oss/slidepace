// What the whole app stands on: the records, the settings, the session that is on, and the way to the iPad.
import { make, takeOver, themeOf, cardOf } from './myworld.js';
import { Store } from '../model/store.js'; import '../model/planning.js'; import { Session } from '../model/session.js'; import { clock, calendar, stamp, dayOf, ms, iso, DAY, MIN } from '../model/time.js';
import { lang, t, f, line, Fmt, isArabic } from '../model/lang.js'; import { GENERAL, ways as allWays, color, has } from '../model/records.js'; import { en, forms, themes as THEMES, faces, lines as LINES } from '../shared.js'; import arAll from '../ar-all.json';
import { sound } from './sound.js'; import { libraryData, freshBook, ringsToday, pictures } from './books.js';

lang.ar = arAll; Object.assign(lang.en, en); lang.forms = forms;
const pc = window.pc, DEFAULTS = { sound: 'bell', repeatSeconds: 0, countdownMinutes: 60, pomodoroOn: false, restMinutes: 10, pomodoroRounds: 0, pomodoroGoesOn: true, ownWays: [], sheetKind: 'countdown', paceGoesPast: true, askAfterMinutes: 3, callBackMinutes: 10, ownReasons: [], ownerName: '', reviewOn: true, reviewHour: 9, readBooks: [], weekStart: 2, quickMode: 'countdown', keepAwake: true, language: 'en', linkLater: false, myWorlds: [], heatColor: '', dailyGoalHours: 6, theme: 'system', weeklyGoalHours: 30, defaultLessonHours: 2, worldOn: true, worldInSession: true, worldRests: true, worldMotion: 'normal', artStyle: 'automatic', revisionSpeed: 0,
  // of this laptop alone
  miniOnLeave: true, stay: true, login: false, toasts: true, keys: { toggle: 'CommandOrControl+Alt+Space', next: 'CommandOrControl+Alt+N', mini: 'CommandOrControl+Alt+M' }, plannedHours: 0, plannedDay: '', pausesOnSleep: true, changed: {}, first: true };
/** What the iPad calls them, and which ones both should have in common. */
const NAMES = { ownStudyWays: 'ownWays', ownPauseReasons: 'ownReasons', appLanguage: 'language' }, SHARED = new Set(['ownWays', 'ownReasons', 'ownerName', 'weekStart', 'dailyGoalHours', 'weeklyGoalHours', 'defaultLessonHours', 'readBooks', 'reviewOn', 'reviewHour', 'askAfterMinutes', 'callBackMinutes', 'paceGoesPast', 'restMinutes', 'pomodoroRounds', 'pomodoroGoesOn', 'revisionSpeed', 'heatColor', 'artStyle']);
const LISTS = new Set(['ownWays', 'ownReasons']);

export class App {
  constructor() { this.listeners = new Set(); this.page = 'home'; this.back = []; this.sheet = null; this.toasts = []; this.session = null; this.settings = { ...DEFAULTS }; this.places = {}; this.sync = { url: '', token: false, busy: false, last: 0, error: null, ipad: 0 }; this.window = { focus: true, seen: true, max: false, full: false }; this.offset = 0; this.now = Date.now(); this.mini = false; this.extra = []; this.dropping = false; }
  on(f) { this.listeners.add(f); return () => this.listeners.delete(f); }
  tell() { if (this.telling) return; this.telling = true; queueMicrotask(() => { this.telling = false; for (const f of [...this.listeners]) f(); }); }

  async start() {
    const d = await pc.load(); this.settings.ownerName = this.owner ?? ''; try { Object.assign(this.settings, JSON.parse(d.settings || '{}')); } catch { /* the first time */ } try { this.places = JSON.parse(d.places || '{}'); } catch { this.places = {}; } this.dress();
    this.store = new Store({ append: x => { const r = pc.append(x); if (r !== true) this.trouble(r); }, save: x => { const r = pc.save(x); if (r !== true) this.trouble(r); this.sendSoon(); }, live: x => pc.live(x) }, this.settings).load(d); this.store.on(() => this.changed());
    this.sync = { ...this.sync, ...(await pc.relay.has()) }; this.wire(); if (this.store.resumable) this.take(new Session({ store: this.store, settings: this.settings, outside: this.outside() }, { live: this.store.resumable })); this.heart = setInterval(() => this.beat(), 1000); this.beat(); if (!pc.testing) pc.login(this.settings.login); this.keys(); this.tell(); if (this.sync.token) this.look(true); const l = await pc.firstFiles(); if (l.length) this.files(l); return this;
  }
  trouble(why) { if (this.troubled) return; this.troubled = true; this.toast({ plain: true, icon: 'alert', title: t("This could not be written to the laptop's disk"), text: String(why).slice(0, 160), stay: true }); }
  changed() { while (this.store.celebrations.length) { const a = this.store.award(this.store.celebrations.shift().key); if (a) this.toast({ art: a.image, of: a.of, title: a.key?.startsWith('quest') ? t('Challenge complete!') : t('Achievement unlocked!'), text: a.title, more: a.detail, sound: true }); } this.tell(); }

  // MARK: settings

  set(k, v) { if (JSON.stringify(this.settings[k]) === JSON.stringify(v)) return; this.settings[k] = v; if (SHARED.has(k)) this.settings.changed = { ...this.settings.changed, [k]: Date.now() }; this.keep(); if (['language', 'theme', 'weekStart', 'heatColor'].includes(k)) { this.dress(); this.store.memo.clear(); this.store.rev++; } if (k === 'keys') this.keys(); if (k === 'login') pc.login(v); if (k === 'dailyGoalHours' || k === 'weeklyGoalHours') this.store.evaluate(true); this.tell(); }
  keep() { pc.settings(JSON.stringify(this.settings)); }
  async keys() { this.badKeys = pc.testing ? [] : await pc.keys(this.settings.keys); this.tell(); }
  /** The settings of the iPad: all of them the first time, later those that both share, unless this laptop changed one since. */
  adopt(b) {
    const v = b.settings ?? {}, at = ms(b.savedAt) || 0, first = this.settings.first; let any = false;
    for (const [k0, raw] of Object.entries(v)) { const k = NAMES[k0] ?? k0; if (!(k in DEFAULTS) || k === 'changed' || (!first && !SHARED.has(k)) || (this.settings.changed[k] ?? 0) > at) continue; const now = DEFAULTS[k]; let x = raw; try { x = LISTS.has(k) ? JSON.parse(raw) : k === 'readBooks' ? [...new Set([...this.settings.readBooks, ...String(raw).split(',').filter(Boolean)])] : typeof now === 'number' ? +raw : typeof now === 'boolean' ? raw === '1' : raw; } catch { continue; } if (typeof now === 'number' && !Number.isFinite(x)) continue; if (k === 'theme' && !this.themes.some(q => q.id === x)) continue; if (k === 'language' && !['en', 'ar'].includes(x)) x = 'en'; if (JSON.stringify(this.settings[k]) !== JSON.stringify(x)) { this.settings[k] = x; any = true; } }
    if (first) { this.settings.first = false; any = true; } if (any) { this.keep(); this.dress(); this.store.rev++; }
  }
  get themes() { return [...THEMES, ...this.extra, ...this.settings.myWorlds.map(themeOf)]; }
  /** A picture or a film of his own becomes the background. */
  async addWorld(path) { const w = await make(path); this.set('myWorlds', [...this.settings.myWorlds, w]); this.set('theme', w.id); return w; }
  changeWorld(id, patch) { this.settings.myWorlds = this.settings.myWorlds.map(w => w.id === id ? { ...w, ...patch } : w); this.keep(); if (this.settings.theme === id) this.dress(); this.tell(); }
  async dropWorld(id) { if (this.settings.theme === id) this.set('theme', 'system'); this.set('myWorlds', this.settings.myWorlds.filter(w => w.id !== id)); await pc.dropWorld(id); }
  get theme() { const x = this.themes.find(q => q.id === this.settings.theme) ?? THEMES[0]; if (x.id !== 'system') return x; const h = new Date().getHours(); return THEMES.find(q => q.id === (h >= 7 && h < 18 ? 'light' : 'dark')); }
  get pixel() { return this.settings.artStyle === 'pixel' || (this.settings.artStyle === 'automatic' && !!this.theme.pixel); }
  dress() {
    lang.code = this.settings.language === 'ar' ? 'ar' : 'en'; calendar.weekStart = this.settings.weekStart || 2; const x = this.theme, r = document.documentElement, s = r.style, face = { bricolage: ['Bric', 1], kufi: ['Kufi', 1.04], cinzel: ['Cinzel', 0.94], fraunces: ['Fraunces', 1], instrument: ['Instrument', 1.16], chakra: ['Chakra', 1.02], maru: ['Maru', 1], silkscreen: ['Silk', 0.8] }[x.face] ?? ['Bric', 1];
    r.lang = lang.code; r.dir = isArabic() ? 'rtl' : 'ltr'; r.classList.toggle('light', x.scheme === 'light'); for (const [k, v] of Object.entries({ '--bg': x.bg, '--card': x.card, '--accent': x.accent, '--on': onto(x.accent), '--heat': this.settings.heatColor || x.heat, '--r': Math.min(22, x.radius ?? 18) + 'px', '--face': face[0] })) s.setProperty(k, v); this.worldMark = x.id;
  }

  // MARK: where he is

  go(page, o = null) { if (page === this.page && !o) return; this.back.push([this.page, this.at]); if (this.back.length > 20) this.back.shift(); this.page = page; this.at = o; this.menu = null; this.tell(); if (page === 'library') this.enter(o); }
  goBack() { const b = this.back.pop() ?? ['home', null]; this.page = b[0]; this.at = b[1]; this.tell(); }
  /** Out of the library, to where he came from. */
  leave() { this.page = 'home'; this.back = []; this.at = null; this.libraryReady = false; this.tell(); }
  open(name, o = {}) { this.sheet = { name, ...o, id: Math.random() }; this.tell(); }
  close() { this.sheet = null; this.tell(); }
  toast(x) { const q = { ...x, id: Math.random() }; this.toasts.push(q); if (x.sound && !this.session) sound.play('chime', 0.5); if (!x.stay) setTimeout(() => this.drop(q.id), x.time ?? 5200); this.tell(); return q.id; }
  drop(id) { this.toasts = this.toasts.filter(q => q.id !== id); this.tell(); }

  // MARK: studying

  outside() { return { ring: k => this.ring(k), beep: () => sound.play(this.settings.sound === 'none' ? null : 'beep'), quiet: () => sound.stop(), changed: () => { this.push(); this.tell(); }, sent: () => this.sendSoon(), over: () => { this.session = null; this.push(); this.tell(); } }; }
  begin(o) { if (this.session) return; const s = new Session({ store: this.store, settings: this.settings, outside: this.outside() }, o); this.take(s); }
  take(s) { this.session = s; this.sheet = null; this.page = 'home'; this.back = []; this.called = 0; this.beat(); this.push(); this.tell(); }
  start_(subject, mode = this.settings.quickMode, o = {}) { const s = subject ?? this.store.general(); this.begin({ subject: s, mode, countdown: this.settings.countdownMinutes * 60, ways: [], ...o }); }
  ring(kind) {
    const s = this.session, w = { rest: t('Time for a break'), ready: t('The break is over'), study: t('The next round has begun'), past: t('The bell. You may go on'), end: t('The bell') }[kind ?? 'rest'] ?? t('The bell'); sound.play(this.settings.sound === 'none' ? null : kind === 'study' ? 'chime' : this.settings.sound === 'chime' ? 'chime' : 'bell'); pc.flash(); if (this.settings.toasts && !(this.window.focus && this.window.seen)) pc.tell({ title: w, body: s ? line([s.reading?.title ?? s.engine.subject.name, Fmt.duration(s.engine.active)]) : '' }); this.push(); this.tell();
  }
  /** Once a second: the clock, the calls back, and what the taskbar shows. */
  beat() {
    const now = clock.now(), day = dayOf(this.now); this.now = now; if (dayOf(now) !== day) { this.store.touch(); this.offset = 0; if (this.settings.theme === 'system') this.dress(); } if (this.settings.theme === 'system' && this.theme.id !== this.worldMark) this.dress();
    const s = this.session; if (s) { s.tick(); if (this.session) { const e = s.engine, stop = e.pausedAt && !s.rest && !s.ending && this.settings.callBackMinutes ? Math.floor(e.standing / (this.settings.callBackMinutes * 60)) : 0; if (stop > this.called) { this.called = stop; sound.play('knock'); if (this.settings.toasts) pc.tell({ title: f('%@ since you stopped', Fmt.duration(e.standing)), body: t('Come back to it. The clock is waiting.') }); } if (!e.pausedAt) this.called = 0; this.push(); } }
    else if (now % MIN < 1000) for (const r of ringsToday(this, now)) if (this.settings.toasts) pc.tell({ title: r.title, body: r.body, go: { page: 'library', at: { open: r.book } } });
    if (this.sync.token && now - (this.looked ?? 0) > (this.window.focus ? 4 : 20) * MIN) this.look();
  }
  /** The taskbar, the tray and the small window. */
  push() {
    const s = this.session, e = s?.engine, words = { open: t('Open SlidePace'), start: t('New session'), toggle: s && (e.paused || s.rest) ? t('Resume') : t('Pause'), next: t('Next slide'), end: t('End'), mini: t('Small window'), quit: t('Quit') }; if (!s) { pc.state({ session: false, words, title: '', stay: this.settings.stay }); pc.mini(false); return; }
    const rest = s.rest, text = rest ? Fmt.countdown(s.restLeft) : e.text; pc.state({ session: true, paused: e.paused || !!rest, over: e.over || e.past, slides: e.hasSlides, progress: rest ? 1 - s.restLeft / Math.max(1, rest.length) : e.progress, title: `${text}  ${s.reading?.title ?? e.subject.name}`, awake: this.settings.keepAwake && !e.paused && !rest, words, stay: this.settings.stay }); if (this.mini) this.pushMini();
  }
  pushMini() { const s = this.session; if (!s) return; const e = s.engine, x = this.theme, sub = s.reading ? { icon: 'books', color: s.reading.cloth ?? '#7a3b1e', name: s.reading.title } : { icon: this.icon(e.subject), color: color(this.store.subject(e.subject.id)?.colorIndex ?? e.subject.colorIndex), name: e.subject.name }; pc.miniState({ ...sub, pixel: this.pixel, theme: x.id, back: cardOf(x.id), face: document.documentElement.style.getPropertyValue('--face'), light: x.scheme === 'light', dir: document.documentElement.dir, live: { slides: e.hasSlides, paused: e.paused, complete: e.complete, past: e.past, over: e.over, stop: e.stopwatch, rest: s.rest, at: clock.now(), active: e.active, lap: e.lap, target: e.target, running: e.since !== null }, tag: s.pomodoro ? f(s.pomodoro.rounds ? 'Round %@ of %@' : 'Round %@', Fmt.num(s.round), Fmt.num(s.pomodoro.rounds)) : s.perSlide ? t('My pace') : e.hasSlides ? f('Slide %@', Fmt.num(e.slide)) : e.stopwatch ? t('Stopwatch') : t('Countdown'), foot: this.footOf(s), words: { rest: t('Break'), paused: t('Paused'), done: t('Done') } }); }
  footOf(s) { const e = s.engine; if (s.rest) return s.rest.over ? t('Ready when you are') : f('Study at %@', at(s.rest.startedAt + s.rest.length * 1000)); if (e.paused && !e.complete) return e.pausedFor ? (this.reason(e.pausedFor)?.title ?? '') : t('Paused'); if (e.ringsAt) return f(s.pomodoro ? 'Break at %@' : 'Rings at %@', at(e.ringsAt)); if (e.past) return t('Past the bell'); if (e.hasSlides) return f('%@ a slide', Fmt.clock(e.target)); return f('%@ today', Fmt.duration(s.today)); }
  reason(n) { return this.store.reasons?.(n) ?? null; }
  wire() {
    pc.onWindow(w => { const was = this.window; this.window = w; document.body.classList.toggle('away', !w.seen); if (this.session && this.settings.miniOnLeave && was.seen && !w.seen) pc.mini(true); if (w.focus && !was.focus && this.sync.token && Date.now() - (this.looked ?? 0) > MIN) this.look(); this.tell(); });
    pc.onMini(v => { this.mini = v; if (v) this.pushMini(); this.tell(); }); pc.onDo(w => this.do(w)); pc.onGo(g => this.go(g.page, g.at)); pc.onFiles(l => this.files(l)); pc.onPower(w => this.power(w)); addEventListener('beforeunload', () => { this.session?.save(); });
  }
  do(w) { const s = this.session; if (w === 'new') { if (!s) this.open('new'); return; } if (!s) return; if (w === 'toggle') s.toggle(); else if (w === 'next') { if (s.engine.hasSlides) s.next(); else if (s.perSlide) s.count(s.done + 1); } else if (w === 'end') this.finish(); this.push(); this.tell(); }
  finish() { const s = this.session; if (!s || this.sheet?.name === 'end') return; s.hold(); this.open('end'); }
  /** The laptop slept: that was a stop, and it is counted as one. */
  power(w) { const s = this.session; if (!s || s.rest || !this.settings.pausesOnSleep) return; if (w === 'sleep' && !s.engine.paused) { s.engine.pause(); this.slept = true; s.save(); } else if (w === 'wake' && this.slept) { this.slept = false; this.toast({ plain: true, icon: 'moon', title: t('The laptop was asleep, so the clock stood still'), text: t('Go on when you are back.') }); } this.tell(); }

  // MARK: small things

  icon(s) { return s ? s.icon ?? iconFor(s.id === GENERAL ? '' : s.name, s.id === GENERAL) : 'books'; }
  get ways() { return allWays(this.settings.ownWays); }
  /** The hours he said he has today. */
  get hours() { return this.settings.plannedDay === stamp(this.now) && this.settings.plannedHours ? this.settings.plannedHours : this.settings.dailyGoalHours; }
  setHours(h) { this.settings.plannedHours = h; this.settings.plannedDay = stamp(this.now); this.keep(); this.store.makeChallenge(h); }
  say(offset = this.offset) { const l = [...LINES, ...(this.store.content?.quotes ?? [])], d = Math.floor((dayOf(this.now) - new Date(this.now).getTimezoneOffset() * 6e4) / DAY) + 719163; return t(l[(((d + offset) % l.length) + l.length) % l.length]); }
  async files(l) { this.dropped = l; if (this.session) this.open('turn', { files: l }); else this.open('new', { files: l }); }
  place(name, file) { if (!name || !file) return; this.places = { ...this.places, [name.toLowerCase()]: file }; pc.places(JSON.stringify(this.places)); }
  placeOf(name) { return name ? this.places[name.toLowerCase()] ?? null : null; }

  // MARK: the library

  async enter(o = {}) { this.libraryReady = false; const first = localStorage.getItem('gate') !== stamp(this.now); localStorage.setItem('gate', stamp(this.now)); await pc.library(JSON.stringify(await libraryData(this, { gate: pc.testing && !o?.gate ? 'none' : first ? 'gate' : 'ajar', ...o }))); this.libraryReady = Math.random(); this.tell(); }
  get fresh() { return freshBook(this, this.now); }

  // MARK: the iPad. The laptop writes one file of its own and reads the iPad's; neither ever writes over the other.

  why(e) { return { link: t('The link should look like https://script.google.com/macros/s/…/exec'), token: t('The token is missing.'), locked: t('Windows could not lock the token away.'), unauthorized: t('The token is not the right one.'), offline: t('No internet, or the link does not answer.'), slow: t('Google took too long. It is tried again by itself.'), 'no answer': t('The relay did not answer. Check the link (it ends with /exec).'), 'not found': t('The iPad has not saved a backup in Google Drive yet.'), 'not a backup': t('This is not a SlidePace backup file.') }[e] ?? e; }
  /** Link and token go to the main process, are locked away there, and are tried out. Then everything from the iPad comes over. */
  async connect(url, token) {
    const r = await pc.relay.set(url, token); if (!r.ok) return { ok: false, text: this.why(r.error) }; Object.assign(this.sync, await pc.relay.has(), { error: null });
    this.owned = false; this.set('linkLater', true); const before = this.store.sessions.length, sec = this.store.seconds(); while (this.sync.busy) await new Promise(q => setTimeout(q, 100)); await this.look(true); const e = this.sync.error; this.tell(); return e && e !== 'not found' ? { ok: false, text: this.why(e) } : { ok: true, sessions: this.store.sessions.length - before, hours: this.store.seconds() - sec };
  }

  sendSoon() { if (!this.sync.token || this.muteSend) return; clearTimeout(this.sending); this.sending = setTimeout(() => this.send(), 4000); }
  /** Once in every run what is already in the laptop's file comes in first, so that a new installation can never empty it. */
  async own() { if (this.owned) return true; const r = await pc.relay.call('get', 'SlidePace-laptop.json'); if (r.ok) { try { this.quiet(() => this.store.merge(JSON.parse(r.content), { mine: true })); } catch { return false; } } else if (r.error !== 'not found') { this.sync.error = r.error; return false; } this.owned = true; return true; }
  quiet(f) { this.muteSend = true; try { return f(); } finally { this.muteSend = false; } }
  async send() {
    if (!this.sync.token) return; if (this.sync.busy) return this.sendSoon(); this.sync.busy = true; this.tell(); try { if (!(await this.own())) return; const text = JSON.stringify({ ...this.store.laptopFile(), settings: {} }), mark = text.replace(/"savedAt":"[^"]*"/, ''); if (mark !== this.sent && (this.store.mine.size || this.store.edits.size)) { const r = await pc.relay.call('save', 'SlidePace-laptop.json', text); if (!r.ok) { this.sync.error = r.error; clearTimeout(this.sending); this.sending = setTimeout(() => this.send(), 5 * MIN); return; } this.sent = mark; } await this.sendBooks(); this.sync.error = null; this.sync.last = Date.now(); } finally { this.sync.busy = false; this.tell(); }
  }
  async look(force = false) {
    if (!this.sync.token || this.sync.busy) return null; this.looked = Date.now(); this.sync.busy = true; this.tell(); let r = null; try { if (!(await this.own())) return null; const q = await pc.relay.call('get', 'SlidePace-backup.json'); if (!q.ok) { this.sync.error = q.error; return null; } let b; try { b = JSON.parse(q.content); } catch { this.sync.error = 'not a backup'; return null; } if (b?.app !== 'SlidePace') { this.sync.error = 'not a backup'; return null; } this.sync.error = null; this.sync.last = Date.now(); if (b.savedAt === this.seenBackup && !force) return { total: 0 }; this.seenBackup = b.savedAt; this.sync.ipad = ms(b.savedAt); r = this.quiet(() => { const x = this.store.merge(b); this.adopt(b); return x; }); await this.fetchBooks(); await this.fetchPictures(b.settings?.ownPictures); return r; } finally { this.sync.busy = false; if (r?.total) this.sendSoon(); this.tell(); }
  }
  async sendBooks() { const sent = JSON.parse(localStorage.getItem('booksSent') || '{}'); for (const b of this.store.books) { if (!this.store.mine.has(b.id) || b.gone || (!has(b.front) && !has(b.spine))) continue; const mark = `${b.front ?? 0}.${b.spine ?? 0}`; if (sent[b.id] === mark) continue; const one = async s => has(b[s]) ? base64(await pc.picture('books', `${b.id}-${s}.jpg`)) : undefined, r = await pc.relay.call('save', `SlidePace-book-${b.id}.json`, JSON.stringify({ app: 'SlidePace', book: b, front: await one('front'), spine: await one('spine') })); if (!r.ok) return; sent[b.id] = mark; localStorage.setItem('booksSent', JSON.stringify(sent)); localStorage.setItem('booksHere', JSON.stringify({ ...JSON.parse(localStorage.getItem('booksHere') || '{}'), [b.id]: mark })); } }
  async fetchBooks() { const here = JSON.parse(localStorage.getItem('booksHere') || '{}'); for (const b of this.store.books) { if (b.gone || (!has(b.front) && !has(b.spine)) || here[b.id] === `${b.front ?? 0}.${b.spine ?? 0}`) continue; const r = await pc.relay.call('get', `SlidePace-book-${b.id}.json`); if (!r.ok) continue; try { const p = JSON.parse(r.content); if ((p.book.front ?? 0) !== (b.front ?? 0) || (p.book.spine ?? 0) !== (b.spine ?? 0)) continue; for (const s of ['front', 'spine']) if (p[s]) await pc.keepPicture('books', `${b.id}-${s}.jpg`, bytes(p[s])); here[b.id] = `${b.front ?? 0}.${b.spine ?? 0}`; localStorage.setItem('booksHere', JSON.stringify(here)); } catch { /* another time */ } } }
  /** The covers he chose on the iPad and the backgrounds he made there. What he chose on this laptop stays as it is. */
  async fetchPictures(listed) {
    if (typeof listed !== 'string') return; const here = JSON.parse(localStorage.getItem('picturesHere') || '{}'), there = Object.fromEntries(listed.split(';').map(e => e.split('=')).filter(e => e.length === 2 && e[1])), covers = new Set(await pc.pictures('covers')), month = n => /^cover-(\d{4}-\d\d)$/.exec(n)?.[1]; let n = 0;
    for (const name of Object.keys(here)) if (!(name in there)) { if (month(name)) { await pc.dropPicture('covers', month(name) + '.jpg'); n++; } delete here[name]; }
    for (const [name, mark] of Object.entries(there)) {
      const m = month(name); if (here[name] === mark || !(m || /^my-[a-z0-9]{4,12}$/.test(name)) || (!(name in here) && (m ? covers.has(m + '.jpg') : this.settings.myWorlds.some(w => w.id === name)))) continue; const r = await pc.relay.call('get', `SlidePace-picture-${name}.json`); if (!r.ok) continue;
      try { const p = JSON.parse(r.content); if (p.name !== name) continue; const files = Object.fromEntries(Object.entries(p.files).map(([k, v]) => [k, bytes(v)])); if (m) await pc.keepPicture('covers', m + '.jpg', files['cover.jpg']); else { const w = await takeOver(name, p.world, files); this.set('myWorlds', [...this.settings.myWorlds.filter(q => q.id !== name), w]); } here[name] = mark; n++; } catch { /* another time */ }
    }
    localStorage.setItem('picturesHere', JSON.stringify(here)); if (n) { window.monthPictures = await pictures(this.now); this.tell(); }
  }
}

export const at = x => { const d = new Date(x); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
/** Black or white, whichever can be read on it. */
export const onto = c => { const n = parseInt(c.slice(1), 16), l = v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }, L = 0.2126 * l(n >> 16) + 0.7152 * l(n >> 8 & 255) + 0.0722 * l(n & 255); return L > 0.36 ? '#10121a' : '#ffffff'; };
const base64 = b => { if (!b) return undefined; let s = ''; const u = new Uint8Array(b); for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); return btoa(s); }, bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
import { suits, oldNames } from '../shared.js';
let there = new Set(); export const setArt = l => { there = new Set(l); }; export const hasArt = n => there.has(oldNames[n] ?? n); export const artName = n => oldNames[n] ?? n;
export function iconFor(name, general) { if (general) return 'books'; const n = name.toLowerCase(), words = new Set(n.split(/[^\p{L}]+/u)); for (const [pictures, parts] of suits) if (parts.some(p => p.length <= 3 ? words.has(p) : n.includes(p))) { const p = pictures.find(hasArt); if (p) return p; } return 'medal'; }
export { t, f, line, Fmt, clock, iso, faces };

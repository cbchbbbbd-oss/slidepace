// What the whole app stands on: the records, the settings, the session that is on, and the way to the iPad.
import { bell, bellWords } from './notice.js'; import { make, themeOf, cardOf } from './myworld.js';
import { Store } from '../model/store.js'; import '../model/planning.js'; import '../model/timetable/plan.js'; import '../model/coffee.js'; import '../model/log.js'; import { longOf, stage } from '../model/roads.js'; import '../model/trips.js'; import { Session } from '../model/session.js'; import { clock, calendar, stamp, dayOf, ms, iso, DAY, MIN } from '../model/time.js'; import { comingCalls, readTimes, keepTimes, dayThere, addDay } from '../model/prayer.js';
import { lang, t, f, line, Fmt, isArabic } from '../model/lang.js'; import { GENERAL, ways as allWays, color, has } from '../model/records.js'; import { en, forms, themes as THEMES, faces, lines as LINES } from '../shared.js'; import arAll from '../ar-all.json';
import { sound } from './sound.js'; import * as calm from './calm.js'; import { libraryData, freshBook, ringsToday } from './books.js'; import { standing, brought } from './standing.js'; import { Pair } from './pair.js'; import { Forest } from './forest.js'; import { eveningCall } from './mygoals.js'; import { LOOK, FACES, sizeOf, faceOn } from './minifaces.jsx'; import { worldOf } from './miniworlds.jsx'; import { stagesOf } from '../model/pomodoro.js'; import { coverOf } from './minimore.jsx'; import { DESK, deskOf, deskDo } from './deskdata.js';

lang.ar = arAll; Object.assign(lang.en, en); lang.forms = forms;
const pc = window.pc, DEFAULTS = { sound: 'bell', repeatSeconds: 0, countdownMinutes: 60, pomodoroOn: false, restMinutes: 10, longRestEvery: 0, longRestMinutes: 30, thoughtsDone: '', pomodoroRounds: 0, pomodoroGoesOn: true, ownWays: [], sheetKind: 'countdown', studyLook: 'road', appIcon: 'bronze', roadPick: '', roadNames: true, roadClock: true, roadCorner: '', longHours: 5, longPick: 'silk', longRest: 10, paceGoesPast: false, askAfterMinutes: 3, awayMinutes: 20, callBackMinutes: 10, ownReasons: [], ownerName: '', reviewOn: true, reviewHour: 9, readBooks: [], weekStart: 2, quickMode: 'countdown', keepAwake: true, language: 'en', linkLater: false, myWorlds: [], heatColor: '', dailyGoalHours: 6, classDayHours: 3, theme: 'system', weeklyGoalHours: 30, defaultLessonHours: 2, worldOn: true, worldInSession: true, worldRests: true, worldMotion: 'normal', worldGrows: true, artStyle: 'automatic', revisionSpeed: 0, scheduleOn: true, realmNews: false, shelf: {}, streakKind: 'time', streakMinutes: 15, streakSlides: 20, streakRest: '', heatSpan: 'year', heatSubject: '', heatTint: 'theme', heatPlace: 'outside', heatFrom: '', heatTo: '', prayerOn: false, prayerEarly: 0,
  // of this laptop alone
  forestOn: true, forestSince: 0, forestPlanted: {}, forestShared: false, foldSubjects: false, foldToday: false, foldGoals: false, foldQuests: false, foldWeek: false, alarm: 'marimba', alarmVolume: 100, calmSound: 'none', calmVolume: 50, miniOnLeave: true, miniLook: {}, miniScale: 1, stay: true, login: false, toasts: true, desk: DESK, notices: 'all', goalCall: true, goalCallAt: 21 * 60, goalCalled: '', keys: { toggle: 'CommandOrControl+Alt+Space', next: 'CommandOrControl+Alt+N', mini: 'CommandOrControl+Alt+M' }, plannedHours: 0, plannedDay: '', pausesOnSleep: true, changed: {}, first: true };
/** What the iPad calls them, and which ones both should have in common. */
const NAMES = { ownStudyWays: 'ownWays', ownPauseReasons: 'ownReasons', appLanguage: 'language' }, SHARED = new Set(['ownWays', 'ownReasons', 'ownerName', 'weekStart', 'dailyGoalHours', 'classDayHours', 'weeklyGoalHours', 'defaultLessonHours', 'readBooks', 'reviewOn', 'reviewHour', 'askAfterMinutes', 'callBackMinutes', 'paceGoesPast', 'restMinutes', 'pomodoroRounds', 'pomodoroGoesOn', 'revisionSpeed', 'heatColor', 'artStyle', 'studyLook', 'roadPick', 'roadNames', 'longHours', 'longPick', 'longRest']);
const LISTS = new Set(['ownWays', 'ownReasons']);

export class App {
  constructor() { this.listeners = new Set(); this.page = 'home'; this.back = []; this.sheet = null; this.toasts = []; this.session = null; this.settings = { ...DEFAULTS }; this.places = {}; this.sync = { url: '', token: false, busy: false, last: 0, error: null, ipad: 0 }; this.window = { focus: true, seen: true, max: false, full: false }; this.offset = 0; this.now = Date.now(); this.mini = false; this.extra = []; this.dropping = false; }
  on(f) { this.listeners.add(f); return () => this.listeners.delete(f); }
  tell() { if (this.telling) return; this.telling = true; queueMicrotask(() => { this.telling = false; for (const f of [...this.listeners]) f(); this.deskSoon(); }); }
  /** The cards on the desktop hear of every change a moment later, and only when something on them is different. */
  deskSoon() { if (this.deskDue || !this.store || (!this.settings.desk?.on && !this.deskSaid)) return; this.deskDue = setTimeout(() => { this.deskDue = null; if (!this.settings.desk?.on) { this.deskSaid = null; pc.desk(null); return; } const s = deskOf(this), mark = JSON.stringify(s); if (mark !== this.deskSaid) { this.deskSaid = mark; pc.desk(s); } }, 200); }

  async start() {
    const d = await pc.load(); this.settings.ownerName = this.owner ?? ''; this.had = new Set(); try { const s = JSON.parse(d.settings || '{}'); this.had = new Set(Object.keys(s)); Object.assign(this.settings, s); } catch { /* the first time */ } try { this.places = JSON.parse(d.places || '{}'); } catch { this.places = {}; } if (this.had.size && !this.had.has('alarm') && this.settings.sound === 'none') this.settings.alarm = 'none'; this.dress();
    this.store = new Store({ append: x => { const r = pc.append(x); if (r !== true) this.trouble(r); }, save: x => { const r = pc.save(x); if (r !== true) this.trouble(r); if (!this.muteSend) this.sendSoon(); }, live: x => pc.live(x) }, this.settings).load(d); this.store.on(() => this.changed());
    this.sync = { ...this.sync, ...(await pc.relay.has()) }; await this.pairUp(d.twin); await this.forestUp(); this.wire(); if (this.store.resumable) this.take(new Session({ store: this.store, settings: this.settings, outside: this.outside() }, { live: this.store.resumable })); this.heart = setInterval(() => this.beat(), 1000); this.beat(); if (!pc.testing) pc.login(this.settings.login); this.keys(); this.tell(); if (this.sync.token) this.look(true); const l = await pc.firstFiles(); if (l.length) this.files(l); return this;
  }
  trouble(why) { if (this.troubled) return; this.troubled = true; this.toast({ plain: true, icon: 'alert', title: t("This could not be written to the laptop's disk"), text: String(why).slice(0, 160), stay: true }); }
  /** The page at the end of a long journey is open: what he has won waits until he has read it, so that nothing lies on his numbers. */
  get arriving() { const s = this.session; return !!s?.banked && !!s.pomodoro?.road && !s.read; }
  /** What can be seen of the notices now. */
  get said() { return this.arriving ? this.toasts.filter(x => x.kind !== 'won') : this.toasts; }
  changed() { if (this.arriving !== this.arrivingWas) { this.arrivingWas = this.arriving; this.turnToasts(); } while (this.store.celebrations.length && !this.arriving) { const a = this.store.award(this.store.celebrations.shift().key), mute = !this.settings.realmNews && a?.key?.startsWith('home-'); if (a && !mute) this.toast({ kind: 'won', go: a.key?.startsWith('quest') ? 'home' : 'awards', art: a.image, of: a.of, label: a.key?.startsWith('quest') ? t('Challenge complete') : t('Achievement unlocked'), title: a.title, text: a.detail, sound: true, great: ['quest-day', 'quest-7', 'day-12', 'goal-month', 'run-60', 'pile-0', 'eve'].includes(a.key) || !!a.key?.startsWith('home-') }); } this.tell(); }

  // MARK: settings

  set(k, v) { if (JSON.stringify(this.settings[k]) === JSON.stringify(v)) return; this.settings[k] = v; if (k === 'notices') { this.toasts = this.toasts.filter(x => this.lets(x)); this.turnToasts(); } if (SHARED.has(k)) this.settings.changed = { ...this.settings.changed, [k]: Date.now() }; if (k === 'theme') this.settings.heatColor = ''; this.touchedAt = Date.now(); this.keep(); if (k === 'calmSound' || k === 'calmVolume') this.calm(true); if (['language', 'theme', 'weekStart', 'heatColor'].includes(k)) { this.dress(); this.store.memo.clear(); this.store.rev++; } if (k === 'keys') this.keys(); if (k === 'login') pc.login(v); if (k === 'dailyGoalHours' || k === 'weeklyGoalHours') this.store.evaluate(true); this.tell(); }
  keep() { pc.settings(JSON.stringify(this.settings)); }
  async keys() { this.badKeys = pc.testing ? [] : await pc.keys(this.settings.keys); this.tell(); }
  /** The settings of the iPad: all of them the first time, later those that both share, unless this laptop changed one since. */
  adopt(b) {
    const v = b.settings ?? {}, at = ms(b.savedAt) || 0, first = this.settings.first; let any = false;
    for (const [k0, raw] of Object.entries(v)) { const k = NAMES[k0] ?? k0; if (!(k in DEFAULTS) || k === 'changed' || (!first && !SHARED.has(k)) || (this.settings.changed[k] ?? 0) > at) continue; const now = DEFAULTS[k]; let x = raw; try { x = LISTS.has(k) ? JSON.parse(raw) : k === 'readBooks' ? [...new Set([...this.settings.readBooks, ...String(raw).split(',').filter(Boolean)])] : typeof now === 'number' ? +raw : typeof now === 'boolean' ? raw === '1' : raw; } catch { continue; } if (typeof now === 'number' && !Number.isFinite(x)) continue; if (k === 'theme' && !this.themes.some(q => q.id === x)) continue; if (k === 'language' && !['en', 'ar'].includes(x)) x = 'en'; if (JSON.stringify(this.settings[k]) !== JSON.stringify(x)) { this.settings[k] = x; any = true; } }
    if (first) { this.settings.first = false; any = true; } if (any) { this.keep(); this.dress(); this.store.rev++; }
  }
  get themes() { const x = new Map(this.extra.map(t => [t.id, t])); return [...THEMES.map(t => x.get(t.id) ?? t), ...this.extra.filter(t => !THEMES.some(k => k.id === t.id)), ...this.settings.myWorlds.map(themeOf)]; }
  /** A picture or a film of his own becomes the background. */
  async addWorld(path) { const w = await make(path); this.set('myWorlds', [...this.settings.myWorlds, w]); this.set('theme', w.id); return w; }
  changeWorld(id, patch) { this.settings.myWorlds = this.settings.myWorlds.map(w => w.id === id ? { ...w, ...patch } : w); this.touchedAt = Date.now(); this.keep(); if (this.settings.theme === id) this.dress(); this.tell(); }
  async dropWorld(id) { if (this.settings.theme === id) this.set('theme', 'system'); this.set('myWorlds', this.settings.myWorlds.filter(w => w.id !== id)); await pc.dropWorld(id); }
  get theme() { const x = this.themes.find(q => q.id === this.settings.theme) ?? THEMES[0]; if (x.id !== 'system') return x; const h = new Date().getHours(); return THEMES.find(q => q.id === (h >= 7 && h < 18 ? 'light' : 'dark')); }
  get pixel() { return this.settings.artStyle === 'pixel' || (this.settings.artStyle === 'automatic' && !!this.theme.pixel); }
  dress() {
    lang.code = this.settings.language === 'ar' ? 'ar' : 'en'; calendar.weekStart = this.settings.weekStart || 2; const x = this.theme, r = document.documentElement, s = r.style, face = { bricolage: ['Bric', 1], kufi: ['Kufi', 1.04], cinzel: ['Cinzel', 0.94], fraunces: ['Fraunces', 1], instrument: ['Instrument', 1.16], chakra: ['Chakra', 1.02], maru: ['Maru', 1], silkscreen: ['Silk', 0.8] }[x.face] ?? ['Bric', 1];
    r.lang = lang.code; r.dir = isArabic() ? 'rtl' : 'ltr'; r.classList.toggle('light', x.scheme === 'light'); r.classList.toggle('pixels', x.face === 'silkscreen'); for (const [k, v] of Object.entries({ '--bg': x.bg, '--card': x.card, '--accent': x.accent, '--on': onto(x.accent), '--heat': this.settings.heatColor || x.heat, '--r': Math.min(22, x.radius ?? 18) + 'px', '--face': face[0] })) s.setProperty(k, v); this.worldMark = x.id;
  }

  // MARK: where he is

  go(page, o = null) { if (page === this.page && !o) return; this.back.push([this.page, this.at]); if (this.back.length > 20) this.back.shift(); this.page = page; this.at = o; this.menu = null; this.tell(); if (page === 'library') this.enter(o); }
  goBack() { const b = this.back.pop() ?? ['home', null]; this.page = b[0]; this.at = b[1]; this.tell(); }
  /** Out of the library, to where he came from. */
  leave() { this.page = 'home'; this.back = []; this.at = null; this.libraryReady = false; this.tell(); }
  open(name, o = {}) { this.sheet = { name, ...o, id: Math.random() }; this.tell(); }
  close() { this.sheet = null; this.tell(); }
  /** What he lets drop down: everything, only what matters (the bell, an answer to what he pressed), or nothing. That something could not be written is always said. */
  lets(x) { const n = this.settings.notices; return n === 'all' || x.icon === 'alert' || (n === 'few' && (x.bell || x.calls || (!!x.plain && x.kind !== 'study'))); }
  toast(x) { if (!this.lets(x)) return null; const q = { ...x, id: Math.random() }; q.id = this.toastCount = (this.toastCount ?? 0) + 1; this.toasts.push(q); if (this.toasts.length > 6) this.toasts.splice(this.toasts.findIndex(y => !y.stay), 1); if (x.sound && !this.session) sound.play('chime', 0.5); this.turnToasts(); this.tell(); return q.id; }
  /** Only the one in front grows old, and only while he can see it: behind it the others wait their turn. */
  turnToasts() { clearTimeout(this.toastEnd); const x = this.said.at(-1); if (x && !x.stay && !this.toastHeld && this.window.seen) this.toastEnd = setTimeout(() => this.drop(x.id), this.said.length > 1 ? 3600 : x.time ?? 5200); }
  holdToasts(v) { this.toastHeld = v; this.turnToasts(); }
  /** Said on the desktop, in the colours he has chosen. */
  onDesk(m) { if (!this.lets(m)) return; const x = this.theme, r = document.documentElement; pc.tell({ ...m, look: { lang: r.lang, dir: r.dir, light: x.scheme === 'light', card: x.card, accent: x.accent, on: r.style.getPropertyValue('--on') } }); }
  drop(id) { this.toasts = this.toasts.filter(q => q.id !== id); this.turnToasts(); this.tell(); }

  // MARK: studying

  outside() { return { before: () => { this.realmWas ??= standing(this); }, ring: k => this.ring(k), beep: () => sound.play(this.settings.alarm === 'none' ? null : 'beep'), quiet: () => sound.stop(), changed: () => { this.push(); this.tell(); }, sent: () => { this.plantNow(); this.sendSoon(); }, over: () => { this.session = null; this.push(); this.tell(); this.fromStudy(); } }; }
  /** What the last sitting has brought his kingdom: told here only if he asked for it, otherwise inside the kingdom. */
  fromStudy() { const was = this.realmWas; this.realmWas = null; if (was && this.settings.realmNews) setTimeout(() => { const b = brought(this, was); if (b) this.toast({ kind: 'won', art: 'castle', go: 'realm', title: b.title, text: b.text, time: 7000 }); }, 900); }
  begin(o) { if (this.session) return; this.realmWas = null; const s = new Session({ store: this.store, settings: this.settings, outside: this.outside() }, o); this.take(s); }
  /** Which way the light goes: the painted roads or the sky, beginning with the one he picked. */
  pave(look, pick) {
    const e = this.session?.engine, plan = this.session?.pomodoro; if (!e) return; if (look && plan) plan.road = pick && longOf(pick) ? pick : undefined; look ??= plan?.road ? 'road' : this.settings.studyLook; pick ??= plan?.road ?? this.settings.roadPick; const was = e.road; e.road = look === 'dial' ? null : this.store.roadsFor(look, e.startedAt, pick, !!plan?.anew && this.session.round === 1); e.stages = plan?.road ? stagesOf(plan, this.session.round) : 0; if (String(was) !== String(e.road)) this.session.save(); this.tell(); }
  take(s) { this.session = s; if (!s.engine.road) this.pave(); this.sheet = null; this.page = 'home'; this.back = []; this.called = 0; this.beat(); this.push(); this.tell(); }
  start_(subject, mode = this.settings.quickMode, o = {}) { const s = subject ?? this.store.general(); this.begin({ subject: s, mode, countdown: this.settings.countdownMinutes * 60, ways: [], ...o }); }
  /** The hour of prayer: the clock stopped for it, or it was called within the last five minutes. Then no tune is played, only drops of water, and what sounds under the study is still. */
  get atCall() { const e = this.session?.engine; return !!e?.prayer && e.complete || this.settings.prayerOn && comingCalls(this.now - 5 * MIN, this.prayerTable, 1)[0]?.at <= this.now; }
  ring(kind) {
    if (kind === 'study') sound.play(this.settings.alarm === 'none' ? null : this.atCall ? 'knock' : 'chime'); else sound.ring(this.settings.alarm === 'none' ? 'none' : this.atCall ? 'call' : this.settings.alarm, this.settings.alarmVolume / 100); pc.flash(); if (!(this.window.focus && this.window.seen)) { if (this.settings.toasts) bell(this, kind); if (this.settings.miniOnLeave && !this.mini && !['rest', 'ready', 'study'].includes(kind)) pc.mini(true); } this.push(); this.tell();
  }
  /** A click on what dropped down, or on one of its buttons. */
  answer(w) { const s = this.session, e = s?.engine; if (!s) return; if (w === 'save' && (e.complete || e.past) && !s.rest) { this.page = 'home'; this.back = []; if (!s.rangOut && !s.banked) this.finish(); } else if (s.banked || s.rangOut) { if (w === 'more5') s.more(5); else if (w === 'longer') s.more(30); else if (w === 'on') s.more(); else if (w === 'done') return this.closeStudy(); } else if (w === 'longer' && e.canExtend) s.extend(15); else if (w === 'round' && s.rest?.over) s.endRest(); this.push(); this.tell(); }
  // MARK: the calls to prayer

  /** The next calls, from the office's table where it reaches and from the sun beyond it. */
  calls(n = 5) { return comingCalls(this.now, this.prayerTable, n); }
  get prayerTable() { if (!this.prayerDays) try { this.prayerDays = JSON.parse(localStorage.getItem('prayerTimes') || '{}'); } catch { this.prayerDays = {}; } return this.prayerDays; }
  /** The office's page is read anew every day as soon as midnight has passed there, all by itself. If it does not answer, it is asked again every ten minutes until it does; the times already known, and the sun beyond them, go on meanwhile. */
  async lookUpCalls() {
    const now = clock.now(), got = +localStorage.getItem('prayerGot') || 0; if (now < (this.nextCalls ?? 0) || (got && got <= now && dayThere(got) === dayThere(now) && this.prayerTable[dayThere(now)])) return; this.nextCalls = now + 10 * MIN;
    const page = await pc.prayers(), days = page ? readTimes(page, now) : {}; if (!Object.keys(days).length) return; this.prayerDays = keepTimes(this.prayerTable, days, now); localStorage.setItem('prayerTimes', JSON.stringify(this.prayerDays)); localStorage.setItem('prayerGot', String(now)); this.tell();
  }
  eveningCall(now = this.now) { return eveningCall(this, now); }
  /** Once a second: the clock, the calls back, and what the taskbar shows. */
  beat() {
    const now = clock.now(), day = dayOf(this.now); this.now = now; if (dayOf(now) !== day) { this.store.touch(); this.offset = 0; if (this.settings.theme === 'system') this.dress(); } if (this.settings.theme === 'system' && this.theme.id !== this.worldMark) this.dress();
    const s = this.session; if (s) { s.tick(); if (this.session) { const e = s.engine, stop = e.pausedAt && !s.rest && !s.ending && this.settings.callBackMinutes ? Math.floor(e.standing / (this.settings.callBackMinutes * 60)) : 0; if (stop > this.called) { this.called = stop; sound.play('knock'); if (this.settings.toasts) this.onDesk({ calls: true, title: f('%@ since you stopped', Fmt.duration(e.standing)), body: t('Come back to it. The clock is waiting.') }); } if (!e.pausedAt) this.called = 0; this.push(); } }
    else if (now % MIN < 1000) for (const r of ringsToday(this, now)) if (this.settings.toasts) this.onDesk({ title: r.title, body: r.body, go: { page: 'library', at: { open: r.book } } });
    if (!this.session && this.settings.toasts && now % MIN < 1000 && !(this.window.focus && this.window.seen)) { const c = this.eveningCall(now); if (c) { this.settings.goalCalled = stamp(now); this.keep(); this.onDesk({ ...c, go: { page: 'home' } }); } }
    if (now % MIN < 1000) this.deskSoon(); this.lookUpCalls(); if (this.forest?.on && now >= this.nextTrees) this.plantNow(); this.pulse();
  }
  /** Rain or the sea under the study, as he has chosen it: softer in a break and while he has stopped. Without a session a choice is heard for a few seconds. */
  calm(chosen = false) {
    const s = this.session, S = this.settings, x = s?.muted || (s && this.atCall) ? 'none' : S.calmSound, now = `${x} ${S.calmVolume} ${s?.id ?? ''}`;
    if (s) { clearTimeout(this.calmEnd); if (now !== this.calmSaid) { this.calmSaid = now; calm.play(x, S.calmVolume / 100); } calm.soften(!!s.rest || s.engine.paused); }
    else if (chosen) { clearTimeout(this.calmEnd); this.calmSaid = null; calm.play(x, S.calmVolume / 100); this.calmEnd = setTimeout(() => { if (!this.session) calm.stop(); }, 9000); }
    else if (this.calmSaid) { this.calmSaid = null; calm.stop(); }
  }
  /** The taskbar, the tray and the small window. */
  push() {
    this.calm(); if (this.lookNow().face !== this.shaped) this.shapeMini();
    const s = this.session, e = s?.engine, words = { open: t('Open Trace'), start: t('New session'), toggle: s && (e.paused || s.rest) ? t('Resume') : t('Pause'), next: t('Next slide'), end: t('End'), mini: t('Small window'), quit: t('Quit'), coffee: t('Log a coffee'), cards: t('Cards on the desktop') }, more = { cards: !!this.settings.desk?.on, tasks: [['pomodoro:90', `${t('Pomodoro')} 1:30`], ['lecture', t('Next lecture')], ['prayer', t('Until adhan')], ['journey', t('A long journey')], ['coffee', t('Log a coffee')]] }; if (!s) { pc.state({ session: false, words, ...more, title: '', stay: this.settings.stay }); pc.mini(false); return; }
    const rest = s.rest, text = rest ? Fmt.countdown(s.restLeft) : e.text; pc.state({ session: true, paused: e.paused || !!rest, over: e.over || e.past, slides: e.hasSlides, progress: rest ? 1 - s.restLeft / Math.max(1, rest.length) : e.progress, title: `${text}  ${s.reading?.title ?? e.subject.name}`, awake: this.settings.keepAwake && !e.paused && !rest, words, ...more, stay: this.settings.stay }); if (this.mini) this.pushMini();
  }
  pushMini() { const s = this.session; if (!s) return; const e = s.engine, x = this.theme, sub = s.reading ? { icon: 'books', color: s.reading.cloth ?? '#7a3b1e', name: s.reading.title } : { icon: this.icon(e.subject), color: color(this.store.subject(e.subject.id)?.colorIndex ?? e.subject.colorIndex), name: e.subject.name }; pc.miniState({ ...sub, pixel: this.pixel, theme: x.id, back: cardOf(x.id), face: document.documentElement.style.getPropertyValue('--face'), light: x.scheme === 'light', dir: document.documentElement.dir, live: { banked: !!s.banked, slides: !s.reading, count: s.slidesHere, paused: e.paused, complete: e.complete, more: e.canExtend && !s.reading, past: e.past, over: e.over, stop: e.stopwatch, rest: s.rest, at: clock.now(), active: e.active, lap: e.lap, target: e.target, running: e.since !== null, until: e.waiting && !s.rest ? e.until : null, began: e.startedAt }, look: this.lookNow(), way: this.wayOf(s), scale: this.settings.miniScale || 1, accent: x.accent, plate: x.card, cover: coverOf(sub.icon, iconFor(sub.name)), beside: this.besideOf(s), tag: e.complete && e.countdown && !s.rest ? bellWords('end', s)[0] : s.pomodoro ? f(s.pomodoro.rounds ? 'Round %@ of %@' : 'Round %@', Fmt.num(s.round), Fmt.num(s.pomodoro.rounds)) : s.perSlide ? t('My pace') : e.hasSlides ? f('Slide %@', Fmt.num(e.slide)) : s.intent && !e.waiting ? s.intent : e.stopwatch ? t('Stopwatch') : e.waiting ? f('Until %@', prayerName(e.prayer)) : t('Countdown'), foot: this.footOf(s), words: this.miniWords() }); }
  /** What stands beside the small window: the lecture, the slides, when it ends, and today. */
  besideOf(s) { const e = s.engine, p = s.current, all = s.parts.reduce((n, q) => n + (q.pages || 0), 0), n = s.slidesHere; return { lecture: s.reading ? '' : p?.name ?? '', slides: s.reading || !(all > 0 || n > 0) ? '' : all > 0 ? `${Fmt.num(n)} / ${Fmt.num(all)}` : Fmt.num(n), ends: s.rest || !e.ringsAt ? '' : at(e.ringsAt), today: Fmt.duration(s.today) }; }
  /** The road he is on, for the small window: which world it is there, and how much of it lies behind him. */
  wayOf(s = this.session) { const w = s?.engine.road?.length ? stage(s.engine) : null; const j = w?.id && longOf(w.id), n = j?.stages.length ?? 1; /* on a long journey the small world stands for all of its stages together */ return w?.id ? { id: w.id, share: j ? (j.stages.findIndex(x => x.id === w.id) + w.share) / n : w.share, each: w.each * n, world: worldOf(w.id) } : null; }
  /** What the small window looks like at this moment: on a journey it is that journey's own world, and it tells no time when he has hidden it there. */
  lookNow() { const look = { ...LOOK, ...this.settings.miniLook }, w = this.wayOf(); return { ...look, face: faceOn(look, w?.id), ...(w && !this.settings.roadClock ? { time: false } : {}) }; }
  miniWords() { const n = x => f('%@ more {minute|minutes}', Fmt.num(x)); return { rest: t('Break'), paused: t('Paused'), done: t('Done'), pause: t('Pause'), resume: t('Resume'), next: t('One slide more'), back: t('One slide less'), more: t('More'), end: t('End'), open: t('Open Trace'), hide: t('Hide the time'), look: t('What it looks like'), journey: t('The world of this journey'), size: t('Size'), add: t('Add time'), minutes: Object.fromEntries([5, 10, 15, 30, 60].map(x => [x, n(x)])), faint: t('Faded, until the mouse is on it'), set: t('More about this window'), info: t('Time and details'), infos: [['always', t('Always there')], ['hover', t('Only when the mouse is on it')]], sides: [['auto', t('Wherever there is room')], ['right', t('On the right')], ['left', t('On the left')]], swap: t('To the other side'), slides: t('Slides'), ends: t('Ends'), today: t('Today'), away: t('Hide it until I leave again'), faces: Object.fromEntries(FACES.map(x => [x.id, t(x.name)])), sizes: [['0.7', t('Small')], ['1', t('Normal')], ['1.4', t('Big')], ['1.9', t('Very big')]] }; }
  /** The face of the small window, and its size. */
  lookMini(look, scale = this.settings.miniScale) { this.settings.miniLook = look; this.settings.miniScale = scale; this.keep(); this.shapeMini(); if (this.mini) this.pushMini(); this.tell(); }
  shapeMini() { const look = this.lookNow(); this.shaped = look.face; pc.miniShape({ ...sizeOf(look), side: look.side, always: look.info !== 'hover', scale: this.settings.miniScale || 1 }); }
  cardOf(id) { return cardOf(id); }
  footOf(s) { const e = s.engine; if (s.rest) return s.rest.over ? t('Ready when you are') : f('Study at %@', at(s.rest.startedAt + s.rest.length * 1000)); if (e.paused && !e.complete) return e.pausedFor ? (this.reason(e.pausedFor)?.title ?? '') : t('Paused'); if (e.waiting) return `${prayerName(e.prayer)} ${at(e.prayer.at)}`; if (e.ringsAt) return f(s.restNext ? 'Break at %@' : 'Rings at %@', at(e.ringsAt)); if (e.past) return t('Past the bell'); if (e.hasSlides) return f('%@ a slide', Fmt.clock(e.target)); return f('%@ today', Fmt.duration(s.today)); }
  reason(n) { return this.store.reasons?.(n) ?? null; }
  wire() {
    pc.onWindow(w => { const was = this.window; this.window = w; document.body.classList.toggle('away', !w.seen); if (this.session && this.settings.miniOnLeave && !was.away && w.away) pc.mini(true); else if (was.away && !w.away && this.mini) pc.mini(false); if (w.focus && !was.focus && Date.now() - (this.looked ?? 0) > 5000) this.nextLook = 0; if (w.seen !== was.seen) this.turnToasts(); this.tell(); });
    this.shapeMini(); pc.onMiniScale(o => { this.settings.miniScale = o.scale; if (o.w) this.settings.miniLook = { ...this.settings.miniLook, w: o.w, h: o.h }; this.keep(); if (this.mini) this.pushMini(); this.tell(); }); pc.onMini(v => { this.mini = v; if (v) this.pushMini(); this.tell(); }); pc.onDo(w => this.do(w)); pc.onDeskDo((w, away) => this.fromDesk(w, away)); pc.onGo(g => g.do ? this.answer(g.do) : this.go(g.page, g.at)); pc.onFiles(l => this.files(l)); pc.onPower((w, o) => this.power(w, o)); addEventListener('beforeunload', () => { this.session?.save(); });
  }
  /** A touch on a card, in the taskbar's list or in the tray. Away from the cards nothing shows that a cup was counted, so it is said. */
  fromDesk(w, away) { if (w === 'cards') { this.set('desk', { ...DESK, ...this.settings.desk, on: !this.settings.desk?.on }); this.push(); return; } deskDo(this, w); if (w === 'coffee' && away) { const x = { plain: true, icon: 'coffee', title: t('Coffee logged'), text: f('%@ today', Fmt.num(this.store.cups(this.now))) }; if (this.window.seen && this.window.focus) this.toast(x); else this.onDesk({ title: x.title, body: x.text, plain: true, go: { quiet: true } }); } }
  do(w) { const s = this.session, look = { ...LOOK, ...this.settings.miniLook }, [what, x] = String(w).split(':'); if (w === 'new') { if (!s) this.open('new'); return; } if (what === 'look' && x) return this.lookMini(x === 'journey' ? { ...look, journey: true } : { ...look, face: x, ...(this.wayOf() ? { journey: false } : {}) }); if (what === 'size') return this.lookMini(look, +x || 1); if (what === 'info' && x) return this.lookMini({ ...look, info: x }); if (what === 'side' && x) return this.lookMini({ ...look, side: x }); if (w === 'faint') return this.lookMini({ ...look, faint: !look.faint }); if (!s) return; if (what === 'add') { const n = +x || 5; if (s.banked || s.rangOut) s.more(n); else if (s.engine.canExtend && !s.reading) s.extend(n); this.push(); this.tell(); return; } if (w === 'toggle') s.toggle(); else if (w === 'next') { if (s.engine.hasSlides) s.next(); else s.tally(s.counted + 1); } else if (w === 'back') { if (s.engine.hasSlides) s.undo(); else s.tally(s.counted - 1); } else if (w === 'end') this.finish(); else if (['longer', 'on', 'done'].includes(w) || (w === 'more5' && (s.banked || s.rangOut))) return this.answer(w); else if (w === 'more5') { if (s.engine.canExtend && !s.reading) s.extend(5); } else if (w === 'eye') return this.lookMini({ ...look, time: !look.time }); else if (w === 'look') return this.open('mini'); this.push(); this.tell(); }
  /** What was studied is written down already: this only closes the page. */
  closeStudy(said) { const s = this.session; if (!s) return; const n = s.earlier + (s.banked?.seconds ?? s.engine.active); s.leave(said); this.sheet = null; this.changed(); const all = this.store.todaySeconds(null, this.now), goal = this.store.leastHours(this.now) * 3600, left = goal - all; this.toast({ plain: true, kind: 'study', icon: 'check', ring: goal > 0 ? { from: Math.max(0, all - n) / goal, to: all / goal, full: left <= 0 } : null, title: f('%@ saved', Fmt.duration(n)), text: f('%@ today', Fmt.duration(all)), more: goal <= 0 ? null : left <= 0 ? t("Today's goal is reached") : f("%@ left to today's goal", Fmt.duration(Math.max(60, left))) }); }
  finish() { const s = this.session; if (!s || this.sheet?.name === 'end') return; if (s.rangOut || s.banked) return this.closeStudy(); s.hold(); this.open('end'); }
  /** The laptop slept: that was a stop, and it is counted as one. */
  power(w, o) { const s = this.session;
    // a locked laptop says more than one that only lies there: a page on paper is read without a key
    if (w === 'untouched') { const m = this.settings.awayMinutes; if (s && m > 0 && o.to - Math.max(o.from, s.engine.since ?? o.to) >= (o.locked ? Math.min(5, m) : m) * 60e3) { s.untouched(o.from, o.to); this.tell(); } return; }
    if (!s || s.rest || !this.settings.pausesOnSleep) return; if (w === 'sleep' && !s.engine.paused) { s.engine.pause(); this.slept = true; s.save(); } else if (w === 'wake' && this.slept) { this.slept = false; this.toast({ plain: true, icon: 'moon', title: t('The laptop was asleep, so the clock stood still'), text: t('Go on when you are back.') }); } this.tell(); }

  // MARK: small things

  icon(s) { return s ? s.icon ?? iconFor(s.id === GENERAL ? '' : s.name, s.id === GENERAL) : 'books'; }
  get ways() { return allWays(this.settings.ownWays); }
  /** The hours he said he has today. */
  get hours() { return this.settings.plannedDay === stamp(this.now) && this.settings.plannedHours ? this.settings.plannedHours : this.store.leastHours(this.now); }
  setHours(h) { this.settings.plannedHours = h; this.settings.plannedDay = stamp(this.now); this.touchedAt = Date.now(); this.keep(); this.store.makeChallenge(h); }
  say(offset = this.offset) { const l = [...LINES, ...(this.store.content?.quotes ?? [])], d = Math.floor((dayOf(this.now) - new Date(this.now).getTimezoneOffset() * 6e4) / DAY) + 719163; return t(l[(((d + offset) % l.length) + l.length) % l.length]); }
  async files(l) { this.dropped = l; if (this.session) this.open('turn', { files: l }); else this.open('new', { files: l }); }
  place(name, file) { if (!name || !file) return; this.places = { ...this.places, [name.toLowerCase()]: file }; pc.places(JSON.stringify(this.places)); }
  placeOf(name) { return name ? this.places[name.toLowerCase()] ?? null : null; }

  // MARK: the library

  async enter(o = {}) { this.libraryReady = false; const first = localStorage.getItem('gate') !== stamp(this.now); localStorage.setItem('gate', stamp(this.now)); await pc.library(JSON.stringify(await libraryData(this, { gate: pc.testing && !o?.gate ? 'none' : first ? 'gate' : 'ajar', ...o }))); this.libraryReady = Math.random(); this.tell(); }
  get fresh() { return freshBook(this, this.now); }

  // MARK: the iPad. The laptop writes one file of its own and reads the iPad's; neither ever writes over the other.

  why(e) { return { link: t('The link should look like https://script.google.com/macros/s/…/exec'), token: t('The token is missing.'), locked: t('Windows could not lock the token away.'), unauthorized: t('The token is not the right one.'), offline: t('No internet, or the link does not answer.'), slow: t('Google took too long. It is tried again by itself.'), 'no answer': t('The relay did not answer. Check the link (it ends with /exec).'), 'not found': t('The iPad has not saved a backup in Google Drive yet.'), 'not a backup': t('This is not a Trace backup file.') }[e] ?? e; }
  /** Link and token go to the main process, are locked away there, and are tried out. Then everything from the iPad comes over. */
  async connect(url, token) {
    const r = await pc.relay.set(url, token); if (!r.ok) return { ok: false, text: this.why(r.error) }; Object.assign(this.sync, await pc.relay.has(), { error: null });
    this.owned = false; this.set('linkLater', true); const before = this.store.sessions.length, sec = this.store.seconds(); while (this.sync.busy) await new Promise(q => setTimeout(q, 100)); await this.look(true); const e = this.sync.error; this.tell(); return e && e !== 'not found' ? { ok: false, text: this.why(e) } : { ok: true, sessions: this.store.sessions.length - before, hours: this.store.seconds() - sec };
  }
}

/** What a call to prayer is called. */
export const prayerName = c => c?.friday ? t('Friday prayer') : ({ fajr: t('Fajr'), dhuhr: t('Dhuhr'), asr: t('Asr'), maghrib: t('Maghrib'), isha: t('Isha') })[c?.id] ?? t('Prayer');
export const at = x => { const d = new Date(x); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
/** Black or white, whichever can be read on it. */
export const onto = c => { const n = parseInt(c.slice(1), 16), l = v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }, L = 0.2126 * l(n >> 16) + 0.7152 * l(n >> 8 & 255) + 0.0722 * l(n & 255); return L > 0.36 ? '#10121a' : '#ffffff'; };
import { suits, oldNames } from '../shared.js';
let there = new Set(); export const setArt = l => { there = new Set(l); }; export const hasArt = n => there.has(oldNames[n] ?? n); export const artName = n => oldNames[n] ?? n;
export function iconFor(name, general) { if (general) return 'books'; const n = name.toLowerCase(), words = new Set(n.split(/[^\p{L}]+/u)); for (const [pictures, parts] of suits) if (parts.some(p => p.length <= 3 ? words.has(p) : n.includes(p))) { const p = pictures.find(hasArt); if (p) return p; } return 'medal'; }
export { t, f, line, Fmt, clock, iso, faces };
Object.assign(App.prototype, Pair); Object.defineProperties(App.prototype, Object.getOwnPropertyDescriptors(Forest));

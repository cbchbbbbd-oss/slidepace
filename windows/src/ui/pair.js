// The iPad and this laptop as a pair. What is changed here is said within seconds, and every few seconds it is asked whether the iPad has said something.
// Each of the two writes files of its own in Google Drive › SlidePace; neither ever writes over the other's.
import { Twin, small, large } from '../model/twin.js'; import { ms, iso, stamp, clock, MIN, DAY } from '../model/time.js'; import { has } from '../model/records.js'; import { takeOver, cardOf } from './myworld.js'; import { pictures, libraryData } from './books.js';

const pc = window.pc, FIELDS = { subject: ['name', 'colorIndex', 'secondsPerSlide', 'archived', 'preferredMode', 'icon'], committee: ['name', 'examDate', 'revisionStartedAt'], lesson: ['name', 'pages', 'doneAt', 'dropped', 'day', 'start', 'end', 'lecturer', 'online', 'cancelled', 'scheduled', 'revisedAt'] };
const pick = (x, kind) => Object.fromEntries(FIELDS[kind].map(f => [f, small(x[f])])), plans = s => { const out = {}; for (const [kind, l] of [['subject', s.subjects], ['committee', s.committees], ['lesson', s.lessons]]) for (const x of l ?? []) if (x?.id) out[`${kind}:${x.id}`] = pick(x, kind); return out; };
/** Settings that are the same on both, by the name the iPad gives them. What belongs to one device alone (sounds, the small window, shortcuts) stays there. */
const COMMON = { theme: 'theme', heatColor: 'heatColor', artStyle: 'artStyle', worldOn: 'worldOn', worldMotion: 'worldMotion', worldInSession: 'worldInSession', worldGrows: 'worldGrows', worldRests: 'worldRests', appLanguage: 'language', weekStart: 'weekStart', ownerName: 'ownerName', dailyGoalHours: 'dailyGoalHours', classDayHours: 'classDayHours', weeklyGoalHours: 'weeklyGoalHours', defaultLessonHours: 'defaultLessonHours', countdownMinutes: 'countdownMinutes', quickMode: 'quickMode', sheetKind: 'sheetKind', studyLook: 'studyLook', roadPick: 'roadPick', roadNames: 'roadNames', roadClock: 'roadClock', roadCorner: 'roadCorner', longHours: 'longHours', longPick: 'longPick', longRest: 'longRest', pomodoroOn: 'pomodoroOn', restMinutes: 'restMinutes', longRestEvery: 'longRestEvery', longRestMinutes: 'longRestMinutes', thoughtsDone: 'thoughtsDone', pomodoroRounds: 'pomodoroRounds', pomodoroGoesOn: 'pomodoroGoesOn', paceGoesPast: 'paceGoesPast', askAfterMinutes: 'askAfterMinutes', callBackMinutes: 'callBackMinutes', reviewOn: 'reviewOn', reviewHour: 'reviewHour', readBooks: 'readBooks', streakKind: 'streakKind', streakMinutes: 'streakMinutes', streakSlides: 'streakSlides', streakRest: 'streakRest', heatSpan: 'heatSpan', heatSubject: 'heatSubject', heatTint: 'heatTint', heatPlace: 'heatPlace', heatFrom: 'heatFrom', heatTo: 'heatTo', prayerOn: 'prayerOn', prayerEarly: 'prayerEarly', revisionSpeed: 'revisionSpeed', scheduleOn: 'scheduleOn', realmNews: 'realmNews', ownStudyWays: 'ownWays', ownPauseReasons: 'ownReasons' };
/** Settings that came with this version. */
const LATER = ['classDayHours', 'studyLook', 'roadPick', 'roadNames', 'roadClock', 'roadCorner', 'longHours', 'longPick', 'longRest', 'streakKind', 'streakMinutes', 'streakSlides', 'streakRest', 'longRestEvery', 'longRestMinutes', 'thoughtsDone', 'heatSpan', 'heatSubject', 'heatTint', 'heatPlace', 'heatFrom', 'heatTo', 'prayerOn', 'prayerEarly'];
const LISTS = new Set(['ownWays', 'ownReasons']), out = (k, v) => LISTS.has(k) ? JSON.stringify(v) : k === 'readBooks' ? [...v].sort().join(',') : typeof v === 'boolean' ? (v ? '1' : '0') : String(v), hash = s => { let h = 5381; for (let i = 0; i < s.length; i++) h = (Math.imul(h, 33) ^ s.charCodeAt(i)) >>> 0; return h.toString(36); };
const base64 = b => { let s = ''; for (let i = 0; i < b.length; i += 32768) s += String.fromCharCode(...b.subarray(i, i + 32768)); return btoa(s); }, bytes = t => { const s = atob(t), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i); return b; };
/** The script in Google takes nine million letters at once, and a picture written as letters is a third longer. */
const MOST = 6_600_000, SIDES = ['front', 'spine', 'back'], markOf = b => `${b.front ?? 0}.${b.spine ?? 0}${has(b.back) ? '.' + b.back : ''}`, kept = k => { try { return JSON.parse(localStorage.getItem(k) || '{}'); } catch { return {}; } }, keep = (k, v) => localStorage.setItem(k, JSON.stringify(v));
export const BACKUP = 'SlidePace-backup.json', QUICK = 'SlidePace-ipad.json', LAPTOP = 'SlidePace-laptop.json', parcelOf = n => `SlidePace-picture-${n}.json`;

export const Pair = {
  /** Takes up the pair where it was left. The first time it remembers when he changed something before there was a pair. */
  async pairUp(saved) {
    const t = this.twin = new Twin(saved, 1); t.keep = x => pc.twin(x.text()); this.marks = { ...kept('picturesHere'), ...(this.settings.pictureMarks ?? {}) }; for (const f of await pc.pictures('covers')) { const n = 'cover-' + f.slice(0, -4); if (/^cover-\d{4}-\d\d$/.test(n) && !this.marks[n]) this.marks[n] = 'w0'; }
    if (!t.begun) {
      for (const [name, k] of Object.entries(COMMON)) { const at = this.settings.changed?.[k]; if (at > 0) (t.known.settings ??= {})[name] = [Math.round(at), out(k, this.settings[k])]; }
      for (const e of this.store.edits.values()) { const kind = e.lesson ? 'lesson' : e.committee ? 'committee' : e.subject ? 'subject' : null, x = kind && e[kind]; if (x) for (const f of e.fields ?? []) if (FIELDS[kind].includes(f)) (t.known[`${kind}:${x.id}`] ??= {})[f] = [Math.round(e.at * 1000), small(x[f])]; if (e.current) t.known.current = { committee: [Math.round(e.at * 1000), e.current] }; }
    }
    this.side = { state: () => this.asItIs(), apply: (what, f) => this.takeWord(what, f) }; this.catchUp(); t.scan(this.side); this.store.on(() => { this.touchedAt = Date.now(); });
  },
  /** This version knows things the one before it did not. What the other device has said about them already is waiting among the words; and what nobody has chosen yet is nobody's word, so it can never win over a choice made over there. */
  catchUp() {
    const K = this.twin.known, S = K.settings ??= {}; for (const n of LATER) { const k = COMMON[n]; if (this.had.has(k)) continue; if (S[n]?.[0] > 0 && typeof S[n][1] === 'string') this.takeSetting(n, S[n][1]); else S[n] = [0, out(k, this.settings[k])]; }
    for (const [what, f] of Object.entries(K)) if (what.startsWith('pages:')) { const id = what.slice(6), have = this.store.filePages[id] ?? {}, l = Object.entries(f).filter(([n, w]) => w[1] > 0 && !(n in have)); if (l.length) this.store.takePages(id, Object.fromEntries(l.map(([n, w]) => [n, w[1]]))); }
  },
  asItIs() {
    const S = this.store, s = this.settings, o = plans(S), recent = stamp(clock.now() - 2 * DAY); if (S.currentCommitteeID) o.current = { committee: S.currentCommitteeID }; for (const [id, l] of Object.entries(S.filePages)) if (Object.keys(l).length) o['pages:' + id] = { ...l }; o.settings = Object.fromEntries(Object.entries(COMMON).filter(([, k]) => k in s).map(([n, k]) => [n, out(k, s[k])])); o.settings.plannedHours = s.plannedDay && s.plannedHours ? `${s.plannedDay}|${s.plannedHours}` : null;
    for (const [id, { at, ...p }] of Object.entries(s.shelf ?? {})) o['place:' + id] = { v: small(p).slice(5) }; for (const d of S.dailyChallenges) if (d.day >= recent) o['challenge:' + d.day] = { v: small(d) }; for (const [n, m] of Object.entries(this.marks)) if (n.startsWith('cover-') && m) o['picture:' + n] = { mark: m }; for (const w of s.myWorlds) o['picture:' + w.id] = { mark: 'w' + hash(JSON.stringify(w)) }; return o;
  },
  /** Something the iPad has said. What cannot be done yet is given back: it waits. */
  takeWord(what, f) {
    const kind = what.split(':')[0], rest = what.slice(kind.length + 1), S = this.store, s = this.settings, all = Object.keys(f);
    if (FIELDS[kind]) return S.takeOver(kind, rest, Object.fromEntries(all.filter(k => FIELDS[kind].includes(k)).map(k => [k, large(f[k])]))) ? [] : all;
    if (kind === 'current') { if (!S.committees.some(c => c.id === f.committee)) return all; if (S.currentCommitteeID !== f.committee) { S.currentCommitteeID = f.committee; S.save(); } return []; }
    if (kind === 'pages') { S.takePages(rest, f); return []; }
    if (kind === 'settings') { const wait = []; for (const [n, v] of Object.entries(f).sort((a, b) => (a[0] !== 'theme') - (b[0] !== 'theme'))) if (typeof v === 'string' && !this.takeSetting(n, v)) wait.push(n); this.keep(); this.dress(); S.memo.clear(); S.touch(); return wait; }
    if (kind === 'place') { let p = null; try { p = JSON.parse(f.v); } catch { return []; } if (p && typeof p === 'object') { s.shelf = { ...s.shelf, [rest]: { ...p, at: Date.now() } }; this.keep(); (this.toTell ??= {})[rest] = s.shelf[rest]; queueMicrotask(() => { const l = this.toTell; this.toTell = null; if (l) this.pages?.()?.places(l); }); } return []; }
    if (kind === 'challenge') { const d = large(f.v); if (d?.day === rest) { S.dailyChallenges = [...S.dailyChallenges.filter(x => x.day !== rest), d].sort((a, b) => a.day < b.day ? -1 : 1); S.save(); } return []; }
    if (kind === 'picture') { if (f.mark !== null) return all; this.dropOwn(rest); return []; } return [];
  },
  /** One setting, as the iPad writes it. false: not possible yet. */
  takeSetting(n, raw) {
    const s = this.settings; if (n === 'plannedHours') { const [d, h] = raw.split('|'); if (d === stamp(clock.now()) && +h > 0 && +h <= 24) { s.plannedDay = d; s.plannedHours = +h; } return true; } const k = COMMON[n]; if (!k || !(k in s)) return true; const now = s[k]; let x = raw;
    try { x = LISTS.has(k) ? JSON.parse(raw) : k === 'readBooks' ? [...new Set([...now, ...raw.split(',').filter(Boolean)])] : typeof now === 'number' ? +raw : typeof now === 'boolean' ? raw === '1' : raw; } catch { return true; } if (typeof now === 'number' && !Number.isFinite(x)) return true;
    if (k === 'theme' && !this.themes.some(q => q.id === x)) return false; if (k === 'language' && !['en', 'ar'].includes(x)) return true; if (k === 'heatColor' && x && !/^#[0-9a-f]{6}$/i.test(x)) return true; s[k] = x; return true;
  },
  dropOwn(name) { if (name.startsWith('cover-')) { delete this.marks[name]; this.keepMarks(); pc.dropPicture('covers', name.slice(6) + '.jpg').then(async () => { window.monthPictures = await pictures(this.now); this.refreshLibrary(); this.tell(); }); } else if (this.settings.myWorlds.some(w => w.id === name)) this.dropWorld(name); },
  /** The cover he chose for a month, or the first one again. */
  async putCover(month, b) { const n = 'cover-' + month; if (b) { await pc.keepPicture('covers', month + '.jpg', b); this.marks[n] = 'w' + Date.now().toString(36); } else { await pc.dropPicture('covers', month + '.jpg'); delete this.marks[n]; } this.touchedAt = Date.now(); this.keepMarks(); window.monthPictures = await pictures(this.now); const u = window.monthPictures[month]; if (u) this.pages?.()?.cover(month, `${u}${u.includes('?') ? '&' : '?'}${Date.now()}`); this.tell(); },
  keepMarks() { this.settings.pictureMarks = Object.fromEntries(Object.entries(this.marks).filter(([n]) => n.startsWith('cover-'))); this.keep(); },

  // MARK: all by itself

  /** Once a second. */
  pulse(now = Date.now()) {
    if (!this.twin) return; if (this.touchedAt && now - this.touchedAt > 900) { this.touchedAt = 0; if (this.twin.scan(this.side)) this.sendSoon(); } if (!this.sync.token || this.sync.busy) return;
    // whoever noticed it: as long as it has not arrived over there it is still to be said
    if (this.twin.owes && !this.sending) this.sendSoon(); if (now >= (this.nextLook ?? 0)) this.look();
  },
  sendSoon(after = 2500) { if (!this.sync.token || this.muteSend) return; clearTimeout(this.sending); this.sending = setTimeout(() => { this.sending = 0; this.send(); }, after); },
  quiet(f) { const was = this.store.quietly; this.muteSend = true; this.store.quietly = true; try { return f(); } finally { this.muteSend = false; this.store.quietly = was; } },
  /** Everything a file of the iPad or of this laptop holds: records first, then the words about what can change. */
  takeIn(b, { mine = false } = {}) { this.twin.scan(this.side); const r = this.quiet(() => { const x = this.store.merge(b, { mine, twin: !!b.twin }); if (!mine) b.twin ? this.twin.follow(plans(b), this.side) : this.twin.calm(this.side); return x; }); if (b.edits) r.moved += this.quiet(() => this.twin.absorb(b.edits, this.side)) ? 1 : 0; if (r.moved || r.total) { this.dress(); this.tell(); } return r; },
  /** A complete copy as a file: everything that is here, and every word about what can change. */
  wholeFile() { this.twin.scan(this.side); return { ...this.store.backup({}), twin: 1, edits: this.twin.words() }; },
  /** And a complete copy he picks himself. It only adds, and counts as this laptop's own, so that the iPad gets whatever it does not have yet. What can change comes back too, each field with the hour it was said. */
  bringBack(b) { if (!b.twin) this.adopt(b); const r = this.takeIn(b, { mine: true }); if (b.settings?.ownPictures && this.sync.token) this.fetchPictures(b.settings.ownPictures); this.refreshLibrary(); this.sendSoon(); return r; },
  /** Once in every run what is already in the laptop's file comes in first, so that a new installation can never empty it. */
  async own() { if (this.owned) return true; const r = await pc.relay.call('get', LAPTOP); if (r.ok) { try { this.takeIn(JSON.parse(r.content), { mine: true }); } catch { return false; } } else if (r.error !== 'not found') { this.sync.error = r.error; return false; } this.owned = true; return true; },
  async send() {
    if (!this.sync.token) return; if (this.sync.busy) return this.sendSoon();
    // the trees first: when the iPad hears of a session its tree stands already
    if (this.forest?.busy && Date.now() - this.forest.busy < 40e3) return this.sendSoon(1200); this.sync.busy = true; this.tell();
    try {
      if (!(await this.own())) return this.sendSoon(this.later()); await this.sendBooks(); await this.sendPictures(); this.twin.scan(this.side); const said = this.twin.said, edits = this.twin.words(), text = JSON.stringify({ ...this.store.laptopFile(), settings: {}, twin: 1, edits, ...(this.forest?.on || this.settings.forestSince ? { forest: this.forestWord } : {}) }), mark = hash(text.replace(/"savedAt":"[^"]*"/, ''));
      if (mark !== this.sent) { const r = await pc.relay.call('save', LAPTOP, text); if (!r.ok) { this.sync.error = r.error; this.sendSoon(this.later()); return; } this.sent = mark; this.nextLook = Math.min(this.nextLook ?? 0, Date.now() + 8000); this.spoke = Date.now(); } this.twin.passedOn(said); this.sync.error = null; this.sync.last = Date.now(); this.failed = 0;
    } finally { this.sync.busy = false; this.tell(); }
  },
  later() { this.failed = (this.failed ?? 0) + 1; return Math.min(10 * MIN, 20e3 * 2 ** Math.min(this.failed, 5)); },
  /** Asks what was written in the folder since the last time, and fetches only that. */
  async look(force = false) {
    if (!this.sync.token || this.sync.busy) return null; this.looked = Date.now(); this.nextLook = Date.now() + 30e3; this.sync.busy = true; if (force) this.tell(); let r = null; const seen = this.seenFiles ??= {};
    try {
      if (!(await this.own())) { this.nextLook = Date.now() + this.later(); return null; } const q = await pc.relay.call('list', 'x'); if (!q.ok && !/action/i.test(q.error ?? '')) { this.sync.error = q.error; this.nextLook = Date.now() + this.later(); return null; } const plain = !Array.isArray(q.files), files = {}; /* an older script cannot say what is there: then the backup is simply read */ for (const x of plain ? [{ name: BACKUP, updated: iso(Date.now()) }] : q.files) if (!files[x.name] || files[x.name] < x.updated) files[x.name] = x.updated;
      if (!files[BACKUP] && !files[QUICK]) { this.sync.error = 'not found'; return null; } this.sync.error = null; this.sync.last = Date.now(); this.failed = 0; r = { total: 0, moved: 0 }; let news = false;
      for (const name of [BACKUP, QUICK]) {
        if (!files[name] || (!force && seen[name] === files[name])) continue; const g = await pc.relay.call('get', name); if (!g.ok) { this.sync.error = g.error; continue; } let b = null; try { b = JSON.parse(g.content); } catch { /* below */ } if (b?.app !== 'SlidePace') { this.sync.error = 'not a backup'; continue; } seen[name] = files[name]; this.hearForest(b.forest); this.sync.ipad = Math.max(this.sync.ipad || 0, ms(b.savedAt) || 0);
        const first = !this.settings.linked; if (!b.twin) this.adopt(b); const x = this.takeIn(b); if (!b.twin) await this.fetchPictures(b.settings?.ownPictures); if (first) this.settings.linked = true; if (b.twin) { this.settings.first = false; this.store.forgetEdits(); } this.keep(); for (const k of Object.keys(x)) r[k] = (r[k] ?? 0) + x[k]; if (x.total || x.moved) { news = true; this.heardAt = Date.now(); }
      }
      if (await this.fetchBooks()) news = true; if (await this.fetchWaiting(files)) news = true; if (news) this.refreshLibrary(); const lively = Date.now() - Math.max(this.heardAt ?? 0, this.spoke ?? 0) < 3 * MIN; this.nextLook = Date.now() + (plain ? 5 * MIN : this.window.focus ? (lively ? 12e3 : 30e3) : lively ? 60e3 : 5 * MIN); return r;
    } finally { this.sync.busy = false; this.asked = true; this.tell(); if (this.twin.scan(this.side)) this.sendSoon(); }
  },
  /** The library lies open: it reads its data once more, without closing. */
  async refreshLibrary() { const p = this.pages?.(); if (this.page !== 'library' || !p?.again) return; await pc.library(JSON.stringify(await libraryData(this, { gate: 'none' }))); p.again(); },

  // MARK: pictures

  async sendBooks() { const sent = kept('booksSent'), here = kept('booksHere'); for (const b of this.store.books) { const mark = markOf(b); if (b.gone || !SIDES.some(s => has(b[s])) || sent[b.id] === mark || here[b.id] === mark) continue; const p = { app: 'SlidePace', book: b }; for (const s of SIDES) if (has(b[s])) { const x = await pc.picture('books', `${b.id}-${s}.jpg`); if (x) p[s] = base64(x); } if (!SIDES.some(s => p[s])) continue; const r = await pc.relay.call('save', `SlidePace-book-${b.id}.json`, JSON.stringify(p)); if (!r.ok) return; sent[b.id] = here[b.id] = mark; keep('booksSent', sent); keep('booksHere', here); } },
  async fetchBooks() { const here = kept('booksHere'); let n = 0; for (const b of this.store.books) { if (b.gone || !SIDES.some(s => has(b[s])) || here[b.id] === markOf(b)) continue; const r = await pc.relay.call('get', `SlidePace-book-${b.id}.json`); if (!r.ok) continue; try { const p = JSON.parse(r.content); if (markOf(p.book) !== markOf(b)) continue; for (const s of SIDES) if (p[s]) await pc.keepPicture('books', `${b.id}-${s}.jpg`, bytes(p[s])); here[b.id] = markOf(b); keep('booksHere', here); n++; } catch { /* another time */ } } return n; },
  /** The covers he chose here and the backgrounds he made here: one file for each, sent once, and again when it was changed. */
  async sendPictures() {
    const sent = kept('picturesSent'); for (const [what, { mark }] of Object.entries(this.asItIs()).filter(([w]) => w.startsWith('picture:'))) { const name = what.slice(8); if (sent[name] === mark || mark === 'w0' && sent[name]) continue; const p = await this.parcel(name, mark); if (!p) continue; const r = await pc.relay.call('save', parcelOf(name), JSON.stringify(p)); if (!r.ok && r.error !== 'too big') return; sent[name] = mark; keep('picturesSent', sent); }
  },
  async parcel(name, mark) {
    if (name.startsWith('cover-')) { const b = await pc.picture('covers', name.slice(6) + '.jpg'); return b && { app: 'SlidePace', name, files: { 'cover.jpg': base64(b) }, mark }; } const w = this.settings.myWorlds.find(x => x.id === name), card = w && await pc.picture('mine', name + '-card.jpg'); if (!card) return null;
    // a film the iPad can play and that is not too long goes along; otherwise a still picture of it
    const film = w.film && /\.(mp4|m4v|mov)$/i.test(w.file ?? '') ? await pc.film(w.file) : null, whole = film && film.length + card.length < MOST, near = w.film ? null : await pc.picture('mine', name + '-near.png'), main = whole ? film : w.film ? await still(w) ?? card : await pc.picture('mine', name + '.jpg'); if (!main) return null;
    return { app: 'SlidePace', name, mark, world: { id: name, name: w.name ?? '', film: !!whole, createdAt: iso(ms(w.createdAt) || Date.now()), dark: w.dark !== false, background: w.background, card: w.card, accent: w.accent, motion: w.motion, air: w.air, light: w.light, brightness: w.brightness, focusX: 0.5, focusY: 0.5 }, files: { [whole ? 'film.mp4' : 'picture.jpg']: base64(main), 'card.jpg': base64(card), ...(near && near.length + main.length < MOST ? { 'near.png': base64(near) } : {}) } };
  },
  /** An iPad that does not know about the pair yet lists its pictures in the backup. What he chose on this laptop stays as it is. */
  async fetchPictures(listed) {
    if (typeof listed !== 'string') return; const here = kept('picturesHere'), sent = kept('picturesSent'), there = Object.fromEntries(listed.split(';').map(e => e.split('=')).filter(e => e.length === 2 && e[1])), covers = new Set(await pc.pictures('covers')), month = n => /^cover-(\d{4}-\d\d)$/.exec(n)?.[1]; let n = 0;
    for (const name of Object.keys(here)) if (!(name in there)) { if (month(name)) { await pc.dropPicture('covers', month(name) + '.jpg'); delete this.marks[name]; n++; } delete here[name]; }
    for (const [name, mark] of Object.entries(there)) {
      const m = month(name); if (here[name] === mark || !(m || /^my-[a-z0-9]{4,12}$/.test(name)) || (!(name in here) && (m ? covers.has(m + '.jpg') : this.settings.myWorlds.some(w => w.id === name)))) continue; const r = await pc.relay.call('get', parcelOf(name)); if (!r.ok) continue;
      try { const p = JSON.parse(r.content); if (p.name !== name) continue; const files = Object.fromEntries(Object.entries(p.files).map(([k, v]) => [k, bytes(v)])); if (m) { await pc.keepPicture('covers', m + '.jpg', files['cover.jpg']); this.marks[name] = 'i' + mark; } else { const w = await takeOver(name, p.world, files); this.settings.myWorlds = [...this.settings.myWorlds.filter(q => q.id !== name), w]; } here[name] = mark; sent[name] = this.asItIs()['picture:' + name].mark; n++; } catch { /* another time */ }
    }
    keep('picturesHere', here); keep('picturesSent', sent); if (n) { this.keepMarks(); this.twin.calm(this.side); window.monthPictures = await pictures(this.now); this.tell(); }
  },
  /** Pictures the iPad has spoken of. What had to wait for them (a background as the theme) follows at once. */
  async fetchWaiting(files) {
    const mine = this.asItIs(), seen = this.seenFiles; let n = 0; for (const [what, f] of Object.entries(this.twin.known)) {
      if (!what.startsWith('picture:') || !(f.mark?.[0] > 0) || !f.mark[1]) continue; const name = what.slice(8), mark = f.mark[1], file = parcelOf(name); if (mine[what]?.mark === mark || !files[file] || seen[file] === files[file] || !/^(cover-\d{4}-\d\d|my-[a-z0-9]{4,12})$/.test(name)) continue; const r = await pc.relay.call('get', file); if (!r.ok) continue;
      try {
        const p = JSON.parse(r.content); seen[file] = files[file]; if (p.name !== name || (p.mark && p.mark !== mark && Date.parse(files[file]) < f.mark[0] - 120e3)) continue; const x = Object.fromEntries(Object.entries(p.files).map(([k, v]) => [k, bytes(v)])), sent = kept('picturesSent'); if (name.startsWith('cover-')) { if (!x['cover.jpg']) continue; await pc.keepPicture('covers', name.slice(6) + '.jpg', x['cover.jpg']); this.marks[name] = 'i' + mark; this.keepMarks(); } else { const w = await takeOver(name, p.world, x); this.settings.myWorlds = [...this.settings.myWorlds.filter(q => q.id !== name), w]; this.keep(); }
        const own = this.asItIs()[what].mark; this.twin.settle(what, 'mark', own); sent[name] = own; keep('picturesSent', sent); n++;
      } catch { /* another time */ }
    }
    if (n) { this.twin.scan(this.side); window.monthPictures = await pictures(this.now); this.dress(); this.tell(); } return n;
  },
};
/** The first good picture of a film. */
async function still(w) { try { const v = document.createElement('video'); v.muted = true; v.src = 'mine/' + w.file; await new Promise((ok, no) => { const t = setTimeout(() => no(new Error('slow')), 15000); v.onerror = no; v.onloadeddata = () => { v.currentTime = Math.min(2, (v.duration || 0) * 0.1); }; v.onseeked = () => { clearTimeout(t); ok(); }; }); const k = Math.min(1, 1920 / v.videoWidth), c = new OffscreenCanvas(Math.round(v.videoWidth * k), Math.round(v.videoHeight * k)); c.getContext('2d').drawImage(v, 0, 0, c.width, c.height); return new Uint8Array(await (await c.convertToBlob({ type: 'image/jpeg', quality: 0.88 })).arrayBuffer()); } catch { return null; } }
export { cardOf };

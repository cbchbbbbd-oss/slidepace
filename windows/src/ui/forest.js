// What this laptop studies goes to Forest from here, the moment it is saved. The iPad finds the trees standing there and plants nothing twice.
import { t, f, Fmt } from './core.js'; import { jobsOf, lookFrom, plan, readPlants, readTags, spanOf } from '../model/forest.js'; import { clock, ms, dayOf } from '../model/time.js'; import { sum } from '../model/records.js';
const pc = window.pc, DAY = 864e5, MINUTE = 6e4;

export const Forest = {
  async forestUp() { this.forest = { on: false, name: '', busy: 0, error: null, ...(await pc.forest.has()) }; this.nextTrees = clock.now() + (pc.testing ? 1e12 : 8000); },
  forestWhy(e) { return { offline: t('No internet. It is planted as soon as there is.'), again: t('Forest asks you to sign in again. Nothing is lost.'), no: t('Forest did not accept the sign-in'), older: t('This is an older Forest account. Sign in with Apple, Google or a new password on that page.') }[e] ?? t('Forest does not answer right now. I try again by myself.'); },
  /** His own sign-in, on Forest's own page. */
  async forestIn() {
    this.forest = { ...this.forest, error: null }; this.tell(); const r = await pc.forest.signIn({ lang: this.settings.language === 'ar' ? 'ar' : 'en', title: t('Sign in to Forest') }); if (!r.ok) { if (!['closed', 'open'].includes(r.error)) this.forest = { ...this.forest, error: r.error }; this.tell(); return false; }
    this.forest = { on: true, name: r.name, busy: 0, error: null }; if (!this.settings.forestSince) this.settings.forestSince = dayOf(clock.now()); this.keep(); this.toast({ art: 'sprout', title: t('Forest is connected'), text: t('What you study on this laptop is planted at once.') }); this.tell(); this.plantNow(); return true;
  },
  async forestOut() { await pc.forest.signOut(); this.forest = { on: false, name: '', busy: 0, error: null }; this.settings.forestSince = 0; this.keep(); this.tell(); },
  /** Sessions of this laptop that Forest does not have yet, as they will be planted. */
  get forestJobs() { const S = this.store, s = this.settings; return jobsOf(S.sessions.filter(x => S.mine.has(x.id)), { since: s.forestSince || clock.now(), planted: s.forestPlanted, short: !this.sync.token || s.forestShared }); },
  /** Today: what was studied on this laptop, and how much of it stands in Forest. */
  get forestToday() { const S = this.store, d = dayOf(clock.now()), l = S.sessions.filter(x => S.mine.has(x.id) && x.source !== 'forest' && x.source !== 'manual' && ms(x.endedAt) >= d); return [sum(l, x => x.activeSeconds), sum(l.filter(x => this.settings.forestPlanted[x.id]), x => x.activeSeconds)]; },
  /** Looks first at what stands in Forest, then plants what is missing. Nothing is lost when it does not work: it stays waiting. */
  async plantNow({ byHand = false } = {}) {
    const F = this.forest; if (!F?.on || F.busy || !(this.settings.forestOn || byHand)) return 0; const jobs = this.forestJobs; this.nextTrees = clock.now() + 5 * MINUTE; if (!jobs.length) { if (byHand) this.toast({ plain: true, icon: 'tree', title: t('Everything is in Forest already') }); return 0; }
    F.busy = clock.now(); this.tell(); let trees = 0, seconds = 0, error = null; const need = r => { if (!r.ok) throw r.error; return r.body; }, planted = this.settings.forestPlanted;
    try {
      const tags = readTags(need(await pc.forest.tags())), there = readPlants(need(await pc.forest.plants(lookFrom(jobs))));
      for (const job of jobs) { const p = plan(job, there, tags), ids = [...p.have]; for (const x of p.send) { const id = need(await pc.forest.plant(x)); if (id) ids.push(id); trees++; } if (p.send.length) seconds += sum(job, s => s.activeSeconds); for (const s of job) planted[s.id] = ids; this.keep(); }
    } catch (e) { error = typeof e === 'string' ? e : 'busy'; if (error === 'offline') this.nextTrees = clock.now() + MINUTE; if (error === 'again') F.on = false; }
    F.busy = 0; F.error = error; this.forgetOldTrees(); this.keep(); if (trees) this.toast({ art: 'sprout', title: t('Planted in Forest'), text: f('%@ {tree|trees} · %@', Fmt.num(trees), Fmt.duration(seconds)) }); else if (error && (byHand || error === 'again')) this.toast({ plain: true, icon: 'tree', title: t('Forest'), text: this.forestWhy(error) }); this.tell(); this.sendSoon(); return trees;
  },
  forgetOldTrees() { const old = clock.now() - 60 * DAY, P = this.settings.forestPlanted, by = new Map(this.store.sessions.map(s => [s.id, s])); for (const id of Object.keys(P)) if (!by.has(id) || spanOf(by.get(id))[1] < old) delete P[id]; },
  /** For the iPad: whether this laptop plants by itself, and what it has planted. */
  get forestWord() { const F = this.forest, from = clock.now() - 14 * DAY, by = new Map(this.store.sessions.map(s => [s.id, s])); return { on: !!F?.on && this.settings.forestOn, planted: Object.fromEntries(Object.entries(this.settings.forestPlanted).filter(([id]) => by.has(id) && ms(by.get(id).endedAt) >= from)) }; },
  /** The iPad says what it has planted of this laptop's study. */
  hearForest(w) { if (!w || typeof w.planted !== 'object') return; let news = !this.settings.forestShared; this.settings.forestShared = true; for (const [id, l] of Object.entries(w.planted)) if (this.store.mine.has(id) && !this.settings.forestPlanted[id] && Array.isArray(l)) { this.settings.forestPlanted[id] = l; news = true; } if (news) this.keep(); },
};

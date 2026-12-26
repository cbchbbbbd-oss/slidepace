// How his kingdom stands, for the pages of the app and for the moment after studying.
import { t, f, Fmt, isArabic } from '../model/lang.js'; import { realmDays } from '../model/realm.js'; import { clock, stamp } from '../model/time.js'; import { brief } from '../../../Realm/src/brain.js';
/** How the kingdom stands, worked out from what he studied and what he did. Asked again only when one of the two has changed. */
export function standing(app) { const S = app.store, now = clock.now(); return S.once('realm' + stamp(now) + Math.floor(now / 36e5) + S.realm.length, () => { const days = realmDays(S, now); try { return brief(days, S.deeds, now, stamp(now)); } catch (e) { console.warn('realm', e.message); return { founded: false, total: 0, today: 0, gate: { open: true, need: 0, have: 0 } }; } }); }
/** After studying: what it has brought the kingdom. `was` is how it stood before. */
export function brought(app, was) {
  const k = standing(app); if (!was) return null; const coins = k.total - was.total, l = []; if (k.founded) { const old = new Set(was.done?.map(x => x.h + x.id)), done = k.done.filter(x => !old.has(x.h + x.id)), at = isArabic() ? 1 : 0; if (done.length) l.push(done.length > 2 ? f('%@ buildings are finished', Fmt.num(done.length)) : f('Finished: %@', done.map(x => x.n[at]).join(isArabic() ? '، ' : ', '))); if (!was.gate.open && k.gate.open) l.push(t('The gates are open')); }
  return coins > 0 || l.length ? { title: coins > 0 ? f('Your kingdom: +%@ coins', Fmt.num(coins)) : t('Your kingdom'), text: l.join(' · ') } : null;
}

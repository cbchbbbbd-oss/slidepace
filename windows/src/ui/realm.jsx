// The kingdom: the very pages of the iPad, in a frame of their own. What he does there is written into the journal here; what he studies is told to the page.
import { useApp, useLayoutEffect, useRef, useState, Bar, Btn } from './kit.jsx'; import { t, f, Fmt } from './core.js'; import { isArabic } from '../model/lang.js'; import { standing } from './standing.js'; import { realmDays } from '../model/realm.js'; import { clock } from '../model/time.js';
const parse = x => { try { return JSON.parse(x.v); } catch { return null; } };
/** The way into it, on the page of the achievements. */
export function KingdomCard() {
  const app = useApp(), k = standing(app), g = k.gate, at = isArabic() ? 1 : 0, [own, set] = useState(true), left = Math.max(0, g.need - g.have), dur = m => Fmt.duration(m * 60);
  return <section class="card kingdom" id="kingdom"><img src={own ? 'realm/art/cover.webp' : 'realm/cover.webp'} alt="" onError={() => own && set(false)} /><div class="veil_" /><div class="in"><div class="acc b s">{t('Your kingdom')}</div><div class="t" style="font-size:38px;line-height:1.1">{k.founded ? k.name || t('Your kingdom') : t('A valley is waiting')}</div>
    {k.founded ? <div class="facts"><b>{k.rank[at]}</b><span>{f('%@ people', Fmt.num(k.people))}</span><span>{f('%@ coins', Fmt.num(k.coins))}</span><span>{f('Happiness %@', Fmt.num(k.mood) + '%')}</span><span>{k.sites ? f('%@ of %@ builders at work', Fmt.num(Math.min(k.sites, k.builders)), Fmt.num(k.builders)) : t('The builders have nothing to do')}</span></div> : <div class="facts"><span>{f('%@ coins from your study since 1 December', Fmt.num(k.total))}</span></div>}
    {k.founded && <Bar share={k.share} style={{ height: 6, borderRadius: 3, margin: '14px 0 0', maxWidth: 420 }} />}
    <div class="row" style="gap:16px;margin-top:18px;align-items:center"><Btn main big={true} icon={g.open ? 'go' : 'lock'} onClick={() => app.go('realm')} id="kingdomEnter">{!k.founded ? t('Begin the kingdom') : g.open ? t('Enter the kingdom') : t('To the gates')}</Btn><div class="s">{g.open ? k.founded ? t('The gates are open') : '' : <><b>{f('%@ to go', dur(left))}</b><br />{f(g.exam ? 'Exam today: open after %@ of study' : g.uni ? 'Lectures today: open after %@ of study' : 'No lectures today: open after %@ of study', dur(g.need))}</>}</div></div></div></section>;
}
export function RealmPage() {
  const app = useApp(), at = useRef(null), S = app.store, [round, again] = useState(1), page = () => at.current?.contentWindow?.SPRealm;
  // before the frame begins to load: it asks for whoever listens the moment it is there
  useLayoutEffect(() => {
    let on = false, said = '', timer = 0; const learn = () => { clearTimeout(timer); timer = setTimeout(() => { if (!on) return; const d = realmDays(S, clock.now()), x = JSON.stringify(d); if (x === said) return; said = x; page()?.learn(d); }, 500); };
    const hear = {
      ready: () => { const d = realmDays(S, clock.now()); said = JSON.stringify(d); on = true; window.realmState = 'ready'; return page()?.start({ days: d, events: S.deeds, lang: app.settings.language === 'ar' ? 'ar' : 'en', art: './art/', now: clock.now() }); },
      event: m => { S.addDeed(m.e); window.realmDeeds = (window.realmDeeds ?? 0) + 1; }, state: m => { window.realmState = m.gate === false ? 'gate' : m.founded ? 'open' : 'valley'; }, card: m => { window.realmCard = m; },
      study: () => { app.leave(); app.open('new'); }, close: () => { app.leave(); app.go('awards'); }, lost: () => { on = false; again(n => n + 1); }, trouble: m => { console.warn('realm:', m.why); window.realmTrouble = m.why; },
    };
    window.RealmHost = { postMessage: m => { const g = hear[m?.t]; if (!g) return; try { g(m); } catch (e) { console.warn('realm', m.t, e); } } }; S.newDeeds = l => { if (on) page()?.merge(l.map(parse).filter(Boolean)); }; const off = S.on(learn);
    return () => { off(); clearTimeout(timer); try { page()?.rest(); } catch { /* gone already */ } S.newDeeds = null; S.save(); window.realmState = ''; delete window.RealmHost; };
  }, []);
  // the sound is his: the page has a button of its own for it
  return <iframe key={round} ref={at} src={'realm/index.html?' + round} title={t('Your kingdom')} allow="autoplay" onLoad={e => e.target.contentWindow.focus()} id="realmFrame" />;
}

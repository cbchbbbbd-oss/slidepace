// Studying until the next call to prayer.
import { Icon, Seg, Big, useState } from './kit.jsx'; import { t, f, Fmt, at, prayerName } from './core.js'; import { dayThere } from '../model/prayer.js';

const LEAST = 10 * 60e3;
/** The call he studies until: the next one that is far enough away, or the one he touched. */
export function useCall(app) {
  const [own, pick] = useState(null), early = app.settings.prayerEarly * 60e3, list = app.calls(6).filter(c => c.at - early - app.now > 60e3).slice(0, 5), c = list.find(x => own && x.id === own.id && x.day === own.day) ?? list.find(x => x.at - early - app.now >= LEAST) ?? list[0];
  return { list, call: c, pick, until: c.at - early, start: () => ({ mode: 'countdown', until: c.at - early, prayer: { id: c.id, friday: c.friday, at: c.at, early: app.settings.prayerEarly } }) };
}
export function PrayerPanel({ app, q, small }) {
  const { list, call: c, until, pick } = q, early = app.settings.prayerEarly, name = prayerName(c), left = Math.max(0, (until - app.now) / 1000), today = dayThere(app.now);
  return <div class="col" style={{ gap: small ? 13 : 15 }} id="prayerPanel"><div class="mid"><Big seconds={Math.max(60, Math.ceil(left / 60) * 60)} s={small ? 32 : 40} id="prayerLeft" /><div class="s sec num" style="margin-top:5px" id="prayerNote">{early ? f('Stops at %@, %@ minutes before the adhan of %@', at(until), Fmt.num(early), name) : f('Stops at %@, with the adhan of %@', at(until), name)}</div></div>
    <div class="calls" role="radiogroup">{list.map(x => <button type="button" role="radio" aria-checked={x === c} class={x === c ? 'on' : ''} id={'call-' + x.id} onClick={() => pick({ id: x.id, day: x.day })}><Icon n={{ fajr: 'dawn', dhuhr: 'sun', asr: 'sunlow', maghrib: 'dusk', isha: 'moon' }[x.id]} s={17} /><b>{prayerName(x)}</b><span class="num">{at(x.at)}</span>{x.day !== today && <span class="xs ter">{t('tomorrow')}</span>}</button>)}</div>
    <div class="row s" style="gap:12px;justify-content:center"><span class="sec">{t('Stop')}</span><div style="flex:0 1 380px"><Seg items={[[0, t('with the adhan')], ...[5, 10, 15].map(n => [n, f('%@ min before', Fmt.num(n))])]} value={early} onPick={v => app.set('prayerEarly', v)} id="prayerEarly" /></div></div></div>;
}

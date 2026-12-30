// What drops down at the edge of the screen when he is not looking at the app: how long it was, what it was, and a click that leads straight on.
import { t, f, Fmt, line, artName, prayerName } from './core.js'; import { GENERAL } from '../model/records.js'; import { restAfter } from '../model/pomodoro.js';
const pc = window.pc;

/** What a bell says, the same as on the iPad. */
export function bellWords(kind, s) {
  const e = s.engine, plan = s.pomodoro, n = Fmt.num(s.round); if (s.reading) return [f('%@ complete', Fmt.duration(e.target)), t('Your reading time is over. Which page did you get to?')];
  if (e.prayer && e.complete && kind === 'end') return [e.prayer.early ? f('%@ in %@ minutes', prayerName(e.prayer), Fmt.num(e.prayer.early)) : f('The adhan of %@', prayerName(e.prayer)), f('You studied %@. It is saved.', Fmt.duration(Math.max(60, e.active)))];
  switch (kind) {
    case 'rest': return [f('Round %@ is done', n), f('Rest for %@.', Fmt.duration(plan ? restAfter(plan, s.round) : 0))]; case 'ready': return [t('The break is over'), f('Round %@ is waiting for you.', Fmt.num(s.nextOne ?? s.round))]; case 'study': return [t('The break is over'), f('Round %@ has begun.', n)];
    case 'past': return [f('%@ complete', Fmt.duration(e.reached ?? e.target)), t('Finished? Save it. If not, the clock goes on until you stop.')]; default: return [f('%@ complete', Fmt.duration(plan?.rounds > 1 ? plan.focus * plan.rounds : e.target)), t('Your time is up, and it is saved. Go on only if you want to.')];
  }
}
/** The subject's picture as Windows wants it: a small PNG. */
async function stamp(name, pixel) {
  for (const p of [pixel, !pixel]) try {
    const i = new Image(); i.src = `art/${p ? 'pixel' : 'painted'}/${artName(name)}.${p ? 'png' : 'webp'}`; await i.decode(); const c = document.createElement('canvas'); c.width = c.height = 192; const g = c.getContext('2d'), k = Math.min(192 / i.naturalWidth, 192 / i.naturalHeight), w = i.naturalWidth * k, h = i.naturalHeight * k;
    g.imageSmoothingEnabled = !p; g.imageSmoothingQuality = 'high'; g.drawImage(i, (192 - w) / 2, (192 - h) / 2, w, h); return c.toDataURL('image/png');
  } catch { } return null;
}
export async function bell(app, kind) {
  const s = app.session; if (!s) return; const e = s.engine, [title, body] = bellWords(kind, s), ends = !['rest', 'ready', 'study'].includes(kind), what = line([s.reading?.title ?? (e.subject.id === GENERAL ? t('General study') : e.subject.name), s.reading ? '' : s.current?.name].filter(Boolean));
  const buttons = !ends ? kind === 'ready' ? [{ text: t('Start the next round'), go: { do: 'round', quiet: true } }] : [] : s.banked || s.rangOut ? [{ text: t('Done'), go: { do: 'done', quiet: true } }, { text: t('30 more minutes'), go: { do: 'longer', quiet: true } }, { text: t('Keep counting'), go: { do: 'on', quiet: true } }] : [{ text: t('Save it'), go: { do: 'save' } }, ...(e.canExtend && !s.reading ? [{ text: t('15 more minutes'), go: { do: 'longer', quiet: true } }] : [])];
  pc.tell({ title, body: `${what}\n${body}`, go: ends ? { do: 'save' } : { do: 'show' }, buttons, stays: ends, bell: true, picture: s.reading ? await stamp('books', app.pixel) : await stamp(app.icon(e.subject), app.pixel) });
}

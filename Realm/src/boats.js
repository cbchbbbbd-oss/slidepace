// The small boats. Fishing boats bring in the nets for as long as he studies; scout boats look round the corner: they chart faster, see strange sails a day earlier, find what the sea has washed up, and slip into a foreign harbour by night to count what lies there.
// Everything goes on in whole quarters of an hour of study, so that it comes out the same however the study was counted.
import { SHIPS, REFIT, STATES, ISLES } from './seas.js'; import { clamp, luck, add, note, weather, camp, knows } from './rules.js'; import { slips, of, hostile } from './sea.js';

const STEP = 0.25, clsOf = q => SHIPS[q.kind]?.cls;
export const SMALL = Object.keys(SHIPS).filter(k => ['fish', 'scout'].includes(SHIPS[k].cls)), isSmall = k => SMALL.includes(k);
/** Small boats need no berth of the harbour: they lie between the big ones and are drawn up on the sand. */
export const moorings = S => 2 + 2 * slips(S), smallOnes = S => [...S.sea.ships.values()].filter(q => isSmall(q.kind));
const ready = (S, cls) => [...S.sea.ships.values()].filter(q => clsOf(q) === cls && !q.site && !q.trip && !q.isle);
export const fishers = S => ready(S, 'fish'), lookouts = S => ready(S, 'scout');

// MARK: nets
/** Why the nets stay dry today: null, or what keeps the boats in. */
export const ashore = S => S.sea.raid && S.sea.raid.h - S.h < 30 ? 'sails' : weather(S) === 'storm' ? 'storm' : null;
/** Fish in an hour of study that one boat brings; the second in the same water finds a little less, and so on. */
export const haul = (S, q, i = 0) => 4 * REFIT[q.lv] * (1 - 0.6 * q.hurt) * 0.86 ** i * (weather(S) === 'rain' ? 0.8 : 1) * (knows(S, 'pearls') ? 1.1 : 1);
export const nets = S => ashore(S) ? 0 : fishers(S).reduce((a, q, i) => a + haul(S, q, i), 0);
function cast(S) {
  const E = S.sea, l = fishers(S), n = E.casts = (E.casts ?? 0) + 1; if (!l.length || ashore(S)) return; E.caught = (E.caught ?? 0) + add(S, 'fish', nets(S) * STEP);
  // about every six hours of study something is in the net that nobody has counted on
  for (const q of l) { if (n % 24 !== Math.floor(luck(q.id, 'when') * 24)) continue; const r = luck(q.id, n, 'net'); if (r < 0.17) { const k = Math.round((9 + 13 * luck(q.id, n, 'much')) * REFIT[q.lv]); E.caught += add(S, 'fish', k); note(S, 'bignet', k, q.id); } else if (r < 0.205) { add(S, 'pearls', 1); note(S, 'pearlnet', q.id); } else if (r > 0.965 && q.hurt < 0.3) { q.hurt = clamp(q.hurt + 0.2, 0, 0.9); note(S, 'tornnet', q.id); } }
}

// MARK: eyes
/** How much faster an unknown way is charted when somebody quick goes ahead. */
export const quicker = S => 1 + 0.25 * Math.min(2, lookouts(S).length);
const DRIFT = [['planks', 4, 9], ['cloth', 1, 3], ['wood', 8, 16], ['spice', 1, 2], ['salt', 4, 9]];
function round(S) { const E = S.sea, n = E.rounds = (E.rounds ?? 0) + 1, l = lookouts(S); if (!l.length || weather(S) === 'storm') return; for (const q of l) { if (n % 32 !== Math.floor(luck(q.id, 'when') * 32) || luck(q.id, n, 'drift') > 0.24) continue; const [g, a, b] = DRIFT[Math.floor(luck(q.id, n, 'what') * DRIFT.length)], k = Math.round(a + (b - a) * luck(q.id, n, 'much')); add(S, g, k); note(S, 'drift', g, k); } }
/** h hours of study on the water at home. */
export function water(S, h) { const E = S.sea; if (![...E.ships.values()].some(q => isSmall(q.kind))) return; E.tide = (E.tide ?? 0) + h; while (E.tide > STEP - 1e-6) { E.tide -= STEP; cast(S); round(S); } }

// MARK: into a foreign harbour by night
/** Minutes of study there, one way: she goes straight and carries nothing. */
export const slipIn = (S, k, q) => Math.max(30, Math.round(STATES[k].way * 60 * 0.55 / of(q).speed));
/** How likely it is that somebody on the mole wakes up. */
export const seenBy = (S, k, q) => clamp((hostile(S, k) ? 0.26 : 0.12) - 0.06 * (q.lv - 1) + 0.2 * q.hurt - (['fog', 'rain'].includes(weather(S)) ? 0.06 : 0), 0.03, 0.6);
export const lackPeek = (S, k) => { const x = S.sea.states[k]; return !x || x.fallen ? ['fallen'] : x.open === null ? ['closed'] : S.sea.trips.some(t => t.kind === 'peek' && t.to === k) ? ['looking'] : !lookouts(S).length ? ['noscout'] : null; };
/** What the scouts have counted, for as long as it is worth something: ten days. */
export const report = (S, k) => { const r = S.sea.states[k]?.seen; return r && S.h - r.h < 240 ? r : null; };
/** Whoever knows where they lie at anchor meets them there, and not where they wait for him. */
export const surprise = (S, k) => report(S, k) ? 0.82 : 1;
/** She is there. Gives false when she does not come back. */
export function look(S, t) {
  const q = S.sea.ships.get(t.ships[0]), x = S.sea.states[t.to]; if (!q) return false; const r = luck(t.id, 'seen'), risk = seenBy(S, t.to, q); if (r < risk) { x.mood = clamp(x.mood - 5, -100, 100); if (r < risk * 0.25) { S.sea.ships.delete(q.id); note(S, 'peeklost', t.to, q.name || ''); return false; } q.hurt = clamp(q.hurt + 0.3 + 0.2 * luck(t.id, 'hurt'), 0, 0.9); note(S, 'peekseen', t.to); return true; }
  const places = Object.keys(ISLES[t.to]).filter(id => !S.regions.get(id)?.own).map(id => [id, Math.round(camp(S, id)?.power ?? 0)]).sort((a, b) => a[1] - b[1]); t.seen = { navy: Math.round(x.navy), places, raid: S.sea.raid?.state === t.to ? S.sea.raid.power : 0, day: Math.floor(S.h / 24) }; return true;
}
export const told = (S, t) => { if (t.seen) { S.sea.states[t.to].seen = { ...t.seen, h: S.h }; note(S, 'peeked', t.to); } };

// Any shore. He points at a beach, and ships of his go there: they put his men ashore, lie at anchor before it, keep watch over the water, and fetch the men again when he says so.
// The way over the sea stands in the order itself, as with the armies, and nobody comes nearer without study.
import { SHIPS } from './seas.js'; import { REGIONS, TROOPS } from './catalog.js'; import { clamp, note, sum, rank, discover, lackWay } from './rules.js'; import { fleet } from './sea.js'; import { along, lengthOf, road, hostRoom, landHost, where as campOf } from './hosts.js'; import { tided, haven, shut, crewOf, kit4, carries, load, small } from './tide.js';

const hyp = Math.hypot, on = p => Array.isArray(p) && Number.isFinite(p[0]) && Number.isFinite(p[1]);
/** Metres over the water in an hour of study, for a ship of middling speed: three times as far as on foot. */
export const SEAPACE = 900;
/** How near an army has to lie to walk aboard, and how near to his harbour ships have to lie to come when the bell rings. */
export const REACH = 230, CALL = 900;
export const squads = S => [...S.sea.squads?.values() ?? []], squad = (S, id) => S.sea.squads?.get(id) ?? null;
export const whereAt = f => f.way ? along(f.way, f.done / f.need) : [f.x, f.z];
export const hulls = (S, f) => f.ships.map(id => S.sea.ships.get(id)).filter(q => q && q.trip === f.id);
export const riders = (S, f) => (f.men ?? []).map(id => S.people.get(id)).filter(p => p && p.trip === f.id);
/** Lying at anchor somewhere. */
export const lying = S => squads(S).filter(f => !f.way);
/** So many fleets may be out along the shore at once. */
export const squadRoom = S => 1 + Math.min(3, Math.floor(rank(S) / 2));
export const shoreTime = (S, m, l) => Math.max(6, Math.round(m / SEAPACE * 60 / fleet(S, l).speed));
/** Wages, bread and water: there, back, and six hours before a strange beach. */
export const shoreKit = (S, m, l, men, spare) => { const h = 2 * shoreTime(S, m, l) / 60 + 6; return kit4(sum(l, crewOf) + Math.ceil(men * 0.5), h, spare, sum(l, q => h * (SHIPS[q.kind].cls === 'war' ? 0.3 : 0.18))); };
/** Why these cannot go: null, or [reason, number]. `land`: the men are to go ashore there. */
export function lackShore(S, l, men, land = men.length > 0) {
  const F = fleet(S, l); if (!l.length) return ['sNone']; if (!tided(S) || shut(S, l)) return ['sHaven']; if (squads(S).length >= squadRoom(S)) return ['sFull', squadRoom(S)];
  if (men.length > F.men) return ['sRoom', F.men]; if (!F.ride && men.some(p => TROOPS[p.trade]?.ride || p.trade === 'catapult')) return ['sRide']; if (land && men.length && S.hosts.size >= hostRoom(S)) return ['sHosts', hostRoom(S)]; return null; }
/** War ships at anchor along the shore: every one of them makes the ways a little safer. */
export const patrol = S => { const n = sum(lying(S), f => hulls(S, f).filter(q => SHIPS[q.kind].cls === 'war').length); return 1 - Math.min(0.32, 0.08 * n); };
/** Ships that lie near enough to his harbour to help when somebody comes. */
export function nearby(S) { if (!S.sea.squads?.size) return []; const l = []; for (const t of S.things.values()) if (t.kind === 'harbour' || t.kind === 'shipyard') l.push(t); return l.length ? lying(S).filter(f => l.some(t => hyp(t.x - f.x, t.z - f.z) < CALL)).flatMap(f => hulls(S, f)).filter(q => !small(q)) : []; }
/** War ships before a town on the coast: nothing comes in over the water either. Each counts as four men of the ring. */
export const blockade = (S, id) => { if (!S.sea.squads?.size) return 0; const [x, z, R] = REGIONS[id].site; return 4 * sum(lying(S).filter(f => hyp(f.x - x, f.z - z) < R + 330), f => hulls(S, f).filter(q => SHIPS[q.kind].cls === 'war').length); };
/** Armies on the beach that these ships could take aboard. */
export const waiting = (S, f) => { const [x, z] = whereAt(f); return [...S.hosts.values()].filter(h => !h.way && hyp(...[campOf(h)].map(p => [p[0] - x, p[1] - z])[0]) < REACH); };

const release = (S, f) => { for (const q of hulls(S, f)) q.trip = null; for (const p of riders(S, f)) p.trip = null; S.sea.squads.delete(f.id); S.sum = null; };
/** As many of that army as there is room for go aboard. */
function embark(S, f, id) { const h = S.hosts.get(id); if (!h || h.way || !waiting(S, f).includes(h)) return; const F = fleet(S, hulls(S, f)); let room = F.men - riders(S, f).length; for (const p of h.men.map(i => S.people.get(i)).filter(p => p && p.trip === h.id)) { if (room <= 0) break; if (!F.ride && (TROOPS[p.trade]?.ride || p.trade === 'catapult')) continue; p.trip = f.id; f.men.push(p.id); room--; } h.men = h.men.filter(i => S.people.get(i)?.trip === h.id); if (!h.men.length) S.hosts.delete(h.id); S.sum = null; }
function set(S, f, e, back = false) { const from = whereAt(f), way = road(e.way, from); if (way.length < 2) way.push(from); f.way = way; f.need = shoreTime(S, lengthOf(way), hulls(S, f)); f.done = 0; f.h = 0; f.back = back; f.beach = !back && on(e.beach) ? [clamp(e.beach[0], -2040, 2040), clamp(e.beach[1], -2040, 2040)] : null; f.ring = !back && REGIONS[e.ring] && !REGIONS[e.ring].isle ? e.ring : null; }
/** They are there: the men wade ashore, the ships drop anchor. */
function arrive(S, f) {
  const [x, z] = f.way.at(-1); f.x = x; f.z = z; f.way = null; f.need = f.done = f.h = 0; if (f.back) { note(S, 'fleethome', f.nr, f.ships.length, riders(S, f).length); return release(S, f); }
  for (const [id, r] of Object.entries(REGIONS)) if (!r.isle && !S.regions.has(id) && hyp(r.at[0] - x, r.at[1] - z) < r.r * 0.95 && !lackWay(S, id)) discover(S, id);
  const men = riders(S, f); if (f.beach && men.length) { const [a, b] = f.beach, d = hyp(a - x, b - z), k = d > 260 ? 260 / d : 1; f.men = []; note(S, 'fleetlands', f.nr, men.length); landHost(S, f.id + 'h' + ++f.landed, men, x + (a - x) * k, z + (b - z) * k, f.ring); } else note(S, 'fleetlies', f.nr); f.beach = f.ring = null; }
/** So many minutes of study on the water. */
export function cruise(S, m) { if (!S.sea.squads?.size) return; for (const f of squads(S)) { f.ships = hulls(S, f).map(q => q.id); if (!f.ships.length) { release(S, f); continue; } f.men = riders(S, f).map(p => p.id); if (!f.way) { f.h += m / 60; continue; } f.done += m; if (f.done >= f.need) arrive(S, f); } }

export const SHORES = {
  /** Ships leave the harbour for a shore, with men or without. */
  shore(S, e) {
    if (S.sea.squads?.has(e.id) || !Array.isArray(e.way) || !on(e.way[0])) return; const l = [...new Set(Array.isArray(e.ships) ? e.ships : [])].map(i => S.sea.ships.get(i)).filter(q => q && !q.site && !q.trip && !q.isle && SHIPS[q.kind].cls !== 'fish'), men = [...new Set(Array.isArray(e.men) ? e.men : [])].map(i => S.people.get(i)).filter(p => p && TROOPS[p.trade] && !p.trip && !p.isle);
    if (lackShore(S, l, men, on(e.beach))) return; const from = [clamp(e.way[0][0], -2040, 2040), clamp(e.way[0][1], -2040, 2040)], way = road(e.way.slice(1), from); if (way.length < 2 || !carries(S, e, shoreKit(S, lengthOf(way), l, men.length, e.spare))) return;
    load(S, e); const f = { id: e.id, nr: S.sea.squadNr = (S.sea.squadNr ?? 0) + 1, ships: l.map(q => q.id), men: men.map(p => p.id), x: from[0], z: from[1], way: null, need: 0, done: 0, h: 0, back: false, beach: null, ring: null, landed: 0 }; for (const q of l) q.trip = f.id; for (const p of men) p.trip = f.id; (S.sea.squads ??= new Map()).set(f.id, f); set(S, f, { ...e, way: e.way.slice(1) }); S.sum = null; note(S, 'fleetout', f.nr, l.length, men.length); },
  /** On to another shore, if he likes with an army that waits on the beach. */
  shorego(S, e) { const f = squad(S, e.squad); if (!f || f.back || !hulls(S, f).length || !Array.isArray(e.way)) return; if (e.host) embark(S, f, e.host); set(S, f, e); note(S, 'fleetgoes', f.nr); },
  /** Home, with whoever is to come along. */
  shoreback(S, e) { const f = squad(S, e.squad); if (!f || f.back || !hulls(S, f).length) return; if (e.host) embark(S, f, e.host); set(S, f, { way: Array.isArray(e.way) ? e.way : [] }, true); note(S, 'fleetback', f.nr); },
};
void haven;

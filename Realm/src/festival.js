// Two things to look forward to: the games after a committee is finished, and guests who stay for some hours of study, ask for one thing and leave another.
// Both are paid with study and never with waiting: no clock, no chance but `luck` with keys that never change. Until the first of these deeds a kingdom is as it was, to the last coin. The words are in festivalwords.js.
import * as Q from './rules.js'; import { craftOf } from './earn.js'; import { TROOPS } from './catalog.js';

// MARK: the games
export const SPORTS = ['race', 'bow', 'wrestle', 'chess'];
/** Minutes of study for each of the four, and coins for the first, second, third and last place. Whoever comes first in all four gets the last two coins as well: thirty, which is what the three hours themselves bring. */
export const ROUND = 45, PRIZE = [7, 4, 2, 1], SWEEP = 2;
/** How good somebody is at it because of his work, and what the kingdom has to know for a little more. */
const GOOD = {
  race: { skill: 'horses', rest: 0.3, of: { rider: 0.9, ridebow: 0.9, knight: 0.8, scout: 0.7, herder: 0.6, saddler: 0.5, merchant: 0.4 } },
  bow: { skill: 'marksmen', rest: 0.14, of: { marksman: 0.74, ridebow: 0.66, archer: 0.6, hunter: 0.52, bowyer: 0.44, scout: 0.32, rider: 0.3, spear: 0.3, sword: 0.3, knight: 0.3, marine: 0.3, club: 0.24, catapult: 0.24 } },
  wrestle: { skill: 'drill', rest: 0.16, of: { knight: 0.64, marine: 0.62, sword: 0.6, smith: 0.58, spear: 0.52, club: 0.52, rider: 0.5, woodcutter: 0.5, mason: 0.5, miner: 0.5, catapult: 0.5, ridebow: 0.46, archer: 0.44, marksman: 0.44, builder: 0.42, hunter: 0.38, tanner: 0.36, carpenter: 0.36 } },
  chess: { skill: 'wisdom', rest: 0.16, of: { scholar: 0.7, healer: 0.58, merchant: 0.5, scout: 0.36, presser: 0.3, smith: 0.3, carpenter: 0.3, knight: 0.3 } },
};
/** What the animal adds in the race. Whoever has none runs on foot. */
export const MOUNT = { horse: 0.42, horse2: 0.42, camel: 0.36, donkey: 0.2 };
/** The day itself: up to so much better or worse. It asks for no name, so whoever is better never comes in behind whoever is not. */
const DAY = 0.12, TOWNS8 = ['Fas', 'Damas', 'Venezia', 'Tunis', 'Basra', 'Samarqand', 'Zanzibar', 'Qurtuba'];

/** Everybody who could take part today. */
export const atHome = S => [...S.people.values()].filter(p => !p.trip && !p.isle && (p.sore ?? 0) <= S.h);
/** The animal for the race: the one he names, or the best one there is. */
export const mount = (S, id = null) => { const b = S.beasts.get(id); return b && b.kind in MOUNT ? b : [...S.beasts.values()].filter(b => b.kind in MOUNT).sort((a, b) => MOUNT[b.kind] - MOUNT[a.kind] || (a.id < b.id ? -1 : 1))[0] ?? null; };
/** What somebody can really do, 0..0.95: his work, his stars or his years in the trade, what has been learned here, and in the race the animal under him. */
export function able(S, k, p, b = mount(S)) { const g = GOOD[k], hand = g.of[p.trade] ?? g.rest; return Q.clamp((k === 'race' ? (b ? MOUNT[b.kind] : 0) + 0.4 * hand : hand) + (TROOPS[p.trade] ? 0.05 * Q.stars(p) : 0.04 * craftOf(p)) + (Q.knows(S, g.skill) ? 0.06 : 0), 0, 0.95); }
/** Those at home, the best one first; among equals somebody who has nothing else to do that day. */
export const best = (S, k, busy = []) => { const b = mount(S), w = new Map(atHome(S).map(p => [p, able(S, k, p, b)])); return [...w.keys()].sort((p, q) => w.get(q) - w.get(p) || busy.includes(p.id) - busy.includes(q.id) || (p.id < q.id ? -1 : 1)); };

/** Committees he has finished since the founding. Days that have not come yet do not count, though the calendar may know them already. */
export const committees = (S, W) => { let n = 0; for (const [k, d] of W.days) if (k >= S.day0 && k <= Q.today(S)) n += d.c ?? 0; return n; };
const held = S => S.festival?.held ?? 0;
/** Games that are still to be held. They wait for him as long as he likes. */
export const owed = (S, W) => S.founded ? Math.max(0, committees(S, W) - held(S)) : 0;
/** Why there are no games now: null, or [reason, minutes of study that are left]. */
export const lackGames = (S, W) => !S.founded ? ['none'] : S.festival?.games ? ['runs', SPORTS.length * ROUND - S.festival.games.m] : !owed(S, W) ? ['committee'] : !atHome(S).length ? ['people'] : null;

/** Who comes from where, how strong they are, and in which place that leaves his own. */
function draw(S, nr, k, own) { const at = (...x) => Q.luck(S.founded, 'games', nr, ...x), towns = TOWNS8.slice().sort((a, b) => at(a) - at(b)).slice(0, 3), force = t => 0.34 + 0.5 * at(k, t), score = own + 2 * DAY * (at(k) - 0.5); return { place: 1 + towns.filter(t => force(t) > score).length, town: towns.sort((a, b) => force(b) - force(a))[0] }; }
/** Which animal of his opens the games, whether it was asked or not. */
const OPENS = { cock: ['cock'], dog: ['dog'], cat: ['cat', 'cat2'], goat: ['goat', 'goat2'], goose: ['goose'], cow: ['cow'] };
const opens = (S, nr) => { const has = new Set([...S.beasts.values()].map(b => b.kind)), l = Object.keys(OPENS).filter(k => OPENS[k].some(b => has.has(b))); return l.length ? l[nr % l.length] : 'any'; };
/** Minutes of study: every 45 of them one of the four is over, and its prize is his at once. */
function play(S, F, m) {
  const G = F.games; if (!G) return; G.m += m;
  while (G.done < SPORTS.length && G.m >= (G.done + 1) * ROUND - 1e-6) {
    const x = G.l[G.done++]; G.firsts += x.place === 1 ? 1 : 0; const c = PRIZE[x.place - 1] + (G.firsts === SPORTS.length ? SWEEP : 0);
    // whoever has gone or is on the road sends somebody else, who does as well as was expected of the first
    if (!atHome(S).some(p => p.id === x.who)) { const p = best(S, x.k)[0]; if (p) { x.instead = x.who; x.who = p.id; } }
    G.coins += c; S.purse += c; Q.note(S, 'fs' + x.k + x.place, x.who);
  }
  if (G.done === SPORTS.length) { F.last = G; F.games = null; Q.note(S, 'fsend', G.nr, G.firsts, G.coins); }
}

// MARK: the guests
export const GUESTS = ['traveller', 'poet', 'engineer', 'admiral'];
/** Hours of study each of them stays, and hours of study until the next one comes. */
export const STAY = { traveller: 3, poet: 4, engineer: 5, admiral: 5 }, REST = 8;
/** What they ask for the way: small things that everybody has. What they leave: never worth more than five hours, though a caravan asked its highest price for it. `hands` are minutes the builders have in hand. */
export const ASK = { traveller: [['grain', 30], ['greens', 20], ['grain', 30], ['wood', 25]], poet: [['fruit', 15], ['greens', 20], ['fruit', 15], ['wood', 25]], engineer: [['stone', 20], ['wood', 25], ['stone', 20], ['grain', 30]], admiral: [['wood', 25], ['grain', 30], ['greens', 20], ['stone', 20]] };
export const GIFT = { traveller: [['spice', 12], ['salt', 30], ['silk', 8], ['gold', 3]], poet: [['books', 8], ['oil', 30], ['pottery', 40], ['cloth', 30]], engineer: [['hands', 180], ['tools', 20], ['marble', 12], ['iron', 40]], admiral: [['pearls', 5], ['cloth', 30], ['planks', 60], ['salt', 30]] };
const FROM = { traveller: ['Samarqand', 'Fas', 'Zanzibar', 'Basra'], poet: ['Qurtuba', 'Damas', 'Basra', 'Fas'], engineer: ['Damas', 'Venezia', 'Qurtuba', 'Samarqand'], admiral: ['Tunis', 'Venezia', 'Zanzibar', 'Basra'] };
/** The guest with that number, always the same one: all four kinds come before one of them comes again, never the same twice running, and each of a kind asks, says and leaves something else than the one before. */
export function guestOf(S, nr) {
  const at = (...x) => Q.luck(S.founded, 'guest', ...x), round = Math.floor((nr - 1) / 4), turn = r => GUESTS.slice().sort((a, b) => at(r, a) - at(r, b)), l = turn(round); if (round && l[0] === turn(round - 1)[3]) [l[0], l[1]] = [l[1], l[0]];
  const kind = l[(nr - 1) % 4], next = (what, n) => (Math.floor(at(kind, what) * n) + round) % n, ask = next('ask', 4), gift = next('gift', 4); return { nr, kind, town: FROM[kind][next('town', 4)], ask, gift, wants: ASK[kind][ask], brings: GIFT[kind][gift], road: false };
}
const come = (S, I) => { I.guest = guestOf(S, ++I.nr); I.left = 0; Q.note(S, 'fscome' + I.guest.kind, I.guest.town); };
/** He takes along what he asked for, or as much of it as is still there, and leaves his gift in the same moment. */
function leave(S, I) { const { kind, wants: [g, n], brings: [b, k] } = I.guest; S.goods[g] = Math.max(0, Q.stock(S, g) - n); if (b === 'hands') S.bank += k; else { S.goods[b] = Q.stock(S, b) + k; S.had[b] = (S.had[b] ?? 0) + k; } I.last = I.guest; I.guest = null; I.left = REST * 60; Q.note(S, 'fsgift' + kind, b, k); }
/** Why nothing can be promised: null, or [reason, what is missing]. */
export function lackRoad(S) { const g = S.festival?.inn?.guest; if (!g) return ['none']; if (g.road) return ['promised']; const [w, n] = g.wants, miss = Math.ceil(n - Q.stock(S, w)); return miss > 0 ? [w, miss] : null; }
/** Minutes of study: the guest stays that long, and that long it is until the next one. A guest who has had no answer waits, and nothing is lost by it. */
function lodge(S, I, m) { while (m > 1e-6 && !(I.guest && !I.guest.road)) { const step = Math.min(m, I.left); I.left -= step; m -= step; if (I.left > 1e-6) return; if (I.guest) leave(S, I); else come(S, I); } }

/** Minutes of study that reach the kingdom. */
export function revel(S, m) { const F = S.festival; if (!F || !(m > 0)) return; play(S, F, m); if (F.inn) lodge(S, F.inn, m); }

const begun = S => S.festival ??= { held: 0, games: null, last: null, inn: null };
export const FESTIVAL = {
  /** The games number `nr` are opened, so the other device cannot open them again. `who`: { race, bow, wrestle, chess } whom he sends, `beast`: on which animal. Whoever cannot be found is replaced by the best one there is. Everything is settled now by what they can do today; the study brings it to light. */
  games(S, e, W) {
    if (lackGames(S, W) || e.nr !== held(S) + 1) return; const F = begun(S), nr = ++F.held, home = new Map(atHome(S).map(p => [p.id, p])), b = mount(S, e.beast), busy = [];
    F.games = { nr, h: S.h, m: 0, done: 0, firsts: 0, coins: 0, opens: opens(S, nr), l: SPORTS.map(k => { const p = home.get(e.who?.[k]) ?? best(S, k, busy)[0]; busy.push(p.id); return { k, who: p.id, ...(k === 'race' ? { beast: b?.kind ?? null } : {}), ...draw(S, nr, k, able(S, k, p, b)) }; }) }; Q.note(S, 'fsgames', nr);
  },
  /** The guest house is opened, and somebody is at the door already. */
  guesthouse(S) { if (!S.founded || S.festival?.inn) return; const I = begun(S).inn = { nr: 0, guest: null, last: null, left: 0 }; Q.note(S, 'fsinn'); come(S, I); },
  /** What the guest asks for will be ready when he leaves. Only now his hours begin. */
  guestroad(S, e) { if (lackRoad(S) || e.nr !== S.festival.inn.guest.nr) return; const I = S.festival.inn; I.guest.road = true; I.left = STAY[I.guest.kind] * 60; },
};

// MARK: how it is told
/** How many ways there are to tell each place. */
export const TELL = { horse: 3, camel: 2, donkey: 2, foot: 2, bow: 3, wrestle: 3, chess: 3, end: 2, call: 3 };
const ways = (S, k, nr) => (Math.floor(Q.luck(S.founded, 'tell', k) * TELL[k]) + nr) % TELL[k];
/** Lines are a key of festivalwords.js with its values, and a value says what it names: { who } somebody here, { town } one of TOWNS. */
export const callLine = (S, nr = held(S) + 1) => [`fs.call.${ways(S, 'call', nr)}`];
export const openLine = G => [`fs.open.${G.opens}`];
/** One of the four that is over: how it went, and before it who went instead of whom, if somebody did. */
export function sportLines(S, G, x) { const k = x.k !== 'race' ? x.k : !x.beast ? 'foot' : x.beast === 'horse2' ? 'horse' : x.beast; return [...(x.instead ? [['fs.instead', { who: x.instead }, { who: x.who }]] : []), [`fs.${k}.${x.place}.${ways(S, k, G.nr)}`, { who: x.who }, { town: x.town }]]; }
export const endLine = (S, G) => [`fs.end.${G.firsts}.${ways(S, 'end', G.nr)}`];
export const askLine = g => [`fs.${g.kind}.ask.${g.ask}`, { town: g.town }], giftLine = g => [`fs.${g.kind}.gift.${g.gift}`, { town: g.town }];
/** What is said about a guest while he is here: something else after every hour, and he does not begin with the same thing as the last one of his kind. */
export const stayLine = (S, I) => [`fs.${I.guest.kind}.stay.${(Math.floor((STAY[I.guest.kind] * 60 - I.left) / 60 + 1e-6) + Math.floor((I.guest.nr - 1) / 4)) % 3}`];

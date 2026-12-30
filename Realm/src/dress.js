// Every people in its own dress: what goes on the head, how the hair is worn, what hangs over the shoulders, in which colours. Only for the eye: no rule asks for it.
import { WEAR, wear } from './folk.js'; import { HAT, DO, OVER, PATTERN, SHUT, kitted } from './kit.js'; import { luck } from './rules.js'; import { TRIBES } from './tribes.js'; import { OVERSEAS } from './seas.js';
/** One people. `s`: skins 0 (light) to 3 (dark), 4 (fair); `h`: hair 0 black 1 dark brown 2 brown 4 fair 5 red; `m`, `f`: ways its men and women dress, the first ones worn most; `g`: its men under arms; `a`: colours of shirt and dress, `b`: trousers and vest, `c`: hats, belts and threads, `d`: the cloth over it; `p`: what is woven into that. */
const P = (s, h, m, f, g, a, b, c, d, p = 'plain') => ({ s: [...s].map(Number), h: [...h].map(Number), m, f, g, a: a.split(' ').map(Number), b: b.split(' ').map(Number), c: c.split(' ').map(Number), d: d.split(' ').map(Number), p });
export const FOLKS = {
  // the first island and its islets
  sanobar: P('112', '0', ['wrap coat sash', 'wrap vest sash', 'long plume coat', 'braids sash vest'], ['long shawl', 'braids beads shawl', 'plait shawl'], 'long plume sash', '1 14 2 10', '7 2', '3 13 4', '3 4 12', 'stripe'),
  jabal: P('112', '0', ['cap vest sash beard', 'cap coat sash', 'hair vest shawl'], ['plait beads shawl', 'knot shawl', 'veil collar'], 'cap sash', '1 0 14', '7 5', '13 8', '13 5 4', 'zigzag'),
  rih: P('122', '0', ['long plume collar', 'braids plume', 'braids beads shawl', 'bonnet long collar'], ['braids beads collar', 'braids shawl', 'long band collar'], 'braids plume collar', '1 0 2', '2 7', '3 4 13', '3 4 14', 'diamond'),
  qasab: P('222', '0', ['band kilt sash', 'cone vest', 'bun kilt sash', 'hair kilt'], ['knot sash', 'cone sash', 'bun wreath sash'], 'band kilt sash', '14 7 1', '8 4', '13 3', '3 15 9', 'check'),
  lulu: null,
  ramla: P('223', '0', ['turban muffle robe beard', 'turban muffle robe coat', 'turban robe beard'], ['scarf coins', 'wrap coins shawl', 'veil coins'], 'turban muffle coat', '4 4 14', '4 8', '4 4 14', '4 14', 'stripe'),
  sakhr: P('122', '0', ['chullo poncho hair', 'chullo poncho hair', 'brim poncho hair', 'fan collar kilt cape'], ['braids brim shawl', 'braids shawl', 'plait brim shawl'], 'chullo sash hair', '14 0 7', '8 7', '3 13 15', '3 13 9 4', 'zigzag'),
  nar: P('122', '0', ['bun cape kilt collar', 'bun kilt sash', 'plume bun cape'], ['long band cape', 'long laurel shawl', 'long plume'], 'bun plume kilt', '7 2 1', '7 8', '3 8', '0 7 8', 'zigzag'),
  haida: P('112', '0', ['cone cape hair', 'long fur cape', 'plume long cape'], ['long shawl cone', 'braids shawl', 'long collar shawl'], 'cone cape', '1 10 8', '8 7', '8 13', '13 8', 'diamond'),
  nahr: P('222', '0', ['plume bob collar kilt', 'bob band sash collar', 'fan bob collar kilt', 'bob laurel kilt'], ['long beads collar', 'bob plume collar', 'long wreath collar'], 'bob plume collar kilt', '7 10 2', '7 12', '3 13 15', '15 3', 'grass'),
  rapanui: P('122', '0', ['bun plume kilt collar', 'long laurel kilt', 'bun cape kilt'], ['long wreath collar', 'long laurel', 'bun wreath shawl'], 'bun plume kilt', '0 1 7', '7 2', '3 13', '14 0', 'grass'),
  sunbul: P('122', '0', ['fan collar kilt cape', 'band kilt sash long', 'bun beads kilt collar', 'sun kilt sash hair'], ['wrap collar', 'braids beads shawl', 'bun wreath collar'], 'plume kilt collar', '14 0 14', '14 1', '6 3 13', '14 13 6', 'diamond'),
  qamar: P('122', '0', ['fan collar cape kilt', 'bun cape kilt', 'band cape kilt hair', 'bob collar kilt'], ['braids collar', 'braids wreath shawl', 'plait beads collar'], 'fan kilt collar', '14 0 2', '1 7', '6 13 12', '13 6 14', 'diamond'),
  pirates: P('4023', '01452', ['tricorn coat beard long', 'band vest sash beard', 'brim coat beard', 'band sash hair'], ['band long shawl', 'tricorn long shawl', 'brim plait shawl'], 'band sash beard', '14 0 11', '8 7 4', '13 8 3', '13 4 8', 'stripe'),
  nakhl: P('122', '0', ['laurel collar kilt hair', 'wreath kilt long', 'cape kilt band', 'sun kilt hair'], ['wreath long shawl', 'wreath long collar', 'laurel long'], 'laurel kilt cape', '10 14 15', '2 7', '15 13', '15 13 6', 'batik'),
  // under the mountain
  swahili: P('233', '0', ['cap robe', 'cap robe coat', 'cap vest beard', 'turban robe'], ['scarf shawl', 'wrap shawl', 'scarf coins'], 'cap sash', '14 14 0', '14 0', '14 15', '10 4 15 9', 'batik'),
  drums: P('333', '0', ['cap robe poncho', 'cap poncho', 'afro sash robe', 'cap robe collar'], ['wrap shawl collar', 'wrap shawl', 'wrap collar'], 'cap sash collar', '4 9 14', '4 9', '13 15 9', '9 4 10 6', 'stripe'),
  saqr: P('122', '0', ['band long kilt', 'band long vest', 'band long shawl', 'band braids collar'], ['long band shawl', 'braids shawl collar', 'plait collar'], 'band long sash', '1 0 14', '2 7', '3 13', '3 7 6', 'zigzag'),
  kuba: P('333', '0', ['plume kilt collar', 'cap kilt collar', 'beads sash kilt', 'afro kilt collar'], ['afro beads shawl', 'wrap shawl', 'knot collar shawl'], 'plume kilt collar', '2 7 10', '7 2', '15 13', '15 1', 'diamond'),
  herds: P('333', '0', ['cape collar beads', 'sash collar', 'plait sash collar', 'cape collar'], ['beads afro collar shawl', 'coins afro collar shawl', 'plait collar shawl'], 'plait sash collar', '13 13 3', '13 3', '4 8', '13 13 9', 'check'),
  zulu: P('333', '0', ['band kilt collar fur', 'plume kilt collar', 'beads kilt collar', 'afro sash kilt'], ['flare collar shawl', 'flare collar', 'afro beads collar'], 'plume kilt collar', '7 7 8', '7 8', '13 3', '1 7', 'grass'),
  // the long nights
  kurds: P('011', '011', ['turban beard vest sash', 'turban vest sash', 'cap beard vest sash'], ['veil coins sash', 'scarf coins', 'veil coins shawl'], 'turban beard sash', '1 6 0', '7 8', '13 9 8', '13 15 9 4', 'batik'),
  thalj: P('112', '0', ['furhood coat', 'furhood', 'furhood shawl'], ['furhood braids', 'furhood braids shawl'], 'furhood coat', '0 1 14', '7 1', '4 3', '0 14 1', 'plain'),
  amazigh: P('011', '011', ['hood beard robe', 'turban beard robe sash', 'turban coat beard robe'], ['scarf coins shawl', 'veil coins shawl', 'band braids coins'], 'turban beard sash', '14 0 15', '1 7', '15 13 4', '14 13 0', 'stripe'),
  zahr: P('011', '011', ['turban beard robe coat', 'cap robe beard coat', 'turban robe sash'], ['veil beads', 'veil coins', 'scarf beads'], 'turban beard coat', '9 6 11 3', '4 9', '15 14 13', '9 3 11', 'batik'),
  roma: P('112', '001', ['brim vest beard sash', 'band vest sash hair', 'brim vest hair'], ['band long shawl coins', 'coins braids shawl', 'band plait shawl'], 'band vest sash', '14 13 9', '8 7', '8 13 3', '13 9 15 4', 'batik'),
  andalus: P('011', '011', ['turban beard robe', 'turban robe coat beard', 'cap robe beard'], ['scarf', 'veil beads', 'scarf shawl'], 'turban beard coat', '14 6 11 0', '4 14', '6 13 15', '6 3 14', 'diamond'),
  suhail: P('333', '0', ['turban robe muffle', 'turban robe beard', 'cap robe coat'], ['wrap collar', 'wrap shawl', 'scarf coins'], 'turban robe', '11 14 4', '4 14', '14 4 15', '15 4 10', 'zigzag'),
  // the kingdom of the north
  bear: P('440', '4524', ['long beard fur cape', 'beard hair cape fur', 'braids beard fur', 'furhat beard cape'], ['braids fur', 'plait shawl', 'long beads shawl'], 'beard fur braids', '1 4 10', '7 8', '7 13', '7 4 8', 'plain'),
  irish: P('440', '5524', ['beret beard cape', 'long beard cape', 'hair vest beard'], ['long shawl', 'braids shawl', 'long wreath shawl'], 'long beard cape', '14 5 0', '7 5', '12 7', '14 12 15', 'tartan'),
  sami: P('440', '4212', ['furhat shawl coat', 'furhat beard coat', 'furhat shawl'], ['furhat braids shawl', 'coins braids shawl', 'furhat plait shawl'], 'furhat coat', '4 4 13', '8 4', '13 4', '13 4', 'zigzag'),
  raven: P('440', '4205', ['braids beard cape', 'long beard cape fur', 'beard hair cape'], ['braids shawl', 'long fur', 'plait cape'], 'braids beard cape', '8 11 1', '8 7', '8 3', '8 4', 'plain'),
  russians: P('440', '4242', ['furhat beard coat', 'furhat beard coat sash', 'hair beard sash'], ['kokosh plait', 'scarf shawl', 'kokosh plait shawl'], 'furhat beard coat', '14 13 11', '8 4', '13 15', '13 14', 'batik'),
  // the unfinished republic
  phoenicians: P('011', '001', ['band long beard robe', 'cap beard robe sash', 'laurel beard robe cape'], ['veil beads', 'veil collar', 'long beads shawl'], 'band beard cape', '9 14 9', '9 4', '15 9', '9 9 14', 'plain'),
  chisel: P('401', '0121', ['laurel hair beard robe sash', 'hair robe sash', 'beard hair robe sash'], ['knot band sash', 'bun laurel sash', 'veil sash'], 'hair beard cape', '14 14 0', '14 1', '11 4', '14 11 0', 'plain'),
  spartans: P('401', '0112', ['long beard cape', 'long beard robe cape', 'hair beard cape'], ['plait cape', 'knot band cape', 'long shawl'], 'crest beard cape', '13 14 0', '7 13', '13 13', '13', 'plain'),
  olivefolk: P('011', '011', ['ghutra beard robe vest', 'ghutra beard vest', 'ghutra robe coat beard'], ['scarf shawl', 'scarf coins', 'scarf'], 'ghutra beard sash', '14 8 13 0', '8 7', '14 13', '13 8', 'diamond'),
  gauls: P('440', '4542', ['long beard cape', 'plait beard cape', 'braids beard cape'], ['braids shawl', 'plait shawl', 'braids cape'], 'long beard cape', '0 10 5', '4 13', '13 7', '10 4 5', 'check'),
  // the kingdom of bells
  wool: P('440', '5424', ['beret beard kilt sash', 'beret kilt sash', 'hair beard kilt sash'], ['long shawl', 'plait beret shawl', 'knot shawl'], 'beret beard kilt sash', '14 0 11', '7 8', '4 8', '13 12 4', 'tartan'),
  celts: P('440', '5542', ['long beard cape', 'braids beard cape', 'hood beard cape'], ['long cape', 'braids collar shawl', 'long laurel cape'], 'long beard cape', '5 12 1', '7 5', '15 12', '12 5 10', 'tartan'),
  afghans: P('011', '001', ['beret beard robe vest shawl', 'turban beard robe vest', 'turban beard robe shawl'], ['scarf coins', 'veil coins', 'scarf coins shawl'], 'turban beard shawl', '1 0 11', '1 0', '7 14 8', '2 7 14', 'plain'),
  dutch: P('440', '4424', ['brim beard vest', 'cap vest hair', 'brim coat hair'], ['beret knot shawl', 'beret plait', 'beret braids shawl'], 'brim vest', '14 11 4', '8 4', '8 14', '14 13', 'check'),
  legion: P('401', '0121', ['hair robe sash', 'laurel hair robe sash', 'hair cape beard'], ['knot shawl', 'bun sash', 'veil sash'], 'crest cape kilt', '14 13 14', '13 7', '13', '13 14 13', 'plain'),
  // the pepper coast
  pepper: P('333', '0', ['turban kilt sash', 'hair beard kilt sash', 'turban kilt beard'], ['plait wreath sash', 'plait beads sash', 'knot wreath sash'], 'turban kilt sash', '14 1 15', '14 1', '13 15 10', '10 13 15 9', 'stripe'),
  bajau: P('223', '0', ['cone kilt', 'udeng kilt vest', 'band sash hair'], ['veil', 'wrap shawl', 'long wreath shawl'], 'udeng sash', '6 11 15', '8 4', '15 6', '15 6 3', 'stripe'),
  bugis: P('222', '0', ['udeng kilt vest', 'udeng kilt coat', 'cone kilt'], ['bun sash', 'bun wreath sash', 'veil sash'], 'udeng kilt sash', '14 8 4', '8 7', '15 13', '13 4 9', 'check'),
  elephants: P('233', '0', ['turban kilt beard', 'hair kilt sash', 'turban kilt sash'], ['plait wreath sash', 'knot beads sash', 'plait shawl'], 'turban kilt beard', '14 14 1', '14 0', '15 13', '14 0', 'stripe'),
  thai: P('122', '0', ['band kilt sash hair', 'spire kilt collar', 'cone kilt', 'bun kilt sash'], ['bun collar sash', 'spire knot collar sash', 'bun wreath sash'], 'band kilt sash hair', '14 6 9', '9 4', '15 13', '9 6 13', 'diamond'),
  // the land that remembers
  reedpen: P('122', '0', ['bob kilt collar', 'nemes kilt collar', 'cap kilt sash'], ['bob band collar', 'bob coins collar', 'bob beads collar'], 'nemes kilt collar', '14 14 0', '14', '4 11 15', '14 4', 'plain'),
  ethiopia: P('333', '0', ['turban robe beard shawl', 'afro cape', 'cap robe shawl beard'], ['plait shawl', 'braids beads shawl', 'veil'], 'turban beard cape', '14 14 0', '14', '14 13', '14', 'stripe'),
  capoeira: P('333', '0', ['band sash afro', 'sun hair sash', 'braids band sash', 'hair vest'], ['wrap collar', 'wrap shawl', 'afro wreath'], 'band sash afro', '14 0 14', '14', '15 13 4', '15 13 4', 'stripe'),
  stonewards: P('122', '0', ['nemes kilt', 'cap kilt sash', 'bob kilt collar', 'band kilt hair'], ['bob band', 'bob collar', 'long band'], 'nemes kilt collar', '0 14 1', '14 1', '3 15', '14 0', 'plain'),
  nubia: P('333', '0', ['plume afro collar kilt', 'cap collar kilt sash', 'band kilt collar'], ['afro collar shawl', 'braids beads collar', 'wrap collar'], 'plume afro collar kilt', '14 13 0', '13 14', '13 15', '13 15', 'diamond'),
  // open grass
  scythia: P('401', '2145', ['hood beard coat', 'long beard coat', 'furhat beard coat'], ['hood plait', 'furhat braids shawl', 'long coins cape'], 'hood beard coat', '13 10 4', '4 7', '15 13', '10 13', 'zigzag'),
  turks: P('401', '011', ['fez beard vest sash', 'turban beard vest sash', 'fez coat beard robe'], ['scarf coins', 'fez plait shawl', 'scarf shawl'], 'fez beard sash', '14 6 11', '4 13', '13 13 3', '13 4 6', 'batik'),
  bluewind: P('112', '0', ['furhat robe sash', 'furhat robe coat', 'plait furhat robe'], ['furhat braids', 'furhat braids shawl', 'coins braids'], 'furhat braids coat', '4 11 6', '7 8', '4 13', '15 13', 'plain'),
  eagle: P('112', '01', ['furhat beard coat robe', 'furhat coat robe', 'furhat beard shawl'], ['furhat braids', 'veil coins', 'furhat plait shawl'], 'furhat beard coat', '7 13 4', '7 8', '13 3', '3 13 15', 'diamond'),
  tatars: P('401', '0122', ['cap beard vest robe', 'cap vest sash', 'furhat beard coat robe'], ['fez plait shawl', 'veil shawl', 'scarf coins'], 'furhat beard vest', '14 6 12', '8 4', '12 13 15', '12 13', 'batik'),
  // the empire of the right moment
  haenyeo: P('401', '0', ['bun coat', 'cone coat', 'band bun vest'], ['band knot', 'cone knot', 'beret knot shawl'], 'band bun coat', '14 14 0', '14 8', '14', '14 8', 'plain'),
  tea: P('401', '0', ['cone hair', 'bun robe coat', 'cone coat', 'bun robe'], ['knot shawl', 'cone plait', 'bun wreath'], 'cone vest', '6 12 1', '7 8', '7 5', '5 12', 'plain'),
  vietnam: P('112', '0', ['cone', 'cone vest', 'turban robe', 'band hair'], ['cone plait', 'cone knot', 'band knot'], 'cone sash', '7 9 14', '8 14', '7 13', '9 7', 'plain'),
  samurai: P('401', '0', ['bun robe coat', 'bun robe', 'cone robe'], ['knot', 'bun wreath', 'knot shawl'], 'kabuto', '4 8 14', '8 4', '13 8', '4 8 13', 'diamond'),
  moonsilk: P('401', '0', ['bun robe coat', 'cap robe coat', 'cone robe'], ['bun wreath shawl', 'knot wreath', 'bun beads shawl'], 'bun coat', '11 14 9', '14 8', '13 15', '9 11 13', 'batik'),
  // the empire of ash
  outback: P('333', '02', ['band beard cape', 'band afro sash', 'beard afro cape collar'], ['long band shawl', 'afro band shawl', 'long shawl collar'], 'band beard sash', '10 2 7', '7 2', '3 14', '10 7', 'batik'),
  bali: P('222', '0', ['udeng kilt sash', 'udeng kilt', 'udeng kilt vest'], ['bun wreath sash', 'spire knot sash', 'knot wreath sash'], 'udeng kilt sash', '14 15 0', '8 14', '14 15', '8 14 8', 'check'),
  cowboys: P('4402', '1245', ['brim vest beard', 'brim poncho beard', 'brim vest hair'], ['brim plait shawl', 'brim braids', 'long shawl'], 'brim vest beard', '11 14 3', '4 7', '7 2 8', '3 2 4', 'stripe'),
  mist: P('401', '0', ['cone coat', 'bun vest', 'shroud'], ['knot shawl', 'cone knot', 'knot'], 'shroud', '8 4 7', '8', '8 4', '8', 'plain'),
  clockmakers: P('440', '4122', ['alpine beard vest', 'alpine vest hair', 'cap apron beard'], ['wreath braids', 'beret braids shawl', 'braids shawl'], 'alpine vest', '14 0 14', '5 7 8', '12 8', '13 12', 'batik'),
};
/** What people wear in the towns of the other rulers. */
const REALM = { samar: 'zahr', bells: 'dutch', kilima: 'swahili', norvik: 'raven', thalassa: 'chisel', malabar: 'elephants', kemt: 'reedpen', orda: 'bluewind', longjing: 'moonsilk', ash: null };
/** The people of a place, of a tribe or of a whole realm. */
export const peopleOf = region => FOLKS[region] ? region : region in REALM ? REALM[region] : Object.keys(TRIBES).find(k => TRIBES[k].lands.includes(region)) ?? REALM[OVERSEAS[region]?.isle] ?? null;
const COVER = ['turban', 'ghutra', 'helmet', 'straw', 'hair'], HELD = wear('hoe', 'axe', 'pick', 'hammer', 'spear', 'sword', 'shield', 'bow', 'basket', 'log', 'lantern', 'can', 'rod', 'book', 'net', 'saw');
/** Which people sends which soldiers. */
export const SENDER = Object.fromEntries(Object.entries(TRIBES).filter(([, t]) => t.send?.unit).map(([k, t]) => [t.send.unit, k]));
/** Somebody `g` (see garb in life.js) as one of a people. `arms`: he stands under arms; then `dyes` are the colours he fights for. */
export function clothe(g, id, people, arms = false, dyes = null) {
  const q = FOLKS[people]; if (!q) return g; const man = g.kind === 'man', pick = (l, k) => l[Math.floor(luck(id, k, people) * l.length)], ways = man ? arms ? [q.g] : q.m : q.f, way = ways[Math.min(ways.length - 1, Math.floor(luck(id, 'way', people) ** 1.35 * ways.length))].split(' ');
  let hat = 0, hair = 0, over = 0; const on = man ? [] : ['dress']; for (const w of way) if (HAT[w]) hat ||= HAT[w]; else if (DO[w]) hair = DO[w]; else if (OVER[w]) over |= OVER[w]; else if (WEAR[w]) on.push(w);
  if (!man && !hair && !on.includes('scarf')) hair = DO.knot; if (man && !hair && !on.some(w => COVER.includes(w)) && !((SHUT >>> hat) & 1)) on.push('hair'); if (arms) on.push('tabard', ...(g.mask & wear('mail') ? ['mail'] : [])); const own = wear(...on), out = { ...g, mask: ((g.mask & HELD) | own) >>> 0, bare: ((g.bare & HELD) | own) >>> 0 };
  const a = pick(q.a, 'a'), b = pick(q.b, 'b'), c = pick(q.c, 'c'); let d = pick(q.d, 'd'); if (d === a && q.d.length > 1) d = q.d[(q.d.indexOf(d) + 1) % q.d.length]; out.dyes = arms && dyes ? [dyes[0], dyes[1], dyes[2], d] : [a, b, c, d];
  out.hair = (g.old ? 3 : pick(q.h, 'h')) + 8 * kitted(hat, hair, over, PATTERN[q.p]); if (g.tone > 7) out.tone = g.tone - (g.tone & 7) + pick(q.s, 's'); return out;
}

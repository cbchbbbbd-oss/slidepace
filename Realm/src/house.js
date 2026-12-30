// The house of the ruler: his title and how he looks, up to four marriages with grown women who were asked and said yes, children who are born and grow up with hours of study, and what they do once they are grown.
// Every event is a new kind, so that an older version of the kingdom on the other device passes over it and goes on as before. Nothing of all this counts before he has opened his house.
import { STATES, KIN } from './seas.js'; import { TRIBES, KINSHIP, trustOf, met, join } from './tribes.js'; import { favour, kinship } from './sea.js';
import { HOUR, clamp, sum, luck, knows, totals, note, spend } from './rules.js';

const now = S => S.h * HOUR - (S.tz ?? 0) * 60e3;
/** How it begins: the doors of the house are closed. */
export const freshHouse = () => ({ open: null, title: 0, look: 0, wives: [], kids: new Map(), suits: [], kinwed: {}, no: null });
export const TITLES = [['Sultan', 'السلطان'], ['King', 'الملك'], ['Emir', 'الأمير'], ['Sheikh', 'الشيخ']];
/** How he looks. id: for the figure in the scene. */
export const LOOKS = [{ id: 'court', n: ['Robe and turban', 'بشت وعمامة'], pic: 'p-merchant' }, { id: 'rider', n: ['Cloak of a rider', 'عباية فارس'], pic: 'p-ridebow' }, { id: 'armour', n: ['Armour', 'درع'], pic: 'p-knight' }, { id: 'scholar', n: ['Robe of a scholar', 'ثوب عالم'], pic: 'p-scholar' }];
/** What a child can learn, and from whom. gift: whom he or she makes stronger as a commander. */
export const CALLINGS = {
  commander: { n: ['Commander', 'قائد'], f: ['Commander', 'قائدة'], by: 'tariq', gift: 'ride', pic: 'p-rider', d: ['Learns under Tariq: horsemen +12% under this command.', 'التعليم عند طارق: الفرسان +12% تحت هالقيادة.'] },
  admiral: { n: ['Admiral', 'أمير بحر'], f: ['Admiral', 'أميرة بحر'], by: 'juhayna', gift: 'sea', pic: 'p-marine', d: ['Learns under Juhayna: men of the sea +12% under this command.', 'التعليم عند جهينة: رجال البحر +12% تحت هالقيادة.'] },
  scholar: { n: ['Scholar', 'عالم'], f: ['Scholar', 'عالمة'], by: 'ilyas', gift: 'teach', pic: 'p-scholar', d: ['Learns under Ilyas: every tactic is learned 15% sooner.', 'التعليم عند إلياس: كل خطة تتعلمها أسرع 15%.'] },
  steward: { n: ['Steward', 'وزير'], f: ['Steward', 'وزيرة'], by: 'idris', gift: 'care', pic: 'p-merchant', d: ['Learns under Idris: a land governed by this hand is twice as loyal.', 'التعليم عند إدريس: الأرض اللي تحت هالحكم ولاؤها الضعف.'] },
};
const CRAFT = { qais: 'commander', hind: 'scholar', badr: 'admiral', reem: 'steward' }, ASKING = { king: 35, kin: 40 };
const NAMES = { m: [['Faisal', 'فيصل'], ['Yazan', 'يزن'], ['Sultan', 'سلطان'], ['Taym', 'تيم'], ['Majid', 'ماجد'], ['Azzam', 'عزّام'], ['Nawaf', 'نوّاف'], ['Hamad', 'حمد']], f: [['Noura', 'نورة'], ['Mahra', 'مهرة'], ['Lujain', 'لجين'], ['Alya', 'عليا'], ['Jawaher', 'جواهر'], ['Haya', 'هيا'], ['Shaikha', 'شيخة'], ['Wasan', 'وسن']] };
const TREES = ['oak', 'cypress', 'palm', 'almond', 'orange', 'pine'];
/** What a woman wants to find in the capital before she says yes. */
export const WISHES = {
  trees: { n: ['twelve trees in the town', '12 شجرة في المدينة'], ok: S => sum(TREES, k => S.count[k] ?? 0) >= 12 }, forge: { n: ['a smithy', 'ورشة حدادة'], ok: S => !!S.count.forge }, horses: { n: ['three horses in the stables', 'ثلاث خيول في الإسطبل'], ok: S => totals(S).horses >= 3 }, clinic: { n: ['a house of healing', 'دار شفاء'], ok: S => !!S.count.clinic },
  ship: { n: ['a ship of your own', 'سفينة لك'], ok: S => S.sea.ships.size > 0 }, well: { n: ['water for everybody', 'ماء يكفي الكل'], ok: S => totals(S).water >= S.people.size }, wisdom: { n: ['a House of Wisdom', 'بيت حكمة'], ok: S => !!S.count.wisdom }, lanterns: { n: ['six lanterns in the streets', 'ستة فوانيس في الشوارع'], ok: S => (S.count.lantern ?? 0) >= 6 },
};

// MARK: who belongs to it
/** His marriages: the one with a house over the sea that was there before, and those that came after. Never more than four. */
export const FOUR = 4, wives = S => { const k = S.sea.wed.king; return [...(k ? [{ id: 'first', to: k, who: S.sea.states[k].kin.theirs, s: S.sea.states[k].kin.s }] : []), ...S.house.wives]; };
const houseOf = to => STATES[to] ?? TRIBES[to];
/** The painted face of somebody one may marry; the tribe of Suhail had his name first. */
export const portrait = id => [...Object.values(STATES), ...Object.values(TRIBES)].some(q => q.match?.some(x => x.id === id)) ? 'p-' + (id === 'suhail' ? 'suhail2' : id) : null;
export const person = (to, who) => houseOf(to)?.match.find(x => x.id === who) ?? null;
/** Minutes of study from the cradle to the day on which nobody can tell them what to do any more; without a teacher they stay twelve. */
export const GROWN = 120 * 60, ADULT = 22, SCHOOL = 12 / ADULT * GROWN, BIRTHS = [60 * 60, 150 * 60];
export const ageOf = k => Math.floor(ADULT * k.done / GROWN + 1e-6);
/** Everybody of his blood: { id, n, sex, age, calling, wed, job }. job: ['lead'], ['govern', land] or null. */
export function family(S) { const of = (p, age, calling, kid) => ({ ...p, age, calling, kid, wed: S.sea.wed[p.id] ?? S.house.kinwed[p.id]?.to ?? null, job: S.war.captains.has('k:' + p.id) ? ['lead'] : [...S.regions].filter(([, L]) => L.gov === p.id).map(([id]) => ['govern', id])[0] ?? null }); return [...KIN.map(p => of(p, p.age, CRAFT[p.id], null)), ...[...S.house.kids.values()].map(k => of({ id: k.id, n: k.name ? [k.name, k.name] : k.n, sex: k.sex }, ageOf(k), k.calling, k))]; }
export const relative = (S, id) => family(S).find(p => p.id === id) ?? null, grown = (S, id) => { const p = relative(S, id); return !!p && p.age >= ADULT && !!p.calling; };
export const scholars = S => S.house.open === null ? 0 : sum(family(S), p => p.calling === 'scholar' && p.age >= ADULT ? 1 : 0);
/** What a governor does for a land: loyalty a day, and how much more it brings in. */
export const ruling = (S, L) => { const p = L.gov && relative(S, L.gov); return !p ? [0, 1] : p.calling === 'steward' ? [6, 1.3] : [3, 1.15]; };

// MARK: asking
const palace = S => { let n = 0; for (const t of S.things.values()) if (['palace', 'manor'].includes(t.kind)) n += t.site ? t.level - 1 : t.level; return n; };
export const suitPrice = (S, to, mine) => ({ coins: mine === 'sultan' ? STATES[to] ? 260 : 180 + Math.round((TRIBES[to].power - 95) / 215 * 7) * 10 : 220, goods: {}, minutes: (mine === 'sultan' ? ASKING.king : ASKING.kin) * 60 });
const promised = (S, to, who) => wives(S).some(w => w.to === to && w.who === who) || Object.values(S.house.kinwed).some(w => w.to === to && w.who === who) || S.sea.states[to]?.kin?.theirs === who;
/** Why nobody can be asked now: null, or [reason, what]. mine: 'sultan', or one of his house. */
export function lackSuit(S, to, who, mine) {
  const H = S.house, p = person(to, who), x = S.sea.states[to]; if (!p) return ['none']; if (H.open === null) return ['open']; if (!knows(S, 'dynasty')) return ['skill', 'dynasty']; if (x ? x.open === null : !S.tribes[to] || !met(S, to)) return ['far']; if (x?.fallen) return ['fallen']; if (!x && !S.tribes[to].hello) return ['greet']; if (promised(S, to, who)) return ['taken']; if (x && (x.kin || x.pact === 'vassal' || x.talk?.kind === 'marry')) return ['has']; if (H.suits.some(q => q.to === to || (q.mine === 'sultan') === (mine === 'sultan'))) return ['runs'];
  if (mine === 'sultan') return p.to !== 'king' ? ['none'] : wives(S).length >= FOUR ? ['four'] : null; const k = relative(S, mine); if (!k || k.sex !== p.to) return ['none']; if (k.age < ADULT || !k.calling) return ['young']; return k.wed ? ['wed'] : null; }
/** What she, or he, would say today: null for yes, or the reason. */
export function refusal(S, to, who, mine) { const p = person(to, who); if (mine === 'sultan' && palace(S) <= wives(S).length) return ['rooms', wives(S).length + 1]; if (S.mood < 45) return ['mood', Math.round(S.mood)]; if (STATES[to]) { const f = favour(S, to, 'marry'); return f.p < 0.45 ? ['cold', Math.round(f.p * 100), 45] : null; } const v = trustOf(S, to); return v < KINSHIP ? ['trust', v, KINSHIP] : p.wish && !WISHES[p.wish].ok(S) ? ['wish', p.wish] : null; }

// MARK: while he studies
/** m minutes of study: envoys with a question, cradles, and children who grow. */
export function household(S, m) {
  const H = S.house; if (H.open === null) return; for (const q of H.suits.slice()) { q.done += m; if (q.done < q.need - 1e-6) continue; H.suits.splice(H.suits.indexOf(q), 1); replied(S, q, Math.max(0, q.done - q.need)); }
  for (const k of H.kids.values()) { if (k.done >= GROWN) continue; const had = k.done; k.done = Math.min(k.calling ? GROWN : SCHOOL, k.done + m); if (!k.calling && had < SCHOOL && k.done >= SCHOOL) note(S, 'schoolage', k.id); if (k.done >= GROWN - 1e-6) { k.done = GROWN; note(S, 'grownup', k.id); } }
  for (const w of wives(S)) for (let i = 0; i < BIRTHS.length; i++) { const id = w.id + '-' + i, over = S.studied - w.s - BIRTHS[i]; if (H.kids.has(id) || over < -1e-6) continue; const sex = luck(S.founded, id, 'child') < 0.5 ? 'f' : 'm', used = new Set([...H.kids.values()].map(k => k.n[0])), l = NAMES[sex].filter(n => !used.has(n[0])); H.kids.set(id, { id, sex, n: l[Math.floor(luck(S.founded, id, 'name') * l.length)], to: w.to, mother: w.who, done: Math.min(SCHOOL, Math.max(0, over)), calling: null }); note(S, 'born', id); if (over >= SCHOOL) note(S, 'schoolage', id); } }
/** The answer. It is theirs to give: at the end of the way everything is asked once more. */
function replied(S, q, over) {
  const H = S.house, x = S.sea.states[q.to], no = (q.mine === 'sultan' ? wives(S).length >= FOUR : relative(S, q.mine)?.wed) || promised(S, q.to, q.who) || (x && (x.fallen || x.kin)) ? ['late'] : refusal(S, q.to, q.who, q.mine); if (no) { S.purse += Math.round(q.c * 0.5); H.no = { to: q.to, who: q.who, why: no, h: S.h }; note(S, 'suitno', q.to, q.who, ...no); return; }
  const w = { id: q.id, to: q.to, who: q.who, h: S.h, s: S.studied - over }; if (q.mine === 'sultan') H.wives.push(w); else H.kinwed[q.mine] = w; H.no = null; S.sum = null; note(S, 'wedding', q.to, q.who, q.mine); if (x) return kinship(S, q.to, { ...q, theirs: q.who }); const t = S.tribes[q.to]; S.mood = clamp(S.mood + 10, 5, 100); S.feast = Math.max(S.feast, now(S) + 24 * HOUR); t.trust = clamp(t.trust + 25, 0, 100); if (t.bond < 2 && !t.calm) join(S, q.to, 'kin'); }

// MARK: what he orders
export const HOUSE = {
  /** The title, the look, and with them the doors of his house. */
  sultan(S, e) { const H = S.house; if (TITLES[e.title]) H.title = e.title; if (LOOKS[e.look]) H.look = e.look; if (H.open === null) { H.open = S.h; S.sum = null; note(S, 'sultan'); } },
  propose(S, e) { if (lackSuit(S, e.to, e.who, e.mine)) return; spend(S, { c: e.c }); S.house.suits.push({ id: e.id, to: e.to, who: e.who, mine: e.mine, c: e.c ?? 0, need: suitPrice(S, e.to, e.mine).minutes, done: 0 }); note(S, 'suit', e.to, e.who); },
  /** A teacher for a child. Until twelve it may still change its mind. */
  calling(S, e) { const k = S.house.kids.get(e.child); if (!k || !CALLINGS[e.to] || (k.calling && k.done > SCHOOL)) return; k.calling = e.to; },
  childname(S, e) { const k = S.house.kids.get(e.child); if (k) k.name = String(e.name ?? '').trim().slice(0, 24) || null; },
  /** One of his house leads soldiers from now on. */
  commission(S, e) { const p = relative(S, e.kin); if (S.house.open === null || !grown(S, e.kin) || S.war.captains.has('k:' + e.kin)) return; for (const L of S.regions.values()) if (L.gov === e.kin) L.gov = null; S.war.captains.set('k:' + e.kin, { id: 'k:' + e.kin, kin: e.kin, from: null, gift: CALLINGS[p.calling].gift, lv: 2, state: 'ours', need: 0, done: 0, xp: 0 }); S.sum = null; note(S, 'commission', e.kin); },
  /** Or rules a land in his name; without a land: comes home. */
  govern(S, e) { const L = S.regions.get(e.region), P = S.war, id = 'k:' + e.kin; if (S.house.open === null || !grown(S, e.kin) || (e.region && !L?.own)) return; for (const x of S.regions.values()) if (x.gov === e.kin) x.gov = null; if (P.captains.delete(id)) for (const k of Object.keys(P.leads)) if (P.leads[k] === id) delete P.leads[k]; if (L) { L.gov = e.kin; note(S, 'govern', e.kin, e.region); } S.sum = null; },
};

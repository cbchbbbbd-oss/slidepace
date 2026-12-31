// The army: where every man comes from and who leads him, what the beaten leave behind, and the ten ways to fight. Nothing here moves by the clock, only by hours of study.
// Every event is a new kind, so that an older version of the kingdom on the other device passes over it and goes on as before.
import { TROOPS, FIELD, ARM, REGIONS } from './catalog.js'; import { fx } from './wide.js'; import { UNITS2 } from './peoples2.js'; import { STATES2 } from './states2.js'; import { SHIPS } from './seas.js';
import { HOUR, sum, luck, knows, totals, worth, weather, free, note, spend, settle, stock } from './rules.js'; import { moored } from './sea.js'; import { boon, TRIBES } from './tribes.js'; import { scholars } from './house.js';

const now = S => S.h * HOUR - (S.tz ?? 0) * 60e3, pickOf = (l, ...k) => l[Math.floor(luck(...k) * l.length)];
/** How it begins: nothing taken, nothing learned, nobody who leads. */
export const freshWar = () => ({ loot: new Map(), claims: new Set(), pen: [], captains: new Map(), seen: new Set(), leads: {}, lore: {}, lesson: null, drills: {}, stand: { home: null, shore: null, field: null }, used: {}, joined: 0, rides: [], fights: [], last: null });

// MARK: men
/** Soldiers with a craft of their own. trade: the figure they wear in the world, and what the older rules take them for. arm: 0 on foot, 1 bow, 2 horse, 3 engines. br: their branch. p: [defence, attack]. best, k: the ground they know, and what it is worth. */
export const UNITS = Object.assign({
  engineer: { n: ['Engineer', 'مهندس حصار'], trade: 'club', pic: 'p-builder', br: 'eng', arm: 0, p: [5, 8], c: 28, g: { tools: 2, planks: 4, leather: 1 }, s: 'siege', d: ['Four of them do in three nights what others do in four.', 'أربعة منهم يخلّصون في ثلاث ليالي شغل أربع.'] },
  pine: { n: ['Cherokee marksman', 'رامي الشيروكي'], trade: 'archer', br: 'foot', arm: 1, p: [9, 8], best: 'forest', k: 1.2, d: ['Nobody sees him before the arrow.', 'محد يشوفه قبل السهم.'] },
  crag: { n: ['Gurkha', 'محارب الغوركا'], trade: 'spear', br: 'foot', arm: 0, p: [9, 9], best: 'snow', k: 1.2, pike: 1, d: ['Horses turn round when they see the points.', 'الخيل ترجع لما تشوف أسنّة رماحهم.'] },
  mare: { n: ['Lakota horse archer', 'خيّال اللاكوتا'], trade: 'ridebow', br: 'horse', arm: 2, p: [10, 15], best: 'steppe', k: 1.15, light: 1, d: ['Shoots backwards, and hits.', 'يرمي وهو معطيك ظهره، ويصيب.'] },
  fen: { n: ['Khmer bowman', 'رامي الخمير'], trade: 'archer', br: 'foot', arm: 1, p: [8, 8], best: 'marsh', k: 1.4, d: ['Knows which ground carries.', 'يعرف أي أرض تشيل وأي أرض تبلع.'] },
  reef: { n: ['Reef marine', 'بحّار الشعاب'], trade: 'marine', br: 'sea', arm: 0, p: [8, 10], best: 'coast', k: 1.25, sea: 1.25, d: ['First over the rail, first on the sand.', 'أول واحد ينط على سفينتهم، وأول واحد على الرمل.'] },
  lancer: { n: ['Tuareg lancer', 'فارس الطوارق'], trade: 'rider', br: 'horse', arm: 2, p: [12, 16], best: 'desert', k: 1.2, pike: 1, light: 1, d: ['Horses cannot stand the smell of his camel.', 'الخيل ما تتحمل ريحة ناقته.'] },
  sapper: { n: ['Inca sapper', 'مهندس الإنكا'], trade: 'club', pic: 'p-mason', br: 'eng', arm: 3, p: [6, 18], d: ['Knocks on a wall and knows where it is hollow.', 'يدق على السور ويعرف وين الفراغ.'] },
  naphtha: { n: ['Māori fire thrower', 'رامي النار الماوري'], trade: 'archer', pic: 'p-smith', br: 'eng', arm: 3, p: [8, 19], best: 'fire', k: 1.3, d: ['Shields burn, gates burn, and he goes home.', 'التروس تحترق والبوابة تحترق، وهو يرجع بيته.'] },
}, UNITS2);
/** The four branches, and which soldier belongs where. */
export const BRANCHES = { foot: { n: ['Foot', 'المشاة'], pic: 'p-spear' }, horse: { n: ['Horse', 'الفرسان'], pic: 'p-rider' }, sea: { n: ['Sea', 'البحرية'], pic: 'p-marine' }, eng: { n: ['Engineers', 'المهندسين'], pic: 's-treb' } };
const BR = { club: 'foot', spear: 'foot', sword: 'foot', archer: 'foot', marksman: 'foot', rider: 'horse', ridebow: 'horse', knight: 'horse', marine: 'sea', catapult: 'eng' };
/** What he fights with: his own craft, or that of his trade. */
export const kit = p => p.unit ? UNITS[p.unit] : TROOPS[p.trade], armOf = p => p.unit ? UNITS[p.unit].arm : ARM[p.trade] ?? 0, branchOf = p => p.unit ? UNITS[p.unit].br : BR[p.trade] ?? 'foot';
/** Men of one branch from one place stand together: this is the name of their group. */
export const groupOf = p => branchOf(p) + '|' + (p.taken ? 'taken' : '') + '|' + (p.from ?? '');
/** What the ground is worth to him: as written, and better where a tribe has shown the way or where he was born. */
export function tread(S, p, k, kind) { let f = FIELD[kind]?.[k] ?? 1; if (kind === 'snow' && f < 1 && boon(S, 'jabal')) f = 1; if (kind === 'desert' && f < 1 && boon(S, 'ramla')) f = 1; if (kind === 'forest' && boon(S, 'sanobar')) f *= 1.2; if (kind === 'fire' && boon(S, 'nar')) f *= 1.3; const u = p.unit && UNITS[p.unit]; return u && u.best === kind ? f * u.k : f; }
/** What these men are worth in the open, without walls and without anybody's help. */
export const inField = (S, men, kind) => Math.round(sum(men, p => kit(p).p[1] * worth(S, p) * tread(S, p, armOf(p), kind)) * (0.85 + 0.3 * S.mood / 100));
/** All groups of the army: [{ key, br, from, taken, men, lead }], the largest first. */
export function groups(S) { const m = new Map(); for (const p of S.people.values()) { if (!TROOPS[p.trade]) continue; const key = groupOf(p); if (!m.has(key)) m.set(key, { key, br: branchOf(p), from: p.from ?? null, taken: !!p.taken, men: [], lead: S.war.leads[key] ?? null }); m.get(key).men.push(p); } return [...m.values()].sort((a, b) => b.men.length - a.men.length || (a.key < b.key ? -1 : 1)); }
/** Friends who stand in no list of his: the men of villages that have sworn him an oath, or that are his. */
export const sworn = S => { const l = []; for (const [id, L] of S.regions) { const n = Math.round(L.own ? L.p * 0.2 * L.loyal / 100 : L.bond === 2 ? L.p * 0.35 : 0); if (n > 0) l.push({ id, n, own: !!L.own }); } return l.sort((a, b) => b.n - a.n); };
/** Why an engineer cannot be had yet: null, or [reason, what]. */
export function lackUnit(S, u) { const w = UNITS[u], T = totals(S); if (!knows(S, w.s)) return ['skill', w.s]; if (S.men >= T.menRoom) return ['menRoom']; if (S.people.size >= T.beds) return ['beds']; return null; }
export const room = S => S.men < totals(S).menRoom && S.people.size < totals(S).beds;

// MARK: who leads
/** What a commander is good at. br, arm, k: whom he makes stronger. */
export const GIFTS = {
  wall: { n: ['Holds the line', 'يثبّت الصف'], d: ['Men on foot +10%', 'المشاة +10%'], br: 'foot', k: 0.1 }, bow: { n: ['Keeps count of the arrows', 'يحسب كل سهم'], d: ['Archers +12%', 'الرماة +12%'], br: 'foot', arm: 1, k: 0.12 }, ride: { n: ['Rides at the front', 'أول واحد في الهجوم'], d: ['Horsemen +12%', 'الفرسان +12%'], br: 'horse', k: 0.12 }, siege: { n: ['Reads walls', 'يقرأ الأسوار'], d: ['Engineers +15%', 'المهندسين +15%'], br: 'eng', k: 0.15 }, sea: { n: ['Smells the wind', 'يشم الهوا'], d: ['Men of the sea +12%', 'رجال البحر +12%'], br: 'sea', k: 0.12 },
  care: { n: ['Leaves nobody behind', 'ما يترك أحد وراه'], d: ['A sixth fewer fall', 'اللي يطيحون أقل بالسُدس'] }, swift: { n: ['Knows every short cut', 'يعرف كل طريق مختصر'], d: ['Every march a seventh shorter', 'كل مسير أقصر بالسُبع'] }, teach: { n: ['Born to teach', 'معلّم بالفطرة'], d: ['A drill takes 3 hours instead of 4', 'التدريب 3 ساعات بدل 4'] }, words: { n: ['Finds the right word', 'كلامه يدخل القلب'], d: ['Prisoners and commanders come over a quarter sooner', 'الأسرى والقادة ينضمون أسرع بالربع'] },
};
/** Which gift the men of a land grow up with, and what a castle teaches. */
const RAISED = { forest: 'bow', snow: 'wall', steppe: 'ride', coast: 'sea', desert: 'swift', marsh: 'care', fire: 'siege' }, OWNGIFT = { foot: 'wall', horse: 'ride', sea: 'sea', eng: 'siege' };
/** Commanders who come with a raid. Each of them is caught once. */
export const RAIDERS = { later: [['Mahlan the slow', 'مهلان المتأني', 'wall'], ['Captain Wasna', 'القائدة وسنى', 'words']], noise: [['Dawi the drummer', 'دوّي الطبّال', 'siege'], ['Captain Sakhab', 'القائد صخب', 'ride']], whisper: [['Nasim the soft', 'نسيم الهادي', 'bow'], ['Captain Najwa', 'القائدة نجوى', 'words']], night: [['Sahir', 'ساهر', 'ride'], ['Captain Dujana', 'القائدة دجانة', 'swift']], fog: [['Ghaim', 'غيم', 'care']] };
const chiefOf = { whisper: ['Hamsan, keeper of the hills', 'همسان حارس التلال', 'bow'], later: ['Ghafwan of the cushions', 'غفوان صاحب المخدات', 'teach'], noise: ['Raddad, master of drums', 'ردّاد شيخ الطبول', 'siege'], night: ['Sarmad of the lamps', 'سرمد صاحب السُرج', 'ride'] };
/** Somebody who is his now and leads somebody. */
const leading = (S, gift) => { for (const id of Object.values(S.war.leads)) { const c = S.war.captains.get(id); if (c?.state === 'ours' && c.gift === gift) return true; } return false; };
/** What a man gains from who leads him. Without a commander: nothing. */
export function lead(S, p) { if (!S.war.captains.size) return 1; const c = S.war.captains.get(S.war.leads[groupOf(p)]); if (c?.state !== 'ours') return 1; const g = GIFTS[c.gift]; return 1.05 + (g.k && g.br === branchOf(p) && (g.arm === undefined || g.arm === armOf(p)) ? g.k : 0) + 0.01 * Math.min(5, c.xp); }
export const careful = S => leading(S, 'care') ? 5 / 6 : 1, hasty = S => leading(S, 'swift') ? 6 / 7 : 1;
/** Hours and coins until a prisoner of rank takes his side. Whoever was spared, or opened the gate himself, asks for no gift. */
export const wooPrice = (S, c) => ({ coins: c.mild || S.regions.get(c.from)?.treat === 'spare' ? 0 : Math.min(120, 20 * c.lv), minutes: Math.round(c.lv * 300 * (leading(S, 'words') ? 0.75 : 1)) });
/** One of his own men becomes a commander: six hours. */
export const RAISE = 360, drillTime = S => leading(S, 'teach') ? 180 : 240, perMan = S => 120 * (knows(S, 'guard') ? 0.75 : 1) * (leading(S, 'words') ? 0.75 : 1);
/** Whoever has fallen, or gone home with his tribe, leads nobody any more. */
export function mourn(S, dead) { const P = S.war; for (const x of dead) { const id = 'p:' + x.id; if (!P.captains.delete(id)) continue; for (const k of Object.keys(P.leads)) if (P.leads[k] === id) delete P.leads[k]; for (const d of Object.values(P.drills)) if (d.on?.by === id) d.on = null; } }

// MARK: what the beaten leave behind
/** So many men stand behind a strength: as many as one sees in the field. */
export const foeMen = power => Math.max(4, Math.min(40, Math.round(5 + power ** 0.62)));
const WEARS = { storm: ['club', 'spear', 'sword'], volley: ['archer', 'archer', 'spear'], wedge: ['spear', 'sword', 'archer'], feint: ['archer', 'spear', 'archer'], brace: ['spear', 'spear', 'sword'], wall: ['sword', 'spear'], mantlet: ['archer', 'spear'], bombard: ['club', 'sword'], sap: ['club', 'spear'], flank: ['archer', 'club'], sortie: ['sword', 'spear', 'archer'], landing: ['marine', 'archer'], night: ['marine', 'archer'], broadside: ['marine', 'archer'] };
/** After a battle that was won: it lies there until he sends for it. No number of the kingdom changes before. o: kind, from, power, way, all (they gave up), take (caught in the hammer), lv. */
export function leave(S, id, o) {
  const P = S.war; if (P.loot.has(id)) return; const n = Math.floor(foeMen(o.power) * (0.25 * (o.all ? 1 : 0.5 + 0.5 * luck(id, 'taken')) + (o.take ?? 0))), w = WEARS[o.way] ?? WEARS.storm, gear = {}, food = {}; for (let i = 0, k = Math.floor(luck(id, 'gear') * 3); i < Math.floor(o.power / 18); i++) { const g = ['arms', 'bows', 'leather'][(i + k) % 3]; gear[g] = (gear[g] ?? 0) + 1; } for (const [g, k] of [['grain', 0.2], ['bread', 0.12], ['smoked', 0.08]]) { const v = Math.round(o.power * k); if (v > 0) food[g] = v; }
  let cap = null; const v = REGIONS[o.from]?.v; if (o.kind === 'land') { const q = v.foe ? chiefOf[v.foe] : [...v.who[0], RAISED[REGIONS[o.from].kind]]; cap = { id: 'c:' + o.from, from: o.from, n: q.slice(0, 2), gift: q[2], lv: Math.min(6, v.lv), mild: !!o.all }; } else if (o.kind === 'tribe') cap = { id: 'c:' + o.from, from: o.from, n: TRIBES[o.from].champion, gift: RAISED[TRIBES[o.from].kind], lv: 2, mild: false }; else if (o.kind === 'raid') { const l = RAIDERS[o.from] ?? [], i = l.findIndex((_, i) => !P.seen.has(o.from + i)); if (i >= 0 && luck(id, 'captain') < 0.3) { P.seen.add(o.from + i); cap = { id: 'r:' + o.from + i, from: o.from, n: l[i].slice(0, 2), gift: l[i][2], lv: Math.min(5, 1 + Math.floor(o.lv / 2)), mild: false }; } }
  P.loot.set(id, { id, h: S.h, kind: o.kind, from: o.from, food, gear, men: Array.from({ length: n }, (_, i) => pickOf(w, id, 'man', i)), cap }); const old = [...P.loot.values()].filter(x => x.kind === 'raid' || x.kind === 'shore'); if (old.length > 12) P.loot.delete(old[0].id); if (P.claims.has(id)) collect(S, id); }
function collect(S, id) { const P = S.war, x = P.loot.get(id); P.loot.delete(id); for (const [g, n] of [...Object.entries(x.food), ...Object.entries(x.gear)]) { S.goods[g] = stock(S, g) + n; S.had[g] = (S.had[g] ?? 0) + n; } if (x.men.length) P.pen.push({ id, from: x.from, men: x.men.slice(), i: 0, done: 0 }); if (x.cap && !P.captains.has(x.cap.id)) P.captains.set(x.cap.id, { ...x.cap, state: 'held', need: 0, done: 0, xp: 0 }); }

// MARK: ten ways to fight
/** What an enemy does. His own ten ways are measured against it. */
export const WAYS = { storm: ['They run at us with ladders and axes', 'يهجمون بالسلالم والفؤوس'], volley: ['They shoot from afar', 'يرمون من بعيد'], wedge: ['Their horsemen come first', 'فرسانهم يهجمون أول'], feint: ['They run away to make us follow', 'يهربون عشان نلحقهم'], bombard: ['They throw stones and fire', 'يرمون حجر ونار'], sap: ['They dig under our walls', 'يحفرون تحت أسوارنا'], flank: ['They come around from behind, in the dark', 'يلتفون علينا من ورا في الظلام'], brace: ['They stand behind long pikes', 'واقفين ورا رماح طويلة'], wall: ['They stand shield to shield', 'واقفين ترس جنب ترس'], mantlet: ['They hide behind wooden screens', 'متخبين ورا سواتر خشب'], sortie: ['They will ride out of the gate at our engines', 'بيطلعون من البوابة على آلاتنا'], landing: ['They land in broad daylight', 'ينزلون على الشاطئ في عز النهار'], night: ['They land at night, further down the shore', 'ينزلون بالليل من طرف الساحل'], broadside: ['A great ship comes close and shoots', 'سفينة كبيرة تقرب وترمي'] };
/** side: when one attacks or when one is attacked. h: hours of study. s: what the kingdom must know. ask: which part of the men, and what else there must be. over: against whom it works best (null: everybody). under: what beats it (on: only on that ground). off: ground that beats it. sky: bad weather beats it. gain, harm: what it brings, and costs. loss: part of the fallen. half: walls count half. take: more prisoners. */
export const TACTICS = {
  wall: { side: 'def', h: 15, s: 'spear', pic: 'shield', ask: { foot: 0.5, gate: 1 }, over: ['storm', 'volley', 'flank'], under: ['bombard'], gain: 0.3, harm: 0.25, n: ['Shield wall', 'جدار التروس'], d: ['Shoulder to shoulder in the gate. Axes and arrows end there.', 'كتف بكتف عند البوابة. الفؤوس والسهام توقف هناك.'], w: ['Half of the men on foot, and a gate or a wall to stand in', 'نص الرجال مشاة، ومعهم بوابة أو سور يوقفون عنده'], x: ['Stones and fire from afar', 'الحجر والنار من بعيد'] },
  brace: { side: 'def', h: 18, s: 'spear', pic: 'p-spear', ask: { pike: 0.4 }, over: ['wedge', 'feint'], under: ['volley'], gain: 0.45, harm: 0.3, n: ['Braced spears', 'غابة الرماح'], d: ['The butt in the earth, the point at the height of a horse.', 'كعب الرمح في الأرض، وراسه عند صدر الحصان.'], w: ['Two of five men with spears', 'اثنين من كل خمسة معهم رماح'], x: ['Archers: whoever kneels cannot run', 'الرماة: اللي راكع ما يقدر يهرب'] },
  mantlet: { side: 'def', h: 22, s: 'siege', pic: 'p-builder', ask: { engs: 2 }, over: ['volley', 'sortie'], under: ['wedge'], gain: 0.2, harm: 0.3, loss: 0.6, n: ['Mantlets', 'السواتر الخشبية'], d: ['Walls that walk. Two of five who would have fallen come home, and the engines before a siege stay whole.', 'أسوار تمشي. يرجع اثنين من كل خمسة كانوا بيطيحون، وآلات الحصار تبقى سليمة.'], w: ['At least two engineers, at the wall or before one', 'مهندسين اثنين على الأقل، عند السور أو قدّامه'], x: ['Horsemen at full speed', 'فرسان بكامل سرعتهم'] },
  pitch: { side: 'def', h: 26, s: 'walls', pic: 'oil', ask: { stone: 8, oil: 5 }, over: ['storm'], under: ['sap', 'bombard'], gain: 0.35, harm: 0.15, pays: { oil: 5 }, n: ['Boiling oil', 'الزيت المغلي'], d: ['Kettles on the wall. It is not chivalrous, and nobody climbs twice.', 'قدور فوق السور. مو من الفروسية، بس محد يتسلق مرتين.'], w: ['Eight pieces of stone wall and 5 oil', 'ثمان قطع سور حجر و5 زيت'], x: ['Tunnels and stones: they never come under the kettle', 'الأنفاق والحجارة: ما يوصلون تحت القدر'] },
  chain: { side: 'def', shore: 1, h: 28, s: 'marines', pic: 's-patrol', ask: { ships: 1, marines: 4 }, over: ['landing'], under: ['night', 'broadside'], gain: 0.35, harm: 0.2, n: ['Harbour chain', 'سلسلة الميناء'], d: ['Iron under the water, and marines on the mole.', 'حديد تحت الماء، وجنود البحر على الرصيف.'], w: ['A warship at home and four marines', 'سفينة حربية في الميناء وأربعة جنود بحر'], x: ['A landing at night further down, or a great ship', 'إنزال بالليل من طرف الساحل، أو سفينة كبيرة'] },
  volley: { side: 'att', h: 16, s: 'bows', pic: 'p-archer', ask: { bow: 0.4, open: 1 }, over: ['brace', 'feint', 'bombard', 'storm'], under: ['wall'], sky: 1, gain: 0.25, harm: 0.25, n: ['Massed volley', 'وابل السهام'], d: ['All of them at one word. The sky is dark for a breath.', 'كلهم مع كلمة وحدة. السماء تظلم نَفَس واحد.'], w: ['Two of five men with bows, on open ground', 'اثنين من كل خمسة رماة، وأرض مكشوفة'], x: ['A wall of shields, rain and fog', 'جدار التروس والمطر والضباب'] },
  wedge: { side: 'att', h: 22, s: 'horses', pic: 'p-rider', ask: { horse: 0.35 }, at: ['steppe', 'desert'], over: ['volley', 'mantlet', 'bombard'], under: ['brace'], off: ['marsh', 'forest'], gain: 0.35, harm: 0.3, n: ['Wedge charge', 'هجمة الوتد'], d: ['One in front, two behind him, four behind them. It goes through.', 'واحد قدّام ووراه اثنين ووراهم أربعة. وتخترق.'], w: ['A third of the men on horses, on plains or in the desert', 'ثلث الرجال خيّالة، في السهل أو الصحراء'], x: ['Braced spears, trees and mud', 'غابة الرماح والشجر والطين'] },
  feint: { side: 'att', h: 25, s: 'horses', pic: 'p-ridebow', ask: { light: 0.3 }, over: ['wall', 'storm', 'brace'], under: ['mantlet'], towers: 1, gain: 0.3, harm: 0.25, loss: 0.75, n: ['Feigned retreat', 'الهروب الكاذب'], d: ['Run, until they are out of breath and out of line. Then turn round.', 'اهربوا لحد ما يتعبون ويتفرقون. وبعدها لفّوا عليهم.'], w: ['Three of ten men shoot from horses or ride camels', 'ثلاثة من كل عشرة يرمون من على الخيل أو راكبين هجن'], x: ['Whoever stays behind his screens, and marksmen on towers', 'اللي يبقى ورا سواتره، والقنّاصة فوق الأبراج'] },
  hammer: { side: 'att', h: 30, s: 'horses', pic: 'arms', ask: { foot: 0.35, horse: 0.25 }, over: null, under: ['brace'], on: ['snow', 'marsh'], gain: 0.35, harm: 0.25, take: 0.15, n: ['Hammer and anvil', 'المطرقة والسندان'], d: ['The foot holds them, the horse comes from behind. Many lay down their arms.', 'المشاة يمسكونهم، والخيل تجي من ورا. وكثير منهم يرمون سلاحهم.'], w: ['A third on foot and a quarter on horses', 'ثلث الرجال مشاة وربعهم خيّالة'], x: ['Pikes in a narrow pass, in snow or marsh', 'الرماح في ممر ضيق، في الثلج أو المستنقع'] },
  sap: { side: 'att', h: 32, s: 'siege', pic: 's-mine', ask: { engs: 2, engine: 1, high: 1 }, over: null, under: ['sortie'], half: 1, gain: 0.4, harm: 0.25, n: ['Sap and bombard', 'النقب والقصف'], d: ['Below the wall and above it at the same hour. Half a wall is no wall.', 'من تحت السور ومن فوقه في نفس الساعة. ونص السور ما هو سور.'], w: ['Two engineers and a catapult or a sapper, before high walls', 'مهندسين اثنين ومعهم منجنيق أو نقّاب، قدّام أسوار عالية'], x: ['Horsemen out of the gate, when nobody screens the engines', 'فرسان يطلعون من البوابة، إذا محد يحمي الآلات'] },
};
/** Those that work where there is neither a wall nor a gate. */
export const INOPEN = ['volley', 'wedge', 'feint', 'hammer', 'brace', 'mantlet'];
export const known = (S, t) => S.war.lore[t]?.h !== undefined, drilled = (S, t) => S.war.drills[t]?.lv ?? 0;
/** Which part of the men does what. */
export function mixOf(men) { const n = Math.max(1, men.length), o = { foot: 0, bow: 0, horse: 0, engine: 0, pike: 0, light: 0, engs: 0 }; for (const p of men) { const a = armOf(p), u = kit(p); if (branchOf(p) === 'eng') { if (a === 3) o.engine++; if (p.unit) o.engs++; } else if (a === 0) o.foot++; else if (a === 1) o.bow++; else o.horse++; if (p.trade === 'spear' || u.pike) o.pike++; if (p.trade === 'ridebow' || u.light) o.light++; } for (const k of ['foot', 'bow', 'horse', 'pike', 'light']) o[k] /= n; return o; }
const OPEN = ['steppe', 'coast', 'desert', 'snow', 'fire'], GROUND = { forest: ['volley', 'mantlet'], steppe: ['wedge', 'wall'], coast: ['wall', 'volley'], snow: ['brace', 'wall'], desert: ['feint', 'volley'], marsh: ['mantlet', 'volley'], fire: ['bombard', 'storm'] }, CASTLE = ['sortie', 'wall', 'volley'], RAIDWAY = { later: ['storm', 'sap'], noise: ['bombard', 'storm'], whisper: ['volley', 'flank'], night: ['wedge', 'flank'], fog: ['feint', 'volley'] }, SEAWAY = { samar: ['landing', 'night'], bells: ['broadside', 'landing'], ash: ['landing', 'broadside', 'night'] };
/** What those in a land will do when he comes, and what whoever is coming to him has in mind. */
export const foeWay = (S, id) => pickOf(REGIONS[id].v.lv >= 4 ? CASTLE : GROUND[REGIONS[id].kind], S.founded, id, 'way'), raidWay = q => pickOf(RAIDWAY[q.who] ?? RAIDWAY.fog, q.id, 'way'), sailWay = q => pickOf(SEAWAY[q.state] ?? STATES2[q.state].ways, q.id, 'way');
/** Everything a way of fighting is judged by. */
export const scene = (S, men, o) => ({ ...mixOf(men), sky: weather(S), open: OPEN.includes(o.ground) ? 1 : 0, high: 0, towers: 0, ...o });
export const fieldOf = (S, men, id, siege = false) => scene(S, men, { ground: REGIONS[id].kind, way: foeWay(S, id), high: REGIONS[id].v.lv >= 4 ? 1 : 0, towers: REGIONS[id].v.lv >= 5 ? 1 : 0, siege });
const pieces = (S, ...l) => sum(l, k => S.count[k] ?? 0);
export const homeOf = (S, way) => scene(S, free(S), { ground: 'home', way, gate: pieces(S, 'wall', 'gate', 'ironwall', 'palisade', 'gatewood'), stone: pieces(S, 'wall', 'gate', 'ironwall'), oil: Math.floor(stock(S, 'oil')), ships: sum(moored(S), q => SHIPS[q.kind].cls === 'war' ? 1 : 0), marines: sum(free(S), p => branchOf(p) === 'sea' ? 1 : 0) });
/** Would it work here? k: what it makes of his strength. why: [[good or bad, what, …numbers]…], in the order in which one thinks of it. */
export function judge(S, t, c) {
  const T = TACTICS[t], why = [], lv = drilled(S, t), say = (ok, w, ...a) => { why.push([ok ? 1 : 0, w, ...a]); return ok; }, end = (ok, k, o = {}) => ({ t, ok, k, loss: 1, half: false, take: 0, lv, why, ...o }); let fit = true; for (const [k, v] of Object.entries(T.ask)) if (!say((c[k] ?? 0) >= v, 'ask_' + k, c[k] ?? 0, v)) fit = false; if (!fit) return end(false, 0.9);
  let hit = false; if (T.under.includes(c.way) && (!T.on || T.on.includes(c.ground)) && !(t === 'sap' && (c.horse >= 0.15 || known(S, 'mantlet')))) { hit = true; say(0, 'under', c.way); } if (T.off?.includes(c.ground)) { hit = true; say(0, 'off', c.ground); } if (T.sky && ['storm', 'rain', 'fog'].includes(c.sky)) { hit = true; say(0, 'sky'); } if (T.towers && c.towers) { hit = true; say(0, 'towers'); } if (hit) return end(false, 1 - T.harm, { pays: T.pays });
  const full = (!T.over || T.over.includes(c.way)) && (!T.at || T.at.includes(c.ground)) && !(t === 'sap' && !c.siege); say(1, full ? 'over' : 'plain', c.way); if (!lv) say(0, 'raw'); return end(true, 1 + T.gain * (full ? 1 : 0.5) * (lv ? 1 : 0.5) + 0.05 * lv, { loss: T.loss ?? 1, half: !!T.half, take: T.take ?? 0, pays: T.pays }); }
/** What fits best here, the best first; those he has not learned stand among the others. */
export const advice = (S, side, c, shore = false) => Object.keys(TACTICS).filter(t => side === 'field' ? INOPEN.includes(t) : (TACTICS[t].side === side || (side === 'att' && t === 'mantlet' && c.siege)) && !!TACTICS[t].shore === shore).map(t => judge(S, t, c)).sort((a, b) => b.ok - a.ok || b.k - a.k || (a.t < b.t ? -1 : 1));
/** What he has ordered for these men, or null. */
export const orders = (S, q, men) => q.plan && known(S, q.plan) ? judge(S, q.plan, fieldOf(S, men, q.region, !!q.siege)) : null;
/** How the town, or the shore, stands when somebody comes: null when nothing was ordered. */
export const stance = (S, at, way) => { const t = S.war.stand[at]; return t && known(S, t) ? judge(S, t, homeOf(S, way)) : null; };
/** Afterwards: what it has used up, and that it has worked. Whoever led them has seen one battle more. */
export function fought(S, X, won, men = []) { if (won && S.war.captains.size) for (const k of new Set(men.map(groupOf))) { const c = S.war.captains.get(S.war.leads[k]); if (c) c.xp++; } if (!X) return; for (const [g, n] of Object.entries(X.pays ?? {})) S.goods[g] = Math.max(0, stock(S, g) - n); if (won && X.ok) S.war.used[X.t] = (S.war.used[X.t] ?? 0) + 1; }
/** Why it cannot be learned now, and how long it takes. */
export const lackTactic = (S, t) => known(S, t) ? ['known'] : !knows(S, TACTICS[t].s) ? ['skill', TACTICS[t].s] : S.war.lesson === t ? ['runs'] : null, tacticTime = (S, t) => Math.round(TACTICS[t].h * 60 * (1 - 0.15 * Math.min(2, scholars(S))));

// MARK: before a wall
/** What engineers do for the works: with four of them a quarter less study, with eight a half; and a tribe that knows stone. */
export const pioneers = (S, men) => 1 / (1 - 0.25 * Math.min(2, Math.floor(sum(men, p => p.unit && UNITS[p.unit].br === 'eng' ? 1 : 0) / 4))) / (boon(S, 'sakhr') ? 0.8 : 1) / fx(S, 'siege');
/** Ways into a fortress that somebody who knows about it proposes. from: tribes whose scouts can show it; engs: or so many engineers; talk: or a commander who used to be on their side. */
export const PLANS = {
  path: { n: ['The goats’ path', 'درب الماعز'], pic: 'a-goat', from: ['jabal', 'sanobar', 'sakhr'], h: 6, d: ['A way up the back that no guard watches. On the day of the storm the wall counts a fifth less.', 'طريق من ورا ما عليه حارس. ويوم الاقتحام السور ينحسب أقل بالخُمس.'] },
  spring: { n: ['Their spring', 'عين الماء'], pic: 'b-well-1', from: ['ramla', 'qasab'], h: 8, d: ['The water comes from outside. A quarter of what they have in store is worth nothing without it.', 'ماؤهم يجي من برّا. ومن دونه ربع مخزونهم ما يسوى شي.'] },
  gate: { n: ['Fire at the gate', 'نار عند البوابة'], pic: 'oil', from: ['nar'], engs: 4, h: 5, g: { oil: 5 }, d: ['Oil, a windy night, and the gate is open like after a ram.', 'زيت وليلة فيها ريح، والبوابة تنفتح كأنها انضربت بالكبش.'] },
  sap: { n: ['The hollow place', 'المكان المجوّف'], pic: 's-mine', from: ['sakhr'], engs: 4, h: 10, g: { wood: 20, tools: 2 }, d: ['The wall was mended there once, and badly. Three of ten parts come down.', 'السور انصلح هناك مرة، وانصلح غلط. ثلاثة من كل عشرة منه يطيح.'] },
  friend: { n: ['A cousin inside', 'واحد من أهلهم داخل'], pic: 'p-merchant', talk: 1, h: 8, c: 40, d: ['One of our commanders used to eat with theirs. They will listen to him.', 'واحد من قادتنا كان ياكل معهم على سفرة وحدة. وبيسمعون له.'] },
};
/** Who proposes what for this place with these men: [[plan, 'tribe' | 'engs' | 'talk', who]…]. */
export function proposals(S, id, men) { const l = [], n = sum(men, p => p.unit && UNITS[p.unit].br === 'eng' ? 1 : 0); for (const [k, P] of Object.entries(PLANS)) { const f = (P.from ?? []).find(q => men.some(p => p.from === q) || (boon(S, q) && !REGIONS[id].isle)), c = P.talk && [...S.war.captains.values()].find(x => x.state === 'ours' && !x.pid && !x.kin); if (f) l.push([k, 'tribe', f]); else if (P.engs && n >= P.engs) l.push([k, 'engs', n]); else if (c) l.push([k, 'talk', c.id]); } return l; }
/** So long as the ring lies around them, what was agreed on goes on. */
export function schemes(S, q, h) { const s = q.siege; for (const [k, w] of Object.entries(s.plans ?? {})) { if (w === true) continue; w.done += h * 60; if (w.done < w.need) continue; s.plans[k] = true; if (k === 'spring') s.food *= 0.75; if (k === 'gate') s.works.ram = true; if (k === 'sap') s.walls = Math.max(0, s.walls - 30); note(S, 'plan', k, q.region); } }
/** Screens before the engines: two of five fewer fall when they come out, and nothing burns. */
export const screened = (S, q, men) => q.plan === 'mantlet' && known(S, 'mantlet') && mixOf(men).engs >= 2;

// MARK: while he studies
/** m minutes: one lesson, every drill, everybody who is thinking about changing sides. */
export function warfare(S, m) {
  const P = S.war; if (P.lesson) { const L = P.lore[P.lesson]; L.done += m; if (L.done >= L.need - 1e-6) { L.done = L.need; L.h = S.h; note(S, 'lore', P.lesson); P.lesson = null; } }
  for (const [t, d] of Object.entries(P.drills)) { if (!d.on) continue; d.on.done += m; if (d.on.done >= d.on.need - 1e-6) { d.on = null; d.lv++; note(S, 'drilled', t, d.lv); } }
  for (const c of P.captains.values()) { if (c.state === 'ours' || !c.need) continue; c.done += m; if (c.done >= c.need - 1e-6) { c.state = 'ours'; S.sum = null; note(S, 'captain', c.id); } }
  while (P.pen.length && m > 0) { const q = P.pen[0], need = perMan(S); q.done += m; m = 0; while (q.men.length && q.done >= need - 1e-6) { if (!room(S)) { q.done = need; return; } const p = settle(S, q.id + '-c' + q.i++, q.men.shift(), now(S)); p.from = q.from; p.taken = 1; q.done -= need; P.joined++; } if (!q.men.length) { m = Math.max(0, q.done); note(S, 'joined', q.from, q.i); P.pen.shift(); } } }

// MARK: what he orders
const march = (S, id) => S.trips.find(x => x.id === id && x.kind === 'march' && !x.back);
export const WAR = {
  /** What a battle has left is sent for: once, also when both devices ask for it, and also when the word is older than the battle. */
  spoils(S, e) { const P = S.war; if (!e.of || P.claims.has(e.of)) return; P.claims.add(e.of); if (P.loot.has(e.of)) collect(S, e.of); },
  /** A captured commander: study, and a gift. */
  woo(S, e) { const c = S.war.captains.get(e.captain); if (!c || c.state !== 'held' || c.need || [...S.war.captains.values()].filter(x => x.state !== 'ours' && x.need).length >= 2) return; const p = wooPrice(S, c); spend(S, { c: e.c }); c.need = p.minutes; c.done = 0; },
  /** One of his own soldiers learns to lead. */
  captain(S, e) { const p = S.people.get(e.person), id = 'p:' + e.person; if (!p || !TROOPS[p.trade] || S.war.captains.has(id) || [...S.war.captains.values()].filter(x => x.state !== 'ours' && x.need).length >= 2) return; S.war.captains.set(id, { id, pid: e.person, from: p.from ?? null, gift: armOf(p) === 1 ? 'bow' : OWNGIFT[branchOf(p)], lv: 1, state: 'school', need: RAISE, done: 0, xp: 0 }); },
  /** Who leads which group. Nobody leads two. */
  lead(S, e) { const P = S.war, c = P.captains.get(e.captain); if (c?.state !== 'ours') return; for (const k of Object.keys(P.leads)) if (P.leads[k] === c.id) delete P.leads[k]; if (e.group && BRANCHES[String(e.group).split('|')[0]]) P.leads[e.group] = c.id; S.sum = null; },
  /** One lesson after the other. What was begun once is taken up again. */
  tactic(S, e) { const T = TACTICS[e.t], P = S.war; if (!T || lackTactic(S, e.t)) return; P.lore[e.t] ??= { need: tacticTime(S, e.t), done: 0 }; P.lesson = e.t; },
  drill(S, e) { const P = S.war, c = P.captains.get(e.captain), d = P.drills[e.t]; if (!TACTICS[e.t] || !known(S, e.t) || c?.state !== 'ours' || d?.on || (d?.lv ?? 0) >= 3 || Object.values(P.drills).some(x => x.on?.by === c.id)) return; P.drills[e.t] = { lv: d?.lv ?? 0, on: { by: c.id, need: drillTime(S), done: 0 } }; },
  /** How this army will fight; null: as always. */
  order(S, e) { const q = march(S, e.trip); if (!q || (e.t && !(TACTICS[e.t] && (TACTICS[e.t].side === 'att' || e.t === 'mantlet') && known(S, e.t)))) return; q.plan = e.t ?? null; },
  /** How the town and the shore stand from now on. */
  stand(S, e) { if (!(e.post in S.war.stand) || (e.t && !((e.post === 'field' ? INOPEN.includes(e.t) : TACTICS[e.t]?.side === 'def' && !!TACTICS[e.t].shore === (e.post === 'shore')) && known(S, e.t)))) return; S.war.stand[e.post] = e.t ?? null; },
  muster(S, e) { const u = UNITS[e.unit]; if (S.people.has(e.id) || !u?.c) return; spend(S, e); const p = settle(S, e.id, u.trade, e.at, e.c ?? 0); p.unit = e.unit; if (knows(S, 'guard')) p.xp = 1; S.sum = null; },
  scheme(S, e) { const q = march(S, e.trip), P = PLANS[e.plan]; if (!q?.siege || !P || q.siege.plans?.[e.plan] || !proposals(S, q.region, q.men.map(i => S.people.get(i)).filter(Boolean)).some(x => x[0] === e.plan)) return; spend(S, e); (q.siege.plans ??= {})[e.plan] = { need: P.h * 60, done: 0 }; },
};

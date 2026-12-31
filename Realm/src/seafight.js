// The two fleets as they come to the fight. Nothing here moves or mends a ship.
import { clamp, luck, sum } from './rules.js'; import { SHIPS, REFIT } from './seas.js'; import { STATES2 } from './states2.js'; import { of } from './sea.js';

/** The line is known from the start. h: hours of study. ask: what must be aboard before the order can be given. */
export const FORMS = {
  line: { h: 0, s: 'boats', ask: {}, over: ['feint', 'soap', 'circle'], under: ['crescent', 'wedge', 'reserve'], n: ['Line abreast', 'صف واحد'], d: ['Bow beside bow. Keep your place and let them come within bowshot.', 'مقدمة جنب مقدمة. خلك في صفّك لحد ما يقربون للرماة.'], w: ['Known from the start', 'تعرفها من البداية'], x: ['A wedge through the middle, ships round the ends or a second line', 'وتد يشق الوسط أو لفّة على الأطراف أو صف ثاني'] },
  crescent: { h: 24, s: 'ships', ask: { fighting: 4 }, over: ['line', 'reserve', 'firefirst'], under: ['circle', 'feint', 'soap'], n: ['Crescent', 'الهلال'], d: ['Bows turned in, the heaviest ship on each horn. Let the middle give way and close round their sides.', 'المقدّمات للداخل والثقال على الطرفين. خلّ الوسط يتراجع ولفّ عليهم.'], w: ['Four warships', 'أربع سفن حربية'], x: ['A circle, a false retreat or soap on the decks', 'دائرة أو انسحاب كاذب أو صابون على السطح'] },
  wedge: { h: 20, s: 'ships', ask: { heavy: 2 }, over: ['line', 'firefirst', 'circle'], under: ['reserve', 'feint', 'soap'], n: ['Wedge', 'الوتد'], d: ['The heaviest ram first. The column follows through the gap before the line can close.', 'أثقل منطح قدّام والباقي وراه، يعدّون من الفتحة قبل ما يتسكر الصف.'], w: ['Two war galleys or heavier ships', 'سفينتين حربية ثقيلة'], x: ['Another line behind the first, a false retreat or soap', 'صف ورا الأول أو انسحاب كاذب أو صابون'] },
  reserve: { h: 28, s: 'fleet', ask: { ships: 5 }, over: ['wedge', 'feint', 'line'], under: ['crescent', 'firefirst', 'soap'], n: ['Two lines', 'صفّين'], d: ['Keep a second line a little way back. Whoever breaks through the first meets fresh oars.', 'خلّ صف ورا شوي. اللي يخترق الأول يلقى مجاديف مرتاحة.'], w: ['Five ships', 'خمس سفن'], x: ['Ships round both ends, fire or soap', 'لفّة على الطرفين أو نار أو صابون'] },
  circle: { h: 12, s: 'marines', ask: {}, over: ['crescent', 'feint', 'soap'], under: ['line', 'wedge', 'firefirst'], n: ['Circle', 'الدائرة'], d: ['Sterns together, bows out. Few ships go down, but there is no chase and no prize.', 'المؤخّرات سوا والمقدّمات برّا. الغرق قليل بس ما فيه مطاردة ولا غنيمة.'], w: ['Best when fewer or slower', 'تنفع إذا سفنك أقل أو أبطأ'], x: ['A line of bows, a wedge or fire from afar', 'صف رماة أو وتد أو نار من بعيد'] },
  feint: { h: 26, s: 'marines', ask: { speed: 1.2 }, over: ['crescent', 'wedge', 'firefirst'], under: ['line', 'reserve', 'circle'], n: ['Feigned retreat', 'الانسحاب الكاذب'], d: ['Row away until the quick ships leave the slow ones behind. Turn on the first to catch up.', 'جدّف بعيد لحد ما يخلّي السريع البطيء وراه. لفّ على أول واحد يلحقك.'], w: ['Average speed of at least 1.2', 'متوسط السرعة 1.2 أو أكثر'], x: ['A line, a reserve or a circle that stays put', 'صف أو احتياط أو دائرة ما تلحقك'] },
  firefirst: { h: 32, s: 'fleet', ask: { fire: 1 }, over: ['circle', 'reserve', 'soap'], under: ['wedge', 'feint', 'crescent'], n: ['Fire first', 'النار أول'], d: ['Send burning arrows and pots of oil across before the grappling hooks.', 'ارموا سهام النار وجرار الزيت قبل خطاطيف الصعود.'], w: ['Oil and archers, or a fire ship', 'زيت ورماة أو حرّاقة'], x: ['A wedge, a false retreat or a crescent. Rain, storms and fog spoil the shot.', 'وتد أو انسحاب كاذب أو هلال. المطر والعاصفة والضباب يضيّعون الرمية.'] },
  soap: { h: 18, s: 'marines', ask: { soap: 1 }, over: ['reserve', 'wedge', 'crescent'], under: ['line', 'circle', 'firefirst'], n: ['Pots of soap', 'جرار الصابون'], d: ['Break the pots on their decks. The more men rush to board, the more slip and fall.', 'كسّر الجرار على سطحهم. كل ما زادوا اللي يهجمون زادوا اللي يزلقون.'], w: ['One pot of soap', 'جرّة صابون'], x: ['A line or a circle that keeps its distance, or fire', 'صف أو دائرة بعيدة عنك أو نار'] },
};

export const FOEFORMS = { ...Object.fromEntries(Object.entries(STATES2).map(([k, s]) => [k, s.forms])), samar: ['feint', 'crescent'], bells: ['line', 'wedge', 'reserve'], ash: ['firefirst', 'wedge', 'circle'] };
export function foeForm(state, key) { const l = FOEFORMS[state] ?? ['line']; return l[Math.floor(luck(key, state, 'form') * l.length)]; }

/** Count speed by the oar, not by the slowest ship as on a voyage. A fire ship carries her own oil. */
function muster(side) {
  const l = side.ships ?? [], n = l.length, archers = n ? side.archers ?? 0 : 0, marines = n ? side.marines ?? 0 : 0;
  let power = 0, speed = 0, fighting = 0, heavy = 0, pipes = 0, hulls = 0, refit = 0;
  for (const q of l) {
    const c = SHIPS[q.kind], lv = q.lv ?? 1, x = of({ kind: q.kind, lv, hurt: q.hurt ?? 0 }), shot = q.kind === 'fire' ? 0.3 : 0;
    power += x.power; speed += x.speed; pipes += x.power * shot;
    hulls += c.power * (1 - shot); refit += c.power * (1 - shot) * (REFIT[lv] - 1);
    if (c.cls === 'war') fighting++; if (c.power >= SHIPS.galley.power) heavy++;
  }
  const fire = pipes || (side.oil >= 1 && archers) ? 1 : 0, towers = side.shore ? side.towers ?? 0 : 0;
  return { ...side, form: side.form ?? 'line', l, ships: n, fighting, heavy, speed: n ? +(speed / n).toFixed(6) : 0, power, pipes, hulls, refit, fire, archers, marines, towers };
}
const fits = (t, c) => Object.entries(FORMS[t].ask).every(([k, v]) => (c[k] ?? 0) >= v), foul = sky => ['rain', 'storm', 'fog'].includes(sky);
/** Each number after a judgement is either what he has and needs, or a factor of his strength. */
function judge(t, c, foe, sky) {
  const T = FORMS[t], why = [], ok = fits(t, c), way = fits(foe.form, foe) ? foe.form : null;
  for (const [k, v] of Object.entries(T.ask)) why.push([+(c[k] >= v), 'ask_' + k, c[k] ?? 0, v]);
  if (!ok) return { ok, k: 0.9, loss: 1, why: [...why, [0, 'broken', 0.9]] };
  let k = 1;
  const weigh = (w, v) => { why.push([+(v >= 1), w, v]); k *= v; };
  if (T.over.includes(way)) weigh('over', 1.18); else if (T.under.includes(way)) weigh('under', 0.85); else weigh('plain', 1);
  if (t === 'crescent' && c.heavy >= 2) weigh('horns', 1.04);
  if (t === 'circle' && (c.ships < foe.ships || c.speed < foe.speed)) weigh('shelter', 1.04);
  if (t === 'firefirst' && foul(sky)) weigh(sky, 0.86);
  if (c.drill) weigh('drill', 1 + 0.03 * c.drill);
  return { ok, k, loss: t === 'circle' ? 0.35 : 1, why };
}
export function judgeForm(form, mine, theirs, sky) { return judge(form, muster(mine), muster(theirs), sky); }

const PHASES = ['arrows', 'clash', 'board'];
/** Keep hundredths until both the phases and the reasons have been counted. A factor changes all three together. */
function ready(c, foe, sky, key, side) {
  const X = judge(c.form, c, foe, sky), why = [], p = { arrows: 0, clash: 0, board: 0 };
  const tell = (w, n) => { if (n) why.push([side === 'mine' ? w : 'foe_' + w, n / 100, (n > 0) === (side === 'mine') ? 'good' : 'bad']); };
  const add = (phase, w, v) => { const n = Math.round(v * 100); p[phase] += n; tell(w, n); };
  const scale = (w, k) => { let n = 0; for (const phase of PHASES) { const d = Math.round(p[phase] * (k - 1)); p[phase] += d; n += d; } tell(w, n); };
  const fire = X.ok && c.form === 'firefirst', soap = X.ok && c.form === 'soap', circle = c.form === 'circle';
  const hull = c.power - c.pipes, men = c.marines * 5.6, bows = c.archers * 0.66, towers = c.towers * 12;
  add('arrows', 'bows', bows); add('arrows', 'pipes', c.pipes); add('arrows', 'towers', towers);
  if (fire) add('arrows', 'pots', c.power * (foul(sky) ? 0.01 : 0.04));
  return { c, X, why, p, add, scale, fire, soap, circle, hull, men, side, shot: p.arrows / 100, base: c.power + men + bows + towers, roll: 0.74 + 0.52 * luck(key, side, 'oars') };
}
/** The opening shots cost the other side both rowers and men at the rail. Count both volleys before either fleet closes. */
function close(u, v) {
  const { c, X, add, scale, hull, men } = u, shot = v.shot;
  u.thin = shot ? 0.3 * shot / (u.base + shot) : 0;
  add('clash', 'hulls', c.hulls); add('clash', 'refit', c.refit); add('clash', 'damage', hull - c.hulls - c.refit);
  add('clash', 'speed', hull * 0.12 * (c.speed - v.c.speed));
  add('clash', 'weight', hull * 0.06 * (c.heavy / Math.max(1, c.ships) - v.c.heavy / Math.max(1, v.c.ships)));
  add('clash', 'wind', hull * 0.06 * (c.wind ?? 0));
  add('clash', 'rowers', -hull * u.thin);
  add('board', 'marines', men); add('board', 'rail', -men * u.thin);
  // A line or circle can stand off, and fire keeps the pots at a distance.
  if (v.soap) add('board', 'slip', -men * (1 - u.thin) * (X.ok && FORMS.soap.under.includes(c.form) ? 0.04 : 0.15));
  for (const [, w, k] of X.why) if (!w.startsWith('ask_') && k !== 1) scale(w, k);
  for (const [w, k] of c.more ?? []) scale(w, k);
  scale('stroke', u.roll);
}
const strength = u => sum(PHASES, k => u.p[k]);
/** No pursuit from a circle. Even a beaten fleet gets one ship home short of overwhelming odds. */
function wrecks(u, v, key) {
  const a = strength(u), b = strength(v), won = a >= b, k = a / Math.max(1, b);
  const loss = u.X.loss * (v.circle && !won ? 0.3 : 1), share = !b ? 0 : loss * (won ? 0.22 / k ** 1.6 : 0.75 - 0.3 * k);
  const sunk = [], hurt = {}; let best = -1, last;
  for (const q of u.c.l) {
    const r = luck(key, u.side, q.id, 'sink');
    if (r > best) { best = r; last = q; }
    if (r < share) sunk.push(q.id);
    else if (r < share * 2.4) hurt[q.id] = clamp((q.hurt ?? 0) + 0.25 + 0.5 * luck(key, u.side, q.id, 'hurt'), 0, 0.9);
  }
  if (last && sunk.length === u.c.ships && (b < 1.8 * a || v.base < 1.8 * u.base)) { sunk.splice(sunk.indexOf(last.id), 1); hurt[last.id] = 0.9; }
  const fallen = !b || !u.c.ships ? 0 : clamp(loss * (u.thin + (won ? 0.05 : 0.25)) + 0.6 * sunk.length / u.c.ships);
  return { sunk, hurt, fallen };
}
/** why: signed points added to our strength, or to theirs for foe_ words. A deduction from theirs is good for us. */
export function engage(mine, theirs, key, { sky } = {}) {
  const l = muster(mine), r = muster(theirs), u = ready(l, r, sky, key, 'mine'), v = ready(r, l, sky, key, 'theirs');
  close(u, v); close(v, u);
  const win = strength(u) >= strength(v) ? u : v, lose = win === u ? v : u;
  if (win.circle && strength(lose) && strength(win) > 1.12 * strength(lose)) win.scale('hold', 1.12 * strength(lose) / strength(win));
  const a = strength(u) / 100, b = strength(v) / 100, won = a >= b, x = wrecks(u, v, key), y = wrecks(v, u, key), prizes = [];
  // A prize comes out of the ships that would have gone down.
  if (won && !u.circle && u.p.board) {
    let men = u.p.board / 100;
    const gone = new Set(y.sunk);
    for (const q of r.l) if (gone.has(q.id) && men >= 5 && luck(key, q.id, 'prize') < men / (men + v.p.board / 100 + 12)) { prizes.push(q.kind); gone.delete(q.id); men -= 5; }
    y.sunk = [...gone];
  }
  const arrows = u.fire || v.fire ? 'pots' : l.pipes || r.pipes ? 'pipes' : l.towers || r.towers ? 'towers' : 'bows';
  const board = prizes.length ? 'prizes' : (u.soap && v.men) || (v.soap && u.men) ? 'slip' : 'marines';
  const notes = { arrows, clash: u.circle || v.circle ? 'circle' : 'rams', board };
  const phases = PHASES.map(k => ({ k, mine: u.p[k] / 100, theirs: v.p[k] / 100, note: notes[k] }));
  return { won, a, b, phases, sunk: { mine: x.sunk, theirs: y.sunk }, hurt: { mine: x.hurt }, prizes, fallen: x.fallen, why: [...u.why, ...v.why] };
}

const REASONS = {
  broken: ['Order could not be carried out', 'ما قدروا ينفّذون الأمر'], over: ['Right formation against them', 'الخطة تناسب مواجهتهم'], under: ['They had the answer to this formation', 'عرفوا يردّون على الخطة'], plain: ['Neither formation has the edge', 'الخطّتين متساويات'],
  horns: ['Heavy ships on both horns', 'سفن ثقيلة على الطرفين'], shelter: ['A circle covers the weaker fleet', 'الدائرة تستر الأسطول الأضعف'], hold: ['The circle held back from the chase', 'الدائرة ما طلعت للمطاردة'], drill: ['Practice at the oars', 'التدريب على التجديف'],
  rain: ['Rain put out the fire', 'المطر طفّى النار'], storm: ['The storm scattered the fire pots', 'العاصفة فرّقت جرار النار'], fog: ['Fog hid the mark', 'الضباب غطّى الهدف'],
  bows: ['Archers', 'الرماة'], pipes: ['Fire ships', 'الحرّاقات'], towers: ['Harbour towers', 'أبراج الميناء'], pots: ['Fire arrows and oil pots', 'سهام النار وجرار الزيت'],
  hulls: ['Ships fit to ram', 'قوة السفن عند الصدم'], refit: ['Refitted hulls', 'تقوية السفن'], damage: ['Damage from earlier fights', 'ضرر من معارك سابقة'], speed: ['Speed under oars', 'سرعة التجديف'], weight: ['Weight of the hulls', 'ثقل السفن'], wind: ['Wind at the clash', 'الريح وقت الصدم'], rowers: ['Oars lost to the volley', 'مجاديف وقفت من الرمي'], stroke: ['Timing of the last stroke', 'توقيت آخر ضربة مجداف'],
  craft: ['Seamanship', 'خبرة البحّارة'], hunger: ['Hungry crews', 'بحّارة جوعانين'], caught: ['Surprised at anchor', 'تفاجأوا وهم راسين'],
  marines: ['Marines', 'جنود البحر'], rail: ['Boarders hit on the way in', 'جنود انصابوا قبل الصعود'], slip: ['Men slipped on soap', 'رجال زلقوا على الصابون'],
};
export const SEAFIGHTWORDS = {
  ...Object.fromEntries(Object.entries(FORMS).map(([k, t]) => [k, t.n])),
  arrows: ['Opening volleys', 'أول الرمي'], clash: ['The clash', 'الصدام'], board: ['Boarding', 'القتال على السطح'], rams: ['Rams struck home', 'المناطح ضربت السفن'], prizes: ['Ships taken whole', 'سفن أخذناها سليمة'],
  ask_fighting: ['Warships', 'سفن حربية'], ask_heavy: ['War galleys or heavier', 'سفن حربية ثقيلة'], ask_ships: ['Ships', 'سفن'], ask_speed: ['Average speed', 'متوسط السرعة'], ask_fire: ['Oil and archers or a fire ship', 'زيت ورماة أو حرّاقة'], ask_soap: ['Pots of soap', 'جرار صابون'],
  ...REASONS, ...Object.fromEntries(Object.entries(REASONS).map(([k, [en, ar]]) => ['foe_' + k, ['Them: ' + en[0].toLowerCase() + en.slice(1), 'عندهم: ' + ar]])),
};

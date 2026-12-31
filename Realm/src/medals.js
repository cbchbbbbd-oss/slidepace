// Ninety-six medals across eight sets, from the first afternoon in the valley to a thousand hours of study. Pure rules and words: reading them never changes the kingdom.
import { note, totals, rank, stock, foodIn, stars, FOES, sum } from './rules.js';
import { TRADES, TROOPS, RARE, REGIONS } from './catalog.js';
import { TACTICS } from './army.js';
import { banners } from './tribes.js';
import { wives, GROWN } from './house.js';
import { force, ended } from './wide.js';

export const SETS = {
  town: ['The town', 'المدينة'],
  folk: ['People and animals', 'الناس والحيوانات'],
  craft: ['Goods and trade', 'الصنعة والتجارة'],
  army: ['The army', 'الجيش'],
  sea: ['The sea', 'البحر'],
  tribes: ['Tribes and villages', 'القبايل والقرى'],
  house: ['House and crown', 'البيت والتاج'],
  study: ['Study', 'المذاكرة'],
};

const sumOf = S => { if (S.sum) return S.sum; const T = totals(S); S.sum = null; return T; };
const lvOf = t => t.site ? (t.whole ? 0 : t.level - 1) : t.level;
const at = (S, kind, lv = 1) => sum(S.things.values(), t => t.kind === kind && lvOf(t) >= lv ? 1 : 0);
const daysOf = (S, W) => {
  if (!S.founded || !W?.days) return [];
  const from = Math.floor((S.founded + (S.tz ?? 0) * 60e3) / 864e5), l = [];
  for (const [k, d] of W.days) if (k >= from && d) l.push([k, d]);
  return l.sort((a, b) => a[0] - b[0]);
};

const stood = S => sum(S.things.values(), t => lvOf(t) >= 1 ? 1 : 0);
const riads = S => at(S, 'home', 5);
const beauty = S => Math.floor(sumOf(S).joy);
const pop = S => S.people.size;
const hands = S => new Set([...S.people.values()].map(p => p.trade).filter(k => TRADES[k])).size;
const herd = S => S.beasts.size;
const gathered = S => Math.floor(sum(Object.values(S.had)));
const larder = S => Math.floor(foodIn(S));
const caravans = S => S.traded ?? 0;
const soldiers = S => S.men;
const battles = S => S.wins + (S.took ?? 0);
const hulls = S => sum(S.sea.ships.values(), q => !q.site ? 1 : 0);
const voyages = S => S.sea.traded ?? 0;
const seawins = S => S.sea.won ?? 0;
const shores = S => Object.values(S.sea.states).filter(x => x.fallen || x.pact === 'mine' || x.pact === 'vassal').length;
const explored = S => [...S.regions.keys()].filter(id => !REGIONS[id]?.isle && !REGIONS[id]?.fort).length;
const friends = S => sum(S.regions.values(), L => L.bond >= 1 ? 1 : 0);
const ruled = S => S.taken.size;
const flags = S => banners(S).length;
const chapters = S => [...S.marks].filter(k => /^c\d+$/.test(k) && +k.slice(1) < 27).length;
const rankOf = S => rank(S);
const vows = S => wives(S).length + new Set([...Object.keys(S.house.kinwed), ...Object.keys(S.sea.wed).filter(k => k !== 'king')]).size;
const studied = (S, W) => Math.floor(sum(daysOf(S, W), ([, d]) => d.s ?? 0) / 3600);
const longDays = (S, W) => sum(daysOf(S, W), ([, d]) => (d.s ?? 0) >= 21600 ? 1 : 0);
const streakOf = (S, W) => {
  let best = 0, cur = 0, last = -9;
  for (const [k, d] of daysOf(S, W)) {
    if ((d.s ?? 0) < 900) continue;
    cur = k === last + 1 ? cur + 1 : 1; last = k;
    if (cur > best) best = cur;
  }
  return best;
};
const keptPlan = (S, W) => sum(daysOf(S, W), ([, d]) => (d.q?.[1] ?? 0) > 0 && (d.q?.[0] ?? 0) >= d.q[1] ? 1 : 0);

export const MEDALS = [
  // town
  { id: 'roof1', set: 'town', tier: 1, pic: 'b-home-1', n: ['Four roofs', 'أربعة سقوف'], d: ['4 finished buildings stand in the valley. Roofs first, speeches later.', '4 مباني جاهزة في الوادي. السقف أول، والخطب بعدين.'], to: 4, of: stood, c: 5 },
  { id: 'joy1', set: 'town', tier: 1, pic: 'b-well-2', n: ['Flowers by the door', 'ورد عند الباب'], d: ['Reach 25 beauty in the town.', 'اوصل إلى 25 جمال في المدينة.'], to: 25, of: beauty, c: 10 },
  { id: 'roof2', set: 'town', tier: 2, pic: 'b-home-3', n: ['A proper street', 'شارع عامر'], d: ['20 finished buildings stand in the valley.', '20 مبنى جاهز في الوادي.'], to: 20, of: stood, c: 15 },
  { id: 'riad1', set: 'town', tier: 2, pic: 'b-home-5', n: ['Shade in the court', 'ظل في الحوش'], d: ['1 finished courtyard house (home level 5) stands in the town.', 'رياض واحد جاهز (بيت مستوى 5) في المدينة.'], to: 1, of: riads, c: 20 },
  { id: 'joy2', set: 'town', tier: 2, pic: 'b-lantern-1', n: ['Lamps at dusk', 'فوانيس المغرب'], d: ['Reach 120 beauty in the town.', 'اوصل إلى 120 جمال في المدينة.'], to: 120, of: beauty, c: 25 },
  { id: 'pillars', set: 'town', tier: 2, pic: 'b-mosque-1', n: ['Four doors of town', 'أركان المدينة'], d: ['Have a finished mosque, house of healing, House of Wisdom and bath house.', 'يكون عندك مسجد ودار شفاء وبيت حكمة وحمام، كلها جاهزة.'], to: 4, of: S => ['mosque', 'clinic', 'wisdom', 'bath'].filter(k => at(S, k) > 0).length, c: 25 },
  { id: 'roof3', set: 'town', tier: 3, pic: 'b-market-3', n: ['Roofs to the hill', 'بيوت إلى التل'], d: ['50 finished buildings stand in the town.', '50 مبنى جاهز في المدينة.'], to: 50, of: stood, c: 30 },
  { id: 'domes', set: 'town', tier: 3, pic: 'b-bath-1', n: ['Marble and steam', 'رخام وبخار'], d: ['Finish the great mosque (3), Bimaristan (3), observatory library (3) and great bath (2).', 'أكمل الجامع الكبير (3) والبيمارستان (3) والمكتبة والمرصد (3) والحمام الكبير (2).'], to: 4, of: S => [['mosque', 3], ['clinic', 3], ['wisdom', 3], ['bath', 2]].filter(([k, l]) => at(S, k, l) > 0).length, c: 45 },
  { id: 'roof4', set: 'town', tier: 4, pic: 'b-palace-4', n: ['A hundred foundations', 'مئة أساس'], d: ['100 finished buildings stand in the city.', '100 مبنى جاهز في المدينة.'], to: 100, of: stood, c: 50 },
  { id: 'riad2', set: 'town', tier: 4, pic: 'b-pool-1', n: ['Quarter of courtyards', 'حارة الرياض'], d: ['8 finished courtyard houses (home level 5) stand in the city.', '8 بيوت جاهزة من مستوى 5 في المدينة.'], to: 8, of: riads, c: 50 },
  { id: 'joy3', set: 'town', tier: 4, pic: 'b-mosque-3', n: ['Fairer than Damascus', 'أجمل من دمشق'], d: ['Reach 500 beauty in the city.', 'اوصل إلى 500 جمال في المدينة.'], to: 500, of: beauty, c: 55 },
  { id: 'nogate', set: 'town', tier: 1, pic: 'b-wall-1', secret: 1, n: ['Nobody in or out', 'سور بلا بوابة'], d: ['Have at least 12 finished wall pieces and not a single gate. Very quiet inside.', 'خل عندك 12 قطعة سور جاهزة على الأقل ومن دون أي بوابة. هدوء تام داخل.'], to: 1, of: S => at(S, 'palisade') + at(S, 'wall') + at(S, 'ironwall') >= 12 && !sum(S.things.values(), t => t.kind === 'gate' || t.kind === 'gatewood' ? 1 : 0) ? 1 : 0, c: 15 },

  // folk
  { id: 'folk1', set: 'folk', tier: 1, pic: 'p-villager', n: ['First newcomer', 'أول جار جديد'], d: ['6 people live in the valley.', '6 أشخاص يسكنون في الوادي.'], to: 6, of: pop, c: 5 },
  { id: 'herd1', set: 'folk', tier: 1, pic: 'a-hen', n: ['Morning in the coop', 'صباح الحظيرة'], d: ['Keep 5 animals in the valley.', 'خل عندك 5 حيوانات في الوادي.'], to: 5, of: herd, c: 5 },
  { id: 'jobs1', set: 'folk', tier: 1, pic: 'p-carpenter', n: ['Six trades at work', 'ست حرف شغالة'], d: ['People of 6 different civilian trades live here.', 'ناس من 6 حرف مدنية مختلفة يسكنون هنا.'], to: 6, of: hands, c: 10 },
  { id: 'folk2', set: 'folk', tier: 2, pic: 'p-farmer', n: ['Full lanes', 'سكيك عامرة'], d: ['40 people live in the town.', '40 شخص يسكنون في المدينة.'], to: 40, of: pop, c: 15 },
  { id: 'herd2', set: 'folk', tier: 2, pic: 'a-sheep', n: ['Bells in the grass', 'أجراس في المرعى'], d: ['Keep 25 animals in the kingdom.', 'خل عندك 25 حيوان في المملكة.'], to: 25, of: herd, c: 20 },
  { id: 'breeds', set: 'folk', tier: 3, pic: 'a-horse', n: ['A busy barnyard', 'حوش من كل نوع'], d: ['Keep 12 different kinds of animal at the same time.', 'اجمع 12 نوع مختلف من الحيوانات في نفس الوقت.'], to: 12, of: S => new Set([...S.beasts.values()].map(b => b.kind)).size, c: 30 },
  { id: 'jobs2', set: 'folk', tier: 3, pic: 'p-healer', n: ['Every craft in town', 'كل صنعة موجودة'], d: ['People of 18 different civilian trades live here.', 'ناس من 18 حرفة مدنية مختلفة يسكنون هنا.'], to: 18, of: hands, c: 35 },
  { id: 'folk3', set: 'folk', tier: 3, pic: 'p-builder', n: ['Voices in the square', 'أصوات في الساحة'], d: ['120 people live in the city.', '120 شخص يسكنون في المدينة.'], to: 120, of: pop, c: 35 },
  { id: 'herd3', set: 'folk', tier: 3, pic: 'a-cow', n: ['Full pens and barns', 'حظائر مليانة'], d: ['Keep 60 animals in the kingdom.', 'خل عندك 60 حيوان في المملكة.'], to: 60, of: herd, c: 40 },
  { id: 'scholars', set: 'folk', tier: 4, pic: 'p-scholar', n: ['Twelve lamps burning', 'سهرة العلماء'], d: ['Employ 12 scholars in the capital at once.', 'وظف 12 عالم في العاصمة بنفس الوقت.'], to: 12, of: S => sum(S.people.values(), p => p.trade === 'scholar' ? 1 : 0), c: 50 },
  { id: 'folk4', set: 'folk', tier: 4, pic: 'p-merchant', n: ['A great capital', 'عاصمة كبيرة'], d: ['250 people live in the capital.', '250 شخص يسكنون في العاصمة.'], to: 250, of: pop, c: 55 },
  { id: 'cats', set: 'folk', tier: 1, pic: 'a-cat', secret: 1, n: ['The mice have left', 'الفيران شالت عفشها'], d: ['Keep at least 10 cats and not a single hen.', 'خل عندك 10 قطط على الأقل ولا دجاجة وحدة.'], to: 1, of: S => sum(S.beasts.values(), b => b.kind === 'cat' || b.kind === 'cat2' ? 1 : 0) >= 10 && !sum(S.beasts.values(), b => ['hen', 'hen2', 'hen3'].includes(b.kind) ? 1 : 0) ? 1 : 0, c: 15 },

  // craft
  { id: 'haul1', set: 'craft', tier: 1, pic: 'g-grain', n: ['First hundred stored', 'أول مئة بالمخزن'], d: ['Bring 100 goods in total into your stores.', 'يدخل مخازنك 100 بضاعة بالمجموع.'], to: 100, of: gathered, c: 5 },
  { id: 'larder1', set: 'craft', tier: 1, pic: 'g-bread', n: ['Bread for winter', 'مؤونة الشتاء'], d: ['Hold 300 food in your stores at once.', 'اجمع 300 أكل في مخازنك بوقت واحد.'], to: 300, of: larder, c: 10 },
  { id: 'road1', set: 'craft', tier: 2, pic: 'a-donkey', n: ['Dust on the road', 'غبار الطريق'], d: ['Welcome your own caravan home for the first time.', 'استقبل أول قافلة ترسلها وترجع سالمة.'], to: 1, of: caravans, c: 15 },
  { id: 'haul2', set: 'craft', tier: 2, pic: 'g-planks', n: ['Busy storehouses', 'مخازن شغالة'], d: ['Bring 2,500 goods in total into your stores.', 'يدخل مخازنك 2500 بضاعة بالمجموع.'], to: 2500, of: gathered, c: 20 },
  { id: 'road2', set: 'craft', tier: 2, pic: 'g-spice', n: ['Known at the wells', 'معروف عند الآبار'], d: ['Complete 10 caravan journeys to other cities.', 'أكمل 10 رحلات قوافل إلى المدن البعيدة.'], to: 10, of: caravans, c: 25 },
  { id: 'chests', set: 'craft', tier: 2, pic: 'g-pearls', n: ['Six chests open', 'ستة صناديق مفتوحة'], d: ['Hold at least 1 each of spice, silk, marble, gold, pearls and salt at once.', 'اجمع حبة على الأقل من البهارات والحرير والرخام والذهب واللؤلؤ والملح بوقت واحد.'], to: 6, of: S => RARE.filter(g => stock(S, g) >= 1).length, c: 25 },
  { id: 'larder2', set: 'craft', tier: 3, pic: 'g-smoked', n: ['Full to the rafters', 'مليان للسقف'], d: ['Hold 2,000 food in your stores at once.', 'اجمع 2000 أكل في مخازنك بوقت واحد.'], to: 2000, of: larder, c: 35 },
  { id: 'volumes', set: 'craft', tier: 3, pic: 'g-books', n: ['Ink and lamplight', 'حبر وسراج'], d: ['Bring 60 books in total into your stores.', 'اجمع 60 كتاب في مخازنك بالمجموع.'], to: 60, of: S => Math.floor(S.had.books ?? 0), c: 40 },
  { id: 'road3', set: 'craft', tier: 3, pic: 'g-silk', n: ['Road to Samarkand', 'طريق سمرقند'], d: ['Complete 35 caravan journeys to other cities.', 'أكمل 35 رحلة قوافل إلى المدن البعيدة.'], to: 35, of: caravans, c: 45 },
  { id: 'haul3', set: 'craft', tier: 4, pic: 'b-store-4', n: ['Royal granaries', 'مخازن الملك'], d: ['Bring 25,000 goods in total into your stores.', 'يدخل مخازنك 25000 بضاعة بالمجموع.'], to: 25000, of: gathered, c: 50 },
  { id: 'shelves', set: 'craft', tier: 4, pic: 'g-gold', n: ['Behind glass', 'خزائن القاعة'], d: ['Fill all 6 display shelves in the merchant hall.', 'املأ كل الخزائن الـ6 في قاعة التجار.'], to: 6, of: S => S.shelves?.size ?? 0, c: 60 },
  { id: 'nobread', set: 'craft', tier: 2, pic: 'p-scholar', secret: 1, n: ['Scholars at supper', 'عشاء العلماء'], d: ['Hold at least 20 books in store and less than 1 loaf of bread.', 'خل في المخزن 20 كتاب على الأقل وأقل من رغيف خبز واحد.'], to: 1, of: S => stock(S, 'books') >= 20 && stock(S, 'bread') < 1 ? 1 : 0, c: 15 },

  // army
  { id: 'men1', set: 'army', tier: 1, pic: 'p-club', n: ['Watch by the fire', 'حراسة عند النار'], d: ['Have 3 soldiers in your service.', 'خل في جيشك 3 جنود.'], to: 3, of: soldiers, c: 5 },
  { id: 'win1', set: 'army', tier: 1, pic: 'g-arms', n: ['First field held', 'أول انتصار'], d: ['Win your first battle or take your first village.', 'اكسب أول معركة أو افتح أول قرية.'], to: 1, of: battles, c: 10 },
  { id: 'men2', set: 'army', tier: 2, pic: 'p-spear', n: ['Full barracks', 'ثكنة عامرة'], d: ['Have 30 soldiers in your service.', 'خل في جيشك 30 جندي.'], to: 30, of: soldiers, c: 20 },
  { id: 'win2', set: 'army', tier: 2, pic: 'p-sword', n: ['Banners coming home', 'رايات راجعة'], d: ['Reach 12 defensive victories and villages taken in total.', 'اوصل إلى 12 انتصار دفاعي وقرية مفتوحة بالمجموع.'], to: 12, of: battles, c: 25 },
  { id: 'bastion', set: 'army', tier: 2, pic: 'g-shield', n: ['Quiet behind stone', 'أمان ورا السور'], d: ['Reach 250 town defence.', 'اوصل إلى 250 في دفاع المدينة.'], to: 250, of: S => Math.round(sumOf(S).def), c: 25 },
  { id: 'vets', set: 'army', tier: 3, pic: 'g-armour', n: ['Three stars each', 'ثلاث نجوم'], d: ['Have 10 soldiers with 3 stars in your army at once.', 'اجمع 10 جنود معهم 3 نجوم في جيشك بنفس الوقت.'], to: 10, of: S => sum(S.people.values(), p => TROOPS[p.trade] && stars(p) >= 3 ? 1 : 0), c: 35 },
  { id: 'tactics', set: 'army', tier: 3, pic: 'p-archer', n: ['Six plans proven', 'ست خطط مجربة'], d: ['Win battles with 6 different fitting tactics.', 'اكسب معارك بـ6 خطط قتالية مختلفة ومناسبة.'], to: 6, of: S => Object.keys(TACTICS).filter(k => S.war.used[k]).length, c: 40 },
  { id: 'win3', set: 'army', tier: 3, pic: 'p-ridebow', n: ['Old campaigner', 'خبير الميدان'], d: ['Reach 40 defensive victories and villages taken in total.', 'اوصل إلى 40 انتصار دفاعي وقرية مفتوحة بالمجموع.'], to: 40, of: battles, c: 45 },
  { id: 'castles', set: 'army', tier: 3, pic: 'p-catapult', n: ['Quiet in the hills', 'هدأت القلاع الأربع'], d: ['Hold all 4 enemy castles on your island.', 'امسك قلاع الأعداء الـ4 كلها في جزيرتك.'], to: 4, of: S => Object.values(FOES).filter(id => S.taken.has(id)).length, c: 45 },
  { id: 'men3', set: 'army', tier: 4, pic: 'p-knight', n: ['A host in iron', 'جيش من حديد'], d: ['Have 120 soldiers in your service.', 'خل في جيشك 120 جندي.'], to: 120, of: soldiers, c: 50 },
  { id: 'might', set: 'army', tier: 4, pic: 'p-rider', n: ['Thunder of hooves', 'ألف قوة هجوم'], d: ['Reach 1,000 total attack strength across your army.', 'اوصل إلى 1000 في قوة الهجوم الإجمالية لجيشك.'], to: 1000, of: S => force(S), c: 60 },
  { id: 'clubs', set: 'army', tier: 2, pic: 'p-club', secret: 1, n: ['Old habits', 'عصي عند القصر'], d: ['At rank 5 (City) or higher, keep at least 10 club bearers in the army.', 'بعد رتبة مدينة (5) أو أعلى، خل في جيشك 10 من حاملي العصي على الأقل.'], to: 1, of: S => rank(S) >= 5 && sum(S.people.values(), p => p.trade === 'club' && !p.unit ? 1 : 0) >= 10 ? 1 : 0, c: 15 },

  // sea
  { id: 'pier', set: 'sea', tier: 1, pic: 'b-pier-1', n: ['Nets in the water', 'شباك في الماء'], d: ['Finish your first fishing pier on the shore.', 'أكمل بناء أول مرسى صيد على الماء.'], to: 1, of: S => at(S, 'pier'), c: 10 },
  { id: 'fleet1', set: 'sea', tier: 1, pic: 's-dhow', n: ['First keel afloat', 'أول شراع'], d: ['Have 1 finished boat or ship on the water.', 'أنزل أول قارب أو سفينة جاهزة إلى الماء.'], to: 1, of: hulls, c: 10 },
  { id: 'sail1', set: 'sea', tier: 2, pic: 's-baghlah', n: ['Salt on the ropes', 'ملح على الحبال'], d: ['Return home from 3 sea trading voyages.', 'ارجع سالم من 3 رحلات تجارة بحرية.'], to: 3, of: voyages, c: 20 },
  { id: 'seawin1', set: 'sea', tier: 2, pic: 's-patrol', n: ['Clear horizon', 'أفق آمن'], d: ['Win your first battle at sea.', 'اكسب أول معركة في البحر.'], to: 1, of: seawins, c: 20 },
  { id: 'fleet2', set: 'sea', tier: 2, pic: 's-galley', n: ['Six sails out', 'ستة أشرعة'], d: ['Have 6 finished boats or ships on the water at once.', 'اجمع 6 سفن أو قوارب جاهزة على الماء بوقت واحد.'], to: 6, of: hulls, c: 25 },
  { id: 'fleet3', set: 'sea', tier: 3, pic: 's-fire', n: ['Crowded anchorage', 'مرسى مزدحم'], d: ['Have 16 finished boats or ships on the water at once.', 'اجمع 16 سفينة أو قارب جاهز على الماء بوقت واحد.'], to: 16, of: hulls, c: 40 },
  { id: 'flagship', set: 'sea', tier: 3, pic: 's-royal', n: ['Shadow on the waves', 'غراب السلطان'], d: ['Have a finished royal ship on the water.', 'أنزل غراب السلطان جاهز إلى الماء.'], to: 1, of: S => sum(S.sea.ships.values(), q => !q.site && q.kind === 'royal' ? 1 : 0), c: 40 },
  { id: 'seawin2', set: 'sea', tier: 3, pic: 'b-harbour-3', n: ['Master of the strait', 'سيد المضيق'], d: ['Win 12 battles at sea.', 'اكسب 12 معركة في البحر.'], to: 12, of: seawins, c: 45 },
  { id: 'shores1', set: 'sea', tier: 3, pic: 'b-shipyard-3', n: ['Three shores', 'ثلاثة سواحل'], d: ['Have 3 overseas states under your banner or paying tribute as vassals.', 'اجمع 3 دول ورا البحر تحت رايتك أو خاضعة لك.'], to: 3, of: shores, c: 45 },
  { id: 'sail2', set: 'sea', tier: 4, pic: 's-tarida', n: ['Every wind known', 'خبير الرياح'], d: ['Return home from 35 sea trading voyages.', 'ارجع سالم من 35 رحلة تجارة بحرية.'], to: 35, of: voyages, c: 50 },
  { id: 'shores2', set: 'sea', tier: 4, pic: 'g-pearls', n: ['One wide sea', 'بحر واحد واسع'], d: ['Have 8 overseas states under your banner or paying tribute as vassals.', 'اجمع 8 دول ورا البحر تحت رايتك أو خاضعة لك.'], to: 8, of: shores, c: 60 },
  { id: 'nobody', set: 'sea', tier: 1, pic: 's-scout', secret: 1, n: ['Captain Nobody', 'سفينة محد'], d: ['Name one of your ships Nobody. Even the harbour master had to ask twice.', 'خل اسم وحدة من سفنك محد أو لا أحد. حتى شيخ الميناء سأل مرتين.'], to: 1, of: S => [...S.sea.ships.values()].some(q => /^(nobody|no one|محد|لا أحد|لا احد)$/i.test((q.name ?? '').trim())) ? 1 : 0, c: 15 },

  // tribes
  { id: 'map1', set: 'tribes', tier: 1, pic: 'p-scout', n: ['Behind the hill', 'ورا التل'], d: ['Discover your first region on your island.', 'اكتشف أول منطقة جديدة في جزيرتك.'], to: 1, of: explored, c: 10 },
  { id: 'friend1', set: 'tribes', tier: 1, pic: 'g-fruit', n: ['Bread at the gate', 'خبز عند البوابة'], d: ['Make your first village a friend.', 'صادق أول قرية.'], to: 1, of: friends, c: 10 },
  { id: 'hello', set: 'tribes', tier: 1, pic: 'p-sanobar', n: ['Two cups of coffee', 'فنجالين قهوة'], d: ['Greet your first tribe.', 'سلم على أول قبيلة.'], to: 1, of: S => Object.keys(S.tribes).filter(k => S.tribes[k].hello || S.tribes[k].bond).length, c: 10 },
  { id: 'rule1', set: 'tribes', tier: 2, pic: 'g-home', n: ['Five villages', 'خمس قرى'], d: ['Rule over 5 villages.', 'احكم 5 قرى.'], to: 5, of: ruled, c: 20 },
  { id: 'friend2', set: 'tribes', tier: 2, pic: 'g-oil', n: ['Open gates', 'بوابات مفتوحة'], d: ['Have 8 villages in friendship, alliance or peaceful union.', 'خل 8 قرى في صداقة أو حلف أو اتحاد معك.'], to: 8, of: friends, c: 25 },
  { id: 'oaths', set: 'tribes', tier: 2, pic: 'g-shield', n: ['Shared campfires', 'نيران الحلفاء'], d: ['Have 4 villages bound to you by alliance oath or peaceful union.', 'اجمع 4 قرى بينك وبينها حلف أو اتحاد سلمي.'], to: 4, of: S => sum(S.regions.values(), L => L.bond >= 2 ? 1 : 0), c: 25 },
  { id: 'flag1', set: 'tribes', tier: 2, pic: 'p-rih', n: ['Three fires burning', 'ثلاث رايات'], d: ['Bring 3 tribes under your flag.', 'اجمع 3 قبايل تحت رايتك.'], to: 3, of: flags, c: 25 },
  { id: 'map2', set: 'tribes', tier: 3, pic: 'a-goose', n: ['No more mist', 'انقشع الضباب'], d: ['Discover all 21 regions on your island.', 'اكتشف كل المناطق الـ21 في جزيرتك.'], to: 21, of: explored, c: 40 },
  { id: 'flag2', set: 'tribes', tier: 3, pic: 'p-sakhr', n: ['Circle of eight', 'طاولة الثمانية'], d: ['Bring 8 tribes under your flag.', 'اجمع 8 قبايل تحت رايتك.'], to: 8, of: flags, c: 45 },
  { id: 'rule2', set: 'tribes', tier: 4, pic: 'g-coins', n: ['Wide borders', 'حدود بعيدة'], d: ['Rule over 30 villages across home and overseas.', 'احكم 30 قرية في جزيرتك وورا البحر.'], to: 30, of: ruled, c: 50 },
  { id: 'flag3', set: 'tribes', tier: 4, pic: 'p-nar', n: ['Council of peoples', 'مجلس القبايل'], d: ['Bring 24 tribes under your flag.', 'اجمع 24 قبيلة تحت رايتك.'], to: 24, of: flags, c: 60 },
  { id: 'tongues', set: 'tribes', tier: 2, pic: 'p-lulu', secret: 1, n: ['Four tongues at supper', 'أربع لهجات بالعشاء'], d: ['Have warriors from at least 4 different tribes living in your capital at once.', 'اجمع محاربين من 4 قبايل مختلفة في عاصمتك بنفس الوقت.'], to: 1, of: S => new Set([...S.people.values()].filter(p => p.from && S.tribes[p.from]).map(p => p.from)).size >= 4 ? 1 : 0, c: 20 },

  // house
  { id: 'story1', set: 'house', tier: 1, pic: 'g-lamp', n: ['First page written', 'أول فصل'], d: ['Claim the reward of your first valley chapter.', 'خذ مكافأة أول فصل من قصة الوادي.'], to: 1, of: chapters, c: 5 },
  { id: 'crown1', set: 'house', tier: 1, pic: 'b-palace-1', n: ['No longer a camp', 'بداية الضيعة'], d: ['Reach rank 1 (Hamlet).', 'اوصل إلى الرتبة 1 (ضيعة).'], to: 1, of: rankOf, c: 5 },
  { id: 'wed1', set: 'house', tier: 2, pic: 'g-heart', n: ['Two names, one page', 'زواج في البيت'], d: ['Celebrate a wedding in the royal family.', 'احتفل بأول زواج في العائلة المالكة.'], to: 1, of: vows, c: 20 },
  { id: 'story2', set: 'house', tier: 2, pic: 'g-books', n: ['Half the chronicle', 'نصف الحكاية'], d: ['Complete 12 chapters of the valley story.', 'أكمل 12 فصل من قصة الوادي.'], to: 12, of: chapters, c: 25 },
  { id: 'crown2', set: 'house', tier: 2, pic: 'b-palace-2', n: ['Gates of a city', 'أبواب مدينة'], d: ['Reach rank 5 (City).', 'اوصل إلى الرتبة 5 (مدينة).'], to: 5, of: rankOf, c: 25 },
  { id: 'wed2', set: 'house', tier: 3, pic: 'g-silk', n: ['In-laws everywhere', 'أصهار في كل أرض'], d: ['Celebrate 4 weddings in the royal family.', 'احتفل بـ4 زيجات في العائلة المالكة.'], to: 4, of: vows, c: 35 },
  { id: 'heirs', set: 'house', tier: 3, pic: 'p-scholar', n: ['Grown under your roof', 'كبروا في القصر'], d: ['Have 2 of your children reach adulthood with a calling.', 'يكبر اثنين من عيالك ويصير لكل واحد دوره.'], to: 2, of: S => sum(S.house.kids.values(), k => k.done >= GROWN && k.calling ? 1 : 0), c: 40 },
  { id: 'story3', set: 'house', tier: 3, pic: 'b-palace-5', n: ['The whole chronicle', 'تمام الحكاية'], d: ['Complete all 27 chapters of the valley story.', 'أكمل كل الفصول الـ27 من قصة الوادي.'], to: 27, of: chapters, c: 45 },
  { id: 'palace', set: 'house', tier: 4, pic: 'g-marble', n: ['Palace of wonders', 'قصر العجائب'], d: ['Finish upgrading your palace to level 6.', 'أكمل تطوير القصر إلى المستوى 6.'], to: 6, of: S => { let m = 0; for (const t of S.things.values()) if (t.kind === 'palace') m = Math.max(m, lvOf(t)); return m; }, c: 50 },
  { id: 'crown3', set: 'house', tier: 4, pic: 'b-palace-6', n: ['The sultanate', 'السلطنة'], d: ['Reach rank 8 (Sultanate).', 'اوصل إلى الرتبة 8 (سلطنة).'], to: 8, of: rankOf, c: 55 },
  { id: 'tales', set: 'house', tier: 4, pic: 'p-player', n: ['Keeper of stories', 'حافظ السوالف'], d: ['Hear 12 stories of tribes or overseas states through to the end.', 'أكمل القصة الكاملة لـ12 قبيلة أو دولة ورا البحر.'], to: 12, of: S => sum([...Object.keys(S.tribes), ...Object.keys(S.sea.states)], id => ended(S, id) ? 1 : 0), c: 55 },
  { id: 'kinwork', set: 'house', tier: 2, pic: 'p-knight', secret: 1, n: ['No idle princes', 'أمراء بلا إجازة'], d: ['Open your house and put Qais, Hind, Badr and Reem all on duty leading or governing at once.', 'افتح بيتك وخل قيس وهند وبدر وريم كلهم بنفس الوقت في قيادة جيش أو حكم قرية.'], to: 1, of: S => S.house.open !== null && ['qais', 'hind', 'badr', 'reem'].every(k => S.war.captains.has('k:' + k) || [...S.regions.values()].some(L => L.gov === k)) ? 1 : 0, c: 20 },

  // study
  { id: 'hour1', set: 'study', tier: 1, pic: 'g-lamp', n: ['First three hours', 'أول ثلاث ساعات'], d: ['Study 3 hours for the kingdom.', 'ذاكر 3 ساعات للمملكة.'], to: 3, of: studied, c: 5 },
  { id: 'plan1', set: 'study', tier: 1, pic: 'g-heart', n: ['Word kept', 'كلمة ووفاء'], d: ['Finish every planned task on 1 day.', 'أكمل كل مهام اليوم المخططة في يوم واحد.'], to: 1, of: keptPlan, c: 5 },
  { id: 'long1', set: 'study', tier: 1, pic: 'g-coins', n: ['A long sitting', 'يوم طويل'], d: ['Study at least 6 hours on 1 day.', 'ذاكر 6 ساعات أو أكثر في يوم واحد.'], to: 1, of: longDays, c: 10 },
  { id: 'streak1', set: 'study', tier: 2, pic: 'b-lantern-1', n: ['A week unbroken', 'أسبوع بلا انقطاع'], d: ['Study at least 15 minutes a day for 7 days in a row.', 'ذاكر 15 دقيقة على الأقل كل يوم لمدة 7 أيام ورا بعض.'], to: 7, of: streakOf, c: 15 },
  { id: 'hour2', set: 'study', tier: 2, pic: 'g-books', n: ['A hundred hours', 'مئة ساعة'], d: ['Study 100 hours for the kingdom.', 'ذاكر 100 ساعة للمملكة.'], to: 100, of: studied, c: 20 },
  { id: 'dawn', set: 'study', tier: 2, pic: 'a-cock', n: ['Before the rooster', 'قبل صياح الديك'], d: ['Study at least 30 minutes between 4 and 8 in the morning on 15 days.', 'ذاكر 30 دقيقة على الأقل بين 4 و8 الصبح في 15 يوم.'], to: 15, of: (S, W) => sum(daysOf(S, W), ([, d]) => ((d.h?.[4] ?? 0) + (d.h?.[5] ?? 0) + (d.h?.[6] ?? 0) + (d.h?.[7] ?? 0)) >= 30 ? 1 : 0), c: 25 },
  { id: 'long2', set: 'study', tier: 3, pic: 'p-scholar', n: ['Thirty long days', 'ثلاثين يوم طويل'], d: ['Study at least 6 hours on 30 days.', 'ذاكر 6 ساعات أو أكثر في 30 يوم.'], to: 30, of: longDays, c: 35 },
  { id: 'hour3', set: 'study', tier: 3, pic: 'b-wisdom-2', n: ['Four hundred hours', 'أربعمئة ساعة'], d: ['Study 400 hours for the kingdom.', 'ذاكر 400 ساعة للمملكة.'], to: 400, of: studied, c: 40 },
  { id: 'streak2', set: 'study', tier: 3, pic: 'g-gold', n: ['Four weeks straight', 'أربعة أسابيع متصلة'], d: ['Study at least 15 minutes a day for 28 days in a row.', 'ذاكر 15 دقيقة على الأقل كل يوم لمدة 28 يوم ورا بعض.'], to: 28, of: streakOf, c: 45 },
  { id: 'plan2', set: 'study', tier: 4, pic: 'b-wisdom-1', n: ['As written', 'على الموعد'], d: ['Finish every planned task on 120 days.', 'أكمل كل مهام اليوم المخططة في 120 يوم.'], to: 120, of: keptPlan, c: 50 },
  { id: 'hour4', set: 'study', tier: 4, pic: 'b-wisdom-3', n: ['A thousand hours', 'ألف ساعة'], d: ['Study 1,000 hours for the kingdom.', 'ذاكر 1000 ساعة للمملكة.'], to: 1000, of: studied, c: 60 },
  { id: 'still', set: 'study', tier: 2, pic: 'p-healer', secret: 1, n: ['Stand up and stretch', 'قم حرك رجلك'], d: ['Finish a single unbroken round of at least 3 hours. Zahra asks if your knees still work.', 'أكمل جلسة وحدة متواصلة لا تقل عن 3 ساعات. زهراء تسأل إذا ركبتك بخير.'], to: 1, of: (S, W) => daysOf(S, W).some(([, d]) => (d.r ?? []).some(r => r >= 10800)) ? 1 : 0, c: 20 },
];

export const earned = (S, W) => MEDALS.filter(m => m.of(S, W) >= m.to).map(m => m.id);

export function next(S, W, n = 3) {
  const l = [];
  for (const m of MEDALS) {
    const v = m.of(S, W);
    if (v < m.to) l.push([m, Math.max(0, v) / m.to]);
  }
  l.sort((a, b) => b[1] - a[1] || (a[0].secret ?? 0) - (b[0].secret ?? 0) || a[0].tier - b[0].tier || a[0].c - b[0].c);
  return l.slice(0, Math.max(0, n)).map(x => x[0]);
}

/** A medal is his for good, also when the soldiers it was given for have gone home. What it brings stands in the list here, never in the order. */
export const has = (S, id) => !!S.medals?.has(id);
export const PRIZE = { medal(S, e) { const m = MEDALS.find(x => x.id === e.m); if (!m || !S.founded || has(S, m.id)) return; (S.medals ??= new Map()).set(m.id, S.h); S.purse += m.c; note(S, 'medal', m.id); } };

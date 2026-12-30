// What there is beyond the shore: ships, ports, the three states over the sea and who rules them, the houses that marry, and what a siege is made of. All numbers of the sea live here.
// Coins: 10 = one hour of study. h = hours of study: a way of ten hours is ten hours of study, no clock moves a ship. m = minutes of study in the yard. Names: [English, Arabic].

import { STATES2, ISLES2 } from './states2.js'; import { TOWNS2 } from './wares.js';

/** Ships. cls: trade, war, carry, fish or scout. yard: how large the shipyard must be. hold: goods, men: soldiers, power: at sea, speed: 1 = as the way is written. */
export const SHIPS = {
  dhow: { n: ['Dhow', 'داو'], cls: 'trade', yard: 1, s: 'boats', c: 45, g: { planks: 10, cloth: 2 }, m: 90, hold: 60, men: 6, power: 3, speed: 1.1, d: ['Small, quick and cheap. Every fortune at sea began with one of these.', 'صغير وسريع ورخيص. كل ثروة في البحر بدت بواحد منه.'] },
  fisher: { n: ['Fishing boat', 'سنبوك صيد'], cls: 'fish', yard: 1, s: 'boats', c: 28, g: { planks: 6, cloth: 1 }, m: 55, hold: 14, men: 3, power: 1, speed: 0.9, d: ['Three men, a net and a lamp. For as long as you study they stand in the current and fill the baskets.', 'ثلاثة رجال وشبكة وفانوس. طول ما أنت تذاكر هم في الماء يعبّون السلال.'] },
  scout: { n: ['Scout boat', 'طرّاد استطلاع'], cls: 'scout', yard: 1, s: 'boats', c: 42, g: { planks: 9, cloth: 3 }, m: 80, hold: 6, men: 5, power: 4, speed: 1.75, d: ['Slim as a needle, with a man up in the mast. She sees strange sails a day earlier, and at night she slips into other people\'s harbours.', 'نحيف مثل الإبرة، وفي صاريه رجّال يراقب. يشوف الأشرعة الغريبة قبلها بيوم، وبالليل يتسلل لموانئ غيرنا.'] },
  patrol: { n: ['Patrol galley', 'شونة'], cls: 'war', yard: 1, s: 'marines', c: 95, g: { planks: 18, cloth: 4, arms: 2 }, m: 160, hold: 10, men: 14, power: 18, speed: 1.35, d: ['Twenty oars and a sharp nose. It guards the traders and chases whoever follows them.', 'عشرين مجداف ومقدمة حادة. تحرس التجّار وتطارد اللي يلحقهم.'] },
  baghlah: { n: ['Baghlah', 'بغلة'], cls: 'trade', yard: 2, s: 'ships', c: 210, g: { planks: 45, cloth: 10, iron: 4 }, m: 420, hold: 240, men: 12, power: 8, speed: 0.9, d: ['Two masts and a belly like a storehouse.', 'صاريين وبطن مثل المخزن.'] },
  galley: { n: ['War galley', 'شيني'], cls: 'war', yard: 2, s: 'ships', c: 290, g: { planks: 50, cloth: 12, iron: 14 }, m: 600, hold: 30, men: 40, power: 58, speed: 1.2, d: ['A ram of iron in front, forty men behind it.', 'منطح حديد قدّام، وأربعين رجّال وراه.'] },
  tarida: { n: ['Tarida', 'طريدة'], cls: 'carry', yard: 2, s: 'ships', c: 240, g: { planks: 55, cloth: 8, iron: 6 }, m: 520, hold: 120, men: 60, power: 8, speed: 0.85, ride: 1, d: ['Its stern opens like a gate: horses and siege engines walk on board.', 'مؤخرتها تنفتح مثل البوابة: الخيل والمنجنيقات تدخل مشي.'] },
  fire: { n: ['Fire ship', 'حرّاقة'], cls: 'war', yard: 3, s: 'fleet', c: 420, g: { planks: 60, iron: 20, oil: 30 }, m: 840, hold: 10, men: 20, power: 115, speed: 1.15, d: ['Copper pipes, oil, and nobody who stays near.', 'أنابيب نحاس وزيت، ومحد يوقف قريب منها.'] },
  royal: { n: ['Royal ship', 'غراب السلطان'], cls: 'war', yard: 3, s: 'fleet', c: 1250, g: { planks: 230, iron: 60, cloth: 50, silk: 4 }, m: 2400, hold: 120, men: 130, power: 230, speed: 1, d: ['Three masts, two decks, and your emblem as large as a house.', 'ثلاث صواري وسطحين، وشعارك بحجم بيت.'] },
};
/** What a ship becomes on its second and third refit: everything it can do, and what that costs of its first price. */
export const REFIT = [0, 1, 1.35, 1.8], REFITC = [0, 0, 0.6, 1.1];

/** Ports of others, in hours of study one way. What they buy and sell follows CITIES. */
export const PORTS = { Tunis: 5, Fas: 8, Qurtuba: 9, Venezia: 11, Damas: 12, Basra: 16, Zanzibar: 22, ...Object.fromEntries(Object.entries(TOWNS2).filter(([, c]) => c.port).map(([k, c]) => [k, c.port])) };

/** The states over the sea: the first three, and those of the wide world (states2.js). Each island is as large as his own. open: hours of study until the way there is charted, one after the other. way: hours of study to sail there. */
export const STATES = Object.assign({
  samar: { n: ['Samar', 'سمر'], full: ['The Isle of Long Nights', 'جزيرة السهر الطويل'], open: 150, way: 10, colour: '#8c3f74', emblem: 2, kind: 'coast', army: 900, navy: 120, mood: -12, rich: 1,
    who: { n: ['Queen Thurayya', 'الملكة ثريا'], sex: 'f', age: 31, pic: 'thurayya', stand: 'p-thurayya' },
    d: ['Lamps, music and one more story. Whoever lands here only for a moment is still there at sunrise. Her merchants own half of the sea, and her warships the other half.', 'فوانيس وموسيقى و«بس سالفة وحدة». اللي ينزل عندهم دقيقة يصبّح عندهم. تجّارها يملكون نص البحر، وسفنها الحربية النص الثاني.'],
    say: ['Stay a little. Tomorrow is long.', 'اجلس شوي، الوقت قدامك طويل.'],
    match: [{ id: 'thurayya', n: ['Queen Thurayya', 'الملكة ثريا'], sex: 'f', age: 31, to: 'king' }, { id: 'suhail', n: ['Prince Suhail, her brother', 'الأمير سهيل أخوها'], sex: 'm', age: 28, to: 'f' }, { id: 'najma', n: ['Princess Najma, her sister', 'الأميرة نجمة أختها'], sex: 'f', age: 26, to: 'm' }] },
  bells: { n: ['Jaras', 'جرس'], full: ['The Kingdom of Bells', 'مملكة الأجراس'], open: 200, way: 16, colour: '#b07a1e', emblem: 5, kind: 'snow', army: 1700, navy: 210, mood: -30, rich: 1.5,
    who: { n: ['King Rannan', 'الملك رنّان'], sex: 'm', age: 47, pic: 'rannan', stand: 'p-rannan' },
    d: ['A bell on every roof, and each of them wants you now. The mountains are full of forts, and nobody has ever finished a thought here. His walls are the thickest in the world.', 'جرس على كل سطح، وكل واحد يبيك الحين. الجبال كلها حصون، ومحد كمّل فكرة هنا. أسواره أسمك أسوار في الدنيا.'],
    say: ['Did you hear that? And that? And that?', 'سمعت هذا؟ وهذا؟ وهذا؟'],
    match: [{ id: 'sabah', n: ['Princess Sabah, his sister', 'الأميرة صباح أخته'], sex: 'f', age: 29, to: 'king' }, { id: 'raad', n: ['Prince Raad, his brother', 'الأمير رعد أخوه'], sex: 'm', age: 30, to: 'f' }, { id: 'sada', n: ['Princess Sada, his cousin', 'الأميرة صدى بنت عمه'], sex: 'f', age: 25, to: 'm' }] },
  ash: { n: ['Ramad', 'رماد'], full: ['The Empire of Ash', 'إمبراطورية الرماد'], open: 300, way: 24, colour: '#4a4552', emblem: 1, kind: 'fire', army: 3200, navy: 340, mood: -45, rich: 2.2,
    who: { n: ['Emperor Khamid', 'الإمبراطور خامد'], sex: 'm', age: 58, pic: 'khamid', stand: 'p-khamid' },
    d: ['It took everybody who wanted too much at once and forgot to rest. The mountain smokes, the fields are grey, and the army never asks why. No one has ever come back from there with a flag.', 'أخذت كل واحد بغى كل شي مرة وحدة ونسى يرتاح. الجبل يدخّن، والحقول رمادية، والجيش ما يسأل ليش. محد رجع من هناك براية.'],
    say: ['Everything burns out. You will too.', 'كل شي ينطفي، وأنت بعد.'],
    match: [{ id: 'jamra', n: ['Queen Jamra, widow of his brother', 'الملكة جمرة أرملة أخوه'], sex: 'f', age: 38, to: 'king' }, { id: 'wahj', n: ['Prince Wahj, his nephew', 'الأمير وهج ابن أخيه'], sex: 'm', age: 27, to: 'f' }, { id: 'laila', n: ['Princess Laila, his niece', 'الأميرة ليلى بنت أخيه'], sex: 'f', age: 27, to: 'm' }] },
}, STATES2);
/** The three that were there first: whoever has never heard of the others goes on with these. */
export const FIRST3 = ['samar', 'bells', 'ash'];
/** The sons and daughters of the king: grown up, and asked before anything is written. */
export const KIN = [{ id: 'qais', n: ['Prince Qais', 'الأمير قيس'], sex: 'm', age: 28 }, { id: 'hind', n: ['Princess Hind', 'الأميرة هند'], sex: 'f', age: 27 }, { id: 'badr', n: ['Prince Badr', 'الأمير بدر'], sex: 'm', age: 25 }, { id: 'reem', n: ['Princess Reem', 'الأميرة ريم'], sex: 'f', age: 24 }];

/** What can be written with another house. h: hours of study on top of the way. c: what it costs. base: how willing they are before anything else counts. */
export const TALKS = {
  gift: { n: ['Send a gift', 'أرسل هدية'], h: 0, c: 40, base: 1, d: ['Silk, spices and a kind word. They will think better of you.', 'حرير وبهارات وكلمة طيبة. نظرتهم لك تتحسن.'] },
  truce: { n: ['A truce of thirty days', 'هدنة ثلاثين يوم'], h: 0, c: 25, base: 0.62, d: ['No sails before your shore for thirty days.', 'ولا شراع قدّام ساحلك ثلاثين يوم.'] },
  trade: { n: ['A trade treaty', 'معاهدة تجارة'], h: 5, c: 50, s: 'court', base: 0.42, d: ['Their ports buy from you at a good price, and coins come in every day.', 'موانيهم تشتري منك بسعر زين، وتدخل لك فلوس كل يوم.'] },
  peace: { n: ['A peace treaty', 'معاهدة سلام'], h: 10, c: 90, s: 'court', base: 0.28, d: ['Neither attacks the other. Whoever breaks it is never quite trusted again.', 'محد يهجم على الثاني. واللي ينقضها ما عاد أحد يثق فيه مثل أول.'] },
  marry: { n: ['A royal marriage', 'زواج ملكي'], h: 40, c: 220, s: 'dynasty', base: 0.16, d: ['Two houses become one family. The war ends, their guard serves you, and one day the crowns may be one.', 'بيتين يصيرون عائلة وحدة. الحرب تخلص، وحرسهم يخدمك، ويمكن يوم التاجين يصيرون واحد.'] },
  ally: { n: ['An alliance', 'حلف'], h: 20, c: 160, s: 'dynasty', base: 0.02, d: ['Their soldiers stand at your walls, and their ships beside yours.', 'جنودهم عند أسوارك، وسفنهم جنب سفنك.'] },
  vassal: { n: ['Ask them to kneel', 'اطلب خضوعهم'], h: 5, c: 30, s: 'court', base: -0.55, d: ['They keep their crown and pay you every day. Nobody does that who is not afraid.', 'يخلّون تاجهم ويدفعون لك كل يوم. ومحد يسويها إلا وهو خايف.'] },
  union: { n: ['One crown', 'تاج واحد'], h: 160, c: 600, s: 'dynasty', base: 0.3, d: ['Two countries, one family, one flag. Only for a house that is yours by marriage and thinks well of you.', 'دولتين وعائلة وحدة وراية وحدة. بس لبيت نسيبك ونظرته لك طيبة.'] },
};

/** What is done before the walls. h: hours of study, g: what it is made of. */
export const WORKS = {
  ring: { n: ['Ring of trenches', 'طوق خنادق'], h: 8, g: { wood: 60, tools: 2 }, d: ['Nobody comes in, nobody goes out. Without it bread finds its way at night.', 'محد يدخل ومحد يطلع. ومن دونه الخبز يدخل لهم في الليل.'] },
  treb: { n: ['Great catapult', 'منجنيق كبير'], h: 10, g: { planks: 25, iron: 5 }, many: 4, d: ['Throws at the walls as long as you study.', 'يرمي على السور طول ما أنت تذاكر.'] },
  ram: { n: ['Battering ram', 'كبش النطح'], h: 6, g: { planks: 14, iron: 6 }, d: ['For the gate, on the day of the storm.', 'للبوابة، يوم الاقتحام.'] },
  tower: { n: ['Siege tower', 'برج الحصار'], h: 14, g: { planks: 45, hides: 6 }, d: ['Your men step onto the wall instead of climbing it.', 'رجالك يخطون على السور بدل ما يتسلقونه.'] },
  fire: { v: 2, s: 'olives', n: ['Pots of fire', 'جرار النار'], h: 5, g: { oil: 8, pottery: 6 }, d: ['The catapults throw fire: bread burns, and nobody stays on the wall. But you will rule over the ashes.', 'المنجنيق يرمي نار: خبزهم يحترق ومحد يوقف على السور. بس الرماد اللي يبقى أنت اللي بتحكمه.'] },
  mine: { n: ['Tunnel', 'نفق'], h: 22, g: { wood: 40, tools: 6 }, d: ['Under the wall, quietly. One day a piece of it is simply gone.', 'من تحت السور وبهدوء. وفجأة قطعة منه تختفي.'] },
};
/** The stores of a besieged place in hours of study, by its size: a castle holds out for days, a capital for seven days and nights. */
export const STORES = [0, 10, 14, 24, 48, 96, 168, 168];
/** Soldiers eat so much in an hour of study. */
export const RATION = 0.06;

/** Shipyard, and the lands over there. They are written like the ones at home, so that villages, armies and battles work in the same way. site: on their own island. way: hours of study from the landing place. */
const v = (n, who, lv, p, c, herd = {}, o = {}) => ({ n, who, lv, p, c, herd, ...o });
export const ISLES = Object.assign({
  samar: {
    sm_lamps: { n: ['Lamp Coast', 'ساحل الفوانيس'], at: [420, 1180], r: 330, need: 7, way: 1, kind: 'coast', site: [430, 1190, 60], gift: { fish: 120, oil: 20 }, more: { fish: 9 }, v: v(['Lantern Bay', 'خليج الفانوس'], [['Harbour master Bilal', 'شيخ الميناء بلال'], 'p-fisher'], 3, 120, 120, { cat: 3, goose: 4 }) },
    sm_palms: { n: ['Palm Plain', 'سهل النخيل'], at: [-720, 820], r: 360, need: 7, way: 3, kind: 'steppe', site: [-720, 820, 62], gift: { fruit: 160, grain: 200 }, more: { fruit: 9, grain: 12 }, food: 0.25, v: v(['Thousand Palms', 'ألف نخلة'], [['Hajja Maryam', 'الحاجة مريم'], 'p-gardener'], 3, 140, 130, { goat: 6, donkey: 2 }) },
    sm_dunes: { n: ['Singing Dunes', 'الكثبان المغنّية'], at: [1180, 260], r: 380, need: 7, way: 4, kind: 'desert', site: [1180, 260, 60], gift: { salt: 60, gold: 6 }, more: { salt: 4 }, v: v(['Well of Songs', 'بئر الأغاني'], [['Shadi the player', 'شادي العازف'], 'p-player'], 3, 170, 150, { horse2: 2, goat2: 5 }) },
    sm_orange: { n: ['Orange Valley', 'وادي البرتقال'], at: [-1180, -240], r: 380, need: 7, way: 5, kind: 'forest', site: [-1180, -240, 62], gift: { fruit: 220, herbs: 30 }, more: { fruit: 12 }, food: 0.25, v: v(['Narang', 'نارنج'], [['Governor Adham', 'الوالي أدهم'], 'p-carpenter'], 4, 230, 190, { cow: 4, hen: 8 }) },
    sm_fort: { n: ['Watch of the Strait', 'حارس المضيق'], at: [720, -900], r: 360, need: 8, way: 6, kind: 'coast', site: [720, -900, 78], gift: { arms: 20, iron: 60 }, more: { iron: 2 }, v: v(['Fort of the Strait', 'حصن المضيق'], [['Captain Nasir', 'القائد ناصر'], 'p-marksman'], 5, 330, 260, { horse: 4 }) },
    sm_crown: { n: ['Heart of Samar', 'قلب سمر'], at: [0, 0], r: 420, need: 9, way: 5, kind: 'coast', site: [0, 0, 104], gift: { silk: 40, gold: 25, spice: 60 }, more: { silk: 0.8, spice: 1.2 }, capital: 'samar', port: 1, v: v(['Layali', 'ليالي'], [['Queen Thurayya', 'الملكة ثريا'], 'p-merchant'], 6, 560, 900, { horse2: 6, cat2: 8 }) },
  },
  bells: {
    bl_quay: { n: ['Iron Quay', 'رصيف الحديد'], at: [300, 1250], r: 330, need: 8, way: 1, kind: 'coast', site: [300, 1250, 60], gift: { iron: 90, fish: 90 }, more: { iron: 3 }, v: v(['Hammer Harbour', 'مرسى المطارق'], [['Foreman Dirar', 'المعلم ضرار'], 'p-smith'], 4, 260, 220, { dog: 3, goose: 4 }) },
    bl_barley: { n: ['Barley Steps', 'مدرّجات الشعير'], at: [-980, 900], r: 370, need: 8, way: 4, kind: 'steppe', site: [-980, 900, 64], gift: { grain: 320, bread: 60 }, more: { grain: 16 }, food: 0.3, v: v(['Seven Terraces', 'السبع مدرّجات'], [['Umm Hazza', 'أم هزاع'], 'p-baker'], 3, 280, 210, { cow: 5, sheep: 8 }) },
    bl_pines: { n: ['Pine Wall', 'سور الصنوبر'], at: [1250, 620], r: 380, need: 8, way: 5, kind: 'forest', site: [1250, 620, 62], gift: { wood: 300, hides: 40 }, more: { wood: 14 }, v: v(['Resin Gate', 'باب الراتنج'], [['Warden Saqr', 'الحارس صقر'], 'p-hunter'], 4, 340, 250, { goat: 8, dog: 4 }) },
    bl_mines: { n: ['Copper Pits', 'مناجم النحاس'], at: [-1300, -420], r: 390, need: 8, way: 6, kind: 'snow', site: [-1300, -420, 64], gift: { iron: 160, stone: 220 }, more: { iron: 5, stone: 8 }, v: v(['The Deep Bell', 'الجرس العميق'], [['Overseer Jundub', 'الناظر جندب'], 'p-miner'], 4, 400, 300, { donkey: 6 }) },
    bl_pass: { n: ['Pass of Echoes', 'ممر الصدى'], at: [860, -760], r: 380, need: 9, way: 7, kind: 'snow', site: [860, -760, 82], gift: { armour: 14, arms: 30 }, more: { iron: 3 }, v: v(['Castle Echo', 'قلعة الصدى'], [['Sir Sakhr', 'الفارس صخر'], 'p-rider'], 5, 560, 380, { horse: 8 }) },
    bl_crown: { n: ['The Belfry', 'برج الأجراس'], at: [0, 0], r: 420, need: 9, way: 6, kind: 'snow', site: [0, 0, 104], gift: { gold: 45, marble: 120, armour: 20 }, more: { gold: 0.5, marble: 1.5 }, capital: 'bells', v: v(['Tanin', 'طنين'], [['King Rannan', 'الملك رنّان'], 'p-knight'], 7, 980, 1500, { horse: 10, dog: 6 }) },
  },
  ash: {
    as_shore: { n: ['Cinder Shore', 'شاطئ الجمر'], at: [-420, 1300], r: 330, need: 9, way: 2, kind: 'fire', site: [-420, 1300, 62], gift: { iron: 120, oil: 40 }, more: { oil: 1.5 }, v: v(['Black Landing', 'المرسى الأسود'], [['Toll keeper Aws', 'الجابي أوس'], 'p-tanner'], 4, 480, 320, { dog: 6 }) },
    as_fields: { n: ['Grey Fields', 'الحقول الرمادية'], at: [980, 960], r: 380, need: 9, way: 4, kind: 'steppe', site: [980, 960, 66], gift: { grain: 420, meat: 80 }, more: { grain: 20 }, food: 0.3, v: v(['Last Harvest', 'آخر حصاد'], [['Steward Rima', 'الوكيلة ريما'], 'p-farmer'], 4, 520, 330, { cow: 8, bull: 2 }) },
    as_marsh: { n: ['Marsh of the Tired', 'مستنقع المتعبين'], at: [-1280, 420], r: 390, need: 9, way: 6, kind: 'marsh', site: [-1280, 420, 64], gift: { herbs: 90, medicine: 30 }, more: { herbs: 5 }, food: 0.15, v: v(['Slow Water', 'الماء البطيء'], [['Healer Safiyya', 'الحكيمة صفية'], 'p-healer'], 4, 600, 340, { duck: 10 }) },
    as_glass: { n: ['Glass Desert', 'صحراء الزجاج'], at: [1320, -260], r: 390, need: 9, way: 7, kind: 'desert', site: [1320, -260, 66], gift: { gold: 30, salt: 90 }, more: { gold: 0.6 }, v: v(['Mirrorhold', 'حصن المرايا'], [['Lord Qatada', 'السيد قتادة'], 'p-ridebow'], 5, 760, 460, { camel: 4, horse2: 4 }) },
    as_gate: { n: ['Gate of Smoke', 'بوابة الدخان'], at: [-760, -900], r: 380, need: 9, way: 8, kind: 'fire', site: [-760, -900, 86], gift: { armour: 30, arms: 50 }, more: { iron: 6 }, v: v(['The Burnt Keep', 'الحصن المحروق'], [['General Dhirgham', 'القائد ضرغام'], 'p-sword'], 6, 980, 620, { horse: 12 }) },
    as_crown: { n: ['Throne of Ash', 'عرش الرماد'], at: [0, 0], r: 430, need: 9, way: 7, kind: 'fire', site: [0, 0, 106], gift: { gold: 120, pearls: 60, silk: 60, books: 40 }, more: { gold: 1.5 }, capital: 'ash', port: 1, v: v(['Rukn', 'ركن'], [['Emperor Khamid', 'الإمبراطور خامد'], 'p-marksman'], 7, 1650, 3000, { horse: 16, dog: 8 }) },
  },
}, ISLES2);
/** All of them in one list, each with the island it lies on. */
export const OVERSEAS = Object.fromEntries(Object.entries(ISLES).flatMap(([isle, l]) => Object.entries(l).map(([id, r]) => [id, { ...r, isle }])));
export const capitalOf = isle => Object.keys(ISLES[isle]).find(id => ISLES[isle][id].capital);

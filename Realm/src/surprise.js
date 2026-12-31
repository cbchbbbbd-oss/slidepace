// Small surprises while he studies: somebody digs up an old jar, a goat stands on the roof. About one in three hours of study, always true to what stands in the town, and never a bad one.
// A deed of its own (`finds`) begins it; without it an old kingdom stays as it was, to the last coin. No clock, no chance: only recorded study.
import { luck, note } from './rules.js';
const any = (l, f) => { for (const x of l) if (f(x)) return true; return false; };
const at = (k, lv = 1) => S => any(S.things.values(), t => t.kind === k && (t.site ? t.level - 1 : t.level) >= lv), pet = k => S => any(S.beasts.values(), b => b.kind === k), who = k => S => any(S.people.values(), p => p.trade === k), folk = n => S => S.people.size >= n, ever = () => true;
/** Minutes of study from one to the next, and how many have to lie between two of the same. */
export const EVERY = 180, APART = 20;

/** [name, picture, when, coins, joy, English, Arabic] */
export const SURPRISES = Object.fromEntries([
  // the ground
  ['jar', 'g-pottery', ever, 4, 0, 'Somebody was digging a hole for a post and found an old jar with a few coins in it. The post can wait.', 'واحد كان يحفر لعمود ولقى جرة قديمة فيها كم عملة. العمود يستنى.'],
  ['ring', 'g-silver', at('field'), 5, 0, 'The plough turned up a silver ring. Nobody has lost one, everybody has tried it on.', 'المحراث طلع خاتم فضة. محد فقد خاتم، بس الكل قاسه.'],
  ['step', 'g-marble', at('quarry'), 3, 0, 'Under the quarry lies one step of a very old stair. It leads nowhere, and people already sit on it at lunch.', 'تحت المحجر طلعت درجة من درج قديم. ما توصل لمكان، والناس صاروا يتغدون عليها.'],
  ['shell', 'g-coral', at('mine'), 3, 0, 'A miner found a seashell deep in the mountain. The scholar has been smiling at it since morning.', 'عامل المنجم لقى صدفة بحر في قلب الجبل. من الصبح والكل يسأل كيف وصلت.'],
  ['root', 'g-planks', at('lumber'), 3, 1, 'Two woodcutters needed the whole day for one root. They have given it a name.', 'اثنين حطابين جلسوا اليوم كله على جذر واحد. في النهاية عطوه اسم.'],
  ['key', 'g-iron', ever, 0, 1, 'A child has found a key. It fits no door in town. He is trying them all once more.', 'ولد لقى مفتاح. ما يفتح أي باب في المدينة. قاعد يجربهم كلهم مرة ثانية.'],
  ['coin', 'g-coins', at('well'), 2, 0, 'While the well was being cleaned, two coins came up in the bucket. Someone once made a wish.', 'وهم ينظفون البئر طلعت عملتين في الدلو. واضح إن أحد رماها من زمان.'],
  ['tile', 'g-turquoise', folk(30), 4, 0, 'Behind an old wall there is a blue tile, as bright as on the first day. It hangs in the hall now.', 'ورا جدار قديم لقوا بلاطة زرقاء كأنها جديدة. الآن معلقة في المجلس.'],
  // animals
  ['roof', 'a-goat', pet('goat'), 0, 2, 'A goat stands on a roof. Nobody saw it go up. It does not look as if it wants to talk about it.', 'عنزة واقفة فوق السطح. محد شافها وهي تطلع. وشكلها ما تبغى تتكلم عن الموضوع.'],
  ['early', 'a-cock', pet('hen'), 0, 1, 'The rooster crowed two hours early. Half the town has already finished its work.', 'الديك صاح قبل موعده بساعتين. نص المدينة خلصت شغلها.'],
  ['egg', 'g-eggs', pet('hen'), 3, 0, 'One of the hens has laid an egg the size of a fist. The baker has taken off his cap.', 'دجاجة باضت بيضة قد كف اليد. والخباز واقف يطالعها.'],
  ['cat', 'a-cat', ever, 0, 2, 'A cat has walked in, inspected every house, and chosen yours.', 'قطة دخلت المدينة، فتشت البيوت كلها، واختارت بيتك.'],
  ['kittens', 'a-cat2', at('store'), 0, 2, 'There are four kittens in the store between the sacks. The work goes on around them, quietly.', 'في المخزن أربع قطط صغار بين الأكياس. والشغل ماشي حولهم بهدوء.'],
  ['dog', 'a-dog', pet('dog'), 0, 2, 'The shepherd whistled once, and the dog brought home the whole flock, and one sheep nobody knows.', 'الراعي صفر مرة وحدة، والكلب رجع القطيع كله، ومعه خروف محد يعرفه.'],
  ['foal', 'a-horse2', at('stables'), 0, 2, 'A foal has stood up for the first time. The whole stable held its breath, and then nobody could stop talking.', 'مهر صغير وقف على رجوله أول مرة. كل اللي في الإسطبل سكتوا، وبعدها ما سكتوا.'],
  ['ducks', 'a-duck', ever, 0, 1, 'A duck led nine ducklings across the main road. The caravan waited.', 'بطة قطعت الطريق ووراها تسع صغار. والقافلة وقفت تستنى.'],
  ['donkey', 'a-donkey', at('market'), 2, 1, 'A donkey found its way home alone from the market, with the shopping.', 'حمار رجع من السوق لحاله، ومعه الأغراض كاملة.'],
  ['cow', 'a-cow', pet('cow'), 2, 1, 'The cow gives more milk when the player sits beside her. He now has a second job.', 'البقرة تعطي حليب أكثر لما العازف يجلس جنبها. صار عنده وظيفة ثانية.'],
  ['ram', 'a-ram', pet('sheep'), 0, 1, 'The ram has met his own reflection in the pond. So far it is a draw.', 'الكبش شاف نفسه في الماء وقرر يتحداه. للآن تعادل.'],
  ['stork', 'b-tower-1', at('tower'), 0, 2, 'Two storks have built a nest on the watchtower. The guard has been told to walk on tiptoe.', 'طيرين بنوا عش فوق برج المراقبة. والحارس يمشي على أطراف رجوله.'],
  ['bees', 'g-honey', at('orchard'), 4, 0, 'Bees have moved into a hollow tree by the orchard. The first honey is yours.', 'نحل سكن في شجرة جنب البستان. وأول عسل لك.'],
  // children
  ['paint', 'g-indigo', folk(12), 0, 2, 'A child has painted a horse on the wall. It has five legs. Nobody has the heart to clean it off.', 'ولد رسم حصان على الجدار. له خمس رجول. ومحد هان عليه يمسحه.'],
  ['kite', 'g-cloth', folk(20), 0, 2, 'The children tied a kite to the tallest roof. The town looks as if it might fly.', 'العيال ربطوا طيارة ورق في أعلى سطح. كأن المدينة بتطير.'],
  ['school', 'g-books', at('wisdom'), 0, 2, 'A girl corrected the scholar today. He checked, thanked her, and has been in a good mood ever since.', 'بنت صححت للعالم معلومة. راجعها، شكرها، ومن وقتها ومزاجه حلو.'],
  ['ask', 'p-scholar', who('scholar'), 0, 1, 'A child asked why the sky is blue. Three scholars are still in the room.', 'ولد سأل ليش السماء زرقاء. وثلاثة علماء للآن في الغرفة.'],
  ['army', 'g-shield', folk(25), 0, 1, 'Seven boys with wooden swords have offered you their protection. Dinner is before sunset, they said.', 'سبعة أولاد بسيوف خشب عرضوا عليك حمايتهم. بس لازم يرجعون قبل العشاء.'],
  ['race', 'g-waterskin', at('well'), 0, 1, 'A race with full buckets was held at the well. The winner was the one with the most water, not the first.', 'صار سباق عند البئر والدلاء مليانة. فاز اللي وصل بماء أكثر، مو اللي وصل أول.'],
  ['tooth', 'p-healer', who('healer'), 0, 1, 'A boy lost his first tooth and brought it to the healer to be mended.', 'ولد طاح أول سن له، وجابه للطبيبة عشان تصلحه.'],
  // work
  ['bread', 'g-bread', at('mill'), 0, 2, 'The baker burnt one loaf and called it a new kind. It was sold out before noon.', 'الخباز حرق رغيف وقال هذا نوع جديد. خلص قبل الظهر.'],
  ['smell', 'p-baker', who('baker'), 0, 2, 'The wind has turned, and the whole town smells of fresh bread. Nobody worked much for a quarter of an hour.', 'الهواء غير اتجاهه، والمدينة كلها ريحتها خبز. ربع ساعة ومحد اشتغل زين.'],
  ['nail', 'g-tools', at('forge'), 2, 1, 'The smith made a nail so straight that he does not want to give it away.', 'الحداد سوى مسمار مستقيم لدرجة إنه ما يبغى يعطيه أحد.'],
  ['song', 'p-smith', who('smith'), 0, 2, 'Hammer, saw and loom have fallen into one beat. It lasted for a whole song.', 'المطرقة والمنشار والنول صاروا على إيقاع واحد. وكملوا أغنية كاملة.'],
  ['chair', 'g-planks', at('carpentry'), 0, 1, 'The carpenter has built a chair with three legs. It is the only one that does not wobble.', 'النجار سوى كرسي بثلاث رجول. وهو الوحيد اللي ما يهتز.'],
  ['cloak', 'g-wool', at('weavery'), 3, 0, 'The weaver had some thread left and made a small blanket. It went to the newest child in town.', 'الحائكة بقى عندها خيوط وسوت بطانية صغيرة. راحت لأصغر واحد في المدينة.'],
  ['cup', 'g-porcelain', at('pottery'), 2, 1, 'A crooked cup came out of the kiln. The potter drinks from no other now.', 'من الفرن طلع كوب مايل. والخزاف ما عاد يشرب إلا منه.'],
  ['pumpkin', 'g-greens', at('field', 2), 4, 1, 'A pumpkin has grown so large that two men carried it, and one gave advice.', 'طلعت يقطينة كبيرة، شالوها اثنين، والثالث يعطي نصايح.'],
  ['oil', 'g-oil', at('press'), 4, 0, 'The first oil of the day was the clearest in years. A small bottle stands on your table.', 'أول زيت اليوم أصفى من كل السنين. وقارورة صغيرة على طاولتك.'],
  ['olive', 'g-olives', at('olives'), 0, 1, 'The oldest olive tree has a new branch. Some people start late.', 'أقدم شجرة زيتون طلعت غصن جديد. في ناس تبدأ متأخر.'],
  ['tan', 'g-leather', at('tannery'), 0, 1, 'A visitor asked the tanner how he stands the smell. The tanner asked: which smell?', 'ضيف سأل الدباغ كيف يتحمل الريحة. قال: أي ريحة؟'],
  ['saddle', 'g-saddles', at('saddlery'), 3, 0, 'An old saddle came in to be mended and had two coins sewn into it. The owner laughed and shared.', 'سرج قديم جاء للتصليح ولقوا فيه عملات مخيطة. صاحبه ضحك وتقاسمها معكم.'],
  ['smoke', 'g-smoked', at('smokehouse'), 0, 1, 'The smokehouse door stood open for a moment. Eleven cats are on their way.', 'باب المدخنة انفتح لحظة. وإحدى عشر قطة في الطريق.'],
  ['medicine', 'g-herbs', at('clinic'), 0, 2, 'The healer had no patients today. She sat in the sun, and everybody was careful to stay well.', 'اليوم ما جاء الطبيبة أي مريض. جلست في الشمس، والكل انتبه لنفسه عشانها.'],
  ['store', 'g-grain', at('store', 2), 2, 0, 'The store was counted twice, and both times there was one sack too many. It stays a mystery, and a sack.', 'حسبوا الأكياس مرتين، وكل مرة يطلع كيس زيادة. لغز، بس لغز مفيد.'],
  // the sea
  ['bottle', 'g-paper', at('pier'), 0, 2, 'A bottle washed ashore with a letter in it. It says: is the tea better where you are?', 'وصلت قارورة مع البحر وفيها رسالة. مكتوب: الشاي عندكم أحلى؟'],
  ['net', 'g-pearls', at('pier'), 5, 0, 'There was a small pearl in the net today, and a very surprised fisherman.', 'اليوم طلعت في الشبكة لؤلؤة صغيرة، وصياد مصدوم.'],
  ['fish', 'g-fish', at('pier', 2), 0, 1, 'A fisherman tells of a fish as long as his boat. It grows a little every evening.', 'صياد يحكي عن سمكة بطول قاربه. وكل ليلة تكبر شوي.'],
  ['dolphins', 'b-harbour-1', at('harbour'), 0, 2, 'Dolphins swam beside the boats until they were past the harbour wall. The children waved for an hour.', 'الدلافين سبحت جنب القوارب لحد ما دخلوا الميناء. والعيال جلسوا يلوحون ساعة.'],
  ['ship', 'b-shipyard-1', at('shipyard'), 0, 1, 'The shipwright has built a tiny ship for the pond. It has a crew of one frog.', 'باني السفن سوى سفينة صغيرة للبركة. وطاقمها ضفدع واحد.'],
  ['sand', 'g-glass', at('pier'), 2, 1, 'The tide has polished a piece of green glass. It lies on your window now and catches the morning.', 'البحر صقل قطعة زجاج خضراء. الآن على شباكك وتلمع كل صباح.'],
  // guests and evenings
  ['guest', 'g-coffee', at('market'), 4, 0, 'A traveller drank three cups of coffee, praised every one, and paid for six.', 'مسافر شرب ثلاث فناجين، ومدح كل واحد، ودفع حق ستة.'],
  ['trade', 'p-merchant', who('merchant'), 3, 1, 'Two merchants haggled for an hour and found out they wanted the same price.', 'تاجرين تفاصلوا ساعة، وفي النهاية طلعوا يبغون نفس السعر.'],
  ['map', 'g-paper', at('market', 2), 3, 0, 'A pedlar sold you an old map. It shows your own valley, with your house already on it.', 'بائع متجول باعك خريطة قديمة. طلعت خريطة واديك، وبيتك مرسوم عليها.'],
  ['tea', 'g-tea', folk(15), 0, 2, 'Two neighbours who have not spoken since spring drank tea today. It was about a ladder.', 'جارين ما كلموا بعض من الربيع، واليوم شربوا شاي. وكل الزعل كان على درج خشب.'],
  ['light', 'g-lamp', at('lantern'), 0, 2, 'Someone lights the lamps a little earlier every evening. He says he likes the faces.', 'في واحد يشعل الفوانيس كل يوم أبدر شوي. يقول يحب يشوف وجوه الناس.'],
  ['garden', 'b-flowers-1', at('garden'), 0, 2, 'A flower has opened in the garden that nobody planted. Everyone is a little proud.', 'في الحديقة فتحت وردة محد زرعها. والكل حاس إنه له يد.'],
  ['rain', 'g-waterskin', at('field'), 0, 1, 'It rained for exactly as long as the fields needed, and not on the washing.', 'المطر نزل على قد ما تحتاج الحقول، والغسيل ما تبلل.'],
  ['bath', 'b-bath-1', at('bath'), 0, 1, 'Two men solved all the problems of the kingdom in the bath. Outside they had forgotten how.', 'اثنين لقوا حل لكل مشاكل المملكة وهم في الحمام. ولما طلعوا نسوا الحل.'],
  ['wall', 'b-wall-1', at('wall'), 0, 1, 'The guard on the wall counted the stars and came to the same number twice. He is not sure about it.', 'حارس السور حسب النجوم مرتين وطلع نفس الرقم. ومع كذا مو متأكد.'],
  ['bridge', 'b-bridge-1', at('bridge'), 0, 1, 'Somebody has written on the bridge: slow down, the view is free.', 'أحد كتب على الجسر: على مهلك، المنظر ببلاش.'],
  ['quiet', 'g-candles', ever, 0, 2, 'For a whole hour the town was very quiet. They had heard that you were studying.', 'ساعة كاملة والمدينة هادية. سمعوا إنك تذاكر.'],
].map(([id, pic, when, coins, joy, en, ar]) => [id, { id, pic, when, coins, joy, n: [en, ar] }]));
const ALL = Object.values(SURPRISES);

/** Which one is next: of those that are true today and were not told lately, one by the number of the surprise. */
export function pick(S) { const F = S.finds, l = ALL.filter(x => !F.last.includes(x.id) && x.when(S)); return l.length ? l[Math.floor(luck('find', F.n) * l.length)] : null; }
export function surprise(S, m) {
  const F = S.finds; if (!F || !(m > 0)) return; F.m += m; while (F.m >= EVERY - 1e-6) { F.m -= EVERY; const x = pick(S); F.n++; if (!x) continue; F.last.push(x.id); if (F.last.length > APART) F.last.shift(); S.purse += x.coins; F.joy = (F.joy ?? 0) + x.joy; note(S, 'surprise', x.id); } }
/** What people smiled about today they still feel at dawn: taken once a day, so that a mood never changes in the middle of the minutes. */
export const smiles = S => { const j = S.finds?.joy ?? 0; if (j) S.finds.joy = 0; return j; };
export const FINDS = { finds(S) { if (!S.founded || S.finds) return; S.finds = { m: 0, n: 0, last: [] }; S.gold = { run: 0, idle: 0, weeks: 0 }; } };

// The treasure house. A gift belongs to the whole set, once all five are on show.
export const FAMILIES = {
  wreck: ['Wrecks', 'حطام السفن'], ruins: ['Ruins', 'الأطلال'], snow: ['Snow', 'الثلج'],
  jungle: ['Jungle', 'الأدغال'], desert: ['Desert', 'البر'], animals: ['Animals', 'الحيوانات'],
};
export const SETS = {
  deck: { n: ['On deck', 'على ظهر السفينة'], fx: { wreck: 1.05 }, d: ['5% better odds at wrecks', 'فرصتك أحسن 5% عند الحطام'] },
  desk: { n: ['At the writing desk', 'على مكتب الكاتب'], fx: { ruins: 1.05 }, d: ['5% better odds in ruins', 'فرصتك أحسن 5% بين الأطلال'] },
  wool: { n: ['A winter chest', 'صندوق الشتاء'], fx: { snow: 1.05 }, d: ['5% better odds in snow', 'فرصتك أحسن 5% في الثلج'] },
  music: { n: ['An evening together', 'سهرة الأهل'], fx: { jungle: 1.05 }, d: ['5% better odds in the jungle', 'فرصتك أحسن 5% في الأدغال'] },
  road: { n: ['The caravan', 'القافلة'], fx: { desert: 1.05 }, d: ['5% better odds in the desert', 'فرصتك أحسن 5% في البر'] },
  yard: { n: ['Around the yard', 'في الحوش'], fx: { animals: 1.05 }, d: ['5% better odds with animals', 'فرصتك أحسن 5% مع الحيوانات'] },
  kitchen: { n: ['Lunch for all', 'الغدا للكل'], fx: { grain: 0.95 }, d: ['Parties pack 5% less wheat', 'الرحلات تاخذ قمح أقل 5%'] },
  shop: { n: ['The workshop', 'الورشة'], fx: { coins: 0.95 }, d: ['Departures cost 5% fewer coins', 'تكلفة الرحلات أقل 5%'] },
};
const piece = (set, id, rarity, n, d, pic) => ({ id, set, rarity, n, d, pic });
export const TREASURES = [
  piece('deck', 'bell', 2, ['Ship’s bell', 'جرس السفينة'], ['The cook rang it for lunch. Even the men on shore came.', 'الطباخ يدقه للغدا. حتى اللي على البر يجون.'], 'Salt green bronze bell with a knotted white pull'),
  piece('deck', 'float', 1, ['Glass float', 'عوامة زجاج'], ['A net maker in Japan tied this one for his daughter. She kept her first net afloat with it.', 'راعي شباك في اليابان ربطها لبنته. رفعت فيها أول شبكة لها.'], 'Aqua glass ball in a brown rope net'),
  piece('deck', 'chart', 4, ['Star chart', 'خريطة النجوم'], ['A sailor from Oman drew the way to India. The little dot at the edge is home.', 'بحار من عمان رسم درب الهند. النقطة الصغيرة على الطرف بيته.'], 'Rolled indigo sea chart with fine gold star paths'),
  piece('deck', 'needle', 1, ['Sail needle', 'إبرة الشراع'], ['It went through 4 folds of sailcloth. The little leather pad saved a thumb.', 'تعدي 4 طبقات من الشراع. قطعة الجلد حمت إبهام الخياط.'], 'Curved steel needle on a worn leather palm guard'),
  piece('deck', 'oar', 3, ['Painted paddle', 'مجداف ملون'], ['The canoe builder put a red stripe along it so his boys could spot him coming home.', 'راعي القارب خط عليه خط أحمر عشان عياله يعرفونه وهو راجع.'], 'Broad Pacific hardwood paddle with a vermilion stripe'),

  piece('desk', 'reed', 1, ['Reed pen', 'قلم قصب'], ['A clerk in Basra cut the nib on a slant. Even his shopping list looked grand.', 'كاتب في البصرة قص طرفه على ميل. حتى ورقة المقاضي صارت فخمة.'], 'Split reed pen with a blackened tip'),
  piece('desk', 'ink', 2, ['Ink stone', 'حجر الحبر'], ['Rainwater sits in the little pool. A schoolgirl in China wore the middle smooth.', 'الماء من المطر يتجمع في الحفرة. طالبة في الصين نعمت وسط الحجر من كثر ما تكتب.'], 'Slate inkstone with a shallow lotus shaped well'),
  piece('desk', 'tablet', 3, ['Clay notebook', 'دفتر طين'], ['A pupil by the Euphrates practised the same line 6 times. The last one is straight.', 'تلميذ على الفرات كتب نفس السطر 6 مرات. آخر واحد طلع عدل.'], 'Ochre clay tablet with six rows of wedge marks'),
  piece('desk', 'lens', 4, ['Reading stone', 'حجر القراءة'], ['An old Venetian set it on a page. His grandchildren could read the small print from across the table.', 'واحد كبير في البندقية حطه على الصفحة. أحفاده قروا الخط الصغير من آخر الطاولة.'], 'Clear domed reading lens over tiny brown letters'),
  piece('desk', 'case', 2, ['Letter case', 'علبة الرسايل'], ['The courier kept letters dry in it. His socks had no such luck.', 'الساعي حفظ الرسايل فيها من البلل. جواربه ما كان لها هالحظ.'], 'Lacquered Persian cylinder with a fitted red cap'),

  piece('wool', 'mitts', 1, ['Mittens on a string', 'قفازات بخيط'], ['A grandmother in Iceland joined the pair. Now you can only lose both.', 'جدة في آيسلندا ربطتهم مع بعض. الآن لو ضيعتهم يضيعون الاثنين.'], 'Two grey wool mittens joined by a long red cord'),
  piece('wool', 'spindle', 2, ['Hill spindle', 'مغزل الجبل'], ['A shepherd in the Andes spun yarn as she walked. One trip home made a cuff.', 'راعية في جبال الأنديز تغزل وهي تمشي. درب الرجعة يكفي لطرف كم.'], 'Wooden drop spindle wrapped in rust alpaca yarn'),
  piece('wool', 'comb', 1, ['Wool comb', 'مشط الصوف'], ['The twins borrowed it for their dolls. It came back full of blue thread.', 'التوأم استعاروه للعبهم. رجع مليان خيوط زرقا.'], 'Beech comb with long teeth and blue wool'),
  piece('wool', 'coat', 4, ['Felt coat', 'معطف لباد'], ['A rider on the steppe had it made wide enough to wrap around a sleeping child.', 'فارس في السهوب فصل معطف واسع يكفيه ويكفي ولده لو نام.'], 'Ivory felt riding coat with crossed blue trim'),
  piece('wool', 'sock', 3, ['Split sock', 'جورب بإصبعين'], ['A knitter by the Nile left a gap for the sandal strap. Cold toes are an old complaint.', 'وحدة على النيل خلت فراغ لسير النعل. شكوى البرد في الرجلين قديمة.'], 'Red knitted Egyptian sock with a split toe'),

  piece('music', 'drum', 2, ['Talking drum', 'الطبل اللي يتكلم'], ['A drummer in West Africa tucked it under his arm. A squeeze changed the note.', 'طبال في غرب أفريقيا يحطه تحت ذراعه. ضغطة وحدة تغير النغمة.'], 'Hourglass wooden drum laced with pale cords'),
  piece('music', 'board', 3, ['Game board', 'لوح اللعب'], ['Two sisters played at surrounding each other with stones. They still disagree about the last game.', 'أختين يلعبون وكل وحدة تحاصر الثانية بالحصى. إلى الآن مختلفين من فازت آخر مرة.'], 'Square maple Go board with black and white stones'),
  piece('music', 'mask', 4, ['Jade mask', 'قناع اليشم'], ['A mask maker made this little sample for the theatre. The actors chose wood after weighing it.', 'صانع أقنعة سوى هالعينة الصغيرة للمسرح. الممثلين شالوها واختاروا الخشب.'], 'Palm sized green jade theatre mask with smiling cheeks'),
  piece('music', 'flute', 1, ['Cane flute', 'ناي قصب'], ['The youngest boy cut a hole too many. His sister had some wax.', 'أصغر ولد فتح ثقب زيادة. زين إن عند أخته شمع.'], 'Honey coloured cane flute with one wax plug'),
  piece('music', 'fan', 2, ['Story fan', 'مروحة الحكواتي'], ['In the storyteller’s hand it was a bridge, a horse and once a rather good duck.', 'بيد الحكواتي صارت جسر وحصان ومرة صارت بطة تضبط المشية.'], 'Open Korean paper fan painted with a small duck'),

  piece('road', 'saddle', 3, ['Travel saddle', 'سرج السفر'], ['A saddler in Samarkand hid a pocket under the flap. We found a list of things to pack.', 'سراج في سمرقند خبى جيب تحت الجلد. لقينا فيه ورقة بأغراض السفر.'], 'Chestnut saddle with a stitched pocket and brass studs'),
  piece('road', 'skin', 1, ['Water bag', 'قربة الماء'], ['The patch is from an old boot. The water stayed in after that.', 'الرقعة من جزمة قديمة. من بعدها ما تسرب الماء.'], 'Tan leather waterskin with a dark square patch'),
  piece('road', 'compass', 4, ['Pocket compass', 'بوصلة الجيب'], ['The brass lid has a dent from a fall in the mountains. It still points north.', 'الغطا النحاس انعفط يوم طاحت في الجبل. إلى الآن تدلنا على الشمال.'], 'Round brass compass with a dented hinged lid'),
  piece('road', 'bag', 2, ['Double bag', 'خرج مخطط'], ['One side held bread, the other letters. The mule liked the first side better.', 'جهة للخبز وجهة للرسايل. البغل يفضل الجهة الأولى.'], 'Striped Kurdish double saddlebag with red tassels'),
  piece('road', 'cup', 1, ['Tin cup', 'كوب صفيح'], ['Each well on the road earned a scratch on the rim. We counted 17.', 'كل بئر يمرون عليها يحطون شرطة على الحافة. عدينا 17.'], 'Dull tin cup with tally marks around its rim'),

  piece('yard', 'whistle', 1, ['Shepherd’s whistle', 'صفارة الراعي'], ['One note called the dogs. Two brought the children as well.', 'صفرة تجيب الكلاب. صفرتين تجيب العيال بعد.'], 'Small carved olive wood whistle on a cord'),
  piece('yard', 'hive', 3, ['Straw hive', 'خلية قش'], ['A beekeeper plaited it in a long winter. By spring she had tenants.', 'نحالة ضفرتها في شتاء طويل. مع الربيع سكنوا فيها.'], 'Coiled straw beehive with a little arched entrance'),
  piece('yard', 'hood', 4, ['Falcon hood', 'برقع الصقر'], ['A falconer in the Gulf stitched it to fit one bird. He knew which by the width of the beak.', 'صقار في الخليج خاطه على مقاس طير واحد. يعرفه من عرض منقاره.'], 'Chestnut falcon hood with a turquoise top knot'),
  piece('yard', 'pail', 1, ['Milking pail', 'سطل الحليب'], ['A girl painted a cat on the side. The real one waited underneath.', 'بنت رسمت قطة على الطرف. القطة الحقيقية تنتظر تحته.'], 'Staved milk pail with a painted black cat'),
  piece('yard', 'basket', 2, ['Chick basket', 'سلة الصيصان'], ['A weaver in Bengal lined it with cotton. By noon it was chirping.', 'نساج في البنغال فرشها قطن. وقت الظهر قامت تزقزق.'], 'Low bamboo basket lined with fluffy white cotton'),

  piece('kitchen', 'mill', 3, ['Hand mill', 'رحى اليد'], ['The handle fits a left hand. The baker made sure of that.', 'المقبض يناسب اليد اليسرى. الخبازة أصرت على هالشي.'], 'Pair of round basalt grinding stones with a wooden peg'),
  piece('kitchen', 'pot', 2, ['Cooling jar', 'جرة الماء'], ['A potter on the Nile left the clay bare. The water stays cool till evening.', 'فخاري على النيل خلى الطين بلا طلاء. يبقى الماء بارد لين المغرب.'], 'Porous red clay water jar darkened at the base'),
  piece('kitchen', 'stamp', 1, ['Bread stamp', 'ختم الخبز'], ['At the shared oven each family marked its loaves. Ours had a fish.', 'في تنور الحارة كل بيت يختم خبزه. ختمنا سمكة.'], 'Round wooden bread stamp carved with a fish'),
  piece('kitchen', 'ladle', 1, ['Long ladle', 'مغرفة طويلة'], ['The cook could serve the far end of the mat without getting up.', 'الطباخ يغرف للي في آخر السفرة وهو قاعد.'], 'Long handled golden gourd ladle'),
  piece('kitchen', 'bowl', 4, ['Mended bowl', 'زبدية مرممة'], ['A Japanese family kept the bowl and joined the pieces with gold. Now everyone wants that one.', 'عائلة يابانية احتفظت بالزبدية ولحمتها بالذهب. الآن الكل يبي هذي بالذات.'], 'Blue ceramic bowl with fine branching gold seams'),

  piece('shop', 'plane', 2, ['Boat plane', 'فارة النجار'], ['The boatwright rounded the sole to fit the hull. The shavings came off in curls.', 'نجار السفن قوس قاعدتها على شكل السفينة. النشارة تطلع لفات.'], 'Curved teak plane with a ribbon of pale shaving'),
  piece('shop', 'scales', 4, ['Silk scales', 'ميزان الحرير'], ['A trader in Aleppo balanced the pans with a single thread.', 'تاجر في حلب عدل الكفتين بخيط واحد.'], 'Fine brass balance with two pans and scarlet silk'),
  piece('shop', 'block', 3, ['Printing block', 'قالب الطباعة'], ['An Indian printer cut a row of mango leaves. On the cloth the row goes on for yards.', 'طباع هندي حفر صف ورق مانجو. على القماش يمتد الصف أمتار.'], 'Square indigo stained block carved with mango leaves'),
  piece('shop', 'awl', 1, ['Cobbler’s awl', 'مخرز الإسكافي'], ['The handle bears the shape of the cobbler’s thumb. His son holds it the same way.', 'أثر إبهام الإسكافي باقي على المقبض. ولده يمسكه بنفس الطريقة.'], 'Short iron awl with a thumb worn pearwood grip'),
  piece('shop', 'rule', 2, ['Folding rule', 'مسطرة تنطوي'], ['A joiner made it exactly as long as his pocket when folded. He measured twice.', 'نجار سواها على طول جيبه بالضبط إذا طواها. قاس مرتين.'], 'Boxwood folding rule half open on brass hinges'),
];

// Each choice names both the hand and the bundle that help.
const by = (trade, good) => (en, ar) => ({ trade, good, n: [en, ar] });
const hunt = by('hunter', 'leather'), read = by('scholar', 'books'), tend = by('healer', 'medicine'), fish = by('fisher', 'cloth');
const build = by('builder', 'tools'), buy = by('merchant', 'salt'), guard = by('soldier', 'arms');
const letter = (en, ar, ...choices) => ({ d: [en, ar], choices });
const trip = (id, family, hours, way, trade, finds, n, letters, end) => ({ id, family, hours, need: way * 60, trade, finds, n, letters, end });
export const EXPEDITIONS = [
  trip('keel', 'wreck', 20, 3, 'builder', ['needle', 'bell'], ['The upside-down boat', 'القارب المقلوب'], [
    letter('Only the keel shows at high tide. We can hear a little knock inside.', 'وقت المد ما يبين إلا ظهر القارب. نسمع دقة خفيفة من داخل.', fish('Wait for low water', 'ننتظر الجزر'), build('Lift one plank', 'نرفع لوح')),
    letter('A crab has the key. He seems to know what it opens.', 'قبقوب ماسك المفتاح. شكله يدري وش يفتح.', hunt('Tempt him with a scrap', 'نغريه بلقمة'), build('Slip the hinges off', 'نفك المفصلات'), fish('Scoop him up', 'نشيله بالشبكة')),
    letter('The owner wants his boat upright before tea.', 'راعي القارب يبيه واقف عدل قبل الشاي.', guard('Pull together', 'نسحب كلنا سوا'), build('Rig a pulley', 'نركب بكرة')),
  ], ['He poured tea on deck. The cups stayed put.', 'صب الشاي على ظهر القارب. الفناجيل ظلت مكانها.']),
  trip('oven', 'ruins', 30, 3, 'merchant', ['stamp', 'mill'], ['The lane of ovens', 'سكة التنانير'], [
    letter('We found the bakery by the smell. Someone still uses it.', 'لقينا المخبز من الريحة. فيه أحد إلى الآن يخبز هنا.', buy('Ask for a loaf', 'نطلب رغيف'), hunt('Follow the flour prints', 'نتبع آثار الطحين')),
    letter('Smoke comes out of the doorway. The chimney looks surprised.', 'الدخان يطلع من الباب. المدخنة مستغربة.', build('Clear the flue', 'نفتح مجرى الدخان'), tend('Air the room first', 'نهوي المكان أول')),
    letter('The baker wants the old measure for a loaf. Three weights say three things.', 'الخباز يبي وزن الرغيف القديم. عندنا 3 أوزان وكل واحد يقول شي.', read('Read the wall marks', 'نقرا علامات الجدار'), buy('Check the market weights', 'نقارن بموازين السوق')),
  ], ['She saved us a warm loaf. It never reached the gate.', 'خبت لنا رغيف حار. ما وصل للباب.']),
  trip('woolpass', 'snow', 45, 3, 'hunter', ['mitts', 'comb'], ['The wool pass', 'درب الصوف'], [
    letter('White sheep on white snow. We have counted the same nose twice.', 'غنم بيضا على ثلج أبيض. عدينا نفس الخشم مرتين.', hunt('Count tracks instead', 'نعد الآثار'), guard('Make a narrow lane', 'نسوي ممر ضيق')),
    letter('The shepherd’s fingers are stiff. His knots are tighter still.', 'أصابع الراعي يبست. والعقد أشد منها.', tend('Warm his hands', 'ندفي يدينه'), fish('Unpick the knots', 'نفك العقد')),
    letter('Snow fills the fold. The lambs are looking at our tent.', 'الحظيرة مليانة ثلج. الحملان عينها على خيمتنا.', build('Roof the fold', 'نسقف الحظيرة'), buy('Borrow a barn', 'نستعير مخزن')),
  ], ['The shepherd sent wool for our pillows. We tried it on the spot.', 'الراعي عطانا صوف للمخدات. جربناه مكاننا.']),
  trip('bamboo', 'jungle', 60, 4, 'fisher', ['basket', 'flute'], ['The singing bend', 'لفة النهر اللي تغني'], [
    letter('The bamboo whistles where the river forks. Which arm goes to the village?', 'القصب يصفر عند فرع النهر. أي درب يوصل للقرية؟', fish('Look for fish traps', 'ندور على القراقير'), read('Check the river sketch', 'نراجع رسمة النهر')),
    letter('A raft of branches blocks the bend. Ours has joined it.', 'أغصان مسكرة اللفة. طوفتنا انضمت لها.', build('Cut a channel', 'نفتح ممر'), guard('Haul from the bank', 'نسحب من الضفة')),
    letter('The basket maker needs green cane before the rain.', 'راعي السلال يبي قصب أخضر قبل المطر.', hunt('Scout the high bank', 'ندور فوق الضفة'), buy('Trade for a bundle', 'نقايض على حزمة')),
  ], ['He gave us a tune to take home. We all brought back a different one.', 'علمنا لحن نرجع فيه. كل واحد رجع بلحن غير.']),
  trip('wellroad', 'desert', 80, 4, 'healer', ['skin', 'pot'], ['The covered well', 'البئر المغطاة'], [
    letter('Sand has covered both paths. The camels prefer a third.', 'الرمل غطى الدربين. الجمال تفضل درب ثالث.', hunt('Follow the hoofprints', 'نتبع أثر الخفاف'), read('Take a bearing', 'نحدد الاتجاه')),
    letter('The well rope has gone down with the bucket.', 'حبل البئر نزل مع الدلو.', fish('Catch it with a hook', 'نعلقه بسنارة'), build('Lower a loop', 'ننزل حبل بعروة')),
    letter('The water is cloudy. The children have lined up with cups.', 'الماء عكر. العيال صافين بأكوابهم.', tend('Boil a fresh pot', 'نغلي قدر جديد'), buy('Share our sealed jars', 'نوزع الجرار المسكرة')),
  ], ['The last cup went to the smallest camel. It asked for a bucket.', 'آخر كوب راح لأصغر جمل. طلب دلو.']),
  trip('strays', 'animals', 100, 4, 'soldier', ['whistle', 'pail'], ['The long way to pasture', 'درب المرعى الطويل'], [
    letter('The gate is open. The herd has gone to market on its own.', 'الباب مفتوح. الحلال راح السوق من نفسه.', guard('Close the side lanes', 'نسكر السكك الجانبية'), buy('Call the grain seller', 'ننادي بياع القمح')),
    letter('A calf is asleep under a stall. The stall is due to leave.', 'عجل نايم تحت البسطة. وراعي البسطة يبي يمشي.', tend('Wake him gently', 'نصحيه على مهله'), build('Lift the stall clear', 'نرفع البسطة عنه')),
    letter('The dog will only listen to a certain whistle.', 'الكلب ما يسمع إلا لصفرة معينة.', hunt('Try the hill call', 'نجرب نداء الجبل'), read('Copy the shepherd’s notes', 'نقلد نغمات الراعي')),
  ], ['We counted every cow back in. The dog counted us.', 'عدينا البقر كله وهو راجع. الكلب عدنا حنا.']),

  trip('dyer', 'wreck', 125, 5, 'fisher', ['float', 'block'], ['A blue tide', 'مد أزرق'], [
    letter('A dyer’s cargo has turned the shallows blue. We cannot see the reef.', 'صبغة السفينة لونت الماء أزرق. ما نشوف الشعاب.', fish('Sound with a weight', 'نقيس العمق بثقل'), hunt('Watch the diving birds', 'نراقب الطيور وهي تغوص')),
    letter('The cloth bales are swelling in the hold.', 'بالات القماش تنتفخ في بطن السفينة.', build('Open the hatch wider', 'نوسع الفتحة'), guard('Roll them out in pairs', 'ندحرجها اثنين اثنين')),
    letter('Two dyers claim the same bolt. Both have blue hands.', 'اثنين يقولون اللفة لهم. يدين الاثنين زرق.', buy('Check their receipts', 'نشيك على وصولاتهم'), read('Match the print', 'نطابق النقشة')),
  ], ['They split the roll. Our sleeves got a share of the colour.', 'قسموا اللفة. أكمامنا خذت نصيبها من اللون.']),
  trip('school', 'ruins', 150, 5, 'scholar', ['reed', 'tablet'], ['The open school', 'مدرسة بلا سقف'], [
    letter('A fig tree sits where the school door was.', 'شجرة تين قاعدة مكان باب المدرسة.', build('Brace the lintel', 'نسند عتبة الباب العليا'), hunt('Find the back steps', 'ندور الدرج الخلفي')),
    letter('The floor is covered in writing. We have our shoes in our hands.', 'الأرض كلها كتابة. شلنا نعالنا بيدينا.', read('Copy it in order', 'ننقلها بالترتيب'), fish('Lay a cloth walkway', 'نفرش ممر قماش')),
    letter('A teacher wants the yard for class tomorrow. Goats have it today.', 'المعلم يبي الحوش للدرس بكرة. اليوم عند المعز.', guard('Lead them outside', 'نطلعها برا'), buy('Fetch a sack of feed', 'نجيب كيس علف')),
  ], ['The goats came back at break. They know the timetable.', 'المعز رجعت في الفسحة. حافظين الجدول.']),
  trip('post', 'snow', 180, 5, 'builder', ['mitts', 'sock'], ['Late post', 'البريد المتأخر'], [
    letter('The post sledge has lost a runner. We found it going downhill alone.', 'زلاجة البريد فقدت زلاقة. لقيناها تنزل لحالها.', build('Fit it back on', 'نركبها مكانها'), buy('Hire a second sledge', 'نستأجر زلاجة ثانية')),
    letter('The postman is shivering but says the letters are cold.', 'الساعي يرجف ويقول الرسايل بردانة.', tend('Give him our blanket', 'نعطيه بطانيتنا'), guard('Take his turn pulling', 'ناخذ دوره بالسحب')),
    letter('Two houses have the same red door. Only one expects a letter.', 'بيتين لهم نفس الباب الأحمر. بس واحد ينتظر رسالة.', read('Check the family seal', 'نقرا ختم العائلة'), hunt('Follow the post dog', 'نتبع كلب البريد')),
  ], ['A reply was ready before we sat down. It says to bring socks.', 'الرد جاهز قبل لا نقعد. يقول جيبوا جوارب.']),
  trip('honeywood', 'jungle', 210, 6, 'healer', ['hive', 'ladle'], ['Honey in the rain', 'عسل في المطر'], [
    letter('The beekeeper’s trail ends in a pool of rainwater.', 'درب النحالة ينتهي عند غدير مطر.', hunt('Look for bent leaves', 'ندور الورق المثني'), fish('Cross by canoe', 'نعبر بالقارب')),
    letter('A swarm has settled in her hat. She likes that hat.', 'النحل تجمع في قبعتها. وهي تحب هالقبعة.', build('Offer an empty hive', 'نحط خلية فاضية'), buy('Find her a spare hat', 'ندبر لها قبعة ثانية')),
    letter('The porters want to taste every jar. There are 60.', 'اللي يشيلون العسل يبون يذوقون كل جرة. عندنا 60.', tend('Set aside a spoonful each', 'نعطي كل واحد ملعقة'), guard('Seal the jars for the road', 'نختم الجرار للسفر')),
  ], ['She sent a jar for the children. We put it under guard.', 'أرسلت جرة للعيال. حطينا عليها حارس.']),
  trip('stitch', 'desert', 240, 6, 'merchant', ['awl', 'saddle'], ['A seam in the sand', 'غرزة في الرمل'], [
    letter('A strap has snapped. Our baggage has spread out nicely.', 'انقطع السير. أغراضنا توزعت على راحتها.', build('Rivet a new strap', 'نثبت سير جديد'), fish('Lash the load', 'نربط الحمل')),
    letter('The camel kneels whenever it sees the saddle.', 'الجمل يبرك كل ما شاف السرج.', tend('Check for a sore patch', 'نفحص ظهره'), buy('Swap the saddle', 'نبدل السرج')),
    letter('The saddler moved camp last night. The fire is still warm.', 'راعي السروج نقل مخيمه البارحة. النار إلى الآن دافية.', hunt('Track his ponies', 'نتبع أثر خيله'), guard('Signal from the ridge', 'نأشر من فوق الطعس')),
  ], ['He fixed the seam and threw in a lesson. Our stitches are getting smaller.', 'صلح الخياطة وعلمنا معها. غرزنا بدت تصغر.']),
  trip('loft', 'animals', 275, 6, 'hunter', ['whistle', 'hood'], ['The empty perch', 'الوكر الفاضي'], [
    letter('A young falcon has followed a caravan. The caravan has split in two.', 'فرخ صقر تبع قافلة. القافلة انقسمت قسمين.', hunt('Watch for wheeling birds', 'نراقب الطيور اللي تحوم'), buy('Ask the drovers', 'نسأل أهل الإبل')),
    letter('There he is on the watchtower. The ladder ends early.', 'هذا هو فوق البرج. السلم يخلص بدري.', guard('Call the watchman', 'ننادي الحارس'), build('Extend the perch', 'نمد له وكر')),
    letter('He lands on a glove but keeps one foot tucked up.', 'حط على الدس وهو رافع رجل.', tend('Examine the foot', 'نفحص رجله'), read('Check the falconer’s guide', 'نراجع دفتر الصقار')),
  ], ['He flew straight home. We came by the long road as usual.', 'طار لبيته على طول. حنا رجعنا من الدرب الطويل كالعادة.']),
  trip('outrigger', 'wreck', 310, 7, 'builder', ['needle', 'oar'], ['Half a canoe', 'نص قارب'], [
    letter('One hull is on the beach. The other is having a look round the bay.', 'نص القارب على الشاطئ. والنص الثاني يتمشى في الخليج.', fish('Cast a tow line', 'نرمي حبل سحب'), read('Plot the drift', 'نحسب وين يوديه التيار')),
    letter('There is a split as long as my arm in the crossbeam.', 'في العارضة شق بطول ذراعي.', build('Fit a brace', 'نركب دعامة'), buy('Bargain for timber', 'نفاصل على خشب')),
    letter('The boat is ready. The beach is a long way from the water now.', 'القارب جاهز. الماء صار بعيد عن الشاطئ الآن.', guard('Push on rollers', 'ندفعه على جذوع'), fish('Wait for the flood tide', 'ننتظر المد')),
  ], ['Both halves sailed away together. The builder walked beside them in the shallows.', 'النصين مشوا سوا. النجار مشى جنبهم في الماء الضحل.']),
  trip('stage', 'ruins', 350, 7, 'scholar', ['mask', 'fan'], ['The stone theatre', 'مسرح الحجر'], [
    letter('We can hear a voice under the stage. It is my own, a little late.', 'أسمع صوت تحت المسرح. طلع صوتي متأخر شوي.', read('Trace the echo', 'نتبع الصدى'), build('Find the trapdoor', 'ندور فتحة الخشبة')),
    letter('Rain comes through the dressing room roof. The costumes are next.', 'المطر ينزل من سقف غرفة الملابس. الدور على الثياب.', fish('Stretch a sail overhead', 'نشده بشراع من فوق'), guard('Carry the chests out', 'نطلع الصناديق')),
    letter('The players are short one king for tonight.', 'الفرقة ناقصها ملك الليلة.', buy('Hire the town crier', 'نستأجر المنادي'), read('Learn the lines', 'نحفظ الكلام'), guard('Stand still in a crown', 'نلبس التاج ونوقف ساكتين')),
  ], ['The king forgot a line. The echo remembered it.', 'الملك نسى جملة. الصدى تذكرها.']),
  trip('ridge', 'snow', 390, 7, 'soldier', ['coat', 'spindle'], ['Two sides of the ridge', 'جهتين من الجبل'], [
    letter('The wind has buried every trail post up to its chin.', 'الهوا دفن علامات الدرب لين حنكها.', guard('Raise a line of flags', 'ننصب صف رايات'), hunt('Follow the sheltered side', 'نمشي من الجهة اللي ترد الهوا')),
    letter('A spinning wheel is stuck in a snowdrift. Its owner is still spinning by hand.', 'دولاب الغزل غرز في الثلج. صاحبته إلى الآن تغزل بيدها.', build('Take it apart', 'نفككه'), fish('Pull with a sling', 'نسحبه بحمالة')),
    letter('The inn has one bed left. There are rather more of us.', 'باقي سرير واحد في النزل. حنا أكثر شوي.', buy('Rent the warm kitchen', 'نستأجر المطبخ الدافي'), tend('Set up bedrolls by the stove', 'نفرش جنب المدفأة')),
  ], ['The innkeeper woke us for breakfast. We were already in the right room.', 'راعي النزل صحانا للفطور. طلعنا في الغرفة الصح.']),
  trip('grove', 'jungle', 430, 8, 'hunter', ['drum', 'bag'], ['The answering grove', 'الغابة اللي ترد'], [
    letter('Drums across the trees repeat every call except ours.', 'الطبول ورا الشجر ترد على كل نداء إلا ندانا.', read('Count the beats', 'نعد الدقات'), guard('Try a marching rhythm', 'نجرب دقة المسير')),
    letter('The bridge ropes have frayed. The drummer is on the far bank.', 'حبال الجسر مهترية. الطبال على الضفة الثانية.', fish('Ferry him across', 'نعبر فيه بالقارب'), build('Replace the ropes', 'نبدل الحبال')),
    letter('A monkey took the straps. We can see our bags moving overhead.', 'قرد أخذ السيور. نشوف شناطنا تتحرك فوقنا.', hunt('Wait under the fruit tree', 'ننتظر تحت شجرة الفاكهة'), buy('Offer a mango', 'نعرض عليه مانجو')),
  ], ['The drummer taught us a greeting. Three villages answered on our way out.', 'الطبال علمنا تحية. ردت علينا 3 قرى وحنا طالعين.']),
  trip('nightroad', 'desert', 475, 8, 'scholar', ['compass', 'rule'], ['A road after dark', 'درب بعد العشا'], [
    letter('The guide’s shadow has vanished. So has his sense of direction.', 'اختفى ظل الدليل. ومعه اختفى حس الاتجاه.', read('Use the northern stars', 'نهتدي بنجوم الشمال'), hunt('Look for worn stones', 'ندور الحجر الممسوح')),
    letter('One wheel keeps sinking. We have named the dune after it.', 'عجلة تغرز كل شوي. سمينا الطعس عليها.', build('Widen the rim', 'نوسع الحافة'), guard('Carry the heavy boxes', 'نشيل الصناديق الثقيلة')),
    letter('We reached two camps. Both say they are the last before the salt flats.', 'وصلنا مخيمين. كل واحد يقول إنه الأخير قبل السبخة.', buy('Ask the salt traders', 'نسأل تجار الملح'), read('Measure the distance', 'نقيس المسافة')),
  ], ['Both were right. The flats run between the tents.', 'كلهم صادقين. السبخة تمر بين الخيام.']),
  trip('silkroad', 'animals', 520, 8, 'healer', ['scales', 'ink'], ['A roomful of silk', 'غرفة حرير'], [
    letter('The silkworms have eaten every leaf in the house.', 'دود القز أكل كل ورقة في البيت.', hunt('Find a mulberry grove', 'ندور بستان توت'), buy('Send for fresh leaves', 'نوصي على ورق جديد')),
    letter('The nursery is too hot. Even the keeper has gone outside.', 'غرفة الدود حارة. حتى راعيها طلع برا.', tend('Cool the trays', 'نبرد الصواني'), build('Fit a high vent', 'نفتح فتحة فوق')),
    letter('The cocoons are mixed up. Two families brought identical baskets.', 'الشرانق اختلطت. عائلتين جابوا سلال نفس الشكل.', read('Read the ink marks', 'نقرا علامات الحبر'), buy('Divide by weight', 'نقسم بالوزن')),
  ], ['The keeper sent a length of silk. It hardly tipped the scales.', 'راعي الدود أرسل لنا قطعة حرير. الميزان بالكاد تحرك.']),

  trip('lantern', 'wreck', 575, 9, 'fisher', ['bell', 'chart'], ['A lamp on the reef', 'سراج على الشعاب'], [
    letter('A lamp blinks from a grounded dhow. It goes out every third wave.', 'سراج يرمش من مركب جانح. يطفي كل 3 موجات.', fish('Row in the lull', 'نجذف وقت الهدوء'), guard('Signal from shore', 'نأشر من الشاطئ')),
    letter('The crew are safe. Their crockery is sliding towards the rail.', 'البحارة بخير. صحونهم تنزلق صوب الحافة.', build('Wedge the crates', 'نحشر خشب تحت الصناديق'), fish('Catch them in a net', 'نلقطها بشبكة')),
    letter('The captain wants a dry copy of a very wet chart.', 'النوخذة يبي نسخة ناشفة من خريطة تقطر.', read('Trace the stars', 'ننسخ النجوم'), buy('Find the chart seller', 'ندور بياع الخرائط')),
  ], ['He lit the lamp again to see us off. This time it stayed on.', 'ولع السراج عشان يودعنا. هالمرة ما طفى.']),
  trip('arcade', 'ruins', 630, 9, 'merchant', ['lens', 'board'], ['The shaded arcade', 'الرواق المظلل'], [
    letter('The old market map fits the street if we turn it sideways.', 'خريطة السوق القديم تضبط على الشارع إذا لفيناها على جنب.', read('Find the compass mark', 'ندور علامة الشمال'), buy('Ask a stallholder', 'نسأل راعي بسطة')),
    letter('A paving slab rocks under every foot. Something clicks below.', 'بلاطة تتحرك مع كل خطوة. فيه طقة تحتها.', build('Lift it level', 'نرفعها بالعدل'), guard('Keep feet off it', 'نبعد الناس عنها')),
    letter('The old club wants its black and white stones sorted. Some are tiny.', 'أهل المجلس يبون نفرز الحصى الأسود والأبيض. بعضه صغير حيل.', fish('Sift through a fine net', 'ننخل بشبكة ناعمة'), read('Use a reading lens', 'نستعمل عدسة')),
  ], ['They offered us a seat and the first move. We are still considering it.', 'عطونا مكان وأول نقلة. إلى الآن نفكر فيها.']),
  trip('fjord', 'snow', 690, 10, 'fisher', ['float', 'bowl'], ['The quiet inlet', 'الخور الساكت'], [
    letter('Sea ice has shut the inlet. Smoke rises from the far shore.', 'الجليد سكر الخور. فيه دخان على الضفة البعيدة.', hunt('Take the forest path', 'ناخذ درب الغابة'), fish('Look for open water', 'ندور ممر مفتوح')),
    letter('Wet gloves have frozen to the drying rail.', 'القفازات المبللة تجمدت على الحبل.', tend('Thaw them indoors', 'ندفيها داخل'), build('Take the rail down', 'نفك الحامل')),
    letter('The neighbours need a line across the cove before dusk.', 'الجيران يبون حبل يعبر الخور قبل المغرب.', guard('Walk it round the shore', 'نلف فيه على الساحل'), fish('Send it on a float', 'نرسله مع عوامة')),
  ], ['They hung lanterns on the line. The inlet has a necklace now.', 'علقوا فوانيس على الحبل. صار للخور عقد الآن.']),
  trip('canopy', 'jungle', 750, 10, 'builder', ['flute', 'plane'], ['A house in the leaves', 'بيت بين الأغصان'], [
    letter('The village is above us. Someone has taken the stairs in.', 'القرية فوقنا. أحد شال الدرج ودخله.', guard('Call up to the lookout', 'ننادي اللي يراقب'), build('Rig a rope ladder', 'نركب سلم حبل')),
    letter('A tree has grown through the floor. The owner would like to keep both.', 'شجرة طلعت من الأرضية. راعي البيت يبي الاثنين.', build('Widen the opening', 'نوسع الفتحة'), read('Check the growing rings', 'ندرس حلقات النمو')),
    letter('The wind has carried the children’s whistles down to the stream.', 'الهوا طير صفارات العيال لين الجدول.', fish('Set a net downstream', 'نمد شبكة آخر الجدول'), hunt('Search the reeds', 'نفتش بين القصب')),
  ], ['The children played us down the ladder. A slow tune, by request.', 'العيال عزفوا لنا وحنا ننزل. لحن بطيء على طلبنا.']),
  trip('saltgate', 'desert', 825, 11, 'soldier', ['stamp', 'cup'], ['The salt gate', 'بوابة الملح'], [
    letter('The wind has rubbed the arrows off the salt road.', 'الهوا مسح الأسهم من درب الملح.', read('Compare old distances', 'نقارن المسافات القديمة'), guard('Post a lookout', 'نحط مراقب')),
    letter('The caravan has bread enough for a week. Every loaf is hard as a brick.', 'القافلة عندها خبز أسبوع. كل رغيف كأنه طابوقة.', tend('Soak it in broth', 'نلينه بمرق'), buy('Trade for fresh bread', 'نبدله بخبز جديد')),
    letter('The gate sticks halfway up. The camels are taller than halfway.', 'البوابة وقفت في النص. الجمال أطول من النص.', build('Free the rollers', 'نفك البكرات'), guard('Work the winch together', 'ندور الونش سوا')),
  ], ['The gatekeeper gave us tea. He measured the camels for next time.', 'الحارس صب لنا شاي. وقاس طول الجمال للمرة الجاية.']),
  trip('homeflight', 'animals', 1000, 12, 'scholar', ['whistle', 'case'], ['The birds that know the way', 'طيور تعرف الدرب'], [
    letter('Our guide has 12 pigeons and 13 letters. Mine is the thick one.', 'دليلنا معه 12 حمامة و13 رسالة. رسالتي هي المتينة.', read('Make a shorter copy', 'نختصر الرسالة'), buy('Hire a rider', 'نستأجر فارس')),
    letter('One bird is resting by the water. It has flown further than the rest.', 'طير يرتاح عند الماء. طار أبعد من الباقي.', tend('Check its wings', 'نفحص جناحيه'), hunt('Find a quiet perch', 'ندور له مكان هادي')),
    letter('All the birds are back. Their loft is now a store for onions.', 'رجعت الطيور كلها. برجها صار مخزن بصل.', guard('Move the sacks', 'ننقل الأكياس'), build('Put up a new loft', 'نبني برج جديد'), buy('Find a buyer for the onions', 'ندور مشتري للبصل')),
  ], ['A letter was waiting at home. In my own hand it said I would be late.', 'لقيت رسالة تنتظرني في البيت. بخط يدي كاتب إني بتأخر.']),
];

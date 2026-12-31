// The words of the weekly paper. A joke is made about what is there, never about what is not: whoever reads that something happened can look it up in the chronicle.
// FRONT: a headline and what stands under it, [headline, its Arabic, lead, its Arabic]. The others: [English, Arabic]. Which of a list is printed in which week, gazette.js decides.
const C = '{3} {3:coin|coins|coins}', C3 = '{3} {3:عملة|عملات|عملة}', C1 = '{1} {1:coin|coins|coins}', CA = '{1} {1:عملة|عملات|عملة}', H = '{0} {0:hour|hours|hours}', HA = '{0} {0:ساعة|ساعات|ساعة}', H1 = '{1} {1:hour|hours|hours}', H1A = '{1} {1:ساعة|ساعات|ساعة}', D1 = '{1} {1:day|days|days}', D1A = '{1} {1:يوم|أيام|يوم}', D2 = '{2} {2:day|days|days}', D2A = '{2} {2:يوم|أيام|يوم}';
export const FRONT = {
  first: [['A kingdom, and a paper to go with it', 'مملكة، ومعها جريدة', 'Both were founded this week. The paper promises to print only what really happened, even if it was a hen.', 'الثنتين تأسسوا هالأسبوع. ونوعدكم ما نكتب إلا اللي صار صدق، حتى لو كانت دجاجة.']],
  /** {0} who, {1} their strength, {2} ours, {3} what they left behind. */
  won: [
    ['{0} came, and went', 'جيش {0} جا ورجع', 'They brought a strength of {1}. We had {2}. The paper sends its regards to whoever did the sums over there.', 'جابوا معهم قوة {1}، وقوتنا كانت {2}. الجريدة تسلّم على اللي حسبها عندهم.'],
    ['The town is still where it was', 'المدينة باقية مكانها', `{0} had other plans for it. They left ${C} behind, and the treasury took them without a word.`, `كان عند جيش {0} رأي ثاني. تركوا وراهم ${C3}، والخزنة أخذتها وهي ساكتة.`],
    ['A short visit', 'زيارة قصيرة', '{0} looked at our defence, {2} to their {1}, and remembered something at home.', 'جيش {0} شاف دفاعنا، {2} مقابل {1} عندهم، وتذكّر إن عنده شغل في البيت.'],
    ['A strength of {1} was not enough', 'قوة {1} ما كفّت', 'It belonged to {0}. Ours was {2}, and ours did not have to walk here first.', 'كانت قوة جيش {0}. قوتنا كانت {2}، وما احتاجت تمشي إلى هنا.'],
    [`${C}, delivered by the enemy`, `${C3}، والتوصيل على العدو`, '{0} brought them along and did not take them home. We are keeping them safe, for good.', 'جابها جيش {0} معه وما رجّعها. محفوظة عندنا، على طول.'],
    ['Nothing left to see outside', 'ما بقى شي ينشاف برا', 'For those who slept through it: {0} came with {1}, met {2}, and went.', 'للي كان نايم: جيش {0} جا بقوة {1}، ولقى قدامه {2}، ورجع.'],
    ['Not a good week for {0}', 'أسبوع مو لصالح جيش {0}', `A strength of {1} on the way here, ${C} lighter on the way back. We have read worse news.`, `جوا بقوة {1}، ورجعوا وناقصهم ${C3}. قرينا أخبار أسوأ من هذي.`],
    ['The defence has been tried and it works', 'جرّبنا الدفاع، وشغّال', '{0} did us the favour of testing it with a strength of {1}. Ours came to {2}. No further tests are needed, thank you.', 'جيش {0} تكرّم وجرّبه بقوة {1}، ودفاعنا كان {2}. ما نحتاج تجارب زيادة، مشكورين.'],
    ['Seen coming, seen leaving', 'شفناهم جايين وشفناهم رايحين', '{0} came in plain sight, which was polite. A strength of {2} waited for their {1}, which was polite as well.', 'جيش {0} جا قدام عيوننا، وهذا ذوق منه. واستقبلناه بقوة {2} مقابل {1}، وهذا ذوق منا.'],
  ],
  /** {0} who, {1} their strength, {2} ours, {4} how many buildings they hurt. */
  lost: [
    ['This one went to {0}', 'هالمرة كانت لجيش {0}', 'Their {1} against our {2}. The paper prints it on the front page because it happened, and leaves room for a better one.', 'قوتهم {1} وقوتنا {2}. نكتبها في أول صفحة لأنها صارت، ونترك مكان لخبر أحلى.'],
    ['Beaten, not moved', 'انكسرنا وما تحركنا', '{0} came out stronger this week, {1} to our {2}. The treasury would like a heavier lid.', 'جيش {0} كان أقوى منا هالأسبوع، {1} مقابل {2}. والخزنة تبي غطا أثقل.'],
    ['Work for the hammers', 'شغل للشواكيش', 'After the visit of {0} there {4:is|are|are} {4} {4:building|buildings|buildings} to mend. Wood and stone are patient, and so are we.', 'بعد زيارة جيش {0} عندنا للتصليح {4} {4:مبنى|مباني|مبنى}. الخشب والحجر صبرهم طويل، وإحنا بعد.'],
    ['Not our best week', 'مو أحسن أسابيعنا', '{0} had {1}, we had {2}. That is the whole story, and nobody here is proud of it. The town still stands.', 'جيش {0} معه {1}، وإحنا معنا {2}. هذي القصة كلها، ومحد فرحان فيها. بس المدينة واقفة.'],
    ['The way here is known now', 'صاروا يعرفون الطريق', 'Next time it should feel longer to {0}. Towers do that, and so does a defence above {1}.', 'المرة الجاية لازم جيش {0} يحس إنه أطول. الأبراج تطوّله، ودفاع فوق {1} يطوّله أكثر.'],
    ['Lost, written down, moving on', 'خسرنا، وكتبناها، ونكمل', 'The numbers were {1} for {0} and {2} for us. The paper does not round them up.', 'الأرقام: {1} لجيش {0} و{2} لنا. الجريدة ما تجمّل الأرقام.'],
    ['Visitors with bad manners', 'ضيوف ما عندهم ذوق', '{0} came without being asked, pushed past our {2} and wiped no shoes. There will be no thank-you letter.', 'جيش {0} جا من دون عزيمة، ودخل على دفاعنا {2} وهو بنعاله. رسالة شكر ما في.'],
    ['We were fewer', 'كنا أقل', 'A defence of {2} is a fine thing until {1} stands in front of it. The {1} belonged to {0}.', 'دفاع {2} شي زين، إلى أن يوقف قدامه {1}. والـ{1} كانت عند جيش {0}.'],
    ['Repairs first, opinions later', 'نصلّح أول، وبعدين نتفلسف', '{0} went home and the town is still here. If we had to choose, it would be this way round.', 'جيش {0} رجع بيته، والمدينة باقية عندنا. ولو خيّرونا اخترنا نفس الشي.'],
  ],
  /** {0} the place, {1} what lay in its chest. */
  took: [
    ['{0} is ours', '{0} صارت لنا', `Its people keep their houses and their opinions. Only the chest has moved, with ${C1} in it.`, `أهلها باقين في بيوتهم وعلى رأيهم. بس الصندوق انتقل، وفيه ${CA}.`],
    ['The map needs new ink', 'الخريطة تبي حبر جديد', '{0} has changed colour on it. Whoever draws the maps would like a quiet week.', '{0} تغيّر لونها. واللي يرسم الخرايط يبي أسبوع هادي.'],
    ['The army went to {0} for the keys', 'الجيش راح إلى {0} يجيب المفتاح', `It got ${C1} as well. They make a pleasant noise on a long road.`, `وجاب معه ${CA}. وصوتها حلو على طريق طويل.`],
    ['One sign more on our road', 'لوحة زيادة على طريقنا', `It says {0}. We kept the spelling, and we kept ${C1}.`, `مكتوب عليها {0}. الاسم خلّيناه مثل ما هو، وخلّينا عندنا ${CA}.`],
    ['{0}: a new king and the same weather', '{0}: ملك جديد والجو نفسه', `The treasury has written down ${C1}. The hills over there have not noticed anything.`, `الخزنة سجّلت ${CA}. أما التلال هناك ما لاحظت شي.`],
    ['Further to walk, more to see', 'المشوار أطول والمنظر أكثر', 'With {0} the kingdom has grown, and so has the way from one end to the other. Good shoes are recommended.', 'مع {0} كبرت المملكة، وكبر المشوار من طرف لطرف. ننصح بنعال زينة.'],
    ['The talks about {0} are over', 'خلص الكلام عن {0}', `They were short, and the army did most of the talking. It was paid ${C1} for it.`, `كان كلام قصير، وأكثره قاله الجيش. وأجرته كانت ${CA}.`],
    ['A letter about {0}', 'رسالة عن {0}', `The first line says that it belongs to us. The rest of the letter is about ${C1}.`, `أول سطر يقول إنها صارت لنا. وباقي الرسالة عن ${CA}.`],
    ['Please say hello to {0}', 'سلّموا على {0}', `They are part of the kingdom since this week and hardly know anybody. Their ${C1} found the treasury at once.`, `من هالأسبوع صاروا منا، وما يعرفون أحد تقريبا. أما فلوسهم، ${CA}، لقت الخزنة على طول.`],
  ],
  /** {0} the place: a friend, an ally, or one kingdom with us. */
  bond: [
    ['{0} and we are on good terms', 'بيننا وبين {0} كل خير', 'It took patience and hours of study. It did not take a single spear, and the spears are a little offended.', 'أخذت صبر وساعات مذاكرة، وما أخذت ولا رمح. والرماح زعلانة شوي.'],
    ['Closer to {0} than last week', '{0} أقرب لنا من الأسبوع اللي راح', 'The road is as long as before. It only feels shorter.', 'الطريق طوله نفسه. بس صار ينحس أقصر.'],
    ['A good word has arrived in {0}', 'كلمة طيبة وصلت {0}', 'It was one of ours, and it was answered with another. The paper counts that as trade.', 'كانت كلمتنا، وردّوا عليها بأختها. وإحنا نحسبها تجارة.'],
    ['Greetings to {0}', 'سلام إلى {0}', 'They greet us, we greet them. At this rate nobody will remember who began.', 'يسلّمون علينا ونسلّم عليهم. على هالحال محد بيتذكر مين بدأ.'],
    ['No enemy in {0}', 'ما لنا عدو في {0}', 'One place less to worry about, one place more that might invite us.', 'مكان ناقص من الهم، ومكان زايد ممكن يعزمنا.'],
    ['Another cup for {0}', 'زيدوا فنجان لأهل {0}', 'They are with us now, in the way that was agreed. The coffee does not ask for details.', 'صاروا معنا، على اللي اتفقنا عليه. والقهوة ما تسأل عن التفاصيل.'],
    ['Good neighbours: {0}', 'جيران زينين: {0}', 'An envoy sits, nods and drinks what is offered. It is harder than it sounds, and it has worked.', 'السفير يجلس، ويهز راسه، ويشرب اللي ينقدّم له. أصعب مما تتوقعون، ونجحت.'],
    ['It is settled with {0}', 'اتفقنا مع {0}', 'What used to be a conversation is an agreement now. Nobody can say later that it was about the weather.', 'كانت سوالف وصارت اتفاق. محد يقول بعدين إنها كانت عن الجو.'],
    ['{0} is more than a name', '{0} ما عادت مجرد اسم', 'Until now it was a place on the map. Since this week it is somebody we know.', 'كانت مكان على الخريطة. ومن هالأسبوع صارت ناس نعرفهم.'],
  ],
  /** {0} the place the scouts have found. */
  found: [
    ['{0} exists', '{0} موجودة', 'The scouts went there and came back to say so. Until now that part of the map was a guess.', 'الكشّافة راحوا ورجعوا يأكّدون. قبلها كان هالطرف من الخريطة تخمين.'],
    ['Behind the mist: {0}', 'ورا الضباب: {0}', 'It was there the whole time and did not think of telling us.', 'كانت هناك طول الوقت، وما فكّرت تقول لنا.'],
    ['The scouts are back with a name', 'الكشّافة رجعوا ومعهم اسم', 'The name is {0}. For everything else they would like to sit down first.', 'الاسم {0}. وباقي السالفة يبون يجلسون أول.'],
    ['The world is larger by one place', 'العالم زاد مكان', 'It is called {0} and it is new, at least to us. The people there probably knew before.', 'اسمه {0}، وجديد علينا إحنا بس. أهله أكيد كانوا يدرون قبلنا.'],
    ['{0}: found, and never lost', '{0}: لقيناها، وما كانت ضايعة', 'The same goes for the scouts, who would like this to be mentioned.', 'والكشّافة نفس الشي، ويبون هالنقطة تنكتب.'],
    ['Somebody lives in {0}', 'في ناس يعيشون في {0}', 'They know as much about us as we do about them. One side will have to begin with good morning.', 'يعرفون عنا كثر ما نعرف عنهم. لازم واحد يبدأ بصباح الخير.'],
    ['One white spot less', 'بقعة بيضاء أقل', 'Where the map said nothing at all it now says {0}. It looks better already.', 'المكان الفاضي في الخريطة صار مكتوب فيه {0}. والخريطة صارت أحلى.'],
    ['Long walk, good view: {0}', 'مشوار طويل ومنظر حلو: {0}', 'That is the whole report. Scouts are people of few words and many steps.', 'هذا التقرير كامل. الكشّافة كلامهم قليل ومشيهم كثير.'],
    ['We have been to {0}', 'وصلنا {0}', 'Only to look, for now. Even looking costs a pair of shoes.', 'نشوف بس، مبدئيا. وحتى الشوف يكلّف نعال.'],
  ],
  /** {0} the building. */
  built: [
    ['Done: {0}', 'خلص الشغل: {0}', 'The hammers have stopped. Some noises are only noticed when they are gone.', 'الشواكيش سكتت. في إزعاج ما تنتبه له إلا لما يروح.'],
    ['The fence is down', 'انشال السياج', 'This is what was behind it: {0}. It looks as planned, and that cannot be said of every building.', 'وطلع وراها: {0}. مثل المخطط، وهذا ما ينقال عن كل بناء.'],
    ['New in town: {0}', 'جديد المدينة: {0}', 'Looking at it is free until further notice.', 'والفرجة ببلاش حتى إشعار ثاني.'],
    ['Stone by stone, hour by hour', 'حجر حجر، وساعة ساعة', 'And at the end of it: {0}. The builders say it was them. The hours of study say the same.', 'وفي الآخر: {0}. البنّائين يقولون إحنا. وساعات المذاكرة تقول نفس الكلام.'],
    ['Something to show to visitors', 'شي نوريه للضيوف', 'Finished this week: {0}. Visitors who have seen everything are asked to look again.', 'خلص هالأسبوع: {0}. واللي يقول شفت كل شي، يتفضل مرة ثانية.'],
    ['It stands, we have checked', 'واقف، وتأكدنا', '{0}: finished this week. The paper walked around it once and found nothing to complain about.', '{0}: خلص الشغل هالأسبوع. لفّينا حوله مرة وما لقينا شي نشتكي منه.'],
    ['The builders have run out of excuses', 'البنّائين ما بقى عندهم عذر', 'So they finished it: {0}.', 'فخلّصوا: {0}.'],
    ['One thing less on the list', 'شي أقل في القائمة', 'Crossed out this week: {0}. A list like this one never gets shorter, only different.', 'انشطب هالأسبوع: {0}. هالقائمة ما تقصر، بس تتغير.'],
    ['From a drawing to the real thing', 'من رسمة لشي ينلمس', '{0}: for a while it was only an idea. Now one can bump into it in the dark.', '{0}: كان مجرد فكرة. والآن ممكن تدقّ فيه في الظلام.'],
  ],
  /** {0} the skill, {1} the hours it took. */
  learned: [
    ['The kingdom has learned something', 'المملكة تعلمت شي', `{0}, to be exact. It takes ${H1} of study, and no shortcut has been found.`, `بالتحديد: {0}. يبي لها ${H1A} مذاكرة، وما لقينا طريق مختصر.`],
    ['Learned: {0}', 'تعلمنا: {0}', 'From now on there will be people who give advice about it. Some of them will even be asked.', 'من اليوم بيطلع لنا ناس ينصحون فيها. وبعضهم أحد بيسألهم.'],
    [`After ${H1} of study`, `بعد ${H1A} مذاكرة`, 'Somebody sat down, somebody read, and now the kingdom has it: {0}.', 'أحد جلس، وأحد قرأ، والآن صارت عندنا: {0}.'],
    ['Knowledge comes on foot', 'العلم يجي مشي', `This time it brought {0}. It needed ${H1}, and it did not take a single one off.`, `هالمرة جاب معه: {0}. أخذ ${H1A}، وما نقّص ولا وحدة.`],
    ['A new word in the valley: {0}', 'كلمة جديدة في الوادي: {0}', 'Anybody may use it. Explaining it is left to those who have studied.', 'الكل يقدر يقولها. والشرح على اللي ذاكر.'],
    ['This we can do now', 'هذي صرنا نعرفها', '{0}. A week ago the answer would have been a long silence.', '{0}. لو سألتونا الأسبوع اللي راح كان سكتنا.'],
    ['Nobody is born knowing it', 'محد ينولد وهو يعرفها', `{0}: ${H1}, and all of them were needed. The paper took notes and understood some of them.`, `{0}: ${H1A}، وكلها كانت لازمة. الجريدة كتبت ملاحظات وفهمت بعضها.`],
    ['A page has been turned', 'انقلبت صفحة', `On the new one it says {0}. The old one took ${H1} to read.`, `مكتوب في الجديدة: {0}. والقديمة أخذت ${H1A} قراءة.`],
    ['One subject is finished', 'خلصنا من درس', 'It was {0}. The next one has not been told how long this one took.', 'كان الدرس: {0}. واللي بعده ما قلنا له كم طوّل هذا.'],
  ],
  /** {0} whole hours of study, {1} on how many days, {2} the day with the most. */
  study: [
    [`${H} by lamplight`, `${HA} على ضوء السراج`, `So long the king has studied this week, on ${D1}. The lamp would like some oil.`, `هذا اللي ذاكره الملك هالأسبوع، في ${D1A}. والسراج يبي زيت.`],
    ['The king was busy', 'الملك كان مشغول', `${H} at the desk. Whoever needs him should bring a short question.`, `${HA} على المكتب. واللي يبيه يجيب معه سؤال قصير.`],
    ['Everything moves, thanks to a chair', 'كل شي ماشي، والفضل للكرسي', `The king sat on it for ${H}. As long as he sits, the kingdom walks.`, `الملك جلس عليه ${HA}. وهو جالس، المملكة تمشي.`],
    ['Quiet please, he is reading', 'هدوء، الملك يذاكر', `On ${D1} of this week, ${H} together. The wind has been informed.`, `في ${D1A} من هالأسبوع، والمجموع ${HA}. وبلّغنا الريح.`],
    ['Best day of the week: {2}', 'أحسن يوم في الأسبوع: {2}', 'No other day had more study in it. The others are asked not to take it to heart.', 'ما في يوم ثاني زاد عليه في المذاكرة. ونرجو من باقي الأيام ما تزعل.'],
    [`${H}, and we counted twice`, `${HA}، وعدّيناها مرتين`, 'The number did not change. Neither did the view from the desk.', 'الرقم ما تغيّر. ولا المنظر من المكتب تغيّر.'],
    ['Tool of the week: the pen', 'أداة الأسبوع: القلم', `It was in use for ${H}. The hammers say that this is not a competition, as one does in second place.`, `اشتغل ${HA}. والشواكيش تقول إنها مو مسابقة، وهذا كلام اللي جا ثاني.`],
    ['A week with a book in it', 'أسبوع فيه كتاب', `Days with study in them: {1}. Altogether ${H}. The book has made no comment.`, `أيام المذاكرة: {1}. والمجموع ${HA}. والكتاب ما علّق.`],
    ['The week in one number: {0}', 'الأسبوع في رقم واحد: {0}', 'Hours of study. Everything else in this paper stands on top of them.', 'ساعات مذاكرة. وكل شي ثاني في هالجريدة واقف عليها.'],
  ],
  /** A week in which the desk stood empty. {0} the number of the week. */
  rest: [
    ['A quiet week', 'أسبوع هادي', 'The paper has looked everywhere. The lake is wet and the hills are where they were.', 'دوّرنا في كل مكان. البحيرة فيها ماء، والتلال مكانها.'],
    ['We are printing anyway', 'نطبع على كل حال', 'Paper that nobody prints on ends up around a fish.', 'الورق اللي ما ينطبع عليه يلفّون فيه السمك.'],
    ['The desk has had a rest', 'المكتب ارتاح', 'So has the chair. Both will be there when they are needed.', 'والكرسي بعد. وإذا احتجناهم بنلقاهم.'],
    ['Week {0}, and the valley is still here', 'الأسبوع {0}، والوادي باقي', 'That is more than one can say of most plans.', 'وهذي ما تنقال عن كل الخطط.'],
    ['Small things first', 'الصغيرة أول', 'This week the front page belongs to them. They have waited long enough.', 'الصفحة الأولى لها هالأسبوع. انتظرت بما يكفي.'],
    ['The grass has grown', 'العشب طال', 'The paper went to have a look. We can confirm it, and we can recommend it.', 'رحنا نشوف. الخبر صحيح، وننصح بالفرجة.'],
    ['Nobody was in a hurry', 'محد كان مستعجل', 'Whoever was, did not tell us, and we are grateful.', 'واللي استعجل ما قال لنا، ونشكره.'],
    ['Front page to let', 'الصفحة الأولى للإيجار', 'News of any size is welcome, as long as it has really happened.', 'نقبل أي خبر من أي مقاس، بشرط يكون صار صدق.'],
    ['The lamp went to bed early', 'السراج نام بدري', 'A kingdom is not built every day. On the other days one looks at it.', 'المملكة ما تنبني كل يوم. في يوم تبنيها، وفي يوم تتفرج عليها.'],
  ],
  /** {0} the state beyond the sea that has tried it. */
  sea: [
    ['News with salt on it', 'خبر عليه ملح', '{0} had ideas about our water. We have sent them back, slightly wet.', '{0} كان لها رأي في بحرنا. رجّعناه لها، مبلول شوي.'],
    ['The sea was on our side', 'البحر كان معنا', '{0} would describe it differently.', '{0} عندها كلام ثاني.'],
    ['Waves, shouting, and then quiet', 'موج وصراخ وبعدها هدوء', 'It was about {0}, and it ended well for us. The gulls have gone back to their own affairs.', 'الموضوع كان مع {0}، وانتهى لصالحنا. والنوارس رجعت لشغلها.'],
  ],
  wedding: [
    ['A wedding in the royal house', 'زواج في البيت الملكي', 'The name of the day is {0}. The paper was asked for a serious face and could not find one.', 'اسم المناسبة: {0}. طلبوا منا وجه رسمي، ودوّرنا وما لقينا.'],
    ['Two houses, one table', 'بيتين وسفرة وحدة', 'It is about a wedding, and about {0}. May the table always be too small.', 'السالفة زواج، والاسم {0}. وعسى السفرة ما توسع من كثر الأحباب.'],
  ],
  born: [
    ['A new voice in the valley', 'صوت جديد في الوادي', 'The name is {0}. Opinions are expected soon, a full night of sleep somewhat later.', 'الاسم {0}. الآراء قريب، والنوم الكامل بعدين.'],
    ['The youngest reader of this paper', 'أصغر قارئ عندنا', '{0} cannot read it yet, but has already been mentioned in it. Others wait for years.', 'الاسم {0}. القراءة بعدين، بس الاسم انكتب في الجريدة. وغيره ينتظر سنين.'],
  ],
  grownup: [['Somebody has grown up', 'أحد كبر عندنا', 'It is {0}. Nobody saw it happen, although everybody was there.', 'الاسم {0}. محد شاف كيف صار، مع إن الكل كان موجود.']],
};
/** What stands beside it: an event of the week each. The values are named in gazette.js. */
export const NEWS = {
  won: [['{0} came by this week. It did not become a habit.', 'جيش {0} مر علينا هالأسبوع. وما طوّل.'], [`Found outside after the visit of {0}: ${C}. The owner has not come forward.`, `لقينا برا بعد زيارة جيش {0}: ${C3}. وصاحبها ما رجع يسأل.`], ['{0} tried it with {1}. The defence said {2}.', 'جيش {0} جرّب بقوة {1}. والدفاع رد بـ{2}.']],
  took: [['{0} belongs to the kingdom now. Letters should be addressed accordingly.', '{0} صارت من المملكة. وعلى أساسها تنكتب العناوين.'], ['Asked for the way to {0}, the army says: straight on, we have been there.', 'الطريق إلى {0}؟ اسألوا الجيش، توّه كان هناك.']],
  bond: [['Things are going well with {0}.', 'الأمور طيبة مع {0}.'], ['{0} and we have come closer, without moving a single house.', 'قربنا من {0}، من دون ما نحرّك ولا بيت.'], ['A good neighbour is worth a long wall. This week: {0}.', 'الجار الزين عن سور طويل. وهالأسبوع: {0}.']],
  found: [['The scouts have written a new name on the map: {0}.', 'الكشّافة كتبوا اسم جديد على الخريطة: {0}.'], ['Discovered: {0}. It was behind the hills, like most things.', 'اكتشفنا: {0}. كانت ورا التلال، مثل أغلب الأشياء.'], ['{0} is there. We have it from people who walked.', '{0} موجودة. والكلام من ناس راحوا مشي.']],
  built: [['Also finished: {0}.', 'وخلص بعد: {0}.'], ['Mind your step, everything is still new there: {0}.', 'شوي شوي، كل شي هناك جديد: {0}.'], ['The builders have delivered: {0}. They are looking for the next thing to be late with.', 'البنّائين سلّموا: {0}. ويدوّرون على شي ثاني يتأخرون فيه.'], ['{0}: done. The dust will need another week.', '{0}: خلص. والغبار يبي له أسبوع ثاني.']],
  learned: [['Also learned: {0}. It keeps well and takes up no room in the store.', 'وتعلمنا بعد: {0}. ما يخرب، ولا ياخذ مكان في المخزن.'], ['{0}: since this week we know how.', '{0}: من هالأسبوع نعرف كيف.'], ['Those who were asked about {0} can now answer.', 'اللي ينسأل عن {0} صار عنده جواب.']],
  sea: [['{0} met us at sea and has gone home to think.', '{0} قابلتنا في البحر، ورجعت بيتها تفكر.'], ['On the matter of {0}, the sea has spoken for us.', 'في موضوع {0}، البحر تكلم عنا.']],
  wedding: [['Congratulations are due in the royal house: {0}.', 'مبروك للبيت الملكي: {0}.']],
  born: [['Newly arrived in the royal house, with little luggage: {0}.', 'وصل للبيت الملكي من دون شنط: {0}.']],
  grownup: [['Grown up, and officially so: {0}.', 'الكبار زادوا واحد: {0}.']],
  flag: [['{0} fly our flag. It suits them.', '{0} رفعوا رايتنا. ولايقة عليهم.'], ['There is one more tent under our flag: {0}.', 'زادت خيمة تحت رايتنا: {0}.']],
  /** Requests: {0} how many of them were granted, refused, left lying. */
  grant: [['Requests granted by the king this week: {0}. Requests for more requests are being examined.', 'طلبات وافق عليها الملك هالأسبوع: {0}. وطلب زيادة الطلبات تحت الدراسة.'], ['The king said yes {0} {0:time|times|times} this week. His people keep count.', 'الملك قال تم هالأسبوع {0} {0:مرة|مرات|مرة}. وناسه يعدّون.'], ['Whoever asked this week had a good chance. Granted: {0}.', 'اللي طلب هالأسبوع حظه زين. انقبل: {0}.'], ['Requests with a happy end: {0}.', 'طلبات نهايتها سعيدة: {0}.'], ['The door of the palace was open. Granted: {0}.', 'باب القصر كان مفتوح. والموافقات: {0}.']],
  refuse: [['The king can also say no. This week: {0}.', 'الملك يعرف يقول لا بعد. هالأسبوع: {0}.'], ['Requests refused: {0}. Politely, as far as we know.', 'طلبات انرفضت: {0}. وبأدب، على حسب علمنا.']],
  late: [['Still without an answer when the ink had dried: {0} {0:request|requests|requests}.', 'جف الحبر وما جاهم رد: {0} {0:طلب|طلبات|طلب}.'], ['Requests that waited for nothing: {0}. The paper leaves a pen at the palace.', 'طلبات انتظرت على الفاضي: {0}. وتركنا قلم عند باب القصر.']],
  /** {0} the hours he had promised. */
  kept: [[`The king had promised ${H} of study and kept his word. This is how it should be, so we write it small.`, `الملك وعد يذاكر ${HA} ووفى. وهذا الطبيعي، فكتبناه بخط صغير.`], [`Promised: ${H}. Kept: all of them.`, `الوعد: ${HA}. والوفا: كلها.`]],
  broken: [[`A promise of ${H} is still looking for its hours. It happens to kings as well.`, `وعد الـ${HA} باقي يدوّر على ساعاته. تصير حتى مع الملوك.`]],
  /** {0} who has moved here. */
  family: [['Moved here this week: {0}. The neighbours have already formed an opinion.', 'ساكن جديد هالأسبوع: {0}. والجيران كوّنوا رأي خلاص.'], ['A new face in the street: {0}. Good morning.', 'وجه جديد في الحارة: {0}. صباح الخير.'], ['Of all the valleys, {0} has chosen this one. We would have done the same.', 'من بين كل الوديان، الاختيار كان وادينا: {0}. وإحنا كنا بنسوي نفس الشي.']],
  /** {0} where it came from. */
  caravan: [['A caravan from {0} was here. The camels have looked at our prices and said nothing.', 'مرت علينا قافلة من {0}. الجمال شافت أسعارنا وسكتت.'], ['Guests from {0} in the market, with bags and with stories. The bags cost money.', 'ضيوف من {0} في السوق، معهم أكياس وسوالف. الأكياس بفلوس.'], ['It smelled of {0} in the market: a caravan has come.', 'السوق صارت فيه ريحة {0}: وصلت قافلة.'], ['The caravan from {0} says that it is very nice there. Then why is it here.', 'قافلة {0} تقول بلدهم حلو. طيب ليش جايين.'], ['They have come all the way from {0} to sell us things we did not know we needed.', 'جوا من {0} إلى هنا يبيعون لنا أشياء ما كنا ندري إننا نحتاجها.']],
  /** {0} what the storm has damaged. */
  storm: [['The storm and this did not get along: {0}.', 'العاصفة ما تفاهمت مع: {0}.'], ['Somebody should have a look at this after the storm: {0}. A bucket would be a beginning.', 'لازم أحد يشوفه بعد العاصفة: {0}. والسطل بداية زينة.'], ['After the storm, a little crooked: {0}. The storm denies everything.', 'مايل شوي بعد العاصفة: {0}. والعاصفة تنكر.'], ['The storm has left us a repair: {0}.', 'العاصفة تركت لنا تصليحة: {0}.']],
  /** {0} coins from hand to hand. */
  alms: [['{0} {0:coin has|coins have|coins have} gone from the hand of the king into other hands. Nobody was asked for a receipt.', 'من يد الملك لأيدي الناس: {0} {0:عملة|عملات|عملة}. ومحد طلب وصل.'], ['Given away: {0} {0:coin|coins|coins}. The treasurer looked out of the window for a moment.', 'توزّع على الناس: {0} {0:عملة|عملات|عملة}. وأمين الخزنة لف وجهه شوي.']],
  feast: [['There was a feast for everyone. This page has a stain on it, and we are not sorry.', 'كانت في وليمة للكل. وعلى هالصفحة بقعة، ومو ندمانين.'], ['After the feast: full people, empty bowls, a slow day.', 'بعد الوليمة: ناس شبعانة وصحون فاضية ويوم بطيء.']],
  hunger: [['The bowls were not full this week. The fields should hear about it first, then the store.', 'الصحون ما كانت مليانة هالأسبوع. لازم الحقول تدري أول، وبعدها المخزن.'], ['People were hungry this week. That is no joke, so there is none here.', 'الناس جاعوا هالأسبوع. وهذي ما فيها مزح، فما مزحنا.']],
  /** {0} the goods, {1} how much, {2} for how many coins. */
  sold: [['Sold: {0}, {1} of them, for {2} {2:coin|coins|coins}. Both sides think they were cleverer.', 'انباع: {0}، الكمية {1}، بـ{2} {2:عملة|عملات|عملة}. وكل طرف يحسب إنه أشطر.'], ['Less in the store, more in the purse: {0}, {1} for {2} {2:coin|coins|coins}.', 'المخزن أخف والخزنة أثقل: {0}، {1} بـ{2} {2:عملة|عملات|عملة}.']],
  bought: [['Bought: {0}, {1} for {2} {2:coin|coins|coins}. The treasurer has asked twice whether we needed it.', 'انشرى: {0}، {1} بـ{2} {2:عملة|عملات|عملة}. وأمين الخزنة سأل مرتين إذا نحتاجه.'], ['New in the store: {0}, {1}. It cost {2} {2:coin|coins|coins} and a little pride.', 'جديد المخزن: {0}، {1}. كلّف {2} {2:عملة|عملات|عملة} وشوية كرامة.']],
  scout: [['On the way to {0}: our scouts, with bread and without a map.', 'في الطريق إلى {0}: كشّافتنا، معهم خبز وما معهم خريطة.'], ['The scouts have left for {0}. They did not say when to keep supper warm.', 'الكشّافة طلعوا إلى {0}. وما قالوا لنا متى نحط العشا.']],
  /** {0} the town, {1} the goods, {2} how much. */
  traded: [['Our traders are back from {0}. In their bags: {1}, {2}.', 'تجّارنا رجعوا من {0}. وفي الأكياس: {1}، {2}.'], ['From {0} with regards, and with goods: {1}, {2}.', 'من {0} مع السلام، ومع البضاعة: {1}، {2}.']],
  revolt: [['{0} does not want to be part of the kingdom any more. The road there stays open.', '{0} ما عادت تبي تكون من المملكة. والطريق بيننا يبقى مفتوح.']],
  truce: [['There is a truce. The spears lean against the wall and get on with each other.', 'في هدنة. الرماح مسنودة على الجدار ومتفاهمة مع بعض.']],
  waits: [['Waiting outside until the exam is over: {0}. Even enemies know what matters.', 'جيش {0} ينتظر برا إلى أن يخلص الاختبار. حتى العدو يعرف الأولويات.']],
  /** {0} soldiers. */
  returned: [['Home again: {0} {0:soldier|soldiers|soldiers}, and more pairs of dirty boots than we have doormats.', 'رجعوا: {0} {0:جندي|جنود|جندي}، والنعال كلها طين.'], ['The army is back, {0} strong. The first question was about supper.', 'الجيش رجع، وعددهم {0}. وأول سؤال أكيد عن العشا.']],
  beaten: [['It did not go well at {0}. The paper has no joke about it.', 'الأمور ما مشت زين عند {0}. وما عندنا مزحة عن هالموضوع.']],
  grown: [['{0} has grown. Its people say it was about time.', '{0} كبرت. ونقول لأهلها: تستاهلون.'], ['More roofs in {0} than before.', 'صار في {0} سقوف أكثر من قبل.']],
};
/** One request that the king has granted, by what it was about. */
export const GRANTED = {
  bread: ['Three families who were late for the harvest have bread again. They promise to be early next time.', 'ثلاث عائلات فاتهم الحصاد صار عندهم خبز. ويوعدون المرة الجاية يبكّرون.'],
  wedding: ['The son of the baker and the daughter of the potter have had a present from the king. It was not a pot.', 'ولد الخباز وبنت الفخاري وصلتهم هدية من الملك. وما كانت جرّة.'],
  roof: ['A roof that had left with the wind is being replaced. This one is asked to stay.', 'سقف راح مع الريح، والملك عطاهم بداله. ونرجو من الجديد يبقى.'],
  teacher: ['The children who asked for the names of the stars are getting a teacher. The stars have been told to sit still.', 'الأطفال اللي سألوا عن أسماء النجوم بيجيهم معلم. وعلى النجوم تجلس بهدوء.'],
  tools: ['The carpenters no longer have to share one saw. They are not used to it yet.', 'النجارين ما عادوا يتشاركون منشار واحد. ولازم لهم وقت يتعودون.'],
  guards: ['Two watchmen stand at the well at night. The well has never felt so important.', 'حارسين واقفين عند البئر بالليل. والبئر أول مرة يحس بأهميته.'],
  healer: ['The lower street has got help against the fever. Soup is also recommended.', 'الشارع اللي تحت وصلته المساعدة ضد الحمى. والشوربة تنفع بعد.'],
  dispute: ['Two brothers and one field: the king has bought the strip between them. It is a small strip and a large peace.', 'أخوين وحقل واحد: الملك اشترى الشريط اللي بينهم. الشريط صغير والراحة كبيرة.'],
  poet: ['The poet at the gate has been paid. Whether for beginning or for stopping, he did not say.', 'الشاعر اللي عند البوابة استلم صرّته. على إنه يبدأ أو يسكت، ما وضّح.'],
  guests: ['Two travellers may stay. Their shoes would not have gone any further.', 'المسافرين الاثنين باقين عندنا. ونعالهم أصلا ما كانت بتكمل.'],
  festival: ['The lanterns that the girls had hung up already are now official.', 'الفوانيس اللي علقوها البنات قبل الموافقة، صارت رسمية.'],
  orphans: ['Four children who had one blanket are now looked after. Some news needs no joke.', 'أربعة أطفال كان عندهم بطانية وحدة، والآن في من يهتم فيهم. وفي أخبار ما تحتاج مزح.'],
  road: ['There is stone for the road. The carts are looking forward to being pulled and not dug out.', 'وصل الحجر للطريق. والعربات مستانسة إنها بتنسحب، مو تنحفر.'],
  cloth: ['Three bales of cloth against the cold have been handed over. The cold has not been consulted.', 'ثلاث لفّات قماش ضد البرد تسلّمت. والبرد ما أخذنا رأيه.'],
  lamp: ['The students have oil for their lamps. The moon may take the night off.', 'صار عند الطلاب زيت للسراج. والقمر يقدر ياخذ إجازة.'],
  books: ['The children, who knew their only book by heart, have got a second one. They would like to know how it ends.', 'الأطفال حافظين كتابهم الوحيد، وجاهم كتاب ثاني. ويبون يعرفون كيف يخلص.'],
};
/** Things that are there, or are not: [when there are some, when there are none]. {0} how many. */
export const YARD = {
  hen: [['Hens in the kingdom: {0}. Each of them believes that she is in charge.', 'دجاج المملكة: {0}. وكل وحدة تحسب نفسها المسؤولة.'], ['There is no hen in the kingdom. The mornings are quiet, and so are the frying pans.', 'ما في ولا دجاجة في المملكة. الصبح هادي، والمقلاة بعد.']],
  cock: [['Roosters: {0}. Complaints about the hour should be addressed to the sun.', 'الديوك: {0}. واللي عنده شكوى على الوقت يكلم الشمس.'], ['Wanted: a rooster. Until then everybody wakes up when they like.', 'مطلوب ديك. وإلى أن يجي، كل واحد يصحى على كيفه.']],
  water: [['Ducks and geese: {0}. They walk in a row, which the army has noticed.', 'البط والوز: {0}. يمشون صف واحد، والجيش لاحظ.'], ['The lake has room for ducks. So far nobody has brought any.', 'البحيرة فيها مكان للبط. بس محد جاب.']],
  sheep: [['Sheep: {0}. Counting them took longer than expected, the paper fell asleep.', 'الغنم: {0}. العدّ طوّل، لأن اللي يعدّ نام.'], ['No sheep in the kingdom. Whoever cannot sleep has to count something else.', 'ما في غنم في المملكة. واللي ما يجيه نوم يعدّ شي ثاني.']],
  goat: [['Goats: {0}. Missing since they arrived: nothing that can be proved.', 'الماعز: {0}. إذا ضاع عليكم شي ينأكل، ما نتهم أحد.'], ['There is no goat here. The washing hangs in safety.', 'ما في ماعز هنا. والغسيل على الحبل بأمان.']],
  cow: [['Cattle: {0}. They were given this paper to try and found it a little dry.', 'الأبقار: {0}. عطيناهم الجريدة يذوقونها، وطلعت ناشفة شوي.'], ['The kingdom has no cow. The grass is taking advantage of it.', 'ما في بقر في المملكة. والعشب مستغل الوضع.']],
  donkey: [['Donkeys: {0}. They know every way here, and which ones they do not like.', 'الحمير: {0}. يعرفون كل الطرق، ويعرفون أي طريق ما يعجبهم.'], ['No donkey in the kingdom. Everything heavy is carried by people with opinions.', 'ما في حمار في المملكة. وكل شي ثقيل يشيلونه ناس تتذمر.']],
  horse: [['Horses: {0}. They are the only ones here who sleep standing up on purpose.', 'الخيول: {0}. الوحيدين هنا اللي ينامون واقفين برضاهم.'], ['There is no horse here. For the time being the kingdom moves at the speed of shoes.', 'ما في خيل هنا. وحاليا سرعة المملكة سرعة نعالها.']],
  cat: [['Cats: {0}. They have not asked for a mention, and they expected one.', 'القطط: {0}. ما طلبوا ذكرهم في الجريدة، بس كانوا متوقعين.'], ['The kingdom has no cat. The mice have not written to us, which is suspicious.', 'ما في قطة في المملكة. والفيران ساكتة، وهذا يخوّف.']],
};
/** The same with what stands in town. {0} how many; in the market {1} vegetables cost one coin. */
export const TOWNSIDE = {
  market: [['In the market: onions, like all vegetables, {1} for a coin. Crying is included.', 'في السوق: البصل، مثل باقي الخضار، {1} بعملة. والدموع ببلاش.'], ['There is no market, so the price of onions is whatever the neighbour says.', 'ما في سوق، فسعر البصل على مزاج الجار.']],
  well: [['Wells and fountains: {0}. All other news is passed on there, faster than here.', 'الآبار والنوافير: {0}. وباقي الأخبار توصل هناك قبل ما نكتبها.'], ['There is no well in town. The way to the lake is good for the legs.', 'ما في بئر في المدينة. والمشي للبحيرة رياضة.']],
  field: [['Wheat fields: {0}. The wheat stands there and does its work without a meeting.', 'حقول القمح: {0}. القمح واقف ويسوي شغله من دون اجتماعات.'], ['There is no wheat field. The birds have nothing to be chased away from.', 'ما في حقل قمح. والطيور ما لقت شي تنطرد منه.']],
  mill: [['Mills with an oven: {0}. The way there can be found with closed eyes and an open nose.', 'الطواحين بأفرانها: {0}. توصلها وأنت مغمّض، على الريحة.'], ['There is no mill. Bread is a rumour from other towns.', 'ما في طاحونة. والخبز الحار عندنا مجرد إشاعة.']],
  store: [['Storehouses: {0}. Whatever cannot be found is probably in the back.', 'المخازن: {0}. واللي ما تلقونه أكيد في آخر المخزن.'], ['There is no storehouse. Things lie where they were put down, and that is a system too.', 'ما في مخزن. كل شي مكان ما انحط، وهذا نظام بعد.']],
  forge: [['Smithies: {0}. If you hear nothing there, it is lunchtime.', 'ورش الحدادة: {0}. إذا ما سمعت صوت، يعني وقت الغدا.'], ['There is no smithy. The blunt knives are glad of it.', 'ما في ورشة حدادة. والسكاكين اللي ما تقطع مرتاحة.']],
  tower: [['Watchtowers: {0}. The view is excellent, the stairs are not.', 'الأبراج: {0}. المنظر فوق ممتاز، والدرج مو مثله.'], ['There is no tower. Whoever wants to see far has to climb a tree.', 'ما في برج. واللي يبي يشوف بعيد يطلع شجرة.']],
  wisdom: [['Houses of Wisdom: {0}. Whispering is allowed, being right is not enough.', 'بيوت الحكمة: {0}. الهمس مسموح، وكلمة أنا أدري ما تكفي.'], ['There is no House of Wisdom. Questions are being collected in the meantime.', 'ما في بيت حكمة. ونجمّع الأسئلة إلى أن ينبني.']],
  lantern: [['Lanterns: {0}. The moths speak of a golden age.', 'الفوانيس: {0}. والفراشات تقول هذا أحلى زمن.'], ['There are no lanterns. At night people greet each other to be on the safe side.', 'ما في فوانيس. وبالليل الكل يسلّم على الكل احتياط.']],
};
/** From the paper itself. {0} the number of this issue. */
export const DESK = [
  ['This is issue {0}. The paper thanks everybody who does things worth writing about.', 'هذا العدد رقم {0}. ونشكر كل من يسوي شي يستاهل ينكتب.'],
  ['Corrections: none that we know of. That is not the same as none.', 'تصحيحات: ما نعرف عن شي. وهذا ما يعني إنه ما في.'],
  ['The paper is looking for a second pair of eyes. The first pair is on the crossword.', 'الجريدة تدوّر على عين ثانية. الأولى مشغولة بالكلمات المتقاطعة.'],
  ['Letters to the editor are read, and some of them twice, because of the handwriting.', 'رسايل القرّاء نقراها كلها. وبعضها مرتين، بسبب الخط.'],
  ['After reading, this paper can be used to wrap bread, but only the back.', 'بعد القراءة تقدرون تلفّون فيها الخبز. بس من الخلف.'],
  ['This corner was left free for good news that came too late. It may have next week\'s.', 'هالزاوية خلّيناها لخبر حلو تأخر. وإذا ما لحق، الأسبوع الجاي.'],
  ['The next issue comes in seven days. The paper has asked for eight and was refused.', 'العدد الجاي بعد سبع أيام. طلبنا ثمانية ورفضوا.'],
  ['Advice of the week: the third cup of coffee is usually the one too many.', 'نصيحة الأسبوع: الفنجان الثالث غالبا هو الزايد.'],
  ['Everything in this paper has happened. The rest is commentary.', 'كل اللي في الجريدة صار صدق. والباقي تعليق منا.'],
];
/** {0} somebody, {1} the trade, {2} days in the kingdom. */
export const FOLKS = {
  any: [
    [`Face of the week: {0}, {1}, here for ${D2}. Chosen for no reason, but we stand by it.`, `وجه الأسبوع: {0}، {1}، والمدة عندنا ${D2A}. اختيار من دون سبب، بس متمسكين فيه.`],
    ['The paper would like to thank {0}, {1}. It does not need a reason.', 'الجريدة تشكر {0}، {1}. وما يحتاج سبب.'],
    [`${D2} in this valley, and high time for a line in the paper: {0}, {1}. This is the line.`, `{0}، {1}: ${D2A} في الوادي، وحان وقت سطر في الجريدة. وهذا هو السطر.`],
    ['If you meet {0}, {1}, say hello. That is all, it is a small town.', 'إذا قابلتوا {0}، {1}، سلّموا. هذا كل شي، المدينة صغيرة.'],
    [`Known to everybody, and now in print as well: {0}, {1}, ${D2} with us.`, `الكل يعرف الاسم، والآن صار مطبوع: {0}، {1}، ${D2A} معنا.`],
    ['Every town needs somebody like {0}. Ours is lucky, we have one. Trade: {1}.', 'كل مدينة تحتاج أحد مثل {0}. وإحنا محظوظين، عندنا. المهنة: {1}.'],
    [`{0}, {1}, has been here for ${D2}. We have no complaint on file, in either direction.`, `{0}، {1}، في المملكة من ${D2A}. وما عندنا أي شكوى، لا منا ولا علينا.`],
    ['Our question of the week goes to {0}, {1}: how are you. The answer may be long.', 'سؤال الأسبوع إلى {0}، {1}: كيف الحال. وخذوا راحتكم في الجواب.'],
    [`We asked the calendar about {0}, {1}. It says ${D2} with us and nothing else, calendars are discreet.`, `سألنا التقويم عن {0}، {1}. قال ${D2A} عندنا وسكت. التقويم يحفظ السر.`],
  ],
  /** Moved here in this very week. */
  new: [['New in the valley: {0}, {1}. Please do not explain everything on the first day.', 'جديد في الوادي: {0}، {1}. لا تشرحون كل شي من أول يوم.'], ['{0}, {1}, does not know yet who takes the last bread here. Say nothing.', '{0}، {1}: أيام أولى عندنا. ولا تقولون مين ياكل آخر خبزة.'], ['Welcome to {0}, {1}. The hill gets easier after the first month.', 'حياك الله في وادينا: {0}، {1}. والتل يصير أسهل بعد أول شهر.']],
  /** A soldier with a star or more. {2} the stars. */
  star: [['{0}, {1}, wears {2} {2:star|stars|stars}. They are not for decoration, although they do shine.', '{0}، {1}، على الكتف {2} {2:نجمة|نجوم|نجمة}. مو زينة، مع إنها تلمع.'], ['Has seen more than is told at supper: {0}, {1}. Stars: {2}.', 'شاف أكثر من اللي ينحكى على العشا: {0}، {1}. النجوم: {2}.']],
  /** Without a bed. */
  bed: [['{0}, {1}, has no bed of their own yet. The stars are a fine roof, but nobody has ever repaired them.', '{0}، {1}: إلى الآن من دون سرير. النجوم سقف حلو، بس ما يمنع المطر.']],
};
/** {0} clear days, {1} grey ones, {2} wet ones; for a single kind of sky {0} its days. */
export const SKY = {
  any: [
    ['The sky of the week: clear {0}, grey {1}, wet {2}. It adds up to seven, we have checked.', 'سما الأسبوع: صحو {0}، غيم {1}، مطر وأخواته {2}. المجموع سبعة، وتأكدنا.'],
    ['Weather: {0} clear, {1} grey, {2} wet. The laundry was informed too late, as always.', 'الجو: {0} صحو، {1} غيم، {2} مطر. والغسيل آخر من يعلم، مثل كل مرة.'],
    ['Clear days {0}, grey days {1}, wet days {2}. For complaints, please look up.', 'أيام الصحو {0}، والغيم {1}، والمطر {2}. وللشكاوي، ارفع راسك.'],
    ['There was weather on all seven days: {0} clear, {1} grey, {2} wet.', 'كان في جو كل السبع أيام: {0} صحو، {1} غيم، {2} مطر.'],
    ['For the farmers {2} wet, for the walkers {0} clear, for the poets {1} grey.', 'للمزارعين {2} مطر، وللي يحب المشي {0} صحو، وللشعراء {1} غيم.'],
    ['Weather report: {0} clear, {1} grey, {2} wet. Next week there will be some as well.', 'النشرة: {0} صحو، {1} غيم، {2} مطر. والأسبوع الجاي بيكون في جو بعد.'],
    ['The hat was right on {0} days, the coat on {2}, and on {1} nobody could say.', 'من أيام الأسبوع: القبعة صح في {0}، والمعطف في {2}، والباقي {1} محد عرف وش يلبس.'],
    ['Clear {0}, grey {1}, wet {2}. The old people say it used to be more.', 'صحو {0}، غيم {1}، مطر {2}. والكبار يقولون زمان كان أكثر.'],
    ['The week above us: {0} clear, {1} grey, {2} wet. Below it we did what we could.', 'الأسبوع من فوق: {0} صحو، {1} غيم، {2} مطر. ومن تحت سوينا اللي نقدر عليه.'],
  ],
  rain: [['Rain on {0} {0:day|days|days}. The frogs give it full marks.', 'مطر في {0} {0:يوم|أيام|يوم}. والضفادع عطته العلامة الكاملة.'], ['It rained on {0} {0:day|days|days}. The river has put on weight.', 'نزل المطر {0} {0:يوم|أيام|يوم}. والنهر زاد وزنه.'], ['{0} {0:day|days|days} of rain. Umbrellas have not been invented here, but people are thinking about it.', '{0} {0:يوم|أيام|يوم} مطر. والمظلة ما اخترعناها بعد، بس نفكر.']],
  /** It rained, and {1} huts have a roof of straw. */
  leak: [['Rain on {0} {0:day|days|days}, and huts with a simple roof: {1}. The bucket is a piece of furniture there.', 'مطر في {0} {0:يوم|أيام|يوم}، والأكواخ بسقف بسيط: {1}. والسطل هناك من الأثاث.'], ['It rained on {0} {0:day|days|days}. In {1} {1:hut|huts|huts} it was heard more clearly than elsewhere.', 'المطر نزل {0} {0:يوم|أيام|يوم}. وعدد الأكواخ {1}، وأهلها سمعوه أوضح من غيرهم.']],
  storm: [['A storm on {0} {0:day|days|days}. The wind has moved a few things and has not put them back.', 'عاصفة في {0} {0:يوم|أيام|يوم}. الريح حرّكت أشياء وما رجّعتها مكانها.'], ['Stormy {0} {0:day|days|days}. Hats found on the roofs can be collected there.', 'العاصفة {0} {0:يوم|أيام|يوم}. واللي طارت قبعته يدوّرها فوق السطوح.']],
  snow: [['Snow on {0} {0:day|days|days}. The hill looks as if somebody had tidied it up.', 'ثلج في {0} {0:يوم|أيام|يوم}. والتل شكله كأن أحد رتّبه.'], ['It snowed on {0} {0:day|days|days}. The children are for it, the shovels against.', 'نزل الثلج {0} {0:يوم|أيام|يوم}. الأطفال مع، والمجارف ضد.']],
  fog: [['Fog on {0} {0:day|days|days}. We believe that everything was still there.', 'ضباب في {0} {0:يوم|أيام|يوم}. ونظن إن كل شي كان مكانه.'], ['{0} {0:day|days|days} of fog. The view was very close.', '{0} {0:يوم|أيام|يوم} ضباب. والمنظر كان قريب مرة.']],
  heat: [['Heat on {0} {0:day|days|days}. The shade was full by noon.', 'حر في {0} {0:يوم|أيام|يوم}. والظل محجوز من الظهر.'], ['{0} {0:day|days|days} of heat. Whoever moved had a reason.', '{0} {0:يوم|أيام|يوم} حر. واللي تحرك كان عنده سبب.']],
};
/** The sums at the bottom of the page. */
export const SUMS = { study: ['Studied', 'المذاكرة'], coins: ['Coins for it', 'عملات المذاكرة'], work: ['Brought by the people', 'جابوها الناس'], built: ['Finished buildings', 'مباني خلصت'], learned: ['Things learned', 'أشياء تعلمناها'], family: ['New people', 'ناس جدد'], won: ['Attacks beaten back', 'هجمات انكسرت'], lost: ['Attacks lost', 'هجمات خسرناها'] };
export const PAPER = { name: ['The Gazette', 'الجريدة'], issue: ['Issue {0}', 'العدد {0}'], small: ['Also this week', 'وبعد هالأسبوع'], people: ['People', 'ناس'], weather: ['Weather', 'الجو'], sums: ['In numbers', 'بالأرقام'] };

/** Every line under a key of its own: 'gz.won.3' is the headline, 'gz.won.3b' what stands under it, 'gz.hen.0' a thing that is there, 'gz.hen.1' the same when it is not. */
export const GAZETTEWORDS = {};
const lay = (k, l) => l.forEach((x, i) => { GAZETTEWORDS[`gz.${k}.${i}`] = [x[0], x[1]]; if (x.length > 2) GAZETTEWORDS[`gz.${k}.${i}b`] = [x[2], x[3]]; });
for (const [k, l] of Object.entries(FRONT)) lay(k, l); for (const [k, l] of Object.entries(NEWS)) lay('s_' + k, l); for (const [k, x] of Object.entries(GRANTED)) lay('ask_' + k, [x]); for (const [k, l] of Object.entries({ ...YARD, ...TOWNSIDE })) lay(k, l); lay('desk', DESK); for (const [k, l] of Object.entries(FOLKS)) lay('p_' + k, l); for (const [k, l] of Object.entries(SKY)) lay('w_' + k, l); for (const [k, x] of Object.entries({ ...SUMS, ...PAPER })) GAZETTEWORDS['gz.' + k] = x;

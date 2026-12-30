// The new sea in words: the harbour, the order of battle, provisions, and what a battle report says.
export const TIDEWORDS = {
  skipIt: ['Skip', 'تخطّى'], seaView: ['See the battle', 'شوف المعركة'],
  c_oldport: ['Your old landing place now serves as a small harbour.', 'مرساك القديم صار ميناء صغير لسفنك.'],
  c_shorebare: ['{0} came ashore, and no ship of yours could stop them.', 'نزلوا رجال {0} على ساحلك، وما طلعت لهم ولا سفينة.'],
  c_calm: ['The wind dropped on the way to {0}. The voyage takes longer, and part of the cargo went for bread.', 'وقف الهوا بدرب {0}. الرحلة بتطول، وراح جزء من ربحها على الأكل.'],
  c_calmspare: ['The wind dropped on the way to {0}, but the extra supplies were enough.', 'وقف الهوا بدرب {0}، بس الزاد الزيادة كفّاهم.'],
  c_theirfleet: ['{0} has launched new warships.', '{0} نزّلت سفن حربية جديدة.'], c_theirport: ['{0} has opened another harbour.', '{0} فتحت ميناء ثاني.'],
  // the harbour
  havenT: ['Harbour', 'الميناء'], havenNo: ['No harbour yet', 'ما عندك ميناء'], havenNoD: ['Anyone can land on your shore, and your large ships cannot leave the beach.', 'أي أحد يقدر ينزل على ساحلك، وسفنك الكبيرة ما تقدر تطلع.'],
  havenOld: ['Old landing place', 'مرسى قديم'], havenL: ['Level {0}', 'مستوى {0}'], havenBuild: ['Build a harbour', 'ابنِ ميناء'], havenUp: ['See the harbour', 'شوف الميناء'],
  havenRoom: ['Room for {0} more large {0:ship|ships|ships}', 'تتسع زيادة: {0} {0:سفينة|سفن|سفينة}'], havenTow: ['{0} {0:tower|towers|towers} with burning arrows', '{0} {0:برج|أبراج|برج} بسهام نار'],
  shutN: ['Large ships need a harbour to leave from.', 'السفن الكبيرة ما تطلع إلا من ميناء.'],
  // provisions
  provT: ['For the way', 'زاد الطريق'], wagesN: ['Wages', 'الأجرة'], foodN2: ['Food', 'الأكل'], waterN2: ['Water skins', 'قرب الماء'], needHave: ['{0} of your {1}', '{0} من {1} عندك'],
  spareN: ['Take extra', 'خذ زيادة'], spareW: ['One way in four meets a calm or a storm. With extra supplies you lose nothing.', 'رحلة من كل أربع يوقف هواها أو تجيها عاصفة. مع الزيادة ما تخسر شي.'], spareR: ['One caravan in four is held up by a sandstorm. With extra supplies you lose little time.', 'قافلة من كل أربع توقفها عاصفة رمل. مع الزيادة ما تتأخر كثير.'],
  l_kcoins: ['You need {1} coins and have {0}.', 'تحتاج {1} عملة، وعندك {0}.'], l_kfood: ['They need {1} meals for the way and you have {0}.', 'يحتاجون {1} وجبة للطريق، وعندك {0}.'], l_kwater: ['They need {1} skins of water and you have {0}. They fill while you study.', 'يحتاجون {1} قربة ماء، وعندك {0}. تنملي وأنت تذاكر.'],
  sendCaravan: ['Send a caravan', 'أرسل قافلة'], caravanTo: ['Caravan to {0}', 'قافلة إلى {0}'], howMuch: ['How much', 'الكمية'], goodsPrice: ['Goods', 'البضاعة'], camelsN: ['{0} {0:camel|camels|camels}', '{0} {0:جمل|جمال|جمل}'], sendOffC: ['Send it', 'أرسلها'], allCosts: ['Cost of everything', 'تكلفة كل شي'],
  // the order of battle
  formsT: ['Orders of battle at sea', 'خطط القتال بالبحر'], formsD: ['Each order beats some and loses to others. You learn them by studying, one at a time.', 'كل خطة تغلب خطط وتخسر من غيرها. تتعلّمها بالمذاكرة، وحدة وحدة.'],
  formNow: ['When somebody comes to your shore', 'لو أحد هجم على ساحلك'], formGo: ['Order of battle', 'خطة القتال'], overN: ['Beats {0}', 'تغلب {0}'], underN: ['Loses to {0}', 'تخسر من {0}'], needsN2: ['Needs {0}', 'تحتاج {0}'],
  learnF: ['Learn', 'تعلّمها'], learnsF: ['{0} left', 'باقي {0}'], usedF: ['In use', 'المستخدمة'], useF: ['Use it', 'استخدمها'], theirWay: ['{0} usually fights in: {1}', '{0} غالباً تقاتل بـ: {1}'], goodAgainst: ['A good answer to {0}', 'جواب زين لـ{0}'], orW: [' or ', ' أو '], comW: [', ', '، '], practiceN: ['Practised {0} of 3', 'تدريب {0} من 3'],
  waitLesson: ['Another lesson is running.', 'فيه درس ثاني شغّال.'],
  seaforms: ['Battle orders', 'الخطط'],
  // strange sails
  sailsNone: ['Your ships cannot row out without a harbour. Only your walls and men can stop them.', 'سفنك ما تطلع بدون ميناء. ما يوقفهم إلا أسوارك ورجالك.'], sailsHave: ['Your ships will row out to meet them, order: {0}.', 'سفنك بتطلع لهم بخطة: {0}.'], sailsFew: ['You have no large ship at home.', 'ما عندك سفينة كبيرة بالميناء.'], atSeaN: ['Your ships', 'سفنك'], onShoreN: ['Your shore', 'ساحلك'],
  // after the battle
  byArrows: ['Arrows', 'السهام'], byClash: ['Ramming', 'الصدام'], byBoard: ['On deck', 'على السطح'], stagesT: ['How it went', 'كيف صارت'], yourPlan: ['Your order', 'خطتك'], theirPlan: ['Their order', 'خطتهم'], yourShips: ['Your ships', 'سفنك'], theirShips: ['Their ships', 'سفنهم'], sunkN: ['{0} sunk', 'غرقت {0} {0:سفينة|سفن|سفينة}'], takenS: ['{0} taken', 'أسرنا {0} {0:سفينة|سفن|سفينة}'], allFloat: ['None sunk', 'ما غرقت ولا وحدة'],
  prizeN: ['A captured ship now sails under your flag: {0}', 'سفينة مأسورة صارت تحت علمك: {0}'], soldN2: ['Other captured ships sold', 'سفن مأسورة انباعت'], stayedN: ['{0} of your {0:men|men|men} fell', 'فقدنا {0} {0:رجل|رجال|رجل}'],
  noharbour: ['You have no harbour, so your ships could not row out to them.', 'ما عندك ميناء، فسفنك ما قدرت تطلع لهم.'], noships: ['No large ship was at home to meet them.', 'ما كان عندك سفينة كبيرة بالميناء تطلع لهم.'], beachWon: ['Then they landed, and your men threw them back.', 'بعدها نزلوا على الساحل، ورجالك ردّوهم.'], beachLost: ['Then they landed and reached your stores.', 'بعدها نزلوا على الساحل ووصلوا لمخازنك.'], beachOnly: ['They landed, and your men threw them back.', 'نزلوا على الساحل، ورجالك ردّوهم.'], beachGone: ['They landed and reached your stores.', 'نزلوا على الساحل ووصلوا لمخازنك.'],
  tipHaven: ['Build a harbour, and your ships can meet them at sea.', 'ابنِ ميناء، وتطلع سفنك لهم بالبحر.'], tipForm: ['Learn “{0}”. It beats the order they used.', 'تعلّم «{0}»، تغلب الخطة اللي استخدموها.'], tipUse: ['Next time use “{0}”. You know it, and it beats their order.', 'المرة الجاية استخدم «{0}»، تعرفها وتغلب خطتهم.'], tipArch: ['Train archers. On a warship they shoot burning arrows.', 'درّب رماة. على السفينة سهامهم نار.'], tipShips: ['Build another warship, or strengthen the ones you have.', 'ابنِ سفينة حربية ثانية، أو قوّ اللي عندك.'],
  tierN: ['Growth {0} of 4', 'تطوّرها {0} من 4'], portsN: ['{0} {0:harbour|harbours|harbours}', '{0} {0:ميناء|موانئ|ميناء}'],
  a_sealine: ['Their usual order beats yours.', 'خطتهم المعتادة تغلب خطتك.'],
};

// Everything the books say, in English and in Arabic. Nothing here is invented: each line is only used when the numbers carry it.
import { dice } from './paint.js';
import { DAY } from './tally.js';

const pad = n => String(n).padStart(2, '0');
const cap = s => s[0].toUpperCase() + s.slice(1);
const list = (l, and) => l.length < 2 ? l.join('') : l.slice(0, -1).join(and === 'و' ? '، ' : ', ') + (and === 'و' ? ' و' : ` ${and} `) + l[l.length - 1];

export function words(lang) {
  const ar = lang === 'ar', loc = ar ? 'ar-AE-u-nu-latn-ca-gregory' : 'en-GB', f = o => { const d = new Intl.DateTimeFormat(loc, o); return x => d.format(x); };
  const weekday = f({ weekday: 'long' }), wd = f({ weekday: 'short' }), monthName = f({ month: 'long' }), dayMonth = f({ day: 'numeric', month: 'long' }), full = f({ weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
  const num = n => Math.round(n).toLocaleString('en-US');
  const time = t => { const d = new Date(t); return `${pad(d.getHours())}:${pad(d.getMinutes())}`; };
  const hour = h => `${pad((h + 24) % 24)}:00`;

  /** 7h 12m */
  const dur = s => { const m = Math.round(s / 60), h = Math.floor(m / 60), r = m % 60; return ar ? (h && r ? `${h}\u00a0س\u00a0${r}\u00a0د` : h ? `${h}\u00a0س` : `${r}\u00a0د`) : (h && r ? `${h}h\u00a0${r}m` : h ? `${h}h` : `${r}m`); };
  // Arabic counts its things in four ways
  const arab = (n, one, two, few, many) => n === 1 ? one : n === 2 ? two : n % 100 >= 3 && n % 100 <= 10 ? `${num(n)} ${few}` : `${num(n)} ${many}`;
  const en = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
  const small = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve'];
  const say = n => n < small.length ? small[n] : num(n);
  const hours = n => ar ? arab(n, 'ساعة واحدة', 'ساعتان', 'ساعات', 'ساعة') : en(n, 'hour', 'hours');
  const minutes = n => ar ? arab(n, 'دقيقة واحدة', 'دقيقتان', 'دقائق', 'دقيقة') : en(n, 'minute', 'minutes');
  /** seven hours and 12 minutes. The Arabic is the form that stands after a verb or a preposition. */
  const long = s => {
    const m = Math.round(s / 60), h = Math.floor(m / 60), r = m % 60;
    if (!ar) return h && r ? `${en(h, 'hour', 'hours')} and ${en(r, 'minute', 'minutes')}` : h ? en(h, 'hour', 'hours') : en(r, 'minute', 'minutes');
    const H = arab(h, 'ساعة', 'ساعتين', 'ساعات', 'ساعة'), M = arab(r, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة');
    return h && r ? `${H} و${M}` : h ? H : M;
  };
  const sittings = n => ar ? arab(n, 'جلسة واحدة', 'جلستين', 'جلسات', 'جلسة') : `${say(n)} ${n === 1 ? 'sitting' : 'sittings'}`;
  const times = n => ar ? arab(n, 'مرة واحدة', 'مرتين', 'مرات', 'مرة') : n === 1 ? 'once' : n === 2 ? 'twice' : `${say(n)} times`;
  const cups = n => ar ? arab(n, 'كوب واحد', 'كوبان', 'أكواب', 'كوبًا') : `${say(n)} ${n === 1 ? 'cup' : 'cups'}`;
  const cupsGen = n => ar ? arab(n, 'كوب واحد', 'كوبين', 'أكواب', 'كوبًا') : cups(n);
  const lectures = n => ar ? arab(n, 'محاضرة واحدة', 'محاضرتان', 'محاضرات', 'محاضرة') : `${say(n)} ${n === 1 ? 'lecture' : 'lectures'}`;
  const slides = n => ar ? arab(n, 'سلايد واحد', 'سلايدان', 'سلايدات', 'سلايد') : en(n, 'slide', 'slides');
  const days = n => ar ? arab(n, 'يوم واحد', 'يومان', 'أيام', 'يومًا') : `${say(n)} ${n === 1 ? 'day' : 'days'}`;
  const stops = n => ar ? arab(n, 'وقفة واحدة', 'وقفتين', 'وقفات', 'وقفة') : `${say(n)} ${n === 1 ? 'stop' : 'stops'}`;
  const pct = x => ar ? `${Math.round(x * 100)}٪` : `${Math.round(x * 100)}%`;
  const range = (a, b) => { const z = new Date(+b - 1), same = a.getMonth() === z.getMonth(); return a.getDate() === z.getDate() && same ? dayMonth(a) : same ? (ar ? `${a.getDate()} – ${z.getDate()} ${monthName(a)}` : `${a.getDate()} – ${z.getDate()} ${monthName(a)}`) : `${dayMonth(a)} – ${dayMonth(z)}`; };

  const roman = ['', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII', 'XIII', 'XIV', 'XV', 'XVI', 'XVII', 'XVIII', 'XIX', 'XX', 'XXI', 'XXII', 'XXIII', 'XXIV', 'XXV'];
  const chapterNo = n => ar ? ['', 'الفصل الأول', 'الفصل الثاني', 'الفصل الثالث', 'الفصل الرابع', 'الفصل الخامس', 'الفصل السادس'][n] : ['', 'Chapter One', 'Chapter Two', 'Chapter Three', 'Chapter Four', 'Chapter Five', 'Chapter Six'][n];
  const volumeNo = n => ar ? `المجلد ${['', 'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر'][n] || num(n)}` : `Volume ${roman[n] || n}`;

  const why = { water: ['Water', 'الماء'], coffee: ['Coffee or tea', 'القهوة أو الشاي'], food: ['Food', 'الأكل'], bathroom: ['Bathroom', 'الحمّام'], prayer: ['Prayer', 'الصلاة'], messages: ['Messages', 'الرسائل'], scrolling: ['Scrolling', 'التصفح'], call: ['A call', 'مكالمة'], people: ['People', 'الناس'], stretch: ['Stretching', 'تمديد الجسم'], thinking: ['Lost in thought', 'السرحان'], nap: ['A nap', 'غفوة'], other: ['Something else', 'شيء آخر'] };
  const reason = k => k === null || k === '' ? (ar ? 'دون سبب مكتوب' : 'Not said') : why[k] ? why[k][ar ? 1 : 0] : k;
  const ways = { reading: ['Reading', 'القراءة'], questions: ['Questions', 'الأسئلة'], flashcards: ['Flashcards', 'البطاقات'], video: ['Video', 'الفيديو'], writing: ['Writing', 'الكتابة'], review: ['Review', 'المراجعة'], recall: ['Recall', 'الاستذكار'], practice: ['Practice', 'التطبيق'] };
  const way = k => ways[k] ? ways[k][ar ? 1 : 0] : k;

  const W = { lang, ar, weekday, wd, monthName, dayMonth, full, num, time, hour, dur, long, hours, minutes, sittings, times, cups, cupsGen, lectures, slides, days, stops, pct, range, roman, chapterNo, volumeNo, reason, way, say, cap, list: l => list(l, ar ? 'و' : 'and'), t: (e, a) => ar ? a : e };

  // MARK: what kind of a week it was

  /** The heading of a chapter. `used`: those the chapters before it have taken. */
  W.heading = (r, prev, seed, used = new Set()) => {
    const d = dice(seed + 'heading'), best = r.best && weekday(r.best.date), first = r.subjects[0], share = first ? first.sec / r.sec : 0, l = [];
    const add = (w, key, e, a) => l.push({ w: w + d() * 0.35, key, t: ar ? a : e });
    if (r.empty) {
      return r.over
        ? pick(['In which it snows, and nobody opens a book', 'وفيه يمرّ الأسبوع والكتب مغلقة'], ['In which the desk waits, and nobody comes', 'وفيه ينتظر المكتب ولا يأتي أحد'], ['In which the pages stay white', 'وفيه تبقى الصفحات بيضاء'])
        : pick(['In which everything is still to come', 'وفيه ما زال كل شيء ممكنًا'], ['In which the ink is still wet', 'وفيه ما زال الحبر رطبًا']);
    }
    function pick(...o) { const q = o.filter(x => !used.has(x[0])), c = (q.length ? q : o)[Math.floor(d() * (q.length || o.length))]; used.add(c[0]); return { t: c[ar ? 1 : 0], key: 'empty' }; }
    const len = r.days.length;
    if (r.studied >= 2 && r.best.sec > r.sec * (len >= 6 ? 0.30 : 0.45)) add(1.2, 'one', `In which ${best} carries the others on its back`, `وفيه يحمل يوم ${best} بقية الأيام على ظهره`);
    if (r.over && len >= 6 && r.studied === len) add(1.35, 'all', 'In which not a single day is left empty', 'وفيه لا يبقى يوم واحد فارغًا');
    if (r.bird === 'owl') add(1.15, 'owl', 'In which the lamp burns longer than the neighbours would like', 'وفيه يسهر المصباح أكثر مما يحب الجيران');
    if (r.bird === 'rooster') add(1.15, 'rooster', 'In which somebody is up before the sun', 'وفيه يستيقظ أحدهم قبل الشمس');
    if (share > 0.55) add(1.0, 'subject', `In which ${first.name} refuses to leave the table`, `وفيه ترفض ${first.name} أن تترك الطاولة`);
    if (r.subjects.length >= 4 && share < 0.42) add(0.95, 'many', `In which ${say(r.subjects.length)} subjects share one desk`, `وفيه تتقاسم ${num(r.subjects.length)} مواد مكتبًا واحدًا`);
    if (r.cups >= 10) add(0.9, 'cups', `In which ${cups(r.cups)} are emptied, and none is regretted`, `وفيه يفرغ ${cups(r.cups)} ولا يندم أحد على واحد منها`);
    if (prev && !prev.empty && r.over && r.perDay > prev.perDay * 1.25) add(1.25, 'up', 'In which the hours begin to climb', 'وفيه تبدأ الساعات بالصعود');
    if (prev && !prev.empty && r.over && r.perDay < prev.perDay * 0.7) add(1.05, 'down', 'In which the hill is steeper than it looked', 'وفيه يتبيّن أن التلة أشد انحدارًا مما بدت');
    if (r.run >= 5400) add(0.95, 'run', `In which nobody looks up for ${long(r.run)}`, `وفيه لا يرفع أحد رأسه طوال ${long(r.run)}`);
    if (r.finished.length >= 6) add(0.95, 'done', `In which ${lectures(r.finished.length)} are laid to rest`, `وفيه تُطوى ${lectures(r.finished.length)}`);
    if (r.lost > 5400) add(0.85, 'lost', 'In which the telephone wins a few rounds', 'وفيه يكسب الهاتف بعض الجولات');
    if (r.over && r.studied <= Math.max(1, len * 0.35)) add(1.1, 'few', 'In which much is planned and a little is done', 'وفيه خُطّط للكثير وأُنجز القليل');
    add(0.55, 'plain1', 'In which the work goes on', 'وفيه يستمر العمل'); add(0.5, 'plain2', 'In which page follows page', 'وفيه تتبع الصفحةُ الصفحةَ'); add(0.45, 'plain3', 'In which small steps make a long way', 'وفيه تصنع الخطوات الصغيرة طريقًا طويلًا');
    const best1 = l.sort((x, y) => y.w - x.w).find(x => !used.has(x.key)) || l[0];
    used.add(best1.key);
    return best1;
  };

  /** What the season does outside the window. */
  const season = {
    1: [['The year was still so new that its number looked wrong.', 'كانت السنة جديدة إلى حدّ أن رقمها بدا خطأ.'], ['Outside, the cold had settled in and meant to stay.', 'في الخارج استقر البرد ونوى البقاء.']],
    2: [['Winter was looking for its coat, but had not left yet.', 'كان الشتاء يبحث عن معطفه، لكنه لم يرحل بعد.'], ['The evenings were giving back a few minutes every day.', 'كانت الأمسيات تعيد بضع دقائق كل يوم.']],
    3: [['Day and night were weighing themselves against each other.', 'كان الليل والنهار يتساويان على الميزان.'], ['The first branches had made up their minds.', 'كانت الأغصان الأولى قد حسمت أمرها.']],
    4: [['The window could stay open again.', 'صار بالإمكان ترك النافذة مفتوحة من جديد.'], ['It rained when it liked and stopped when it liked.', 'كان المطر يأتي متى شاء ويتوقف متى شاء.']],
    5: [['The light stayed for dinner now.', 'صار الضوء يبقى حتى وقت العشاء.'], ['Outside, everything was in flower and in no hurry.', 'في الخارج كان كل شيء مزهرًا وغير مستعجل.']],
    6: [['The sun was working overtime.', 'كانت الشمس تعمل ساعات إضافية.'], ['The evenings refused to become nights.', 'كانت الأمسيات ترفض أن تصير ليلًا.']],
    7: [['The heat sat down in the room like a guest who does not leave.', 'جلس الحر في الغرفة مثل ضيف لا يغادر.'], ['Even the shadows were looking for shade.', 'حتى الظلال كانت تبحث عن ظل.']],
    8: [['Summer stood still above the roofs.', 'وقف الصيف ساكنًا فوق السطوح.'], ['The nights were the only cool pages of the day.', 'كانت الليالي هي الصفحات الباردة الوحيدة من اليوم.']],
    9: [['The light had begun to come in at an angle.', 'بدأ الضوء يدخل مائلًا.'], ['Something in the air had turned a page.', 'شيء ما في الهواء قلب صفحة.']],
    10: [['The trees were counting backwards.', 'كانت الأشجار تعدّ تنازليًا.'], ['The afternoons had turned to copper.', 'صار لون العصر نحاسيًا.']],
    11: [['The wind had things to say and said them all.', 'كان عند الريح كلام كثير وقالته كله.'], ['Lamps were lit before anyone had decided to light them.', 'أُضيئت المصابيح قبل أن يقرر أحد إضاءتها.']],
    12: [['The days were as short as days can be.', 'كانت الأيام قصيرة بقدر ما يمكن للأيام أن تقصر.'], ['Outside, the light was gone long before the work was.', 'في الخارج غاب الضوء قبل أن ينتهي العمل بكثير.'], ['The year was counting its last pages.', 'كانت السنة تعدّ صفحاتها الأخيرة.']],
  };

  /** The week told as a story. */
  W.story = (r, prev, n, seed) => {
    const d = dice(seed + 'story'), one = (...o) => { const c = o[Math.floor(d() * o.length)]; return c[ar ? 1 : 0]; }, m = r.start.getMonth() + 1, out = [];
    if (r.empty) {
      const sky = season[m][(n - 1) % season[m].length][ar ? 1 : 0];
      if (!r.over) return [sky + ' ' + W.t('This chapter has only just been opened. Nothing stands in it yet, and that is the best thing about it: everything can.', 'فُتح هذا الفصل للتو. لا شيء فيه بعد، وهذا أجمل ما فيه: كل شيء ما زال ممكنًا.'),
        W.t('Start the clock, and the first line writes itself.', 'شغّل الساعة، وسيكتب السطر الأول نفسه.')].join('\n');
      return [sky + ' ' + one(['In these days the clock was not started once. The chair stood at the desk, the lamp stayed dark, and the lectures lay where they had been left.', 'في هذه الأيام لم تُشغَّل الساعة ولا مرة. وقف الكرسي عند المكتب، وبقي المصباح مطفأً، وظلت المحاضرات حيث تُركت.'],
        ['Nothing was written down in these days, and so nothing is told here. Every long book has a chapter like this.', 'لم يُكتب شيء في هذه الأيام، ولذلك لا يُروى هنا شيء. في كل كتاب طويل فصل كهذا.']),
      one(['The next page is a new one. That is the good thing about pages.', 'الصفحة التالية جديدة. هذا أجمل ما في الصفحات.'], ['Fields rest too. What matters is what is sown afterwards.', 'الحقول ترتاح أيضًا، والمهم ما يُزرع بعدها.'])].join('\n');
    }
    const s0 = r.sittings[0], first = r.subjects[0], second = r.subjects[1], best = r.best, bestDay = weekday(best.date), bestBy = [...best.by].sort((a, b) => b[1] - a[1])[0], bestSub = r.subjects.find(x => x.id === bestBy[0]);
    // 1. how it began
    let a = season[m][(n - 1) % season[m].length][ar ? 1 : 0] + ' ';
    if (s0) a += one([`The first sitting began on ${weekday(s0.start)} at ${time(s0.start)}, with ${s0.subject.name}.`, `بدأت أول جلسة يوم ${weekday(s0.start)} الساعة ${time(s0.start)} مع ${s0.subject.name}.`],
      [`It was ${weekday(s0.start)}, ${time(s0.start)}, when the clock was started, and ${s0.subject.name} came first.`, `كان يوم ${weekday(s0.start)}، الساعة ${time(s0.start)}، حين شُغّلت الساعة، وكانت البداية مع ${s0.subject.name}.`],
      [`On ${weekday(s0.start)} at ${time(s0.start)} ${s0.subject.name} was opened, and with it this chapter.`, `يوم ${weekday(s0.start)} الساعة ${time(s0.start)} فُتحت ${s0.subject.name}، وفُتح معها هذا الفصل.`]);
    out.push(a);
    // 2. the great day
    const bn = best.sittings.length;
    let b = r.studied === 1
      ? W.t(`That was the only day with ink on it: ${long(best.sec)}.`, `وكان ذلك اليوم الوحيد الذي سال فيه الحبر: ${long(best.sec)}.`)
      : one([`${bestDay} was the day that carried the others: ${long(best.sec)}${bn > 1 ? `, in ${sittings(bn)}` : ''}${bestSub ? `, most of it for ${bestSub.name}` : ''}.`, `كان يوم ${bestDay} هو الذي حمل البقية: ${long(best.sec)}${bn > 1 ? ` في ${sittings(bn)}` : ''}${bestSub ? `، أكثرها لمادة ${bestSub.name}` : ''}.`],
        [`Then came ${bestDay}. ${cap(long(best.sec))} of study in a single day${bn > 1 ? `, in ${sittings(bn)}` : ''}; the other days could only watch.`, `ثم جاء يوم ${bestDay}. ${long(best.sec)} من الدراسة في يوم واحد${bn > 1 ? ` على ${sittings(bn)}` : ''}، ولم يكن لبقية الأيام إلا أن تتفرج.`],
        [`Whoever wants to know what this week could do should look at ${bestDay}: ${long(best.sec)}${bn > 1 ? ` in ${sittings(bn)}` : ''}.`, `من أراد أن يعرف ما يقدر عليه هذا الأسبوع فلينظر إلى يوم ${bestDay}: ${long(best.sec)}${bn > 1 ? ` في ${sittings(bn)}` : ''}.`]);
    if (r.run >= 2700 && r.studied > 1) b += ' ' + one([`Once, ${long(r.run)} went by without a single stop.`, `ومرّت مرةً ${long(r.run)} دون وقفة واحدة.`], [`The longest stretch without looking up lasted ${long(r.run)}.`, `ودامت أطول فترة دون رفع الرأس ${long(r.run)}.`]);
    out.push(b);
    // 3. the subjects
    if (first) {
      let c = second ? one([`${first.name} took ${long(first.sec)}, ${pct(first.sec / r.sec)} of everything. ${second.name} stood behind it with ${long(second.sec)}${r.subjects.length > 2 ? `, and ${W.list(r.subjects.slice(2, 5).map(x => x.name))} had to share the rest` : ''}.`, `أخذت ${first.name} ${long(first.sec)}، أي ${pct(first.sec / r.sec)} من الكل. ووقفت ${second.name} خلفها مع ${long(second.sec)}${r.subjects.length > 2 ? `، وتقاسمت ${W.list(r.subjects.slice(2, 5).map(x => x.name))} ما بقي` : ''}.`],
        [`The greatest share went to ${first.name}: ${long(first.sec)}. ${second.name} was given ${long(second.sec)}${r.subjects.length > 2 ? `; for ${W.list(r.subjects.slice(2, 5).map(x => x.name))} there was what remained` : ''}.`, `كان النصيب الأكبر لمادة ${first.name}: ${long(first.sec)}. ونالت ${second.name} ${long(second.sec)}${r.subjects.length > 2 ? `، وبقي لـ${W.list(r.subjects.slice(2, 5).map(x => x.name))} ما بقي` : ''}.`])
        : W.t(`All of it belonged to ${first.name}.`, `وكان كله لمادة ${first.name}.`);
      if (r.slides >= 20) c += ' ' + W.t(`${num(r.slides)} slides went by.`, `ومرّ ${slides(r.slides)}.`);
      out.push(c);
    }
    // 4. when, and what stood in the way
    let e = '';
    if (r.bird === 'owl') e = one([`Most of this happened while others slept: after ten at night the lamp was still on.`, 'حدث أكثر هذا والناس نيام: بعد العاشرة ليلًا كان المصباح ما زال مضاءً.'], ['It was the night that did the work. The mornings only read what it had written.', 'كان الليل هو من قام بالعمل، أما الصباح فقرأ ما كتبه.']);
    else if (r.bird === 'rooster') e = one(['Much of it was done before the city had found its shoes.', 'أُنجز كثير منه قبل أن تجد المدينة حذاءها.'], ['The early hours did more than their share.', 'أنجزت الساعات الأولى أكثر من نصيبها.']);
    else e = W.t(`The good hours lay between ${hour(r.peak)} and ${hour(r.peak + 3)}; ${pct(r.peakShare)} of everything was done there.`, `كانت الساعات الجيدة بين ${hour(r.peak)} و${hour(r.peak + 3)}، وفيها أُنجز ${pct(r.peakShare)} من الكل.`);
    if (r.knowsStops && r.stopped >= 60) {
      const w = r.why.find(x => x.why);
      e += ' ' + W.t(`The clock stood still ${times(r.stops.length)}, ${long(r.stopped)} in all${w ? `, and ${reason(w.why).toLowerCase()} asked for most of it` : ''}.`, `وتوقفت الساعة ${times(r.stops.length)}، ${long(r.stopped)} في المجموع${w ? `، وكان أكثرها بسبب: ${reason(w.why)}` : ''}.`);
    }
    if (r.cups >= 3) e += ' ' + W.t(`${cap(cups(r.cups))} of coffee were emptied along the way.`, `وفرغ في الطريق ${cups(r.cups)} من القهوة.`);
    out.push(e.trim());
    // 5. how it ended
    const shut = r.days.filter(x => x.sec < 60 && +x.date <= (r.over ? +r.end : Date.now())).map(x => weekday(x.date));
    let g = '';
    if (r.over && shut.length === 0) g = W.t('No day was left out. ', 'ولم يُستثنَ أي يوم. ');
    else if (r.over && shut.length <= 3 && shut.length) g = W.t(`On ${W.list(shut)} the book stayed shut. `, `وبقي الكتاب مغلقًا يوم ${W.list(shut)}. `);
    if (!r.over) g += W.t(`So far ${long(r.sec)} have been written, and this chapter is not finished.`, `كُتب حتى الآن ${long(r.sec)}، وهذا الفصل لم ينتهِ بعد.`);
    else {
      const last = weekday(new Date(+r.end - DAY / 2));
      g += one([`When ${last} was over, ${long(r.sec)} stood in the book.`, `وحين انتهى يوم ${last} كان في الكتاب ${long(r.sec)}.`], [`On the evening of ${last} the chapter was closed, with ${long(r.sec)} inside.`, `مساء يوم ${last} أُغلق الفصل وفيه ${long(r.sec)}.`]);
      if (prev && !prev.empty && prev.over) { const k = r.perDay / prev.perDay - 1; if (k > 0.08) g += ' ' + W.t(`That is ${pct(k)} more a day than in the chapter before.`, `أي أكثر من الفصل السابق بنسبة ${pct(k)} في اليوم.`); else if (k < -0.08) g += ' ' + W.t(`That is ${pct(-k)} less a day than in the chapter before; the next one knows it.`, `أي أقل من الفصل السابق بنسبة ${pct(-k)} في اليوم، والفصل القادم يعرف ذلك.`); }
    }
    out.push(g);
    return out.filter(Boolean).join('\n');
  };

  // MARK: the newspaper

  /** Headlines and stories of a week. `record`: its best day is the best of all so far. */
  W.press = (r, prev, { seed, record, issue }) => {
    const d = dice(seed + 'press'), one = (...o) => o[Math.floor(d() * o.length)][ar ? 1 : 0], best = r.best, day = weekday(best.date), first = r.subjects[0], second = r.subjects[1], bestSub = r.subjects.find(x => x.id === [...best.by].sort((a, b) => b[1] - a[1])[0][0]), s = best.sittings;
    const p = { title: W.t('The Study Times', 'صحيفة الدراسة'), motto: W.t('All the hours that are fit to count', 'كل ساعة تستحق أن تُحسب'), issue: W.t(`No. ${issue}`, `العدد ${issue}`), price: W.t('Price: one coffee', 'الثمن: كوب قهوة') };
    p.head = record ? one([`${day} breaks every record`, `يوم ${day} يكسر كل الأرقام`], [`Nobody has seen a ${day} like this`, `لم يرَ أحد يوم ${day} كهذا`]) : one([`${day} saves the week`, `يوم ${day} ينقذ الأسبوع`], [`All eyes on ${day}`, `كل العيون على يوم ${day}`], [`${day} takes the crown`, `يوم ${day} يأخذ التاج`]);
    p.sub = W.t(`${dur(best.sec)} in a single day${bestSub ? `, and most of it belonged to ${bestSub.name}` : ''}`, `${dur(best.sec)} في يوم واحد${bestSub ? `، وأكثرها لمادة ${bestSub.name}` : ''}`);
    const rest = (r.sec - best.sec) / Math.max(1, r.past - 1), from = s.length ? time(s[0].start) : hour(best.hours.findIndex(x => x > 0)), till = s.length ? time(s[s.length - 1].end) : '';
    p.lead = W.t(
      `It began at ${from}${till ? ` and did not end before ${till}` : ''}. ${cap(long(best.sec))} of study in one day${record ? ', more than on any day since this paper was founded' : ''}. ${bestSub ? `Most of it belonged to ${bestSub.name}. ` : ''}The other days brought ${dur(rest)} on average, and nobody in the building remembers a ${day} like it.${r.run > 1500 ? ` The longest stretch without a single stop lasted ${dur(r.run)}.` : ''}`,
      `بدأ الأمر الساعة ${from}${till ? ` ولم ينتهِ قبل ${till}` : ''}. ${long(best.sec)} من الدراسة في يوم واحد${record ? '، وهو ما لم يبلغه أي يوم منذ صدور هذه الصحيفة' : ''}. ${bestSub ? `وكان أكثرها لمادة ${bestSub.name}. ` : ''}أما بقية الأيام فجاءت بمعدل ${dur(rest)}، ولا يذكر أحد في المبنى يوم ${day} مثله.${r.run > 1500 ? ` ودامت أطول فترة دون وقفة واحدة ${dur(r.run)}.` : ''}`);
    p.caption = W.t('The scene of the event, drawn from memory.', 'مكان الحدث، رسم من الذاكرة.');
    p.table = W.t('The table', 'جدول الترتيب');
    if (first) { p.h2 = first.sec / r.sec > 0.3 ? one([`${first.name} takes the week`, `${first.name} تفوز بالأسبوع`], [`${first.name} stays on top`, `${first.name} في الصدارة`]) : one([`A close race at the top`, 'سباق متقارب على الصدارة']); p.t2 = W.t(`${long(first.sec)}, which is ${pct(first.sec / r.sec)} of everything.${second ? ` ${second.name} came second with ${dur(second.sec)}${r.subjects[2] ? `, and ${r.subjects[2].name} promised to be back` : ''}.` : ''}`, `${long(first.sec)}، أي ${pct(first.sec / r.sec)} من الكل.${second ? ` وجاءت ${second.name} ثانية مع ${dur(second.sec)}${r.subjects[2] ? `، ووعدت ${r.subjects[2].name} بالعودة` : ''}.` : ''}`); }
    const share = pct(r.peakShare), a = hour(r.peak), b = hour(r.peak + 3);
    if (r.bird === 'owl') { p.h3 = W.t('The lamp burns late', 'المصباح يسهر'); p.t3 = W.t(`${share} of the work was done between ${a} and ${b}. The neighbours report a light behind the curtain.`, `أُنجز ${share} من العمل بين ${a} و${b}. ويتحدث الجيران عن ضوء خلف الستارة.`); }
    else if (r.bird === 'rooster') { p.h3 = W.t('Up before the sun', 'قبل الشمس'); p.t3 = W.t(`${share} of the work was done between ${a} and ${b}. The rooster has lodged a complaint.`, `أُنجز ${share} من العمل بين ${a} و${b}. وقد تقدّم الديك بشكوى.`); }
    else if (r.bird === 'sun') { p.h3 = W.t('Work by daylight', 'العمل في ضوء النهار'); p.t3 = W.t(`${share} of the work was done between ${a} and ${b}. The lamp has asked for a holiday.`, `أُنجز ${share} من العمل بين ${a} و${b}. وقد طلب المصباح إجازة.`); }
    else { p.h3 = W.t('The evening shift', 'وردية المساء'); p.t3 = W.t(`${share} of the work was done between ${a} and ${b}, when the rest of the city was having dinner.`, `أُنجز ${share} من العمل بين ${a} و${b}، حين كانت المدينة تتناول العشاء.`); }
    const w = r.why.find(x => x.why && x.lost) || r.why.find(x => x.why);
    if (r.knowsStops && r.stopped >= 300) { p.h4 = r.lost > 600 ? W.t(`${dur(r.lost)} missing`, `فُقدت ${dur(r.lost)}`) : W.t('The clock takes a breath', 'الساعة تلتقط أنفاسها'); p.t4 = r.lost > 600 ? W.t(`It slipped away in ${stops(r.stops.filter(x => x.lost).length)}.${w && w.lost ? ` The main suspect: ${reason(w.why).toLowerCase()}.` : ''}`, `انسلّت في ${stops(r.stops.filter(x => x.lost).length)}.${w && w.lost ? ` المشتبه به الأول: ${reason(w.why)}.` : ''}`) : W.t(`${cap(stops(r.stops.length))}, ${dur(r.stopped)} in all. Nothing suspicious was found.`, `${stops(r.stops.length)}، ${dur(r.stopped)} في المجموع. ولم يُعثر على ما يثير الشبهة.`); }
    else if (r.cups) { p.h4 = W.t('Coffee still in demand', 'القهوة ما زالت مطلوبة'); p.t4 = W.t(`${cap(cups(r.cups))} in ${days(r.past)}. Prices remain stable.`, `${cups(r.cups)} خلال ${days(r.past)}. والأسعار مستقرة.`); }
    if (r.finished.length) { p.h5 = r.finished.length === 1 ? W.t('A lecture laid to rest', 'محاضرة طُويت') : W.t(`${cap(lectures(r.finished.length))} laid to rest`, `طُويت ${lectures(r.finished.length)}`); const n = r.finished.slice(0, 3).map(x => x.name); p.t5 = W.t(`${r.finished.length > 3 ? 'Among them: ' : ''}${W.list(n)}.`, `${r.finished.length > 3 ? 'منها: ' : ''}${W.list(n)}.`); }
    else if (r.sittings.length) { p.h5 = W.t(`${cap(sittings(r.sittings.length))}`, `${sittings(r.sittings.length)}`); p.t5 = W.t(`The longest lasted ${dur(r.longest.sec)}, on ${weekday(r.longest.start)}.`, `أطولها دامت ${dur(r.longest.sec)}، يوم ${weekday(r.longest.start)}.`); }
    // small ads
    p.adsTitle = W.t('Small ads', 'إعلانات مبوبة');
    let quiet = 9; const three = h => r.hours[h] + r.hours[h + 1] + r.hours[h + 2]; for (let h = 9; h <= 19; h++) if (three(h) < three(quiet)) quiet = h;
    const ads = [];
    if (r.lost > 300) ads.push([W.t('Lost.', 'مفقود.'), W.t(`${dur(r.lost)}, last seen near a phone. The finder may keep it.`, `${dur(r.lost)}، شوهدت آخر مرة قرب هاتف. ومن وجدها فهي له.`)]);
    ads.push([W.t('Wanted.', 'مطلوب.'), W.t(`One quiet hour between ${hour(quiet)} and ${hour(quiet + 3)}. Will pay in chocolate.`, `ساعة هادئة واحدة بين ${hour(quiet)} و${hour(quiet + 3)}. الدفع بالشوكولاتة.`)]);
    if (r.cups > 1) ads.push([W.t('For sale.', 'للبيع.'), W.t(`${cap(cups(r.cups))}, empty, hardly used.`, `${cups(r.cups)} فارغة، شبه جديدة.`)]);
    if (r.streak > 2) ads.push([W.t('Found.', 'وُجد.'), W.t(`${cap(days(r.streak))} in a row. The owner refuses to put them down.`, `${days(r.streak)} متتالية. وصاحبها يرفض أن يتركها.`)]);
    if (r.subjects.length > 1) { const l = r.subjects[r.subjects.length - 1]; ads.push([W.t('Exchange.', 'للتبديل.'), W.t(`Ten minutes of ${first.name} for ten of ${l.name}, which feels left out.`, `عشر دقائق من ${first.name} مقابل عشر من ${l.name} التي تشعر بأنها منسية.`)]); }
    ads.push([W.t('Lessons.', 'دروس.'), W.t('How to close a phone. For beginners.', 'كيف تغلق هاتفك. للمبتدئين.')]);
    p.ads = ads.slice(0, 4);
    p.sky = W.t('The sky', 'السماء');
    return p;
  };

  W.bird = { owl: ['A night owl', 'بومة ليل'], rooster: ['An early riser', 'مبكّر مع الديك'], sun: ['A child of the day', 'ابن النهار'], moon: ['The evening shift', 'وردية المساء'] };
  return W;
}

export const phaseName = (p, ar) => { const i = Math.round(p * 8) % 8; return (ar ? ['محاق', 'هلال متزايد', 'تربيع أول', 'أحدب متزايد', 'بدر', 'أحدب متناقص', 'تربيع أخير', 'هلال متناقص'] : ['New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', 'Full moon', 'Waning gibbous', 'Last quarter', 'Waning crescent'])[i]; };

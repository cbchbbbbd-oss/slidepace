// The card of a book: its title, its author, its cover. While it is written the book itself hangs beside it and changes with every word.
import { findParts, cutOut, clothOf, promptFor } from './cut.js';
import { CLOTHS, EMBLEMS, arabic } from './reads.js';

const $ = (tag, cls, html = '') => { const e = document.createElement(tag); if (cls) e.className = cls; e.innerHTML = html; return e; };
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const day = t => { const d = new Date(t), p = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`; };
const SIDES = ['back', 'spine', 'front'];
const newId = () => crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx'.replace(/x/g, () => (crypto.getRandomValues(new Uint8Array(1))[0] & 15).toString(16));

export class Card {
  /** @param app the page around the library */
  constructor(app) {
    this.app = app; const w = this.w = app.w, t = w.t, e = this.el = $('form', 'card'); e.id = 'card'; e.noValidate = true; e.setAttribute('autocomplete', 'off');
    const field = (id, name, o = {}) => { const l = $('label', 'f ' + (o.cls || '')), i = $('input'); l.append($('span', '', name), i); i.id = id; i.setAttribute('aria-label', name); i.type = o.type || 'text'; i.maxLength = o.max || 140; i.autocapitalize = o.caps || 'words'; i.autocomplete = 'off'; i.spellcheck = false; i.dir = o.dir || 'auto'; if (o.mode) i.inputMode = o.mode; if (o.hint) i.placeholder = o.hint; return [l, i]; };
    const [lt, ti] = field('bookTitle', t('Title', 'العنوان')), [la, au] = field('bookAuthor', t('Author', 'المؤلف'), { cls: 'author' }), [lp, pg] = field('bookPages', t('Pages', 'الصفحات'), { cls: 'pages', mode: 'numeric', max: 5, dir: 'ltr' }); Object.assign(this, { ti, au, pg });
    this.head = $('h2'); const x = $('button', 'x', '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg>'); x.type = 'button'; x.id = 'cardClose'; x.setAttribute('aria-label', t('Close', 'إغلاق')); x.onclick = () => this.cancel();
    const top = $('div', 'top'); top.append(this.head, x); const two = $('div', 'two'); two.append(la, lp);

    // the cover: a picture of his own, or cloth and gold
    const sw = $('div', 'switch'); this.byPicture = $('button', '', t('My own picture', 'صورة من عندي')); this.byCloth = $('button', '', t('Cloth and gold', 'قماش وذهب')); this.byPicture.id = 'coverPicture'; this.byCloth.id = 'coverCloth'; for (const [b, k] of [[this.byPicture, true], [this.byCloth, false]]) { b.type = 'button'; b.onclick = () => this.way(k); sw.append(b); }
    // …of all its sides: the text for ChatGPT, the way back, and the jacket laid open
    const line = (id, text, f) => { const b = $('button', 'line', text); b.type = 'button'; b.id = id; b.onclick = f; return b; }; this.pic = $('div', 'pic'); const one = $('div', 'step'), r1 = $('div', 'row'), r2 = $('div', 'row'); this.copyB = line('copyPrompt', '', () => this.copy(false)); this.copyT = line('copyThree', '', () => this.copy(true)); r1.append(this.copyB, this.copyT); one.append($('i', '', '1'), $('p', '', t('Copy the text and give it to ChatGPT. It paints the back, the spine and the front.', 'انسخ النص وأعطه لـ ChatGPT، فيرسم الخلف والكعب والأمام.')), r1);
    const second = $('div', 'step'), pick = $('label', 'line'), file = this.file = $('input'); this.pickT = $('span'); pick.append(this.pickT, file); file.type = 'file'; file.accept = 'image/*'; file.multiple = true; file.id = 'pickPicture'; file.onchange = () => { this.take([...file.files]); file.value = ''; }; second.append($('i', '', '2'), $('p', '', t('Bring the pictures here, one or several. They are cut out by themselves.', 'أحضر الصور إلى هنا، واحدة أو أكثر، وتُقص وحدها.')), r2); r2.append(pick, line('pastePicture', t('Paste', 'لصق'), () => this.app.paste()));
    const jacket = this.jacket = $('div', 'jacket'); this.sides = Object.fromEntries([['back', t('Back', 'الخلف')], ['spine', t('Spine', 'الكعب')], ['front', t('Front', 'الأمام')]].map(([k, n]) => { const b = $('button', 'side ' + k, `<b></b><span>${n}</span>`); b.type = 'button'; b.id = 'side-' + k + '-tile'; b.setAttribute('aria-label', n); b.onclick = () => this.pickSide(this.slot === k ? null : k); jacket.append(b); return [k, b]; }));
    this.more = $('div', 'row more'); this.swapB = line('swapSides', t('Swap front and back', 'بدّل الأمام والخلف'), () => this.swap()); this.clearB = line('clearSide', t('Take this side away', 'أزل هذا الجانب'), () => this.clear()); this.more.append(this.swapB, this.clearB); this.crop = $('div', 'crop'); this.told = $('p', 'told'); this.pic.append(one, second, jacket, this.more, this.crop, this.told);
    this.clothE = $('div', 'cloth'); const sws = $('div', 'swatches'); this.swatches = CLOTHS.map((c, i) => { const b = $('button', 'swatch'); b.type = 'button'; b.style.setProperty('--c', c); b.id = 'cloth-' + i; b.setAttribute('aria-label', t('Cloth', 'قماش') + ' ' + (i + 1)); b.onclick = () => { this.q.cloth = c; this.changed(0); }; sws.append(b); return [c, b]; }); const ems = $('div', 'emblems'); this.emblems = EMBLEMS.map(n => { const b = $('button', 'emblem', `<img alt="" src="art/${app.data.style || 'painted'}/${n}.webp">`); b.type = 'button'; b.id = 'emblem-' + n; b.setAttribute('aria-label', n); b.onclick = () => { this.q.emblem = n; this.changed(0); }; ems.append(b); return [n, b]; }); this.clothE.append(sws, ems);

    // whether it is finished, and how it was
    const fin = $('div', 'fin'), done = this.doneB = $('button', 'check', `<b></b><span>${t('I have finished it', 'أنهيته')}</span>`); done.type = 'button'; done.id = 'bookDone'; done.setAttribute('role', 'switch'); done.onclick = () => { this.q.done = this.q.done ? null : Date.now(); this.paint(); }; this.on = $('input', 'date'); this.on.type = 'date'; this.on.id = 'bookDate'; this.on.max = day(Date.now()); this.on.onchange = () => { const d = this.on.valueAsDate; if (d) { const at = new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), 21); this.q.done = Math.min(+at, Date.now()); } }; fin.append(done, this.on);
    this.after = $('div', 'after'); const st = $('div', 'stars'); this.stars = [1, 2, 3, 4, 5].map(n => { const b = $('button', '', '<svg viewBox="0 0 24 24"><path d="M12 2.6l2.8 6 6.6.8-4.9 4.5 1.3 6.5L12 17.200l-5.800 3.200 1.300-6.500L2.600 9.400l6.600-.800z"/></svg>'); b.type = 'button'; b.id = 'star-' + n; b.setAttribute('aria-label', w.t(`${n} of 5`, `${n} من 5`)); b.onclick = () => { this.q.rating = this.q.rating === n ? 0 : n; this.paint(); }; st.append(b); return b; }); const ws = this.says = $('textarea'); ws.id = 'bookWords'; ws.rows = 2; ws.maxLength = 600; ws.dir = 'auto'; ws.placeholder = t('One sentence about it', 'جملة عنه'); ws.oninput = () => { this.q.words = ws.value; }; this.after.append(st, ws);

    const foot = $('div', 'foot'); this.awayB = $('button', 'away'); this.awayB.type = 'button'; this.awayB.id = 'bookAway'; this.awayB.onclick = () => this.away(); this.okB = $('button', 'ok'); this.okB.type = 'submit'; this.okB.id = 'bookSave'; foot.append(this.awayB, this.okB);
    this.body = $('div', 'scroll'); this.body.append(lt, two, sw, this.pic, this.clothE, fin, this.after); e.append(top, this.body, foot); e.onsubmit = v => { v.preventDefault(); this.save(); };
    ti.oninput = () => { this.q.title = ti.value; this.el.classList.remove('missing'); this.changed(420); }; au.oninput = () => { this.q.author = au.value; this.changed(420); }; pg.oninput = () => { const n = parseInt(pg.value.replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/\D/g, ''), 10); this.q.pages = n > 0 ? Math.min(20000, n) : null; this.changed(420); };
    for (const [a, b] of [[ti, au], [au, pg]]) a.onkeydown = v => { if (v.key === 'Enter') { v.preventDefault(); b.focus(); } }; pg.onkeydown = v => { if (v.key === 'Enter') { v.preventDefault(); pg.blur(); } };
    e.addEventListener('dragover', v => { v.preventDefault(); e.classList.add('over'); }); e.addEventListener('dragleave', () => e.classList.remove('over')); e.addEventListener('drop', v => { v.preventDefault(); e.classList.remove('over'); this.take([...(v.dataTransfer?.files || [])]); });
    if (window.visualViewport) { const f = () => e.style.setProperty('--kb', Math.max(0, innerHeight - visualViewport.height - visualViewport.offsetTop) + 'px'); visualViewport.addEventListener('resize', f); visualViewport.addEventListener('scroll', f); }
  }

  get open() { return this.el.classList.contains('on'); }

  /** Opens the card, empty or for a book that stands on the shelf already. */
  async show(book = null) {
    const L = this.app.L, t = this.w.t; this.was = book ? { ...book } : null; this.q = book ? { ...book } : { id: newId(), title: '', author: '', pages: null, cloth: null, emblem: null, front: null, spine: null, back: null, added: Date.now(), done: null, rating: 0, words: '', r: [] }; if (!book) { this.q.cloth = CLOTHS[(L.data.books || []).length * 3 % CLOTHS.length]; this.q.emblem = EMBLEMS[(L.data.books || []).length * 5 % EMBLEMS.length]; }
    this.src = {}; this.slot = null; this.sure = false; this.picture = !!(this.q.front || !book); this.head.textContent = book ? t('This book', 'هذا الكتاب') : t('A new book', 'كتاب جديد'); this.okB.textContent = book ? t('Save', 'حفظ') : t('Put it on the shelf', 'ضعه على الرف'); this.awayB.hidden = !book; this.awayB.textContent = t('Take it off the shelf', 'أزله من الرف'); this.ti.value = this.q.title; this.au.value = this.q.author || ''; this.pg.value = this.q.pages || ''; this.says.value = this.q.words || ''; this.copied(); this.told.textContent = ''; this.crop.innerHTML = ''; this.el.classList.remove('missing', 'copied'); this.body.scrollTop = 0; this.paint();
    if (!await L.craft({ ...this.q })) return; this.el.classList.add('on'); if (!book && matchMedia('(pointer:fine)').matches) this.ti.focus({ preventScroll: true });
  }
  hide() { this.el.classList.remove('on'); document.activeElement?.blur?.(); }

  paint() {
    const q = this.q; this.byPicture.classList.toggle('now', this.picture); this.byCloth.classList.toggle('now', !this.picture); this.pic.hidden = !this.picture; this.clothE.hidden = this.picture; this.doneB.setAttribute('aria-checked', String(!!q.done)); this.on.hidden = this.after.hidden = !q.done; if (q.done) this.on.value = day(q.done);
    this.jacket.classList.toggle('turned', arabic(q.title)); for (const k of SIDES) { const b = this.sides[k], u = q[k]; b.classList.toggle('now', this.slot === k); b.classList.toggle('has', !!u); if (b.shown !== u) { b.shown = u; b.firstChild.style.backgroundImage = u ? `url("${u}")` : ''; } } this.jacket.style.setProperty('--r', String(Math.min(0.85, Math.max(0.55, q.ratio || 0.667)))); this.swapB.hidden = !(q.front && q.back); this.clearB.hidden = !(this.slot && this.slot !== 'front' && q[this.slot]); const T = this.w.t; this.pickT.textContent = { front: T('Choose the front', 'اختر الأمام'), spine: T('Choose the spine', 'اختر الكعب'), back: T('Choose the back', 'اختر الخلف') }[this.slot] || T('Choose pictures', 'اختر الصور');
    for (const [c, b] of this.swatches) b.classList.toggle('now', c === q.cloth); for (const [n, b] of this.emblems) b.classList.toggle('now', n === q.emblem); this.stars.forEach((b, i) => b.classList.toggle('on', i < (q.rating || 0)));
  }
  /** Something about the book is different: it is bound again as soon as he pauses. */
  changed(wait) { this.paint(); clearTimeout(this.soon); this.soon = setTimeout(() => this.app.L.rebind(this.now()), wait); }
  /** The book as it looks at this moment. */
  now() { const q = { ...this.q, title: this.q.title.trim(), author: (this.q.author || '').trim() }; if (!this.picture) { q.front = q.spine = q.back = q.ratio = null; } return q; }
  way(picture) { this.picture = picture; this.changed(0); }

  /** The text for ChatGPT: for one picture with all three sides, or for three. */
  copy(three) { if (!this.q.title.trim()) { this.missing(); return; } this.app.copy(promptFor(this.q.title.trim(), (this.q.author || '').trim(), three)); this.copied(three ? 'three' : 'one'); }
  copied(which = '') { const t = this.w.t; for (const [b, k, n] of [[this.copyB, 'one', t('One picture', 'صورة واحدة')], [this.copyT, 'three', t('Three pictures, sharper', 'ثلاث صور أوضح')]]) { b.classList.toggle('done', k === which); b.textContent = k === which ? t('Copied. Paste it in ChatGPT', 'نُسخ. الصقه في ChatGPT') : n; } }
  missing() { this.body.scrollTop = 0; this.el.classList.remove('missing'); void this.el.offsetWidth; this.el.classList.add('missing'); this.ti.focus(); }

  // MARK: the pictures

  /** He means one side of the book: the next picture is for it, and the book turns so that it can be seen. */
  pickSide(k) { this.slot = k; this.paint(); this.frames(); this.app.L.face(k || 'front'); }
  /** One picture with everything on it, or several. What each of them shows is found out; what cannot be known goes by their names, or by their order. */
  async take(files) {
    const t = this.w.t, l = []; for (const f of files) { if (typeof f !== 'string' && !/^image\//.test(f.type || 'image/')) continue; const u = typeof f === 'string' ? f : URL.createObjectURL(f); try { l.push({ name: (f.name || '').toLowerCase(), img: await new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = no; i.src = u; }) }); } catch { /* not a picture */ } }
    if (!l.length) { if (files.length) this.told.textContent = t('This file is not a picture.', 'هذا الملف ليس صورة.'); return; } this.picture = true; const pieces = l.flatMap(({ img, name }) => findParts(img).map(p => ({ img, name, ...p }))), hint = n => /spine|side|كعب|جانب/.test(n) ? 'spine' : /back|rear|خلف/.test(n) ? 'back' : /front|cover|أمام|غلاف/.test(n) ? 'front' : null; let src = { ...this.src };
    if (this.slot && pieces.length === 1) src[this.slot] = { img: pieces[0].img, r: pieces[0].r };
    else {
      // several at once, or a whole jacket: everything is new
      const whole = pieces.length > 1; if (whole) src = {}; for (const p of pieces) if (p.as !== 'cover') src[p.as] = src[p.as] && p.as !== 'spine' ? src[p.as] : { img: p.img, r: p.r };
      for (const p of pieces.filter(p => p.as === 'cover')) { const n = hint(p.name), has = k => src[k] || (!whole && this.q[k]), k = n && n !== 'spine' && !src[n] ? n : !has('front') ? 'front' : !has('back') ? 'back' : 'front'; src[k] = { img: p.img, r: p.r }; }
    }
    const fresh = SIDES.filter(k => src[k] && src[k] !== this.src[k]); this.src = src; if (pieces.length > 1) for (const k of SIDES) if (!src[k]) this.q[k] = null; this.apply(fresh); this.frames(fresh.includes('front') ? 'front' : fresh[0]); this.app.L.face(this.slot || (fresh.length === 1 ? fresh[0] : 'front'));
  }
  /** Cuts these sides out of their pictures and puts them on the book. */
  apply(which = SIDES) {
    const t = this.w.t, q = this.q, jpg = c => c.toDataURL('image/jpeg', 0.90); for (const k of which) { const p = this.src[k]; if (!p) continue; const c = cutOut(p.img, p.r); q[k] = jpg(c); if (k === 'front') { q.ratio = Math.round(c.width / c.height * 1000) / 1000; q.cloth = clothOf(c); } } this.changed(0);
    const lack = SIDES.filter(k => !q[k]); this.told.textContent = !q.front ? t('The front is still missing.', 'بقي الأمام.') : !lack.length ? t('Front, spine and back are on the book. Pull a corner if a frame does not fit.', 'الأمام والكعب والخلف على الكتاب. اسحب الزاوية إذا كان الإطار غير مضبوط.') : lack.length === 2 ? t('The spine and the back are made of cloth and gold, unless you bring them too.', 'الكعب والخلف من قماش وذهب، إلا إذا أحضرتهما أيضًا.') : lack[0] === 'back' ? t('The back is made of cloth and gold, unless you bring it too.', 'الخلف من قماش وذهب، إلا إذا أحضرته أيضًا.') : t('The spine is lettered in gold, unless you bring it too.', 'يُكتب الكعب بالذهب، إلا إذا أحضرته أيضًا.');
  }
  swap() { const q = this.q; [q.front, q.back] = [q.back, q.front]; [this.src.front, this.src.back] = [this.src.back, this.src.front]; if (this.src.front) this.apply(['front']); else { const u = q.front, i = new Image(); i.onload = () => { if (this.q.front !== u) return; q.ratio = Math.round(i.naturalWidth / i.naturalHeight * 1000) / 1000; q.cloth = clothOf(i); this.changed(0); }; i.src = u; } this.changed(0); this.frames(); }
  clear() { const k = this.slot; if (!k || k === 'front') return; this.q[k] = null; this.src[k] = null; this.apply([]); this.frames(); }
  /** The picture of a side, with a frame around every side that was found on it; the frames can be pulled by their corners. */
  frames(which = this.slot || (this.src.front ? 'front' : SIDES.find(k => this.src[k]))) {
    const box = this.crop; box.innerHTML = ''; const own = which && this.src[which]; if (!own) return; const img = own.img; box.append(img); img.draggable = false;
    for (const k of SIDES) {
      const p = this.src[k]; if (!p || p.img !== img) continue; const f = $('div', 'frame ' + k), lay = () => { const r = p.r; f.style.cssText = `left:${r[0] * 100}%;top:${r[1] * 100}%;width:${(r[2] - r[0]) * 100}%;height:${(r[3] - r[1]) * 100}%`; }; lay(); f.id = 'frame-' + k;
      for (const [x, y] of [[0, 1], [2, 1], [0, 3], [2, 3]]) f.append(Object.assign($('i', `h x${x} y${y}`), { corner: [x, y] }));
      f.onpointerdown = e => { e.preventDefault(); f.setPointerCapture(e.pointerId); const b = box.getBoundingClientRect(), c = e.target.corner, r0 = [...p.r], x0 = e.clientX, y0 = e.clientY; f.onpointermove = v => { const dx = (v.clientX - x0) / b.width, dy = (v.clientY - y0) / b.height, r = p.r = [...r0]; if (c) { r[c[0]] = c[0] ? clamp(r0[2] + dx, r0[0] + 0.02, 1) : clamp(r0[0] + dx, 0, r0[2] - 0.02); r[c[1]] = c[1] === 3 ? clamp(r0[3] + dy, r0[1] + 0.05, 1) : clamp(r0[1] + dy, 0, r0[3] - 0.05); } else { const mx = clamp(dx, -r0[0], 1 - r0[2]), my = clamp(dy, -r0[1], 1 - r0[3]); r[0] += mx; r[2] += mx; r[1] += my; r[3] += my; } lay(); }; f.onpointerup = f.onpointercancel = () => { f.onpointermove = f.onpointerup = f.onpointercancel = null; this.apply([k]); this.app.L.face(k); }; };
      box.append(f);
    }
  }

  // MARK: done

  async save() {
    if (!this.q.title.trim()) return this.missing(); clearTimeout(this.soon); const q = this.now(), was = this.was; if (!q.done) { q.rating = 0; q.words = ''; } this.hide(); const own = u => u && u.startsWith('data:') ? u : null;
    // first it is written down, then it flies to its place
    this.app.tell({ t: 'book', book: { id: q.id, title: q.title, author: q.author, pages: q.pages || null, cloth: q.cloth, emblem: q.emblem || null, ratio: q.ratio || null, added: q.added, done: q.done || null, rating: q.rating || 0, words: q.words || '' }, front: own(q.front), spine: own(q.spine), back: own(q.back), bare: !q.front, spineless: !q.spine, backless: !q.back, isNew: !was }); try { await this.app.L.keep(q); } catch (e) { console.warn('keep', e && e.message); } this.app.title();
  }
  async cancel() { clearTimeout(this.soon); this.hide(); await this.app.L.drop(this.was); }
  away() { const b = this.awayB, t = this.w.t; if (!this.sure) { this.sure = true; b.textContent = t('Press once more to take it off', 'اضغط مرة أخرى لإزالته'); clearTimeout(this.sureT); this.sureT = setTimeout(() => { this.sure = false; b.textContent = t('Take it off the shelf', 'أزله من الرف'); }, 8000); return; } clearTimeout(this.sureT); const id = this.q.id; this.hide(); this.app.L.away().then(() => { this.app.tell({ t: 'bookAway', id }); this.app.title(); }); }
}

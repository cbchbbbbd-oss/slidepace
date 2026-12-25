// The card of a book: its title, its author, its cover. While it is written the book itself hangs beside it and changes with every word.
import { findBook, cutOut, clothOf, promptFor } from './cut.js';
import { CLOTHS, EMBLEMS } from './reads.js';

const $ = (tag, cls, html = '') => { const e = document.createElement(tag); if (cls) e.className = cls; e.innerHTML = html; return e; };
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const day = t => { const d = new Date(t), p = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`; };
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
    this.pic = $('div', 'pic'); const one = $('div', 'step'), copy = this.copyB = $('button', 'line', t('Copy the text for ChatGPT', 'انسخ النص لـ ChatGPT')); copy.type = 'button'; copy.id = 'copyPrompt'; copy.onclick = () => this.copy(); const r1 = $('div', 'row'), r2 = $('div', 'row'); r1.append(copy); one.append($('i', '', '1'), $('p', '', t('ChatGPT paints the front and the spine in one picture.', 'يرسم ChatGPT الغلاف والكعب في صورة واحدة.')), r1);
    const second = $('div', 'step'), pick = $('label', 'line', t('Choose the picture', 'اختر الصورة')), file = this.file = $('input'); file.type = 'file'; file.accept = 'image/*'; file.multiple = true; file.id = 'pickPicture'; pick.append(file); file.onchange = () => { this.take([...file.files]); file.value = ''; }; const paste = $('button', 'line', t('Paste', 'لصق')); paste.type = 'button'; paste.id = 'pastePicture'; paste.onclick = () => this.app.paste(); second.append($('i', '', '2'), $('p', '', t('Bring the picture back. It is cut out by itself.', 'أحضر الصورة إلى هنا، وتُقص وحدها.')), r2); r2.append(pick, paste);
    this.crop = $('div', 'crop'); this.told = $('p', 'told'); this.pic.append(one, second, this.crop, this.told);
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
    const L = this.app.L, t = this.w.t; this.was = book ? { ...book } : null; this.q = book ? { ...book } : { id: newId(), title: '', author: '', pages: null, cloth: null, emblem: null, front: null, spine: null, added: Date.now(), done: null, rating: 0, words: '', r: [] }; if (!book) { this.q.cloth = CLOTHS[(L.data.books || []).length * 3 % CLOTHS.length]; this.q.emblem = EMBLEMS[(L.data.books || []).length * 5 % EMBLEMS.length]; }
    this.img = null; this.sure = false; this.picture = !!(this.q.front || !book); this.head.textContent = book ? t('This book', 'هذا الكتاب') : t('A new book', 'كتاب جديد'); this.okB.textContent = book ? t('Save', 'حفظ') : t('Put it on the shelf', 'ضعه على الرف'); this.awayB.hidden = !book; this.awayB.textContent = t('Take it off the shelf', 'أزله من الرف'); this.ti.value = this.q.title; this.au.value = this.q.author || ''; this.pg.value = this.q.pages || ''; this.says.value = this.q.words || ''; this.copyB.textContent = t('Copy the text for ChatGPT', 'انسخ النص لـ ChatGPT'); this.told.textContent = ''; this.crop.innerHTML = ''; this.el.classList.remove('missing', 'copied'); this.body.scrollTop = 0; this.paint();
    if (!await L.craft({ ...this.q, front: this.q.front, spine: this.q.spine })) return; this.el.classList.add('on'); if (!book && matchMedia('(pointer:fine)').matches) this.ti.focus({ preventScroll: true });
  }
  hide() { this.el.classList.remove('on'); document.activeElement?.blur?.(); }

  paint() {
    const q = this.q; this.byPicture.classList.toggle('now', this.picture); this.byCloth.classList.toggle('now', !this.picture); this.pic.hidden = !this.picture; this.clothE.hidden = this.picture; this.doneB.setAttribute('aria-checked', String(!!q.done)); this.on.hidden = this.after.hidden = !q.done; if (q.done) this.on.value = day(q.done);
    for (const [c, b] of this.swatches) b.classList.toggle('now', c === q.cloth); for (const [n, b] of this.emblems) b.classList.toggle('now', n === q.emblem); this.stars.forEach((b, i) => b.classList.toggle('on', i < (q.rating || 0)));
  }
  /** Something about the book is different: it is bound again as soon as he pauses. */
  changed(wait) { this.paint(); clearTimeout(this.soon); this.soon = setTimeout(() => this.app.L.rebind(this.now()), wait); }
  /** The book as it looks at this moment. */
  now() { const q = { ...this.q, title: this.q.title.trim(), author: (this.q.author || '').trim() }; if (!this.picture) { q.front = null; q.spine = null; q.ratio = null; } return q; }
  way(picture) { this.picture = picture; this.changed(0); }

  copy() {
    const t = this.w.t; if (!this.q.title.trim()) { this.missing(); return; } this.app.copy(promptFor(this.q.title.trim(), (this.q.author || '').trim())); this.copyB.textContent = t('Copied. Paste it in ChatGPT', 'نُسخ. الصقه في ChatGPT'); this.el.classList.add('copied');
  }
  missing() { this.body.scrollTop = 0; this.el.classList.remove('missing'); void this.el.offsetWidth; this.el.classList.add('missing'); this.ti.focus(); }

  // MARK: the picture

  /** One picture with both pieces on it, or two: a front and a spine. */
  async take(files) {
    const l = []; for (const f of files) { if (typeof f !== 'string' && !/^image\//.test(f.type || 'image/')) continue; const u = typeof f === 'string' ? f : URL.createObjectURL(f); try { l.push(await new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = no; i.src = u; })); } catch { /* not a picture */ } }
    if (!l.length) { if (files.length) this.told.textContent = this.w.t('This file is not a picture.', 'هذا الملف ليس صورة.'); return; } this.picture = true;
    if (l.length > 1) { const slim = i => i.naturalWidth / i.naturalHeight; l.sort((a, b) => slim(b) - slim(a)); const thin = l.filter(i => slim(i) < 0.36), wide = l.find(i => !thin.includes(i)); if (thin.length && wide) { this.img = null; this.crop.innerHTML = ''; this.put(cutOut(wide, findBook(wide).front), cutOut(thin[0], findBook(thin[0]).front)); this.told.textContent = this.w.t('A front and a spine.', 'غلاف وكعب.'); return; } }
    this.img = l[0]; this.cut = findBook(this.img); this.frames(); this.apply();
  }
  put(front, spine) { const jpg = c => c.toDataURL('image/jpeg', 0.90); this.q.front = jpg(front); this.q.ratio = Math.round(front.width / front.height * 1000) / 1000; this.q.spine = spine ? jpg(spine) : null; this.q.cloth = clothOf(front); this.fresh = true; this.changed(0); }
  apply() { const c = this.cut, t = this.w.t; this.put(cutOut(this.img, c.front), c.spine ? cutOut(this.img, c.spine) : null); this.told.textContent = c.spine ? t('Gold is the front, red the spine. Pull a corner if a frame does not fit.', 'الذهبي هو الغلاف والأحمر هو الكعب. اسحب الزاوية إذا كان الإطار غير مضبوط.') : t('Only a front was found, so the spine is lettered in gold.', 'لم أجد إلا الغلاف، فيُكتب الكعب بالذهب.'); }
  /** The picture with two frames on it that can be pulled by their corners. */
  frames() {
    const box = this.crop; box.innerHTML = ''; box.append(this.img); this.img.draggable = false; 
    for (const k of ['front', 'spine']) {
      if (!this.cut[k]) continue; const f = $('div', 'frame ' + k), lay = () => { const r = this.cut[k]; f.style.cssText = `left:${r[0] * 100}%;top:${r[1] * 100}%;width:${(r[2] - r[0]) * 100}%;height:${(r[3] - r[1]) * 100}%`; }; lay(); f.id = 'frame-' + k;
      for (const [x, y] of [[0, 1], [2, 1], [0, 3], [2, 3]]) f.append(Object.assign($('i', `h x${x} y${y}`), { corner: [x, y] }));
      f.onpointerdown = e => { e.preventDefault(); f.setPointerCapture(e.pointerId); const b = box.getBoundingClientRect(), c = e.target.corner, r0 = [...this.cut[k]], x0 = e.clientX, y0 = e.clientY; f.onpointermove = v => { const dx = (v.clientX - x0) / b.width, dy = (v.clientY - y0) / b.height, r = this.cut[k] = [...r0]; if (c) { r[c[0]] = c[0] ? clamp(r0[2] + dx, r0[0] + 0.02, 1) : clamp(r0[0] + dx, 0, r0[2] - 0.02); r[c[1]] = c[1] === 3 ? clamp(r0[3] + dy, r0[1] + 0.05, 1) : clamp(r0[1] + dy, 0, r0[3] - 0.05); } else { const mx = clamp(dx, -r0[0], 1 - r0[2]), my = clamp(dy, -r0[1], 1 - r0[3]); r[0] += mx; r[2] += mx; r[1] += my; r[3] += my; } lay(); }; f.onpointerup = f.onpointercancel = () => { f.onpointermove = f.onpointerup = f.onpointercancel = null; this.apply(); }; };
      box.append(f);
    }
  }

  // MARK: done

  async save() {
    if (!this.q.title.trim()) return this.missing(); clearTimeout(this.soon); const q = this.now(), was = this.was; if (!q.done) { q.rating = 0; q.words = ''; } this.hide();
    // first it is written down, then it flies to its place
    this.app.tell({ t: 'book', book: { id: q.id, title: q.title, author: q.author, pages: q.pages || null, cloth: q.cloth, emblem: q.emblem || null, ratio: q.ratio || null, added: q.added, done: q.done || null, rating: q.rating || 0, words: q.words || '' }, front: q.front && q.front.startsWith('data:') ? q.front : null, spine: q.spine && q.spine.startsWith('data:') ? q.spine : null, bare: !q.front, spineless: !q.spine, isNew: !was }); try { await this.app.L.keep(q); } catch (e) { console.warn('keep', e && e.message); } this.app.title();
  }
  async cancel() { clearTimeout(this.soon); this.hide(); await this.app.L.drop(this.was); }
  away() { const b = this.awayB, t = this.w.t; if (!this.sure) { this.sure = true; b.textContent = t('Press once more to take it off', 'اضغط مرة أخرى لإزالته'); clearTimeout(this.sureT); this.sureT = setTimeout(() => { this.sure = false; b.textContent = t('Take it off the shelf', 'أزله من الرف'); }, 4000); return; } clearTimeout(this.sureT); const id = this.q.id; this.hide(); this.app.L.away().then(() => { this.app.tell({ t: 'bookAway', id }); this.app.title(); }); }
}

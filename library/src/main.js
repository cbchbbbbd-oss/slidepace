// Starts the library, and talks to whoever shows it: the iPad app, or the app for Windows.
import { Library } from './library.js';
import { loadFonts, W, H, Type } from './type.js';
import { words } from './words.js';
import { hex, mix, css } from './paint.js';
import { goldInk } from './stuff.js';
import { record } from './reads.js';
import { Card } from './form.js';
import { portrait } from './arrange.js';
import { newer } from './places.js';

// the iPad app answers here, the app for Windows there; without either the page helps itself
const native = (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.library) || window.SPHost;
const $ = (tag, cls, html = '') => { const e = document.createElement(tag); if (cls) e.className = cls; e.innerHTML = html; return e; };
const icon = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
const ICONS = { close: icon('<path d="M6 6l12 12M18 6L6 18"/>'), back: icon('<path d="M4 20V5M8.5 20V8M13 20V5M4 20h16M16.2 6.2l3.6 13"/>'), shut: icon('<path d="M5 4.5h12.5A1.5 1.5 0 0 1 19 6v13.5H6.8A1.8 1.8 0 0 1 5 17.7V4.500zM5 17.700A1.800 1.800 0 0 1 6.800 15.900H19M9 8.200h6"/>'), share: icon('<path d="M12 15V4M8 7.500L12 3.500l4 4M6 11.500H5.500v9h13v-9H18"/>'), add: icon('<path d="M12 5v14M5 12h14"/>'), edit: icon('<path d="M4.500 19.500l1-4.200L16.200 4.600a1.800 1.800 0 0 1 2.500 0l.7.7a1.800 1.800 0 0 1 0 2.500L8.700 18.500z"/><path d="M14.500 6.500l3 3"/>'), arrange: icon('<path d="M12 3.200v17.600M3.200 12h17.600M9.300 5.900L12 3.200l2.700 2.700M9.300 18.100l2.700 2.700 2.700-2.700M5.900 9.300L3.200 12l2.700 2.700M18.100 9.300l2.700 2.700-2.700 2.700"/>'),
  tidy: icon('<path d="M3.500 19.500h17M5 19.500V8h3v11.500M10.200 19.500V5h3.200v14.500M15.600 19.500V9.500h3.200v10"/>'), spine: icon('<path d="M8.500 3.500h7v17h-7zM8.500 7h7M8.500 17h7"/>'), face: icon('<path d="M5.500 3.500h11.300a1.700 1.700 0 0 1 1.700 1.700v15.300h-13zM8.600 3.500v17M13.600 8.300l1.500 2.200-1.500 2.200-1.500-2.200z"/>'), flat: icon('<path d="M3.500 11.500h17v6h-17zM7 11.500v6M17 11.500v6"/>'), less: icon('<path d="M6 12h12"/>'), more: icon('<path d="M12 6v12M6 12h12"/>'), away: icon('<path d="M4 13.500v5A1.500 1.500 0 0 0 5.500 20h13a1.500 1.500 0 0 0 1.500-1.500v-5M4 13.500h4.200l1.300 2.400h5l1.300-2.400H20M12 3.500v7M9.200 7.900L12 10.700l2.800-2.800"/>'),
  cover: icon('<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M4 16l4.500-4.500 4 4L15.500 12.500 20 17"/><circle cx="15" cy="8.500" r="1.400"/>') };

let sounds = null;
function sound(n) {
  const l = { pull: ['pull'], open: ['open'], close: ['close'], flip: ['flip1', 'flip2'], lift: ['flip3'], riffle: ['riffle'], shelve: ['place1', 'place2'], tap: ['place2'], tick: ['place1'], lock: ['lock'], lamp: ['lamp'], door: ['door'] }[n]; if (!l) return; const name = l[Math.floor(Math.random() * l.length)], loud = { lift: 0.35, tap: 0.30, tick: 0.10, flip: 0.8, lamp: 0.55, door: 0.85, lock: 0.8 }[n] || 0.9;
  if (native) return native.postMessage({ t: 'sound', n: name, v: loud });
  if (window.SPLibrary.silent) return; sounds = sounds || new Map(); if (!sounds.has(name)) sounds.set(name, new Audio(`sounds/${name}.m4a`)); const a = sounds.get(name).cloneNode(); a.volume = loud; a.play().catch(() => {});
}

const cache = new Map();
function load(u) { if (!cache.has(u)) cache.set(u, new Promise((ok, no) => { const i = new Image(); i.crossOrigin = 'anonymous'; i.onload = () => (i.decode ? i.decode().catch(() => {}) : Promise.resolve()).then(() => ok(i)); i.onerror = () => { cache.delete(u); no(new Error('missing ' + u)); }; i.src = u; })); return cache.get(u); }

/** The bookcases as they were painted for him; without them the carpenter makes plain ones. */
async function cases() {
  try {
    const h = await fetch('hall/hall.json').then(r => r.ok ? r.json() : null); if (!h) return {}; const get = n => n ? load('hall/' + n).catch(() => null) : null, [first, second, wood, wood2] = await Promise.all([get(h.first), get(h.second), get(h.wood), get(h.wood2)]);
    return first ? { first, second, layout: h.layout, layout2: h.layout2, ...(wood ? { wood } : {}), ...(second && wood2 ? { wood2 } : {}) } : {};
  } catch { return {}; }
}

class App {
  constructor() { this.tell = m => { if (native) native.postMessage(m); dispatchEvent(new CustomEvent('library', { detail: m })); }; }

  async start() {
    const [d, names] = await Promise.all([fetch('data.json').then(r => r.json()), fetch('names.json').then(r => r.json()), loadFonts()]); this.d = d; const data = d.data || d, w = this.w = words(data.lang);
    this.data = data; document.documentElement.dir = w.ar ? 'rtl' : 'ltr'; document.documentElement.lang = data.lang; this.ui();
    const quality = +(new URLSearchParams(location.search).get('q') || d.quality || 1);
    this.L = new Library(document.getElementById('stage'), { data, names, load, pictures: d.pictures || {}, scenes: d.scenes || [], places: d.places || {}, quality, calm: !!d.calm, tiles: { ...(await cases()), paper: await load('paper.jpg'), cloth: await load('cloth.jpg') }, tell: m => this.heard(m) });
    this.L.pageScale = d.pageScale || 2; this.L.onDrawer = p => this.L.arranging && p.y > innerHeight - this.drawerE.offsetHeight + 6; await this.L.build(); document.body.classList.add('lit'); this.title(); this.tell({ t: 'ready' });
    if (d.side) { this.L.side = Math.min(1, d.side); this.L.frame(true); this.title(); } await this.L.enter(d.gate || (d.quick ? 'ajar' : 'gate')); if (d.open) { const b = [...this.L.books, ...this.L.reads].find(b => b.v.key === d.open); if (b) this.L.take(b); } else if (d.add) this.addBook();
    addEventListener('keydown', e => { if (this.card.open) { if (e.key === 'Escape') this.card.cancel(); return; } if (this.menu.classList.contains('on')) { if (e.key === 'Escape') this.menu.classList.remove('on'); return; } const busy = this.L.arranging; this.L.key(e.key); if (e.key === 'Escape' && this.L.state === 'shelf' && !busy) this.tell({ t: 'close' }); });
    document.addEventListener('paste', e => { if (!this.card.open) return; const l = [...(e.clipboardData?.files || [])].filter(f => /^image\//.test(f.type)); if (l.length) { e.preventDefault(); this.card.take(l); } });
    document.addEventListener('visibilitychange', () => { if (!document.hidden) this.L.stage.wake(1); });
    // a page at rest stirs as soon as a finger touches it, whatever it touches
    addEventListener('pointerdown', () => this.L.stage.wake(1), { capture: true, passive: true });
    // when a button was pressed last; and one that was pressed from `tapped` is not pressed a second time by a click that comes late
    addEventListener('click', e => { const b = e.target.closest && e.target.closest('button'), q = this.echo; if (e.isTrusted && q && b === q.b && performance.now() < q.until) { this.echo = null; e.stopImmediatePropagation(); e.preventDefault(); return; } this.pressed = performance.now(); }, true);
  }

  /** The iPad saw a finger tap here. WebKit on iPadOS 26 does not always tell the page, so a button that has heard nothing a moment later is pressed from here. */
  tapped(x, y) {
    const at = performance.now(), e = document.elementFromPoint(x, y), b = e && e.closest('button'); if (!b || b.disabled) return;
    setTimeout(() => { if (this.pressed > at - 250 || !b.isConnected) return; this.echo = { b, until: performance.now() + 1500 }; this.tell({ t: 'echo', id: b.id || b.textContent }); b.click(); }, 300);
  }

  // MARK: what stands around the books

  ui() {
    const w = this.w, u = this.u = $('div', 'ui'), btn = (id, i, label, f) => { const b = $('button', 'b ' + id, ICONS[i]); b.setAttribute('aria-label', label); b.id = id; b.onclick = e => { e.stopPropagation(); f(); }; return b; };
    this.head = $('div', 'head', `<h1 id="libraryTitle"></h1><p id="librarySub"></p>`); const left = $('div', 'left'), right = $('div', 'right');
    left.append(btn('toShelf', 'back', w.t('Back on the shelf', 'أعده إلى الرف'), () => this.L.putBack()), btn('shutBook', 'shut', w.t('Close the book', 'أغلق الكتاب'), () => this.L.shut()));
    const add = btn('addBook', 'add', w.t('Add a book', 'أضف كتابًا'), () => this.addBook()); add.classList.add('wide'); add.append($('span', '', w.t('Add a book', 'أضف كتابًا'))); const wide = (id, i, text, f) => { const b = btn(id, i, text, f); b.classList.add('wide'); b.append($('span', '', text)); return b; };
    right.append(add, btn('editBook', 'edit', w.t('Change this book', 'عدّل هذا الكتاب'), () => { const b = this.L.b; if (b && b.read && this.L.state === 'closed') this.card.show(b.read); }), btn('changeCover', 'cover', w.t('Change the cover', 'غيّر الغلاف'), () => this.tell({ t: 'cover', key: this.L.b.v.key })), btn('shareBook', 'share', w.t('Share', 'مشاركة'), () => this.menu.classList.toggle('on')), wide('arrange', 'arrange', w.t('Arrange', 'رتّب'), () => this.L.begin(true)), wide('tidy', 'tidy', w.t('Tidy up by itself', 'رتّبها وحدها'), () => this.tidy()), this.doneB = $('button', 'gold', w.t('Done', 'تم')), btn('leave', 'close', w.t('Leave the library', 'اخرج من المكتبة'), () => this.tell({ t: 'close' }))); this.doneB.id = 'arranged'; this.doneB.onclick = e => { e.stopPropagation(); this.L.begin(false); };
    this.note = $('div', 'note'); this.note.id = 'note'; this.hint = $('div', 'hint'); this.hint.id = 'hint'; this.chapters = $('nav', 'chapters'); this.menu = $('div', 'menu'); this.word = $('div', 'word', '<h2></h2><p class="by"></p><p class="how"></p>'); this.word.id = 'aboutBook'; this.now = $('button', 'gold', ''); this.now.id = 'readNow'; this.now.onclick = e => { e.stopPropagation(); const b = this.L.b; if (b && b.read) this.tell({ t: 'read', id: b.v.key, title: b.v.name }); };
    this.sides = $('nav', 'sides'); this.tabs = [w.t('The months', 'الأشهر'), w.t('Books I read', 'كتب أقرؤها')].map((n, i) => { const b = $('button', '', n); b.id = 'side-' + i; b.onclick = e => { e.stopPropagation(); this.L.go(i); }; this.sides.append(b); return b; }); this.card = new Card(this); this.drawer(); this.toolbox();
    for (const [id, a] of [['spread', w.t('These two pages', 'هاتان الصفحتان')], ['story', w.t('For a story', 'كقصة (ستوري)')], ['chapter', w.t('This chapter, as a PDF', 'هذا الفصل كملف PDF')], ['book', w.t('The whole book, as a PDF', 'الكتاب كله كملف PDF')]]) { const b = $('button', '', a); b.id = 'share-' + id; b.onclick = () => { this.menu.classList.remove('on'); this.share(id); }; this.menu.append(b); }
    u.append(this.head, left, right, this.note, this.hint, this.chapters, this.word, this.now, this.sides, this.drawerE, this.tools, this.menu, this.card.el); document.body.append(u); u.dataset.state = 'busy';
  }
  // MARK: arranging

  /** The drawer below the shelves: what he has won and has not put anywhere. */
  drawer() {
    const w = this.w, d = this.drawerE = $('div', 'drawer'), l = this.lying = $('div', 'things'); d.id = 'drawer'; d.append($('div', 'plate', `<b>${w.t('What you have won', 'ما فزت به')}</b><i></i>`), l);
    l.onpointerdown = e => {
      const el = e.target.closest('.thing'); if (!el || this.L.hand) return; const id = el.dataset.id, x0 = e.clientX, y0 = e.clientY; let out = false, gone = false, moved = false; if (e.pointerType === 'mouse') el.setPointerCapture(e.pointerId);
      const take = async v => { out = true; el.classList.add('out'); const ok = await this.L.fetch(id, this.L.at(v)); if (!ok) el.classList.remove('out'); else if (gone) this.L.letGo(true); }, move = v => { if (v.pointerId !== e.pointerId) return; const dx = v.clientX - x0, dy = v.clientY - y0; if (Math.hypot(dx, dy) > 8) moved = true; if (!out && -dy > 12 && -dy > Math.abs(dx) * 0.6) take(v); else if (out) this.L.carry(this.L.at(v)); }, up = v => { if (v.pointerId !== e.pointerId) return; removeEventListener('pointermove', move); removeEventListener('pointerup', up); removeEventListener('pointercancel', up); gone = true; if (out) { if (this.L.hand) this.L.letGo(v.type === 'pointercancel'); } else if (!moved && v.type === 'pointerup') this.L.fetch(id); };
      addEventListener('pointermove', move); addEventListener('pointerup', up); addEventListener('pointercancel', up);
    };
  }
  /** Lays into the drawer what belongs there now. */
  async lay() {
    const w = this.w, L = this.L, l = L.drawer(), have = new Map([...this.lying.children].map(e => [e.dataset.id, e])), i = this.drawerE.querySelector('.plate i'); i.textContent = l.length ? w.t('Pull one out, onto a shelf', 'اسحب أي واحدة إلى الرف') : w.t('Everything stands on the shelves', 'كلها على الرفوف');
    for (const [id, e] of have) if (!l.some(t => t.id === id)) e.remove();
    for (const [n, t] of l.entries()) { let e = have.get(t.id); if (!e) { e = $('button', 'thing', `<span></span>`); e.type = 'button'; e.dataset.id = t.id; e.id = t.id.replace(/[^\w-]/g, '-'); e.setAttribute('aria-label', t.a.title); e.querySelector('span').textContent = t.a.title; L.P.art(t.a.icon).then(img => { if (img) e.prepend(portrait(img, t.framed, 176)); }); } e.classList.remove('out'); if (this.lying.children[n] !== e) this.lying.insertBefore(e, this.lying.children[n] || null); }
  }
  /** What can be done with the one that is chosen. */
  toolbox() {
    const w = this.w, d = this.tools = $('div', 'tools'), b = (id, i, label, f) => { const x = $('button', '', ICONS[i]); x.type = 'button'; x.id = id; x.setAttribute('aria-label', label); x.title = label; x.onclick = e => { e.stopPropagation(); f(); }; d.append(x); return x; }; d.id = 'tools'; this.poses = [['spine', w.t('Its back to you', 'كعبه إليك')], ['face', w.t('Its cover to you', 'غلافه إليك')], ['flat', w.t('Lying down', 'ممدد')]].map(([p, n]) => [p, b('pose-' + p, p, n, () => this.L.turnTo(p))]);
    this.sizes = [b('smaller', 'less', w.t('Smaller', 'أصغر'), () => this.L.resize(1 / 1.1)), b('larger', 'more', w.t('Larger', 'أكبر'), () => this.L.resize(1.1)), b('putAway', 'away', w.t('Into the drawer', 'إلى الدرج'), () => this.L.chosen && this.L.stash(this.L.chosen))];
  }
  chosen(m) {
    const d = this.tools; d.classList.toggle('on', !!m.id); if (!m.id) { this.note.classList.remove('on'); return; } for (const [p, b] of this.poses) { b.hidden = m.kind !== 'book'; b.classList.toggle('now', p === m.pose); } for (const b of this.sizes) b.hidden = m.kind !== 'thing';
    const h = 56, wide = m.kind === 'book' ? 168 : 168, y = m.y - h - 12 > 62 ? m.y - h - 12 : Math.min(m.foot + 14, innerHeight - this.drawerE.offsetHeight - h - 8); d.style.left = Math.max(10, Math.min(innerWidth - wide - 10, m.x - wide / 2)) + 'px'; d.style.top = y + 'px';
  }
  /** Everything back to where it finds its place by itself; it is asked for twice. */
  tidy() { const b = document.getElementById('tidy').querySelector('span'), w = this.w; if (!this.sure) { this.sure = true; b.textContent = w.t('Press again to tidy up', 'اضغط مرة أخرى'); clearTimeout(this.sureT); this.sureT = setTimeout(() => { this.sure = false; b.textContent = w.t('Tidy up by itself', 'رتّبها وحدها'); }, 5000); return; } clearTimeout(this.sureT); this.sure = false; b.textContent = w.t('Tidy up by itself', 'رتّبها وحدها'); this.L.tidy(); }
  /** Something was moved on the other device. */
  places(p) { return this.L && this.L.map ? this.L.moved(p) : false; }
  /** New books, new pictures or new prizes came from the other device: the data is read once more, and only what is different changes. While he is busy it waits. */
  async again() {
    const L = this.L; if (!L || !L.map || this.reading || L.state !== 'shelf' || L.hand || L.entering || this.card.open) { this.more = true; return; } this.reading = true; this.more = false;
    try { const d = await fetch('data.json?' + Date.now()).then(r => r.json()), old = L.pictures; this.data = L.data = d.data || d; L.places = newer(L.places, d.places || {}); L.pictures = d.pictures || {}; L.won(); await L.arrange(); for (const k of Object.keys({ ...old, ...L.pictures })) if (old[k] !== L.pictures[k]) await L.recover(k); this.title(); if (L.arranging) this.lay(); } catch (e) { console.warn('again', e && e.message); } finally { this.reading = false; }
  }

  /** What stands above the shelf: the months, or the books he reads. */
  title() {
    const w = this.w, L = this.L, side = L.side, h = document.getElementById('libraryTitle'), p = document.getElementById('librarySub'); this.tabs.forEach((b, i) => b.classList.toggle('now', i === side)); this.u.dataset.side = side; if (L.arranging) { h.textContent = w.t('Arrange the shelves', 'رتّب الرفوف'); p.textContent = w.t('Hold anything and put it where you like', 'أمسك أي شيء وضعه حيث تحب'); return; }
    const count = n => w.ar ? (n === 1 ? 'كتاب واحد' : n === 2 ? 'كتابان' : n < 11 ? n + ' كتب' : n + ' كتابًا') : `${w.cap(w.say(n))} ${n === 1 ? 'book' : 'books'}`;
    if (!side) { const l = L.volumes.filter(v => !v.sealed), sec = l.reduce((n, v) => n + v.r.sec, 0); h.textContent = w.t('Library', 'المكتبة'); p.textContent = w.t(`${count(l.length)}, ${w.long(sec)} of study`, `${count(l.length)}، ${w.long(sec)} من الدراسة`); return; }
    const l = this.data.books || [], sec = l.reduce((n, q) => n + record(q, this.data.now).sec, 0), done = l.filter(q => q.done).length; h.textContent = w.t('Books I read', 'كتب أقرؤها'); p.textContent = !l.length ? w.t('An empty shelf is a promise', 'الرف الفارغ وعد') : [count(l.length), done ? w.t(`${w.say(done)} finished`, `أنهيت ${w.num(done)}`) : '', sec ? w.t(`${w.long(sec)} of reading`, `${w.long(sec)} من القراءة`) : ''].filter(Boolean).join(w.t(', ', '، '));
  }
  addBook() { if (this.L.state === 'shelf' && !this.card.open) { const go = () => this.card.show(); this.L.side === 1 ? go() : this.L.go(1).then(go); } }
  /** The words under a book he holds. */
  about(b) {
    const w = this.w, q = b.read, R = record(q, this.data.now), [h, by, how] = this.word.children; h.textContent = q.title; by.textContent = q.author || ''; h.dir = by.dir = 'auto';
    how.textContent = [R.sec ? w.dur(R.sec) : '', R.at && q.pages && !q.done ? w.t(`page ${w.num(R.at)} of ${w.num(q.pages)}`, `صفحة ${w.num(R.at)} من ${w.num(q.pages)}`) : '', q.done ? w.t(`finished on ${w.dayMonth(new Date(q.done))}`, `انتهى ${w.dayMonth(new Date(q.done))}`) : ''].filter(Boolean).join('  ·  ') || w.t('Not begun yet', 'لم يبدأ بعد'); this.now.textContent = q.done ? w.t('Read it again', 'اقرأه مرة أخرى') : R.sec ? w.t('Go on reading', 'أكمل القراءة') : w.t('Read now', 'أقرأ الآن');
  }

  heard(m) {
    const w = this.w; if (m.t === 'sound') return sound(m.n);
    if (m.t === 'arranging') { this.u.dataset.arrange = m.on ? '1' : ''; this.L.under = this.drawerE.offsetHeight + 44; if (m.on) this.lay(); this.title(); return; }
    if (m.t === 'chosen') return this.chosen(m); if (m.t === 'drawer') { this.lay(); return; } if (m.t === 'over') { this.drawerE.classList.toggle('over', m.drawer); return; } if (m.t === 'carry') { this.u.classList.toggle('carry', m.on); if (!m.on) this.lay(); return; } if (m.t === 'nospace') return this.say(w.t('There is no room for it here', 'لا يوجد له مكان هنا'));
    if (m.t === 'state') { this.u.dataset.state = m.state; this.menu.classList.remove('on'); this.u.dataset.kind = this.L && this.L.b && this.L.b.read ? 'read' : 'month'; if (m.state === 'closed') { if (this.L.b.read) this.about(this.L.b); else this.hint.textContent = w.t('Take the cover by its edge and open it', 'أمسك طرف الغلاف وافتحه'); } if (m.state === 'shelf' || m.state === 'walking') this.title(); if (m.state === 'shelf' && this.more) setTimeout(() => this.again(), 60); }
    if (m.t === 'page') { this.u.dataset.state = 'open'; this.marks(m); try { localStorage.setItem('page:' + m.key, m.spread); } catch (e) { /* only a convenience */ } }
    if (m.t === 'later') this.say(w.t(`${w.monthName(m.start)} opens on ${w.dayMonth(m.start)}`, `يُفتح ${w.monthName(m.start)} يوم ${w.dayMonth(m.start)}`));
    if (m.t === 'thing') this.say(m.title + (m.at ? `  ·  ${w.dayMonth(new Date(m.at))}` : '')); if (m.t === 'add') { this.addBook(); return; }
    if (m.t === 'outside' || m.t === 'turned') return; this.tell(m);
  }
  say(s) { this.note.textContent = s; this.note.classList.add('on'); clearTimeout(this.noteT); this.noteT = setTimeout(() => this.note.classList.remove('on'), 2600); }
  /** The chapters as numerals below the book; the one that lies open is lit. */
  marks(m) {
    const w = this.w, B = this.L.b.bound; this.u.dataset.kind = this.L.b.read ? 'read' : 'month'; if (this.marked !== m.key) { this.marked = m.key; this.chapters.innerHTML = ''; for (const c of B.chapters) { const b = $('button', c.open ? '' : 'later', w.ar ? String(c.n) : w.roman[c.n]); b.id = 'chapter-' + c.n; b.setAttribute('aria-label', w.chapterNo(c.n)); if (c.open) b.onclick = () => this.L.chapter(c.n); else b.disabled = true; this.chapters.append(b); } }
    [...this.chapters.children].forEach((b, i) => b.classList.toggle('now', i + 1 === m.chapter)); this.u.style.setProperty('--at', m.spread / Math.max(1, m.of));
  }

  // MARK: giving it away

  /** Two pages as they lie in the light, on one picture. */
  async spread(B, k, S = 1.6) {
    const rtl = B.rtl ?? B.words.ar, a = B.pages[k * 2], b = B.pages[k * 2 + 1], c = document.createElement('canvas'); c.width = 2 * W * S; c.height = H * S; const g = c.getContext('2d'), two = a && a.double ? a : null;
    if (two) { g.setTransform(S, 0, 0, S, 0, 0); await two.draw(g); } else for (const [i, p] of [[rtl ? 1 : 0, a], [rtl ? 0 : 1, b]]) { const o = document.createElement('canvas'); o.width = W * S; o.height = H * S; const h = o.getContext('2d'); h.scale(S, S); await p.draw(h, i ? 'r' : 'l'); g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(o, i * W * S, 0); o.width = 0; }
    g.setTransform(S, 0, 0, S, 0, 0); g.globalCompositeOperation = 'multiply'; g.fillStyle = g.createPattern(await load('paper.jpg'), 'repeat'); g.fillRect(0, 0, 2 * W, H); const dark = two || (a && a.bare), f = g.createLinearGradient(0, 0, 2 * W, 0); for (const [x, v] of [[0, 0.05], [0.12, 0], [0.40, 0], [0.475, 0.08], [0.5, 0.36], [0.525, 0.08], [0.60, 0], [0.88, 0], [1, 0.05]]) f.addColorStop(x, dark ? `rgba(0,0,0,${v})` : `rgba(74,46,22,${v})`); g.globalCompositeOperation = 'source-over'; g.fillStyle = f; g.fillRect(0, 0, 2 * W, H);
    if (B.f && B.f !== 1) { const n = document.createElement('canvas'); n.width = Math.round(c.width * B.f); n.height = c.height; const q = n.getContext('2d'); q.imageSmoothingQuality = 'high'; q.drawImage(c, 0, 0, n.width, n.height); c.width = 0; return n; }
    return c;
  }
  /** Upright, for a story: the pages on the cloth of the book, its name in gold. */
  async story(b, k) {
    const c = document.createElement('canvas'); c.width = 1080; c.height = 1920; const g = c.getContext('2d'), B = b.bound, w = this.w, col = hex(b.v.cloth), q = g.createRadialGradient(540, 860, 200, 540, 960, 1300); q.addColorStop(0, css(mix(col, [255, 220, 170], 0.16))); q.addColorStop(1, css(mix(col, [8, 6, 10], 0.62))); g.fillStyle = q; g.fillRect(0, 0, 1080, 1920);
    g.globalAlpha = 0.35; g.globalCompositeOperation = 'overlay'; g.fillStyle = g.createPattern(await load('cloth.jpg'), 'repeat'); g.fillRect(0, 0, 1080, 1920); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; const gold = goldInk(g, 0, 120, 0, 420); g.strokeStyle = gold; g.lineWidth = 3; g.strokeRect(38, 38, 1004, 1844); g.lineWidth = 1.2; g.strokeRect(50, 50, 980, 1820);
    const T = new Type(g, { rtl: w.ar, ink: '#f0d9a4' }); T.left = 90; T.width = 900; T.line(B.month.toUpperCase(), 450, 176, { f: 'caps', s: 30, track: 10, a: 'center', c: gold }); T.block(B.name, 0, 206, 900, { f: 'title', s: 78, lead: 1.10, a: 'center', most: 2, c: gold });
    const two = B.pages[k * 2] && B.pages[k * 2].double, s = await this.spread(B, k, 1.7), put = (sx, sw, x, y, pw, turn) => { const ph = pw * s.height / sw; g.save(); g.translate(x, y); g.rotate(turn); g.save(); g.shadowColor = 'rgba(0,0,0,.60)'; g.shadowBlur = 60; g.shadowOffsetY = 26; g.fillStyle = '#000'; g.fillRect(-pw / 2, -ph / 2, pw, ph); g.restore(); g.imageSmoothingQuality = 'high'; g.drawImage(s, sx, 0, sw, s.height, -pw / 2, -ph / 2, pw, ph); g.restore(); };
    // two loose leaves, laid down by hand
    if (two) put(0, s.width, 540, 900, 960, -0.012); else { put(0, s.width / 2, 374, 818, 610, -0.052); put(s.width / 2, s.width / 2, 704, 1286, 610, 0.040); }
    const ch = B.chapters.filter(x => x.open && x.first <= k * 2 + 1).at(-1); if (ch) T.block(ch.title, 60, two ? 1330 : 1748, 780, { f: 'italic', s: 34, lead: 1.35, a: 'center', most: 2, c: '#f3e3c3' }); return c;
  }
  async share(what) {
    const L = this.L, b = L.b, w = this.w; if (!b || !b.bound || this.sharing) return; this.sharing = true; const B = b.bound, k = b.spread, name = (b.read ? b.v.name : `${b.v.key} ${b.v.en}`).replace(/[^\p{L}\p{N} -]/gu, '').trim() || 'Book', jpg = c => c.toDataURL('image/jpeg', 0.92);
    try {
      if (what === 'spread' || what === 'story') { const c = what === 'story' ? await this.story(b, k) : await this.spread(B, k, 2); this.tell({ t: 'share', kind: 'image', name: name + (what === 'story' ? ' story' : ` ${k * 2}`), files: [jpg(c)] }); return; }
      const ch = B.chapters.filter(x => x.open && x.first <= k * 2 + 1).at(-1) || B.chapters[0] || { n: 0, first: 0 }, next = B.chapters.find(x => x.open && x.n === ch.n + 1), from = what === 'book' ? 0 : ch.first / 2, to = what === 'book' ? B.spreads - 1 : (next ? next.first : B.pages.length - 4) / 2 - 1;
      if (what === 'book') this.tell({ t: 'pdf', part: 'begin', name, n: to - from + 1, cover: b.cover ? await b.cover() : null }); else this.tell({ t: 'pdf', part: 'begin', name: `${name} ${ch.n}`, n: to - from + 1, cover: null });
      for (let i = from; i <= to; i++) { this.say(w.t(`Printing ${i - from + 1} of ${to - from + 1}`, `تُطبع ${i - from + 1} من ${to - from + 1}`)); const c = await this.spread(B, i, 1.6); this.tell({ t: 'pdf', part: 'page', i: i - from, jpg: jpg(c) }); c.width = 0; await new Promise(r => setTimeout(r, 0)); }
      this.tell({ t: 'pdf', part: 'end' });
    } catch (e) { console.warn('share', e); this.tell({ t: 'error', text: String(e && e.message) }); } finally { this.sharing = false; }
  }
  /** A picture from the clipboard, for the card of a book. */
  async paste() {
    if (native) return this.tell({ t: 'paste' });
    try { for (const i of await navigator.clipboard.read()) { const t = i.types.find(x => x.startsWith('image/')); if (t) return this.card.take([await i.getType(t)]); } } catch { /* not allowed, or nothing there */ } this.pasted(null);
  }
  /** What the clipboard held: an address of a picture, or nothing. */
  pasted(u) { if (u) this.card.take([u]); else this.card.told.textContent = this.w.t('There is no picture to paste. Copy it in ChatGPT first.', 'لا توجد صورة للصقها. انسخها من ChatGPT أولًا.'); }
  copy(text) { if (native) this.tell({ t: 'copy', text }); else navigator.clipboard?.writeText(text).catch(() => {}); }
  /** He has chosen another picture for a cover. */
  async cover(key, url) { cache.delete(url); this.L.pictures[key] = url; await this.L.recover(key); }
}
window.SPLibrary = new App(); window.SPLibrary.start().catch(e => { console.error(e); window.SPLibrary.tell({ t: 'error', text: String((e && e.stack) || e) }); });

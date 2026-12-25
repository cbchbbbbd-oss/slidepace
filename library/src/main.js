// Starts the library, and talks to whoever shows it: the iPad app, or the app for Windows.
import { Library } from './library.js';
import { loadFonts, W, H, Type } from './type.js';
import { words } from './words.js';
import { hex, mix, css } from './paint.js';
import { goldInk } from './stuff.js';

const native = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.library;
const $ = (tag, cls, html = '') => { const e = document.createElement(tag); if (cls) e.className = cls; e.innerHTML = html; return e; };
const icon = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
const ICONS = { close: icon('<path d="M6 6l12 12M18 6L6 18"/>'), back: icon('<path d="M4 20V5M8.5 20V8M13 20V5M4 20h16M16.2 6.2l3.6 13"/>'), shut: icon('<path d="M5 4.5h12.5A1.5 1.5 0 0 1 19 6v13.5H6.8A1.8 1.8 0 0 1 5 17.7V4.500zM5 17.700A1.800 1.800 0 0 1 6.800 15.900H19M9 8.200h6"/>'), share: icon('<path d="M12 15V4M8 7.500L12 3.500l4 4M6 11.500H5.500v9h13v-9H18"/>'), cover: icon('<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M4 16l4.500-4.500 4 4L15.500 12.500 20 17"/><circle cx="15" cy="8.500" r="1.400"/>') };

let sounds = null;
function sound(n) {
  const l = { pull: ['pull'], open: ['open'], close: ['close'], flip: ['flip1', 'flip2'], lift: ['flip3'], riffle: ['riffle'], shelve: ['place1', 'place2'], tap: ['place2'] }[n]; if (!l) return; const name = l[Math.floor(Math.random() * l.length)], loud = { lift: 0.35, tap: 0.30, flip: 0.8 }[n] || 0.9;
  if (native) return native.postMessage({ t: 'sound', n: name, v: loud });
  if (window.SPLibrary.silent) return; sounds = sounds || new Map(); if (!sounds.has(name)) sounds.set(name, new Audio(`sounds/${name}.m4a`)); const a = sounds.get(name).cloneNode(); a.volume = loud; a.play().catch(() => {});
}

const cache = new Map();
function load(u) { if (!cache.has(u)) cache.set(u, new Promise((ok, no) => { const i = new Image(); i.crossOrigin = 'anonymous'; i.onload = () => (i.decode ? i.decode().catch(() => {}) : Promise.resolve()).then(() => ok(i)); i.onerror = () => { cache.delete(u); no(new Error('missing ' + u)); }; i.src = u; })); return cache.get(u); }

class App {
  constructor() { this.tell = m => { if (native) native.postMessage(m); dispatchEvent(new CustomEvent('library', { detail: m })); }; }

  async start() {
    const [d, names] = await Promise.all([fetch('data.json').then(r => r.json()), fetch('names.json').then(r => r.json()), loadFonts()]); this.d = d; const data = d.data || d, w = this.w = words(data.lang);
    document.documentElement.dir = w.ar ? 'rtl' : 'ltr'; document.documentElement.lang = data.lang; this.ui();
    const quality = +(new URLSearchParams(location.search).get('q') || d.quality || 1);
    this.L = new Library(document.getElementById('stage'), { data, names, load, pictures: d.pictures || {}, scenes: d.scenes || [], quality, calm: !!d.calm, tiles: { paper: await load('paper.jpg'), cloth: await load('cloth.jpg') }, tell: m => this.heard(m) });
    this.L.pageScale = d.pageScale || 2; await this.L.build(); document.body.classList.add('lit'); this.title(); this.tell({ t: 'ready' });
    await this.L.enter(d.quick); if (d.open) { const b = this.L.books.find(b => b.v.key === d.open); if (b) this.L.take(b); }
    addEventListener('keydown', e => { if (this.menu.classList.contains('on')) { if (e.key === 'Escape') this.menu.classList.remove('on'); return; } this.L.key(e.key); if (e.key === 'Escape' && this.L.state === 'shelf') this.tell({ t: 'close' }); });
    document.addEventListener('visibilitychange', () => { if (!document.hidden) this.L.stage.wake(1); });
  }

  // MARK: what stands around the books

  ui() {
    const w = this.w, u = this.u = $('div', 'ui'), btn = (id, i, label, f) => { const b = $('button', 'b ' + id, ICONS[i]); b.setAttribute('aria-label', label); b.id = id; b.onclick = e => { e.stopPropagation(); f(); }; return b; };
    this.head = $('div', 'head', `<h1 id="libraryTitle"></h1><p id="librarySub"></p>`); const left = $('div', 'left'), right = $('div', 'right');
    left.append(btn('toShelf', 'back', w.t('Back on the shelf', 'أعده إلى الرف'), () => this.L.putBack()), btn('shutBook', 'shut', w.t('Close the book', 'أغلق الكتاب'), () => this.L.shut()));
    right.append(btn('changeCover', 'cover', w.t('Change the cover', 'غيّر الغلاف'), () => this.tell({ t: 'cover', key: this.L.b.v.key })), btn('shareBook', 'share', w.t('Share', 'مشاركة'), () => this.menu.classList.toggle('on')), btn('leave', 'close', w.t('Leave the library', 'اخرج من المكتبة'), () => this.tell({ t: 'close' })));
    this.note = $('div', 'note'); this.note.id = 'note'; this.hint = $('div', 'hint'); this.hint.id = 'hint'; this.chapters = $('nav', 'chapters'); this.menu = $('div', 'menu');
    for (const [id, a] of [['spread', w.t('These two pages', 'هاتان الصفحتان')], ['story', w.t('For a story', 'كقصة (ستوري)')], ['chapter', w.t('This chapter, as a PDF', 'هذا الفصل كملف PDF')], ['book', w.t('The whole book, as a PDF', 'الكتاب كله كملف PDF')]]) { const b = $('button', '', a); b.id = 'share-' + id; b.onclick = () => { this.menu.classList.remove('on'); this.share(id); }; this.menu.append(b); }
    u.append(this.head, left, right, this.note, this.hint, this.chapters, this.menu); document.body.append(u); u.dataset.state = 'busy';
  }
  title() { const w = this.w, l = this.L.volumes.filter(v => !v.sealed), sec = l.reduce((n, v) => n + v.r.sec, 0); document.getElementById('libraryTitle').textContent = w.t('Library', 'المكتبة'); document.getElementById('librarySub').textContent = w.t(`${w.cap(w.say(l.length))} ${l.length === 1 ? 'book' : 'books'}, ${w.long(sec)}`, `${l.length === 1 ? 'كتاب واحد' : l.length === 2 ? 'كتابان' : l.length < 11 ? l.length + ' كتب' : l.length + ' كتابًا'}، ${w.long(sec)}`); }

  heard(m) {
    const w = this.w; if (m.t === 'sound') return sound(m.n);
    if (m.t === 'state') { this.u.dataset.state = m.state; this.menu.classList.remove('on'); if (m.state === 'closed') this.hint.textContent = w.t('Take the cover by its edge and open it', 'أمسك طرف الغلاف وافتحه'); if (m.state === 'shelf') this.title(); }
    if (m.t === 'page') { this.u.dataset.state = 'open'; this.marks(m); try { localStorage.setItem('page:' + m.key, m.spread); } catch (e) { /* only a convenience */ } }
    if (m.t === 'later') this.say(w.t(`${w.monthName(m.start)} opens on ${w.dayMonth(m.start)}`, `يُفتح ${w.monthName(m.start)} يوم ${w.dayMonth(m.start)}`));
    if (m.t === 'outside') return; this.tell(m);
  }
  say(s) { this.note.textContent = s; this.note.classList.add('on'); clearTimeout(this.noteT); this.noteT = setTimeout(() => this.note.classList.remove('on'), 2600); }
  /** The chapters as numerals below the book; the one that lies open is lit. */
  marks(m) {
    const w = this.w, B = this.L.b.bound; if (this.marked !== m.key) { this.marked = m.key; this.chapters.innerHTML = ''; for (const c of B.chapters) { const b = $('button', c.open ? '' : 'later', w.ar ? String(c.n) : w.roman[c.n]); b.id = 'chapter-' + c.n; b.setAttribute('aria-label', w.chapterNo(c.n)); if (c.open) b.onclick = () => this.L.chapter(c.n); else b.disabled = true; this.chapters.append(b); } }
    [...this.chapters.children].forEach((b, i) => b.classList.toggle('now', i + 1 === m.chapter)); this.u.style.setProperty('--at', m.spread / Math.max(1, m.of));
  }

  // MARK: giving it away

  /** Two pages as they lie in the light, on one picture. */
  async spread(B, k, S = 1.6) {
    const rtl = B.words.ar, a = B.pages[k * 2], b = B.pages[k * 2 + 1], c = document.createElement('canvas'); c.width = 2 * W * S; c.height = H * S; const g = c.getContext('2d'), two = a && a.double ? a : null;
    if (two) { g.setTransform(S, 0, 0, S, 0, 0); await two.draw(g); } else for (const [i, p] of [[rtl ? 1 : 0, a], [rtl ? 0 : 1, b]]) { const o = document.createElement('canvas'); o.width = W * S; o.height = H * S; const h = o.getContext('2d'); h.scale(S, S); await p.draw(h, i ? 'r' : 'l'); g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(o, i * W * S, 0); o.width = 0; }
    g.setTransform(S, 0, 0, S, 0, 0); g.globalCompositeOperation = 'multiply'; g.fillStyle = g.createPattern(await load('paper.jpg'), 'repeat'); g.fillRect(0, 0, 2 * W, H); const dark = two || (a && a.bare), f = g.createLinearGradient(0, 0, 2 * W, 0); for (const [x, v] of [[0, 0.05], [0.12, 0], [0.40, 0], [0.475, 0.08], [0.5, 0.36], [0.525, 0.08], [0.60, 0], [0.88, 0], [1, 0.05]]) f.addColorStop(x, dark ? `rgba(0,0,0,${v})` : `rgba(74,46,22,${v})`); g.globalCompositeOperation = 'source-over'; g.fillStyle = f; g.fillRect(0, 0, 2 * W, H);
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
    const L = this.L, b = L.b, w = this.w; if (!b || !b.bound || this.sharing) return; this.sharing = true; const B = b.bound, k = b.spread, name = `${b.v.key} ${b.v.en}`.replace(/[^A-Za-z0-9 -]/g, ''), jpg = c => c.toDataURL('image/jpeg', 0.92);
    try {
      if (what === 'spread' || what === 'story') { const c = what === 'story' ? await this.story(b, k) : await this.spread(B, k, 2); this.tell({ t: 'share', kind: 'image', name: name + (what === 'story' ? ' story' : ` ${k * 2}`), files: [jpg(c)] }); return; }
      const ch = B.chapters.filter(x => x.open && x.first <= k * 2 + 1).at(-1) || B.chapters[0], next = B.chapters.find(x => x.open && x.n === ch.n + 1), from = what === 'book' ? 0 : ch.first / 2, to = what === 'book' ? B.spreads - 1 : (next ? next.first : B.pages.length - 4) / 2 - 1;
      if (what === 'book' && b.v.picture !== undefined) this.tell({ t: 'pdf', part: 'begin', name, n: to - from + 1, cover: b.cover ? b.cover() : null }); else this.tell({ t: 'pdf', part: 'begin', name: `${name} ${ch.n}`, n: to - from + 1, cover: null });
      for (let i = from; i <= to; i++) { this.say(w.t(`Printing ${i - from + 1} of ${to - from + 1}`, `تُطبع ${i - from + 1} من ${to - from + 1}`)); const c = await this.spread(B, i, 1.6); this.tell({ t: 'pdf', part: 'page', i: i - from, jpg: jpg(c) }); c.width = 0; await new Promise(r => setTimeout(r, 0)); }
      this.tell({ t: 'pdf', part: 'end' });
    } catch (e) { console.warn('share', e); this.tell({ t: 'error', text: String(e && e.message) }); } finally { this.sharing = false; }
  }
  /** He has chosen another picture for a cover. */
  async cover(key, url) { cache.delete(url); this.L.pictures[key] = url; await this.L.recover(key); }
}
window.SPLibrary = new App(); window.SPLibrary.start().catch(e => { console.error(e); window.SPLibrary.tell({ t: 'error', text: String((e && e.stack) || e) }); });

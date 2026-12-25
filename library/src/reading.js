// The books he read beside his lectures, as they are told in the book of the month and in its chapters.
import { ground, running, kicker, flower, row, IN, OUT, WIDE } from './pages.js';
import { W, H, INK, soft, rgba } from './type.js';
import { dice } from './paint.js';
import { plainFront } from './reads.js';

const sum = (l, f) => l.reduce((n, x) => n + f(x), 0), arabic = s => /[\u0600-\u06FF]/.test(s || '');

/** What was read between two moments, the most read book first. */
export function readIn(data, a, b) {
  const l = [];
  for (const q of data.books || []) {
    const r = (q.r || []).filter(x => x[0] >= a && x[0] < b).sort((x, y) => x[0] - y[0]), ended = q.done && q.done >= a && q.done < b; if (!r.length && !ended) continue; const paged = r.filter(x => x[3] !== null && x[4] !== null && x[4] > x[3]);
    l.push({ q, sec: sum(r, x => x[2]), n: r.length, days: [...new Set(r.map(x => new Date(x[0]).setHours(0, 0, 0, 0)))], pages: sum(paged, x => x[4] - x[3]), from: paged.length ? paged[0][3] : null, to: paged.length ? Math.max(...paged.map(x => x[4])) : null, ended, notes: r.filter(x => x[5]).map(x => ({ at: x[0], text: x[5] })) });
  }
  l.sort((x, y) => y.sec - x.sec || (y.ended ? 1 : 0) - (x.ended ? 1 : 0)); return { list: l, sec: sum(l, x => x.sec), pages: sum(l, x => x.pages), ended: l.filter(x => x.ended).length, days: new Set(l.flatMap(x => x.days)).size, any: l.length > 0 };
}

async function face(P, B, q) { const i = q.front ? await P.load(q.front).catch(() => null) : null; return i || (await plainFront({ ...q, cloth: q.cloth || '#23303a' }, { P, weave: B.weave, words: P.w }, 0.92)).map; }
/** A cover glued into the page, held by four black corners as in an old album. Returns how wide it is. */
function glued(g, img, x, y, tall, turn, d) {
  const wide = tall * img.width / img.height; g.save(); g.translate(x, y); g.rotate(turn); g.save(); g.shadowColor = 'rgba(52,30,12,.42)'; g.shadowBlur = 13; g.shadowOffsetY = 5; g.fillStyle = '#2a1a10'; g.fillRect(-wide / 2, -tall / 2, wide, tall); g.restore(); g.imageSmoothingQuality = 'high'; g.drawImage(img, -wide / 2, -tall / 2, wide, tall);
  const k = g.createLinearGradient(-wide / 2, 0, wide / 2, 0); for (const [t, a] of [[0, 'rgba(0,0,0,.30)'], [0.03, 'rgba(255,255,255,.16)'], [0.065, 'rgba(0,0,0,.16)'], [0.10, 'rgba(0,0,0,0)'], [1, 'rgba(0,0,0,.06)']]) k.addColorStop(t, a); g.fillStyle = k; g.fillRect(-wide / 2, -tall / 2, wide, tall);
  const c = Math.min(40, tall * 0.13), e = 5; for (const [sx, sy] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) { g.save(); g.translate(sx * (wide / 2 + e), sy * (tall / 2 + e)); g.scale(-sx, -sy); g.shadowColor = 'rgba(40,20,8,.45)'; g.shadowBlur = 3; g.shadowOffsetY = 1; g.fillStyle = '#231a16'; g.beginPath(); g.moveTo(0, 0); g.lineTo(c, 0); g.lineTo(0, c); g.closePath(); g.fill(); g.shadowColor = 'transparent'; g.strokeStyle = 'rgba(255,236,205,.20)'; g.lineWidth = 0.8; g.beginPath(); g.moveTo(c - 5, 2.5); g.lineTo(2.5, c - 5); g.stroke(); g.restore(); } g.restore(); void d; return wide;
}
/** On which pages, and whether it came to its end. */
const facts = (w, x) => [x.sec ? w.dur(x.sec) : '', x.to ? (x.from ? w.t(`pages ${x.from} – ${x.to}`, `الصفحات ${x.from} – ${x.to}`) : w.t(`up to page ${x.to}`, `حتى الصفحة ${x.to}`)) : ''].filter(Boolean).join('  ·  ');
const stars = (g, t, x, y, n, s = 6.5) => { for (let i = 0; i < 5; i++) { const X = t.X(x) + (t.rtl ? -1 : 1) * i * s * 2.7; g.beginPath(); for (let k = 0; k < 10; k++) { const a = k * Math.PI / 5 - Math.PI / 2, r = k % 2 ? s * 0.46 : s; g[k ? 'lineTo' : 'moveTo'](X + Math.cos(a) * r, y + Math.sin(a) * r); } g.closePath(); g.lineWidth = 0.9; g.strokeStyle = '#a8742c'; g.fillStyle = '#d9a441'; if (i < n) g.fill(); g.stroke(); } };
const book = (t, x, y, w, q, o = {}) => { const g = t.c, s = Object.assign(Object.create(Object.getPrototypeOf(t)), t, { rtl: arabic(q.title) }); s.left = t.X(t.rtl ? x + w : x); s.width = w; void g; const other = s.rtl !== t.rtl; return s.line(q.title, o.a === 'center' ? w / 2 : other ? w : 0, y, { f: 'title', s: o.s || 20, a: o.a || (other ? 'end' : 'start'), max: w }); };

/** In a chapter: what was read in this week. */
export const readWeek = (P, B, c) => ({
  id: `c${c.n}-reading`, async draw(g, side) {
    ground(g); const t = P.type(g, side), w = P.w, R = c.read, l = R.list.slice(0, 3), d = dice(B.key + c.n + 'read'), m = WIDE / 2; running(t, w.t('Beside the lectures', 'إلى جانب المحاضرات'), B.folio(`c${c.n}-reading`)); t.line(w.t('Read this week', 'قراءات هذا الأسبوع'), 0, 118, { f: 'title', s: 38, max: WIDE });
    const one = l.length === 1, tall = one ? 330 : l.length === 2 ? 268 : 196, y = 148 + tall / 2 + 12, faces = await Promise.all(l.map(x => face(P, B, x.q))); l.forEach((x, i) => glued(g, faces[i], t.X(WIDE * (i + 0.5) / l.length), y + (one ? 0 : (i % 2 ? 10 : -4)), tall, (d() - 0.5) * 0.07, d)); let v = y + tall / 2 + 52;
    for (const x of l) { const said = x.ended ? w.t(`read to the end on ${w.weekday(new Date(x.q.done))}`, `انتهى يوم ${w.weekday(new Date(x.q.done))}`) : w.list(x.days.map(k => w.weekday(new Date(k)))); book(t, 0, v, WIDE - 96, x.q); if (x.sec) t.line(w.dur(x.sec), WIDE, v, { f: 'figure', s: 19, a: 'end' }); t.line([x.to ? facts(w, { ...x, sec: 0 }) : '', said].filter(Boolean).join(w.t(', ', '، ')), 0, v + 22, { f: 'italic', s: 15, c: soft(0.68), max: WIDE }); t.hair(0, v + 36, WIDE); v += 64; }
    if (R.list.length > 3) t.line(w.t(`and ${w.say(R.list.length - 3)} more`, `و${w.num(R.list.length - 3)} غيرها`), 0, v, { f: 'italic', s: 15, c: soft(0.62) }); const n = R.list.flatMap(x => x.notes).find(x => x.text.length < 170); if (n && v < 600) { t.rule(0, v + 2, 2.4, 40, P.spot); const s = P.type(g, side); s.rtl = arabic(n.text); s.block(n.text, 20, v - 4, WIDE - 40, { f: 'italic', s: 18, lead: 1.4, most: 3 }); }
  },
});

/** In the book of the month: all of them together. Left the covers, right what there is to say. */
export const readMonth = (P, B) => ({
  id: 'reading', double: true, async draw(g) {
    ground(g, undefined, W * 2); const w = P.w, R = B.read, d = dice(B.key + 'read'), way = P.rtl, L = P.type(g, 'l'), T = P.type(g, 'r'); L.left = way ? W + IN : OUT; T.left = way ? OUT : W + IN;
    const l = R.list.slice(0, 4), faces = await Promise.all(l.map(x => face(P, B, x.q))), n = l.length, at = n === 1 ? [[0.5, 0.48, 520]] : n === 2 ? [[0.29, 0.34, 356], [0.70, 0.66, 356]] : n === 3 ? [[0.27, 0.27, 288], [0.74, 0.34, 288], [0.46, 0.75, 288]] : [[0.27, 0.26, 286], [0.74, 0.29, 286], [0.27, 0.73, 286], [0.74, 0.76, 286]];
    l.forEach((x, i) => { const [u, v, tall] = at[i]; glued(g, faces[i], L.X(WIDE * u), 60 + 680 * v, tall, (d() - 0.5) * (n === 1 ? 0.03 : 0.12), d); });
    const m = WIDE / 2; kicker(T, w.t('Beside the lectures', 'إلى جانب المحاضرات'), m, 92, { a: 'center', c: P.spot, max: WIDE }); T.line(R.list.length === 1 ? w.t(`The book of ${B.monthOnly}`, `كتاب ${B.monthOnly}`) : w.t(`The books of ${B.monthOnly}`, `كتب ${B.monthOnly}`), m, 140, { f: 'title', s: 38, a: 'center', max: WIDE }); flower(T, 166, P.spot, 140);
    const says = [R.sec ? w.t(`${w.cap(w.long(R.sec))} went to books that no examination asks for`, `${w.long(R.sec)} ذهبت إلى كتب لا يسأل عنها أي امتحان`) : '', R.sec && R.days > 1 ? w.t(`, on ${w.days(R.days)}`, `، خلال ${w.days(R.days)}`) : ''].join(''), end = R.ended ? w.t(`${R.ended === R.list.length && R.ended === 1 ? 'It was' : w.cap(w.say(R.ended)) + (R.ended === 1 ? ' of them was' : ' of them were')} read to the last page.`, R.ended === 1 ? 'وقُرئ واحد منها حتى الصفحة الأخيرة.' : `وقُرئت ${w.num(R.ended)} منها حتى الصفحة الأخيرة.`) : ''; let y = 188 + T.block([says ? says + '.' : '', end].filter(Boolean).join(' '), 20, 188, WIDE - 40, { f: 'text', s: 19, lead: 1.5, a: 'center', most: 5 }) + 34;
    const tall = Math.min(104, (690 - y) / Math.max(1, Math.min(6, R.list.length)));
    for (const x of R.list.slice(0, 6)) { T.hair(0, y - 26, WIDE); book(T, 0, y, WIDE - 100, x.q); if (x.sec) T.line(w.dur(x.sec), WIDE, y, { f: 'figure', s: 19, a: 'end' }); T.line([x.q.author, x.to ? facts(w, { ...x, sec: 0 }) : '', x.ended ? w.t(`finished on ${w.dayMonth(new Date(x.q.done))}`, `انتهى ${w.dayMonth(new Date(x.q.done))}`) : ''].filter(Boolean).join('  ·  '), 0, y + 22, { f: 'italic', s: 15, c: soft(0.68), max: x.ended && x.q.rating ? WIDE - 110 : WIDE }); if (x.ended && x.q.rating) stars(g, T, WIDE - 78, y + 17, x.q.rating); if (tall > 90 && x.ended && x.q.words) { const s = P.type(g, 'r'); s.left = T.left; s.rtl = arabic(x.q.words); s.block(x.q.words, 0, y + 30, WIDE, { f: 'italic', s: 15.5, lead: 1.35, most: 2, c: rgba(INK, 0.86) }); } y += tall; }
    if (R.list.length > 6) T.line(w.t(`and ${w.say(R.list.length - 6)} more`, `و${w.num(R.list.length - 6)} غيرها`), 0, y, { f: 'italic', s: 15, c: soft(0.62) }); void row; void H;
  },
});

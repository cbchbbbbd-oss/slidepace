// The page that says who brings what, the letter with which it began, and what is on the table when he comes from studying.
import { t, nm, num, one as tenth, dur, SEP } from './words.js'; import { h, ic, im, face } from './dom.js'; import { TRADES } from './catalog.js'; import * as Q from './rules.js'; import * as E from './earn.js';
const one = v => v < 9.95 ? tenth(v) : num(v), coin = () => im('coins'), plus = v => h('b.gain', coin(), '+' + one(v));
/** What came in since `from` coins were counted: by trade, the largest first. */
export const since = (S, from) => { const d = S.earn.all - from, by = {}; let left = d, m = 0; for (let i = S.earn.days.length - 1; i >= 0 && left > 0.01; i--) { const x = S.earn.days[i], k = x.all > 0 ? Math.min(1, left / x.all) : 0; for (const [q, c] of Object.entries(x.by)) by[q] = (by[q] ?? 0) + c * k; m += x.m * k; left -= x.all * k; } return { all: d, minutes: m, by: Object.entries(by).sort((a, b) => b[1] - a[1]) }; };
export const EarnPages = {
  p_earners() {
    const { S, W } = this.R; if (!E.reformed(S)) return []; const n = Q.today(S), T = Q.totals(S), H = E.harvest(S, T), day = v => E.perDay(W, n, v), l = Object.entries(H.by).sort((a, b) => b[1][1] - a[1][1]), now = S.earn.days.at(-1), idle = T.idle.length, box = (a, v) => h('div.bx', h('small', a), h('b', coin(), num(v))), top = l[0]?.[1][1] ?? 1;
    return [h('div.big3', box(t('earnUsual'), day(H.all)), box(t('earnToday'), now?.n === n ? now.all : 0), box(t('earnAll'), S.earn.all)), h('p.ernote', t('earnD')),
      h('div.pvs.ern', l.map(([k, [c, v]]) => h('div.pv', im('p-' + k), h('span', h('b', nm(TRADES[k].n)), h('small', t('earnRow', c))), h('i.erb', h('i', { style: `width:${Math.max(3, v / top * 100)}%` })), plus(day(v))))),
      idle ? h('button.tag.r', { style: 'margin-top:10px', onclick: () => this.lead(['build', 'work']) }, im('tools'), t('earnIdle', idle)) : null,
      h('div.sec', h('h3', t('earnMore')), h('div.pvs', [['tools', 'earnMoreWork'], ['p-smith', 'earnMoreCraft'], ['heart', 'earnMoreMood'], ['gold', 'earnMoreMint']].map(([p, k]) => h('div.pv', im(p), h('span', t(k)))))),
      S.earn.days.length ? h('div.sec', h('h3', t('earnDays')), h('div.pvs', S.earn.days.slice().reverse().slice(0, 7).map(d => h('div.pv', h('span', h('b', d.n === n ? t('today') : this.dayOf(d.n)), h('small', t('earnFor', dur(d.m)))), plus(d.all))))) : null]; },
  /** Said once, when it begins. */
  earnLetter() { this.veil(h('div.form.paper.pop', { style: 'width:min(560px,100%)' }, h('div', { style: 'display:flex;gap:16px;align-items:center' }, face('idris', 'pf big'), h('h2', t('earnT'))), h('p.say', t('earnS')), h('div.ft.rw', h('button.btn.lc', { onclick: () => { this.shut(true); this.book('earners'); } }, t('earnSee')), h('button.btn.pl', { onclick: () => this.shut() }, t('ok'))))); },
  /** He comes from studying: what they have made in that time. */
  earnings(x) { const l = x.by.slice(0, 5), rest = x.by.slice(5).reduce((a, q) => a + q[1], 0); this.veil(h('div.form.paper.pop', { style: 'width:min(460px,100%)' }, h('div', h('small', { style: 'color:#8c6b34' }, t('earnedT')), h('h2.ersum', coin(), '+' + num(x.all))), h('p', { style: 'margin:0' }, t('earnedS', dur(Math.max(1, x.minutes)))), h('div.pvs.ern', l.map(([k, v]) => h('div.pv', im('p-' + k), h('span', h('b', nm(TRADES[k].n))), plus(v))), rest >= 0.05 ? h('div.pv', im('home'), h('span', h('b', t('earnedRest'))), plus(rest)) : null), h('div.ft.rw', h('button.btn.lc', { onclick: () => { this.shut(true); this.book('earners'); } }, t('earnSee')), h('button.btn.pl', { onclick: () => this.shut() }, t('ok'))))); this.fly(x.all); },
  /** For the card of one of them, and for the house where they work. */
  worthOf(p) { const { S, W } = this.R; if (!E.reformed(S) || !E.classOf[p.trade]) return []; const v = E.perDay(W, Q.today(S), E.harvest(S).each.get(p.id) ?? 0), c = E.craftOf(p), next = E.CRAFT[c + 1]; return [h('span.tag', coin(), t('brings', one(v * 7))), p.work ? h('span.tag', ic('up'), t('craft' + c) + (next ? SEP() + t('craftNext', t('craft' + (c + 1)), dur(Math.max(1, next[0] * 60 - (p.worked ?? 0)))) : '')) : null]; },
  worthHere(id) { const { S, W } = this.R; if (!E.reformed(S)) return null; const v = E.perDay(W, Q.today(S), E.harvest(S).at[id] ?? 0); return v >= 0.05 ? h('span.tag', coin(), t('bringHere', one(v))) : null; },
};
void ic;

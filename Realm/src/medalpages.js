// The case with the ninety-six medals: what he has, what is nearly his, and what nobody tells him.
import { t, nm, num, AR } from './words.js'; import { h, im } from './dom.js'; import { MEDALS, SETS, has, next } from './medals.js';
const part = (m, S, W) => Math.max(0, Math.min(1, m.of(S, W) / m.to));
export const MedalPages = {
  p_medals() {
    const { S, W } = this.R, mine = MEDALS.filter(m => has(S, m.id)), near = next(S, W, 12).filter(m => !m.secret && !has(S, m.id)).slice(0, 3), sel = this.medalAt && MEDALS.find(m => m.id === this.medalAt), hid = m => m.secret && !has(S, m.id);
    const row = m => h('div.pv.mdr', this.medalPic(m, S), h('span', h('b', nm(m.n)), h('small', nm(m.d))), h('span.mdn', num(Math.max(0, Math.floor(m.of(S, W)))) + ' / ' + num(m.to), h('i.erb', h('i', { style: `width:${part(m, S, W) * 100}%` }))));
    return [h('p.mdc', t('medalN', num(mine.length), num(MEDALS.length))), near.length ? h('div.sec', h('h3', t('medalNear')), h('div.pvs.ern', near.map(row))) : null,
      ...Object.entries(SETS).map(([k, n]) => { const l = MEDALS.filter(m => m.set === k).sort((a, b) => (a.secret ?? 0) - (b.secret ?? 0) || a.tier - b.tier || a.c - b.c), c = l.filter(m => has(S, m.id)).length; return h('div.sec', h('h3.mdh', nm(n), h('small', num(c) + ' / ' + num(l.length))), h('div.mds', l.map(m => h('button.mdl', { cls: (has(S, m.id) ? 'got' : '') + (sel === m ? ' on' : ''), 'aria-label': hid(m) ? t('medalHid') : nm(m.n), 'aria-pressed': String(sel === m), onclick: () => { this.medalAt = sel === m ? null : m.id; this.drawPage(); } }, this.medalPic(m, S), h('small', hid(m) ? t('medalHid') : nm(m.n))))),
        sel?.set === k ? h('div.pvs.ern.mdsay', hid(sel) ? h('div.pv', this.medalPic(sel, S), h('span', h('b', t('medalHid')), h('small', t('medalHidD')))) : has(S, sel.id) ? h('div.pv', this.medalPic(sel, S), h('span', h('b', nm(sel.n)), h('small', nm(sel.d))), h('b.gain', im('coins'), '+' + num(sel.c))) : row(sel)) : null); })]; },
  medalPic(m, S) { const got = has(S, m.id); return h('i.mdp', { cls: `t${m.tier}${got ? ' got' : ''}` }, m.secret && !got ? h('b', AR ? '؟' : '?') : im(m.pic.replace(/^g-/, ''))); },
  /** One or two are named, a whole handful is only counted. */
  medalled(l) { this.R.snd('fanfare'); const see = [t('medalSee'), () => { this.shut(true); this.book('medals'); }]; if (l.length > 2) this.toast(t('medalMany', num(l.length)), this.medalPic(l.at(-1), this.R.S), see); else for (const m of l) this.toast(t('medalNew', nm(m.n), num(m.c)), this.medalPic(m, this.R.S), see); this.fly(l.reduce((a, m) => a + m.c, 0)); },
};

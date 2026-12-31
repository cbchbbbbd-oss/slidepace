// The weekly paper as it lies on the table: a card in the chronicle, and the page itself. What stands in it is decided by gazette.js.
import { t, nm, num, dur, dayName, AR, TOWNS, RIVALS, SEP } from './words.js'; import { h, ic, im, house } from './dom.js'; import { GOODS } from './catalog.js'; import { LOOKS } from './looks.js'; import { STATES } from './seas.js'; import { TRIBES } from './tribes.js'; import { skill } from './skills.js'; import { person } from './house.js'; import { nameOf, tradeOf, lname } from './ui.js'; import { issue, issues } from './gazette.js';
/** The chronicle forgets after some weeks, so older papers are not offered. */
const KEPT = 8, day = n => dayName(n).split(' ').slice(1).join(' ');
export const PaperPages = {
  /** A value of the paper in words. */
  paperName(v) {
    if (typeof v !== 'object') return typeof v === 'number' ? num(v) : String(v); const S = this.R.S;
    if ('foe' in v) return nm(RIVALS[v.foe].n); if ('land' in v) return this.vname(v.land); if ('thing' in v) return lname(...v.thing); if ('skill' in v) return nm(skill(v.skill).n); if ('state' in v) return nm(STATES[v.state].n); if ('tribe' in v) return nm(TRIBES[v.tribe].n);
    if ('town' in v) return nm(TOWNS[v.town]); if ('good' in v) return nm(GOODS[v.good][0]); if ('kin' in v) return this.kinName(v.kin); if ('match' in v) return nm(person(...v.match).n); if ('day' in v) return dayName(v.day); if ('trade' in v) { const w = tradeOf(v.trade, v.who); return AR ? w : w.toLowerCase(); }
    const p = S.people.get(v.who); return p ? nameOf(p) : '';
  },
  paperSay([k, ...v]) { return t(k, ...v.map(x => this.paperName(x))); },
  /** What lies on top of the chronicle. */
  paperCard() { const { S, W } = this.R, n = issues(S); if (!n) return null; const p = issue(S, W, n); return h('button.gzc', { onclick: () => { this.issue = n; this.page = 'paper'; this.R.snd('page'); this.drawPage(true); } }, h('span', h('small', t('gz.name') + SEP() + t('gz.issue', n)), h('b', this.paperSay(p.head))), (this.R.settings.paper ?? 0) < n ? h('i.new', { 'aria-label': t('paperNew') }) : null, ic('next')); },
  p_paper() {
    const { S, W } = this.R, last = issues(S), least = Math.max(1, last - KEPT + 1), nr = Math.min(last, Math.max(least, this.issue ?? last)), p = issue(S, W, nr); if (!p) return []; if ((this.R.settings.paper ?? 0) < nr) this.R.set('paper', nr);
    const turn = n => { this.issue = n; this.R.snd('page'); this.drawPage(true); }, part = (k, ...l) => h('section', h('h4', t(k)), l), thing = p.head.concat(p.lead).find(v => v?.thing)?.thing, who = p.people && S.people.get(p.people[1].who);
    return [h('article.gz',
      h('header', h('h1', t('gz.name')), h('div', h('span', t('gz.issue', nr)), h('span', day(p.week[0]) + ' – ' + day(p.week[1])))),
      h('div.gzh', { cls: thing ? 'pic' : '' }, thing ? h('div.gzp', { style: `background-image:${house(thing[0], thing[1], LOOKS[thing[0]].length)}` }) : null, h('div', h('h2', this.paperSay(p.head)), h('p', this.paperSay(p.lead)))),
      h('div.gzb', h('div', part('gz.small', p.small.map(x => h('p', this.paperSay(x))))), h('div',
        p.people ? part('gz.people', h('div.gzf', im('p-' + (who?.trade ?? 'farmer')), h('p', this.paperSay(p.people)))) : null, part('gz.weather', h('p', this.paperSay(p.weather))),
        part('gz.sums', p.sums.map(([k, v]) => h('div.gzs', h('span', t(k)), h('b', k === 'gz.study' ? dur(v) : num(v))))))),
      last > least ? h('footer', h('button.btn.sm.pl', { disabled: nr <= least || null, onclick: () => turn(nr - 1) }, t('paperBefore')), h('button.btn.sm.pl', { disabled: nr >= last || null, onclick: () => turn(nr + 1) }, t('paperAfter'))) : null)];
  },
};

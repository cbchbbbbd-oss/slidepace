// The page of the games and of the guests. What happens in them is decided by festival.js, how it is told stands in festivalwords.js.
import { t, nm, num, dur, TOWNS, SEP, AR, called } from './words.js'; import { h, ic, im } from './dom.js'; import * as Q from './rules.js'; import * as F from './festival.js'; import { nameOf, tradeOf } from './ui.js'; import { BEASTS, GOODS } from './catalog.js'; import { garb } from './life.js';
const SIGN = { traveller: 'p-scout', poet: 'p-poet', engineer: 'p-chisel', admiral: 'p-captain' }, coin = () => im('coins'), good = g => AR ? nm(GOODS[g][0]) : nm(GOODS[g][0]).toLowerCase();
export const FestivalPages = {
  /** A line of the games: a key and what its values name. */
  fsSay([k, ...v]) { const S = this.R.S; return t(k, ...v.map(x => 'town' in x ? nm(TOWNS[x.town]) : S.people.has(x.who) ? nameOf(S.people.get(x.who)) : nm(called(x.who, garb(x.who, 'farmer').kind === 'woman', Q.luck)))); },
  /** Whom he sends: his own choice, and where he has made none the best one who is free. */
  fsTeam() { const S = this.R.S, own = this.champs ??= {}, busy = []; return Object.fromEntries(F.SPORTS.map(k => { const p = F.atHome(S).find(p => p.id === own[k]) ?? F.best(S, k, busy)[0]; busy.push(p.id); return [k, p]; })); },
  /** The best ones for one of the four, to choose from. */
  fsPick(k) {
    const S = this.R.S, page = this.over.el.querySelector('.page'), team = this.fsTeam(), close = () => box.remove(), l = F.best(S, k).slice(0, 12), choose = p => { this.champs[k] = p.id; this.R.snd('page'); close(); this.drawPage(); };
    const box = h('div.peek', { onclick: e => { if (e.target === box) close(); } }, h('div.pk.paper.pop.fsp', h('button.icb', { 'aria-label': t('close'), onclick: close }, ic('close')), h('small.k', t('fs.n_' + k)), h('h2', t('fs.whom')), h('div.pvs', l.map(p => h('button.pv', { cls: team[k] === p ? 'on' : '', onclick: () => choose(p) }, im('p-' + p.trade), h('span', h('b', nameOf(p)), h('small', tradeOf(p.trade, p.id))), this.fsBar(F.able(S, k, p)), team[k] === p ? ic('check') : h('i.i')))))); page.append(box);
  },
  fsBar(v) { return h('i.erb', h('i', { style: `width:${Math.round(v * 100)}%` })); },
  fsRows(G) { const S = this.R.S; return h('div.pvs.fsr', G.l.map((x, i) => { const over = i < G.done, p = S.people.get(x.who), left = (i + 1) * F.ROUND - G.m; return h('div.pv', { cls: over ? '' : 'off' }, im('p-' + (p?.trade ?? 'villager')), h('span', h('b', t('fs.n_' + x.k)), over ? F.sportLines(S, G, x).map(l => h('p', this.fsSay(l))) : h('small', this.fsSay(['fs.goes', { who: x.who }]) + SEP() + t('fs.in', dur(left)))), over ? h('b.fsm', { cls: 'm' + x.place, 'aria-label': t('c_fs' + x.k + x.place) }, String(x.place)) : null); })); },
  fsGames() {
    const R = this.R, { S, W } = R, G = S.festival?.games, last = S.festival?.last, lack = F.lackGames(S, W), head = (...x) => h('div.sec.fs', h('h3', t('fs.games')), x);
    if (G) return head(h('p.ernote', t('fs.l_runs', dur(F.SPORTS.length * F.ROUND - G.m))), h('div.bar', h('i', { style: `width:${Math.round(G.m / (F.SPORTS.length * F.ROUND) * 100)}%` })), h('p.fsq', this.fsSay(F.openLine(G))), this.fsRows(G));
    const old = last ? [h('div.hd2', t('fs.last')), h('p.fsq', this.fsSay(F.endLine(S, last))), this.fsRows(last), h('p.ernote.fsw', coin(), t('fs.won', num(last.coins)))] : null;
    if (lack) return head(h('p.ernote', t('fs.l_' + lack[0])), old);
    const team = this.fsTeam(), b = F.mount(S), many = F.owed(S, W);
    return head(h('p.fsq', this.fsSay(F.callLine(S))), h('p.ernote', t('fs.gamesD'), many > 1 ? ' ' + t('fs.owed', many) + '.' : ''),
      h('div.pvs', F.SPORTS.map(k => { const p = team[k]; return h('button.pv', { onclick: () => this.fsPick(k) }, im('p-' + p.trade), h('span', h('b', t('fs.n_' + k)), h('small', nameOf(p) + SEP() + tradeOf(p.trade, p.id) + (k === 'race' ? SEP() + (b ? nm(BEASTS[b.kind].n) : t('fs.afoot')) : ''))), this.fsBar(F.able(S, k, p)), ic('next')); })),
      h('div.ft', h('button.btn.go', { onclick: () => { R.act('games', { nr: (S.festival?.held ?? 0) + 1, who: Object.fromEntries(F.SPORTS.map(k => [k, team[k].id])), beast: b?.id ?? null }); this.champs = {}; R.snd('fanfare'); R.party?.(); this.drawPage(true); } }, ic('flag'), t('fs.begin'))), old);
  },
  fsInn() {
    const R = this.R, S = R.S, I = S.festival?.inn, g = I?.guest, head = (...x) => h('div.sec.fs', h('h3', t('fs.inn')), x);
    if (!I) return head(h('p.ernote', t('fs.innD')), h('div.ft', h('button.btn.go', { onclick: () => { R.act('guesthouse'); R.snd('fanfare'); this.drawPage(); } }, ic('home'), t('fs.openInn'))));
    if (!g) return head(I.last ? h('div.fsg', im(SIGN[I.last.kind]), h('div', h('b', t('fs.k_' + I.last.kind, nm(TOWNS[I.last.town]))), h('p.fsq', this.fsSay(F.giftLine(I.last))), h('p.gain', I.last.brings[0] === 'hands' ? [im('tools'), t('fs.hands', dur(I.last.brings[1]))] : [im(I.last.brings[0]), '+' + num(I.last.brings[1]) + ' ' + good(I.last.brings[0])]))) : null, h('p.ernote', t('fs.rest', dur(I.left))));
    const [w, n] = g.wants, lk = F.lackRoad(S), say = g.road ? F.stayLine(S, I) : F.askLine(g);
    return head(h('div.fsg', im(SIGN[g.kind]), h('div', h('b', t('fs.k_' + g.kind, nm(TOWNS[g.town]))), h('p.fsq', this.fsSay(say)), g.road ? h('small', t('fs.stays', dur(I.left))) : h('p', im(w), t('fs.asks', num(n) + ' ' + good(w))))),
      g.road ? h('div.bar', h('i', { style: `width:${Math.round((1 - I.left / (F.STAY[g.kind] * 60)) * 100)}%` })) : h('div.ft', h('button.btn', { cls: lk ? 'pl' : 'go', onclick: () => { if (lk) return this.tooDear(lk); R.act('guestroad', { nr: g.nr }); R.snd('coins'); this.drawPage(); } }, ic('check'), t('fs.promise'))));
  },
  p_festival() { return this.R.S.founded ? [this.fsInnFirst() ? [this.fsInn(), this.fsGames()] : [this.fsGames(), this.fsInn()]] : []; },
  /** A guest who waits for an answer stands above games that nobody has to open. */
  fsInnFirst() { const { S, W } = this.R, g = S.festival?.inn?.guest; return !S.festival?.games && !F.owed(S, W) && !!g; },
};

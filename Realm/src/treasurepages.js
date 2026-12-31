// The treasure house: who is on the road, what they write, where they could go next, and the forty things they have brought home.
import { t, nm, num, dur } from './words.js'; import { h, ic, im, pic } from './dom.js'; import { GOODS, TRADES, TROOPS } from './catalog.js'; import { stock } from './rules.js';
import * as X from './expedition.js'; import { EXPEDITIONS, FAMILIES, SETS, TREASURES } from './expeditionwords.js';
const ltr = s => '\u2066' + s + '\u2069', tradeOf = p => TROOPS[p.trade] ? 'soldier' : p.trade, trade = k => k === 'soldier' ? t('xSoldier') : nm(TRADES[k].n ?? TRADES[k]), who = k => im(k === 'soldier' ? 'arms' : 'p-' + k), route = id => EXPEDITIONS.find(x => x.id === id), item = id => TREASURES.find(x => x.id === id), bar = v => h('i.erb', h('i', { style: `width:${Math.round(Math.max(0, Math.min(1, v)) * 100)}%` }));
export const TreasurePages = {
  /** The thing itself, or only its shape as long as nobody has found it. */
  trPic(id, S) { const E = S.expedition; return h('i.mdp.trp', { cls: E?.found.has(id) ? 'got' : '' }, h('img', { src: pic('t-' + id), alt: '', draggable: 'false' })); },
  p_treasures() {
    const S = this.R.S, E = S.expedition, on = E?.away, out = [];
    if (on) out.push(this.trRoad(on)); else if (E?.last) out.push(this.trHome(E.last));
    const ready = EXPEDITIONS.filter(x => !X.locked(S, x.id)), fresh = ready.filter(x => !E?.done.has(x.id)), next = EXPEDITIONS.find(x => X.locked(S, x.id)), again = ready.filter(x => E?.done.has(x.id));
    const row = x => { const why = X.locked(S, x.id), left = x.finds.filter(i => !E?.found.has(i)).length; return h('button.pv.trr', { disabled: !!why, onclick: () => this.trPack(x.id) }, who(x.trade), h('span', h('b', nm(x.n)), h('small', why ? this.trWhy(why) : nm(FAMILIES[x.family]) + t('sComma') + dur(x.need) + (left ? '' : t('sComma') + t('xSeen')))), why ? ic('lock') : ic('next')); };
    if (!on) out.push(h('div.sec', h('h3', t('xWhere')), h('div.pvs.ern', fresh.map(row), next ? row(next) : null)), again.length ? h('div.sec', h('h3', t('xAgain')), h('div.pvs.ern', again.map(row))) : null);
    const sel = this.trAt && item(this.trAt), had = TREASURES.filter(x => E?.found.has(x.id)).length;
    out.push(h('div.sec', h('h3.mdh', t('xHouse'), h('small', num(had) + ' / ' + num(TREASURES.length))), h('p.mdc', t('xHouseD'))));
    for (const [k, s] of Object.entries(SETS)) {
      const l = TREASURES.filter(x => x.set === k), shown = l.filter(x => E?.shown.has(x.id)).length, full = shown === l.length;
      out.push(h('div.sec', h('h3.mdh', nm(s.n), h('small', full ? nm(s.d) : num(shown) + ' / ' + num(l.length))), h('div.mds.trs', l.map(x => { const got = E?.found.has(x.id), up = E?.shown.has(x.id); return h('button.mdl', { cls: (got ? 'got' : '') + (sel === x ? ' on' : '') + (got && !up ? ' new' : ''), 'aria-pressed': String(sel === x), 'aria-label': got ? nm(x.n) : t('xNot'), onclick: () => { this.trAt = sel === x ? null : x.id; this.drawPage(); } }, this.trPic(x.id, S), h('small', got ? nm(x.n) : t('xNot'))); })), sel?.set === k ? this.trSay(sel) : null));
    }
    return out;
  },
  trSay(x) {
    const S = this.R.S, E = S.expedition, got = E?.found.has(x.id), from = EXPEDITIONS.find(q => q.finds.includes(x.id)); if (!got) return h('div.pvs.ern.mdsay', h('div.pv', this.trPic(x.id, S), h('span', h('b', t('xNot')), h('small', t('xFrom', nm(FAMILIES[from.family]))))));
    return h('div.pvs.ern.mdsay', h('div.pv', this.trPic(x.id, S), h('span', h('b', nm(x.n)), h('small', nm(x.d))), E.shown.has(x.id) ? null : h('button.btn', { 'data-quiet': '1', onclick: () => { this.R.act('exhibit', { item: x.id }); this.R.snd('fanfare'); this.drawPage(); } }, t('xShow'))));
  },
  trWhy([k, a, n]) { const S = this.R.S; return k === 'first' ? t('xFirst', nm(route(a).n)) : k === 'study' ? t('xStudy', num(a), dur(Math.max(1, a * 60 - S.studied))) : k === 'trade' ? t('xTrade', trade(a)) : k === 'goods' ? t('xGoods', nm(GOODS[a][0])) : k === 'coins' ? t('xCoins', num(Math.ceil(a))) : k === 'away' ? t('xAway') : t('xMen'); },
  /** On the road: how far, in what mood, and the letter when it has come. */
  trRoad(q) {
    const S = this.R.S, x = route(q.to), l = X.letter(S), who2 = Object.entries(q.crew.reduce((o, p) => (o[p.trade] = (o[p.trade] ?? 0) + 1, o), {})), last = q.answers.at(-1);
    return h('div.sec.trg', h('h3.mdh', nm(x.n), h('small', nm(FAMILIES[x.family]))), h('div.trw', who2.map(([k, n]) => h('span', who(k), num(n))), q.good ? h('span', im(q.good)) : null), h('div.kv', h('span', t('xWay')), h('b', l ? t('xWait') : t('xLeft', dur(Math.max(1, q.need * (q.i + 1) / 3 - q.done))))), bar(q.done / q.need), h('div.kv', h('span', t('xMood')), h('b', ltr(num(q.morale) + '%'))), bar(q.morale / 100),
      l ? h('div.trl', h('p.say', nm(l.d)), h('div.trc', l.choices.map((c, i) => h('button.btn.lc', { 'data-quiet': '1', onclick: () => { const R = this.R; R.act('replyExpedition', { trip: l.trip, i: l.i, choice: i }); const E = R.S.expedition, a = (E.away?.id === l.trip ? E.away.answers : E.last?.answers)?.at(-1); R.snd(a?.ok ? 'fanfare' : 'no'); this.toast(t(a?.ok ? 'xGood' : 'xBad'), a?.ok ? 'heart' : 'medicine'); this.drawPage(); } }, h('span', h('b', c.n ? nm(c.n) : nm(c.d ?? c.t)), h('small', c.hands ? [who(c.trade), t('xHelp', num(c.hands))] : c.packed ? null : t('xNoHelp', trade(c.trade)), c.packed ? [im(c.good), t('xPacked')] : null)), h('em', ltr(num(c.chance) + '%')))))) : last ? h('p.mdc', t(last.ok ? 'xGood' : 'xBad')) : h('p.mdc', t('xRoadD')));
  },
  trHome(q) { const S = this.R.S, x = route(q.to); return h('div.sec.trg', h('h3.mdh', nm(x.n), h('small', t(q.back ? 'xTurned' : 'xCame'))), h('p.say', q.back ? t('c_expBack') : nm(x.end)), q.finds.length ? h('div.mds.trs', q.finds.map(i => h('button.mdl.got', { onclick: () => { this.trAt = i; this.drawPage(); } }, this.trPic(i, S), h('small', nm(item(i).n))))) : null, q.ill.length ? h('p.mdc', t('xIll')) : null); },
  /** Who goes along, and what they carry. */
  trPack(id) {
    const R = this.R, S = R.S, x = route(id), all = X.available(S).sort((a, b) => (a.work ? 1 : 0) - (b.work ? 1 : 0) || (a.id < b.id ? -1 : 1)), helps = new Set(x.letters.flatMap(l => l.choices.map(c => c.trade))), by = {}; for (const p of all) (by[tradeOf(p)] ??= []).push(p);
    const kinds = Object.keys(by).filter(k => k === x.trade || helps.has(k) || k === 'villager').sort((a, b) => (b === x.trade) - (a === x.trade) || helps.has(b) - helps.has(a)), n = Object.fromEntries(kinds.map(k => [k, 0])), sum = () => kinds.reduce((a, k) => a + n[k], 0); if (by[x.trade]) n[x.trade] = 1; for (let i = 0; i < 12 && sum() < 5; i++) for (const k of kinds) if (sum() < 5 && n[k] < Math.min(2 + (i > 3 ? 8 : 0), by[k].length)) n[k]++;
    let good = X.supplies(x).find(g => stock(S, g) >= 1) ?? null; const men = () => kinds.flatMap(k => by[k].slice(0, n[k]).map(p => p.id)), rows = h('div.sec'), bag = h('div.trb'), ft = h('div.ft'), step = (k, d) => { if (d > 0 && sum() >= 10) return R.snd('no'); n[k] = Math.max(0, Math.min(by[k].length, n[k] + d)); R.snd('tap'); draw(); };
    const draw = () => { const l = men(), why = X.lackExpedition(S, id, l, good), c = X.provisions(S, x, l.length, good);
      rows.replaceChildren(...kinds.map(k => h('div.mp', who(k), h('div.q', h('b', trade(k)), h('small', k === x.trade ? t('xLeads') : helps.has(k) ? t('xUseful') : t('xHands'))), h('div.step', h('button', { 'aria-label': '-', 'data-quiet': '1', onclick: () => step(k, -1) }, ic('minus')), h('b', ltr(n[k] + '/' + by[k].length)), h('button', { 'aria-label': '+', 'data-quiet': '1', onclick: () => step(k, 1) }, ic('plus'))))));
      bag.replaceChildren(...X.supplies(x).map(g => h('button.trk', { cls: good === g ? 'on' : '', disabled: stock(S, g) < 1, 'aria-pressed': String(good === g), onclick: () => { good = good === g ? null : g; draw(); } }, im(g), nm(GOODS[g][0]))));
      ft.replaceChildren(h('button.btn', { disabled: !!why, onclick: () => { R.act('embark', { to: id, men: l, good: good ?? undefined }); this.shut(true); this.book('treasures'); } }, t('xGo'), h('em', im('coins'), num(Math.round(c.c)), im('grain'), num(Math.ceil(c.g.grain)))), h('button.btn.pl', { onclick: () => this.book('treasures') }, t('cancel')), ...(why ? [h('small.trn', this.trWhy(why))] : [])); }; draw();
    this.veil(h('div.form.fix.paper.pop', { style: 'width:min(560px,100%);gap:14px' }, h('div', h('small.k', nm(FAMILIES[x.family]) + t('sComma') + dur(x.need)), h('h2', nm(x.n))), h('p.say', { style: 'margin:0' }, t('xPackD')), h('div.sec', h('h3', t('xBag')), bag), rows, ft));
  },
};

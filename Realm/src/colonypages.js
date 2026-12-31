// The colonies across the water: the list, one colony with its stores, its guard, its works and its line, and the signs on the map.
import { t, nm, num, dur, AR, TOWNS } from './words.js'; import { h, im } from './dom.js'; import { GOODS, FOOD, TROOPS } from './catalog.js'; import { STATES } from './seas.js';
import * as C from './colony.js'; import * as Q from './rules.js'; import * as E from './sea.js'; import * as T from './tide.js'; import { shoreNear } from './way.js'; import { stepper } from './seapages.js';

const spots = Object.values(C.SPOTS), there = (S, p) => [...S.sea.colonies?.values() ?? []].find(c => c.spot === p.id), cap = g => nm(GOODS[g][0]), work = (k, end = '') => t('c' + k[0].toUpperCase() + k.slice(1) + end);
const hrs = n => dur(n * 60), qty = n => n.toLocaleString('en-US', { maximumFractionDigits: 1 }), list = l => l.join(AR ? '، ' : ', '), ratio = (a, b) => '\u2066' + qty(a) + ' / ' + num(b) + '\u2069';
const tag = (g, s) => h('span.tag', im(g), s), row = (pic, name, small, ...end) => h('div.mp', im(pic), h('div.q', h('b', name), h('small', small)), end);
const missing = l => !l ? null : l[0] === 'cGoods' ? t('l_cGoods', cap(l[1]), num(l[2])) : t('l_' + l[0], l[1] == null ? '' : qty(l[1]));
const warn = s => s ? h('small', { style: 'color:#96342b' }, s) : null;
const goods = bag => list(Object.entries(bag).filter(([, n]) => n > 0).map(([g, n]) => qty(n) + ' ' + cap(g)));
const trip = a => a.done < a.way ? t('sailN', hrs(a.way - a.done)) : t('homeWater', hrs(2 * a.way - a.done));
const lasts = (c, k) => C.shortfall(c, k) ? (k === 'well' ? c.water : c.food) / C.shortfall(c, k) : Infinity;
const raid = c => t('cAlert', c.raid.state ? nm(STATES[c.raid.state].n) : t('cPirates'), hrs(c.raid.h - c.h), num(c.raid.power));
const button = (words, go, lack, main = false) => h('button.btn.sm', { cls: main ? '' : 'lc', style: 'white-space:nowrap', disabled: !!lack, onclick: go }, words);
function next(R, p, c) {
  const { S, W } = R;
  if (!c) {
    const q = E.moored(S).find(q => E.of(q).men), l = C.lackSettle(S, { spot: p.id, ships: q ? [q.id] : [], folk: 1 }, W);
    return l?.[0] === 'cChart' ? t('l_cChart') + ' ' + nm(STATES[p.isle].n) : missing(l) ?? t('cReady');
  }
  if (!c.folk) return trip(c.send);
  if (c.raid) return raid(c);
  const a = lasts(c, 'field'), b = lasts(c, 'well');
  if (Math.min(a, b) <= p.way) return t('cNeed', t(a <= b ? 'cFood' : 'cWater'));
  if (!c.men.length && !c.works.wall) return t('cWatch');
  if (c.site) return t('cBuilding', work(c.site.kind), dur(c.site.need - c.site.done));
  if (c.line?.end) return t('cSoon');
  if (!c.line) return E.moored(S).length ? t('cRoute') : t('l_cShip');
  const l = C.line(S, c);
  return !l ? t('l_cShip') : !c.line.done && Q.coins(S, W) < l.coins ? t('cWait') : t('cSafe');
}

export const ColonyMap = {
  colonyMarks(want, S, Y, map, line) {
    if (this.isle || !T.tided(S)) return;
    for (const p of spots) {
      const c = there(S, p), [x, z] = p.at;
      if (!map && (!c || this.world.view.far <= 60)) continue;
      const name = c?.name || nm(p.n), small = !c ? list(p.gives.map(cap)) : !c.folk ? trip(c.send) : c.raid ? raid(c) : c.hungry ? t('cLow') : t('cFolk') + ' ' + ratio(c.folk, C.homes(c));
      want.unshift(['colony' + p.id + (c?.id ?? '') + name + small + map + AR, x, Y(x, z) + (map ? 8 : 13), z, () => h('div.pin.hst.sea', im(c ? 'home' : p.gives[0]), h('div', h('span', name), h('small', small))), () => this.ui.colonyPage(c?.id ?? p.id)]);
      if (!map || !(c?.line || c?.send)) continue;
      // The channel out of the harbour and the anchorage do not move with the ship.
      const { fleet, land } = this.world, m = fleet.mouth;
      if (!m) continue;
      const key = m.join() + ':' + fleet.basin?.key;
      if (this.colonyWays?.key !== key) this.colonyWays = { key, ways: {} };
      const ways = this.colonyWays.ways;
      if (!(p.id in ways)) { const s = shoreNear(land, x, z, 60); ways[p.id] = s && this.seaWay(null, [s.x, s.z]); }
      if (ways[p.id]) line(ways[p.id], c.line ? 's' : 's b');
    }
  },
};

export const ColonyPages = {
  colonyName(id) { const c = this.R.S.sea.colonies?.get(id); return c ? c.name || nm(C.SPOTS[c.spot].n) : t('cShore'); },
  colonyBook() { this.seaBook('coloniesT'); },
  p_coloniesT() {
    const R = this.R, S = R.S;
    return [h('div.sec', spots.map(p => {
      const c = there(S, p), name = c?.name || nm(p.n);
      return h('button.mp.hrow', { onclick: () => this.colonyPage(c?.id ?? p.id) }, im(p.gives[0]), h('div.q', h('b', name), h('small', next(R, p, c))), h('em', c?.folk ? ratio(c.folk, C.homes(c)) : t('oneWay', hrs(p.way))));
    }))];
  },
  colonyPage(id) {
    const S = this.R.S, c = S.sea.colonies?.get(id), p = C.SPOTS[c?.spot ?? id];
    if (!p) return this.toast(t('l_cGone'), 'home');
    this.colony = { spot: p.id, out: null, want: null }; this.seaBook('cShore');
  },
  p_cShore() {
    const R = this.R, S = R.S, d = this.colony, p = C.SPOTS[d.spot], c = there(S, p), a = c?.send;
    const top = [h('div.win', button(t('coloniesT'), () => this.colonyBook()), button(t('cMap'), () => { this.shut(true); R.cross(null, () => R.fly(...p.at, 540)); }, null, !!a && (!c.folk || !!c.line))),
      h('div.sec', h('h3', c?.name || nm(p.n)), h('p', nm(p.d)), h('b', next(R, p, c)), h('div.gl', p.gives.map(g => tag(g, cap(g))), tag('home', t('cBeds', num(c ? C.homes(c) : Math.floor(p.folk / 4))))))];
    if (a) top.push(row('s-dhow', trip(a), a.done < a.way ? manifest(a.people.length, a.men.length, a.food, a.water) : t('l_cWay')));
    if (!c) return [...top, passage(this, p, null, d)];
    if (!c.folk) return top;
    const stores = h('div.sec', h('h3', t('stores')), h('div.gl', tag('home', t('cFolk') + ' ' + ratio(c.folk, C.homes(c))), tag('heart', t('cMood') + ' ' + num(c.mood) + '%'), p.gives.map(g => tag(g, cap(g) + ' ' + qty(c.goods[g] ?? 0)))),
      [['field', 'bread', 'cFood', c.food], ['well', 'waterskin', 'cWater', c.water]].map(([k, pic, key, n]) => { const left = lasts(c, k); return row(pic, t(key) + t('sComma') + qty(n), isFinite(left) ? t('cLasts', hrs(left)) : t('cEnough')); }), c.hungry ? warn(t('cLow')) : null);
    return [...top, stores, guard(R, c, p), buildings(R, c, p), trade(this, p, c, d), a ? null : passage(this, p, c, d)];
  },
};

function guard(R, c, p) {
  const S = R.S, a = C.defence(S, c), e = { colony: c.id, men: c.men.slice() }, l = C.lackCall(S, e);
  return h('div.sec', h('h3', t('cMen') + t('sComma') + num(c.men.length)), h('div.gl', tag('shield', t('cDef', num(a.def))), tag('arms', t('cMen') + ' ' + num(a.men)), tag('stone', t('cWall') + ' ' + num(a.wall)), tag('heart', t('cMood') + ' ' + num(a.mood))),
    c.lost ? warn(t('cLostOnce')) : null, c.raid && a.def < c.raid.power || !c.men.length && !a.wall ? h('p', t('cWatch')) : null,
    c.men.length ? [button([t('cCall'), t('cFree'), t('studyN', hrs(p.way))].join(t('sComma')), () => R.act('ccall', e), l), warn(missing(l))] : null,
    S.sea.returning?.filter(q => q.id === c.id).map(q => row('shield', t('cMen') + ' ' + num(q.men.length), t('homeWater', hrs(q.way - q.done)))));
}

function buildings(R, c, p) {
  const { S, W } = R, a = c.site, near = list(p.near.map(k => nm(TOWNS[k])));
  return h('div.sec', h('h3', t('cWorks') + t('sComma') + t('level', num(c.lv))), h('p', t('cGrow', num(p.folk))), a ? h('b', t('cBuilding', work(a.kind), dur(a.need - a.done))) : null,
    Object.entries(c.works).map(([kind, lv]) => {
      const b = C.workPrice(S, c, kind), e = b && { colony: c.id, kind, c: b.coins, g: b.goods, m: b.minutes }, l = b && C.lackBuild(S, e, W);
      const effect = kind !== 'quay' ? work(kind, 'D') : c.line && !c.line.end && lv >= 2 && C.shortcut(S, p.near[0]) < 1 ? t('cFast', near, num(100 * (1 - C.shortcut(S, p.near[0])))) : t('cNear', near);
      return h('div.mp.many', h('div.q', h('b', work(kind) + t('sComma') + (lv ? t('level', num(lv)) : t('cBare'))), h('small', effect), b ? h('small', { style: 'display:block' }, goods(b.goods) + (b.minutes ? t('sComma') + t('studyN', dur(b.minutes)) : '')) : null, l ? h('div', warn(missing(l))) : null),
        b ? button([t('cBuild'), h('em', im('coins'), num(b.coins))], () => { R.act('cbuild', e); R.snd('built'); }, l) : h('small', t('cMax')));
    }));
}

const manifest = (folk, men, food, water) => [[folk, 'cFolk'], [men, 'cMen'], [food, 'cRations'], [water, 'cSkins']].filter(([n]) => n).map(([n, k]) => qty(n) + ' ' + t(k)).join(t('sComma')) || t('cEmpty');
function passage(ui, p, c, d) {
  const R = ui.R, { S, W } = R, ships = E.moored(S), draw = () => ui.drawPage(), soldiers = Q.free(S), beds = c ? C.homes(c) - c.folk : Math.floor(p.folk / 4);
  const max = { folk: Math.min(beds, C.villagers(S).length), food: Math.floor(Q.foodIn(S)), water: Math.floor(T.skins(S)) };
  const q = ships.find(q => E.of(q).men) ?? ships[0], b = c ? null : C.settlePrice();
  const a = d.send ??= { on: new Set(q ? [q.id] : []), folk: c ? 0 : Math.min(4, max.folk, q ? E.of(q).men : 0), food: Math.min(6, max.food), water: Math.min(6, max.water), men: {} };
  const l = ships.filter(q => a.on.has(q.id)), f = E.fleet(S, l), way = C.way({ spot: p.id }, f), kit = C.pack(S, a.food);
  const kinds = Object.keys(TROOPS).filter(k => soldiers.some(m => m.trade === k)), by = k => soldiers.filter(m => m.trade === k), men = kinds.flatMap(k => by(k).slice(0, a.men[k] ?? 0).map(m => m.id));
  const e = { ...(c ? { colony: c.id } : { spot: p.id, c: b.coins, g: b.goods }), ships: l.map(q => q.id), men, folk: a.folk, food: a.food, water: a.water };
  const lack = c ? C.lackSend(S, e) : C.lackSettle(S, e, W), title = t(c ? 'cSend' : 'cSettle');
  const pick = (o, k, n) => stepper(() => o[k] ?? 0, v => { o[k] = v; }, () => n, R, draw);
  return h('div.sec', h('h3', title), h('div.hd2', t('whichShips')), ships.length ? ui.pickShips(ships, a.on, draw) : warn(t('noShips')),
    row('home', t('cFolk'), t('cBeds', num(beds)), pick(a, 'folk', max.folk)),
    row('bread', t('cRations'), kit && goods(kit.load), pick(a, 'food', max.food)),
    row('waterskin', t('cSkins'), t('owned', num(max.water)), pick(a, 'water', max.water)),
    h('div.hd2', t('cMen')), kinds.length ? kinds.map(k => row('p-' + k, nm(TROOPS[k].n), TROOPS[k].ride && !f.ride ? t('noRide') : '', pick(a.men, k, by(k).length))) : h('small', t('noArmy')),
    h('div.gl', tag('p-spear', t('roomMen', num(a.folk + men.length), num(f.men))), tag('grain', t('cHold', qty(a.water + Q.sum(Object.values(kit?.load ?? {}))), num(f.hold)))),
    b ? h('div.gl', Object.entries(b.goods).map(([g, n]) => tag(g, num(n) + ' ' + cap(g)))) : null, l.length ? h('p', t('cVoyage', hrs(way), hrs(way * 2))) : null, warn(missing(lack) ?? (!c && (!a.food || !a.water) ? t('cPack') : null)),
    h('div.win', button([title, b ? h('em', im('coins'), num(b.coins)) : null], () => { d.send = null; R.act(c ? 'csend' : 'settle', e); R.snd('horn'); }, lack, !c || !!c.line)));
}

function trade(ui, p, c, d) {
  const R = ui.R, { S, W } = R, l = c.line, ships = E.moored(S), q = l && S.sea.ships.get(l.ship);
  const pick = (key, keys, label) => h('div.tabs2', keys.map(k => h('button.tag', { cls: d[key] === k ? 'on' : '', onclick: () => { d[key] = k; ui.drawPage(); } }, label(k))));
  if (!l && !ships.some(q => q.id === d.ship)) d.ship = ships[0]?.id;
  const e = l ? { colony: c.id, ship: null } : { colony: c.id, ship: d.ship, out: d.out, want: d.want }, lack = C.lackLine(S, e), a = C.line(S, c, l ?? e);
  const choose = l ? q ? row('s-' + q.kind, ui.shipName(q), [t('cOut') + t('sComma') + (l.out ? cap(l.out) : t('cAuto')), t('cBack') + t('sComma') + (l.want ? cap(l.want) : t('cAuto'))].join(t('sComma'))) : warn(t('l_cShip')) :
    [h('div.hd2', t('whichShips')), pick('ship', ships.map(q => q.id), id => ui.shipName(S.sea.ships.get(id))),
      h('div.hd2', t('cOut')), pick('out', [null, ...FOOD], g => g ? [im(g), cap(g), h('small', qty(Q.stock(S, g)))] : t('cAuto')),
      h('div.hd2', t('cBack')), pick('want', [null, ...p.gives], g => g ? [im(g), cap(g)] : t('cAuto'))];
  const aboard = l?.done ? row('s-dhow', t('cAboard') + t('sComma') + trip(l), l.done < l.way ? manifest(0, 0, l.food, l.water) : goods(l.brings) || t('cEmpty')) : null;
  const preview = a && !l?.end ? [h('div.hd2', t('cNext')), h('p', t('cLineD', qty(a.hours), qty(a.coins))),
    row('waterskin', t('cOut'), [goods(a.load), a.water ? qty(Math.min(a.water, T.skins(S))) + ' ' + t('cSkins') : null].filter(Boolean).join(t('sComma')) || t('cEmpty')),
    row(p.gives[0], t('cBack'), goods(a.brings) || t('cEmpty'), h('b', t('cWorth', qty(a.worth)))),
    a.water > T.skins(S) ? warn(t('cNoWater')) : null, !a.food && lasts(c, 'field') < a.way * 3 + 2 ? warn(t('cNoFood')) : null,
    Q.coins(S, W) < a.coins ? warn(t('cWait')) : null] : null;
  const label = l ? t(l.done ? 'cStop' : 'cEnd') + t('sComma') + t('cFree') : t('cStart') + (a ? t('sComma') + t('cRound', qty(a.coins)) : '');
  return h('div.sec', h('h3', t('cLine')), choose, aboard, preview, warn(missing(lack)), l?.end ? h('p', t('cSoon')) : h('div.win', button(label, () => R.act('cline', e), lack, !l)));
}

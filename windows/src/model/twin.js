// This laptop's half of a pair (the iPad's half is SlidePace/Engine/Twin.swift; both follow the same rules and are tried out with the same story).
// Records are only ever added and travel by themselves. This is for all that can change: for every single field the newest word counts, whichever device it was said on.
// It finds out by itself what he has changed, by comparing what is with what was.

const sorted = x => Array.isArray(x) ? x.map(sorted) : x && typeof x === 'object' ? Object.fromEntries(Object.keys(x).sort().filter(k => x[k] !== undefined).map(k => [k, sorted(x[k])])) : x;
/** Something small that both can say: nothing, yes or no, a number, a text. Lists and the like become a text that is always written the same way. */
export const small = v => v === undefined || v === null ? null : typeof v === 'object' ? 'json:' + JSON.stringify(sorted(v)) : v;
export const large = v => { if (typeof v !== 'string' || !v.startsWith('json:')) return v; try { return JSON.parse(v.slice(5)); } catch { return null; } };
const same = (a, b) => (a ?? null) === (b ?? null), DAY = 864e5, carried = what => !/^(subject|committee|lesson):/.test(what), path = (w, f) => w + '\u0001' + f, ORDER = ['committee:', 'subject:', 'lesson:', 'current', 'picture:', 'settings'], rank = w => { const i = ORDER.findIndex(o => w.startsWith(o)); return i < 0 ? ORDER.length : i; };

export class Twin {
  /**
   * @param saved what `text()` gave the last time
   * @param first on first sight: which device is believed. The iPad says 2.
   * A side is { state(): { what: { field: small value } }, apply(what, fields): a list of the fields that have to wait }
   */
  constructor(saved = null, first = 1) { let f = null; try { f = saved ? JSON.parse(saved) : null; } catch { /* it begins anew */ } this.known = f?.known ?? {}; this.here = new Set(f?.here ?? []); this.waiting = new Map(Object.entries(f?.waiting ?? {})); this.begun = !!f?.begun; this.first = first; this.keep = null; this.said = f?.said ?? 0; this.told = f?.told ?? 0; }
  text() { return JSON.stringify({ known: this.known, here: [...this.here].sort(), waiting: Object.fromEntries(this.waiting), begun: this.begun, said: this.said, told: this.told }); }
  /** Something was changed here that the other device cannot know yet. It stays like that until it has really been passed on, whatever happens in between. */
  get owes() { return this.said !== this.told; }
  /** `n`: what `said` was when the words were read that have arrived now. */
  passedOn(n) { if (this.told === n) return; this.told = n; this.keep?.(this); }

  /** Looks what he has changed since the last time. True if there is something new to say. */
  scan(side, now = Date.now()) {
    const state = side.state(), moment = Math.round(now), late = []; let said = false, changed = false;
    for (const [what, fields] of Object.entries(state)) {
      const k = this.known[what] ?? (this.known[what] = {}), isNew = !this.here.has(what), owed = {}; if (isNew) this.here.add(what);
      for (const [f, v] of Object.entries(fields)) {
        const w = k[f], p = path(what, f);
        if (!w) { const at = !carried(what) ? 0 : this.begun ? moment : this.first; k[f] = [at, v ?? null]; changed = true; if (at > 0) said = true; continue; }
        if (same(w[1], v)) { if (this.waiting.delete(p)) changed = true; continue; }
        // it came in only now, and the other device had already said something about it
        if (isNew && w[0] > 0) { owed[f] = w[1]; continue; }
        if (this.waiting.has(p)) { if (same(this.waiting.get(p), v)) { owed[f] = w[1]; continue; } this.waiting.delete(p); }
        k[f] = [Math.max(moment, w[0] + 1), v ?? null]; said = changed = true;
      }
      if (Object.keys(owed).length) late.push([what, owed]);
    }
    // a picture he has thrown away
    for (const what of [...this.here]) if (!state[what] && what.startsWith('picture:')) { this.here.delete(what); for (const [f, w] of Object.entries(this.known[what] ?? {})) if (w[1] !== null) { this.known[what][f] = [Math.max(moment, w[0] + 1), null]; said = true; } changed = true; }
    if (!this.begun) { this.begun = true; changed = true; } if (late.length) { this.take(late, side); changed = true; } if (said) this.said++; if (changed) this.keep?.(this); return said;
  }

  /** A complete copy brings records, plans and settings with it before its words are heard. What stands here because of that was said over there, at that hour: it is not a new word of this device. Otherwise an old copy would win over everything the other device has said since. */
  recognize(words, side, now) {
    const state = side.state(); let some = false;
    for (const [what, fields] of Object.entries(words ?? {})) { const mine = state[what]; if (!mine || what.length >= 200 || !fields || typeof fields !== 'object') continue; for (const [f, w] of Object.entries(fields)) { if (!Array.isArray(w) || !(w[0] < now + DAY) || !(f in mine) || !same(mine[f], w[1])) continue; const k = this.known[what]?.[f]; if (k && (same(k[1], w[1]) || k[0] >= w[0])) continue; (this.known[what] ??= {})[f] = [w[0], w[1] ?? null]; this.waiting.delete(path(what, f)); some = true; } }
    return some;
  }

  /** Takes over what the other device has said since, and tells whether anything changed here. */
  absorb(words, side, now = Date.now()) {
    const some = this.recognize(words, side, now); this.scan(side, now); const news = [];
    for (const [what, fields] of Object.entries(words ?? {})) {
      if (what.length >= 200 || !fields || typeof fields !== 'object') continue; const fresh = {};
      // a clock that runs a day ahead would win for ever
      for (const [f, w] of Object.entries(fields)) { if (!Array.isArray(w) || !(w[0] > (this.known[what]?.[f]?.[0] ?? -1)) || !(w[0] < now + DAY)) continue; (this.known[what] ??= {})[f] = [w[0], w[1] ?? null]; this.waiting.delete(path(what, f)); fresh[f] = w[1] ?? null; }
      if (Object.keys(fresh).length) news.push([what, fresh]);
    }
    if (!news.length) { if (some) this.keep?.(this); return false; } this.take(news, side); this.keep?.(this); return true;
  }

  take(list, side) {
    const before = side.state(), stay = new Map(); for (const [what, fields] of [...list].sort((a, b) => rank(a[0]) - rank(b[0]) || (a[0] < b[0] ? -1 : 1))) stay.set(what, new Set(side.apply(what, fields) ?? []));
    // what stands there now is what was said, even if this device writes it a little differently
    const after = side.state(); for (const [what, fields] of list) { const mine = after[what]; if (!mine) continue; this.here.add(what); for (const f of Object.keys(fields)) { const p = path(what, f), w = this.known[what]?.[f]; if (stay.get(what)?.has(f)) this.waiting.set(p, before[what]?.[f] ?? null); else if (f in mine && w) { this.known[what][f] = [w[0], mine[f] ?? null]; this.waiting.delete(p); } } }
  }

  /** Something that had to be fetched first is here now, and this is how this device writes it. */
  settle(what, field, value) { const w = this.known[what]?.[field]; if (!w) return; this.known[what][field] = [w[0], value ?? null]; this.waiting.delete(path(what, field)); if (value === null || value === undefined) this.here.delete(what); else this.here.add(what); this.keep?.(this); }

  /** An iPad that does not know about the pair yet has changed things the old way: they are taken as they are, and are nobody's word. */
  calm(side) { const state = side.state(); for (const [what, fields] of Object.entries(state)) { this.here.add(what); const k = this.known[what] ??= {}; for (const [f, v] of Object.entries(fields)) if (!k[f]) k[f] = [carried(what) ? this.first : 0, v ?? null]; else if (!same(k[f][1], v) && !this.waiting.has(path(what, f))) k[f] = [k[f][0], v ?? null]; } for (const what of [...this.here]) if (!state[what] && what.startsWith('picture:')) { this.here.delete(what); for (const [f, w] of Object.entries(this.known[what] ?? {})) this.known[what][f] = [w[0], null]; } this.begun = true; this.keep?.(this); }

  /** What nobody has ever changed is as the iPad has it. `state`: the plans in its backup. */
  follow(state, side) {
    const list = []; for (const [what, fields] of Object.entries(state)) { const k = this.known[what]; if (!k || !this.here.has(what)) continue; const n = {}; for (const [f, v] of Object.entries(fields)) if (k[f] && k[f][0] === 0 && !same(k[f][1], v)) { k[f] = [0, v ?? null]; n[f] = v ?? null; } if (Object.keys(n).length) list.push([what, n]); }
    if (list.length) { this.take(list, side); this.keep?.(this); } return list.length;
  }

  /** All that was ever said, by either of the two: whoever reads it knows everything. */
  words() { const out = {}; for (const [what, fields] of Object.entries(this.known)) { const l = Object.entries(fields).filter(([, w]) => w[0] > 0); if (l.length) out[what] = Object.fromEntries(l); } return out; }
}

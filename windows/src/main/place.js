// Where the small window stands. Only sums: no window is touched here, so all of it can be tried out by itself (test/place.mjs).
/** A margin around the thing, for its shadow. */
export const EDGE = 16;
export const within = (x, a, b) => Math.min(b, Math.max(a, x)), clampScale = x => within(x || 1, 0.5, 3);
/** A thing of a certain size, and how many times that size he wants it. A slab of slate (`free`) can have any width and height.
 *  The time and the rest stand beside it, right or left. The window has a `wing` for that on both sides, so that the thing never jumps when the words change sides; the empty wing
 *  is not there for the mouse, and may hang over the edge of the screen. The words need some height too (`tall`): over and under a flat thing there is a `rise`. */
export class Place {
  shape = { w: 224, h: 224, scale: 1, free: false, wing: 0, tall: 0, side: 'auto', always: true };
  /** The side the words are on now, and the wing and the rise when the window was last drawn. */
  hand = 'right'; drawn = { wing: 0, rise: 0 };
  get wing() { return Math.round(this.shape.wing * this.shape.scale); }
  get rise() { const s = this.shape; return s.wing ? Math.max(0, Math.round((s.tall - s.h) * s.scale / 2)) : 0; }
  get frame() { return { wing: this.wing, rise: this.rise }; }
  get size() { const s = this.shape; return { width: Math.round(s.w * s.scale) + 2 * this.wing + 2 * EDGE, height: Math.round(s.h * s.scale) + 2 * this.rise + 2 * EDGE }; }
  /** How much of the left of the window is empty. */
  get empty() { return this.hand === 'left' ? 0 : this.wing; }
  take(s) { if (!(s?.w >= 40 && s.w <= 1000 && s.h >= 20 && s.h <= 700)) return false; Object.assign(this.shape, { w: s.w, h: s.h, scale: s.free ? 1 : clampScale(s.scale), free: !!s.free, wing: s.wing > 0 && s.wing <= 400 ? s.wing : 0, tall: s.tall > 0 && s.tall <= 400 ? s.tall : 0, side: ['left', 'right'].includes(s.side) ? s.side : 'auto', always: s.always !== false }); return true; }
  /** The words go to the side he chose, or to the one where there is room: towards the middle of the screen. */
  turn(b, a) { this.hand = this.shape.side !== 'auto' ? this.shape.side : b.x + b.width / 2 > a.x + a.width / 2 ? 'left' : 'right'; return b; }
  /** The thing itself, and what stands beside it, stay on the screen; only its shadow may hang over the edge. */
  inside(b, a) { const e = this.empty; return { ...b, x: Math.round(within(b.x + e, a.x - EDGE, a.x + a.width - b.width + this.wing + EDGE)) - e, y: Math.round(within(b.y, a.y - EDGE, a.y + a.height - b.height + EDGE)) }; }
  /** Another size: the corner of the thing that is nearest to a corner of the screen stays where it is. */
  beside(b, a) {
    const z = this.size, { wing: w, rise: r } = this, { wing: was, rise: old } = this.drawn, right = b.x + b.width / 2 > a.x + a.width / 2, low = b.y + b.height / 2 > a.y + a.height / 2, to = { x: b.x + was - w + (right ? b.width - 2 * was - z.width + 2 * w : 0), y: low ? b.y + b.height - z.height - old + r : b.y + old - r, ...z };
    this.drawn = this.frame; return this.inside(this.turn(to, a), a);
  }
  /** The very first time: in the upper corner on the right. */
  first(a) { const z = this.size, w = this.wing; this.drawn = this.frame; return this.inside(this.turn({ x: a.x + a.width - z.width + w - 10 + EDGE, y: a.y + 10 - EDGE, ...z }, a), a); }
  /** Pulled by a corner, from `was`: the opposite corner of the thing stays where it is. */
  pulled(b, was, corner, dx, dy) {
    const s = this.shape, e = corner.includes('e') ? 1 : -1, d = corner.includes('s') ? 1 : -1; if (s.free) Object.assign(s, { w: Math.round(within(was.w + dx * e, 130, 900)), h: Math.round(within(was.h + dy * d, 48, 420)) }); else { const w = was.w * was.scale, h = was.h * was.scale; s.scale = clampScale(was.scale * (1 + (dx * e * w + dy * d * h) / (w * w + h * h))); }
    const z = this.size, n = this.wing, r = this.rise; this.drawn = this.frame; return { x: e > 0 ? b.x + was.wing - n : b.x + b.width - z.width - was.wing + n, y: d > 0 ? b.y + was.rise - r : b.y + b.height - z.height - was.rise + r, ...z };
  }
  /** One turn of the wheel. */
  step(up) { const s = this.shape, k = up ? 1.08 : 1 / 1.08; if (s.free) Object.assign(s, { w: Math.round(within(s.w * k, 130, 900)), h: Math.round(within(s.h * k, 48, 420)) }); else s.scale = clampScale(Math.round(s.scale * k * 100) / 100); }
  /** Let go: near an edge of the screen it rests at that edge. */
  rest(from, a) { this.turn(from, a); const near = 34, gap = 10 - EDGE, e = this.empty, end = { ...from }; for (const [k, lo, hi] of [['x', a.x + gap - e, a.x + a.width - from.width + this.wing - e - gap], ['y', a.y + gap, a.y + a.height - from.height - gap]]) { if (from[k] < lo + near) end[k] = lo; else if (from[k] > hi - near) end[k] = hi; } return this.inside(end, a); }
  /** Is the mouse on it: on the thing, or on what stands beside it when that can be seen (`open`)? Everywhere else a click belongs to whatever lies behind. */
  over(c, b, open) { const w = this.wing, l = b.x + EDGE + w, r = b.x + b.width - EDGE - w, t = b.y + EDGE, d = b.y + b.height - EDGE, rise = c.x > l - 6 && c.x < r + 6 ? this.rise : 0; return c.x >= l - (open && this.hand === 'left' ? w : 6) && c.x <= r + (open && this.hand === 'right' ? w : 6) && c.y >= t + rise - 6 && c.y <= d - rise + 6; }
}

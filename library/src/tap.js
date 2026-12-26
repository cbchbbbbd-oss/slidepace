/**
 * Every tap counts. WebKit on iPadOS 26 loses some of them while a page is busy: the finger comes and goes, and no click follows.
 * A button that has heard nothing a moment after the finger left it is pressed from here. Should its click come after all, it is not counted twice.
 */
const at = (x, y) => { const e = document.elementFromPoint(x, y); return e && e.closest ? e.closest('button') : null; };
/** The same button, or the one that was drawn in its place while the finger was on it. */
const same = (a, b) => a === b || (!a.isConnected && a.className === b.className && a.textContent === b.textContent && a.getAttribute('aria-label') === b.getAttribute('aria-label'));

export function everyTap(said = () => {}) {
  let down = null, downs = 0, heard = -1, late = null, rolled = -1e9; const quiet = { capture: true, passive: true };
  // a finger that stops a rolling row presses nothing
  addEventListener('scroll', () => { rolled = performance.now(); }, quiet);
  addEventListener('pointerdown', e => { downs++; const b = e.pointerType === 'touch' && e.isPrimary && e.target.closest ? e.target.closest('button') : null; down = b && performance.now() - rolled > 150 ? { b, x: e.clientX, y: e.clientY, t: e.timeStamp, now: performance.now() } : null; }, quiet);
  addEventListener('pointercancel', () => { down = null; }, quiet);
  addEventListener('pointerup', e => {
    const d = down; down = null; if (!d || rolled > d.now || e.timeStamp - d.t > 800 || Math.hypot(e.clientX - d.x, e.clientY - d.y) > 12) return; const b = at(e.clientX, e.clientY); if (!b || !same(d.b, b)) return;
    // counted in turns and not by the clock: what waits in the page has its say before that, however busy it was
    let turns = 0; const look = () => { if (heard >= d.now || !b.isConnected || b.disabled) return; if (++turns < 6) { setTimeout(look, 60); return; } late = { b, downs }; said(b); b.click(); }; setTimeout(look, 60);
  }, quiet);
  addEventListener('click', e => { const l = late; late = null; if (l && e.isTrusted && e.detail > 0 && downs === l.downs && e.target.closest && e.target.closest('button') === l.b) { e.stopImmediatePropagation(); e.preventDefault(); return; } if (l && !e.isTrusted && e.target === l.b) late = l; heard = performance.now(); }, true);
}

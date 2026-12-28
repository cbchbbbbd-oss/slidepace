// How fine the pictures are painted: as fine as the device manages without stumbling and without getting hot. It measures what the graphics chip really needs, where the device tells it; otherwise the time between two pictures. What it has learned it keeps for the next time.
const LOW = 0.5, clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export class Pace {
  constructor(gl, first = null) { this.gl = gl; this.scale = first?.s ? clamp(first.s, LOW, 1) : 1; this.lod = 1; this.top = 1; this.wall = null; this.raw = []; this.chip = []; this.wait = 0; this.open = []; this.x = null; try { this.x = gl.getExtension('EXT_disjoint_timer_query_webgl2'); } catch { /* it does not tell */ } this.fix = null; this.set(); }
  set() { this.steps = this.scale < 0.62 ? 3 : this.scale < 0.8 ? 2 : 1; this.lod = this.scale < 0.62 ? 0.72 : this.scale < 0.8 ? 0.86 : 1; }
  /** A fixed fineness he has chosen himself, or null for "find it out". */
  hold(v) { this.fix = v; if (v) { this.scale = v; this.set(); } }
  begin() { if (!this.x || this.on || this.open.length > 3) return; const q = this.gl.createQuery(); this.gl.beginQuery(this.x.TIME_ELAPSED_EXT, q); this.on = q; }
  end() { if (!this.on) return; this.gl.endQuery(this.x.TIME_ELAPSED_EXT); this.open.push(this.on); this.on = null; }
  poll() { const g = this.gl; if (!this.x) return; if (g.getParameter(this.x.GPU_DISJOINT_EXT)) { for (const q of this.open) g.deleteQuery(q); this.open = []; return; } while (this.open.length && g.getQueryParameter(this.open[0], g.QUERY_RESULT_AVAILABLE)) { const q = this.open.shift(), ms = g.getQueryParameter(q, g.QUERY_RESULT) / 1e6; g.deleteQuery(q); if (ms > 0.05 && ms < 400) this.chip.push(ms); } }
  /** ms since the last picture; gives true when the fineness has changed. `limit`: how long a picture may take. */
  push(ms, limit = 16.7) {
    this.poll(); if (this.fix) return false; this.raw.push(ms); const n = this.chip.length >= 14 ? this.chip : this.raw.length >= 34 ? this.raw : null; if (!n) return false; const s = n.slice().sort((a, b) => a - b), mid = s[s.length >> 1], real = n === this.chip, r = this.raw.slice().sort((a, b) => a - b), pace = r[r.length >> 1] ?? limit; this.chip.length = 0; this.raw.length = 0; this.mid = mid; this.real = real; const was = this.scale; this.wait--;
    // the chip has only two thirds of the time: the rest belongs to the page, and to the fan
    if (real) { const room = limit * 0.66, want = clamp(this.scale * Math.sqrt(room / mid), LOW, 1); if (mid > room * 1.12 && pace > limit * 1.12 || mid > limit) { this.scale = Math.max(LOW, Math.min(want, this.scale - 0.04)); this.wait = 5; } else if (this.scale < 1 && this.wait <= 0 && want > this.scale + 0.05) { this.scale = Math.min(1, this.scale + 0.08); this.wait = 3; } }
    else if (mid > limit * 1.32) { this.wall = this.scale; this.scale = Math.max(LOW, this.scale - (mid > limit * 1.9 ? 0.16 : 0.08)); this.wait = (this.miss = Math.min(8, (this.miss ?? 1) * 2)) * 6; } else if (this.scale < 1 && mid < limit * 1.1 && this.wait <= 0) { const up = this.scale + 0.08; if (this.wall === null || up < this.wall - 0.01 || this.miss < 8) { this.scale = Math.min(1, up); this.wait = 6; } }
    this.scale = Math.round(this.scale * 50) / 50; if (this.scale === was) return false; this.set(); return true; }
}

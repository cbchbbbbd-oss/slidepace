// What the days hold, counted from the sessions themselves. Everything a book tells comes from here.

export const DAY = 86400000;
/** The first book. Nothing before it is looked at. */
export const FIRST = { y: 2026, m: 12 };

const pad = n => String(n).padStart(2, '0');
export const stamp = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
export const startOfDay = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return d; };
export const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
export const monthKey = (y, m) => `${y}-${pad(m)}`;

/** The weeks of a month, Monday to Sunday, cut at its first and last day. */
export function weeksOf(y, m) {
  const end = new Date(y, m, 1), out = [];
  let a = new Date(y, m - 1, 1);
  while (a < end) {
    const to = addDays(a, 7 - (a.getDay() + 6) % 7);
    const b = to < end ? to : end;
    out.push({ n: out.length + 1, start: a, end: b });
    a = b;
  }
  return out;
}

/** The hours it really was on: from start to end, without the stops. */
export function spans(s) {
  const out = [];
  let t = s.a;
  for (const p of [...(s.p || [])].sort((x, y) => x[0] - y[0])) {
    const from = Math.min(Math.max(p[0], t), s.b);
    if (from > t) out.push([t, from]);
    t = Math.min(s.b, Math.max(t, p[0] + p[1] * 1000));
  }
  if (s.b > t) out.push([t, s.b]);
  return out.length ? out : [[s.a, Math.max(s.b, s.a + 1000)]];
}

/** Hands out the study time of a session over the clock, hour by hour. */
function spread(s, take) {
  const l = spans(s), wall = l.reduce((n, x) => n + x[1] - x[0], 0) / 1000;
  const share = wall > 0 ? Math.min(s.t, wall) / wall : 0;
  for (const [a, b] of l) {
    let t = a;
    while (t < b) {
      const d = new Date(t); d.setMinutes(60, 0, 0);
      const to = Math.min(b, d.getTime());
      take(t, (to - t) / 1000 * share);
      t = to;
    }
  }
}

const sum = (l, f = x => x) => l.reduce((n, x) => n + f(x), 0);
const most = (l, f) => l.reduce((a, b) => a === null || f(b) > f(a) ? b : a, null);

/**
 * Everything between two moments.
 * @param data what the app hands over (see README)
 */
export function tally(data, start, end, now = data.now) {
  const a = +start, b = +end;
  const subjects = new Map(data.subjects.map((s, i) => [s.id, { ...s, i }]));
  const who = id => subjects.get(id) || { id, name: '?', color: '#8a7a68', icon: 'books', i: 99 };
  const days = [];
  for (let d = startOfDay(a); +d < b; d = addDays(d, 1)) days.push({ date: d, key: stamp(d), sec: 0, by: new Map(), sittings: [], cups: 0, hours: new Array(24).fill(0) });
  const at = new Map(days.map(d => [d.key, d]));
  const hours = new Array(24).fill(0);

  // hours belong to the day they were studied on, also when a session passed midnight
  for (const s of data.sessions) {
    if (s.b <= a || s.a >= b) continue;
    spread(s, (t, sec) => {
      if (t < a || t >= b) return;
      const d = new Date(t), day = at.get(stamp(d));
      if (!day) return;
      day.sec += sec; day.hours[d.getHours()] += sec; hours[d.getHours()] += sec;
      day.by.set(s.s, (day.by.get(s.s) || 0) + sec);
    });
  }
  const mine = data.sessions.filter(s => s.a >= a && s.a < b).sort((x, y) => x.a - y.a);

  // one sitting is everything on one clock
  const sat = new Map();
  for (const s of mine) {
    const k = s.g || s.id, o = sat.get(k);
    if (o) { o.end = Math.max(o.end, s.b); o.sec += s.t; o.parts.push(s); } else sat.set(k, { start: s.a, end: s.b, sec: s.t, parts: [s] });
  }
  const sittings = [...sat.values()].sort((x, y) => x.start - y.start);
  for (const o of sittings) { o.subject = who(most(o.parts, p => p.t).s); const d = at.get(stamp(new Date(o.start))); if (d) d.sittings.push(o); }

  const by = new Map();
  for (const d of days) for (const [id, sec] of d.by) by.set(id, (by.get(id) || 0) + sec);
  const files = s => (s.f && s.f.length ? s.f : [['', s.t, s.n || null, 0]]);
  const list = [...by].map(([id, sec]) => {
    const own = mine.filter(s => s.s === id);
    const paged = own.flatMap(files).filter(f => f[2] > 0);
    return { ...who(id), sec, sittings: own.length, slides: sum(paged, f => f[2]), pagedSec: sum(paged, f => f[1]), longest: most(own, s => s.t) };
  }).sort((x, y) => y.sec - x.sec);

  const stops = [];
  for (const s of mine) for (const p of s.p || []) stops.push({ at: p[0], sec: p[1], why: p[2] || null, lost: !!p[3], subject: who(s.s) });
  const why = new Map();
  for (const x of stops) { const k = x.why || ''; const o = why.get(k) || { why: x.why, lost: x.lost, sec: 0, n: 0 }; o.sec += x.sec; o.n++; why.set(k, o); }
  // the longest time without a stop
  let run = 0;
  for (const s of mine) {
    if (!s.p) continue;
    let before = 0, gone = 0;
    for (const p of [...s.p].sort((x, y) => x[0] - y[0])) { const t = (p[0] - s.a) / 1000 - gone; run = Math.max(run, t - before); before = t; gone += p[1]; }
    run = Math.max(run, s.t - before);
  }

  for (const c of data.coffee || []) { const d = c >= a && c < b && at.get(stamp(new Date(c))); if (d) d.cups++; }
  const inside = t => t >= a && t < b;
  const three = h => hours[h] + hours[(h + 1) % 24] + hours[(h + 2) % 24];
  let peak = 0; for (let h = 1; h < 24; h++) if (three(h) > three(peak)) peak = h;
  const all = sum(hours) || 1;
  const night = sum([22, 23, 0, 1, 2, 3], h => hours[h]) / all, dawn = sum([4, 5, 6, 7, 8], h => hours[h]) / all;

  let streak = 0, n = 0;
  for (const d of days) { n = d.sec >= 900 ? n + 1 : 0; streak = Math.max(streak, n); }
  const ways = new Map();
  for (const s of mine) for (const w of s.w || []) ways.set(w, (ways.get(w) || 0) + s.t / s.w.length);

  const past = days.filter(d => +d.date <= now).length;
  const total = sum(days, d => d.sec);
  return {
    start: new Date(a), end: new Date(b), over: now >= b, days, past: Math.max(1, past), sec: total, perDay: total / Math.max(1, past),
    studied: days.filter(d => d.sec >= 60).length, best: total >= 60 ? most(days, d => d.sec) : null,
    subjects: list, sessions: mine, sittings, longest: most(sittings, s => s.sec), slides: sum(list, s => s.slides),
    hours, peak, peakShare: three(peak) / all, bird: night >= 0.34 ? 'owl' : dawn >= 0.25 ? 'rooster' : peak >= 6 && peak < 15 ? 'sun' : 'moon',
    stops, stopped: sum(stops, s => s.sec), lost: sum(stops, s => s.lost ? s.sec : 0), needed: sum(stops, s => s.why && !s.lost ? s.sec : 0),
    why: [...why.values()].sort((x, y) => (x.why ? 0 : 1) - (y.why ? 0 : 1) || y.sec - x.sec), run, knowsStops: mine.some(s => s.p),
    cups: sum(days, d => d.cups), finished: (data.lessons || []).filter(l => inside(l.done)).sort((x, y) => x.done - y.done),
    awards: (data.awards || []).filter(x => inside(x.at)).sort((x, y) => x.at - y.at), streak, goalDays: days.filter(d => d.sec >= (data.goal || 21600)).length,
    ways: [...ways].map(([way, sec]) => ({ way, sec })).sort((x, y) => y.sec - x.sec),
    notes: mine.filter(s => s.n && String(s.n).trim()).map(s => ({ at: s.a, text: String(s.n).trim() })),
    empty: total < 60,
  };
}

/** The books there are: one for each month from the first on, up to the one that is being written. */
export function volumes(data) {
  const now = new Date(data.now), out = [];
  let y = FIRST.y, m = FIRST.m;
  while (y < now.getFullYear() || (y === now.getFullYear() && m <= now.getMonth() + 1)) {
    out.push({ y, m, key: monthKey(y, m), start: new Date(y, m - 1, 1), end: new Date(y, m, 1), volume: out.length + 1 });
    m++; if (m > 12) { m = 1; y++; }
  }
  return out;
}

/** The moon on a day: 0 new, 0.5 full. Right to within a few hours, which is enough for a drawing. */
export function moon(t) {
  const days = (t - Date.UTC(2000, 0, 6, 18, 14)) / DAY, k = days / 29.530588853;
  // the main irregularities of its path
  const T = (Math.floor(k) * 29.530588853 + 5.26) / 36525, M = (2.5534 + 29.1053567 * Math.floor(k)) * Math.PI / 180, N = (201.5643 + 385.81693528 * Math.floor(k)) * Math.PI / 180;
  const late = (0.1734 * Math.sin(M) - 0.4068 * Math.sin(N)) / 29.530588853;
  return ((k - late) % 1 + 1) % 1;
}

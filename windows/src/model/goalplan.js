// What to do on which day: his free time of every day, laid out over his goals.
// He says three things: how long he is free on each day of the week, how long one page, lecture or time takes him, and how much of a goal he can take in one day. The rest is worked out here.
// Nothing is kept here, and no clock is read. The same goals give the same days on every device.
import { sum } from './records.js';

/** One day has 24 hours, and nobody plans more of it than this. */
const MOST = 16 * 60, AHEAD = 400, SMALL = 15;
/** The smallest piece of a goal that is handed out. A lecture may be cut in half, and into smaller parts if he takes less than half of one in a day. */
const pieceOf = g => g.unit === 'lectures' && g.most && g.most < g.minutesEach / 2 ? 0.1 : PIECE[g.unit], PIECE = { pages: 1, lectures: 0.5, hours: 0.25, weekly: 1, money: 1, done: 1 };
const asleep = (naps, d) => naps.some(([a, b]) => a <= d && d < b), weekdayAt = n => (n + 4) % 7 + 1, tidy = x => Math.round(x * 1e4) / 1e4;

/** The minutes he is free on a day. What he said for this one day counts before what he said for every such weekday. */
export function freeOn(S, d) { if (S.offs.includes(d)) return 0; const h = S.time.days.get(d) ?? S.time.week[weekdayAt(d) - 1]; return Math.min(MOST, Math.round(h * 60)); }
/** The minutes his lectures take. They stand beside his free time, or, if he says that his free time is for everything (keep), they come first in it. */
export function studyOn(S, d) { const n = S.offs.includes(d) ? 0 : Math.min(MOST, Math.round(S.studyHours(d) * 60)); return S.time.keep ? Math.min(freeOn(S, d), n) : n; }

/** The days on which a goal may be worked on, from today to its end. */
const opens = (g, d) => !asleep(g.naps, d) && (!g.days || g.days.includes(weekdayAt(d)));
/** The most minutes that one day takes of a goal. A step cannot be cut, so one of them always finds its place. */
const limit = g => g.most ? Math.max(g.most, pieceOf(g) * g.minutesEach) : Infinity;
/** What counts by itself while he studies does not need time of its own: it lives inside his lectures. */
const inStudy = g => g.auto && !!g.subject;

/**
 * Lays the goals out over the days.
 * First what comes every week (it is small, and cannot be made up for later), then what has a day (the nearest first, and studying before the rest shortly before an exam), then the rest in what is left.
 * A goal with a day is spread over all of its days: more on a day with more time, less on a full one.
 * What is already done today stays in today's share, so that the day does not grow while he works on it.
 */
export function planOf(S, trial = false) {
  const T = S.today, len = Math.min(AHEAD, Math.max(35, ...S.on.map(g => (g.end ?? T) - T + 8))), days = Array.from({ length: len }, (_, i) => { const day = T + i, free = freeOn(S, day), study = studyOn(S, day), open = S.time.keep ? free - study : free; return { day, free, study, open, room: open, within: study, slack: SMALL, items: [] }; }), by = new Map(), rows = S.on.filter(g => g.state !== 'open' || g.most || g.usual);
  const near = S.exams.some(x => x.day >= T && x.day - T <= 21), rank = g => g.unit === 'weekly' ? 0 : g.end === null ? 3 : near && (g.subject || g.part === 'study') ? 1 : 2, order = [...rows].sort((a, b) => rank(a) - rank(b) || (a.end ?? Infinity) - (b.end ?? Infinity) || a.start - b.start || (a.id < b.id ? -1 : 1));
  const pool = g => inStudy(g) ? 'within' : 'room', take = (x, k, m) => { x[k] -= m; if (x[k] < 0) { x.slack = Math.max(0, x.slack + x[k]); x[k] = 0; } }, give = (g, x, amount, minutes) => { take(x, pool(g), minutes); x.items.push({ g, amount: tidy(amount), minutes: Math.round(minutes) }); };
  for (const g of order) by.set(g.id, g.unit === 'weekly' ? weekly(g) : g.unit === 'money' ? money(g) : spread(g));
  const at = new Map(days.map(x => [x.day, x])); for (const x of days) { x.used = Math.round(sum(x.items.filter(i => !inStudy(i.g)), i => i.minutes)); x.left = Math.max(0, x.open - x.used); }
  const missed = order.map(g => by.get(g.id)).filter(p => p && !p.fits); if (!trial) for (const p of missed.slice(0, 3)) if (p.g.unit !== 'weekly' && p.g.unit !== 'money') p.ways = ways(p);
  return { days, by, on: d => at.get(d) ?? null, today: days[0], short: missed, next: order.map(g => by.get(g.id)).find(p => p && p.now > 0) ?? null };

  /** Something that comes so many times a week: on the days with the most time, never twice on one, and not one after the other if it can be helped. */
  function weekly(g) {
    const each = g.minutesEach, amounts = new Map(); let short = 0;
    for (let i = 0; i < Math.min(len, 35);) {
      const from = days[i].day, monday = from - (weekdayAt(from) - S.weekStart + 7) % 7, end = Math.min(monday + 6, g.end ?? Infinity), week = []; let k = i; for (; k < len && days[k].day <= monday + 6; k++) if (days[k].day <= end && opens(g, days[k].day)) week.push(days[k]);
      let done = 0; for (let d = monday; d < T; d++) done += g.byDay.get(d) ?? 0; const all = Math.max(0, 7 - (monday < g.start ? g.start - monday : 0)), want = Math.max(0, Math.min(week.length, (i ? g.target : Math.round(g.target * all / 7) - done)));
      const taken = new Set(); for (let n = 0; n < want; n++) { const said = week.find(x => x.day === T && g.today && !taken.has(x)), fits = week.filter(x => !taken.has(x) && x[pool(g)] >= each), l = said ? [said] : fits.length ? fits : []; if (!l.length) { short++; continue; }
        const x = l.map(x => ({ x, v: Math.min(3, x[pool(g)] / Math.max(1, each)) - ([...taken].some(y => Math.abs(y.day - x.day) === 1) ? 3 : 0) - (x.day - from) * 0.01 })).sort((a, b) => b.v - a.v)[0].x; taken.add(x); give(g, x, 1, each); amounts.set(x.day, 1); }
      i = k;
    }
    return tell(g, amounts, { total: null, short: short ? short * each : 0, lack: short });
  }

  /** Money takes no time. It is put aside once a week, on the first day that is open. */
  function money(g) {
    const amounts = new Map(), left = g.left === null ? null : tidy(g.left + g.today); if (!left || g.end === null) return tell(g, amounts, { total: left, short: 0 });
    const weeks = []; for (const x of days) if (x.day <= Math.max(g.end, T) && opens(g, x.day) && (!weeks.length || x.day - weeks.at(-1) >= 7)) weeks.push(x.day); const step = left >= 1000 ? 10 : left >= 100 ? 5 : 1; let given = 0; weeks.forEach((d, i) => { const upTo = i === weeks.length - 1 ? left : Math.min(left, Math.round(left * (i + 1) / weeks.length / step) * step), n = tidy(upTo - given); if (n > 0) { given = upTo; amounts.set(d, n); at_(d).items.push({ g, amount: n, minutes: 0 }); } });
    return tell(g, amounts, { total: left, short: 0, lack: weeks.length ? 0 : left });
  }
  function at_(d) { return days[d - T]; }

  function spread(g) {
    const each = Math.max(0.1, g.minutesEach), piece = pieceOf(g), amounts = new Map(), left = g.left === null ? null : tidy(g.left + g.today), late = g.end !== null && g.end < T, end = g.end === null ? T + len - 1 : late ? T + 13 : g.end, mine = days.filter(x => x.day <= end && opens(g, x.day)), room = x => Math.max(0, Math.min(limit(g), x[pool(g)]));
    // without an end or a whole, so much a day as he said or as he usually does
    if (left === null || g.end === null) {
      const a = Math.min(g.most ?? (g.usual ? Math.max(SMALL, g.usual * each) : Math.max(each * piece, 30)), MOST); let rest = left === null ? Infinity : left * each; const chunk = Math.max(piece, Math.ceil(SMALL / each / piece) * piece); let owed = 0;
      for (const x of mine) { if (rest <= 1e-6) break; owed += Math.min(room(x), a, rest - owed); const n = Math.min(left === null ? Infinity : rest / each, Math.floor(owed / each / chunk + 1e-6) * chunk || (rest - owed < 1e-6 && left !== null ? rest / each : 0)); if (n > 0) { const whole = left !== null && rest / each - n < piece ? rest / each : n; if (whole * each > room(x) + x.slack) continue; give(g, x, whole, whole * each); amounts.set(x.day, tidy(whole)); rest -= whole * each; owed = 0; } }
      return tell(g, amounts, { total: left, short: 0, open: rest > 1e-6 && left !== null });
    }
    const need = left * each, most = sum(mine, room); if (need <= 1e-6) return tell(g, amounts, { total: left, short: 0 });
    // the same part of every day's free time, as large as it has to be
    const base = x => pool(g) === 'within' ? x.study : x.open, at = k => sum(mine, x => Math.min(room(x), k * base(x))); let k = 1; if (most > need) { let a = 0, b = 1; for (let i = 0; i < 40; i++) { k = (a + b) / 2; if (at(k) < need) a = k; else b = k; } k = b; }
    // a little every day is no way to work: below a quarter of an hour a day it is gathered into fewer days
    const chunk = need / mine.length >= SMALL ? piece : Math.min(left, Math.max(piece, Math.ceil(SMALL / each / piece) * piece)); let sum_ = 0, given = 0; const goal = Math.min(left, most / each);
    mine.forEach((x, i) => { sum_ += Math.min(room(x), k * base(x)) / each; const last = i === mine.length - 1, upTo = last ? goal : Math.min(goal, Math.round(sum_ / chunk + 0.02) * chunk); let n = tidy(upTo - given); if (n * each > room(x) + x.slack) n = Math.floor((room(x) + 1e-6) / each / piece) * piece; if (last && n < goal - given - 1e-6) n = Math.max(0, n); if (n <= 0 || (g.unit !== 'pages' && n < piece - 1e-6)) return; if (left - given - n < piece * 0.999 && left - given - n > 0 && (left - given) * each <= room(x) + x.slack) n = left - given; given += n; amounts.set(x.day, tidy(n)); give(g, x, n, n * each); });
    // what rounding left over goes to the days that still have room, the first ones first; a last few minutes go to the longest day
    const more = (x, n) => { const had = x.items.find(i => i.g === g); if (had) { take(x, pool(g), n * each); had.amount = tidy(had.amount + n); had.minutes = Math.round(had.amount * each); } else give(g, x, n, n * each); amounts.set(x.day, tidy((amounts.get(x.day) ?? 0) + n)); given = tidy(given + n); };
    for (const x of mine) { if (left - given < 1e-6) break; const has = (amounts.get(x.day) ?? 0) * each, n = Math.min(left - given, Math.floor((Math.min(limit(g) - has, x[pool(g)]) + 1e-6) / each / piece) * piece); if (n > 0) more(x, tidy(n)); }
    const rest = tidy(left - given); if (rest > 0 && rest * each <= 5 && amounts.size) more(mine.reduce((a, x) => x.free > a.free ? x : a), rest);
    const lack = tidy(left - given), short = lack * each; return tell(g, amounts, { total: left, short, lack, late, most, need, mine });
  }

  /** What there is to say about a goal: today's share, the day it ends, and if it does not fit, the three ways out. */
  function tell(g, amounts, o) {
    const share = amounts.get(T) ?? 0, last = amounts.size ? Math.max(...amounts.keys()) : null, p = { g, amounts, share, now: tidy(Math.max(0, share - g.today)), minutes: Math.round(share * g.minutesEach), ends: g.unit === 'weekly' || o.open || o.short ? null : last, short: Math.round(o.short ?? 0), lack: o.lack ?? 0, late: !!o.late, fits: !o.short && !(g.unit === 'money' && o.lack) };
    p.perDay = amounts.size ? sum([...amounts.values()]) / amounts.size : 0; if (g.end !== null && last !== null && !p.short && o.mine) { let n = 0, first = last; for (const x of o.mine) { n += Math.max(0, Math.min(limit(g), x[pool(g)] + (amounts.get(x.day) ?? 0) * g.minutesEach)); if (n >= o.need) { first = x.day; break; } } p.spare = Math.max(0, g.end - first); }
    return p;
  }
  /**
   * The ways out of a goal that does not fit: a later day, more minutes a day, or less of it, if at least a third of it is left.
   * None of them is reckoned. Each is tried on the whole plan, with all his other goals in it, and only what really works is offered.
   */
  function ways(p) {
    const g = p.g, piece = pieceOf(g), fits = x => { const q = planOf({ ...S, on: S.on.map(y => y === g ? { ...g, ...x } : y) }, true).by.get(g.id); return !q || q.fits; };
    // the smallest step that is enough: twice as far each time, and then back
    const least = (from, top, works) => { let no = from, step = 1, yes = null; while (yes === null) { const n = Math.min(top, no + step); if (works(n)) yes = n; else if (n >= top) return null; else { no = n; step *= 2; } } while (yes - no > 1) { const m = Math.floor((yes + no) / 2); if (works(m)) yes = m; else no = m; } return yes; };
    const from = Math.max(g.end, T), cut = Math.ceil(p.lack / piece - 1e-6), most = Math.floor((g.left - piece) / piece), less = g.unit === 'done' || cut > most ? null : least(cut - 1, most, n => fits({ left: tidy(g.left - n * piece), whole: tidy(g.whole - n * piece) }));
    return { later: least(from, T + AHEAD - 9, d => fits({ end: d })), most: g.most ? (n => n && n * 5)(least(Math.floor(g.most / 5), 96, n => fits({ most: n * 5 }))) : null, less: less === null || g.whole - less * piece < g.whole / 3 ? null : tidy(g.whole - less * piece) };
  }
}

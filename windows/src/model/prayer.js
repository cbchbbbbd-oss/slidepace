// The calls to prayer in Lefkoşa: the table of the religious affairs office when it was downloaded, and otherwise worked out from the sun, to the minute or one beside it.
// Line for line the rules of the iPad app (Model/Prayer.swift). All tables: day "2026-12-28" -> six minutes after midnight, local: imsak, sunrise, dhuhr, asr, maghrib, isha.
export const SITE = 'https://www.kktcdinisleri.com/namaz-vakitleri', ZONE = 'Asia/Famagusta', PRAYERS = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const LAT = 35.1856, LON = 33.3823, DEG = Math.PI / 180, FRIDAY = 12 * 60 + 30;
/** How many minutes the office's table stands beside the sun itself, for each of the six. */
const BESIDE = [2.15, -4.95, 7, 6.2, 9.2, 2.1];
const sin = x => Math.sin(x * DEG), cos = x => Math.cos(x * DEG), mod = (a, b) => ((a % b) + b) % b, two = n => String(n).padStart(2, '0'), pieces = d => d.split('-').map(Number), noon = d => { const [y, m, x] = pieces(d); return Date.UTC(y, m - 1, x, 10); };

function sun(jd) {
  const D = jd - 2451545, g = mod(357.529 + 0.98560028 * D, 360), q = mod(280.459 + 0.98564736 * D, 360), L = q + 1.915 * sin(g) + 0.02 * sin(2 * g), e = 23.439 - 0.00000036 * D;
  let late = q / 15 - mod(Math.atan2(cos(e) * sin(L), cos(L)) / DEG / 15, 24); late -= Math.round(late / 24) * 24; return { height: Math.asin(sin(e) * sin(L)) / DEG, late };
}
/** The six of a day in hours UTC, from the sun alone. */
function bySun(day) {
  const start = noon(day) / 864e5 - 10 / 24 + 2440587.5, middle = h => 12 - LON / 15 - sun(start + h / 24).late;
  const at = (angle, from, side) => { let h = from; for (let i = 0; i < 3; i++) { const s = sun(start + h / 24); h = 12 - LON / 15 - s.late + side * Math.acos((-sin(angle) - sin(LAT) * sin(s.height)) / (cos(LAT) * cos(s.height))) / DEG / 15; } return h; };
  let shadow = 13; for (let i = 0; i < 3; i++) { const s = sun(start + shadow / 24), a = Math.atan(1 / (1 + Math.tan(Math.abs(LAT - s.height) * DEG))) / DEG; shadow = middle(shadow) + Math.acos((sin(a) - sin(LAT) * sin(s.height)) / (cos(LAT) * cos(s.height))) / DEG / 15; }
  return [at(18, 3, -1), at(0.833, 5, -1), middle(middle(10)), shadow, at(0.833, 16, 1), at(17, 17, 1)];
}
const clockOf = new Intl.DateTimeFormat('en-GB', { timeZone: ZONE, hour: 'numeric', hourCycle: 'h23' }), dayIn = new Intl.DateTimeFormat('en-CA', { timeZone: ZONE, year: 'numeric', month: '2-digit', day: '2-digit' }), islamic = new Intl.DateTimeFormat('en-u-ca-islamic-umalqura', { timeZone: 'UTC', month: 'numeric' });
/** Hours the clocks there are ahead of UTC on that day. */
const ahead = day => +clockOf.format(noon(day)) - 10;
export const ramadan = day => parseInt(islamic.format(noon(day))) === 9;
export const friday = day => new Date(noon(day)).getUTCDay() === 5;
export const dayThere = now => dayIn.format(now);
export const addDay = (day, n) => new Date(noon(day) + n * 864e5).toISOString().slice(0, 10);

export function worked(day) { const h = ahead(day); return bySun(day).map((x, i) => Math.round((x + h) * 60 + BESIDE[i])); }
/** The six as they are called: from the table, or worked out. At noon on a Friday the table says when the Friday prayer is. */
export function timesOf(day, table = {}) { const l = table[day]; if (l) return l; const w = worked(day); if (friday(day)) w[2] = Math.max(FRIDAY, w[2]); return w; }
/** The five calls of a day. Fajr is called an hour before sunrise, in Ramadan when the fast begins. */
export function calls(day, table = {}) {
  const l = timesOf(day, table), [y, m, d] = pieces(day), zero = Date.UTC(y, m - 1, d) - ahead(day) * 36e5, minutes = [ramadan(day) ? l[0] : l[1] - 60, l[2], l[3], l[4], l[5]];
  return PRAYERS.map((id, i) => ({ id, day, at: zero + minutes[i] * 6e4, friday: id === 'dhuhr' && friday(day), known: !!table[day] }));
}
/** The next calls from now on. */
export function comingCalls(now, table = {}, n = 5) { const out = []; let day = dayThere(now); for (let i = 0; out.length < n && i < 4; i++, day = addDay(day, 1)) out.push(...calls(day, table).filter(c => c.at > now)); return out.slice(0, n); }

const MONTHS = ['ocak', 'şubat', 'mart', 'nisan', 'mayıs', 'haziran', 'temmuz', 'ağustos', 'eylül', 'ekim', 'kasım', 'aralık'], NAMES = MONTHS.join('|');
/** Reads the page of the office: every line with a day and six times that the sun agrees with. Whatever else stands there is left alone. */
export function readTimes(page, now) {
  const text = page.replace(/<(script|style)\b[\s\S]*?<\/\1>/gi, ' ').replace(/<[^>]*>/g, ' ').replace(/&nbsp;|&#160;|\u00a0/g, ' ').toLocaleLowerCase('tr').replace(/\s+/g, ' '), out = {}, year = +dayThere(now).slice(0, 4), rows = /(?:\d{1,2}[:.]\d{2}[ |,;–-]*){6}/g; let from = 0, m;
  while ((m = rows.exec(text))) {
    const before = text.slice(Math.max(from, m.index - 80), m.index), all = text.slice(0, m.index); from = m.index + m[0].length;
    const minutes = m[0].match(/\d{1,2}[:.]\d{2}/g).map(x => { const [h, i] = x.split(/[:.]/).map(Number); return h * 60 + i; }), full = [...before.matchAll(/(\d{4})-(\d{2})-(\d{2})/g)].at(-1), short = [...before.matchAll(/(\d{1,2})[./](\d{1,2})[./](\d{4})/g)].at(-1), word = [...before.matchAll(new RegExp(`(\\d{1,2}) (${NAMES})(?: (\\d{4}))?`, 'g'))].at(-1), alone = [...before.matchAll(/(?:^| )(\d{1,2})(?= |$)/g)].at(-1), head = [...all.matchAll(new RegExp(`(${NAMES}) (\\d{4})`, 'g'))].at(-1);
    const y = full ? +full[1] : short ? +short[3] : +(word?.[3] ?? head?.[2] ?? year), n = full ? +full[2] : short ? +short[2] : MONTHS.indexOf(word?.[2] ?? head?.[1] ?? '') + 1, d = +(full?.[3] ?? short?.[1] ?? word?.[1] ?? alone?.[1] ?? 0);
    if (!(n >= 1 && d >= 1 && d <= 31)) continue; const day = `${y}-${two(n)}-${two(d)}`; if (new Date(Date.UTC(y, n - 1, d)).getUTCDate() !== d || !(y > 2000 && y < 2200)) continue; const w = worked(day);
    if (minutes.every((x, i) => Math.abs(x - w[i]) <= (i === 2 && friday(day) ? 100 : 15))) out[day] = minutes;
  }
  return out;
}
/** What is kept: the last two weeks and all that is to come. */
export function keepTimes(old, fresh, now) { const first = addDay(dayThere(now), -14); return Object.fromEntries(Object.entries({ ...old, ...fresh }).filter(([d]) => d >= first).sort(([a], [b]) => a < b ? -1 : 1)); }

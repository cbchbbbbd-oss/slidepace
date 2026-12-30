// English or Arabic, with the sentences of the iPad app.
export const lang = { code: 'en', ar: {}, en: { 'unit.hours': 'h', 'unit.minutes': 'm' }, forms: {} };
export const isArabic = () => lang.code === 'ar';
export const locale = () => isArabic() ? 'ar-u-nu-latn-ca-gregory' : 'en-US';
export const t = k => isArabic() ? lang.ar[k] ?? k : lang.en[k] ?? k;
export function f(k, ...a) {
  const form = isArabic() ? t(k) : lang.forms[k] ?? t(k); let i = 0;
  const s = form.replace(/%(?:(\d+)\$)?[@d]|%%/g, (m, n) => m === '%%' ? '%' : String(a[n ? n - 1 : i++] ?? ''));
  return form.includes('{') ? agree(s) : s;
}
/** Makes each noun go with the number before it: "%@ {day|days}", in Arabic "%@ {يوم|يومين|أيام|يوم}" for 1 | 2 | 3 to 10 | the rest. */
export function agree(s) {
  let out = '', rest = s, m;
  while ((m = /\{([^}]*)\}/.exec(rest))) {
    const head = rest.slice(0, m.index), forms = m[1].split('|'), q = /([\d.٫]*)( *)$/.exec(head), n = /^\d+$/.test(q[1]) ? +q[1] : 0; rest = rest.slice(m.index + m[0].length);
    if (forms.length === 4) out += n === 1 || n === 2 ? head.slice(0, head.length - q[0].length) + forms[n - 1] : head + forms[n % 100 >= 3 && n % 100 <= 10 ? 2 : 3];
    else out += head + (n === 1 ? forms[0] : forms[forms.length - 1]);
  }
  return out + rest;
}
/** Joins pieces into one line. In Arabic each keeps its own direction, so an English name can't shuffle the numbers after it. */
export const line = l => { l = l.filter(x => x !== null && x !== undefined && x !== ''); return isArabic() ? '\u200F' + l.map(x => '\u2068' + x + '\u2069').join('، ') : l.join(', '); };

const two = n => String(n).padStart(2, '0');
export const Fmt = {
  num: n => String(n),
  /** 4:05 or 1:02:05 */
  clock(x) { const s = Math.max(0, Math.floor(x)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return h ? `${h}:${two(m)}:${two(s % 60)}` : `${m}:${two(s % 60)}`; },
  /** What is left, rounded up, so that a fresh slide of 5 minutes shows 5:00. */
  countdown: x => Fmt.clock(Math.ceil(Math.max(0, x) - 1e-6)),
  /** 2h 15m */
  duration(x) { const n = Math.floor(Math.max(0, x) / 60 + 1e-9), h = Math.floor(n / 60), m = n % 60, hu = t('unit.hours'), mu = t('unit.minutes'); return !h ? m + mu : !m ? h + hu : `${h}${hu} ${m}${mu}`; },
  date: (d, o) => new Intl.DateTimeFormat(locale(), o).format(d),
};

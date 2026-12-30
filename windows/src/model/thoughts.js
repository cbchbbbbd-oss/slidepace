// What came to his mind while he studied and could wait. Each stands as a line with its time in the note of its session; here they are a short list to tick off.
// The records are only read: what is done is a list of its own among the settings.
const LINE = /^\d\d:\d\d (.*\S)\s*$/, DAYS = 14, MOST = 12, id = (s, i) => `${String(s.id).slice(0, 8).toLowerCase()}.${i}`;
export const doneList = text => String(text ?? '').split(',').filter(x => /^[0-9a-f]{8}\.\d+$/.test(x));
/** Of the last two weeks, the newest first: [{ id, text, at, subject }]. */
export function thoughts(sittings, now) {
  const out = []; for (const s of sittings) { const at = Date.parse(s.endedAt); if (!(at > now - DAYS * 864e5) || !s.note) continue; String(s.note).split(/\r?\n/).forEach((l, i) => { const m = LINE.exec(l); if (m) out.push({ id: id(s, i), text: m[1], at, n: i, subject: s.subjectID }); }); }
  return out.sort((a, b) => b.at - a.at || a.n - b.n);
}
export const waiting = (all, done) => { const d = new Set(doneList(done)); return all.filter(x => !d.has(x.id)).slice(0, MOST); };
/** The list after a press. What has left the two weeks is forgotten. */
export function ticked(all, done, x, on) { const d = new Set(doneList(done)); if (on) d.add(x); else d.delete(x); return all.map(y => y.id).filter(y => d.has(y)).sort().join(','); }

// The sounds of the iPad.
const kept = {}; let on = null;
/** What can ring when the time is up: his choice, and what each is called. The files are the same on the iPad (tools/make_sounds.py). */
export const ALARMS = [['marimba', 'Marimba'], ['kalimba', 'Kalimba'], ['harp', 'Harp'], ['orbit', 'Orbit'], ['pulse', 'Clear tones'], ['wood', 'Wood blocks'], ['birds', 'Birds'], ['bell', 'The old bell'], ['none', 'Silent']];
/** What may sound quietly under the study (calm.js makes them). */
export const CALMS = [['none', 'Silent'], ['rain', 'Rain'], ['brown', 'Brown noise'], ['sea', 'The sea'], ['cabin', 'Aeroplane cabin'], ['wind', 'Wind in trees']];
const player = file => kept[file] ?? (kept[file] = new Audio(`sounds/${file}.wav`)), note = name => { window.played = [...(window.played ?? []).slice(-40), name]; };
export const sound = {
  volume: 1,
  play(name, volume = 1) { if (!name) return; const a = player(name); a.volume = Math.min(1, volume * this.volume); a.currentTime = 0; a.play().catch(() => {}); note(name); },
  /** The time is up. It rings until it is over, or until he does something. */
  ring(which, volume = 1) { if (!which || which === 'none') return; this.stop(); const a = player(which === 'bell' || which === 'call' ? which : 'alarm-' + which); a.volume = Math.max(0.02, Math.min(1, volume)); a.currentTime = 0; a.play().catch(() => {}); on = a; note('bell'); window.rang = which; },
  stop() { if (on) { on.pause(); on = null; } },
};

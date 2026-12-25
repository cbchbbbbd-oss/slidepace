// The bells of the iPad.
const kept = {}; let on = null;
export const sound = {
  volume: 1,
  play(name, volume = 1) { if (!name) return; const a = kept[name] ?? (kept[name] = new Audio(`sounds/${name}.wav`)); a.volume = Math.min(1, volume * this.volume); a.currentTime = 0; a.play().catch(() => {}); if (name === 'bell') on = a; window.played = [...(window.played ?? []).slice(-40), name]; },
  stop() { if (on) { on.pause(); on = null; } },
};

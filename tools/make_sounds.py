"""Synthesizes the app's alert sounds as 44.1 kHz 16-bit mono WAV files."""
import sys, wave
import numpy as np

SR = 44100

def env(n, attack=0.004, release=0.06):
    t = np.arange(n) / SR
    a = np.clip(t / attack, 0, 1)
    r = np.clip((n / SR - t) / release, 0, 1)
    return a * r

def tone(freq, dur, harmonics=((1, 1.0),), decay=None, attack=0.004, release=0.06):
    n = int(SR * dur)
    t = np.arange(n) / SR
    y = sum(amp * np.sin(2 * np.pi * freq * k * t) for k, amp in harmonics)
    if decay:
        y = y * np.exp(-t / decay)
    return y * env(n, attack, release)

def silence(d):
    return np.zeros(int(SR * d))

def normalize(y, loud_db=-8.0, ceiling_db=-1.0):
    """Matches perceived loudness (loudest 50 ms window) across sounds, with a soft peak limiter."""
    y = y - np.mean(y)
    win = int(SR * 0.05)
    rms = max(np.sqrt(np.mean(y[i:i + win] ** 2)) for i in range(0, max(1, len(y) - win), win // 4))
    y = y * (10 ** (loud_db / 20) / rms)
    c = 10 ** (ceiling_db / 20)
    return np.tanh(y / c) * c

def write(path, y):
    data = (np.clip(y, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

def beep():
    # two short clean beeps, like a kitchen timer but softer
    b = tone(1046.5, 0.11, ((1, 1.0), (2, 0.08)), release=0.03)
    return np.concatenate([b, silence(0.07), b, silence(0.05)])

def toot():
    # a single warm "toot": low-mid square-ish tone with gentle edges
    return np.concatenate([tone(587.3, 0.38, ((1, 1.0), (3, 0.22), (5, 0.08)), attack=0.012, release=0.09), silence(0.05)])

def chime():
    # two bell notes (E6 then C6) with inharmonic partials
    partials = ((1, 1.0), (2.01, 0.35), (3.0, 0.12), (4.17, 0.07))
    a = tone(1318.5, 1.1, partials, decay=0.35, attack=0.002, release=0.2)
    b = tone(1046.5, 1.3, partials, decay=0.42, attack=0.002, release=0.25)
    out = np.zeros(len(b) + int(SR * 0.16))
    out[:len(a)] += a
    out[int(SR * 0.16):] += b
    return out

def knock():
    # two soft wooden knocks
    rng = np.random.default_rng(7)
    def one():
        n = int(SR * 0.09)
        t = np.arange(n) / SR
        body = np.sin(2 * np.pi * 820 * t) * np.exp(-t / 0.018) + 0.5 * np.sin(2 * np.pi * 1640 * t) * np.exp(-t / 0.010)
        click = rng.normal(0, 1, n) * np.exp(-t / 0.002) * 0.4
        return (body + click) * env(n, 0.0008, 0.02)
    k = one()
    return np.concatenate([k, silence(0.13), k * 0.85, silence(0.05)])

def call():
    # the hour of prayer: drops of water in pairs, one pitch, no tune and no instrument. Music and the adhan do not go together.
    out = np.zeros(int(SR * 8.4))
    def drop(v):
        n = int(SR * 0.26); t = np.arange(n) / SR; f = 560 + 520 * (1 - np.exp(-t / 0.035))
        return v * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.06) * env(n, 0.003, 0.05)
    for i in range(4):
        for k, d in enumerate((0.0, 0.3)):
            s = drop((0.55 + 0.15 * i) * (1.0 if k == 0 else 0.8)); a = int(SR * (0.1 + i * 2.0 + d)); out[a:a + len(s)] += s
    return room(out, 0.45, 0.2)

def bell():
    # the end of a countdown: three strikes of a bronze bell, each ringing on under the next
    partials = ((0.5, 0.55, 3.2), (1.0, 1.0, 2.4), (1.19, 0.50, 1.7), (1.5, 0.30, 1.2), (2.0, 0.62, 1.3), (2.51, 0.22, 0.7), (3.01, 0.20, 0.5), (4.1, 0.13, 0.28), (5.4, 0.08, 0.16))
    def strike(f, dur):
        n = int(SR * dur); t = np.arange(n) / SR
        y = sum(a * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t / d) for k, a, d in partials)
        # two almost equal voices beat against each other, as in a cast bell
        y += 0.35 * np.sin(2 * np.pi * f * 1.003 * t) * np.exp(-t / 2.2)
        click = np.random.default_rng(3).normal(0, 1, n) * np.exp(-t / 0.004) * 0.18
        return (y + click) * env(n, 0.0015, 0.9)
    out = np.zeros(int(SR * 7.4))
    for i, at in enumerate((0.0, 1.35, 2.70)):
        s = strike(659.3, 7.4 - at) * (0.86, 0.93, 1.0)[i]
        a = int(SR * at); out[a:a + len(s)] += s
    return out

# The alarms for the end of the time. None of them is struck metal that rings on: wood, plucked strings and soft tones that
# are gone within half a second, a tune instead of single strikes, and it begins quietly and grows.

NOTE = {n: i for i, n in enumerate(("C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"))}

def hz(name):
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)

def room(y, size=0.32, wet=0.16, seed=5):
    """A small wooden room: the sound comes back softly for a third of a second."""
    n = int(SR * size); t = np.arange(n) / SR
    r = np.random.default_rng(seed).normal(0, 1, n) * np.exp(-t / (size / 5)) * np.clip(t / 0.006, 0, 1)
    r = np.convolve(r, np.ones(9) / 9, "same")
    m = len(y) + n; size2 = 1 << int(np.ceil(np.log2(m)))
    back = np.fft.irfft(np.fft.rfft(y, size2) * np.fft.rfft(r, size2), size2)[:m]
    back *= np.max(np.abs(y)) / max(1e-9, np.max(np.abs(back)))
    out = np.zeros(m); out[:len(y)] = y
    return out + wet * back

def marimba(f, v=1.0):
    """A bar of rosewood under a soft mallet: the note, its double octave for a moment, and a touch of the mallet."""
    ring = 0.55 * (440 / f) ** 0.55; n = int(SR * min(1.5, ring * 4)); t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / ring) + 0.26 * v * np.sin(2 * np.pi * f * 3.98 * t) * np.exp(-t / (ring * 0.16)) + 0.07 * v * np.sin(2 * np.pi * f * 9.6 * t) * np.exp(-t / 0.018)
    touch = np.random.default_rng(int(f)).normal(0, 1, n) * np.exp(-t / 0.003) * 0.05 * v
    return v * (y + touch) * env(n, 0.0022, 0.05)

def kalimba(f, v=1.0):
    n = int(SR * 1.1); t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.42) + 0.30 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / 0.20) + 0.13 * v * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.045)
    return v * y * env(n, 0.0016, 0.08)

def pluck(f, v=1.0, dur=1.6, soft=0.55):
    """A harp string: a burst of noise that goes round and round and loses its edge (Karplus and Strong)."""
    n = int(SR * dur); p = int(round(SR / f)); b = np.random.default_rng(int(f * 3)).uniform(-1, 1, p)
    for _ in range(3): b = soft * b + (1 - soft) * np.roll(b, 1)
    y = np.empty(n); k = 0
    while k < n:
        m = min(p, n - k); y[k:k + m] = b[:m]; k += m
        b = 0.996 * 0.5 * (b + np.roll(b, 1))
    return v * y * env(n, 0.001, 0.2)

def soft(f, v=1.0, dur=0.16):
    n = int(SR * dur); t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(2 * np.pi * 2 * f * t) + 0.05 * np.sin(2 * np.pi * 3 * f * t)
    return v * y * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7

def block(f, v=1.0):
    n = int(SR * 0.13); t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.028) + 0.45 * np.sin(2 * np.pi * f * 2.72 * t) * np.exp(-t / 0.012) + np.random.default_rng(int(f)).normal(0, 1, n) * np.exp(-t / 0.0025) * 0.25
    return v * y * env(n, 0.0008, 0.03)

def chirp(f0, f1, dur, v=1.0):
    n = int(SR * dur); t = np.arange(n) / SR; k = t / dur
    f = f0 + (f1 - f0) * np.sin(np.pi * k * 0.9) + 90 * np.sin(2 * np.pi * 34 * t)
    return v * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * k) ** 1.3

def play(voice, notes, step, length, start=0.42, room_wet=0.16):
    """notes: (beat, name or pitch, loudness). It grows from `start` to full over the whole length."""
    out = np.zeros(int(SR * length)); last = max(b for b, *_ in notes)
    for b, name, v in notes:
        s = voice(hz(name) if isinstance(name, str) else name, v * (start + (1 - start) * min(1, b / max(1, last * 0.72)))); a = int(SR * b * step)
        s = s[:max(0, len(out) - a)]; out[a:a + len(s)] += s
    return room(out, wet=room_wet)

def alarm_marimba():
    # a small tune in C that climbs, twice; the second time an octave above goes along
    phrase = ["G4", "C5", "E5", "G5", None, "E5", "G5", "C6", "A4", "C5", "F5", "A5", None, "G5", "F5", "C5", "G4", "C5", "E5", "G5", None, "E5", "G5", "C6", "B4", "D5", "G5", "B5", None, "D6", "C6", None]
    up = lambda n: n[:-1] + str(int(n[-1]) + 1)
    n = [(i, x, 0.9) for i, x in enumerate(phrase) if x] + [(i, x, 0.75) for i, x in enumerate(("C4", "F4", "C4", "G4")) for i in (i * 8,)]
    n += [(b + 34, x, v) for b, x, v in n] + [(i + 34, up(x), 0.34) for i, x in enumerate(phrase) if x and i % 2 == 1] + [(66, "E5", 0.8), (66, "G5", 0.8), (66, "C6", 0.9)]
    return play(marimba, n, 0.172, 12.6)

def alarm_kalimba():
    a = ["E5", "B4", "G5", "E5", "A5", "G5", "E5", "D5", "E5", "B4", "G5", "B5", "A5", "G5", "E5", None]
    n = [(i, x, 0.95) for i, x in enumerate(a) if x] + [(i * 4, x, 0.6) for i, x in enumerate(("E4", "A4", "E4", "B4"))]
    n += [(b + 17, x, v) for b, x, v in n] + [(34, "E5", 0.8), (34.5, "G5", 0.8), (35, "B5", 0.8), (35.5, "E6", 0.9)]
    return play(kalimba, n, 0.235, 9.8, start=0.5)

def alarm_harp():
    run = ["C4", "E4", "G4", "B4", "D5", "E5", "G5", "B5", "D6"]; low = ["F4", "A4", "C5", "E5", "G5", "A5", "C6", "E6"]
    n = []
    for k, (r, at) in enumerate(((run, 0), (low, 15), (run, 30), (low + ["G6"], 43))): n += [(at + i, x, 0.55 + 0.05 * i) for i, x in enumerate(r)] + [(at + len(r) + 1.5, r[-3], 0.7), (at + len(r) + 3, r[-1], 0.8)]
    return play(pluck, n, 0.155, 10.4, start=0.5, room_wet=0.2)

def alarm_pulse():
    # the clear one: two soft tones, two by two, a little closer together each time
    n = []; b = 0
    for r in range(7): n += [(b, 988.0, 0.8), (b + 1.5, 1318.5, 1.0), (b + 4, 988.0, 0.8), (b + 5.5, 1318.5, 1.0)]; b += 12 - 0.5 * r
    return play(soft, n, 0.105, 8.4, start=0.4, room_wet=0.07)

def alarm_wood():
    n = []; b = 0.0
    for r in range(8):
        for d, f, v in ((0, 780, 0.9), (1, 1040, 0.6), (1.5, 1040, 0.7), (2, 780, 0.9), (3, 1240, 1.0)): n.append((b + d, float(f), v))
        b += 5 - 0.18 * r
    return play(block, n, 0.2, 8.0, start=0.35, room_wet=0.22)

def alarm_orbit():
    a = ["A4", "E5", "A5", "B5", "E5", "A5", "C6", "B5"]; c = ["F4", "C5", "A5", "G5", "C5", "A5", "C6", "A5"]; g = ["G4", "D5", "B5", "A5", "D5", "B5", "D6", "B5"]
    n = [(i, x, 0.7 if i % 4 else 1.0) for i, x in enumerate(a + c + g + a + a + c + g + a)] + [(64, "A5", 0.9), (64, "E6", 0.7)]
    return play(lambda f, v: soft(f, v, 0.24), n, 0.132, 9.6, start=0.38, room_wet=0.24)

def alarm_birds():
    out = np.zeros(int(SR * 9.0)); r = np.random.default_rng(11); at = 0.1
    while at < 8.2:
        v = 0.35 + 0.65 * min(1, at / 5.5); f = r.uniform(2300, 3300)
        for k in range(int(r.integers(2, 6))):
            s = chirp(f, f + r.uniform(300, 1100) * r.choice((-1, 1)), r.uniform(0.06, 0.13), v * r.uniform(0.6, 1)); a = int(SR * at); s = s[:len(out) - a]; out[a:a + len(s)] += s; at += r.uniform(0.10, 0.17)
        at += r.uniform(0.18, 0.5)
    return room(out, 0.5, 0.22)

ALARMS = [("marimba", alarm_marimba), ("kalimba", alarm_kalimba), ("harp", alarm_harp), ("orbit", alarm_orbit), ("pulse", alarm_pulse), ("wood", alarm_wood), ("birds", alarm_birds)]

if __name__ == "__main__":
    out, only = sys.argv[1], sys.argv[2:]
    for name, fn in [("beep", beep), ("tone", toot), ("chime", chime), ("knock", knock), ("bell", bell), ("call", call)] + [("alarm-" + n, f) for n, f in ALARMS]:
        if only and not any(o in name for o in only): continue
        write(f"{out}/{name}.wav", normalize(fn(), -11.0 if name in ("alarm-wood", "alarm-harp") else -9.0) if name.startswith("alarm") else normalize(fn()))
        print("wrote", name)

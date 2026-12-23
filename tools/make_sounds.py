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

if __name__ == "__main__":
    out = sys.argv[1]
    for name, fn in [("beep", beep), ("tone", toot), ("chime", chime), ("knock", knock), ("bell", bell)]:
        write(f"{out}/{name}.wav", normalize(fn()))
        print("wrote", name)

# Paints the cliff: broken rock in crooked beds, lit from above, 512 x 512 and without a seam. My own formulas, no picture from elsewhere. python3 rock.py OLD-SHEET NEW-SHEET puts it into the sheet of the ground (4 x 2 tiles) as tile 5.
import sys, numpy as np
from PIL import Image
N = 512; rng = np.random.default_rng(11); Y, X = np.mgrid[0:N, 0:N] / N
def noise(fx, fy, seed, oct=5, gain=.5):  # smooth noise that closes on itself
    r = np.random.default_rng(seed); out = np.zeros((N, N)); a = 1; s = 0
    for _ in range(oct):
        g = r.random((fy, fx)); u, v = X * fx, Y * fy; i, j = u.astype(int), v.astype(int); f, h = u - i, v - j; f, h = f * f * f * (f * (f * 6 - 15) + 10), h * h * h * (h * (h * 6 - 15) + 10); A, B, C, D = g[j % fy, i % fx], g[j % fy, (i + 1) % fx], g[(j + 1) % fy, i % fx], g[(j + 1) % fy, (i + 1) % fx]
        out += a * ((A * (1 - f) + B * f) * (1 - h) + (C * (1 - f) + D * f) * h); s += a; a *= gain; fx *= 2; fy *= 2
    return out / s
def blocks(nx, ny, seed, wx, wy, jit=.85):  # distance to the nearest and the second nearest of scattered points, and whose block it is
    r = np.random.default_rng(seed); P = r.random((ny, nx, 2)) * jit + (1 - jit) / 2; id_ = r.random((ny, nx)); u, v = ((X + wx) % 1) * nx, ((Y + wy) % 1) * ny; i, j = np.floor(u).astype(int), np.floor(v).astype(int); a, b, w = np.full((N, N), 9.), np.full((N, N), 9.), np.zeros((N, N)); T = r.normal(size=(ny, nx, 2)); t = np.zeros((N, N))
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            I, J = i + di, j + dj; q = P[J % ny, I % nx]; d = np.hypot(I + q[..., 0] - u, J + q[..., 1] - v); near = d < a; b = np.where(near, a, np.minimum(b, d)); w = np.where(near, id_[J % ny, I % nx], w); t = np.where(near, T[J % ny, I % nx, 0] * (u - I - q[..., 0]) + T[J % ny, I % nx, 1] * (v - J - q[..., 1]), t); a = np.where(near, d, a)
    return a, b, w, t
wx, wy = (noise(4, 4, 1) - .5) * .16, (noise(4, 4, 2) - .5) * .12
def blur(m, r):  # round and round, so that no edge shows
    k = np.exp(-.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); k /= k.sum(); f = np.fft.fft2(m); q = np.zeros(N); q[np.arange(-3 * r, 3 * r + 1) % N] = k; Q = np.fft.fft(q); return np.real(np.fft.ifft2(f * Q[None, :] * Q[:, None]))
a1, b1, w1, t1 = blocks(4, 7, 3, wx, wy); a2, b2, w2, t2 = blocks(9, 17, 4, wx * 1.3, wy * 1.3); a3, b3, w3, t3 = blocks(26, 40, 5, wx, wy)
e = lambda a, b, w: np.clip((b - a) / w, 0, 1)
bed = noise(2, 26, 6, 3, .6); H = .42 * w1 + .30 * t1 + .20 * w2 + .17 * t2 + .035 * t3 + .16 * bed + .16 * noise(6, 6, 7, 6, .58)
H = blur(H, 1); gy, gx = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 15, (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 15; n = np.dstack([-gx, -gy, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True); L = np.array([-.42, -.66, .62]); light = np.clip(n @ (L / np.linalg.norm(L)), 0, 1)
hollow = np.clip((blur(H, 10) - H) * 2.6, -.6, 1)
base = np.array([.50, .462, .412]) * (1 + .34 * (w1 - .5))[..., None] + (noise(3, 3, 8)[..., None] - .5) * np.array([.12, .06, -.02]) + (bed[..., None] - .5) * np.array([.16, .13, .09])
c = base * (.50 + .92 * light)[..., None] * (1 - .50 * np.clip(hollow, 0, 1))[..., None] * (1 + .16 * np.clip(-hollow, 0, 1))[..., None]
crack = np.clip(1 - e(a1, b1, .045), 0, 1) * .46 + np.clip(1 - e(a2, b2, .05), 0, 1) * .16; c *= (1 - crack)[..., None]; moss = np.clip((noise(5, 5, 9, 5) - .56) * 6, 0, 1) * np.clip(hollow * 2 + .35, 0, 1) * .55; c = c * (1 - moss[..., None]) + moss[..., None] * np.array([.27, .30, .15]) * (.55 + .7 * light)[..., None]
im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)); s = Image.open(sys.argv[1]).convert('RGB'); s.paste(im, (512, 512)); s.save(sys.argv[2], 'WEBP', quality=92, method=6)
if len(sys.argv) > 3: q = Image.new('RGB', (1024, 512)); q.paste(im, (0, 0)); q.paste(im, (512, 0)); q.save(sys.argv[3], quality=90)

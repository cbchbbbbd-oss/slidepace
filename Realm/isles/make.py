"""Shapes the three islands over the sea: made by this program alone, from numbers, with no outside data.
   python3 make.py [samar bells ash]     writes isle-*.bin (the same format as world.bin) and chart-*.webp (how old maps show them)
Each is as large as his own island: 4096 x 4096 m, a height every 2 m. Rain runs over the hills for a while, so valleys and ridges look as if water had made them."""
import json, re, sys, zlib, subprocess, os
import numpy as np
from numba import njit
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../SlidePace/Resources/Realm')
LO, SPAN, WN, N = -24.0, 400.0, 2048, 1024
SITES = json.loads(subprocess.check_output(['node', '--input-type=module', '-e', f"import {{ISLES}} from '{HERE}/../src/seas.js'; console.log(JSON.stringify(Object.fromEntries(Object.entries(ISLES).map(([k,l])=>[k,Object.entries(l).map(([id,r])=>({{id,kind:r.kind,x:r.site[0],z:r.site[1],R:r.site[2],cap:!!r.capital,port:!!r.port}}))]))))"]))

def smooth(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class Noise:
    def __init__(self, seed): self.r = np.random.default_rng(seed); self.p = self.r.permutation(256); self.p = np.concatenate([self.p, self.p]); a = self.r.random(256) * 2 * np.pi; self.g = np.stack([np.cos(a), np.sin(a)], 1)
    def at(self, x, y):
        i, j = np.floor(x).astype(int), np.floor(y).astype(int); f, g = x - i, y - j; u, v = f**3 * (f * (f * 6 - 15) + 10), g**3 * (g * (g * 6 - 15) + 10)
        def c(a, b): h = self.g[self.p[self.p[(i + a) & 255] + ((j + b) & 255)]]; return h[..., 0] * (f - a) + h[..., 1] * (g - b)
        return ((c(0, 0) * (1 - u) + c(1, 0) * u) * (1 - v) + (c(0, 1) * (1 - u) + c(1, 1) * u) * v) * 1.45
    def fbm(self, x, y, n=5, gain=.5): s, a, t = 0, 1, 0; return sum((a := gain**k) * self.at(x * 2**k + 17.3 * k, y * 2**k - 9.1 * k) for k in range(n)) / sum(gain**k for k in range(n))
    def ridge(self, x, y, n=5, gain=.52):
        s, w, t = 0, 1, 0
        for k in range(n): v = np.clip(1 - np.abs(self.at(x * 2**k + 7.7 * k, y * 2**k + 3.1 * k)), 0, 1)**2.2; s = s + v * w * gain**k; w = np.clip(v * 1.5, 0, 1); t += gain**k
        return s / t

@njit(cache=True)
def rain(h, hard, n, seed, life=64, inertia=.06, cap=5.0, wear=.32, drop=.30, dry=.018):
    """Drops run downhill, take soil where they are fast and leave it where they are slow."""
    np.random.seed(seed); S = h.shape[0]
    for _ in range(n):
        x, y = np.random.random() * (S - 3) + 1, np.random.random() * (S - 3) + 1; dx = dy = 0.0; v, w, sed = 1.0, 1.0, 0.0
        for _ in range(life):
            i, j = int(x), int(y); f, g = x - i, y - j; a, b, c, d = h[j, i], h[j, i+1], h[j+1, i], h[j+1, i+1]
            gx = (b - a) * (1 - g) + (d - c) * g; gy = (c - a) * (1 - f) + (d - b) * f; z = (a*(1-f)+b*f)*(1-g) + (c*(1-f)+d*f)*g
            if z < -1.5: break
            dx = dx * inertia - gx * (1 - inertia); dy = dy * inertia - gy * (1 - inertia); L = (dx*dx + dy*dy)**.5
            if L < 1e-7: break
            dx /= L; dy /= L; X, Y = x + dx, y + dy
            if X < 1 or Y < 1 or X >= S - 2 or Y >= S - 2: break
            I, J = int(X), int(Y); F, G = X - I, Y - J; Z = (h[J, I]*(1-F)+h[J, I+1]*F)*(1-G) + (h[J+1, I]*(1-F)+h[J+1, I+1]*F)*G; dz = Z - z
            c_ = max(-dz, .012) * v * w * cap
            if sed > c_ or dz > 0:
                q = min(dz, sed) if dz > 0 else (sed - c_) * drop; sed -= q
                h[j, i] += q*(1-f)*(1-g); h[j, i+1] += q*f*(1-g); h[j+1, i] += q*(1-f)*g; h[j+1, i+1] += q*f*g
            else:
                q = min((c_ - sed) * wear * hard[j, i], -dz); sed += q
                for b_ in range(-1, 3):
                    for a_ in range(-1, 3):
                        k = max(0.0, 2.0 - ((a_ - f)**2 + (b_ - g)**2)**.5)
                        if 0 <= j + b_ < S and 0 <= i + a_ < S: h[j + b_, i + a_] -= q * k / 12.0
            v = (max(0.0, v*v - dz * 4))**.5 + .02; w *= 1 - dry; x, y = X, Y

@njit(cache=True)
def slump(h, n, tan, cell):
    S = h.shape[0]; T = tan * cell
    for _ in range(n):
        for j in range(1, S - 1):
            for i in range(1, S - 1):
                for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1)):
                    d = h[j, i] - h[j+b, i+a]
                    if d > T: q = (d - T) * .25; h[j, i] -= q; h[j+b, i+a] += q

def path(noise, pts, wob, seed):
    """A river: from point to point with bends of its own."""
    out = [np.array(pts[0], float)]
    for a, b in zip(pts[:-1], pts[1:]):
        a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b - a)); n = max(2, int(L / 14)); u = np.array([-(b - a)[1], (b - a)[0]]) / L
        for k in range(1, n + 1): t = k / n; q = a + (b - a) * t; out.append(q + u * wob * np.sin(np.pi * t) * float(noise.fbm(np.array([(q[0] + seed) * .0032]), np.array([q[1] * .0032]), 3)[0]) * 2.2)
    return np.array(out)
def dist(X, Z, line):
    """How far every place is from that line, and how far along it the nearest point lies (0..1)."""
    m = np.ones((N, N), bool); at = np.zeros((N, N)); c = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))]); n = int(c[-1] / 2)
    for k in range(n + 1): s = k / n * c[-1]; x, z = np.interp(s, c, line[:, 0]), np.interp(s, c, line[:, 1]); i, j = int(round(x / 4 + 512)), int(round(z / 4 + 512)); (0 <= i < N and 0 <= j < N) and (m.__setitem__((j, i), False), at.__setitem__((j, i), k / n))
    d, ix = nd.distance_transform_edt(m, return_indices=True); return nd.gaussian_filter(d * 4, 1.2), at[ix[0], ix[1]]

def island(name):
    seed = {'samar': 11, 'bells': 23, 'ash': 37}[name]; q = Noise(seed); g = (np.arange(N) - 512) * 4.0; X, Z = np.meshgrid(g, g); sites = SITES[name]
    wx, wz = q.fbm(X * .0011, Z * .0011, 4) * 260, q.fbm(X * .0011 + 40, Z * .0011 + 9, 4) * 260; Xw, Zw = X + wx, Z + wz; r, a = np.hypot(Xw, Zw), np.arctan2(Zw, Xw)
    near = lambda s, k0, k1: smooth(k1, k0, np.hypot(X - s['x'], Z - s['z'])); at = {s['id'][3:]: s for s in sites}
    # the coast: every island has a figure of its own
    if name == 'samar': R = 1640 + 150 * np.sin(2 * a + .6) + 120 * np.sin(3 * a - 1.1) + 90 * np.sin(5 * a + 2); edge = R - r; bay = np.hypot((X + 40) / 1.25, Z - 1650); edge = np.minimum(edge, (bay - 560) * 1.1); lag = np.hypot(X + 60, (Z - 560) / 1.5); edge = np.minimum(edge, np.maximum((lag - 210) * .9, -90 + 0 * lag)); edge = np.minimum(edge, (np.abs(X + 60 + 60 * np.sin(Z * .006)) - 70) * .9 + 400 * smooth(620, 480, Z))
    elif name == 'bells': R = 1700 + 210 * np.cos(4 * a + .4) + 90 * np.sin(7 * a) + 60 * np.sin(11 * a + 1); edge = R - r; fj = [((X - 1500) * .55 + (Z + 300) * .83), (X + 1560) * .5 + (Z - 420) * .86]; edge = np.minimum(edge, np.abs(fj[0]) * 1.2 - 60 + 2000 * smooth(1250, 950, X)); edge = np.minimum(edge, np.abs(fj[1]) * 1.2 - 55 + 2000 * smooth(-1300, -1050, X))
    else: R = 1660 + 120 * np.sin(a * 2 - .5) + 150 * np.sin(3 * a + .7) + 70 * np.sin(6 * a); edge = R - r; ring = np.hypot(X + 1500, Z + 1330); edge = np.maximum(edge, 230 - np.abs(ring - 215) * 3.0)
    edge = edge + q.fbm(X * .0045, Z * .0045, 5) * 120
    for s in sites: edge = np.maximum(edge, (s['R'] * 2.3 - np.hypot(X - s['x'], Z - s['z'])) * .9) if not (s['cap'] and s['port']) else np.maximum(edge, (s['R'] * 1.95 - np.hypot(X - s['x'], Z - s['z'])) * .9)
    k = 1.2 if name == 'bells' else .75; isl = np.hypot(X - 1500, Z - 1500); edge = np.maximum(edge, 150 - isl + q.fbm(X * .01, Z * .01, 3) * 60); edge = np.maximum(edge, 110 - np.hypot(X + 1640, Z - 1480) + q.fbm(X * .012, Z * .012, 3) * 50)
    edge = np.minimum(edge, 1925 - np.maximum(np.abs(X), np.abs(Z)) + q.fbm(X * .006, Z * .006, 4) * 60)  # nothing may run out of the map
    land = smooth(-30, 170, edge); inner = smooth(60, 700, edge)
    # the hills
    warp = (X * .0016 + q.fbm(X * .002, Z * .002, 3) * .5, Z * .0016 + q.fbm(X * .002 + 5, Z * .002 + 8, 3) * .5); rid = q.ridge(*warp, 6); hills = q.fbm(X * .003, Z * .003, 5) * .5 + .5; low = q.fbm(X * .0012 + 3, Z * .0012 - 4, 3)
    ash = np.zeros((N, N)); sand = np.zeros((N, N)); marsh = np.zeros((N, N)); lava = np.zeros((N, N)); wind = 0
    if name == 'samar':
        up = smooth(-300, -1100, Z + wz) * smooth(1500, 700, np.abs(X)); up = np.maximum(up, smooth(500, 1100, np.hypot((X + 1100) * .8, Z + 700)) * 0 + smooth(700, 200, np.hypot(X + 900, Z + 950))); h = 3 + inner * (9 * hills + 14 * np.clip(low + .1, 0, 1)) + inner * up * rid * 120
        sand = smooth(620, 900, X + wx * .8 + (Z - 260) * -.12) * smooth(-620, -380, Z + wz); d = X * .85 + Z * .5 + q.fbm(X * .003, Z * .003, 3) * 130; saw = (d / 62) % 1; dune = np.where(saw < .72, saw / .72, (1 - saw) / .28); u, v = X * .78 + Z * .62, X * -.62 + Z * .78; e = X * .93 + Z * .37 + q.fbm(u * .0011 + 9, v * .0011, 3) * 230 + q.fbm(v * .0062, u * .0062 - 4, 2) * 22; saw = (e / 168) % 1; great = np.where(saw < .74, (saw / .74)**1.25, (1 - saw) / .26) * smooth(-.35, .25, q.fbm(v * .0021 - 7, u * .0021 + 2, 3)); h = h * (1 - sand * .75) + sand * inner * 4; wind = sand * inner * (30 * great + 5 * dune * (.45 + .55 * hills))
        rivers = [[(-520, -980), (-520, -500), (-330, -60), (-260, 330), (-90, 520)], [(420, -760), (330, -420), (250, 60), (150, 420), (0, 560)], [(-1050, 80), (-900, 500), (-560, 1150), (-420, 1700)]]
    elif name == 'bells':
        up = np.clip(.45 + low * .9 + smooth(300, -900, Z) * .55, .15, 1.25); h = 4 + inner * (14 * hills + rid * 210 * up); cliff = smooth(0, 90, edge) * smooth(260, 60, edge) * (q.fbm(X * .004, Z * .004, 3) > -.1); h = h + cliff * 16
        rivers = [[(-300, -1150), (-420, -700), (-330, -260), (-260, 120), (-60, 640), (60, 1250), (40, 1900)], [(620, -300), (520, 60), (260, 460), (0, 800)], [(1000, 160), (900, 700), (760, 1200), (820, 1800)]]
    else:
        vx, vz = 620, -1050; dv = np.hypot(X - vx, Z - vz) + q.fbm(X * .004, Z * .004, 4) * 70; va = np.arctan2(Z - vz, X - vx); gul = .5 + .5 * np.cos(va * 17 + q.fbm(X * .004, Z * .004, 3) * 7); cone = (330 * np.exp(-dv / 330) - 46 * gul * smooth(110, 260, dv) * smooth(900, 330, dv)) * smooth(1300, 200, dv); crater = smooth(150, 88, dv); h = 4 + inner * (10 * hills + rid * 118 * np.clip(.55 + low, .1, 1)) + inner * np.maximum(cone, 0) * (1 + .15 * rid); h = np.where(crater > 0, h * (1 - crater) + crater * 128, h)
        ash = np.clip(smooth(1700, 1150, dv) + smooth(700, 200, np.hypot(X + 760, Z + 900)) + smooth(640, 240, np.hypot(X + 420, Z - 1300)) + smooth(620, 330, np.hypot(X, Z)), 0, 1); sand = smooth(760, 980, X + wx * .6) * smooth(420, 160, Z + wz * .6) * smooth(1050, 1350, dv); marsh = smooth(560, 380, np.hypot(X + 1280, Z - 420) + wx * .5); ash = np.clip(ash - marsh - sand, 0, 1)
        h = h * (1 - marsh * .8) + marsh * (1.4 + 1.5 * hills) * land; h = h * (1 - sand * .45) + sand * inner * 7
        rivers = [[(-300, -420), (-420, -60), (-520, 420), (-260, 900), (-160, 1400), (-120, 1950)], [(900, 420), (640, 640), (520, 1200), (660, 1900)]]
        for pts in ([(vx - 40, vz + 60), (420, -720), (330, -470), (420, -260)], [(vx + 60, vz + 40), (820, -760), (1010, -600), (1200, -640), (1700, -560)]): d, _ = dist(X, Z, path(q, pts, 60, 5)); lava = np.maximum(lava, smooth(17, 7, d)); h = np.minimum(h, h * smooth(0, 60, d) + (h - 4) * (1 - smooth(0, 60, d)))
        lava = np.maximum(lava, smooth(84, 56, np.hypot(X - vx, Z - vz)))
    # around the places the ground is calm, the capital lies wide and open
    for s in sites: c = near(s, s['R'] * 1.3, s['R'] * (4.4 if s['cap'] else 3.6)); base = {'snow': 13, 'desert': 7, 'forest': 9, 'fire': 9, 'steppe': 6, 'marsh': 3, 'coast': 4.5}[s['kind']]; h = h * (1 - c) + c * (base + (h - base) * .10)
    h = h * land - (1 - land) * (2.5 + 9 * smooth(0, -420, edge)); 
    for n, pts in enumerate(rivers):
        d, t = dist(X, Z, path(q, pts, 150, 31 * n + seed)); w = 5 + 9 * t; bed = -1.6 - .8 * t; val = np.maximum(0, d - w); h = np.minimum(h, bed + val * .055 + (val / 34)**2 * (1.5 if name == 'bells' else 1.0) + 220 * smooth(150, 420, d) + 0 * t); h = np.where(d < w, np.minimum(h, bed + (d / w)**2 * 1.2), h)
    hard = (.25 + .75 * smooth(2, 30, h)) * (1 - .92 * sand); h = h.astype(np.float64); rain(h, hard, 260000 if name != 'samar' else 170000, seed); calm = 1 - sum(near(s, s['R'] * 1.3, s['R'] * 3.6) for s in sites).clip(0, 1); h = np.where(sand > .02, h * (1 - sand) + sand * nd.gaussian_filter(h, 5), h) + nd.gaussian_filter(wind * calm * land * smooth(-.2, 2.5, h), .8) if name == 'samar' else h; slump(h, 6, 1.15, 4.0); keep = np.zeros((N, N)) # the rain does not carve sand, the wind piles it
    for s in sites: keep = np.maximum(keep, near(s, s['R'] * 1.4, s['R'] * 2.6))
    h = np.where(h > -.4, np.maximum(h * (1 - keep) + keep * nd.gaussian_filter(h, 6), .2 * keep), h)
    for n, pts in enumerate(rivers): d, t = dist(X, Z, path(q, pts, 150, 31 * n + seed)); w = 5 + 9 * t; h = np.where(d < w, np.minimum(h, -1.6 - .8 * t + (d / w)**2 * 1.4), h)
    if name == 'samar': oasis = np.hypot(X - 1330, Z - 420) + q.fbm(X * .01, Z * .01, 3) * 14; h = np.where(oasis < 46, np.minimum(h, -1.8 + (oasis / 46)**2 * 2), h)
    # finer: twice as many points, and a little roughness that depends on how steep it is
    H = nd.zoom(h, 2, order=3, mode='nearest', grid_mode=True); g2 = (np.arange(WN) - 1024) * 2.0; X2, Z2 = np.meshgrid(g2, g2); sl = np.hypot(*np.gradient(H, 2.0)); rough = smooth(.12, .7, sl) * smooth(1, 8, H); H = H + (q.fbm(X2 * .021, Z2 * .021, 4) * 2.4 + q.ridge(X2 * .011, Z2 * .011, 3) * 1.6 - .8) * rough
    # what grows
    slope = np.hypot(*np.gradient(h, 4.0)); fz = q.fbm(X * .0042 + 20, Z * .0042, 5) * .5 + .5; wood = {'samar': .47, 'bells': .60, 'ash': .30}[name]; tree = smooth(1 - wood, 1 - wood + .16, fz + .10 * low); 
    for s in sites:
        d = np.hypot(X - s['x'], Z - s['z'])
        if s['kind'] == 'forest': tree = np.maximum(tree, smooth(780, 420, d) * smooth(.30, .44, fz))
        if s['kind'] in ('steppe', 'desert'): tree = tree * (1 - smooth(640, 380, d) * .93)
        tree = tree * smooth(s['R'] * 1.15, s['R'] * 1.9, d)
    tree = tree * smooth(1.2, 3.2, h) * smooth(.95, .55, slope) * smooth(96 if name == 'bells' else 74, 52, h) * (1 - sand) * (1 - .86 * ash) * (1 - .6 * marsh)
    for a_ in (nd.distance_transform_edt(h > 0) * 4,): tree = tree * smooth(10, 40, a_)
    if name == 'samar': tree = np.maximum(tree, .8 * smooth(.50, .60, q.fbm(X * .009 + 2, Z * .009, 3) * .5 + .5) * smooth(640, 420, np.hypot(X, Z)) * smooth(200, 260, np.hypot(X, Z)) * (h > 1.5)); o = np.hypot(X - 1330, Z - 420); tree = np.maximum(tree, smooth(110, 70, o) * smooth(50, 62, o) * .8); sand = sand * (1 - .5 * smooth(110, 60, o))
    ao = np.clip(1 - (nd.gaussian_filter(h, 7) - h) / 34 - (nd.gaussian_filter(h, 22) - h) / 90, .16, 1); ao = nd.zoom(ao, .5, order=1, grid_mode=True, mode='nearest')
    return H, h, tree, sand, ash, marsh, lava, ao, X, Z

def pack(name):
    H, h, tree, sand, ash, marsh, lava, ao, X, Z = island(name); w = np.clip(np.round((H - LO) / SPAN * 65535), 0, 65535).astype(np.int64)
    d = np.diff(np.diff(np.pad(w, ((1, 0), (1, 0))), axis=0), axis=1); d = ((d + 32768) & 65535) - 32768; z = np.where(d >= 0, d * 2, -d * 2 - 1).astype(np.int64) & 65535; parts = [np.concatenate([(z >> 8).astype(np.uint8).ravel(), (z & 255).astype(np.uint8).ravel()]).tobytes()]
    chk = np.cumsum(np.cumsum(d, 0), 1) & 65535; assert (chk == w).all()
    def plane(a): a = a.astype(np.uint8); o = a.copy(); o[:, 1:] = a[:, 1:] - a[:, :-1]; return o.tobytes()
    q4 = lambda a: np.round(np.clip(a, 0, 1) * 63) * 4; m4 = np.maximum(q4(marsh * .485), np.where(lava > .02, 128 + lava * 126, 0)); parts += [plane(q4(tree)), plane(q4(sand)), plane(q4(ash)), plane(m4), plane(np.round(ao * 127) * 2)]
    l = []
    for p in parts: c = zlib.compressobj(9, zlib.DEFLATED, -15); l.append(c.compress(p) + c.flush())
    b = np.array([len(x) for x in l], '<u4').tobytes() + b''.join(l)
    open(f'{OUT}/isle-{name}.bin', 'wb').write(b); chart(name, h, tree, sand, ash, marsh, lava); print(name, len(b), 'bytes, land', round(float((H > 0).mean()), 3), 'highest', round(float(H.max())), 'm')

def chart(name, h, tree, sand, ash, marsh, lava=0, size=640):
    """The island as an old map would show it: brown ink and thin washes, clear all around."""
    from PIL import Image
    gz, gx = np.gradient(nd.gaussian_filter(h, 1.6), 4.0); n = 1 / np.sqrt(1 + 3.2 * (gx**2 + gz**2)); r = np.clip((gx * 1.8 * .55 + gz * 1.8 * .42 + .62) * n, 0, 1); c = np.ones((N, N, 3)) * np.array([.86, .74, .52]); q = Noise(3); g = np.arange(N) * 4.0; X, Z = np.meshgrid(g, g); m = q.fbm(X * .004, Z * .004, 5) * .5 + .5
    c = c * (.86 + .26 * m)[..., None]; c = c * (.50 + .66 * smooth(.1, 1, r))[..., None]; t = lambda col, k: c * (1 - k[..., None]) + c * np.array(col) * k[..., None]; dots = smooth(.45, .6, q.fbm(X * .05, Z * .05, 2) * .5 + .5); c = t([.62, .72, .48], np.clip(smooth(.08, .5, tree) * (.45 + .7 * dots), 0, 1)); c = t([1.12, .95, .66], smooth(.1, .5, sand)); c = t([.55, .50, .50], smooth(.2, .6, ash)); c = t([.62, .74, .70], marsh * .8); c = c * (1 - smooth(70, 120, h)[..., None] * .75 * (1 - ash[..., None])) + np.array([.95, .92, .86]) * (.55 + .5 * r[..., None]) * smooth(70, 120, h)[..., None] * .75 * (1 - ash[..., None])
    c = c * (1 - .9 * np.clip(lava * np.ones((N, N)), 0, 1)[..., None]) + np.array([.86, .34, .10]) * .9 * np.clip(lava * np.ones((N, N)), 0, 1)[..., None]
    sea = h < 0; d = nd.distance_transform_edt(sea) * 4; dl = nd.distance_transform_edt(~sea) * 4; ink = np.array([.22, .13, .07]); line = np.maximum(smooth(16, 5, d) * sea, smooth(13, 3, dl) * ~sea); lines = sum(smooth(7, 2, np.abs(d - k)) * f for k, f in ((46, .55), (92, .34), (150, .2))) * sea; big, _ = nd.label(sea); outer = big == big[2, 2]; lake = sea & ~outer
    c = np.where(sea[..., None], np.array([.42, .52, .50]) if 0 else ink, c); c = np.where(lake[..., None], np.array([.45, .55, .52]) * (.8 + .3 * m[..., None]), c); c = c * (1 - line[..., None] * .9) + ink * line[..., None] * .9; al = np.where(outer, np.clip(line + lines, 0, 1), 1.0); rgba = np.dstack([np.clip(c, 0, 1), al]); im = Image.fromarray((rgba * 255).astype(np.uint8), 'RGBA').resize((size, size), Image.LANCZOS); im.save(f'{OUT}/chart-{name}.webp', quality=80, alpha_quality=80, method=6)

def home():
    """The chart of his own island, from the land that is there already."""
    j = json.load(open(OUT + '/world.json')); b = open(OUT + '/world.bin', 'rb').read(); p = [zlib.decompress(b[a:a + n], -15) for a, n in j['parts']]; m = WN * WN; a = np.frombuffer(p[0], np.uint8); z = (a[:m].astype(np.int64) << 8) | a[m:]; d = ((z >> 1) ^ -(z & 1)).reshape(WN, WN); w = np.cumsum(np.cumsum(d, 0), 1) & 65535; h = LO + w[::2, ::2] * SPAN / 65535; g = [(np.cumsum(np.frombuffer(p[i], np.uint8).reshape(1024, 1024).astype(np.int64), 1) & 255) / 255 for i in range(2, 6)]; chart('home', h, g[0], g[1], g[2], np.where(g[3] < .5, g[3] * 2, 0))

if __name__ == '__main__':
    for n in sys.argv[1:] or ['samar', 'bells', 'ash', 'home']: home() if n == 'home' else pack(n)

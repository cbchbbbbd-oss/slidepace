"""Builds the ships and the siege engines out of numbers: ribs, planks, masts, ropes and sails.   python3 fleet.py
Writes fleet.bin and fleet.json, in the same form as town.bin (24 bytes a corner), with the same twenty materials: 15 planks, 1 beams, 10 cloth, 7 iron, 13 brass, 9 tiles, 14 window, 17 carpet, 5 brick, 2 stone, 11 straw.
The bow looks along +z, the water lies at y = 0, one unit is one metre."""
import json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '../../SlidePace/Resources/Realm'); pi = np.pi
V = lambda *a: np.array(a, float); lerp = lambda a, b, t: a + (b - a) * t; unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)
def sm(a, b, v): t = np.clip((np.asarray(v, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
WOOD, BEAM, CLOTH, IRON, BRASS, TILE, GLASS, RUG, BRICK, STONE, STRAW, SAND = 15, 1, 10, 7, 13, 9, 14, 17, 5, 2, 11, 0
class Mesh:
    def __init__(self): self.p, self.n, self.u, self.k, self.i, self.c = [], [], [], [], [], 0
    def add(self, p, n, u, tri, mat, coat=0, ao=1.0): m = len(p); self.p.append(np.asarray(p, float)); self.n.append(unit(np.asarray(n, float))); self.u.append(np.asarray(u, float)); a = np.broadcast_to(np.asarray(ao, float), (m,)); self.k.append(np.stack([np.full(m, mat), np.clip(a * 255, 0, 255), np.full(m, coat)], 1)); self.i.append(np.asarray(tri, np.int64).reshape(-1) + self.c); self.c += m
    def grid(self, P, mat, uv=(1, 1), coat=0, ao=1.0, flip=False, uvo=(0, 0), swap=False):
        """A curved sheet: P is rows x columns x 3."""
        P = np.asarray(P, float); a, b = P.shape[:2]; du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0); n = np.cross(du, dv); n = -n if flip else n; L = np.concatenate([np.zeros((a, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1); T = np.concatenate([np.zeros((1, b)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0); L = np.broadcast_to(L.max(0, keepdims=True), (a, b)) if a > 1 else L; U = np.stack([L * uv[0] + uvo[0], T * uv[1] + uvo[1]], 2); U = U[..., ::-1] if swap else U
        q = np.arange(a * b).reshape(a, b); s = np.stack([q[:-1, :-1], q[:-1, 1:], q[1:, 1:], q[:-1, :-1], q[1:, 1:], q[1:, :-1]], -1); s = s[..., [0, 2, 1, 3, 5, 4]] if flip else s; self.add(P.reshape(-1, 3), n.reshape(-1, 3), U.reshape(-1, 2), s, mat, coat, np.broadcast_to(np.asarray(ao, float), (a, b)).reshape(-1))
    def poly(self, pts, mat, uv=.4, coat=0, ao=1.0, n=None):
        """A flat piece with corners in order, drawn as a fan around its middle."""
        P = np.asarray(pts, float); m = P.mean(0); n = unit(np.cross(P[1] - P[0], P[2] - P[0])) if n is None else n; e = unit(P[1] - P[0]); f = np.cross(n, e); Q = np.vstack([m, P]); U = np.stack([(Q - m) @ e, (Q - m) @ f], 1) * uv + .5; k = len(P); self.add(Q, np.repeat([n], k + 1, 0), U, [[0, i + 1, (i + 1) % k + 1] for i in range(k)], mat, coat, ao)
    def box(self, c, s, mat, turn=(0, 0, 0), uv=.33, coat=0, ao=1.0, skip=''):
        c, h = np.asarray(c, float), np.asarray(s, float) / 2; R = rot(*turn)
        for name, ax, sg in (('x', 0, 1), ('X', 0, -1), ('y', 1, 1), ('Y', 1, -1), ('z', 2, 1), ('Z', 2, -1)):
            if name in skip: continue
            a, b = [q for q in range(3) if q != ax]; n = np.zeros(3); n[ax] = sg; P = []; 
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)): q = np.zeros(3); q[ax] = sg * h[ax]; q[a] = i * h[a]; q[b] = j * h[b]; P.append(q)
            P = np.array(P); long = a if h[a] >= h[b] else b; short = b if long == a else a; U = np.stack([P[:, long], P[:, short]], 1) * uv + (.13 if mat == BEAM else 0); tri = [[0, 1, 2], [0, 2, 3]]; nn = np.cross(P[1] - P[0], P[2] - P[0]); tri = tri if nn @ n > 0 else [[0, 2, 1], [0, 3, 2]]; shade = ao * (.62 if name == 'Y' else 1); self.add(P @ R.T + c, np.repeat([R @ n], 4, 0), U, tri, mat, coat, shade)
    def tube(self, pts, r, sides, mat, uv=(.5, .33), coat=0, ao=1.0, cap=True):
        P = np.asarray(pts, float); m = len(P); r = np.broadcast_to(np.asarray(r, float), (m,)); T = unit(np.gradient(P, axis=0)); up = V(0, 1, 0) if abs(T[0][1]) < .9 else V(1, 0, 0); A = unit(np.cross(T, up)); B = np.cross(T, A); a = np.linspace(0, 2 * pi, sides + 1); C = np.cos(a)[None, :, None] * A[:, None] + np.sin(a)[None, :, None] * B[:, None]; Q = P[:, None] + C * r[:, None, None]; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); U = np.stack([np.broadcast_to(L[:, None] * uv[0], (m, sides + 1)), np.broadcast_to(a[None] / 2 / pi * uv[1] + (.02 if mat == BEAM else 0), (m, sides + 1))], 2); q = np.arange(m * (sides + 1)).reshape(m, -1); s = np.stack([q[:-1, :-1], q[1:, 1:], q[1:, :-1], q[:-1, :-1], q[:-1, 1:], q[1:, 1:]], -1); self.add(Q.reshape(-1, 3), C.reshape(-1, 3), U.reshape(-1, 2), s, mat, coat, ao)
        if cap and sides > 3 and r[-1] > .03: self.poly(Q[-1, :-1], mat, .5, coat, ao, T[-1]); r[0] > .03 and self.poly(Q[0, :-1][::-1], mat, .5, coat, ao, -T[0])
    def join(self, m, at=(0, 0, 0), turn=(0, 0, 0), size=1.0, mirror=False):
        R = rot(*turn)
        for p, n, u, k in zip(m.p, m.n, m.u, m.k): p, n = p * size, n; (mirror and (p := p * V(-1, 1, 1), n := n * V(-1, 1, 1))); self.p.append(p @ R.T + np.asarray(at, float)); self.n.append(n @ R.T); self.u.append(u); self.k.append(k)
        self.i += [i + self.c for i in m.i]; self.c += m.c
    def out(self): return np.vstack(self.p), np.vstack(self.n), np.vstack(self.u), np.vstack(self.k), np.concatenate(self.i)
def rot(x=0, y=0, z=0): a, b, c, d, e, f = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z); return np.array([[c, 0, d], [0, 1, 0], [-d, 0, c]]) @ np.array([[1, 0, 0], [0, a, -b], [0, b, a]]) @ np.array([[e, -f, 0], [f, e, 0], [0, 0, 1]])

# ---- a ship ---------------------------------------------------------------------------------------------------------
class Hull:
    """L length, B breadth, D depth under water, F height of the deck's rim in the middle; bow/stern: how much the rim rises there; rake: how far the bow leans out; full: how full the ends are; tran: how wide the flat stern is (0 = pointed)."""
    def __init__(s, L, B, D, F, bow=1.4, stern=1.8, rake=.16, back=.05, full=2.4, tran=.0, flare=.16, deck=.55, castle=None): s.__dict__.update(locals()); s.dk = F - deck
    def half(s, t): t = np.asarray(t, float); f = np.clip(1 - np.abs(np.clip((t - .46) / .54, 0, 1))**s.full, 0, 1)**.78; a = np.clip(1 - np.abs(np.clip((.46 - t) / .46, 0, 1))**(s.full + .4), 0, 1)**.7; return s.B / 2 * np.where(t > .46, f, np.maximum(a, s.tran * sm(.46, .0, t)))
    def rim(s, t): t = np.asarray(t, float); return s.F + s.bow * np.clip((t - .5) / .5, 0, 1)**2.2 + s.stern * np.clip((.5 - t) / .5, 0, 1)**2.2
    def keel(s, t): t = np.asarray(t, float); return -s.D * (1 - np.clip((t - .72) / .28, 0, 1)**2.4) * (1 - .55 * np.clip((.16 - t) / .16, 0, 1)**2)
    def z(s, t, v): return (np.asarray(t, float) - .5) * s.L + s.rake * s.L * (np.clip((t - .55) / .45, 0, 1)**1.6) * (np.asarray(v, float)**1.1 - .35) - s.back * s.L * np.clip((.35 - t) / .35, 0, 1)**1.6 * v
    def at(s, t, v, off=0.0):
        """A point of the skin: t from stern to bow, v from the keel to the rim."""
        t, v = np.broadcast_arrays(np.asarray(t, float), np.asarray(v, float)); b = s.half(t); k, r = s.keel(t), s.rim(t); e = lerp(.58, .95, np.clip(np.abs(t - .47) * 2, 0, 1)**2); w = np.clip(v / .62, 0, 1)**e * (1 - s.flare * (1 - np.clip(v, 0, 1))); w = w * (1 + s.flare * .35 * np.clip((v - .62) / .38, 0, 1)); return np.stack([b * w + off, lerp(k, r, v), s.z(t, v)], -1)
    def deck_at(s, t, h=None): h = s.dk if h is None else h; t = np.asarray(t, float); v = np.clip((h - s.keel(t)) / (s.rim(t) - s.keel(t)), 0, 1); return s.at(t, v)
def hull(m, h, q, band=1, rail=True, eye=True, dark=True):
    """The skin of planks outside and inside, the deck, the rim, the strong strakes, the stem and the stern."""
    nt, nv = [44, 24, 13, 7][q], [13, 8, 5, 3][q]; t = np.linspace(0, 1, nt) ** 1.0; v = np.linspace(0, 1, nv); T, W = np.meshgrid(t, v); P = h.at(T, W); shade = np.clip(.52 + .55 * W, 0, 1)
    for sx in (1, -1): Q = P * V(sx, 1, 1); m.grid(Q, WOOD, (.22, .34), 0, shade, flip=sx < 0)
    if h.tran > 0:
        a = h.at(np.zeros(nv), v); m.grid(np.stack([a * V(-1, 1, 1), a * V(-.33, 1, 1), a * V(.33, 1, 1), a], 1), WOOD, (.3, .3), 0, .9, flip=False)
        if q < 3:
            r, w = float(h.rim(0)), float(h.half(0)); z0 = float(h.z(0., .8)) - .04
            for k in range(-2, 3) if w > 1.6 else range(-1, 2): x = k * w * .33; m.box((x, r - .95, z0 - .05), (w * .22, .62, .12), BRASS, uv=.3); m.box((x, r - .95, z0 - .10), (w * .16, .46, .08), GLASS, uv=1.1)
            m.box((0, r - .42, z0 - .04), (w * 1.86, .22, .12), CLOTH, coat=band, uv=.3); m.box((0, r - 1.48, z0 - .02), (w * 1.7, .16, .1), BRASS, uv=.2)
    if q == 3: m.grid(np.stack([h.deck_at(t) * V(-.96, 1, 1), h.deck_at(t) * V(.96, 1, 1)], 0), WOOD, (.3, .3), 0, .8, flip=False); return
    td = np.linspace(.015, .985, nt); e = h.deck_at(td) * V(.965, 1, 1); w = np.linspace(-1, 1, [7, 5, 3][q]); m.grid(np.stack([e * V(k, 1, 1) for k in w], 0), WOOD, (.30, .42), 0, np.stack([np.full(nt, .92 - .42 * abs(k)**3) for k in w], 0), flip=False)
    vi = np.linspace(0, 1, 3); D0 = (h.dk - h.keel(td)) / (h.rim(td) - h.keel(td))
    for sx in (1, -1): I = np.stack([h.at(td, np.clip(lerp(D0, 1, k), 0, 1)) * V(.955, 1, 1) * V(sx, 1, 1) for k in vi], 0); m.grid(I, WOOD, (.22, .34), 0, np.stack([np.full(nt, .5 + .4 * k) for k in vi], 0), flip=sx > 0)
    tr = np.linspace(0, 1, nt); side = [6, 5, 4][q]
    for sx in (1, -1):
        m.tube(h.at(tr, np.ones(nt)) * V(sx * .985, 1, 1) + V(0, .04, 0), .10 + .004 * h.L * .5, side, BEAM, (.4, .3), cap=False)
        if q < 2:
            m.tube(h.at(tr, np.full(nt, .80), .02) * V(sx, 1, 1), .07 + .002 * h.L, side, BEAM, (.4, .3), cap=False)
            if band is not None: A = np.stack([h.at(tr, np.full(nt, k), .035) * V(sx, 1, 1) for k in (.845, .955)], 0); m.grid(A, CLOTH, (.3, .3), band, .95, flip=sx < 0)
            if q == 0: m.tube(h.at(tr, np.full(nt, .66), .02) * V(sx, 1, 1), .05 + .0015 * h.L, side, BEAM, (.4, .3), cap=False)
    n = [14, 9, 6][q]; v = np.linspace(.0, 1.10, n); s = h.at(np.ones(n), np.clip(v, 0, 1)); s[:, 0] = 0; s[:, 1] += np.clip(v - 1, 0, 1) * 4; s[:, 2] += .06; m.tube(s, lerp(.10, .16, v) + .003 * h.L, side, BEAM, (.4, .3))
    if h.tran == 0: s = h.at(np.zeros(n), np.clip(v, 0, 1)); s[:, 0] = 0; s[:, 1] += np.clip(v - 1, 0, 1) * 4; s[:, 2] -= .06; m.tube(s, lerp(.10, .16, v) + .003 * h.L, side, BEAM, (.4, .3))
    if eye and q < 2:
        for sx in (1, -1): p = h.at(.90, .84, .06) * V(sx, 1, 1); disc(m, p, V(sx, .12, .42), .22 + .006 * h.L, CLOTH, 0, 12); disc(m, p + V(sx * .03, 0, .02), V(sx, .12, .42), .12 + .003 * h.L, GLASS, 0, 10)
    if q == 0:                                                         # ribs along the inside, beams on the deck
        for k in np.arange(.10, .92, 1.1 / h.L * 1.0): 
            for sx in (1, -1): a, b = h.deck_at(k) * V(sx * .94, 1, 1), h.at(k, .97) * V(sx * .94, 1, 1); m.tube(np.stack([a, b]), .055, 4, BEAM, cap=False)
def disc(m, c, n, r, mat, coat=0, k=12, uv=.4): n = unit(np.asarray(n, float)); a = unit(np.cross(n, V(0, 1, 0))); b = np.cross(n, a); e = np.linspace(0, 2 * pi, k + 1)[:-1]; m.poly(np.asarray(c) + r * (np.cos(e)[:, None] * a + np.sin(e)[:, None] * b), mat, uv, coat, 1, n)
def rudder(m, h, q): 
    if q > 2: return
    y0, y1 = float(h.keel(0.)) * .9, float(h.rim(0.)) - .5; z = float(h.z(0., .2)) - .35 - .010 * h.L; m.box((0, (y0 + y1 * .55) / 2, z), (.14 + .003 * h.L, y1 * .55 - y0, .5 + .016 * h.L), WOOD); q < 2 and m.tube([(0, y1 * .5, z), (0, y1 + .1, z + .2)], .07, 5, BEAM); q < 2 and m.tube([(0, y1 + .05, z + .15), (0, y1 + .2, z + 1.6 + .03 * h.L)], .05, 5, BEAM)
def mast(m, x, y0, H, r, q, lean=0.0, top=True): 
    s = [9, 6, 4, 3][q]; n = [6, 4, 2, 2][q]; k = np.linspace(0, 1, n); m.tube(np.stack([np.zeros(n), y0 + H * k, x + lean * H * k], 1), r * (1 - .45 * k), s, BEAM, (.4, .22)); 
    if top and q < 2: m.tube([(0, y0 + H * .985, x + lean * H), (0, y0 + H * .985 + r * 2.2, x + lean * H)], [r * 1.3, r * .3], s, BRASS)
def flag(m, x, y, l, q, coat=1, lean=0.0):
    if q > 2: return
    n = [12, 7, 4][q]; k = np.linspace(0, 1, n); m.grid(np.stack([np.stack([.22 * l * .5 * np.sin(k * 7) * k, y - .06 + b * lerp(.34, .02, k) * l * .5, x - k * l], 1) for b in (-.5, .5)], 0), CLOTH, (.3, .3), coat, 1)
def lateen(m, x, y0, H, yard, q, up=.90, tilt=.92, swing=.30, belly=.16, cut=.20, stripes=(0, 1), furled=False, star=False, side=1, lean=0.0, foot=1.1):
    """The Arab sail: a long yard hung on the mast, high behind and low in front, with a sheet of cloth under it."""
    c = V(0, y0 + H * up, x + lean * H); d = unit(V(np.sin(swing) * side, 0, -np.cos(swing))); low, high = .40, .60; a = c - d * yard * low * np.cos(tilt) - V(0, yard * low * np.sin(tilt), 0); b = c + d * yard * high * np.cos(tilt) + V(0, yard * high * np.sin(tilt), 0); a[1] = max(a[1], y0 + foot + .5); c0 = V(.12 * side, 0, 0)
    s = [7, 5, 4, 3][q]; n = [9, 5, 3, 2][q]; k = np.linspace(0, 1, n); rr = .012 * yard; bend = np.sin(k * pi) * .02 * yard; Y = a + (b - a) * k[:, None]; Y[:, 1] += bend; m.tube(Y + c0, rr * (.55 + .75 * np.sin(k * pi)), s, BEAM, (.4, .2))
    L = np.linalg.norm(b - a); nu, nv = [(19, 13), (11, 8), (6, 4), (3, 2)][q]; u = np.linspace(.015, .985, nu)
    if furled:
        n = [15, 9, 5, 3][q]; k = np.linspace(.03, .97, n); P = a + (b - a) * k[:, None] + c0; P[:, 1] += np.sin(k * pi) * .02 * yard - .02 * yard; m.tube(P, .020 * yard * (.55 + .5 * np.sin(k * pi) + .14 * np.sin(k * 41)), [7, 6, 4, 3][q], CLOTH, (.3, .3), stripes[0] if stripes[0] == stripes[1] else 0, .95)
        if q < 2: [m.tube(np.stack([P[i] + V(.05, .022 * yard, 0), P[i] + V(.06, -.026 * yard, 0)]), .05, 4, CLOTH, coat=1) for i in range(2, n - 1, 2 if q == 0 else 3)]
        return
    A, B = a + c0, b + c0; clew = V(c[0] * .2 + d[0] * yard * .46, y0 + foot + .3, c[2] + d[2] * yard * .52); tack = A - V(0, cut * L * .35, 0) + d * .02 * yard; W = np.linspace(0, 1, nv); lee = unit(np.cross(d, V(0, 1, 0))) * side
    G = np.zeros((nv, nu, 3))
    for j, w in enumerate(W): top = A + (B - A) * u[:, None]; top[:, 1] += np.sin(u * pi) * .02 * yard; bot = tack + (clew - tack) * u[:, None]; bot[:, 1] += np.sin(u * pi) * .05 * yard; g = top * (1 - w) + bot * w; g[:, 2] += 0; G[j] = g + lee * (belly * yard * np.sin(np.pi * u**.85) * np.sin(np.pi * min(1, w * .82 + .02))**.9)[:, None]
    ks = [nu - 1, nu - 1, nu - 1, nu - 1][q]; step = max(1, ks // 6); edges = list(range(0, nu, step)); edges[-1] = nu - 1
    for i, (e0, e1) in enumerate(zip(edges[:-1], edges[1:])): shade = np.broadcast_to(.86 + .14 * np.cos((np.arange(e0, e1 + 1) - e0) / max(1, e1 - e0) * 2 * pi), (nv, e1 - e0 + 1)); m.grid(G[:, e0:e1 + 1], CLOTH, (.12, .12), stripes[i % 2], shade)
    if star and q < 3: i, j = int(nu * .60), int(nv * .46); p = G[j, i]; nrm = unit(np.cross(G[j, min(nu - 1, i + 1)] - G[j, i - 1], G[min(nv - 1, j + 1), i] - G[j - 1, i])); [khatim(m, p + nrm * s_ * .10, nrm * s_, star) for s_ in (1, -1)]
    if q < 2: m.tube(np.stack([clew, V(0, y0 + .2, clew[2] - .06 * yard)]), .03, 3, BEAM); m.tube(np.vstack([G[-1, ::max(1, nu // 6)], G[-1, -1:]]), .035, 3, BEAM); m.tube(G[:, -1], .035, 3, BEAM)
def khatim(m, c, n, r):
    """Two squares laid over each other: the seal of the kingdom."""
    n = unit(n); a = unit(np.cross(n, V(0, 1, 0))); b = np.cross(n, a); P = lambda e, R: c + R * (np.cos(e) * a + np.sin(e) * b); pts = [P(k * pi / 8 + pi / 8 * 0, r if k % 2 == 0 else r * .765) for k in range(16)]; m.poly(pts, BRASS, .25, 0, 1, n); m.poly([P(k * pi / 8, (r if k % 2 == 0 else r * .765) * .66) + n * .03 for k in range(16)], CLOTH, .25, 1, 1, n); m.poly([P(k * pi / 8, (r if k % 2 == 0 else r * .765) * .34) + n * .06 for k in range(16)], BRASS, .25, 0, 1, n)
def ropes(m, h, x, y0, H, q, n=3, spread=2.0):
    if q > 1: return
    for sx in (1, -1):
        for k in range(n if q == 0 else 1): z = x - .4 - k * spread / max(1, n - 1); t = z / h.L + .5; e = h.at(np.clip(t, .05, .95), .99) * V(sx, 1, 1); m.tube([e, V(0, y0 + H * .93, x)], .028, 3, BEAM, cap=False)
    m.tube([V(0, y0 + H * .95, x), h.at(.985, 1.) * V(0, 1, 1) + V(0, .2, 0)], .028, 3, BEAM, cap=False)
def shields(m, h, q, t0=.2, t1=.8, r=.34, v=.93):
    if q > 1: return
    n = int((t1 - t0) * h.L / (r * 2.3)); 
    for sx in (1, -1):
        for k in range(n): t = lerp(t0, t1, k / max(1, n - 1)); p = h.at(t, v, .10) * V(sx, 1, 1); disc(m, p, V(sx, .15, 0), r, CLOTH, 1 if k % 2 else 0, 12 if q == 0 else 7); q == 0 and disc(m, p + V(sx * .06, 0, 0), V(sx, .15, 0), r * .34, BRASS, 0, 8)
def cabin(m, h, t0, t1, up, q, roof=True, win=2, wide=.86, mat=WOOD, coat=1):
    """A house on the deck behind, with windows, and an awning over it."""
    z0, z1 = (t0 - .5) * h.L, (t1 - .5) * h.L; b = float(min(h.half(t0 + .03), h.half(t1))) * 2 * wide; y = h.dk; H = up; m.box((0, y + H / 2, (z0 + z1) / 2), (b, H, z1 - z0), mat, uv=.33, skip='Y'); m.box((0, y + H + .06, (z0 + z1) / 2), (b + .3, .14, z1 - z0 + .3), BEAM)
    if q < 2:
        for sx in (1, -1):
            for k in range(win): z = lerp(z0, z1, (k + .5) / win); m.box((sx * (b / 2 + .02), y + H * .58, z), (.08, H * .34, (z1 - z0) / win * .42), GLASS, uv=1.2); m.box((sx * (b / 2 + .05), y + H * .36, z), (.08, .08, (z1 - z0) / win * .56), BRASS)
        m.box((0, y + H * .46, z1 + .02), (min(1.0, b * .3), H * .86, .08), BEAM); [m.box((sx * b * .30, y + H * .6, z1 + .02), (b * .16, H * .3, .06), GLASS, uv=1.2) for sx in (1, -1)]
        for sx in (1, -1): m.tube([(sx * b / 2, y + H + .75, z0), (sx * b / 2, y + H + .75, z1)], .05, 4, BEAM); [m.box((sx * b / 2, y + H + .42, lerp(z0, z1, k / 5)), (.07, .66, .07), BEAM) for k in range(6)]
    return y + H + .13, z0, z1, b
def awning(m, y, z0, z1, b, q, H=2.1, coat=1):
    if q > 2: return
    n = [7, 5, 3][q]; k = np.linspace(-1, 1, n); st = [6, 4, 2][q]; zz = np.linspace(z0 - .1, z1 + .3, st + 1)
    for i in range(st): m.grid(np.stack([np.stack([k * (b / 2 + .15), y + H + .42 * np.cos(k * pi / 2) - .05, np.full(n, z)], 1) for z in (zz[i], zz[i + 1])], 0), CLOTH, (.3, .3), coat if i % 2 == 0 else 0, .97)
    if q < 2: [m.tube([(sx * b / 2, y, z), (sx * b / 2, y + H, z)], .05, 5, BEAM) for sx in (1, -1) for z in (z0, z1 + .15)]
def goods(m, h, q, t0=.35, t1=.62, seed=3):
    if q > 2: return
    r = np.random.default_rng(seed); n = [11, 8, 4][q]
    for k in range(n):
        t = lerp(t0, t1, r.random()); w = float(h.half(t)) * .62; x = (r.random() * 2 - 1) * w; z = (t - .5) * h.L; s = .55 + .35 * r.random(); y = h.dk
        if k % 3 == 0: m.box((x, y + s / 2, z), (s, s, s), WOOD, (0, r.random(), 0), uv=.6)
        elif k % 3 == 1: a = np.linspace(0, 1, 5 if q == 0 else 3); m.tube(np.stack([np.full(len(a), x), y + a * .95, np.full(len(a), z)], 1), .28 + .10 * np.sin(a * pi), 9 if q == 0 else 6, WOOD, (.5, .7))
        else: a = np.linspace(0, 1, 6 if q == 0 else 3); m.tube(np.stack([x + (a - .5) * .9, np.full(len(a), y + .26), np.full(len(a), z)], 1), .08 + .22 * np.sin(a * pi)**.6, 8 if q == 0 else 5, SAND, (.4, .4), 0, .8)
def ram_(m, h, q): a = h.at(1., .30) * V(0, 1, 1); m.tube([a - V(0, 0, 1.2), a + V(0, .1, .9), a + V(0, .15, 2.0)], [.34, .26, .05], [8, 6, 4, 4][q], BRASS)
def gunports(m, h, q, t0, t1, n, v=.62):
    if q > 1: return
    for sx in (1, -1):
        for k in range(n): t = lerp(t0, t1, k / (n - 1)); p = h.at(t, v, .03) * V(sx, 1, 1); m.box(p, (.12, .55, .62), BEAM); m.box(p + V(sx * .05, 0, 0), (.08, .38, .44), IRON, uv=.1, ao=.35)

def ship(kind, q, part):
    """part: 'hull' the ship itself with its masts, 'sail' the sheets when it runs, 'furl' the sheets when it lies in port."""
    m = Mesh(); fu = part == 'furl'; body = part == 'hull'; sail = lambda *a, **k: (not body) and lateen(m, *a, furled=fu, **k)
    if kind == 'dhow':
        h = Hull(11.5, 3.5, .8, 1.15, 1.0, .9, .17, .02, 2.2, 0, .14, .5)
        if body: hull(m, h, q); rudder(m, h, q); mast(m, .9, h.dk, 7.6, .15, q, .06); ropes(m, h, .9, h.dk, 7.6, q, 2, 1.2); goods(m, h, q, .28, .52)
        sail(.9, h.dk, 7.6, 10.5, q, lean=.06, foot=1.2, tilt=.86); body and flag(m, 1.3, h.dk + 8.1, 1.7, q)
    if kind == 'patrol':
        h = Hull(18, 3.7, .7, 1.25, 1.1, 1.5, .10, .05, 2.9, 0, .12, .5)
        if body: hull(m, h, q); rudder(m, h, q); mast(m, 1.4, h.dk, 8.4, .16, q, .05); ropes(m, h, 1.4, h.dk, 8.4, q, 2, 1.4); shields(m, h, q, .24, .78, .30); ram_(m, h, q); y, a, b, c = cabin(m, h, .06, .20, .55, q, win=2); awning(m, y, a, b, c, q, 1.9); benches(m, h, q, .28, .76)
        sail(1.4, h.dk, 8.4, 11.5, q, lean=.05, foot=1.6, stripes=(1, 0)); body and flag(m, 1.8, h.dk + 8.9, 2.0, q)
    if kind == 'baghlah':
        h = Hull(27, 7.6, 1.9, 2.7, 1.6, 2.2, .20, .04, 2.6, .60, .16, .9)
        if body: hull(m, h, q); rudder(m, h, q); mast(m, 2.8, h.dk, 14.5, .28, q, .07); mast(m, -7.4, h.dk + 2, 9.6, .20, q, .03); ropes(m, h, 2.8, h.dk, 14.5, q, 4, 3); ropes(m, h, -7.4, h.dk + 2, 9.6, q, 2, 1.6); y, a, b, c = cabin(m, h, .05, .25, 2.1, q, win=3); awning(m, y, a, b - 1.5, c, q, 2.0); goods(m, h, q, .34, .74, 5); hatch(m, h, q, .56); boat(m, h, q, .40)
        sail(2.8, h.dk, 14.5, 19, q, lean=.07, foot=2.4, tilt=.84); sail(-7.4, h.dk + 2, 9.6, 12, q, lean=.03, foot=2.2, tilt=.88); body and flag(m, 3.8, h.dk + 15.2, 2.8, q)
    if kind == 'galley':
        h = Hull(33, 5.6, 1.0, 1.9, 1.3, 2.4, .07, .06, 3.4, 0, .10, .7)
        if body: hull(m, h, q); rudder(m, h, q); mast(m, 5.2, h.dk, 11.6, .22, q, .04); mast(m, -4.2, h.dk, 9.6, .19, q, .02); ropes(m, h, 5.2, h.dk, 11.6, q, 3, 2); ropes(m, h, -4.2, h.dk, 9.6, q, 2, 2); shields(m, h, q, .20, .82, .36); ram_(m, h, q); y, a, b, c = cabin(m, h, .05, .20, 1.2, q, win=3); awning(m, y, a, b, c, q, 2.1); benches(m, h, q, .24, .78); fore(m, h, q, .84, .95)
        sail(5.2, h.dk, 11.6, 15.5, q, lean=.04, foot=2.2, stripes=(1, 0), star=1.15); sail(-4.2, h.dk, 9.6, 13, q, lean=.02, foot=2.2, stripes=(1, 0)); body and flag(m, 5.7, h.dk + 12.2, 2.8, q)
    if kind == 'tarida':
        h = Hull(29, 8.2, 1.5, 2.4, 1.2, 1.2, .12, .02, 3.0, .86, .10, .8)
        if body: hull(m, h, q, eye=False); mast(m, 5.4, h.dk, 12, .25, q, .05); mast(m, -5.0, h.dk, 10.2, .22, q, .02); ropes(m, h, 5.4, h.dk, 12, q, 3, 2.4); ropes(m, h, -5.0, h.dk, 10.2, q, 2, 2); gate_(m, h, q); stalls(m, h, q)
        sail(5.4, h.dk, 12, 15.5, q, lean=.05, foot=2.6, tilt=.84); sail(-5.0, h.dk, 10.2, 13, q, lean=.02, foot=2.6, tilt=.86); body and flag(m, 6, h.dk + 12.6, 2.6, q)
    if kind == 'fire':
        h = Hull(25, 5.0, .9, 1.7, 1.5, 2.0, .10, .05, 3.0, 0, .12, .6)
        if body: hull(m, h, q); rudder(m, h, q); mast(m, .6, h.dk, 10.6, .20, q, .04); ropes(m, h, .6, h.dk, 10.6, q, 3, 2); shields(m, h, q, .24, .70, .32); y, a, b, c = cabin(m, h, .06, .20, 1.0, q, win=2); awning(m, y, a, b, c, q, 2.0); siphon(m, h, q); benches(m, h, q, .26, .62)
        sail(.6, h.dk, 10.6, 14.5, q, lean=.04, foot=2.2, stripes=(2, 2)); body and flag(m, 1.1, h.dk + 11.2, 2.6, q, 2)
    if kind == 'royal':
        h = Hull(45, 11.4, 2.8, 4.7, 2.2, 3.4, .16, .04, 2.9, .66, .13, 1.1)
        if body:
            hull(m, h, q); rudder(m, h, q); gunports(m, h, q, .24, .80, 11, .60); gunports(m, h, q, .28, .76, 9, .74); mast(m, 13.5, h.dk, 17.5, .34, q, .09); mast(m, 1.8, h.dk, 22, .44, q, .03); mast(m, -12.5, h.dk + 5, 14, .30, q, .0); ropes(m, h, 13.5, h.dk, 17.5, q, 4, 3); ropes(m, h, 1.8, h.dk, 22, q, 5, 4.4); ropes(m, h, -12.5, h.dk + 5, 14, q, 3, 2.4)
            y, a, b, c = cabin(m, h, .03, .30, 2.5, q, win=5, wide=.88); h2 = Hull(45, 11.4, 2.8, 4.7, 2.2, 3.4, .16, .04, 2.9, .66, .13, 1.1); h2.dk = y; y2, a2, b2, c2 = cabin(m, h2, .035, .19, 2.2, q, win=3, wide=.74); awning(m, y2, a2, b2, c2, q, 2.3); goods(m, h, q, .50, .72, 9); hatch(m, h, q, .60); boat(m, h, q, .44); fore(m, h, q, .84, .95)
            if q < 2: [m.tube([(sx * 1.1, y2 + .2, a2 - .3), (sx * 1.1, y2 + 1.9, a2 - .6)], .07, 5, BRASS) or m.box((sx * 1.1, y2 + 2.2, a2 - .6), (.5, .7, .5), GLASS, uv=1.3) for sx in (-1, 0, 1)]
        sail(13.5, h.dk, 17.5, 20, q, lean=.09, foot=3.4, stripes=(0, 1), tilt=.88); sail(1.8, h.dk, 22, 27, q, lean=.03, foot=3.4, stripes=(0, 1), star=2.7, tilt=.86); sail(-12.5, h.dk + 5, 14, 16, q, foot=3.0, stripes=(0, 1), tilt=.9)
        if body: flag(m, 15.1, h.dk + 18.2, 3.6, q); flag(m, 2.5, h.dk + 22.8, 4.8, q); flag(m, -12.5, h.dk + 19.6, 3.2, q)
    return m
def benches(m, h, q, t0, t1):
    if q > 1: return
    n = int((t1 - t0) * h.L / (1.15 if q == 0 else 2.3))
    for k in range(n): t = lerp(t0, t1, k / (n - 1)); w = float(h.half(t)) * 1.5; m.box((0, h.dk + .32, (t - .5) * h.L), (w, .10, .30), WOOD)
    m.box((0, h.dk + .24, ((t0 + t1) / 2 - .5) * h.L), (.8, .46, (t1 - t0) * h.L), WOOD)
def hatch(m, h, q, t): q < 2 and (m.box((0, h.dk + .2, (t - .5) * h.L), (h.B * .26, .4, h.B * .34), BEAM), m.box((0, h.dk + .42, (t - .5) * h.L), (h.B * .22, .06, h.B * .30), IRON, uv=.1, ao=.4))
def boat(m, h, q, t):
    if q > 1: return
    b = Hull(4.2, 1.3, .3, .5, .3, .2, .10, .02, 2.3, 0, .1, .35); k = Mesh(); hull(k, b, 2, band=None, eye=False); m.join(k, (h.B * .24, h.dk + .5, (t - .5) * h.L), (0, .06, 0))
def fore(m, h, q, t0, t1):
    if q > 2: return
    z0, z1 = (t0 - .5) * h.L, (t1 - .5) * h.L; b = float(h.half(t0)) * 1.7; y = h.dk + 1.3; m.box((0, y, (z0 + z1) / 2), (b, .16, z1 - z0), WOOD)
    if q < 2: [m.box((sx * b * .46, y - .65, z), (.14, 1.3, .14), BEAM) for sx in (1, -1) for z in (z0 + .1, z1 - .2)]; k = Mesh(); ballista(k, q); m.join(k, (0, y + .08, (z0 + z1) / 2), (0, 0, 0), .8)
def ballista(m, q): m.box((0, .45, 0), (.5, .9, .5), BEAM); m.box((0, 1.0, .1), (.22, .2, 2.6), BEAM); [m.tube([(sx * .12, 1.1, .9), (sx * 1.0, 1.15, 1.1), (sx * 1.5, 1.1, .6)], [.10, .08, .05], 5, BEAM) for sx in (1, -1)]; m.tube([(-1.5, 1.1, .6), (0, 1.12, -.5), (1.5, 1.1, .6)], .025, 3, BEAM); m.tube([(0, 1.16, -.6), (0, 1.16, 1.7)], [.04, .04], 4, IRON)
def siphon(m, h, q):
    if q > 2: return
    y = h.dk; z = .30 * h.L; m.box((0, y + .5, z), (1.5, 1.0, 1.6), WOOD); m.tube([(0, y + .9, z - .7), (0, y + 1.5, z + .6), (0, y + 1.7, z + 2.4), (0, y + 1.75, z + 4.4)], [.30, .30, .22, .30], [9, 7, 5][q], BRASS); disc(m, V(0, y + 1.76, z + 4.42), V(0, 0, 1), .22, GLASS, 0, 9)
    for sx in (1, -1): a = np.linspace(0, 1, 5); m.tube(np.stack([np.full(5, sx * .95), y + a * 1.25, np.full(5, z - 1.2)], 1), .34 + .14 * np.sin(a * pi), [9, 7, 5][q], BRASS)
def gate_(m, h, q):
    """The stern of a horse carrier: a door as wide as the ship, let down to the beach when it lands."""
    w = float(h.half(0.)); z = float(h.z(0., .8)); y = h.dk; m.box((0, y + .7, z - .16), (w * 1.5, 2.2, .18), WOOD, (-.10, 0, 0)); q < 3 and [m.box((0, y + k, z - .28 + .06 * k), (w * 1.5, .14, .12), IRON, uv=.1) for k in (.1, .8, 1.5)]; q < 2 and [m.tube([(sx * w * .72, y + 1.8, z - .1), (sx * w * .9, y + 3.0, z + 1.6)], .05, 4, IRON) for sx in (1, -1)]
def stalls(m, h, q):
    if q > 2: return
    for sx in (1, -1):
        for k in range(6 if q < 2 else 3): z = -8.5 + k * (2.0 if q < 2 else 4.0); m.box((sx * 2.2, h.dk + .55, z), (2.2, 1.1, .10), WOOD)
        m.box((sx * 1.1, h.dk + .9, -3.5), (.12, .12, 11), BEAM)
    n = [5, 3, 2][q]; k = np.linspace(-1, 1, n); m.grid(np.stack([np.stack([k * 3.6, h.dk + 2.5 + .5 * np.cos(k * pi / 2), np.full(n, z)], 1) for z in np.linspace(-9.4, 2.2, 4)], 0), STRAW, (.2, .2), 0, .95); q < 2 and [m.tube([(sx * 3.4, h.dk, z), (sx * 3.4, h.dk + 2.5, z)], .07, 5, BEAM) for sx in (1, -1) for z in (-9.2, -3.6, 2.0)]

# ---- what is brought before a wall --------------------------------------------------------------------------------------
def wheel(m, c, r, q, w=.28): 
    a = np.linspace(0, 2 * pi, [15, 11, 8, 6][q] + 1); m.tube(np.stack([np.full(len(a), c[0]), c[1] + r * np.cos(a), c[2] + r * np.sin(a)], 1), w * .5, [5, 4, 4, 3][q], BEAM, cap=False); q < 3 and [m.box(c, (w * .7, r * 1.9, w * .6), BEAM, (k * pi / 3, 0, 0)) for k in range(3 if q < 2 else 2)]; m.tube([V(*c) - V(w * .9, 0, 0), V(*c) + V(w * .9, 0, 0)], r * .22, [8, 6, 5, 4][q], IRON)
def engine(kind, q):
    m = Mesh(); s = [8, 6, 4, 3][q]
    if kind == 'treb':                                                 # the frame; it throws towards +z
        for sx in (1, -1):
            m.box((sx * 1.9, .35, 0), (.46, .5, 9.6), BEAM); m.tube([(sx * 1.9, .5, -3.2), (sx * 1.35, 7.4, 0)], .26, s, BEAM); m.tube([(sx * 1.9, .5, 3.2), (sx * 1.35, 7.4, 0)], .26, s, BEAM); q < 3 and m.tube([(sx * 1.9, .5, 0), (sx * 1.35, 7.4, 0)], .20, s, BEAM); q < 2 and m.tube([(sx * 1.75, 2.7, -2.2), (sx * 1.75, 2.7, 2.2)], .14, s, BEAM); m.box((sx * 1.35, 7.4, 0), (.42, .7, .7), IRON, uv=.1)
        for z in (-4.4, -1.6, 1.6, 4.4) if q < 2 else (-4.4, 4.4): m.box((0, .35, z), (4.6, .40, .40), BEAM)
        m.tube([(-1.8, 7.4, 0), (1.8, 7.4, 0)], .17, s, IRON); q < 2 and m.box((0, .62, -1), (1.0, .10, 6.8), WOOD); q < 2 and m.tube([(-2.4, 1.3, -3.7), (2.4, 1.3, -3.7)], .22, s, BEAM); q == 0 and [m.box((sx * 2.4, 1.3, -3.7), (.1, 1.5, .1), BEAM, (k * pi / 4, 0, 0)) for sx in (1, -1) for k in range(4)]
    if kind == 'trebarm':                                              # turns around y = 0
        m.tube([(0, 0, 2.6), (0, 0, 0), (0, 0, -8.4)], [.34, .32, .13], s, BEAM); m.tube([(-.95, -.1, 2.35), (.95, -.1, 2.35)], .10, s, IRON); m.box((0, -1.7, 2.35), (2.3, 2.1, 1.9), WOOD); q < 3 and m.box((0, -.72, 2.35), (2.1, .3, 1.7), STONE, uv=.3); q < 2 and [m.box((0, y, 2.35), (2.42, .16, 2.02), IRON, uv=.1) for y in (-.85, -2.5)]; q < 2 and m.tube([(0, 0, -8.4), (0, -2.0, -6.6), (0, -2.4, -5.6)], .035, 3, BEAM); q < 2 and [m.tube([(0, -.02, z), (0, .02, z - .25)], .34 - .012 * abs(z) * 1.5, s, IRON, cap=False) for z in (-1.2, -3.2, -5.2)]
    if kind == 'ram':
        for sx in (1, -1): [wheel(m, (sx * 1.55, .62, z), .6, q) for z in (-2.4, 0, 2.4)]; m.box((sx * 1.2, .8, 0), (.26, .3, 6.8), BEAM); [m.tube([(sx * 1.2, .8, z), (sx * .25, 3.5, z)], .13, s, BEAM) for z in (-3.0, 0, 3.0)]
        n = [9, 6, 4, 2][q]; z = np.linspace(-3.8, 3.8, n); 
        for sx in (1, -1): m.grid(np.stack([np.stack([np.full(n, sx * lerp(1.95, .0, k)), np.full(n, lerp(1.25, 3.95, k)), z], 1) for k in np.linspace(0, 1, 3)], 0), SAND, (.25, .25), 2, .80, flip=sx < 0); q < 2 and [m.box((sx * lerp(1.95, 0, k) * 1.02, lerp(1.25, 3.95, k) + .05, 0), (.14, .14, 7.7), BEAM) for k in (.02, .5)]
        m.tube([(0, 1.7, -4.0), (0, 1.7, 4.1)], .34, s + 2, BEAM); m.tube([(0, 1.7, 4.0), (0, 1.7, 4.8), (0, 1.7, 5.15)], [.42, .44, .18], s + 2, IRON); q < 2 and [m.tube([(0, 3.6, z_), (0, 1.9, z_)], .05, 4, IRON) for z_ in (-2.4, 2.4)]
    if kind == 'stower':
        H = 11.5
        for sx in (1, -1): [wheel(m, (sx * 2.7, .85, z), .85, q, .4) for z in (-2.2, 2.2)]; [m.tube([(sx * 2.3, .8, z * 2.4), (sx * 1.8, H, z * 1.7)], .20, s, BEAM) for z in (-1, 1)]
        for y in (1.4, 4.6, 7.8, 10.4): w = lerp(4.6, 3.7, y / H); m.box((0, y, 0), (w, .18, lerp(4.8, 3.5, y / H)), WOOD)
        n = [6, 4, 2, 2][q]
        for sx in (1, -1): m.grid(np.stack([np.stack([np.full(n, sx * lerp(2.36, 1.84, k)), np.full(n, lerp(1.4, H, k)), np.linspace(-1, 1, n) * lerp(2.45, 1.72, k)], 1) for k in np.linspace(0, 1, 5 if q < 2 else 2)], 0), WOOD, (.3, .3), 0, .9, flip=sx > 0)
        m.grid(np.stack([np.stack([np.linspace(-1, 1, n) * lerp(2.36, 1.84, k), np.full(n, lerp(1.4, 8.6, k)), np.full(n, lerp(2.46, 1.95, k))], 1) for k in np.linspace(0, 1, 4 if q < 2 else 2)], 0), SAND, (.25, .25), 2, .78, flip=True)
        m.box((0, 10.0, 3.0), (3.0, .16, 2.9), WOOD, (-.95, 0, 0)); [m.tube([(sx * 1.5, H, 1.7), (sx * 1.45, 11.1, 3.7)], .035, 3, IRON) for sx in (1, -1) if q < 2]
        for sx in (1, -1): [m.box((sx * 1.85, H + .4, z), (.16, .8, .8), WOOD) for z in (-1.4, 0, 1.4)]
        [m.box((x, H + .4, -1.75), (.8, .8, .16), WOOD) for x in (-1.3, 0, 1.3)]; q < 2 and [m.tube([(x, 1.4, -2.6), (x, H, -1.9)], .07, 4, BEAM) for x in (-.4, .4)]; q == 0 and [m.box((0, y, lerp(-2.6, -1.9, y / H)), (.8, .07, .07), BEAM) for y in np.arange(1.8, H, .5)]; m.tube([(0, H, -1.6), (0, H + 3, -1.6)], .07, 5, BEAM); q < 3 and m.poly([(0, H + 2.9, -1.6), (0, H + 1.7, -1.6), (.1, H + 2.2, -3.8)], CLOTH, .3, 1)
    if kind == 'mantlet': m.box((0, 1.15, 0), (2.4, 2.1, .14), WOOD, (-.22, 0, 0)); q < 3 and [m.box((0, y, .12 - (y - 1.15) * .22), (2.45, .16, .12), BEAM) for y in (.5, 1.8)]; q < 2 and [m.tube([(sx * .9, 1.8, -.2), (sx * .9, .05, -1.3)], .07, 4, BEAM) for sx in (1, -1)]
    if kind == 'stakes':                                               # a piece of the ring: a bank of earth with pointed stakes, 8 m wide, looking outwards
        n = [9, 6, 4, 3][q]; x = np.linspace(-4.1, 4.1, n); k = [(-1.7, -.12), (-.9, .75), (-.1, 1.0), (.8, .5), (1.8, -.12)]; m.grid(np.stack([np.stack([x, np.full(n, y) + .10 * np.sin(x * 2.1 + z * 3), np.full(n, z)], 1) for z, y in k], 0), STRAW, (.10, .10), 0, .62)
        for a in np.arange(-3.8, 4.0, .72 if q == 0 else 1.1 if q == 1 else 2.0): m.tube([(a, .4, -.3), (a + .06, 1.75, .75), (a + .08, 2.15, 1.05)], [.11, .10, .01], [5, 4, 3, 3][q], BEAM)
    if kind == 'shot': a = np.linspace(0, pi, [7, 5, 4, 3][q]); m.tube(np.stack([0 * a, -.42 * np.cos(a), 0 * a], 1), np.maximum(.42 * np.sin(a), .01), [9, 7, 5, 4][q], STONE, (.3, .3), cap=False)
    if kind.startswith('keel'):                                        # a ship while it is built: 1 the ribs, 2 half its planks
        h = Hull(22, 6, 1.4, 2.0, 1.2, 1.4, .16, .04, 2.6, 0, .14, .7); n = [16, 10, 6, 4][q]; v = np.linspace(0, 1, [9, 6, 4, 3][q]); up = 2.4
        k = np.linspace(0, 1, 14); s_ = h.at(np.ones(14), k) * V(0, 1, 1); b_ = h.at(np.zeros(14), k) * V(0, 1, 1); t = np.linspace(0, 1, 20); kk = np.stack([0 * t, h.keel(t), h.z(t, 0 * t)], 1)
        for l in (s_, b_, kk): m.tube(l + V(0, up, 0), .20, s, BEAM)
        for a in np.linspace(.06, .94, n): [m.tube(h.at(np.full(len(v), a), v) * V(sx, 1, 1) + V(0, up, 0), .11, [5, 4, 3, 3][q], BEAM) for sx in (1, -1)]
        for w in ((.99, .8) if kind == 'keel1' else (.99,)): [m.tube(h.at(t, np.full(20, w)) * V(sx, 1, 1) + V(0, up, 0), .09, 4, BEAM, cap=False) for sx in (1, -1)]
        if kind == 'keel2': T, W = np.meshgrid(np.linspace(0, 1, [30, 18, 10, 6][q]), np.linspace(0, .62, [8, 5, 3, 2][q])); [m.grid(h.at(T, W, .10) * V(sx, 1, 1) + V(0, up, 0), WOOD, (.22, .34), 0, .8, flip=sx < 0) for sx in (1, -1)]
        for z in np.arange(-9, 10, 3.0): m.box((0, .5, z), (3.2, 1.0, .5), BEAM); q < 2 and [m.tube([(sx * 4.2, 0, z), (sx * 2.7, 3.0, z)], .10, 4, BEAM) for sx in (1, -1)]
    if kind == 'slip':                                                 # the slope of beams on which it is pushed into the water, towards +z
        [m.box((x, .32 - .0, 1), (.5, .5, 27), BEAM, (.045, 0, 0)) for x in (-1.9, 1.9)]; [m.box((0, .30 - .045 * (z - 1), z), (6.4, .22, .55), WOOD) for z in np.arange(-12, 15, 1.6 if q < 2 else 3.2)]
    if kind == 'derrick':
        m.box((0, .3, 0), (3.6, .5, 3.6), BEAM); m.tube([(0, .3, 0), (0, 7.2, 0)], .28, s, BEAM); [m.tube([(1.6 * np.cos(a), .4, 1.6 * np.sin(a)), (0, 4.0, 0)], .14, s, BEAM) for a in np.arange(4) * pi / 2 + pi / 4]; m.tube([(0, 6.2, -2.4), (0, 8.4, 5.6)], [.22, .16], s, BEAM); m.tube([(0, 7.2, 0), (0, 8.2, 5.0)], .04, 3, IRON); m.tube([(0, 8.3, 5.4), (0, 3.2, 5.4)], .035, 3, BEAM); m.box((0, 2.9, 5.4), (1.7, .5, .5), BEAM); wheel(m, (.55, 2.2, -.6), 1.3, q, .3)
    if kind == 'crown':                                                # for the portraits of the three rulers
        t = np.linspace(0, 2 * pi, [33, 17, 13, 9][q]); r = .205; up = .055 + .06 * np.abs(np.cos(t * 4)) ** 3; m.grid(np.stack([np.stack([r * np.cos(t), 0 * t, r * np.sin(t)], 1), np.stack([r * 1.03 * np.cos(t), up * .55, r * 1.03 * np.sin(t)], 1), np.stack([r * 1.10 * np.cos(t), up, r * 1.10 * np.sin(t)], 1)], 0), BRASS); m.grid(np.stack([np.stack([r * 1.09 * np.cos(t), up, r * 1.09 * np.sin(t)], 1), np.stack([r * .98 * np.cos(t), 0 * t, r * .98 * np.sin(t)], 1)], 0), BRASS)
    if kind == 'oar': m.tube([(0, 0, 0), (-3.4, 0, 0)], [.05, .045], [5, 4, 3, 3][q], BEAM); m.box((-3.8, 0, 0), (1.1, .05, .24), WOOD)
    if kind == 'gangway': m.box((0, .5, 0), (1.3, .10, 5.2), WOOD, (.14, 0, 0)); q < 2 and [m.box((0, .57 - .14 * z, z), (1.2, .06, .08), BEAM) for z in np.arange(-2.2, 2.4, .6)]
    return m
SHIPS = ['dhow', 'patrol', 'baghlah', 'galley', 'tarida', 'fire', 'royal']; REST = ['treb', 'trebarm', 'ram', 'stower', 'mantlet', 'stakes', 'shot', 'keel1', 'keel2', 'slip', 'derrick', 'oar', 'gangway', 'crown']
def half(x): return np.asarray(x, np.float16).view(np.uint16)
def main():
    jobs = [(k + e, lambda q, k=k, p=p: ship(k, q, p)) for k in SHIPS for e, p in (('', 'hull'), ('-s', 'sail'), ('-f', 'furl'))] + [(k, lambda q, k=k: engine(k, q)) for k in REST]; vs, ids, lst, nv, ni = [], [], {}, 0, 0
    for name, f in jobs:
        v0, lod, lo, hi, base = nv, [], None, None, 0
        for q in range(4):
            p, n, u, k, i = f(q).out(); r = np.zeros(len(p), np.dtype([('p', '<f4', 3), ('n', 'i1', 3), ('k', 'u1'), ('u', '<u2', 2), ('e', 'u1', 4)])); r['p'] = p; r['n'] = np.round(np.nan_to_num(n) * 127); r['k'] = k[:, 0]; r['u'] = half(u % 1 + np.floor(u) % 64 if 0 else u); r['e'][:, 0] = k[:, 1]; r['e'][:, 1] = k[:, 2]; assert np.isfinite(p).all(), name
            r_, inv = np.unique(r, return_inverse=True); vs.append(r_.tobytes()); ids.append((inv[i] + base).astype('<u4')); lod.append([ni, len(i)]); ni += len(i); base += len(r_); nv += len(r_); lo = p.min(0) if lo is None else np.minimum(lo, p.min(0)); hi = p.max(0) if hi is None else np.maximum(hi, p.max(0))
        lst[name] = {'v': [v0, nv - v0], 'lod': lod, 'box': [[round(float(x), 3) for x in lo], [round(float(x), 3) for x in hi]]}
    b = b''.join(vs) + np.concatenate(ids).tobytes(); open(OUT + '/fleet.bin', 'wb').write(b); json.dump({'vertices': nv, 'indices': ni, 'list': lst}, open(OUT + '/fleet.json', 'w'), separators=(',', ':')); print(len(b), 'bytes', nv, 'corners'); [print(k, [n // 3 for _, n in x['lod']], x['box']) for k, x in lst.items()]
if __name__ == '__main__': main()

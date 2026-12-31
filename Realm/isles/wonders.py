"""The eight great works of his own town, each in three stages, built out of numbers with the pieces of homes.py.   python wonders.py [--dry] [name ...]
Writes homes/w8<name>.bin and adds the models w8<name>1, 2, 3 to homes.json. The front looks along +z, the ground lies at y = 0."""
import json, os, sys
import numpy as np
from fleet import Mesh, half, V, lerp, pi, OUT
from homes import *
from homes import sheet, lathe, dome, body, rim, hip, put, door, win, post, bar, stairs, cheek, jar, pointed, iwan, column, saddle, rug

WATER = 5                                                              # a coat of its own: water that moves (town.js)
def quad(m, a, b, c, d, mat, coat=0, ao=1.0, uv=.3):
    """Four corners in turn; the picture lies flat on it."""
    a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); e = (b - a) / max(1e-6, np.linalg.norm(b - a)); n = np.cross(b - a, d - a); n = n / max(1e-6, np.linalg.norm(n)); f = np.cross(n, e); g = lambda p: ((p @ e) * uv, (p @ f) * uv); sheet(m, [[a, b], [d, c]], [[g(a), g(b)], [g(d), g(c)]], mat, coat, ao)
def flat(m, x, z, w, d, y, mat, coat=0, ao=1.0, uv=.3): quad(m, (x - w / 2, y, z + d / 2), (x + w / 2, y, z + d / 2), (x + w / 2, y, z - d / 2), (x - w / 2, y, z - d / 2), mat, coat, ao, uv)
def slab(m, w, d, y1, mat, at=(0, 0), y0=-2.5, coat=0, uv=.3, lip=0, q=0):
    """A foundation with its floor; lip: how far the top course stands out."""
    x, z = at; m.box((x, (y0 + y1) / 2, z), (w, y1 - y0, d), mat, uv=uv, coat=coat, skip='Y')
    if lip and q < 3: m.box((x, y1 - .10, z), (w + 2 * lip, .24, d + 2 * lip), MARBLE, uv=uv)
def arcade(m, L, y0, hs, top, n, dep, q, mat=ASHLAR, coat=0, pier=.7, at=(0, 0, 0), turn=0, back=False, ring=True, cols=False, rise=None, dark=False):
    """A row of n arches, L long, its face at z = 0 and dep deep. hs: where the arches spring, top: its upper edge. dark: a blind row, closed behind."""
    k = Mesh(); b = L / n; a = (b - pier) / 2; rise = a * 1.08 if rise is None else rise
    if q == 3:
        quad(k, (-L / 2, y0, 0), (L / 2, y0, 0), (L / 2, top, 0), (-L / 2, top, 0), mat, coat, .9)
        for i in range(n) if n < 6 else (): c = (i - (n - 1) / 2) * b; quad(k, (c - a, y0, .04), (c + a, y0, .04), (c + a * .75, hs + rise * .7, .04), (c - a * .75, hs + rise * .7, .04), mat, BLACK, .45)
        if n >= 6: quad(k, (-L / 2 + pier, y0, .04), (L / 2 - pier, y0, .04), (L / 2 - pier, hs, .04), (-L / 2 + pier, hs, .04), mat, BLACK, .5)
        put(m, k, *at, turn); return
    A = np.array(pointed(2 * a, hs, rise, [7, 5, 3][q]))[::-1]                          # from the left spring over the top to the right one
    for i in range(n):
        c = (i - (n - 1) / 2) * b; faces = ((0, 1),) + (((-dep, .9),) if back else ())
        for z, ao in faces:
            sheet(k, [[(c + x, y, z) for x, y in A], [(c + x, top, z) for x, _ in A]], [[(x * .3, -y * .3) for x, y in A], [(x * .3, -top * .3) for x, _ in A]], mat, coat, ao)
            for e in (-1, 1): quad(k, (c + min(e * a, e * b / 2), y0, z), (c + max(e * a, e * b / 2), y0, z), (c + max(e * a, e * b / 2), top, z), (c + min(e * a, e * b / 2), top, z), mat, coat, ao)
        P = [(-a, y0)] + [tuple(p) for p in A] + [(a, y0)]; s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(P), axis=0).T))]); sheet(k, [[(c + x, y, 0) for x, y in P], [(c + x, y, -dep) for x, y in P]], [[(u * .3, 0) for u in s], [(u * .3, dep * .3) for u in s]], mat, coat, [[.92] * len(P), [.35 if dark or not back else .7] * len(P)])
        if dark: quad(k, (c - a, y0, -dep), (c + a, y0, -dep), (c + a, hs + rise, -dep), (c - a, hs + rise, -dep), mat, coat, .34)
        if ring and q < 2:                                                        # stones of two colours by turns, as in Cordoba
            B = np.array(pointed(2 * a, hs, rise, 7 if q == 0 else 5))[::-1]; m_ = V(0, hs, 0)[:2]
            for j in range(len(B) - 1):
                o = [B[j], B[j + 1]]; w = [p + (p - m_) / max(.01, np.hypot(*(p - m_))) * .42 for p in o]; quad(k, (c + o[0][0], o[0][1], .045), (c + o[1][0], o[1][1], .045), (c + w[1][0], w[1][1], .045), (c + w[0][0], w[0][1], .045), WHITE if j % 2 else BRICK, 0 if j % 2 else RED if False else 0, 1)
        if cols and q < 2: [column(k, c + e * (a + pier * .22), .16, y0, hs, .15, q + 1) for e in (-1, 1)]
    if back:
        for e in (-1, 1): quad(k, (e * L / 2, y0, 0), (e * L / 2, y0, -dep), (e * L / 2, top, -dep), (e * L / 2, top, 0), mat, coat, .95)
        quad(k, (-L / 2, top, 0), (L / 2, top, 0), (L / 2, top, -dep), (-L / 2, top, -dep), mat, coat, 1)
    put(m, k, *at, turn)
def cornice(m, w, d, y, q, at=(0, 0), out=.22, h=.34, mat=MARBLE, coat=0): m.box((at[0], y, at[1]), (w + 2 * out, h, d + 2 * out), mat, coat=coat, uv=.3); q == 0 and m.box((at[0], y - h * .8, at[1]), (w + out, h * .6, d + out), mat, coat=coat, uv=.3)
def frieze(m, w, d, y, h, q, at=(0, 0), mat=MOSAIC, coat=0):
    """A band of glazed tiles around a block."""
    if q < 3: x, z = at; [quad(m, *(V(x, 0, z) + p for p in c), mat, coat, 1, .5) for c in ([V(-w / 2, y, d / 2 + .03), V(w / 2, y, d / 2 + .03), V(w / 2, y + h, d / 2 + .03), V(-w / 2, y + h, d / 2 + .03)], [V(w / 2 + .03, y, d / 2), V(w / 2 + .03, y, -d / 2), V(w / 2 + .03, y + h, -d / 2), V(w / 2 + .03, y + h, d / 2)], [V(w / 2, y, -d / 2 - .03), V(-w / 2, y, -d / 2 - .03), V(-w / 2, y + h, -d / 2 - .03), V(w / 2, y + h, -d / 2 - .03)], [V(-w / 2 - .03, y, -d / 2), V(-w / 2 - .03, y, d / 2), V(-w / 2 - .03, y + h, d / 2), V(-w / 2 - .03, y + h, -d / 2)])]
def crown(m, w, d, y, q, at=(0, 0), step=1.3, mat=ASHLAR, coat=0, size=.62):
    """A parapet with stepped merlons."""
    rim(m, w, d, y, .45, .34, mat, coat, at)
    if q > 1: return
    for L, f in ((w, lambda t, e: (at[0] + t, at[1] + e * (d / 2 - .17), 0)), (d, lambda t, e: (at[0] + e * (w / 2 - .17), at[1] + t, 1))):
        n = max(2, int(L / step)); T = np.linspace(-L / 2 + size / 2, L / 2 - size / 2, n + 1)
        for e in (-1, 1):
            for t in T: x, z, r = f(t, e); m.box((x, y + .67, z), ((size, .46, .3), (.3, .46, size))[r], mat, coat=coat, skip='Y'); q == 0 and m.box((x, y + 1.02, z), ((size * .5, .26, .3), (.3, .26, size * .5))[r], mat, coat=coat, skip='Y')
def spire(m, x, y, z, s, q):
    """The ornament on a dome: brass balls one over the other and a point."""
    q < 3 and lathe(m, [(.10 * s, -.2 * s), (.10 * s, .15 * s), (.34 * s, .42 * s), (.10 * s, .70 * s), (.22 * s, .92 * s), (.06 * s, 1.14 * s), (.12 * s, 1.30 * s), (.02 * s, 2.0 * s)], BRASS, q, 10, at=(x, y, z))
def cupola(m, r, h, q, at=(0, 0, 0), mat=WHITE, coat=TURQ, ribs=0, n=30, swell=.05, top=1.0, ribc=0):
    """A dome that swells a little over its foot, with ribs and an ornament."""
    x, y, z = at; f = lambda t: r * (1 + swell * np.sin(t * pi * 1.15)) * (np.cos(t * pi / 2) ** .74 if t < 1 else 0) + (.02 if t == 1 else 0); g = lambda t: h * np.sin(t * pi / 2) ** 1.12; k = np.linspace(0, 1, [12, 8, 6, 4][q]); lathe(m, [(f(t), g(t)) for t in k], mat, q, n, coat, [lerp(.7, 1, min(1, t * 3)) for t in k], .3, at)
    if ribs and q < 2:
        t = np.linspace(0, .97, 10 if q == 0 else 7)
        for a in np.arange(ribs) * 2 * pi / ribs: m.tube([(x + (f(s) + .02) * np.sin(a), y + g(s), z + (f(s) + .02) * np.cos(a)) for s in t], np.linspace(.13, .05, len(t)) * max(1, r / 6), 4, BRASS if ribc else MARBLE, cap=False)
    spire(m, x, y + h - .05, z, top * max(.6, r / 5), q)
def drum(m, r, y0, y1, q, n, at=(0, 0), mat=ASHLAR, coat=0, ww=.8, wh=1.6, band=True, seg=32, sides=None):
    """The round wall under a dome, with a ring of windows between flat pillars."""
    x, z = at; lathe(m, [(r, y0), (r, y1)], mat, q, sides or seg, coat, [.72, 1], .3, (x, 0, z), flat=bool(sides)); w = pi * 2 / n
    if q < 3: lathe(m, [(r, y1 - .45), (r + .28, y1 - .22), (r + .28, y1), (r - .2, y1 + .02)], MARBLE, q, seg, at=(x, 0, z)); lathe(m, [(r + .16, y0), (r + .16, y0 + .3), (r, y0 + .42)], MARBLE, q, seg, at=(x, 0, z)); band and lathe(m, [(r + .03, y1 - 1.0), (r + .03, y1 - .5)], MOSAIC, q, seg, uv=.5, at=(x, 0, z))
    for i in range(n):
        a = i * w; win(m, x + r * np.sin(a), lerp(y0, y1, .5) - .25, z + r * np.cos(a), ww, wh, q, a, MARBLE, 0, None, ww * .55, .12)
        if q == 0: b = a + w / 2; m.box((x + (r + .05) * np.sin(b), (y0 + y1) / 2 - .25, z + (r + .05) * np.cos(b)), (.42, y1 - y0 - .8, .22), MARBLE, (0, b, 0), skip='yY')
def pool(m, x, z, w, d, q, y=0, h=.42, mat=MARBLE, tiles=True):
    """A basin with a stone rim you can sit on."""
    t = .5; [m.box((x + e * (w / 2 + t / 2), y + h / 2 - .1, z), (t, h + .2, d + 2 * t), mat) for e in (1, -1)]; [m.box((x, y + h / 2 - .1, z + e * (d / 2 + t / 2)), (w, h + .2, t), mat) for e in (1, -1)]; flat(m, x, z, w, d, y + h - .16, GLASS, WATER)
    if tiles and q < 2: frieze(m, w + 2 * t, d + 2 * t, y + .02, h - .16, q, (x, z))
def fountain(m, x, z, q, s=1.0, y=0, low=True):
    """Bowls one over the other, and the water that falls."""
    if low: n = 8; lathe(m, [(2.0 * s, -.2), (2.0 * s, .42), (2.12 * s, .46), (2.12 * s, .56), (1.75 * s, .56), (1.75 * s, .36)], MARBLE, 0 if q < 2 else q, n, at=(x, y, z), flat=True); lathe(m, [(1.76 * s, .42), (.02, .42)], GLASS, 0 if q < 2 else 2, n, WATER, at=(x, y, z))
    if q < 3:
        lathe(m, [(.36 * s, .3), (.22 * s, .5), (.16 * s, 1.0 * s), (.95 * s, 1.3 * s), (1.0 * s, 1.42 * s), (.9 * s, 1.40 * s)], MARBLE, q, 16, at=(x, y, z)); lathe(m, [(.92 * s, 1.38 * s), (.01, 1.38 * s)], GLASS, q, 16, WATER, at=(x, y, z)); lathe(m, [(.12 * s, 1.3 * s), (.09 * s, 1.95 * s), (.42 * s, 2.12 * s), (.44 * s, 2.2 * s), (.02, 2.2 * s)], MARBLE, q, 12, at=(x, y, z)); lathe(m, [(.05 * s, 2.1 * s), (.09 * s, 2.45 * s), (.01, 2.62 * s)], BRASS, q, 8, at=(x, y, z))
        if q < 2: a = np.linspace(0, 2 * pi, 9)[:-1]; [m.tube([(x + 1.0 * s * np.cos(e), y + 1.40 * s, z + 1.0 * s * np.sin(e)), (x + 1.24 * s * np.cos(e), y + 1.2 * s, z + 1.24 * s * np.sin(e)), (x + 1.4 * s * np.cos(e), y + .40, z + 1.4 * s * np.sin(e))], .035 * s, 3, GLASS, coat=WATER, cap=False) for e in a] if low else None
def vines(m, L, drop, q, at, turn=0, seed=0, coat=LEAF):
    """Green that hangs over an edge, longer here and shorter there."""
    if q > 2: return
    n = max(4, int(L * [1.5, .8, .4][q])); x = np.linspace(-L / 2, L / 2, n + 1); d = np.array([drop * (.35 + .75 * abs(np.sin(i * 1.9 + seed)) * (.6 + .4 * np.sin(i * .7 + seed * 2))) for i in range(n + 1)]); k = Mesh(); row = lambda f, o: [(a, .12 - f * e, o + .10 * np.sin(a * 2.3 + f * 3)) for a, e in zip(x, d)]; R = [[(a, .18, -.35) for a in x], row(0, .16), row(.5, .24), row(1, .14)]
    sheet(k, R, [[(a * .8, i * .8 * drop / 2) for a in x] for i in range(4)], RUBBLE, coat, [[.9] * (n + 1), [1] * (n + 1), [.85] * (n + 1), [.6] * (n + 1)]); put(m, k, *at, turn)
def beds(m, L, q, at, turn=0, seed=0, drop=1.6):
    """A trough along the edge of a terrace; its green hangs down, and the plants in it are those of the land (wonders.js)."""
    k = Mesh(); k.box((0, .28, 0), (L, .76, .9), ASHLAR, uv=.3, skip='Y'); n = max(2, int(L / [.9, 1.6, 4, 9][q])); x = np.linspace(-L / 2 + .1, L / 2 - .1, n + 1); g = np.array([.12 * abs(np.sin(v * 2.7 + seed)) for v in range(n + 1)]); sheet(k, [[(a, .64, .40) for a in x], [(a, .84 + b, .1) for a, b in zip(x, g)], [(a, .64, -.40) for a in x]], [[(a * .8, i * .4) for a in x] for i in range(3)], RUBBLE, LEAF, .95); vines(k, L * .96, drop, q, (0, .52, .42), 0, seed); put(m, k, *at, turn)
def rail(m, a, b, y, q, h=1.0, mat=MARBLE, gap=1.0):
    """A balustrade from a to b."""
    a, b = V(a[0], y, a[1]), V(b[0], y, b[1]); L = np.linalg.norm(b - a); t = np.arctan2(b[0] - a[0], b[2] - a[2]); c = (a + b) / 2; up = V(0, 1, 0)
    if q == 3: return
    m.box(c + up * h, (.26, .16, L), mat, (0, t, 0)); m.box(c + up * .08, (.24, .16, L), mat, (0, t, 0))
    if q < 2: n = max(1, int(L / (gap * (.55 if q == 0 else 1.2)))); [lathe(m, [(.08, .1), (.12, h * .35), (.05, h * .7), (.09, h * .95)], mat, 2, 9, at=tuple(a + (b - a) * (i + .5) / n)) for i in range(n)]
    else: quad(m, a + up * .1, b + up * .1, b + up * h, a + up * h, LATTICE)
def lamp(m, x, z, q, y=0, h=3.2):
    if q > 2: return
    post(m, x, z, y - .1, y + h, .07, q, IRON); m.box((x, y + .1, z), (.42, .3, .42), MARBLE); q < 2 and lathe(m, [(.05, h - .1), (.2, h), (.24, h + .42), (.05, h + .62), (.02, h + .8)], GLASS if q else GLASS, 2, 8, at=(x, y, z), flat=True); q == 0 and lathe(m, [(.27, h + .42), (.05, h + .66), (.02, h + .84)], BRASS, 2, 8, at=(x, y, z), flat=True)
def kiosk(m, x, y, z, s, q, sides=8, h=2.9, roofc=TURQ, tile=False):
    """An open summer house: slender columns, a carved ring and a small dome or a tiled roof."""
    k = Mesh(); r = 2.0 * s; lathe(k, [(r + .5, -.1), (r + .5, .22), (.02, .22)], MARBLE, 0 if q < 2 else q, sides, at=(0, 0, 0), flat=True)
    for i in range(sides): a = (i + .5) * 2 * pi / sides; q < 3 and column(k, r * np.sin(a), r * np.cos(a), .22, h, .12 * s + .03, min(3, q + 1))
    lathe(k, [(r - .1, h - .35), (r + .16, h - .35), (r + .2, h + .1)], CARVED, 0 if q < 2 else q, sides, flat=True); lathe(k, [(r + .2, h + .1), (r + .75, h + .04), (r + .75, h + .18), (r * .5, h + .95 * s), (r * .46, h + 1.0 * s)] if tile else [(r + .2, h + .1), (r + .5, h + .12), (r + .5, h + .26), (r * .96, h + .32)], TILE if tile else MARBLE, 0 if q < 2 else q, sides, flat=True); cupola(k, r * (.5 if tile else .95), (r * .5 if tile else r * .95), q, (0, h + (.95 * s if tile else .3), 0), coat=roofc, n=20, ribs=0, top=.7); put(m, k, x, y, z)
def desk(m, x, z, y, q, turn=0):
    if q > 1: return
    k = Mesh(); k.box((0, .74, 0), (1.5, .08, .8), PLANK); [k.box((e * .62, .37, 0), (.1, .72, .66), BEAM) for e in (1, -1)]; k.box((0, .44, .85), (1.4, .08, .36), PLANK); [k.box((e * .55, .22, .85), (.1, .42, .3), BEAM) for e in (1, -1)]
    if q == 0: k.box((-.35, .82, 0), (.4, .06, .3), WHITE, (0, .2, 0)); k.box((.25, .84, .05), (.3, .10, .22), CLOTH, (0, -.3, 0), coat=RED); k.box((.27, .92, .05), (.28, .07, .2), CLOTH, (0, .1, 0), coat=BLUE)
    put(m, k, x, y, z, turn)
def awning(m, x, y, z, w, d, q, coat, turn=0, drop=.7):
    """A cloth over a stall, a little hollow, with a hem."""
    k = Mesh(); s = np.linspace(-1, 1, [5, 3, 2, 2][q]); t = [0, .5, 1] if q < 2 else [0, 1]; sheet(k, [[(a * w / 2, -drop * f - .10 * np.sin(f * pi) + .03 * abs(a), f * d) for a in s] for f in t], [[(a * w / 2 * .4, f * d * .4) for a in s] for f in t], CLOTH, coat, .97)
    if q < 2: sheet(k, [[(a * w / 2, -drop + .03 * abs(a), d) for a in s], [(a * w / 2, -drop - .28 - .06 * (i % 2), d) for i, a in enumerate(s)]], [[(a, 0) for a in s], [(a, .2) for a in s]], CLOTH, coat, .85); [bar(k, (e * (w / 2 - .06), -drop, d - .05), (e * (w / 2 - .06), -y + .05, d - .05), .05, 2, cap=False) for e in (1, -1)]
    put(m, k, x, y, z, turn)
def roofed(m, w, d, y, rise, q, at=(0, 0), over=.7, coat=0): hip(m, w, d, y, rise, q, TILE, coat, over=over, ridge=max(0, max(w, d) - min(w, d) * .9) if w >= d else 0, curve=1.12, cap=TILE if q < 2 else None, at=(at[0], 0, at[1]), top=0)
def lean(m, L, d, y, rise, q, at=(0, 0, 0), turn=0, over=.55):
    """A sloping roof of tiles in front of a wall: the wall at z = 0, it comes down along +z."""
    k = Mesh(); u = L * .3; quad(k, (-L / 2, y - over * rise / d, d + over), (L / 2, y - over * rise / d, d + over), (L / 2, y + rise, 0), (-L / 2, y + rise, 0), TILE); q < 3 and quad(k, (-L / 2, y - over * rise / d - .2, d + over), (L / 2, y - over * rise / d - .2, d + over), (L / 2, y - over * rise / d, d + over), (-L / 2, y - over * rise / d, d + over), BEAM, 0, .7); q < 3 and quad(k, (-L / 2, y - over * rise / d - .2, d + over), (L / 2, y - over * rise / d - .2, d + over), (L / 2, y - .1, 0), (-L / 2, y - .1, 0), PLANK, 0, .4)
    for e in (-1, 1): sheet(k, [[(e * L / 2, y - over * rise / d - .2, d + over), (e * L / 2, y - .1, 0)], [(e * L / 2, y - over * rise / d, d + over), (e * L / 2, y + rise, 0)]], [[(0, 0), (1, 0)], [(0, .1), (1, .5)]], ASHLAR, 0, .85)
    q == 0 and k.tube([(-L / 2, y + rise + .05, .05), (L / 2, y + rise + .05, .05)], .14, 5, TILE); put(m, k, *at, turn)

# ---- the works --------------------------------------------------------------------------------------------------------
def garden(m, q, s):
    T = [(32, 25, 0, 4.4, -3.5), (24, 19, 4.4, 8.6, -6.5), (16, 13, 8.6, 12.6, -9.5)][:s]; slab(m, 34, 34, .14, ASHLAR, uv=.25, q=q); top = T[-1]
    for i, (w, d, y0, y1, z) in enumerate(T):
        f = z + d / 2; n = (7, 5, 3)[i]; inner = 1.6; body(m, w - 2 * inner, d - 2 * inner, y1 - .02, ASHLAR, y0=y0, at=(0, z), foot=.4, top=.5)
        arcade(m, w, y0, y1 - 2.1, y1 - .3, n, inner, q, at=(0, 0, f), dark=False, cols=i == 0); [arcade(m, d, y0, y1 - 2.1, y1 - .3, n - 1, inner, q, at=(e * w / 2, 0, z), turn=e * pi / 2) for e in (1, -1)]; body(m, w, .5, y1 - .3, ASHLAR, y0=y0, at=(0, z - d / 2 + .25))
        m.box((0, y1 - .15, z), (w + .5, .34, d + .5), MARBLE, uv=.25); q < 2 and frieze(m, w, d, y1 - .78, .34, q, (0, z)); flat(m, 0, z, w - .3, d - .3, y1 + .035, SAND, MOSS, .95, .25)
        nx = T[i + 1] if i + 1 < len(T) else None; gap = 7.2
        for e in (1, -1): beds(m, (w - gap) / 2 - .4, q, (e * (gap / 2 + (w - gap) / 4 - .1), y1, f - .35), 0, i * 3 + e); beds(m, d - 1.2, q, (e * (w / 2 - .35), y1, z - .3), e * pi / 2, i * 5 + e, 1.9)
        beds(m, w - 1, q, (0, y1, z - d / 2 + .35), pi, i + 9, 1.2)
    for i, (w, d, y0, y1, z) in enumerate(T):                                  # the water comes down in the middle, with a stair on both sides
        f = z + d / 2; h = y1 - y0; run = (5.0, 4.4, 4.4)[i]; n = [9, 6, 3, 1][q]
        for j in range(n):
            a = h * (n - j) / n; Z = f + run * (j + .5) / n; m.box((0, y0 + a / 2 - .03, Z), (3.0, a, run / n), MARBLE, skip='YZ', uv=.3); flat(m, 0, Z, 2.3, run / n, y0 + a + .02, GLASS, WATER); quad(m, (-1.15, y0 + a - h / n, f + run * (j + 1) / n + .02), (1.15, y0 + a - h / n, f + run * (j + 1) / n + .02), (1.15, y0 + a, f + run * (j + 1) / n + .02), (-1.15, y0 + a, f + run * (j + 1) / n + .02), GLASS, WATER)
        k = Mesh(); [stairs(k, e * 2.45, 0, 1.7, h, q, MARBLE, tread=run / max(1, round(h / .22))) for e in (1, -1)]; [cheek(k, e * 3.5, 0, .42, h, run, ASHLAR) for e in (1, -1)]; q < 3 and [cheek(k, e * 1.42, 0, .3, h, run, MARBLE) for e in (1, -1)]; put(m, k, 0, y0, f)
        flat(m, 0, f - .9, 2.3, 1.9, y1 + .06, GLASS, WATER) if i == len(T) - 1 else flat(m, 0, (f + T[i + 1][4] + T[i + 1][1] / 2 + 4.4) / 2, 2.3, f - T[i + 1][4] - T[i + 1][1] / 2 - 4.4 + .1, y1 + .06, GLASS, WATER)
    pool(m, 0, 15.1, 9.5, 2.2, q, .14); w, d, y0, y1, z = top; kiosk(m, 0, y1, z + .3, (1.5, 1.35, 1.25)[s - 1], q, 8, 3.3)
    q < 2 and [jar(m, e * (6 + i * 3.1), 14.6, 1.5, q, BRICK, 0, .14) for e in (1, -1) for i in range(3)]; [lamp(m, e * 5.9, 16.2, q, .14) for e in (1, -1)]

def stars(m, r, h, y, q, at, rings=((.28, 8), (.52, 6), (.76, 4))):
    """The glass eyes in the dome of a bath, set in rings: by day they let in thin light, at night they glow."""
    if q > 1: return
    for t, n in rings:
        R = r * np.cos(t * pi / 2) ** .85; Y = h * np.sin(t * pi / 2)
        for i in range(n):
            a = (i + (n % 4) / 8) * 2 * pi / n; k = Mesh(); s = max(.2, r * .075); lathe(k, [(s * 1.35, -.15), (s * 1.35, .10), (s, .16)], BRASS, 2, 14, flat=True); lathe(k, [(s, .14), (s * .5, .30), (.01, .34)], GLASS, 2, 14, flat=True); nrm = np.arctan2(R * h / r * .9, max(.3, Y * r / h)) if False else (1 - t) * pi / 2 * .92
            j = Mesh(); j.join(k, (0, 0, 0), (nrm, 0, 0)); m.join(j, (at[0] + R * np.sin(a), y + Y, at[1] + R * np.cos(a)), (0, a, 0))
def bathdome(m, x, z, r, y, q, h=None, coat=0, drumh=.7):
    h = h or r * .78; lathe(m, [(r + .25, y - .1), (r + .25, y + drumh - .2), (r + .02, y + drumh)], ASHLAR if q else CARVED, q, 8, at=(x, 0, z), flat=True, turn=pi / 8); dome(m, r, h, WHITE, q, (x, y + drumh, z), 26, coat, .1, uv=.3, ao0=.75); stars(m, r, h, y + drumh, q, (x, z), ((.30, 8), (.55, 6), (.78, 3)) if r > 2.4 else ((.4, 6), (.75, 3))); spire(m, x, y + drumh + h - .03, z, max(.45, r / 6), q)
def baths(m, q, s):
    slab(m, 36, 30, .3, ASHLAR, q=q, lip=.12); z = -6.6
    body(m, 14, 14, 7.2, WHITE, y0=.3, at=(0, z), lid=SAND); cornice(m, 14, 14, 6.9, q, (0, z)); frieze(m, 14, 14, 5.85, .6, q, (0, z)); crown(m, 14.1, 14.1, 7.05, q, (0, z)); bathdome(m, 0, z, 5.0, 7.1, q, 4.4, TURQ, 1.4)
    [win(m, e * 7, 3.4, z + b, 1.0, 2.0, q, e * pi / 2, MARBLE, arch=.6) for e in (1, -1) for b in (-4.2, 0, 4.2) if s == 1]; [win(m, b, 3.4, z - 7, 1.0, 2.0, q, pi, MARBLE, arch=.6) for b in (-4.2, 0, 4.2)]
    iwan(m, 0, .3, z + 7.2, 3.6, 3.4, 2.1, q, MARBLE); [win(m, e * 4.6, 3.0, z + 7, 1.1, 2.0, q, 0, MARBLE, arch=.6) for e in (1, -1)]
    if s == 1: [bathdome(m, e * 5.2, z + 5.2, 1.1, 7.1, q, .9, 0, .4) for e in (1, -1)]; pool(m, 0, 8.6, 7, 4, q, .3); [lamp(m, e * 5, 11, q, .3) for e in (1, -1)]
    if s > 1:
        for e in (1, -1):
            x = e * 12.1; body(m, 10.2, 12.6, 5.0, WHITE, y0=.3, at=(x, z - .3), lid=SAND); cornice(m, 10.2, 12.6, 4.75, q, (x, z - .3)); rim(m, 10.2, 12.6, 4.9, .5, .3, ASHLAR, at=(x, z - .3))
            bathdome(m, x - e * .9, z + 2.2, 2.7, 5.0, q, 2.1, 0, .8); [bathdome(m, x + e * a, z + b, r, 5.0, q, r * .75, c, .5) for a, b, r, c in ((3.3, 3.8, 1.15, 0), (3.3, .6, 1.15, 0), (-2.6, -4.2, 1.55, TURQ), (1.6, -4.0, 1.7, 0))]; [win(m, x + a, 2.7, z + 6.0, .9, 1.5, q, 0, MARBLE, arch=.5) for a in (-3, 0, 3)]; [win(m, x + e * 5.1, 2.7, z + b, .9, 1.5, q, e * pi / 2, MARBLE, arch=.5) for b in (-4, -.3, 3.4)]
            body(m, 1.7, 1.7, 9.6, BRICK, y0=.3, lean=.22, at=(e * 14.6, z - 5.0)); q < 3 and m.box((e * 14.6, 9.7, z - 5.0), (1.7, .3, 1.7), MARBLE); q < 2 and [m.box((e * 14.6 + a * .5, 10.1, z - 5.0 + b * .5), (.25, .6, .25), BRICK) for a in (1, -1) for b in (1, -1)]; q < 2 and m.box((e * 14.6, 10.45, z - 5.0), (1.5, .16, 1.5), MARBLE)
    if s == 2: pool(m, 0, 8.6, 9, 4.4, q, .3); [pool(m, e * 11.5, 8.6, 5, 4.4, q, .3) for e in (1, -1)]; [lamp(m, e * 7.4, 12, q, .3) for e in (1, -1)]
    if s == 3:
        for e in (1, -1): X = e * 13.4; arcade(m, 13.4, .3, 2.6, 4.7, 4, .55, q, WHITE, at=(X, 0, 7.4), turn=-e * pi / 2, back=q < 2, cols=True, pier=.55); body(m, .6, 13.4, 5.4, WHITE, y0=.3, at=(e * 17.4, 7.4)); lean(m, 13.6, 4.2, 4.75, 1.2, q, (e * 17.6, 0, 7.4), -e * pi / 2); q < 2 and [m.box((e * 16.7, .75, b), (.8, .16, 2.6), MARBLE) for b in (3.6, 7.4, 11.2)]
        [arcade(m, 10.4, .3, 2.6, 4.7, 3, .55, q, WHITE, at=(e * 8.35, 0, 14.1), back=q < 3, cols=True) for e in (1, -1)]; q < 3 and [m.box((e * 8.35, 4.8, 13.82), (10.5, .26, .9), MARBLE) for e in (1, -1)]
        k = Mesh(); arcade(k, 6.4, .3, 4.0, 7.2, 1, 2.0, q, pier=2.0, back=q < 3); frieze(k, 6.4, 2.0, 6.3, .55, q, (0, -1)); cornice(k, 6.4, 2.0, 7.2, q, (0, -1)); crown(k, 6.4, 2.0, 7.35, q, (0, -1), 1.1); put(m, k, 0, 0, 14.6)
        pool(m, 0, 6.8, 9.5, 6.2, q, .3); fountain(m, 0, 6.8, q, .9, .3, False)

def library(m, q, s):
    slab(m, 34, 34, .5, ASHLAR, q=q, lip=.12); z = -4.6; stairs(m, 0, 17, 9, .5, q, MARBLE); R = 8.6; H = (6.4, 11.4, 11.4)[s - 1]
    lathe(m, [(R, .5), (R, H)], ASHLAR, q, 40, 0, [.7, 1], .3, (0, 0, z)); n = 16
    for i in range(n):
        a = i * 2 * pi / n; S, C = np.sin(a), np.cos(a); i and (i not in (1, n - 1) or s < 2) and win(m, R * S, 3.2 if s == 1 else 2.9, z + R * C, 1.15, 2.6 if s == 1 else 2.0, q, a, MARBLE, arch=.65, t=.13)
        if s > 1: win(m, R * S, 8.35, z + R * C, 1.25, 3.0, q, a, MARBLE, arch=.7, t=.14)
        if q < 2: b = a + pi / n; m.box((np.sin(b) * (R + .08), (H + .5) / 2, z + np.cos(b) * (R + .08)), (.6, H - .6, .34), MARBLE, (0, b, 0), skip='yY')
    lathe(m, [(R, H - .5), (R + .4, H - .2), (R + .4, H + .1), (R - .3, H + .12)], MARBLE, q, 40, at=(0, 0, z)); q < 3 and lathe(m, [(R + .04, H - 1.25), (R + .04, H - .6)], MOSAIC, q, 40, uv=.5, at=(0, 0, z))
    if s < 3: lathe(m, [(R + .9, H - .02), (R + .9, H + .2), (R * .36, H + 2.6)], TILE, q, 40, at=(0, 0, z)); drum(m, R * .36, H + 2.3, H + 4.0, q, 8, (0, z), ww=.6, wh=.7, band=False, seg=22); cupola(m, R * .35, 2.5, q, (0, H + 4.0, z), top=.9)
    else: drum(m, R * .93, H, H + 3.4, q, 16, (0, z), ww=.95, wh=1.5, seg=40); cupola(m, R * .92, 8.0, q, (0, H + 3.4, z), ribs=16, n=40, swell=.04)
    iwan(m, 0, .5, z + R + .3, 3.4, 3.2, 1.9, q, MARBLE)
    if s > 1:                                                                  # a walk with columns all around, under a roof of tiles
        r, N = 11.9, 20
        for i in range(N):
            a = (i + .5) * 2 * pi / N; b = 2 * r * np.tan(pi / N)
            if abs(np.sin(a / 2)) < .16: continue
            arcade(m, b, .5, 2.9, 4.6, 1, .45, q if q < 3 else 3, WHITE if False else ASHLAR, at=(r * np.sin(a), 0, z + r * np.cos(a)), turn=a, pier=.5, ring=q == 0)
        part = (.17 * pi, 1.83 * pi); lathe(m, [(r + .7, 4.42), (r + .7, 4.66), (R - .05, 6.2)], TILE, q, 40, at=(0, 0, z), part=part); q < 3 and lathe(m, [(r + .68, 4.42), (R, 5.4)], PLANK, q, 40, 0, .4, at=(0, 0, z), part=part)
    for e in (1, -1):                                                          # the court in front, with its desks
        x = e * 11.4; arcade(m, 9.4, .5, 2.9, 4.6, 3, .5, q, at=(x - e * 2.4, 0, 11.6), turn=-e * pi / 2, cols=True, back=q < 2, pier=.6); body(m, .5, 9.4, 5.6, ASHLAR, y0=.5, at=(x + e * 2.6, 11.6)); lean(m, 9.6, 5.0, 4.65, 1.25, q, (x + e * 2.8, 0, 11.6), -e * pi / 2, .5); [desk(m, x + e * .2, b, .5, q, -e * pi / 2) for b in (8.6, 11.6, 14.6)]
        if q < 3: [win(m, x + e * 2.86, 2.9, b, .9, 1.6, q, e * pi / 2, MARBLE, arch=.5) for b in (8.6, 11.6, 14.6)]
    pool(m, 0, 11.2, 4.4, 4.4, q, .5); fountain(m, 0, 11.2, q, .7, .5, False); q < 2 and [desk(m, e * 5.6, b, .5, q, e * pi / 2) for e in (1, -1) for b in (9.4, 13)]
    if s == 3:
        for e in (1, -1):
            x, y = e * 13.6, 3.6; w = 5.0; body(m, w, w, 14.0, ASHLAR, y0=.5, at=(x, y - 1), lid=SAND); cornice(m, w, w, 9.6, q, (x, y - 1), .14, .26); cornice(m, w, w, 13.8, q, (x, y - 1)); frieze(m, w, w, 12.7, .7, q, (x, y - 1)); crown(m, w, w, 13.95, q, (x, y - 1), 1.1)
            for t, dx, dz in ((0, 0, w / 2), (pi / 2, w / 2, 0), (-pi / 2, -w / 2, 0), (pi, 0, -w / 2)): win(m, x + dx, 6.9, y - 1 + dz, 1.3, 2.8, q, t, MARBLE, arch=.75, t=.14); win(m, x + dx, 11.1, y - 1 + dz, 1.0, 1.3, q, t, MARBLE, arch=.5)
            drum(m, 1.7, 14, 15.7, q, 8, (x, y - 1), ww=.45, wh=.6, band=False, seg=16); cupola(m, 1.65, 1.9, q, (x, 15.7, y - 1), n=18, top=1.2)

def rings(m, x, y, z, r, q):
    """The sphere of brass rings that shows how the sky turns."""
    n = [34, 22, 14, 8][q]; t = np.linspace(0, 2 * pi, n + 1); w = .10 if q < 2 else .16; c = V(x, y, z)
    def ring(R, a, b, th=1.0): P = np.stack([R * np.cos(t), 0 * t, R * np.sin(t)], 1); ca, sa, cb, sb = np.cos(a), np.sin(a), np.cos(b), np.sin(b); P = P @ np.array([[1, 0, 0], [0, ca, sa], [0, -sa, ca]]) @ np.array([[cb, sb, 0], [-sb, cb, 0], [0, 0, 1]]); m.tube(P + c, w * th, 5 if q < 2 else 3, BRASS, cap=False)
    ring(r, 0, 0, 1.3); ring(r * .985, pi / 2, 0, 1.2); ring(r * .97, pi / 2, .6)
    if q < 3: ring(r * .955, .41, .2, 1.1); ring(r * .94, 1.1, .9, .8); [ring(r * .93 * np.cos(e), 0, .41, .7) for e in (.0,)]; m.tube([c + V(-.42, -.95, 0) * r * 1.12, c + V(.42, .95, 0) * r * 1.12], .07, 5, BRASS); dome(m, r * .2, r * .2, BRASS, q, (x, y, z), 14, 0, 0); dome(m, r * .2, -r * .2, BRASS, q, (x, y, z), 14, 0, 0)
    for a in np.arange(4) * pi / 2 + pi / 4: m.tube([(x + r * .75 * np.sin(a), y - r * 1.35, z + r * .75 * np.cos(a)), (x + r * 1.06 * np.sin(a), y - r * .7, z + r * 1.06 * np.cos(a)), (x + r * 1.0 * np.sin(a), y, z + r * 1.0 * np.cos(a))], .11, 5 if q < 2 else 3, BRASS, cap=False)
def sky(m, q, s):
    slab(m, 28, 28, .5, ASHLAR, q=q, lip=.12); X, Z = -5.8, -4.8; r = 5.4; H = 15.5; stairs(m, X, 14, 5, .5, q, MARBLE)
    lathe(m, [(r + 2.4, .4), (r + 2.4, 2.4), (.05, 2.4)], ASHLAR, min(q, 1) if q < 3 else q, 8, at=(X, 0, Z), flat=True, turn=pi / 8, uv=.3); Q = 0 if q < 3 else q
    lathe(m, [(r, 2.3), (r - .5, H)], ASHLAR, 0 if q < 3 else 0, 8, at=(X, 0, Z), flat=True, turn=pi / 8, uv=.3); A = np.arange(8) * pi / 4; ap = np.cos(pi / 8)
    for y, o, h in ((5.6, .25, .3), (10.6, .22, .3), (H - .3, .7, .5)): q < 3 and lathe(m, [(r - .3, y - h), (r + o - .1, y - h * .4), (r + o - .1, y + h * .4), (r - .6, y + h * .5)], MARBLE, 0, 8, at=(X, 0, Z), flat=True, turn=pi / 8)
    q < 3 and lathe(m, [(r - .33, H - 1.75), (r - .36, H - .8)], MOSAIC, 0, 8, uv=.5, at=(X, 0, Z), flat=True, turn=pi / 8); lathe(m, [(r + .5, H + .1), (.03, H + .1)], MARBLE, 0, 8, at=(X, 0, Z), flat=True, turn=pi / 8)
    for i, a in enumerate(A):
        S, C = np.sin(a), np.cos(a); R = lambda y: (r - .5 * (y - 2.3) / (H - 2.3)) * ap + .01
        if i: win(m, X + S * R(4), 3.9, Z + C * R(4), .9, 1.5, q, a, MARBLE, arch=.5)
        win(m, X + S * R(8), 8.0, Z + C * R(8), 1.2, 2.6, q, a, MARBLE, arch=.7, t=.14); win(m, X + S * R(12.3), 12.2, Z + C * R(12.3), .9, 1.5, q, a, MARBLE, arch=.5)
        b = a + pi / 8; c = a + 3 * pi / 8; rr = r + .45; rail(m, (X + rr * np.sin(b), Z + rr * np.cos(b)), (X + rr * np.sin(c), Z + rr * np.cos(c)), H + .1, q)
        if q < 2: m.box((X + rr * np.sin(b), H + .75, Z + rr * np.cos(b)), (.42, 1.3, .42), MARBLE, (0, b, 0)); rr2 = r + 2.1; rail(m, (X + rr2 * np.sin(b), Z + rr2 * np.cos(b)), (X + rr2 * np.sin(c), Z + rr2 * np.cos(c)), 2.4, q + (i == 0) * 3 if q + (i == 0) * 3 < 3 else 3)
    k = Mesh(); stairs(k, 0, 0, 3.0, 1.9, q, MARBLE); put(m, k, X, .5, Z + (r + 2.4) * ap); iwan(m, X, 2.4, Z + r * ap + .12, 1.9, 2.0, 1.1, q, MARBLE)
    if s < 3: kiosk(m, X, H + .1, Z, 1.25, q, 8, 3.0)
    else: lathe(m, [(3.4, H + .1), (3.4, H + .75), (2.9, H + .95), (.02, H + .95)], MARBLE, q, 24, at=(X, 0, Z)); rings(m, X, H + 5.0, Z, 3.0, q); q < 2 and lathe(m, [(3.43, H + .2), (3.43, H + .6)], MOSAIC, q, 24, uv=.5, at=(X, 0, Z))
    if s == 1: pool(m, 7.6, 4, 7, 7, q, .5); fountain(m, 7.6, 4, q, 1.0, .5, False); [lamp(m, 7.6 + e * 5, 10, q, .5) for e in (1, -1)]
    else:                                                                    # the great stone quadrant: a stair that points to the north star between two arcs with marks
        gx, z0, z1, h = 8.4, 11.0, -9.0, 11.0; n = [44, 22, 8, 1][q]
        for e in (1, -1): quad(m, (gx + e * 1.0, .4, z0), (gx + e * 1.0, .4, z1), (gx + e * 1.0, h, z1), (gx + e * 1.0, .9, z0), ASHLAR, 0, [[.7, .7], [1, 1]]); e_ = e * 1.0; q < 3 and m.tube([(gx + e * .86, 1.15, z0), (gx + e * .86, h + .28, z1)], .17, 4, MARBLE)
        quad(m, (gx - 1, .4, z0), (gx + 1, .4, z0), (gx + 1, .9, z0), (gx - 1, .9, z0), ASHLAR); quad(m, (gx - 1, .4, z1), (gx + 1, .4, z1), (gx + 1, h, z1), (gx - 1, h, z1), ASHLAR)
        if q < 3: [m.box((gx, lerp(.9, h, (i + .5) / n) - .45, lerp(z0, z1, (i + .5) / n)), (1.5, 1.05, abs(z1 - z0) / n), MARBLE, skip='YZ') for i in range(n)]
        else: quad(m, (gx - 1, .9, z0), (gx + 1, .9, z0), (gx + 1, h, z1), (gx - 1, h, z1), MARBLE)
        cy, cz, ro = 6.4, 1.6, 4.4; t = np.linspace(0, pi / 2, [15, 9, 5, 3][q])                          # two quarters of a ring, one on either side
        for e in (1, -1):
            P = lambda R, zz: [(gx + e * (1.0 + (R - .0) * np.sin(a)) if True else 0, cy - R * np.cos(a) + (0), zz) for a in t]
            for zz, ao in ((cz + 1.1, 1), (cz - 1.1, .9)): sheet(m, [P(ro, zz), P(ro - .75, zz)], [[(a * 2, 0) for a in t], [(a * 2, .3) for a in t]], ASHLAR, 0, ao)
            sheet(m, [P(ro - .75, cz + 1.1), P(ro - .75, cz - 1.1)], [[(a * 2, 0) for a in t], [(a * 2, .7) for a in t]], MARBLE); sheet(m, [P(ro, cz + 1.1), P(ro, cz - 1.1)], [[(a * 2, 0) for a in t], [(a * 2, .7) for a in t]], ASHLAR, 0, .6)
            if q == 0: [m.box((gx + e * (1.0 + (ro - .79) * np.sin(a)), cy - (ro - .79) * np.cos(a), cz + .75), (.06, .10, .5 if i % 3 else .95), BRASS, (0, 0, e * a)) for i, a in enumerate(np.linspace(.06, pi / 2 - .04, 19))]
            m.box((gx + e * (1 + ro - .37), (cy + .5) / 2 + .2, cz), (.9, cy + .1, 2.0), ASHLAR, skip='Y'); q < 3 and m.box((gx + e * (1 + ro - .37), cy + .38, cz), (1.2, .3, 2.4), MARBLE); q < 2 and m.box((gx + e * 2.7, 1.3, cz), (.8, 2.0, 1.6), ASHLAR, skip='Y')
        kiosk(m, gx, h - .12, z1 + 1.0, .55, q, 6, 2.0) if q < 3 else None
    if s == 3: [lamp(m, x, z, q, .5) for x, z in ((-12.6, 12.6), (12.6, 12.6), (2.2, 12.6))]

def water(m, q, s):
    slab(m, 15.6, 13.6, .4, ASHLAR, (-24.2, 0), q=q, lip=.1); X = -24.2                                   # the fountain house
    body(m, 14, 5.2, 6.4, ASHLAR, y0=.4, at=(X, -3.6)); arcade(m, 14, .4, 3.4, 6.2, 3, .8, q, at=(X, 0, 2.6), cols=True, pier=1.1); [arcade(m, 3.6, .4, 3.4, 6.2, 1, .7, q, at=(X + e * 7, 0, .8), turn=e * pi / 2, pier=1.1) for e in (1, -1)]; frieze(m, 14, 11.2, 5.55, .5, q, (X, -.8 - 2.2 + 0)) if False else None
    q < 3 and quad(m, (X - 7, 5.5, 2.64), (X + 7, 5.5, 2.64), (X + 7, 6.05, 2.64), (X - 7, 6.05, 2.64), MOSAIC, 0, 1, .5); cornice(m, 14, 8.8, 6.3, q, (X, -1.8)); roofed(m, 14, 8.8, 6.45, 2.7, q, (X, -1.8), .8); q < 3 and quad(m, (X - 6.5, .5, -.96), (X + 6.5, .5, -.96), (X + 6.5, 5.4, -.96), (X - 6.5, 5.4, -.96), MOSAIC, 0, .7, .4)
    for x in (-4.4, 0, 4.4): pool(m, X + x, .2, 3.0, 1.4, q, .4, .8, tiles=False); q < 2 and [m.box((X + x, 2.3, -.85), (1.1, 1.5, .16), MARBLE), m.tube([(X + x, 2.2, -.8), (X + x, 2.15, -.35)], .08, 5, BRASS), m.tube([(X + x, 2.12, -.36), (X + x, 1.7, -.02), (X + x, 1.05, .10)], .07, 4, GLASS, coat=WATER, cap=False)]
    pool(m, X, 4.9, 11, 1.9, q, .4, .5); q < 2 and [jar(m, X + x, 6.5, 1.1, q, BRICK, 0, .4) for x in (-6.8, -5.9, 6.6)]
    if s == 1: body(m, 3.4, 3.4, 9.0, ASHLAR, y0=-2, at=(-15.2, -2.2)); cornice(m, 3.4, 3.4, 9.0, q, (-15.2, -2.2)); roofed(m, 3.4, 3.4, 9.1, 1.7, q, (-15.2, -2.2), .5); win(m, -15.2, 6.4, -.5, .9, 1.4, q, 0, MARBLE, arch=.5); door(m, -15.2, 0, -.5, 1.2, 1.9, q, arch=.5, frame=MARBLE); return
    n = 4 if s == 2 else 8; b = 5.7; x0 = -15.4; L = n * b; c = x0 + L / 2; z = -1.6; y1, y2 = 8.4, 13.0; m.box((c, -1.2, z), (L, 2.6, 4.4), RUBBLE, uv=.3, skip='Y')
    k = Mesh(); arcade(k, L, .05, 4.6, y1, n, 3.4, q, back=True, pier=1.5); arcade(k, L, y1 + .3, 10.7, y2, n * 2, 2.4, q, at=(0, 0, -.5), back=True, pier=.95); m.box((c, y1 + .15, z), (L + .3, .36, 3.9), MARBLE); put(m, k, c, 0, z + 1.7)
    if q < 2: [m.box((x0 + i * b, 1.2, z + e * 1.95), (1.1, 2.5, .6), ASHLAR, skip='Y') for i in range(1, n) for e in (1, -1)]; [quad(m, (x0 + i * b - .55, 2.45, z + e * 2.25), (x0 + i * b + .55, 2.45, z + e * 2.25), (x0 + i * b + .5, 3.2, z + e * 1.72), (x0 + i * b - .5, 3.2, z + e * 1.72), ASHLAR) for i in range(1, n) for e in (1, -1)]
    m.box((c, y2 + .1, z), (L + .3, .3, 2.9), MARBLE); [m.box((c, y2 + .6, z + e * 1.1), (L, .8, .4), ASHLAR) for e in (1, -1)]; flat(m, c, z, L, 1.8, y2 + .72, GLASS, WATER)
    for x, w in ((x0 - .9, 3.8), (x0 + L + .7, 2.4)):                          # a tower at each end; from the first the water falls down to the house
        body(m, w, 4.6, y2 + 1.6, ASHLAR, y0=-2.4, lean=.12, at=(x, z)); cornice(m, w, 4.6, y2 + 1.6, q, (x, z), .12); roofed(m, w - .2, 4.4, y2 + 1.7, 1.9, q, (x, z), .55); [win(m, x, y, z + 2.24, .9, 1.4, q, 0, MARBLE, arch=.5) for y in (6.2, 11.4)]; door(m, x, 0, z + 2.3, 1.2, 1.9, q, arch=.5, frame=MARBLE); q < 3 and frieze(m, w - .16, 4.44, y2 + .55, .6, q, (x, z))
    if q < 3: xx = x0 - 2.65; quad(m, (xx - .03, 6.8, z - .5), (xx - .03, 6.8, z + .5), (xx - .03, y2 + .3, z + .5), (xx - .03, y2 + .3, z - .5), GLASS, WATER) if False else None

def dial(m, x, y, z, r, q):
    """Twelve marks, twelve small doors and a hand of brass."""
    k = Mesh(); a = np.linspace(0, 2 * pi, [33, 21, 13, 9][q])[::-1][:-1] if False else np.linspace(0, 2 * pi, [33, 21, 13, 9][q])[:-1]; disc = lambda R, zz, mat, coat=0, uv=.4: k.poly([(R * np.cos(e), R * np.sin(e), zz) for e in a], mat, uv, coat, 1, V(0, 0, 1)); disc(r + .35, .06, MARBLE); disc(r, .10, MOSAIC); q < 3 and disc(r * .70, .14, WHITE); q < 2 and disc(r * .26, .20, BRASS); q < 3 and k.tube([((r + .33) * np.cos(e), (r + .33) * np.sin(e), .08) for e in np.append(a, 2 * pi)], .15, 5, BRASS, cap=False)
    if q < 2:
        for i in range(12): e = i * pi / 6; j = Mesh(); door(j, 0, r * .74, .10, .34, .34, 1, coat=OWN if i % 3 == 0 else BLUE, frame=BRASS, arch=.16, t=.05); k.join(j, (0, 0, 0), (0, 0, e)); k.box((r * .60 * np.sin(e), r * .60 * np.cos(e), .16), (.10, .30, .05), BRASS, (0, 0, -e))
        for e, L, w in ((-.95, r * .42, .16), (.62, r * .56, .10)): k.box((np.sin(e) * L / 2, np.cos(e) * L / 2, .24 + w * .2), (w, L, .05), IRON, (0, 0, -e))
    put(m, k, x, y, z)
def clock(m, q, s):
    slab(m, 20, 20, .4, ASHLAR, q=q, lip=.12); W = 8.4; z = -2.4; H = (12.6, 19.4, 19.4)[s - 1]; body(m, W + 3.4, W + 3.4, 3.6, ASHLAR, y0=.4, at=(0, z), lid=MARBLE); cornice(m, W + 3.4, W + 3.4, 3.5, q, (0, z)); rl = W / 2 + 1.55
    for a, b in (((-rl, z - rl), (rl, z - rl)), ((-rl, z - rl), (-rl, z + rl)), ((rl, z - rl), (rl, z + rl)), ((-rl, z + rl), (-1.9, z + rl)), ((1.9, z + rl), (rl, z + rl))): rail(m, a, b, 3.65, q)
    body(m, W, W, H, ASHLAR, y0=3.5, lean=.25, at=(0, z), lid=MARBLE); w = W - .4; f = z + W / 2; q < 3 and [m.box((e * (W / 2 - .3), (H + 3.6) / 2, z + g * (W / 2 - .3)), (.95, H - 3.8, .95), MARBLE, skip='yY') for e in (1, -1) for g in (1, -1)]
    for y in ((8.0, H - .2) if s == 1 else (8.0, 12.4, H - .2)): cornice(m, W - .2, W - .2, y, q, (0, z), .24, .32)
    frieze(m, W - .3, W - .3, H - 1.35, .8, q, (0, z)); k = Mesh(); stairs(k, 0, 0, 3.4, 3.2, q, MARBLE, tread=.27); [cheek(k, e * 1.95, 0, .45, 3.2, .27 * 15, ASHLAR) for e in (1, -1)]; put(m, k, 0, .4, z + W / 2 + 1.7); iwan(m, 0, 3.6, f, 1.9, 2.2, 1.1, q, MARBLE)
    for t, dx, dz in ((pi / 2, 1, 0), (-pi / 2, -1, 0), (pi, 0, -1), (0, 0, 1)): o = W / 2 - .12; (t or s < 2) and [win(m, dx * o + (e if dz else 0), 10.2, z + dz * o + (e if dx else 0), 1.0, 2.2, q, t, MARBLE, arch=.55) for e in (-1.7, 1.7)]; t and [win(m, dx * (o + .04) + (e if dz else 0), 5.8, z + dz * (o + .04) + (e if dx else 0), 1.0, 1.8, q, t, MARBLE, arch=.55) for e in (-1.7, 1.7)]; s > 1 and [win(m, dx * (o - .06) + (e if dz else 0), 15.2 if t else 14.0, z + dz * (o - .06) + (e if dx else 0), 1.0, 2.4, q, t, MARBLE, arch=.55) for e in (-1.7, 1.7) if t]
    for e in (1, -1): pool(m, e * 7.4, 6.6, 3.2, 3.6, q, .4, .55)                                        # copper bowls hand the water down to the basins
    for e in (1, -1):
        if q < 3: [lathe(m, [(.08, y - .32 * u), (.5 * u, y - .16 * u), (.66 * u, y + .12), (.6 * u, y + .10)], BRASS, q, 16, CLAY, at=(e * x, 0, zz)) or lathe(m, [(.6 * u, y + .06), (.01, y + .06)], GLASS, 2, 16, WATER, at=(e * x, 0, zz)) for x, y, zz, u in ((4.9, 5.0, 4.4, 1.1), (6.0, 3.6, 5.2, 1.3), (7.2, 2.2, 6.2, 1.5))]; [post(m, e * x, zz, .4, y - .3, .14, q, MARBLE) for x, y, zz in ((6.0, 3.6, 5.2), (7.2, 2.2, 6.2))]; m.box((e * 4.9, 4.2, 4.2), (.7, 1.1, .9), MARBLE)
    if s == 1: roofed(m, W - .4, W - .4, H + .1, 4.6, q, (0, z), .9); spire(m, 0, H + 4.6, z, 1.1, q); return
    dial(m, 0, 15.6, f - .16, 2.55, q); dial(m, 0, 10.2, f - .02, 1.35, q) if False else [win(m, e, 10.2, f - .1, 1.0, 2.2, q, 0, MARBLE, arch=.55) for e in (-1.7, 1.7)]
    if s == 2: crown(m, W - .1, W - .1, H - .02, q, (0, z), 1.2); roofed(m, W - 1.6, W - 1.6, H + .5, 4.4, q, (0, z), .3); spire(m, 0, H + 4.8, z, 1.1, q); return
    q < 3 and m.box((0, H + .2, z), (W + 1.7, .4, W + 1.7), MARBLE); rr = W / 2 + .7; [rail(m, a, b, H + .4, q) for a, b in (((-rr, z - rr), (rr, z - rr)), ((-rr, z + rr), (rr, z + rr)), ((-rr, z - rr), (-rr, z + rr)), ((rr, z - rr), (rr, z + rr)))]      # the gallery
    q < 2 and [m.box((e * (W / 2 + .35) if a else e * t, H - .25, z + (e * t if a else 0) + (0 if a else 0) + (0 if a else 0) * t) if a else (t, H - .25, z + e * (W / 2 + .35)), (.7, .5, .3) if a else (.3, .5, .7), BEAM) for a in (0, 1) for e in (1, -1) for t in np.linspace(-3.4, 3.4, 6)]
    w = 5.6; [arcade(m, w, H + .4, H + 3.0, H + 5.2, 2, .8, q, at=(np.sin(t) * w / 2, 0, z + np.cos(t) * w / 2), turn=t, pier=.65, cols=True) for t in np.arange(4) * pi / 2]; q < 3 and m.box((0, H + 1.9, z), (2.6, 3.2, 2.6), ASHLAR, ao=.5); q < 3 and dome(m, .9, 1.4, BRASS, q, (0, H + 3.5, z), 16, 0, .4)
    cornice(m, w, w, H + 5.3, q, (0, z), .4, .4); frieze(m, w, w, H + 4.6, .5, q, (0, z)); y = H + 5.5; t = np.linspace(0, 1, [8, 5, 3, 2][q]); [quad(m, *[V(np.cos(c) * p[0] + np.sin(c) * p[2], p[1], z - np.sin(c) * p[0] + np.cos(c) * p[2]) for p in (V(-A, u, A), V(A, u, A), V(B, v, B), V(-B, v, B))], TILE, TURQ if i % 2 and False else 0) for c in np.arange(4) * pi / 2 for i, (A, u, B, v) in enumerate(zip(3.5 * (1 - t[:-1]) ** 1.35 + .05, y + 5.4 * t[:-1], 3.5 * (1 - t[1:]) ** 1.35 + .05, y + 5.4 * t[1:]))]
    spire(m, 0, y + 5.35, z, .85, q); [(lathe(m, [(.62, H + .4), (.62, H + 2.0), (.8, H + 2.1), (.02, H + 3.9)], ASHLAR if False else MARBLE, q, 8, at=(e * 4.3, 0, z + g * 4.3), flat=True), spire(m, e * 4.3, H + 3.8, z + g * 4.3, .4, q)) for e in (1, -1) for g in (1, -1) if q < 3]

def vault(m, x0, x1, q, skylights=True):
    """A stretch of the covered lane: shops on both sides behind arches, a high roof of tiles, and light from above."""
    L = x1 - x0; c = (x0 + x1) / 2; n = max(1, round(L / 5.2)); b = L / n; HW = 5.0; y = 7.4
    for e in (1, -1):
        t = 0 if e > 0 else pi; body(m, L, .4, y, ASHLAR, y0=.3, at=(c, e * (HW - .2)), foot=.5) if q > 2 else None
        arcade(m, L, .3, 2.7, 5.0, n, 3.6, q, WHITE, at=(c, 0, e * 9.2), turn=t, pier=1.0, dark=True); q < 3 and quad(m, (x0, 4.45, e * 9.24), (x1, 4.45, e * 9.24), (x1, 4.9, e * 9.24), (x0, 4.9, e * 9.24), MOSAIC, 0, 1, .5); lean(m, L, 4.0, 5.15, 1.1, q, (c, 0, e * 5.2), t, .55)
        body(m, L, .5, y + .1, WHITE, y0=5.4, at=(c, e * HW)); q < 3 and [win(m, x0 + (i + .5) * b, 6.75, e * (HW + .25), 1.5, .5, q, t, MARBLE, arch=.4) for i in range(n)]
        cl = (OWN, OCHRE, BLUE, RED, SNOW, TURQ); [awning(m, x0 + (i + .5) * b, 3.0, e * 9.3, b * .74, 1.9, q, cl[(i * (2 if e > 0 else 3) + (0 if e > 0 else 1)) % 6], t) for i in range(n)]
        if q < 2:
            for i in range(n):
                X = x0 + (i + .5) * b; Z = e * 10.0; m.box((X, .65, Z), (b * .55, .7, .8), PLANK); j = i + (3 if e < 0 else 0)
                if j % 3 == 0: [dome(m, .24, .26, CLOTH, 3, (X + o, 1.0, Z + .05), 6, (OCHRE, RED, LEMON)[u % 3], .05) for u, o in enumerate(np.linspace(-b * .2, b * .2, 5))]
                elif j % 3 == 1: [m.box((X + o, 1.12, Z), (.5, .24, .55), CLOTH, coat=(BLUE, RED, INDIGO, PINK)[u]) for u, o in enumerate(np.linspace(-b * .2, b * .2, 4))]
                else: [jar(m, X + o, Z, .75, q + 1, BRICK if u % 2 else WHITE, 0 if u % 2 else TURQ, 1.0) for u, o in enumerate(np.linspace(-b * .2, b * .2, 4))]
    a = np.linspace(-1, 1, [9, 7, 5, 3][q]); P = [(u * (HW + .7), y + 3.5 * (1 - abs(u) ** 2.1)) for u in a]; sheet(m, [[(x, h, z) for z, h in P] for x in (x0, x1)], [[(x * .3, z * .36) for z, h in P] for x in (x0, x1)], TILE); q < 3 and sheet(m, [[(x, h - .25, z * .97) for z, h in P] for x in (x0, x1)], [[(x * .3, z * .3) for z, h in P] for x in (x0, x1)], PLANK, 0, .45)
    q < 3 and m.tube([(x0, y + 3.55, 0), (x1, y + 3.55, 0)], .2, 6, TILE)
    if skylights and q < 3: [(m.box((x0 + (i + .5) * b, y + 3.5, 0), (2.0, 1.1, 1.7), WHITE, skip='Y'), saddle(m, q, 1.7, 2.0, y + 4.05, .7, TILE, over=.3, end=.3, wallmat=WHITE, at=(x0 + (i + .5) * b, 0), turn=pi / 2), [win(m, x0 + (i + .5) * b, y + 3.65, e * .85, 1.2, .4, q, 0 if e > 0 else pi, MARBLE) for e in (1, -1)]) for i in range(n)]
def gate(m, x, e, q):
    """The gate at an end of the lane: a great arch in a wall with merlons."""
    k = Mesh(); arcade(k, 11.6, .3, 4.6, 11.2, 1, 1.8, q, pier=5.2, back=q < 3); quad(k, (-3.2, .3, -1.84), (3.2, .3, -1.84), (3.2, 8.2, -1.84), (-3.2, 8.2, -1.84), PLANK, BLACK, .3) if q == 3 else None; q < 3 and [quad(k, (g * 4.6 - .8, 1.2, .04), (g * 4.6 + .8, 1.2, .04), (g * 4.6 + .8, 8.6, .04), (g * 4.6 - .8, 8.6, .04), MOSAIC, 0, 1, .45) for g in (1, -1)]; frieze(k, 11.6, 1.8, 9.7, .8, q, (0, -.9)); cornice(k, 11.6, 1.8, 11.1, q, (0, -.9), .25, .4); crown(k, 11.7, 1.9, 11.3, q, (0, -.9), 1.2); [lathe(k, [(.95, .3), (.95, 11.4), (1.15, 11.6), (1.15, 11.9), (.05, 13.6)], ASHLAR, q, 8, at=(g * 6.2, 0, -.9), flat=True) for g in (1, -1)]; put(m, k, x, 0, 0, e * pi / 2)
def bazaar(m, q, s):
    slab(m, 56, 19.6, .3, ASHLAR, q=q, lip=.1); r = 7.2
    vault(m, -26.2, -r, q); gate(m, -26.0, -1, q)
    if s == 1: gate(m, -r - .2, 1, q); [pool(m, x, 0, 6, 5, q, .3) for x in (2, 17)]; fountain(m, 2, 0, q, .9, .3, False); fountain(m, 17, 0, q, .9, .3, False); [lamp(m, x, e * 7, q, .3) for x in (-3, 9.5, 24) for e in (1, -1)]; return
    w = 2 * r; body(m, w, w + 4.4, 9.0, ASHLAR, y0=.3, lid=SAND); cornice(m, w, w + 4.4, 8.8, q); frieze(m, w, w + 4.4, 7.6, .75, q); crown(m, w + .1, w + 4.5, 8.95, q, (0, 0), 1.3)       # the dome in the middle, and its two great doors
    for e in (1, -1): t = 0 if e > 0 else pi; iwan(m, 0, .3, e * (r + 2.35), 4.2, 3.6, 2.3, q, MARBLE); [win(m, g * 5.0, 3.6, e * (r + 2.2), 1.1, 2.4, q, t, MARBLE, arch=.65) for g in (1, -1)]
    drum(m, 6.3, 9.0, 12.4, q, 16, ww=.85, wh=1.5, seg=36); cupola(m, 6.2, 6.0, q, (0, 12.4, 0), ribs=12, n=36); [(lathe(m, [(1.1, 8.9), (1.1, 10.8), (1.3, 10.9), (1.25, 11.1)], ASHLAR, q, 8, at=(e * 5.6, 0, g * 7.8), flat=True), cupola(m, 1.15, 1.3, q, (e * 5.6, 11.1, g * 7.8), n=14, top=.8)) for e in (1, -1) for g in (1, -1)]
    if s == 2: gate(m, r + 1.6, 1, q); pool(m, 18, 0, 8, 6, q, .3); fountain(m, 18, 0, q, 1.0, .3, False); [lamp(m, 25, e * 7, q, .3) for e in (1, -1)]; return
    vault(m, r, 26.2, q); gate(m, 26.0, 1, q)

def hall(m, q, s):
    slab(m, 46, 46, .3, ASHLAR, q=q, lip=.12, uv=.25); q < 3 and flat(m, 0, 13.6, 6.2, 17, .34, MOSAIC, 0, .95, .22) if False else None
    pool(m, 0, 13.6, 4.6, 14, q, .3); [pool(m, e * 14, 13.6, 8, 5.2, q, .3) for e in (1, -1)]; [fountain(m, e * 14, 13.6, q, 1.05, .3, False) for e in (1, -1)]
    [lamp(m, e * 5.0, z, q, .3) for e in (1, -1) for z in (7.6, 13.6, 19.6)]; q < 2 and [m.box((e * 7.4, .75, z), (.6, .14, 2.4), MARBLE) or m.box((e * 7.4, .5, z), (.45, .5, 1.6), ASHLAR, skip='Y') for e in (1, -1) for z in (10.6, 16.6)]
    z = -8.2
    if s == 1: lathe(m, [(7.0, .2), (7.0, .75), (6.4, .78), (6.4, 1.2), (.05, 1.2)], MARBLE, q, 28, at=(0, 0, z)); kiosk(m, 0, 1.2, z, 2.1, q, 10, 5.4); [arcade(m, 14, .3, 3.0, 5.0, 4, .6, q, at=(e * 14.5, 0, z - 9), back=q < 3, cols=True) for e in (1, -1)]; q < 3 and [m.box((e * 14.5, 5.1, z - 9.3), (14.4, .3, 1.1), MARBLE) for e in (1, -1)]; [pool(m, e * 14, z, 8, 5.2, q, .3) for e in (1, -1)]; return
    W, H = 25, 11.6; body(m, W + 2.6, W + 2.6, 1.5, MARBLE, y0=.2, at=(0, z), lid=MARBLE); k = Mesh(); stairs(k, 0, 0, 13, 1.2, q, MARBLE, tread=.42); put(m, k, 0, .3, z + W / 2 + 1.3); body(m, W, W, H, ASHLAR, y0=1.4, at=(0, z), lid=SAND); cornice(m, W, W, H - .2, q, (0, z), .4, .5); frieze(m, W, W, H - 1.75, 1.0, q, (0, z)); crown(m, W + .2, W + .2, H, q, (0, z), 1.45, size=.75)
    for t in np.arange(4) * pi / 2:
        S, C = np.sin(t), np.cos(t); X = lambda a, o: (S * o + C * a, z + C * o - S * a); T = W / 2 + .02
        for a in (-10.4, -7.4, 7.4, 10.4): x, y = X(a, T); win(m, x, 4.6, y, 1.35, 3.0, q, t, MARBLE, arch=.8, t=.16); win(m, x, 8.5, y, 1.0, .9, q, t, MARBLE, arch=.5)
        if q < 2: [m.box((*X(a, T)[:1], 5.7, X(a, T)[1]), (.6, 8.2, .3), MARBLE, (0, t, 0), skip='yY') for a in (-12.1, -8.9, -5.9, 5.9, 8.9, 12.1)]
        if t: x, y = X(0, T); iwan(m, x, 1.5, y, 4.6, 4.0, 2.4, q, MARBLE) if t == pi and False else [win(m, *(lambda p: (p[0], 4.9, p[1]))(X(a, T)), 1.7, 3.8, q, t, MARBLE, arch=1.0, t=.18) for a in (-3.6, 0, 3.6)]
    k = Mesh(); arcade(k, 12.4, 1.5, 6.4, 11.0, 3, 3.0, q, pier=1.1, cols=True); [quad(k, (e * 6.2, 1.5, 0), (e * 6.2, 1.5, -3), (e * 6.2, 11, -3), (e * 6.2, 11, 0), ASHLAR) for e in (1, -1)]; q < 3 and quad(k, (-6.2, 9.4, .05), (6.2, 9.4, .05), (6.2, 10.5, .05), (-6.2, 10.5, .05), MOSAIC, 0, 1, .5); cornice(k, 12.4, 3, 11.2, q, (0, -1.5), .35, .45); crown(k, 12.5, 3.1, 11.4, q, (0, -1.5), 1.35, size=.7); q < 3 and quad(k, (-6.1, 1.5, -2.9), (6.1, 1.5, -2.9), (6.1, 9, -2.9), (-6.1, 9, -2.9), ASHLAR, 0, .5); [door(k, a, 1.5, -2.86, 2.2, 3.4, q, coat=OWN, frame=MARBLE, arch=1.0, t=.25) for a in (-4.1, 0, 4.1)]; put(m, k, 0, 0, z + W / 2 + 3.0)
    lathe(m, [(11.4, H - .1), (11.4, H + 1.6), (10.2, H + 1.7)], ASHLAR, 0 if q < 3 else 3, 8, at=(0, 0, z), flat=True, turn=pi / 8); drum(m, 9.7, H + 1.6, H + 6.0, q, 24, (0, z), ww=1.0, wh=2.1, seg=48); cupola(m, 9.6, 10.0, q, (0, H + 6.0, z), ribs=24, n=48, swell=.045, top=.8)
    q < 3 and [(lathe(m, [(1.5, H), (1.5, H + 2.2), (1.8, H + 2.35), (1.7, H + 2.6)], ASHLAR, q, 8, at=(e * 10.3, 0, z + g * 10.3), flat=True), cupola(m, 1.6, 1.8, q, (e * 10.3, H + 2.6, z + g * 10.3), n=16, top=1.0)) for e in (1, -1) for g in (1, -1) if s == 2]
    if s == 3:
        for e in (1, -1):
            for g in (1, -1):
                x, y, w = e * 15.2, z + g * 12.4, 3.4; y = max(-21.0, y); body(m, w, w, 17.4, ASHLAR, y0=.2, lean=.10, at=(x, y), lid=MARBLE); [cornice(m, w - .1, w - .1, h, q, (x, y), .18, .3) for h in (6.0, 12.0, 17.3)]; frieze(m, w - .18, w - .18, 15.7, .9, q, (x, y)); crown(m, w, w, 17.4, q, (x, y), 1.0, size=.5)
                for t in np.arange(4) * pi / 2: [win(m, x + np.sin(t) * (w / 2 - .08), h, y + np.cos(t) * (w / 2 - .08), .9, 2.0, q, t, MARBLE, arch=.5) for h in (9.0, 14.0)]
                q < 3 and [column(m, x + a * .85, y + b * .85, 17.4, 20.0, .14, min(3, q + 1)) for a in (1, -1) for b in (1, -1)]; m.box((x, 20.2, y), (2.4, .4, 2.4), MARBLE); hip(m, 2.2, 2.2, 20.4, 2.2, q, TILE, TURQ if False else 0, over=.35, curve=1.3, at=(x, 0, y)); spire(m, x, 22.4, y, .6, q)
        for e in (1, -1): arcade(m, 17.6, .3, 3.2, 5.2, 5, .6, q, at=(e * 19.0, 0, 13.6), turn=-e * pi / 2, back=q < 2, cols=True, pier=.65); body(m, .5, 17.6, 6.0, ASHLAR, y0=.3, at=(e * 22.6, 13.6)); lean(m, 17.8, 3.8, 5.25, 1.1, q, (e * 22.8, 0, 13.6), -e * pi / 2, .5)

WORKS = {'garden': garden, 'baths': baths, 'library': library, 'sky': sky, 'water': water, 'clock': clock, 'bazaar': bazaar, 'hall': hall}
MOST = [(10000, 18000, 25000), (5500, 11000, 16500), (2000, 3000, 4400), (600, 1200, 1200)]
def main():
    dry = '--dry' in sys.argv; only = [a for a in sys.argv[1:] if not a.startswith('--')]; files, lst, bad = {}, {}, []
    for w, f in WORKS.items():
        if only and w not in only: continue
        for s in (1, 2, 3):                                                       # every stage has a file of its own: only the one that stands is ever read
            kit = name = f'w8{w}{s}'; F = files[kit] = {'v': [], 'i': [], 'nv': 0, 'ni': 0}; lod, lo, hi = [], V(9e9, 9e9, 9e9), V(-9e9, -9e9, -9e9)
            for q in range(4):
                m = Mesh(); f(m, q, s); p, n, u, k, i = m.out(); np.isfinite(p).all() and np.isfinite(u).all() or bad.append(f'{name} q{q}: not finite'); np.abs(p).max() < 32.7 or bad.append(f'{name} q{q}: reaches {np.abs(p).max():.1f} m, 32.7 is the end of the numbers')
                t = p[i.reshape(-1, 3)]; ok = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) > 1e-6; i = i.reshape(-1, 3)[ok].reshape(-1)                                  # flat triangles are left out
                r = np.zeros(len(p), np.dtype([('p', '<i2', 3), ('k', 'u1'), ('c', 'u1'), ('n', 'i1', 3), ('a', 'u1'), ('u', '<u2', 2)])); r['p'] = np.round(np.clip(p, -32.7, 32.7) * 1000); r['k'] = k[:, 0]; r['c'] = k[:, 2]; r['a'] = k[:, 1]; r['n'] = np.round(np.nan_to_num(n) * 127); r['u'] = half(u)
                e, inv = np.unique(r, return_inverse=True); F['v'].append(e.tobytes()); F['i'].append((inv.reshape(-1)[i] + F['nv']).astype('<u4')); lod.append([F['ni'], len(i)]); F['ni'] += len(i); F['nv'] += len(e); lo, hi = np.minimum(lo, p.min(0)), np.maximum(hi, p.max(0)); len(i) // 3 > MOST[q][s - 1] and bad.append(f'{name} q{q}: {len(i) // 3} triangles, {MOST[q][s - 1]} are the limit')
            lo[1] > -.05 and bad.append(f'{name}: no foot below the ground'); lst[name] = {'kit': kit, 'lod': lod, 'box': [[round(float(x), 3) for x in lo], [round(float(x), 3) for x in hi]]}; print(f'{name:11}', [l[1] // 3 for l in lod], 'x %.1f %.1f  y %.1f %.1f  z %.1f %.1f' % (lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
            F['nv'] > 65535 and bad.append(f'{kit}: {F["nv"]} corners are too many'); F['b'] = b''.join(F['v']) + np.concatenate(F['i']).astype('<u2').tobytes(); print(' ', F['nv'], 'corners', len(F['b']) // 1024, 'KB')
    [print('!', x) for x in bad]
    if dry: return bool(bad)
    [open(f'{OUT}/homes/{k}.bin', 'wb').write(F['b']) for k, F in files.items()]; old = json.load(open(OUT + '/homes.json')); json.dump({'kits': {**old['kits'], **{k: [F['nv'], F['ni']] for k, F in files.items()}}, 'list': {**{k: e for k, e in old['list'].items() if e['kit'] not in files}, **lst}}, open(OUT + '/homes.json', 'w'), separators=(',', ':'))
if __name__ == '__main__': sys.exit(main())

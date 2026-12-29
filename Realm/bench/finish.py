# Makes the little pictures ready that bake.mjs has taken: the shade cut away, cropped, a dark line around them. python3 finish.py FROM TO
import glob, os, sys
import numpy as np
from PIL import Image, ImageFilter

def read(path, people):
    a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255
    al, rgb = np.clip((a[..., 3] - .5) * 2, 0, 1), a[..., :3]
    if people: rgb = np.clip(rgb ** .8 * 1.08, 0, 1)
    elif os.path.basename(path)[0] == 's': rgb = np.clip(rgb ** .86 * 1.05, 0, 1)
    ys, xs = np.where(al > .05)
    return rgb, al, (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)

def fit(rgb, al, box, size, people):
    x0, y0, x1, y1 = box; w, h = x1 - x0, y1 - y0; pm = np.dstack([rgb * al[..., None], al]); out = np.zeros((size, size, 4), np.float32)
    if people:  # the head stands in the middle, the shoulders are cut by the lower edge
        top = round(size * .035) + 2; k = (size - top) / h; head = al[y0:y0 + int(h * .42), x0:x1]; on = list(head.sum(0) > head.shape[0] * .28) + [False]; run, s = [], None
        for i, v in enumerate(on):
            if v and s is None: s = i
            if not v and s is not None: run.append((i - s, s, i)); s = None
        _, a, b = max(run); W, H, X, Y = max(1, round(w * k)), size - top, round(size / 2 - (a + b) / 2 * k), top
    else:
        k = (size - 2 * round(size * .045)) / max(w, h); W, H = max(1, round(w * k)), max(1, round(h * k)); X, Y = (size - W) // 2, (size - H) // 2
    for c in range(4):
        q = np.clip(np.asarray(Image.fromarray(pm[..., c].astype(np.float32), 'F').crop((x0, y0, x1, y1)).resize((W, H), Image.LANCZOS)), 0, 1); a, b = max(0, -X), min(W, size - X); out[Y:Y + H, max(0, X):max(0, X) + b - a, c] = q[:, a:b]
    return out

def line(p, width, strength=.8, colour=(.17, .11, .06)):
    big = np.asarray(Image.fromarray((p[..., 3] * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(width * 2 + 1)).filter(ImageFilter.GaussianBlur(width * .45))).astype(np.float32) / 255 * strength; o, rest = p.copy(), 1 - p[..., 3]
    for c in range(3): o[..., c] += big * rest * colour[c]
    o[..., 3] += big * rest; o[..., :3] = np.clip(o[..., :3] / np.maximum(o[..., 3:], 1e-4), 0, 1); return o

if __name__ == '__main__':
    src, to = sys.argv[1:3]
    for f in sorted(glob.glob(os.path.join(src, '[pags]-*.png'))):
        n = os.path.basename(f)[:-4]; people = n[0] == 'p'; size = 256 if n[0] in 'pas' else 192; rgb, al, box = read(f, people)
        if n == 'g-grain': rgb = np.clip(np.array([1.01, .775, .306]) * (rgb @ np.array([.3, .59, .11]))[..., None] ** 1.25, 0, 1)
        q = line(fit(rgb, al, box, size, people), max(2, round(size / 90))); Image.fromarray((q * 255).round().astype(np.uint8), 'RGBA').save(os.path.join(to, n + '.webp'), 'WEBP', quality=82, method=6, alpha_quality=85)

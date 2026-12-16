"""Removes the flat background around the user's pixel images (flood fill from the edges) and crops them."""
import sys
from collections import deque
from PIL import Image

def cutout(src, dst, tol=40, box=None, size=384):
    im = Image.open(src).convert("RGBA")
    if box: im = im.crop(box)
    w, h = im.size
    px = im.load()
    seen = [[False] * h for _ in range(w)]
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    ref = px[0, 0]
    def close(c):
        return sum(abs(c[i] - ref[i]) for i in range(3)) <= tol
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[x][y]: continue
        seen[x][y] = True
        if not close(px[x, y]): continue
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    bbox = im.getbbox()
    im = im.crop(bbox)
    side = max(im.size)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    canvas.resize((size, size), Image.LANCZOS).save(dst)
    print(dst, bbox)

if __name__ == "__main__":
    out = sys.argv[1]
    cutout("coffee.jpg", f"{out}/pixel-coffee.png", tol=45)
    cutout("brain.jpg", f"{out}/pixel-brain.png", tol=40)
    cutout("hourglass.jpg", f"{out}/pixel-hourglass.png", tol=40)
    cutout("achievement.jpg", f"{out}/pixel-cap.png", tol=40, box=(40, 270, 200, 410), size=192)

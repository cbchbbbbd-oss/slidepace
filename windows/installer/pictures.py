"""The two pictures of the installer: the tall one beside the words and the small one in the corner. python3 installer/pictures.py OUT [a painting]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

out, W, H = Path(sys.argv[1]), 164 * 3, 314 * 3
out.mkdir(parents=True, exist_ok=True)
icon = Image.open(Path(__file__).parent.parent / 'icons/icon.png').convert('RGBA')
if len(sys.argv) > 2:
    p = Image.open(sys.argv[2]).convert('RGB'); w, h = p.size; k = min(w, round(h * W / H)); x = round((w - k) * .5)
    side = p.crop((x, 0, x + k, h)).resize((W, H), Image.LANCZOS)
else:
    side = Image.new('RGB', (W, H)); d = ImageDraw.Draw(side); a, b = (38, 41, 122), (12, 13, 26)
    for y in range(H):
        t = (y / H) ** .8; d.line([(0, y), (W, y)], fill=tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3)))
    glow = Image.new('L', (W, H), 0); ImageDraw.Draw(glow).ellipse([W * .02, H * .16, W * .98, H * .16 + W * .96], fill=120); glow = glow.filter(ImageFilter.GaussianBlur(90))
    side = Image.composite(Image.new('RGB', (W, H), (92, 98, 226)), side, glow).convert('RGBA'); i = icon.resize((230, 230), Image.LANCZOS); shade = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shade).rounded_rectangle([W // 2 - 105, round(H * .30) + 20, W // 2 + 105, round(H * .30) + 236], 50, fill=(0, 0, 0, 130)); side.alpha_composite(shade.filter(ImageFilter.GaussianBlur(24))); side.alpha_composite(i, (W // 2 - 115, round(H * .30))); side = side.convert('RGB')
side.save(out / 'side.bmp')
head = Image.new('RGB', (150 * 3, 57 * 3), (255, 255, 255)); i = icon.resize((126, 126), Image.LANCZOS); head.paste(i, (150 * 3 - 126 - 26, 22), i); head.save(out / 'head.bmp')

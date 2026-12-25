"""Makes the opening picture small: it is the first thing the page loads, and
the engine writes it out again. A plain palette spends its colours on the sky
and the sea and loses the float's red and the angler's blue, so those parts
are laid under the picture a few times while the palette is chosen.

python3 tools/promo/shrink_splash.py RENDER.png game/assets/splash.png
"""
import sys

from PIL import Image

SIZE = (960, 504)
SMALL_PARTS = [(315, 35, 350, 85), (484, 225, 508, 252), (670, 55, 725, 200)]  # mark's float, float, angler
ROWS = 5

src, out = sys.argv[1:3]
picture = Image.open(src).convert("RGB").resize(SIZE, Image.LANCZOS)
sample = Image.new("RGB", (SIZE[0], SIZE[1] + 50 * ROWS))
sample.paste(picture, (0, 0))
for i in range(SIZE[0] // 40 * ROWS):
    part = picture.crop(SMALL_PARTS[i % len(SMALL_PARTS)]).resize((40, 50))
    sample.paste(part, (i * 40 % SIZE[0], SIZE[1] + i * 40 // SIZE[0] * 50))
palette = sample.quantize(256, method=Image.MEDIANCUT, kmeans=3)
picture.quantize(palette=palette, dither=Image.Dither.NONE).save(out, optimize=True)

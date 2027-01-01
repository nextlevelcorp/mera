#!/usr/bin/env python3
"""Bakes game/assets/water/waves.webp, the one texture of the 3D sea's surface.

Our own work, made from formulas, no outside material. 512 x 512, repeats in
both directions, seeded. Needs numpy and Pillow (development only).
  R, G  slope of small wind waves along and across the wind (+u is downwind),
        from a directional spectrum turned into a surface by an inverse FFT;
        0.5 is flat, SLOPE_MAX at 0 and 1
  B     caustics: sunlight bent by that surface, gathered on a bed below
  A     foam: a lace of bubbles

  python3 tools/water/bake_water.py
"""
import numpy as np
from PIL import Image

N = 512
SLOPE_MAX = 4.0     # in standard deviations of the slope
OUT = "game/assets/water/waves.webp"

rng = np.random.default_rng(12)
k1 = np.fft.fftfreq(N, 1.0 / N)          # whole waves across the tile
kx, ky = np.meshgrid(k1, k1)
k = np.hypot(kx, ky)
k[0, 0] = 1.0


def surface(lo, hi, falloff, spread):
    """Heights and both slopes of waves between lo and hi to the tile."""
    along = np.clip(kx / k, 0.0, 1.0) ** spread + 0.06
    amp = k ** -falloff * np.exp(-(lo / k) ** 4) * np.exp(-(k / hi) ** 2) * along
    amp[0, 0] = 0.0
    f = amp * np.exp(2j * np.pi * rng.random((N, N)))
    h = np.fft.ifft2(f)
    sx = np.fft.ifft2(f * 2j * np.pi * kx)
    sy = np.fft.ifft2(f * 2j * np.pi * ky)
    s = np.sqrt((sx.real ** 2 + sy.real ** 2).mean() / 2.0)
    return h.real / s, sx.real / s, sy.real / s


def blur(a, px):
    f = np.fft.fft2(a) * np.exp(-2.0 * (np.pi * k * px / N) ** 2)
    return np.fft.ifft2(f).real


def sharpen_crests(h, sx, sy):
    """Crests narrower than troughs, as wind drives them."""
    up = np.clip(h / h.std(), -2.0, 2.0)
    g = 1.0 + 0.35 * up
    return sx * g, sy * g


def caustics():
    h, sx, sy = surface(3.0, 16.0, 2.2, 0.5)
    fine = 3
    yy, xx = np.meshgrid(np.arange(N * fine) / fine, np.arange(N * fine) / fine, indexing="ij")
    i = (yy.astype(int) % N, xx.astype(int) % N)
    fy, fx = yy % 1.0, xx % 1.0

    def at(a):
        a01, a10 = np.roll(a, -1, 1), np.roll(a, -1, 0)
        a11 = np.roll(a01, -1, 0)
        return (a[i] * (1 - fx) + a01[i] * fx) * (1 - fy) + (a10[i] * (1 - fx) + a11[i] * fx) * fy
    far = 9.5
    x = (xx + far * at(sx)) % N
    y = (yy + far * at(sy)) % N
    lit = np.histogram2d(y.ravel(), x.ravel(), bins=N, range=[[0, N], [0, N]])[0] / fine ** 2
    lit = blur(lit, 1.1)
    return np.clip(lit / 4.0, 0.0, 1.0)   # 0.25 is even light


def bend(px, size):
    """A field that pulls straight lines round."""
    a = blur(rng.standard_normal((N, N)), size)
    return a / a.std() * px


def cells(n):
    """Distance to the nearest and second nearest of n points, repeating."""
    pts = rng.random((n, 2)) * N
    yy, xx = np.meshgrid(np.arange(N), np.arange(N), indexing="ij")
    size = N / np.sqrt(n)
    yy = yy + bend(0.16 * size, 0.3 * size) + bend(0.05 * size, 0.1 * size)
    xx = xx + bend(0.16 * size, 0.3 * size) + bend(0.05 * size, 0.1 * size)
    d1 = np.full((N, N), 1e9)
    d2 = d1.copy()
    for py, px in pts:
        dy = np.abs(yy - py) % N
        dx = np.abs(xx - px) % N
        d = np.hypot(np.minimum(dy, N - dy), np.minimum(dx, N - dx))
        d2 = np.where(d < d1, d1, np.minimum(d2, d))
        d1 = np.minimum(d1, d)
    return d1, d2


def foam():
    out = np.zeros((N, N))
    for n, w in ((70, 1.0), (380, 0.8), (1500, 0.55)):
        d1, d2 = cells(n)
        size = N / np.sqrt(n)
        wall = np.clip(1.0 - (d2 - d1) / (0.42 * size), 0.0, 1.0)   # the walls between bubbles
        out = np.maximum(out, w * wall ** 1.5)
    clumps = blur(rng.standard_normal((N, N)), 26.0)
    clumps = np.clip(0.5 + 0.33 * clumps / clumps.std(), 0.0, 1.0)
    return np.clip(blur(out, 0.8) * (0.3 + 0.9 * clumps) + 0.3 * (clumps - 0.45), 0.0, 1.0)


h, sx, sy = surface(4.0, 95.0, 2.3, 1.2)
sx, sy = sharpen_crests(h, sx, sy)
img = np.stack([0.5 + 0.5 * sx / SLOPE_MAX, 0.5 + 0.5 * sy / SLOPE_MAX, caustics(), foam()], -1)
img = (np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
Image.fromarray(img, "RGBA").save(OUT, lossless=True, exact=True)
print(OUT, [round(float(c), 3) for c in img.reshape(-1, 4).std(0) / 255.0])

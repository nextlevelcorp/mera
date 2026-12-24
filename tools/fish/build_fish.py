"""Paints the skins of the game's fish from game/data/fish_looks.json.

Per species: game/assets/fish/ID.webp, one side of the body unrolled: across is
the way from the snout to the tail base (the head gets more room, WARP), down
is the way round from the back (top) to the belly. RGB is the colour, alpha the
relief (gill cover, mouth, lateral line; 128 is flat). scales.png is one tile of
8 x 8 overlapping scales for all: normal in RG, the scales' edges in B, a number
of its own for each scale in A. The model (FishModel) and the shader
(fish_body.gdshader) put them together. Everything is drawn by this code: no
photograph or other source is used.

Usage: python3 -I tools/fish/build_fish.py [ids...]      (needs numpy, Pillow)
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/fish"
W, H = 1024, 512
WARP = 0.72          # texture u = s ** WARP (fish_body.gdshader and FishModel agree)

U, V = np.meshgrid((np.arange(W) + 0.5) / W, (np.arange(H) + 0.5) / H)
S = U ** (1.0 / WARP)              # 0 snout to 1 tail base
Y = np.cos(V * np.pi)              # +1 back to -1 belly


def rgb(code):
    return np.array([int(code[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def window(x, a, b, soft):
    return step(a - soft, a + soft, x) * (1.0 - step(b - soft, b + soft, x))


class Painter:
    def __init__(self, name, look):
        self.look = look
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.c = np.zeros((H, W, 3))
        self.h = np.full((H, W), 0.5)
        self.gill = look["pectoral"][0] - 0.035 if "pectoral" in look else 0.2

    def noise(self, fx, fy, octaves=4):
        """Smooth noise in -1..1, fx by fy cells over the skin."""
        total, amp, out = 0.0, 1.0, np.zeros((H, W))
        for _ in range(octaves):
            nx, ny = max(int(fx), 1) + 3, max(int(fy), 1) + 3
            grid = self.rng.uniform(-1, 1, (ny, nx)).astype(np.float32)
            x, y = S * fx, V * fy
            ix, iy = x.astype(int), y.astype(int)
            tx, ty = x - ix, y - iy
            tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
            a = grid[iy % ny, ix % nx] * (1 - tx) + grid[iy % ny, (ix + 1) % nx] * tx
            b = grid[(iy + 1) % ny, ix % nx] * (1 - tx) + grid[(iy + 1) % ny, (ix + 1) % nx] * tx
            out += (a * (1 - ty) + b * ty) * amp
            total += amp
            amp *= 0.5
            fx, fy = fx * 2, fy * 2
        return out / total

    def blend(self, colour, amount):
        a = np.clip(amount, 0, 1)[:, :, None]
        self.c = self.c * (1 - a) + (rgb(colour) if isinstance(colour, str) else np.asarray(colour)) * a

    def shade(self, factor, amount):
        self.c *= 1.0 + (factor - 1.0) * np.clip(amount, 0, 1)[:, :, None]

    # ---------------------------------------------------------------- the body
    def ground(self):
        l = self.look
        wob = self.noise(9, 5) * 0.16
        self.c[:] = rgb(l["belly"])
        self.blend(l["flank"], step(-0.80, -0.18, Y + wob))
        self.blend(l["back"], step(0.20, 0.80, Y + wob * 0.8))
        self.shade(0.80, step(0.72, 1.0, Y))                       # the ridge of the back
        self.shade(1.0 + 0.10, np.maximum(self.noise(26, 12), 0))
        self.shade(0.90, np.maximum(-self.noise(40, 14), 0))
        self.speckle(0.05)

    def speckle(self, amount):
        fine = self.rng.normal(0, 1, (H, W))
        fine = np.asarray(Image.fromarray((fine * 40 + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))) / 128.0 - 1.0
        self.c *= 1.0 + fine[:, :, None] * amount

    def gill_edge(self, k=1.0):
        """Where the edge of the gill cover runs, as s for each height."""
        return self.gill * k + 0.030 * (1.0 - (Y * 1.05 + 0.10) ** 2) - 0.055 * step(0.45, 1.0, Y) - 0.05 * step(0.35, 1.0, -Y)

    def head(self):
        l = self.look
        d = S - self.gill_edge()
        side = window(Y, -0.88, 0.62, 0.12)
        self.shade(0.60, np.exp(-((d - 0.006) / 0.0055) ** 2) * side)        # the slit behind the cover
        self.shade(1.13, np.exp(-((d + 0.009) / 0.006) ** 2) * side)
        self.h += 0.20 * (1 - step(-0.010, 0.004, d)) * step(-0.10, -0.012, d) * side
        inner = S - self.gill_edge(0.74)
        arc = window(Y, -0.75, 0.25, 0.15)
        self.shade(0.80, np.exp(-((inner - 0.002) / 0.004) ** 2) * arc)       # the fold in front of it
        self.shade(1.07, np.exp(-((inner + 0.008) / 0.006) ** 2) * arc)
        self.h += 0.09 * (1 - step(-0.006, 0.004, inner)) * step(-0.07, -0.01, inner) * arc
        es, ey, er = l["eye"][:3]
        o = OUTLINES[l["outline"]]
        ey = np.clip(ey / np.interp(es, *zip(*o["top"])), -0.9, 0.95)
        near = np.hypot((S - es) / er, (Y - ey) * 0.5 * l["depth"] / er * 0.9)
        self.shade(0.62, 1 - step(1.0, 1.32, near))                            # the socket
        self.shade(1.10, window(near, 1.35, 1.6, 0.12))
        self.h -= 0.16 * (1 - step(0.95, 1.4, near))
        # The jaw: a plate from the snout to the corner of the mouth.
        cs, cy = l["mouth"][0], l["mouth"][1]
        low = np.interp(cs, *zip(*o["bottom"]))
        cy = np.clip(cy / low if cy < 0 else cy / np.interp(cs, *zip(*o["top"])), -0.72, 0.9)
        t = np.clip(S / cs, 0, 1.25)
        line = cy * np.minimum(t, 1.0) ** 1.2
        jaw = np.exp(-((Y - line - 0.10) / 0.09) ** 2) * (1 - step(0.95, 1.12, t))
        self.shade(1.08, jaw)
        self.h += 0.10 * jaw
        self.shade(0.62, np.exp(-((Y - line + 0.03) / 0.045) ** 2) * window(t, 0.2, 1.05, 0.08) * 0.8)
        self.shade(0.72, np.exp(-(((S - cs * 1.05) / 0.006) ** 2 + ((Y - cy) / 0.10) ** 2)))
        for off in (0.62, 0.74):                                                # nostrils
            q = np.hypot((S - es * off) / 0.0042, (Y - (ey + 0.10)) * 0.5 * l["depth"] / 0.0042)
            self.shade(0.35, 1 - step(0.6, 1.2, q))
        self.shade(0.90, step(0.5, 1.0, -Y) * (1 - step(0.10, 0.25, S)) * 0.5)

    def line_at(self):
        """The lateral line's height along the body."""
        if self.look["outline"] == "jack" and "scutes" in self.look["marks"]:
            return 0.44 - 0.42 * step(0.42, 0.60, S)
        return 0.42 - 0.34 * step(self.gill, 0.95, S) ** 0.8

    def lateral_line(self):
        on = step(self.gill + 0.02, self.gill + 0.04, S)
        beads = 0.65 + 0.35 * np.sin(S * self.look["scales"][0] * 2 * np.pi)
        r = np.exp(-((Y - self.line_at()) / 0.022) ** 2) * on
        self.shade(0.72, r * beads)
        self.h += 0.08 * r * beads

    # --------------------------------------------------------------- the marks
    def scutes(self):
        grow = step(0.30, 0.75, S) * (1 - step(0.985, 1.0, S))
        half = 0.05 + 0.20 * grow
        r = 1 - step(half * 0.75, half, np.abs(Y - self.line_at()))
        plate = np.mod(S * 62, 1.0)
        self.blend("#dfe5e2", r * 0.55 * step(self.gill + 0.02, self.gill + 0.05, S))
        self.shade(0.55, r * (1 - step(0.05, 0.30, plate)) * step(self.gill + 0.02, 0.35, S))
        self.h += 0.22 * r * plate * step(self.gill, 0.35, S)

    def blob(self, s, y, rs, ry, colour, amount=1.0, rough=0.25):
        q = np.hypot((S - s) / rs, (Y - y) / ry) + self.noise(34, 16) * rough
        self.blend(colour, (1 - step(0.72, 1.18, q)) * amount)

    def gill_spot(self):
        self.blob(self.gill + 0.018, 0.34, 0.013, 0.13, "#14181b", 0.95)

    def gill_blot(self):
        self.blob(self.gill + 0.032, 0.40, 0.026, 0.20, "#23262b", 0.88)
        if self.look["outline"] == "bream":
            self.blob(self.gill + 0.004, 0.05, 0.013, 0.20, "#b4664e", 0.5)

    def gill_red(self):
        d = S - self.gill_edge()
        self.blend("#b3382f", np.exp(-((d + 0.004) / 0.008) ** 2) * window(Y, -0.4, 0.5, 0.15) * 0.75)

    def pectoral_blot(self):
        s, y = self.look["pectoral"][:2]
        self.blob(s + 0.004, y, 0.017, 0.17, "#20292c", 0.85)

    def oblique_stripes(self):
        c = Y - (S - 0.3) * 1.35 + self.noise(6, 4) * 0.05
        on = step(-0.18, 0.10, Y) * step(self.gill + 0.02, self.gill + 0.09, S) * (1 - step(0.93, 0.98, S))
        self.blend("#16243a", step(0.30, 0.72, np.sin(c * 2 * np.pi / 0.235)) * on * 0.92)

    def mackerel(self):
        phase = S * 27 + 1.1 * np.sin(Y * 5.5 + S * 9) + self.noise(12, 5) * 1.0
        on = step(0.02, 0.22, Y + 0.06 * np.sin(S * 90)) * step(0.14, 0.22, S)
        self.blend("#0f2733", step(-0.05, 0.45, np.sin(phase * 2 * np.pi)) * on * 0.93)
        self.blend("#7fb8a4", step(0.10, 0.5, -np.sin(phase * 2 * np.pi)) * on * 0.30)
        self.blend("#56686b", np.exp(-((Y + 0.05 + 0.03 * np.sin(S * 60)) / 0.03) ** 2) * step(self.gill, 0.4, S) * 0.45)

    def silver_band(self):
        self.blend("#234c63", step(0.36, 0.56, Y) * 0.65)
        self.blend("#f4f8fa", window(Y, -0.05, 0.36, 0.07) * step(self.gill - 0.02, self.gill + 0.03, S) * 0.85)
        self.blend("#8fc0b0", window(Y, 0.36, 0.46, 0.04) * 0.5)

    def side_spot(self):
        self.blob(0.50, 0.14, 0.030, 0.24, "#22262e", 0.88)

    def long_lines(self, colour="#7d7a62", amount=0.42):
        rows = self.look["scales"][1]
        on = window(Y, -0.55, 0.80, 0.12) * step(self.gill + 0.03, self.gill + 0.07, S)
        self.blend(colour, step(0.55, 0.95, np.cos(V * rows * np.pi * 1.0 * 2)) * on * amount)

    def blue_lines(self):
        self.long_lines("#4f79ad", 0.62)

    def gold_lines(self):
        self.long_lines("#c09a3e", 0.60)

    def gold_brow(self):
        es = self.look["eye"][0]
        self.blend("#3c464c", window(S, es * 0.55, es * 0.98, 0.012) * step(0.70, 0.90, Y) * 0.6)
        self.blend("#e8b63c", window(S, es * 0.62, es * 0.90, 0.010) * step(0.66, 0.80, Y) * 0.95)
        self.blend("#d9a544", np.exp(-(((S - es * 1.32) / 0.022) ** 2 + ((Y - 0.05) / 0.26) ** 2)) * 0.45)

    def bars(self, count, start, end, width, amount, low=-0.55, alternate=0.0):
        for i in range(count):
            at = start + (end - start) * i / (count - 1) + 0.012 * (1 - Y * Y)
            k = 1.0 - alternate * (i % 2)
            soft = width * 0.45
            r = window(S, at - width * k, at + width * k, soft) * step(low - 0.25, low + 0.25, Y + self.noise(20, 8) * 0.15)
            self.blend("#262a2c", r * amount * (0.75 + 0.25 * k))

    def bars8(self):
        self.bars(8, 0.33, 0.86, 0.013, 0.62, -0.45, 0.35)

    def bars14(self):
        self.bars(13, 0.27, 0.90, 0.0085, 0.78, -0.50, 0.45)

    def faint_bars(self):
        self.bars(5, 0.36, 0.78, 0.016, 0.24, -0.1)

    def tail_saddle(self):
        self.blob(0.945, 0.55, 0.030, 0.95, "#17191b", 0.96, 0.12)

    def tail_ring(self):
        self.blend("#15171a", window(S, 0.885, 0.955, 0.012) * (0.75 + 0.25 * step(-0.9, 0.2, Y)))

    def tail_saddle_white(self):
        self.blend("#f6f8f8", window(S, 0.855, 0.985, 0.012) * step(-0.65, -0.35, Y) * 0.95)
        self.blend("#121417", window(S, 0.888, 0.955, 0.010) * step(-0.45, -0.15, Y))

    def nape_band(self):
        lean = 0.012 * Y
        self.blend("#1b1d1c", window(S - lean, self.gill + 0.012, self.gill + 0.062, 0.014) * step(-0.35, 0.05, Y) * 0.94)

    def tail_band(self):
        self.blend("#1b1d1c", window(S, 0.850, 0.925, 0.016) * step(-0.85, -0.45, Y) * 0.94)

    def blue_dots(self):
        for _ in range(70):
            s, y = self.rng.uniform(0.30, 0.86), self.rng.uniform(0.05, 0.85)
            q = np.hypot((S - s) / 0.0042, (Y - y) * 0.5 * self.look["depth"] / 0.0042)
            self.blend("#5f8fd0", (1 - step(0.5, 1.2, q)) * 0.85)

    def back_specks(self):
        for _ in range(90):
            s, y = self.rng.uniform(0.25, 0.92), self.rng.uniform(0.35, 0.95)
            q = np.hypot((S - s) / 0.0032, (Y - y) * 0.5 * self.look["depth"] / 0.0032)
            self.blend("#2b363c", (1 - step(0.5, 1.2, q)) * 0.7)

    def comber(self):
        self.bars(9, 0.24, 0.92, 0.021, 0.0)
        for i in range(9):
            at = 0.22 + 0.70 * i / 8
            r = window(S + self.noise(14, 6) * 0.006, at - 0.019, at + 0.019, 0.010) * step(-0.62, -0.25, Y + self.noise(18, 9) * 0.2)
            self.blend("#6d3520", r * 0.72)
        for y in (0.16, -0.16, -0.44):
            self.blend("#e6f0ea" if y > -0.3 else "#e2a53e", np.exp(-((Y - y + 0.03 * np.sin(S * 14)) / 0.045) ** 2) * step(0.02, 0.08, S) * (1 - step(0.90, 0.97, S)) * 0.8)
        for k in range(4):
            self.blend("#d8662c", np.exp(-(((Y + 1.0 - (S * 7.0 + k * 0.32)) / 0.055) ** 2)) * (1 - step(self.gill - 0.02, self.gill, S)) * 0.75)

    def pale_line(self):
        self.blend("#e9e4c6", np.exp(-((Y - self.line_at() - 0.03) / 0.05) ** 2) * step(self.gill, 0.4, S) * 0.5)

    def red_blush(self):
        n = self.noise(7, 4, 3)
        self.blend("#c1392c", step(0.02, 0.45, n) * step(-0.6, 0.1, Y) * 0.55)
        self.blend("#b43a30", window(Y, 0.02, 0.26, 0.10) * step(self.gill, 0.4, S) * 0.35)
        self.blend("#e8b56a", np.exp(-((Y + 0.22) / 0.07) ** 2) * step(self.gill, 0.4, S) * 0.35)

    def scale_rows(self):
        rows = self.look["scales"][1]
        on = window(Y, -0.40, 0.95, 0.12) * step(self.gill + 0.02, self.gill + 0.07, S)
        self.blend("#3a464c", step(0.10, 0.75, np.cos(V * rows * 2 * np.pi)) * on * 0.50)
        self.blend("#c9a75a", np.exp(-(((S - self.gill * 0.82) / 0.03) ** 2 + ((Y + 0.1) / 0.3) ** 2)) * 0.35)

    def green_edge(self):
        self.blend("#1d5c4d", step(0.18, 0.34, Y) * 0.75)
        self.blend("#5fae9a", window(Y, 0.08, 0.20, 0.04) * 0.6)
        self.blend("#fbfdfb", window(Y, -0.40, 0.04, 0.10) * 0.55)

    def mottle(self):
        a, b, c = self.noise(9, 5), self.noise(20, 11), self.noise(5, 3, 2)
        self.blend(np.clip(rgb(self.look["back"]) * 0.62, 0, 1), step(0.02, 0.32, a + 0.35 * b) * step(-0.95, -0.3, Y) * 0.88)
        self.blend(np.clip(rgb(self.look["flank"]) * 1.30, 0, 1), step(0.10, 0.42, -a + 0.4 * b) * 0.55)
        self.blend("#e8d6c2", step(0.34, 0.55, -c + 0.5 * b) * 0.45)
        self.blend("#1e1512", step(0.42, 0.62, b + 0.3 * a) * step(-0.7, 0.0, Y) * 0.55)
        self.h += 0.10 * b

    def dark_blots(self):
        for i in range(6):
            self.blob(0.34 + 0.115 * i, -0.02 + 0.10 * self.rng.uniform(-1, 1), 0.030, 0.26, "#241d15", 0.72, 0.5)

    def bronze_sheen(self):
        self.blend("#a88246", window(Y, -0.45, 0.35, 0.3) * 0.38)
        self.blend("#5d4a5c", step(0.2, 0.7, Y) * 0.25)
        self.long_lines("#c39a52", 0.40)

    def gold_waves(self):
        c = Y * 0.55 - (S - 0.3) * 1.15 + 0.035 * np.sin(S * 30 + Y * 4) + self.noise(8, 5) * 0.03
        wave = np.sin(c * 2 * np.pi / 0.105)
        on = window(Y, -0.60, 0.92, 0.12) * step(self.gill, self.gill + 0.06, S)
        self.blend("#c89c44", step(0.25, 0.75, wave) * on * 0.72)
        self.blend("#5b5338", window(wave, 0.05, 0.25, 0.08) * on * 0.45)

    def zigzag(self):
        self.blend("#1d4c58", step(0.42, 0.62, Y) * 0.80)
        tri = np.abs(np.mod(S * 13, 1.0) * 2 - 1)
        up = 0.20 + 0.26 * tri
        band = window(Y, up - 0.20, up + 0.06, 0.05) * step(0.12, 0.18, S) * (1 - step(0.93, 1.0, S))
        self.blend("#ee7a2a", band * 0.97)
        self.blend("#131b22", window(Y, -0.22, 0.05, 0.06) * window(S, 0.27, 0.46, 0.03) * 0.92)
        self.blend("#4f8fc4", window(Y, -0.34, -0.22, 0.05) * step(0.10, 0.2, S) * 0.55)
        self.blend("#fbf4e4", step(0.40, 0.62, -Y) * 0.7)

    # The fish of the Canary Islands (2026-12-24).
    def parrot_saddles(self):
        """The Mediterranean parrotfish's red phase: a slate patch over the
        shoulder edged with yellow, and a yellow saddle on the tail base."""
        n = self.noise(8, 5) * 0.012
        edge = 0.55 - 0.42 * S
        patch = window(S + n, 0.215, 0.375, 0.020) * step(edge - 0.62, edge - 0.40, Y)
        rim = window(S + n, 0.185, 0.405, 0.016) * step(edge - 0.80, edge - 0.58, Y)
        self.blend("#e8b52c", rim * 0.92)
        self.blend("#5b6470", patch * 0.95)
        self.blend("#8b929a", patch * step(0.1, 0.5, self.noise(18, 9)) * 0.35)
        self.blend("#efc02f", window(S + n, 0.895, 0.965, 0.014) * step(0.05, 0.40, Y) * 0.96)
        rows = self.look["scales"][1]
        self.shade(0.84, step(0.3, 0.9, np.cos(V * rows * 2 * np.pi)) * step(self.gill, 0.35, S) * 0.5)

    def dusky_comber(self):
        """Blacktail comber: broad dusky bars that break into blotches, pale
        flecks between them, a dark tail base."""
        for i in range(6):
            at = 0.27 + 0.62 * i / 5
            r = window(S + self.noise(12, 7) * 0.012, at - 0.032, at + 0.032, 0.016) * step(-0.55, -0.1, Y + self.noise(16, 9) * 0.35)
            self.blend("#33251a", r * 0.72)
        self.blend("#2b1f17", step(0.90, 0.95, S) * 0.55)
        for _ in range(150):
            s, y = self.rng.uniform(0.24, 0.95), self.rng.uniform(-0.55, 0.85)
            q = np.hypot((S - s) / 0.0050, (Y - y) * 0.5 * self.look["depth"] / 0.0050)
            self.blend("#d8c08e", (1 - step(0.5, 1.2, q)) * 0.5)
        for k in range(4):
            self.blend("#c9793a", np.exp(-(((Y + 1.0 - (S * 6.4 + k * 0.34)) / 0.050) ** 2)) * (1 - step(self.gill - 0.02, self.gill, S)) * 0.7)

    def peacock(self):
        """Ornate wrasse: green with a rust line down every scale, five blue
        bands over the back, and blue lines on a rust-red head."""
        cells = self.look["scales"][0]
        body = step(self.gill + 0.01, self.gill + 0.06, S)
        self.blend("#a8452a", step(0.62, 0.95, np.cos(S * cells * 2 * np.pi)) * body * step(-0.85, -0.45, Y) * 0.62)
        for i in range(5):
            at = 0.30 + 0.60 * i / 4
            r = window(S, at - 0.030, at + 0.030, 0.016) * step(-0.05, 0.35, Y)
            self.blend("#2b86b4", r * (0.80 if i else 0.95))
        self.blob(0.49, 0.55, 0.020, 0.16, "#1a2430", 0.75)
        head = 1 - step(self.gill - 0.012, self.gill + 0.010, S - 0.02 * (1 - Y * Y))
        self.blend("#b4502f", head * 0.85)
        es, ey = self.look["eye"][0], 0.42
        for k in range(5):
            line = np.sin(np.arctan2((Y - ey) * 0.13, S - es) * 3 + np.hypot((S - es) * 7.7, Y - ey) * 6.0 + k)
            self.blend("#3f9fc8", (step(0.90, 0.99, line)) * head * 0.5)

    def barracuda_bars(self):
        """Yellowmouth barracuda: some twenty dark bars from the back to the
        lateral line."""
        self.blend("#f7f9f8", window(Y, -0.55, 0.10, 0.15) * step(self.gill, 0.36, S) * 0.5)
        for i in range(21):
            at = 0.30 + 0.63 * i / 20
            r = window(S - 0.010 * (Y - 0.3), at - 0.0075, at + 0.0075, 0.006) * window(Y, 0.02 + 0.10 * (i % 2), 0.95, 0.10)
            self.blend("#1f3036", r * 0.70)
        self.blend("#c9b24e", np.exp(-(((S - 0.06) / 0.045) ** 2 + ((Y + 0.25) / 0.25) ** 2)) * 0.35)

    def pompano_spots(self):
        """Pompano: a plain silver side with four or five dark spots along the
        front of the lateral line."""
        self.blend("#fbfdfd", window(Y, -0.35, 0.35, 0.2) * 0.45)
        for i, at in enumerate((0.345, 0.425, 0.505, 0.585, 0.655)):
            self.blob(at, 0.24 - 0.02 * i, 0.0135 - 0.0012 * i, 0.085 - 0.006 * i, "#20282c", 0.88 - 0.08 * i, 0.1)

    def salema_lines(self):
        """Salema: about ten gold lines from the head to the tail and a small
        dark mark at the root of the pectoral fin."""
        on = window(Y, -0.62, 0.86, 0.08) * step(self.gill + 0.02, self.gill + 0.06, S)
        self.blend("#cf9f22", step(0.45, 0.85, np.cos(np.arccos(np.clip(Y, -1, 1)) * 27)) * on * 0.88)
        s, y = self.look["pectoral"][:2]
        self.blob(s + 0.002, y + 0.05, 0.010, 0.10, "#2a2c2c", 0.85)

    # The fish of the English Channel (2026-12-24).
    def dots(self, colour, count, r, s0, s1, y0, y1, amount):
        rough = self.noise(60, 26, 2) * 0.2
        for _ in range(count):
            s, y = self.rng.uniform(s0, s1), self.rng.uniform(y0, y1)
            x0, x1 = int(max(s - 3 * r, 0) ** WARP * W), int(min(s + 3 * r, 1) ** WARP * W) + 1
            win = (slice(None), slice(x0, x1))
            q = np.hypot((S[win] - s) / r, (Y[win] - y) * 0.5 * self.look["depth"] / r) + rough[win]
            a = ((1 - step(0.6, 1.2, q)) * amount * self.rng.uniform(0.6, 1.0))[:, :, None]
            self.c[win] = self.c[win] * (1 - a) + rgb(colour) * a

    def pollack_gold(self):
        """Pollack: brown-green over gold, the lateral line dark and arched
        high over the pectoral fin, gold smudges under it."""
        n = self.noise(14, 6)
        self.blend("#c9a13c", step(0.05, 0.5, n) * window(Y, -0.45, 0.45, 0.2) * step(self.gill, 0.36, S) * 0.5)
        self.blend("#4d4a28", step(0.1, 0.5, self.noise(9, 7)) * step(0.0, 0.5, Y) * 0.4)
        line = 0.52 - 0.50 * step(0.34, 0.56, S)
        self.blend("#2f301c", np.exp(-((Y - line) / 0.035) ** 2) * step(self.gill + 0.01, self.gill + 0.04, S) * 0.85)

    def wrasse_pearls(self):
        """Ballan wrasse: a mottled brown, green and orange, with a pale spot
        on every scale that runs in rows, and a net of orange on the head."""
        a, b = self.noise(7, 5), self.noise(16, 9)
        self.blend("#3f5238", step(0.05, 0.45, a + 0.3 * b) * step(-0.5, 0.1, Y) * 0.65)
        self.blend("#b9562c", step(0.05, 0.45, -a + 0.3 * b) * step(-0.95, -0.2, -Y - 0.1) * 0.35)
        cells, rows = self.look["scales"][:2]
        body = step(self.gill + 0.01, self.gill + 0.05, S) * (1 - step(0.94, 1.0, S))
        around = V * rows * 2
        dot = np.cos(S * cells * 2 * np.pi + np.floor(around) * np.pi) * np.cos((around % 1.0 - 0.5) * np.pi)
        self.blend("#f1dcae", step(0.55, 0.92, dot) * body * step(-1.0, -0.7, Y) * 0.72)
        head = 1 - step(self.gill - 0.01, self.gill + 0.012, S)
        net = np.sin(S * 150 + 5 * self.noise(10, 6)) * np.sin(Y * 11 + 4 * self.noise(8, 6))
        self.blend("#e08a3e", step(0.12, 0.5, net) * head * step(-0.95, -0.5, Y) * 0.6)

    def pouting_bars(self):
        """Pouting: copper with four or five broad dark bands, paler between."""
        for i in range(5):
            at = 0.27 + 0.62 * i / 4
            r = window(S + self.noise(10, 6) * 0.010, at - 0.038, at + 0.038, 0.022) * step(-0.62, -0.15, Y)
            self.blend("#5a3a20", r * 0.58)
        self.blend("#f2d9a8", window(Y, -0.4, 0.1, 0.2) * step(self.gill, 0.34, S) * 0.22)

    def eel_pores(self):
        """Conger: bare slate skin, a row of pale pores along the side, a pale
        throat and lips."""
        self.shade(0.86, step(0.0, 0.5, self.noise(30, 5)) * step(-0.3, 0.3, Y) * 0.6)
        pores = np.exp(-((np.mod(S * 70, 1.0) - 0.5) / 0.09) ** 2) * np.exp(-((Y - 0.10) / 0.05) ** 2)
        self.blend("#d9dcd8", pores * step(0.14, 0.17, S) * (1 - step(0.8, 0.9, S)) * 0.8)
        self.blend("#b9b2a6", (1 - step(0.02, 0.07, S)) * step(0.1, 0.5, -Y) * 0.6)

    def catshark_spots(self):
        """Small-spotted catshark: sand with a great many small dark spots on
        the back and sides, a bare pale belly, five gill slits."""
        for i in range(8):
            at = 0.26 + 0.66 * i / 7
            self.blend("#7d6040", window(S + self.noise(12, 7) * 0.012, at - 0.026, at + 0.026, 0.02) * step(0.1, 0.5, Y) * 0.35)
        self.dots("#4a3522", 620, 0.0042, 0.03, 0.99, -0.32, 1.0, 0.9)
        self.dots("#6b4f33", 260, 0.0026, 0.03, 0.99, -0.40, 1.0, 0.8)
        for i in range(5):
            at = 0.172 + 0.0125 * i
            slit = np.exp(-((S - at - 0.006 * Y) / 0.0016) ** 2) * window(Y, -0.34, 0.10 - 0.02 * i, 0.05)
            self.blend("#3c2c1e", slit * 0.85)
            self.h -= 0.12 * slit

    def griset_bands(self):
        """Black seabream: steel with six or seven darker bands and fine
        broken gold lines along the side, a dusky edge to the gill cover."""
        for i in range(7):
            at = 0.30 + 0.56 * i / 6
            self.blend("#2c343c", window(S + self.noise(9, 6) * 0.008, at - 0.021, at + 0.021, 0.016) * step(-0.55, -0.05, Y) * 0.42)
        self.long_lines("#c2a860", 0.42)
        d = S - self.gill_edge()
        self.blend("#262c33", np.exp(-((d + 0.002) / 0.008) ** 2) * window(Y, -0.2, 0.6, 0.15) * 0.6)

    # The fish of the Caribbean (2026-12-24).
    def yellowtail(self):
        """Yellowtail snapper: a broad yellow band from the eye that widens to
        take the whole tail base, yellow spots over a blue-grey back, fine pink
        and yellow lines on a white belly."""
        rows = self.look["scales"][1]
        self.blend("#f6f3ec", window(Y, -1.0, -0.12, 0.10) * 0.6)
        self.blend("#e59a86", step(0.45, 0.9, np.cos(V * rows * 2 * np.pi)) * window(Y, -0.80, -0.14, 0.08) * step(self.gill, self.gill + 0.06, S) * 0.45)
        self.dots("#e9c62c", 60, 0.0085, 0.24, 0.84, 0.30, 0.88, 0.9)
        half = 0.085 + 0.26 * step(0.45, 1.0, S) + 0.9 * step(0.88, 1.0, S)
        middle = 0.10 - 0.02 * S
        self.blend("#f2c81e", (1 - step(half * 0.75, half * 1.1, np.abs(Y - middle + self.noise(20, 6) * 0.02))) * step(0.01, 0.05, S) * 0.97)

    def jack_sheen(self):
        """Horse-eye jack: dark blue over silver with a gold sheen, a small
        black spot high on the edge of the gill cover."""
        self.blend("#24405a", step(0.42, 0.85, Y) * 0.65)
        self.blend("#f7f8f2", window(Y, -0.6, 0.2, 0.2) * 0.45)
        self.blend("#d9c268", window(Y, -0.35, 0.30, 0.2) * step(0.35, 0.95, S) * 0.35)
        self.blob(self.gill + 0.010, 0.44, 0.0075, 0.06, "#14181b", 0.85)

    def grunt_stripes(self):
        """French grunt: yellow stripes on blue-silver, level above the lateral
        line and slanting up to the back below it."""
        self.blend("#a9c3cc", window(Y, -0.7, 0.9, 0.2) * 0.45)
        on = step(self.gill - 0.10, self.gill - 0.04, S) * (1 - step(0.955, 0.99, S))
        level = step(0.35, 0.80, np.cos((Y - 0.40) * 2 * np.pi / 0.215))
        slant = step(0.30, 0.78, np.cos((Y - 0.40 - (S - 0.3) * 1.25 + 0.55 * (S - 0.3) ** 2) * 2 * np.pi / 0.200))
        above = step(0.27, 0.33, Y)
        self.blend("#e6b017", np.maximum(level * above, slant * (1 - above) * step(-0.90, -0.65, Y)) * on * 0.96)
        head = 1 - step(self.gill - 0.05, self.gill - 0.01, S)
        self.blend("#e6b017", step(0.45, 0.85, np.cos((Y - 0.55 * S - 0.12) * 2 * np.pi / 0.26)) * head * step(0.03, 0.07, S) * 0.85)

    def squirrel_stripes(self):
        """Squirrelfish: red with silver-white stripes along the scale rows,
        red over the head with a white bar from the mouth over the cheek."""
        rows = self.look["scales"][1]
        body = step(self.gill, self.gill + 0.03, S)
        self.blend("#f6dcd2", step(0.05, 0.75, np.cos(V * rows * 2 * np.pi)) * body * window(Y, -0.72, 0.78, 0.12) * 0.72)
        self.blend("#8f1d1c", step(0.72, 0.95, -np.cos(V * rows * 2 * np.pi)) * body * step(-0.4, 0.2, Y) * 0.35)
        self.blend("#fbeee6", step(0.30, 0.75, -Y) * 0.6)
        bar = Y + 0.38 - (S - 0.05) * 0.9
        self.blend("#fff4ec", np.exp(-(bar / 0.085) ** 2) * window(S, 0.05, self.gill - 0.02, 0.02) * 0.9)
        d = S - self.gill_edge()
        self.blend("#fbe7de", np.exp(-((d + 0.010) / 0.008) ** 2) * window(Y, -0.6, 0.5, 0.15) * 0.8)

    def sergeant_bars(self):
        """Sergeant major: five black bars, a bright yellow back between them,
        pale blue-silver below."""
        self.blend("#f0cf22", step(0.02, 0.55, Y + self.noise(10, 5) * 0.08) * step(0.12, 0.22, S) * 0.95)
        for i, at in enumerate((0.235, 0.395, 0.555, 0.715, 0.875)):
            half = 0.034 - 0.003 * i
            lean = 0.012 * (1 - Y * Y)
            r = window(S - lean, at - half, at + half, 0.010) * step(-0.86, -0.55, Y + self.noise(18, 9) * 0.10)
            self.blend("#17191d", r * 0.97)

    def barracuda_blots(self):
        """Great barracuda: some twenty faint slanting bars on the back and a
        scatter of ink-black blots low on the side, most of them behind."""
        self.blend("#f7f9f8", window(Y, -0.65, 0.05, 0.15) * step(self.gill, 0.36, S) * 0.5)
        for i in range(20):
            at = 0.29 + 0.64 * i / 19
            r = window(S - 0.016 * (Y - 0.4), at - 0.0085, at + 0.0085, 0.007) * step(0.10, 0.34, Y)
            self.blend("#3c5358", r * 0.55)
        for _ in range(17):
            s = 0.40 + 0.56 * self.rng.uniform(0, 1) ** 0.6
            self.blob(s, self.rng.uniform(-0.62, -0.05), self.rng.uniform(0.004, 0.0085), self.rng.uniform(0.07, 0.13), "#14181b", 0.92, 0.5)

    def coney_dots(self):
        """Coney: red-brown and paler below, strewn with small blue spots ringed
        in black; two black spots on the tail base and two on the lip."""
        self.blend("#8e4a2c", step(-0.15, 0.35, Y + self.noise(12, 7) * 0.2) * 0.6)
        self.blend("#e8c9a6", step(0.15, 0.7, -Y) * 0.45)
        for _ in range(150):
            s, y = self.rng.uniform(0.03, 0.93), self.rng.uniform(-0.80, 0.86)
            q = np.hypot((S - s) / 0.0048, (Y - y) * 0.5 * self.look["depth"] / 0.0048)
            self.blend("#33201a", (1 - step(1.0, 1.55, q)) * 0.75)
            self.blend("#7fb4e0", (1 - step(0.55, 1.0, q)) * 0.95)
        for at in (0.905, 0.950):
            self.blob(at, 0.72, 0.0125, 0.16, "#120f10", 0.96, 0.1)
        for at in (0.016, 0.034):
            self.blob(at, -0.42, 0.0065, 0.12, "#120f10", 0.9, 0.1)

    def snapper_rows(self):
        """Grey snapper: olive-grey with a rust centre to each scale, in rows,
        and a dark band from the snout through the eye."""
        cells, rows = self.look["scales"][:2]
        body = step(self.gill + 0.01, self.gill + 0.05, S) * (1 - step(0.94, 1.0, S))
        around = V * rows * 2
        dot = np.cos(S * cells * 2 * np.pi + np.floor(around) * np.pi) * np.cos((around % 1.0 - 0.5) * np.pi)
        self.blend("#a65c3a", step(0.40, 0.92, dot) * body * step(-0.95, -0.55, Y) * 0.68)
        self.blend("#d99a7c", step(0.2, 0.8, -Y) * step(0.15, 0.4, S) * 0.25)
        es, ey = self.look["eye"][:2]
        line = 0.10 + (S / es) * (ey / 0.33 - 0.10) * 1.0
        self.blend("#4a3b34", np.exp(-((Y - line) / 0.13) ** 2) * (1 - step(self.gill - 0.03, self.gill + 0.05, S)) * step(0.01, 0.04, S) * 0.55)

    def chromatophores(self):
        self.blend("#8f3440", step(0.1, 0.9, Y) * 0.35)
        for _ in range(900):
            s, y = self.rng.uniform(0.02, 1.0), 1 - 2 * self.rng.beta(1.3, 1.9)
            r = self.rng.uniform(0.0022, 0.0062)
            x0, x1 = int(max(s - 0.02, 0) ** WARP * W), int(min(s + 0.02, 1) ** WARP * W) + 1
            win = (slice(None), slice(x0, x1))
            q = np.hypot((S[win] - s) / r, (Y[win] - y) * 0.075 / r)
            a = ((1 - step(0.5, 1.1, q)) * self.rng.uniform(0.35, 0.8))[:, :, None]
            self.c[win] = self.c[win] * (1 - a) + rgb("#7c2733") * a

    def paint(self):
        self.ground()
        if not self.look.get("squid"):
            if self.look["scales"][2] > 0 and "mottle" not in self.look["marks"]:
                self.lateral_line()
        for mark in self.look["marks"]:
            getattr(self, mark)()
        if not self.look.get("squid"):
            self.head()
        colour = Image.fromarray((np.clip(self.c, 0, 1) * 255).astype(np.uint8))
        relief = Image.fromarray((np.clip(self.h, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.0))
        colour.putalpha(relief)
        return colour


def scale_tile(cells=8, px=32):
    """Overlapping scales, each lying over the one behind it."""
    n = cells * px
    y, x = np.meshgrid((np.arange(n) + 0.5) / px, (np.arange(n) + 0.5) / px, indexing="ij")
    rng = np.random.default_rng(7)
    own = rng.uniform(0.2, 1, (cells, cells))      # never 0: the import would repaint a clear scale
    best = np.full((n, n), 1e9)
    d_best, gx, gy, number = np.ones((n, n)), np.zeros((n, n)), np.zeros((n, n)), np.zeros((n, n))
    for row in range(-1, cells + 1):
        for col in range(-2, cells + 2):
            cx, cy = col + 0.5 * (row % 2), row + 0.5
            dx, dy = (x - cx) / 1.22, (y - cy) / 1.06
            d = np.hypot(np.where(dx < 0, dx * 0.8, dx), dy)
            on = (d < 1) & (cx < best)
            best[on], d_best[on] = cx, d[on]
            gx[on], gy[on] = dx[on], dy[on]
            number[on] = own[row % cells, col % cells]
    lift = d_best ** 2
    fan = 0.5 + 0.5 * np.cos(np.arctan2(gy, gx + 0.7) * 26)       # fine ribs on each scale
    nx = 0.5 + 0.42 * gx * lift + 0.05 * (fan - 0.5)
    ny = 0.5 + 0.42 * gy * lift
    edge = step(0.80, 0.98, d_best) * (gx > -0.3) + 0.12 * fan * step(0.3, 0.8, d_best)
    tile = np.stack([nx, ny, np.clip(edge, 0, 1), number], 2)
    return Image.fromarray((np.clip(tile, 0, 1) * 255).astype(np.uint8), "RGBA")


DATA = json.loads((ROOT / "game/data/fish_looks.json").read_text())
OUTLINES = DATA["outlines"]

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(DATA["species"])
    if not sys.argv[1:]:
        scale_tile().save(OUT / "scales.png")
    for name in names:
        Painter(name, DATA["species"][name]).paint().save(OUT / f"{name}.webp", quality=84, alpha_quality=100, method=6, exact=True)
    print(len(names), "skins,", sum(f.stat().st_size for f in OUT.glob("*.webp")) // 1024, "KB")

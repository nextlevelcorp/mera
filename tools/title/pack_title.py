#!/usr/bin/env python3
"""Packs bake_title.gd's raw light layers into the files the title loads.

    python3 -I tools/title/pack_title.py RAW_DIR OUT_DIR

near_<home>.webp        the anglers under an open sky, their coverage in alpha
near_<home>_light.webp  what each light adds, as a share of that: red the low
                        sun, green the high one, blue the lamps
far_<home>.webp, far_<home>_light.webp   the same for the far shore; blue is
                        its lit windows, alpha how far off (1 near, 0 far)
A share r is stored as sqrt(r / RANGE) (RANGE as in title.gdshader).
near and far are mirrored: the bake looks along the rail with the water on the
right, the title has it on the left. The title's own picture (TitleWater) is
not: jetty.webp, bed.webp and angler_<figure>.webp, each with its _light at half
the size; the bed's alpha there is how near.
"""
import glob
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

NEAR = (1800, 800)
FAR = (2048, 410)
TITLE = {"jetty": (1176, 1176), "bed": (2048, 273), "angler": (480, 600)}


def linear(path, size, mirror=True):
    img = Image.open(path).convert("RGBA")
    img = np.asarray(img.transpose(Image.FLIP_LEFT_RIGHT) if mirror else img, dtype=np.float32) / 255.0
    rgb, a = np.where(img[..., :3] <= 0.04045, img[..., :3] / 12.92, ((img[..., :3] + 0.055) / 1.055) ** 2.4), img[..., 3:]
    h, w = a.shape[:2]
    # Shrink premultiplied, in linear light, by area.
    def shrink(x):
        chans = [np.asarray(Image.fromarray(x[..., i]).resize(size, Image.BOX if w % size[0] == 0 else Image.LANCZOS)) for i in range(x.shape[2])]
        return np.clip(np.stack(chans, -1), 0, None)
    return shrink(rgb), shrink(a)[..., 0].clip(0, 1)


def spread(rgb, a):
    """Colour without its coverage; the empty parts take the nearest edge's, so no dark fringe shows."""
    solid = a > 0.02
    out = np.where(solid[..., None], rgb / np.maximum(a, 0.02)[..., None], 0)
    near = distance_transform_edt(a < 0.6, return_distances=False, return_indices=True)
    return np.where((a < 0.6)[..., None], out[near[0], near[1]], out)


RANGE = 6.0


def save(path, img, quality, **kw):
    img.save(path, "WEBP", quality=quality, method=6, exact=True, alpha_quality=95, **kw)


def title(raw, out):
    for name in sorted({p.rsplit("_sky", 1)[0] for p in glob.glob(raw + "/*_sky00.png")}):
        who, part = name.rsplit("/", 1)[1].rsplit("_", 1)
        if part not in TITLE:
            continue
        size = TITLE[part]
        skies = [linear(p, size, False) for p in sorted(glob.glob(name + "_sky[0-9][0-9].png"))]
        a = skies[0][1]
        sky = spread(sum(rgb for rgb, _ in skies) / len(skies), a)
        gain = 0.85 / np.percentile(sky[a > 0.6], 99)
        colour = Image.fromarray((np.clip(sky * gain, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8), "RGB")
        colour.putalpha(Image.fromarray((a * 255 + 0.5).astype(np.uint8)))
        file = f"{out}/{part}_{who}" if part == "angler" else f"{out}/{part}"
        save(file + ".webp", colour, 90)
        lum = sky.mean(-1) + 0.004
        chans = [np.sqrt(np.clip(spread(linear(f"{name}_{n}.png", size, False)[0], a).mean(-1) / lum / RANGE, 0, 1)) for n in ("low", "high", "lamp")]
        light = Image.fromarray((np.stack(chans, -1) * 255 + 0.5).astype(np.uint8), "RGB")
        if part == "bed":
            far = linear(f"{name}_aux.png", size, False)[0][..., 0] ** (1 / 2.2)
            light.putalpha(Image.fromarray(((1 - np.where(a > 0.5, far, 1)).clip(0, 1) * 255 + 0.5).astype(np.uint8)))
        save(file + "_light.webp", light.resize((size[0] // 2, size[1] // 2), Image.LANCZOS), 88)


def main():
    raw, out = sys.argv[1:3]
    title(raw, out)
    for home in sys.argv[3:] or ("istanbul", "sesimbra"):
        for part, size in (("near", NEAR), ("far", FAR)):
            stem = f"{raw}/{home}_{part}"
            skies = sorted(glob.glob(stem + "_sky[0-9][0-9].png"))
            if not skies:
                continue
            total, a = None, None
            for p in skies:
                rgb, a = linear(p, size)
                total = rgb if total is None else total + rgb
            sky = spread(total / len(skies), a)
            gain = 0.85 / np.percentile(sky[a > 0.6], 99)
            colour = Image.fromarray((np.clip(sky * gain, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8), "RGB")
            colour.putalpha(Image.fromarray((a * 255 + 0.5).astype(np.uint8)))
            save(f"{out}/{part}_{home}.webp", colour, 88)
            lum = sky.mean(-1) + 0.004
            chans = []
            for name in ("low", "high", "lamp" if part == "near" else "aux"):
                rgb, _ = linear(f"{stem}_{name}.png", size)
                rgb = spread(rgb, a)
                if name == "aux":
                    chans.append(np.where(a > 0.02, rgb[..., 0], 0) ** (1 / 2.2))
                    depth = np.where(a > 0.5, rgb[..., 1] ** (1 / 2.2), 0)
                    depth = 1.0 - depth
                else:
                    r = rgb.mean(-1) / lum
                    print(home, part, name, "share 99%% %.2f" % np.percentile(r[a > 0.6], 99))
                    chans.append(np.sqrt(np.clip(r / RANGE, 0, 1)))
            light = Image.fromarray((np.clip(np.stack(chans, -1), 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
            if part == "far":
                light.putalpha(Image.fromarray((depth * 255 + 0.5).astype(np.uint8)))
            save(f"{out}/{part}_{home}_light.webp", light, 88)


main()

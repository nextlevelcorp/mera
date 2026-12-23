#!/usr/bin/env python3
"""Builds the map screen's pictures from Natural Earth's coloured relief.

Natural Earth is public domain (https://www.naturalearthdata.com/about/terms-of-use/).
Inputs:
- HYP_HR_SR_OB_DR.tif, 1:10m cross-blended hypsometric tints with shaded
  relief, water, drainages and ocean bottom:
  https://naturalearth.s3.amazonaws.com/10m_raster/HYP_HR_SR_OB_DR.zip
- tools/map/land.json (tools/map/build_land.py), the coast the game draws.
Outputs, all in Mercator over BOX, so that shapes keep their proportions at
every zoom and a picture lies on the chart by a plain stretch:
- chart_land.webp: the land's relief, run on past the coast;
- chart_sea.webp: the sea bed, run on under the land;
- chart_distance.png: distance from the coast, 128 on it, land above, 8 a texel.
Usage: python3 tools/map/build_chart.py <HYP_HR_SR_OB_DR.tif> tools/map/land.json game/assets/map
Needs numpy, scipy and Pillow.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

BOX = (-14.0, 30.0, 40.0, 49.0)  # as build_land.py and MapModel.BOX
PPD = 52                         # land texels per degree of longitude
Image.MAX_IMAGE_PIXELS = None


def merc(lat):
    return math.degrees(math.log(math.tan(math.pi / 4 + math.radians(lat) / 2)))


def main(tif, land, out):
    top, bottom = merc(BOX[3]), merc(BOX[1])
    w, h = round((BOX[2] - BOX[0]) * PPD), round((top - bottom) * PPD)
    src = Image.open(tif).convert('RGB')
    per = src.size[0] / 360.0
    src = np.asarray(src.crop([round(v) for v in ((BOX[0] + 180) * per, (90 - BOX[3]) * per, (BOX[2] + 180) * per, (90 - BOX[1]) * per)])).astype(np.float32)
    # Rows of the plate carree picture for the chart's Mercator rows.
    y = top - (np.arange(h) + 0.5) / h * (top - bottom)
    lat = np.degrees(2 * np.arctan(np.exp(np.radians(y))) - math.pi / 2)
    rows = (BOX[3] - lat) * per - 0.5
    cols = (np.arange(w) + 0.5) / w * src.shape[1] - 0.5
    grid = np.meshgrid(rows, cols, indexing='ij')
    pic = np.stack([ndimage.map_coordinates(src[..., c], grid, order=3, mode='nearest') for c in range(3)], -1)
    # The coast, four times as fine.
    ss = 4
    mask = Image.new('L', (w * ss, h * ss))
    draw = ImageDraw.Draw(mask)
    for ring in json.load(open(land))['rings']:
        pts = [((ring[i] - BOX[0]) * PPD * ss, (top - merc(ring[i + 1])) / (top - bottom) * h * ss) for i in range(0, len(ring) - 1, 2)]
        draw.polygon(pts, fill=255)
    fine = np.asarray(mask) > 127
    signed = (ndimage.distance_transform_edt(fine) - ndimage.distance_transform_edt(~fine)) / ss
    signed = signed.reshape(h, ss, w, ss).mean((1, 3))

    def run_on(keep):
        """The picture where `keep`, its nearest colour elsewhere, softened there."""
        idx = ndimage.distance_transform_edt(~keep, return_distances=False, return_indices=True)
        filled = pic[idx[0], idx[1]]
        soft = np.stack([ndimage.gaussian_filter(filled[..., c], 3.0) for c in range(3)], -1)
        return np.where(keep[..., None], filled, soft)

    # The picture has its own coast line, two texels wide: leave it out.
    land_pic = run_on(signed > 1.6)
    sea_pic = run_on(signed < -2.2)
    os.makedirs(out, exist_ok=True)
    as_image = lambda a: Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    as_image(land_pic).save(os.path.join(out, 'chart_land.webp'), quality=88, method=6)
    as_image(sea_pic).resize((w // 2, h // 2), Image.LANCZOS).save(os.path.join(out, 'chart_sea.webp'), quality=88, method=6)
    as_image(128.0 + signed * 8.0).resize((w // 2, h // 2), Image.BOX).save(os.path.join(out, 'chart_distance.png'), optimize=True)
    print(w, h)


if __name__ == '__main__':
    main(*sys.argv[1:4])

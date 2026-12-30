"""Draws the two outlines of each plane that the crew see on their screen.

First write the outer shape of a plane, which needs a window:
  godot --path . -- --solo --free --plane=b29 --shots=. --triangles=b29.bin
Then:
  python tools/draw_plane_card.py b29 b29.bin
It makes assets/textures/card_b29_top.png and card_b29_side.png. Red is where
the plane is, green its lines and blue its light and shade. scripts/plane_card.gd
colors them, and its AREAS must match these.
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

FINE = 32        # dots in a meter while drawing
SCALE = 16       # and in the picture
# x or z from, up or z from, wide, tall, in meters
AREAS = {"top": (-22.5, -15.5, 45.0, 32.0), "side": (-16.0, -3.5, 32.0, 11.0)}


def draw(corners, view):
    left, low, wide, tall = AREAS[view]
    x, y, z = corners[..., 0], corners[..., 1], corners[..., 2]
    if view == "top":        # the nose points up
        across, down, near = x - left, z - low, y
    else:                    # the nose points left, as seen from the left wing
        across, down, near = z - left, low + tall - y, -x
    points = np.stack([across * FINE, down * FINE, near], -1)
    a, b, c = points[:, 0], points[:, 1], points[:, 2]
    normal = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normal /= np.linalg.norm(normal, axis=1)[:, None] + 1e-9
    longest = np.max([np.hypot(*(p - q)[:, :2].T) for p, q in ((a, b), (b, c), (c, a))], axis=0)
    steps = np.ceil(longest * 1.6).astype(int) + 1
    w, h = int(wide * FINE), int(tall * FINE)
    depth = np.full(w * h, -1e9)
    light = np.zeros((w * h, 3))
    for n in np.unique(steps):
        which = np.nonzero(steps == n)[0]
        i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1), indexing="ij")
        keep = i + j <= n
        u, v = (i[keep] / n)[None, :, None], (j[keep] / n)[None, :, None]
        for some in np.array_split(which, max(1, len(which) * u.size // 4_000_000)):
            p = a[some, None] * (1 - u - v) + b[some, None] * u + c[some, None] * v
            px, py = p[..., 0].astype(int), p[..., 1].astype(int)
            ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            at = (py * w + px)[ok]
            d = p[..., 2][ok]
            face = np.broadcast_to(normal[some, None], p.shape)[ok]
            order = np.argsort(d, kind="stable")
            at, d, face = at[order], d[order], face[order]
            better = d > depth[at]
            depth[at[better]] = d[better]
            light[at[better]] = face[better]
    depth, light = depth.reshape(h, w), light.reshape(h, w, 3)
    there = depth > -1e8
    # Close hairline gaps between the panels.
    solid = Image.fromarray((there * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
    mask = np.asarray(solid) > 127
    filled = np.where(there, depth, np.nan)
    for _ in range(4):
        gaps = np.isnan(filled) & mask
        around = np.stack([np.roll(filled, s, ax) for s in (1, -1) for ax in (0, 1)])
        with np.errstate(all="ignore"):
            filled[gaps] = np.nanmax(np.nan_to_num(around, nan=-1e9), axis=0)[gaps]
        filled[filled < -1e8] = np.nan
    deep = np.nan_to_num(filled, nan=-3.0)
    # Where the depth jumps, not where a surface merely slopes away.
    step = np.maximum(*(abs(np.roll(deep, 2, k) + np.roll(deep, -2, k) - 2 * deep) for k in (0, 1)))
    # A wing seen from its tip is all slope, and needs no lines of its own.
    flat = abs(light[..., 1 if view == "top" else 0]) > 0.35
    flat = np.asarray(Image.fromarray((flat * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(7))) > 127
    edge = (step > 0.16) & mask & flat
    rim = mask & ~(np.asarray(solid.filter(ImageFilter.MinFilter(5))) > 127)
    lines = np.asarray(Image.fromarray(((edge | rim) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)))
    sun = np.array([-0.35, 0.80, -0.30]) if view == "top" else np.array([-0.62, 0.72, -0.20])
    shade = np.clip(abs(light @ (sun / np.linalg.norm(sun))), 0, 1)
    shade = np.asarray(Image.fromarray((shade * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)))
    out = np.stack([mask * 255, lines, shade * mask], -1).astype(np.uint8)
    return Image.fromarray(out).resize((int(wide * SCALE), int(tall * SCALE)), Image.LANCZOS)


name, path = sys.argv[1:3]
triangles = np.fromfile(path, "<f4").reshape(-1, 3, 3).astype(np.float64)
for view in AREAS:
    draw(triangles, view).save(f"assets/textures/card_{name}_{view}.png")

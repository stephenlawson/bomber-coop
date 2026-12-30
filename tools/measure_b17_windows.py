"""Measures the outlines of the B-17's windows from the cockpit back to the waist.

    python tools/measure_b17_windows.py

The windows are only marks in a texture on the model. This finds where they are on
the plane and writes assets/models/b17_windows.json, so that scripts/b17_shell.gd
can put riveted frames round them. Run it after build_b17_nose.py. Needs numpy
and Pillow.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

from prepare_models import MODELS, TEXTURES, Glb

FROM, TO = -9.75, 1.0        # along the plane
STEP, TURN = 0.01, 0.4       # meters and degrees
SMALLEST = 0.008             # square meters; anything less is a speck
LEVEL = 0.5                  # as in the shaders


def grid(points, uvs, triangles, middle, glass):
    """How much glass there is at every (z, angle)."""
    zs, turns = np.arange(FROM, TO, STEP), np.arange(-180.0, 180.0, TURN)
    out = np.zeros((len(zs), len(turns)))
    tall, wide = glass.shape
    p, uv = np.asarray(points), np.asarray(uvs)
    y0 = np.interp(p[:, 2], middle[0], middle[1])
    angle = np.degrees(np.arctan2(p[:, 0], p[:, 1] - y0))
    for a, b, c in np.asarray(triangles).reshape(-1, 3):
        z = p[[a, b, c], 2]
        if z.max() < FROM or z.min() > TO:
            continue
        t = angle[[a, b, c]].copy()
        if t.max() - t.min() > 180.0:
            t[t < 0] += 360.0
        i0, i1 = np.searchsorted(zs, [z.min(), z.max()])
        k0, k1 = int(np.floor((t.min() + 180) / TURN)), int(np.ceil((t.max() + 180) / TURN))
        if i1 <= i0 or k1 < k0:
            continue
        zz, tt = np.meshgrid(zs[i0:i1], np.arange(k0, k1 + 1) * TURN - 180.0, indexing="ij")
        det = (z[1] - z[0]) * (t[2] - t[0]) - (z[2] - z[0]) * (t[1] - t[0])
        if abs(det) < 1e-12:
            continue
        u = ((zz - z[0]) * (t[2] - t[0]) - (z[2] - z[0]) * (tt - t[0])) / det
        v = ((z[1] - z[0]) * (tt - t[0]) - (zz - z[0]) * (t[1] - t[0])) / det
        ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        if not ok.any():
            continue
        at = uv[a] + u[ok][:, None] * (uv[b] - uv[a]) + v[ok][:, None] * (uv[c] - uv[a])
        x, y = np.mod(at[:, 0], 1) * wide - 0.5, np.mod(at[:, 1], 1) * tall - 0.5
        xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - xi, y - yi
        value = sum(glass[(yi + dy) % tall, (xi + dx) % wide] * (fx if dx else 1 - fx) * (fy if dy else 1 - fy) for dx in (0, 1) for dy in (0, 1))
        rows, columns = np.nonzero(ok)
        out[i0 + rows, (k0 + columns) % len(turns)] = value
    return zs, turns, out


def outlines(zs, turns, field):
    """Closed lines where the field crosses the level."""
    nz, nt = field.shape
    links = {}

    def cross(i, k, j, m):
        a, b = field[i, k], field[j, m]
        t = (LEVEL - a) / (b - a)
        return (min((i, k), (j, m)), max((i, k), (j, m))), (zs[i] + (zs[j] - zs[i]) * t, turns[k] + (turns[m] - turns[k]) * t)

    where = {}
    for i in range(nz - 1):
        row = field[i:i + 2] > LEVEL
        for k in np.nonzero(row.any(0))[0]:
            for k in (k - 1, k):
                if not 0 <= k < nt - 1:
                    continue
                corners = [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]
                hits = []
                for (a, b), (c, d) in zip(corners, corners[1:] + corners[:1]):
                    if (field[a, b] > LEVEL) != (field[c, d] > LEVEL):
                        key, at = cross(a, b, c, d)
                        where[key] = at
                        hits.append(key)
                for a, b in zip(hits[::2], hits[1::2]):
                    links.setdefault(a, set()).add(b)
                    links.setdefault(b, set()).add(a)
    out, seen = [], set()
    for start in links:
        line, now = [], start
        while now is not None and now not in seen:
            seen.add(now)
            line.append(now)
            now = next((k for k in links[now] if k not in seen), None)
        if len(line) > 12:
            out.append(np.array([where[k] for k in line]))
    return out


def even(line, radius, apart=0.018):
    """Evenly spaced and a little smoothed."""
    flat = np.column_stack([line[:, 0], np.radians(line[:, 1]) * radius])
    for _ in range(3):
        flat = (np.roll(flat, 1, 0) + flat * 2 + np.roll(flat, -1, 0)) / 4
    loop = np.vstack([flat, flat[:1]])
    gone = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(loop, axis=0).T))])
    many = max(int(gone[-1] / apart), 16)
    at = np.linspace(0, gone[-1], many, endpoint=False)
    flat = np.column_stack([np.interp(at, gone, loop[:, 0]), np.interp(at, gone, loop[:, 1])])
    nearby = np.roll(flat, -1, 0)
    size = abs((flat[:, 0] * nearby[:, 1] - nearby[:, 0] * flat[:, 1]).sum()) / 2
    return np.column_stack([flat[:, 0], np.degrees(flat[:, 1] / radius)]), size


def main():
    shape = json.loads((MODELS / "hull_shape.json").read_text())
    rows = shape["rows"]
    middle = np.array([shape["first"] + i * shape["step"] for i in range(len(rows))]), np.array([r["y"] for r in rows])
    glass = np.asarray(Image.open(TEXTURES / "b17_hull_glass.png").convert("L")) / 255.0
    found = []
    for name, material, points, normals, uvs, index in Glb(MODELS / "b17.glb").parts(lambda p, w: p):
        if material != "b17_hull":
            continue
        zs, turns, field = grid(points, uvs, index, middle, glass)
        for line in outlines(zs, turns, field):
            line, size = even(line, 1.4)
            if size > SMALLEST:
                found.append((size, line))
    found.sort(key=lambda f: f[1][:, 0].mean())
    for size, line in found:
        print("%.3f m2  z %.2f..%.2f  angle %.0f..%.0f  %d points" % (size, line[:, 0].min(), line[:, 0].max(), line[:, 1].min(), line[:, 1].max(), len(line)))
    (MODELS / "b17_windows.json").write_text(json.dumps({"windows": [[[round(float(z), 4), round(float(a), 2)] for z, a in line] for _, line in found]}, separators=(",", ":")))


if __name__ == "__main__":
    main()

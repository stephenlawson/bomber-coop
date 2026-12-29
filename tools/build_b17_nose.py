"""Gives the B-17's nose the staggered cheek guns of the B-17G.

    python tools/build_b17_nose.py [folder with the untouched files]

The downloaded model has the same bulged gun window on both sides, opposite each
other. This takes both off, closes the skin behind them and pushes out two new
bulges: the left one forward, the right one further back. It also cuts the nose's
windows anew and paints over the ones that are gone.

Run it once after prepare_models.py. It works on its results in assets/: b17.glb,
hull_shape.json and the b17_hull textures, and writes b17_nose.json for
scripts/b17_nose.gd. Needs numpy and Pillow. Nothing happens the second time,
unless you name a folder with the files as prepare_models.py left them.
"""
import json, math, sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from prepare_models import MODELS, TEXTURES, Glb, Shape, write_glb

# Everything on the sides is placed by z (along the plane) and y (up), in meters.
# bulge: where the slanted front starts, where it ends, where the bulge ends, how
# far out it is at the last two, its bottom and top.
# windows: from z, to z, from y, to y, how round the corners are.
SIDES = {
    "left": {"bulge": (-11.12, -10.90, -10.34, 1.115, 1.068, -0.05, 0.69), "windows": [
        (-11.335, -11.165, 0.130, 0.500, 0.065),           # before the gun
        (-11.075, -10.945, 0.425, 0.505, 0.018),           # two small panes above it
        (-11.070, -10.945, 0.535, 0.610, 0.018),
        (-10.850, -10.410, 0.060, 0.570, 0.055),           # beside it
        (-10.170, -9.815, 0.070, 0.535, 0.075)]},          # the navigator's
    "right": {"bulge": (-10.52, -10.29, -9.79, 1.240, 1.150, -0.08, 0.605), "windows": [
        (-11.310, -10.930, 0.110, 0.520, 0.075),
        (-10.470, -10.335, 0.365, 0.435, 0.018),
        (-10.465, -10.335, 0.465, 0.530, 0.018),
        (-10.235, -9.850, 0.030, 0.500, 0.055)]},
}
CEILING = (-11.270, -11.030, -0.125, 0.125, 0.045)          # z and x
DOME = (-10.672, 0.188)                                     # the navigator's star dome: z, how wide
REGION = (-11.45, -9.62, -0.22, 0.86)                       # the skin made anew: z, y
REPAINT = -9.42                                             # windows further forward than this are cut anew
STEP, ROUND = 0.02, 144                                     # the tables for the game: how fine, and steps round
LOW, HIGH = -0.20, 53                                       # the lowest y in them, and how many


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def least(a, b, k):
    """The smaller of two, with a rounded edge where they meet."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1.0 - h) + a * h - k * h * (1.0 - h)


def outside(box, u, v):
    """How far outside a rectangle with round corners. Negative is inside."""
    a, b, c, d, r = box
    x = np.abs(u - (a + b) / 2) - (b - a) / 2 + r
    y = np.abs(v - (c + d) / 2) - (d - c) / 2 + r
    return np.hypot(np.maximum(x, 0), np.maximum(y, 0)) + np.minimum(np.maximum(x, y), 0) - r


class Bent:
    """A smooth surface through known points: (z, y) -> values."""
    def __init__(self, at, values):
        self.at, n = at, len(at)
        flat = np.column_stack([np.ones(n), at])
        k = self._kernel(at)
        whole = np.block([[k, flat], [flat.T, np.zeros((3, 3))]])
        self.w = np.linalg.solve(whole, np.vstack([values, np.zeros((3, values.shape[1]))]))

    def _kernel(self, p):
        d = np.sqrt(((p[:, None] - self.at[None]) ** 2).sum(2))
        return d ** 3

    def __call__(self, p):
        p = np.atleast_2d(p)
        return np.vstack([np.column_stack([self._kernel(q), np.ones(len(q)), q]) @ self.w for q in np.array_split(p, len(p) // 4000 + 1)])


def pushed(name, base, z, y):
    """How far from the middle the new skin is, given how far the plain one is."""
    front, corner, back, out, end, low, high = SIDES[name]["bulge"]
    start = SIDES[name]["foot"]
    slant = start + (z - front) / (corner - front) * (out - start)
    side = out + (z - corner) / (back - corner) * (end - out) - 0.10 * (y - (low + high) / 2) ** 2
    top = least(slant, side, 0.022)
    closed = smooth(low, low + 0.085, y) * (1.0 - smooth(high - 0.085, high, y)) * (1.0 - smooth(back - 0.05, back, z))
    more = top - base
    more = 0.5 * (more + np.sqrt(more * more + 0.00012)) * smooth(front - 0.03, front + 0.02, z)
    return base + np.maximum(more, 0.0) * closed


def refine(points, uvs, triangles, base, name, side):
    """Cuts the triangles in the region into small ones, whose corners lie on the smooth skin."""
    front, _, back, _, _, low, high = SIDES[name]["bulge"]
    flat = [(p[2], p[1]) for p in points]
    halves = {}

    def split(a, b):
        key = (min(a, b), max(a, b))
        if key not in halves:
            halves[key] = None
            z, y = (flat[a][0] + flat[b][0]) / 2, (flat[a][1] + flat[b][1]) / 2
            near = front - 0.06 < z < back + 0.05 and low - 0.04 < y < high + 0.04
            if REGION[0] < z < REGION[1] and REGION[2] < y < REGION[3] and math.dist(flat[a], flat[b]) > (0.017 if near else 0.05):
                x, u, v = base((z, y))[0]
                halves[key] = len(points)
                points.append((x * side, y, z)); uvs.append((u, v)); flat.append((z, y))
        return halves[key]

    while True:
        out, cut = [], False
        for a, b, c in triangles:
            ab, bc, ca = split(a, b), split(b, c), split(c, a)
            many = sum(m is not None for m in (ab, bc, ca))
            cut |= many > 0
            if many == 0:
                out.append((a, b, c))
            elif many == 3:
                out += [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
            else:
                while ab is None or (many == 2 and bc is None):      # turn it so that the first edge is cut
                    a, b, c, ab, bc, ca = b, c, a, bc, ca, ab
                if many == 1:
                    out += [(a, ab, c), (ab, b, c)]
                else:
                    out += [(ab, b, bc), (a, ab, bc), (a, bc, c)]
        triangles = out
        if not cut:
            return triangles


def close_hole(loop, points):
    """Triangles that fill a ring of corners, seen from the side."""
    flat = [np.array((points[i][2], points[i][1])) for i in loop]
    turn = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    ring = list(range(len(loop)))
    if sum(turn((0, 0), flat[i], flat[(i + 1) % len(loop)]) for i in ring) < 0:
        ring.reverse()
    out = []
    while len(ring) > 3:
        best = None
        for k in range(len(ring)):
            a, b, c = ring[k - 1], ring[k], ring[(k + 1) % len(ring)]
            area = turn(flat[a], flat[b], flat[c])
            if area < -1e-9 or any(all(turn(flat[p], flat[q], flat[i]) >= 0 for p, q in ((a, b), (b, c), (c, a))) for i in ring if i not in (a, b, c)):
                continue
            size = math.dist(flat[a], flat[c])
            if best is None or size < best[0]:
                best = (size, k, (a, b, c))
        out.append(best[2])
        ring.pop(best[1])
    return [tuple(loop[i] for i in t) for t in out + [tuple(ring)]]


def groups(uvs, points, index):
    """Which connected piece every triangle belongs to."""
    parent = list(range(len(points)))

    def top(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    seen = {}
    for i, (p, u) in enumerate(zip(points, uvs)):
        key = tuple(round(v, 4) for v in (*p, *u))
        parent[top(i)] = top(seen.setdefault(key, i))
    for a, b, c in index:
        parent[top(b)] = top(a)
        parent[top(c)] = top(a)
    return [top(t[0]) for t in index]


def rebuild(s):
    """The hull with new skin on both sides of the nose."""
    points, uvs = [tuple(p) for p in s.points], [tuple(u) for u in s.uvs]
    index = [tuple(s.index[k:k + 3]) for k in range(0, len(s.index), 3)]
    piece = groups(uvs, points, index)
    pieces = defaultdict(list)
    for k, p in enumerate(piece):
        pieces[p] += index[k]
    old = []
    for p, corners in pieces.items():
        spots = np.array([points[i] for i in corners])
        if spots[:, 2].max() < -10.3 and np.abs(spots[:, 0]).min() > 0.7 and len(corners) > 300:
            old.append(p)
    if len(old) != 2:
        return None
    index = [t for t, p in zip(index, piece) if p not in old]
    normals = [tuple(n) for n in s.normals]
    touched = set()
    for name, side in (("left", -1), ("right", 1)):
        near = lambda i: points[i][0] * side > 0.3
        # The edge of the hole: edges with a triangle on one side only.
        spot, first = {}, {}
        for t in index:
            for i in t:
                first[i] = spot.setdefault(tuple(round(v, 3) for v in points[i]), i)
        edges = defaultdict(int)
        for t in index:
            t = [first[i] for i in t]
            if near(t[0]) and points[t[0]][2] < -9.7 and len(set(t)) == 3:
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    edges[frozenset((t[a], t[b]))] += 1
        ends = defaultdict(list)
        for e, n in edges.items():
            if n == 1 and all(-11.43 < points[i][2] < -10.35 and -0.05 < points[i][1] < 0.85 for i in e):
                a, b = e
                ends[a].append(b); ends[b].append(a)
        # From the back both ways, to where the band round the glass covers it.
        start = max(ends, key=lambda i: points[i][2])
        chains = []
        for way in ends[start]:
            chain = [start, way]
            while points[chain[-1]][2] > -11.395:
                chain.append(next(i for i in ends[chain[-1]] if i != chain[-2]))
            chains.append(chain)
        loop = chains[0][::-1] + chains[1][1:]
        print(f"   {name}: a hole with {len(loop)} corners")
        ring = {}
        for i in loop:
            z, y = points[i][2], points[i][1]
            ring[(round(z, 4), round(y, 4))] = (points[i][0] * side, *uvs[i])
        known = dict(ring)
        for t in index:
            for i in t:
                x, y, z = points[i]
                if x * side > 0.3 and REGION[0] + 0.02 < z < REGION[1] + 0.5 and REGION[2] - 0.2 < y < REGION[3] + 0.15:
                    known.setdefault((round(z, 4), round(y, 4)), (x * side, *uvs[i]))
        base = Bent(np.array(list(known)), np.array(list(known.values())))
        SIDES[name]["base"] = base
        front, _, _, _, _, low, high = SIDES[name]["bulge"]
        SIDES[name]["foot"] = float(base((front, (low + high) / 2))[0][0])
        patch = close_hole(loop, points)
        inside = [k for k, t in enumerate(index) if near(t[0]) and any(REGION[0] < points[i][2] < REGION[1] and REGION[2] < points[i][1] < REGION[3] for i in t)]
        mine = [index[k] for k in inside]
        gone = set(inside)
        index = [t for k, t in enumerate(index) if k not in gone]
        out = []
        for t in patch:                      # facing outwards
            a, b, c = (np.array(points[i]) for i in t)
            out.append(t if np.cross(b - a, c - a)[0] * side > 0 else (t[0], t[2], t[1]))
        mine = refine(points, uvs, mine + out, base, name, side)
        index += mine
        many = len(points)
        normals += [None] * (many - len(normals))
        spots = sorted({i for t in mine for i in t if REGION[0] < points[i][2] < REGION[1] and REGION[2] < points[i][1] < REGION[3]})
        z, y = np.array([points[i][2] for i in spots]), np.array([points[i][1] for i in spots])
        far = lambda z, y: pushed(name, base(np.column_stack([z, y]))[:, 0], z, y)
        x, tiny = far(z, y), 0.004
        dz, dy = (far(z + tiny, y) - far(z - tiny, y)) / tiny / 2, (far(z, y + tiny) - far(z, y - tiny)) / tiny / 2
        long = np.sqrt(1 + dz * dz + dy * dy)
        for k, i in enumerate(spots):
            if i >= len(s.points) or abs(x[k] - abs(points[i][0])) > 0.0005:
                normals[i] = (side / long[k], -dy[k] / long[k], -dz[k] / long[k])
            points[i] = (float(x[k]) * side, points[i][1], points[i][2])
        touched |= {i for t in mine for i in t}
    out = Shape()
    out.add(points, normals, uvs, [i for t in index for i in t])
    return out


def places(s, size):
    """Which spot of the nose every pixel of the hull's textures is on."""
    where = np.full((size, size, 3), np.nan, np.float32)
    points, uvs = np.array(s.points), np.array(s.uvs) % 1.0 * size
    for t in np.array(s.index).reshape(-1, 3):
        p = points[t]
        if p[:, 2].min() > REPAINT + 0.3 or p[:, 1].max() < -0.4:
            continue
        a, b, c = uvs[t]
        low, high = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 3, np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 3
        whole = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(whole) < 1e-9 or (high - low).max() > 900:
            continue
        x, y = np.meshgrid(np.arange(low[0], high[0]) + 0.5, np.arange(low[1], high[1]) + 0.5)
        v = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / whole
        w = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / whole
        u = 1 - v - w
        edge = 2.0 / max(1.0, math.sqrt(abs(whole)))        # a bit over the edge, for the seams
        for tight in (True, False):
            hit = np.minimum(np.minimum(u, v), w) >= (0.0 if tight else -edge)
            yy, xx = np.nonzero(hit)
            tx, ty = xx + low[0], yy + low[1]
            fine = (tx >= 0) & (ty >= 0) & (tx < size) & (ty < size)
            tx, ty, yy, xx = tx[fine], ty[fine], yy[fine], xx[fine]
            if not tight:
                free = np.isnan(where[ty, tx, 0])
                tx, ty, yy, xx = tx[free], ty[free], yy[free], xx[free]
            where[ty, tx] = u[yy, xx, None] * p[0] + v[yy, xx, None] * p[1] + w[yy, xx, None] * p[2]
    return where


def cut(where):
    """How far outside the nearest window each spot is."""
    x, y, z = where[..., 0], where[..., 1], where[..., 2]
    far = np.full(x.shape, 9.0, np.float32)
    for name, side in (("left", -1), ("right", 1)):
        here = (x * side > 0.45) & (y < 0.95)
        for box in SIDES[name]["windows"]:
            far = np.where(here, np.minimum(far, outside(box, z, y)), far)
    above = (y > 0.8) & (np.abs(x) < 0.5)
    far = np.where(above, np.minimum(far, outside(CEILING, z, x)), far)
    return np.where(above, np.minimum(far, np.hypot(z - DOME[0], x) - DOME[1]), far)


def paint(s, source):
    glass = Image.open(source["b17_hull_glass.png"]).convert("L")
    where = places(s, glass.width)
    mine = ~np.isnan(where[..., 0]) & (where[..., 2] < REPAINT)
    # Not the windscreen, whose foot is above the second window.
    mine &= (where[..., 1] < 0.64) & (np.abs(where[..., 0]) > 0.5) | (where[..., 2] < -10.3)
    old = np.array(glass)
    new = np.clip(127.5 - cut(where) * 127.5 / 0.010, 0, 255)
    Image.fromarray(np.where(mine, new, old).astype(np.uint8)).save(TEXTURES / "b17_hull_glass.png")
    # Paint over the windows that are gone, and their frames.
    gone = Image.fromarray(np.where(mine, old, 0).astype(np.uint8)).filter(ImageFilter.MaxFilter(23))
    rng = np.random.default_rng(17)
    for kind in ("color", "rough", "normal"):
        image = Image.open(source[f"b17_hull_{kind}.jpg"]).convert("RGB")
        size = image.width
        over = np.array(gone.resize((size, size)).filter(ImageFilter.GaussianBlur(5)), np.float32)[..., None] / 255
        seen = np.array(image, np.float32)
        spot = np.array(Image.fromarray((mine & (where[..., 1] > 0.0) & (where[..., 1] < 0.55) & (old < 5)).astype(np.uint8) * 255).resize((size, size))) > 200
        plain = np.array([128.0, 128.0, 255.0]) if kind == "normal" else np.median(seen[spot], axis=0)
        cloud = Image.fromarray(rng.integers(0, 255, (size // 24, size // 24), np.uint8)).resize((size, size), Image.BICUBIC)
        cloud = (np.array(cloud, np.float32)[..., None] / 255 - 0.5) * (0.0 if kind == "normal" else 0.10)
        Image.fromarray(np.clip(seen * (1 - over) + plain * (1 + cloud) * over, 0, 255).astype(np.uint8)).save(TEXTURES / f"b17_hull_{kind}.jpg", quality=92)
        print(f"   b17_hull_{kind}.jpg: painted {int((over > 0.5).sum())} pixels over with {plain.round()}")


def measure(s, shape):
    """The skin of the nose as a fine table, and as rows for hull_shape.json."""
    rows, first, step = shape["rows"], shape["first"], shape["step"]
    points, index = np.array(s.points), np.array(s.index).reshape(-1, 3)
    index = index[points[index][:, :, 2].min(1) < -9.3]
    corners = points[index]

    def coarse(z, k, many):
        along = min(max((z - first) / step, 0), len(rows) - 1.001)
        a, b, w = rows[int(along)], rows[int(along) + 1], along % 1
        i = k * 72 / many
        near = lambda r: r["r"][int(i) % 72] * (1 - i % 1) + r["r"][(int(i) + 1) % 72] * (i % 1)
        return near(a) * (1 - w) + near(b) * w, a["y"] * (1 - w) + b["y"] * w

    def ring(z, many):
        out = [coarse(z, k, many)[0] for k in range(many)]
        middle = coarse(z, 0, many)[1]
        t = corners[(corners[:, :, 2].min(1) < z) & (corners[:, :, 2].max(1) > z)]
        best = [0.0] * many
        for tri in t:
            ends = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                p, q = tri[a], tri[b]
                if (p[2] - z) * (q[2] - z) < 0:
                    w = (z - p[2]) / (q[2] - p[2])
                    ends.append((p[:2] + w * (q[:2] - p[:2]) - (0, middle)))
            if len(ends) != 2:
                continue
            p, q = ends
            turns = [math.atan2(e[0], e[1]) for e in ends]
            if abs(turns[0] - turns[1]) > 1 or min(abs(v) for v in turns) > 2.6:
                continue
            for k in range(math.ceil((min(turns) + math.pi) / math.tau * many), math.floor((max(turns) + math.pi) / math.tau * many) + 1):
                a = k / many * math.tau - math.pi
                way = (math.sin(a), math.cos(a))
                d = q - p
                bottom = way[0] * d[1] - way[1] * d[0]
                if abs(bottom) > 1e-9:
                    r = (p[0] * d[1] - p[1] * d[0]) / bottom
                    if r < 1.5:
                        best[k % many] = max(best[k % many], r)
        for k in range(many):
            turned = abs(k / many * math.tau - math.pi)
            if math.radians(34) < turned < math.radians(128) and best[k] > 0.4:
                out[k] = best[k]
        return out

    # The fine table looks at the old rows too, so it comes first.
    count = round((-9.66 + 11.42) / STEP) + 1
    fine = [[round(r, 4) for r in ring(-11.42 + k * STEP + 0.0007, ROUND)] for k in range(count)]
    for k, row in enumerate(rows):
        z = first + k * step
        if not -11.45 < z < REPAINT:
            continue
        row["r"] = [round(r, 3) for r in ring(z + 0.0007, 72)] if z < -9.65 else row["r"]
        glass = ""
        for i in range(72):
            a = i / 72 * math.tau - math.pi
            spot = np.array([math.sin(a) * row["r"][i], row["y"] + math.cos(a) * row["r"][i], z])
            glass += "1" if cut(spot) < 0 else row["glass"][i] if spot[1] < -0.3 else "0"
        row["glass"] = glass
    (MODELS / "hull_shape.json").write_text(json.dumps(shape, separators=(",", ":")))
    game = {"first": -11.42, "step": STEP, "around": ROUND, "r": fine, "ceiling": CEILING, "dome": DOME, "low": LOW, "high": HIGH}
    for name in SIDES:
        # The same skin once more: how far to the side it is, by z and y.
        z, y = np.meshgrid(-11.42 + np.arange(count) * STEP, LOW + np.arange(HIGH) * STEP, indexing="ij")
        x = pushed(name, SIDES[name]["base"](np.column_stack([z.ravel(), y.ravel()]))[:, 0], z.ravel(), y.ravel())
        game[name] = {"bulge": SIDES[name]["bulge"], "windows": SIDES[name]["windows"], "x": [round(float(v), 4) for v in x]}
    (MODELS / "b17_nose.json").write_text(json.dumps(game, separators=(",", ":")))
    print(f"b17_nose.json: {count} rings")


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    names = ["b17.glb", "hull_shape.json"] + [f"b17_hull_{k}" for k in ("color.jpg", "rough.jpg", "normal.jpg", "glass.png")]
    source = {n: folder / n if folder else (TEXTURES if "hull_" in n and n != "hull_shape.json" else MODELS) / n for n in names}
    shapes = {}
    for _, material, *mesh in Glb(source["b17.glb"]).parts(lambda p, w: p):
        shapes.setdefault(material, Shape()).add(*mesh)
    hull = rebuild(shapes["b17_hull"])
    if hull is None:
        sys.exit("The nose has been rebuilt already. Run prepare_models.py first, or name a folder with the old files.")
    shapes["b17_hull"] = hull
    paint(hull, source)
    measure(hull, json.loads(source["hull_shape.json"].read_text()))
    write_glb(MODELS / "b17.glb", shapes)

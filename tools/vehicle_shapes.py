"""Shapes of bent and pressed sheet metal, tires, cushions and canvas, for
tools/build_vehicles.py. Needs numpy.

A sheet is an outline with holes, drawn flat and laid on any surface: a function
from (across, up) to a point in meters. Across goes to the right and up goes up as
you look at the outside of it. Everything is in meters, the front is -z.
"""
import math

import numpy as np

from prepare_models import Shape, write_glb

TURN = math.tau
SIMPLE = [False]            # round corners become one cut, for what is only seen from far away


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- flat outlines ----------------------------------------------------------------

def rounded(points, radius, steps=4):
    """An outline with its corners rounded. A radius for all corners or one for each."""
    out, n = [], len(points)
    steps = 1 if SIMPLE[0] else steps
    sizes = [radius] * n if np.isscalar(radius) else radius
    for i in range(n):
        p = np.array(points[i], float)
        a, b = np.array(points[i - 1], float) - p, np.array(points[(i + 1) % n], float) - p
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        a, b = a / la, b / lb
        half = math.acos(np.clip(a @ b, -1, 1)) / 2
        r = sizes[i]
        if r <= 0 or half > 1.55:
            out.append(tuple(p))
            continue
        back = min(r / math.tan(half), la * 0.499, lb * 0.499)
        r = back * math.tan(half)
        middle = p + unit(a + b) * (r / math.sin(half))
        first, last = p + a * back - middle, p + b * back - middle
        angle = math.atan2(first[0] * last[1] - first[1] * last[0], first @ last)
        count = max(1, round(steps * abs(angle) / 1.57))
        for k in range(count + 1):
            t = angle * k / count
            c, s = math.cos(t), math.sin(t)
            out.append((middle[0] + first[0] * c - first[1] * s, middle[1] + first[0] * s + first[1] * c))
    return out


def oblong(x0, y0, x1, y1, radius=0.0, steps=3):
    return rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], radius, steps)


def circle(x, y, r, n=16, ry=None):
    n = min(n, 8) if SIMPLE[0] else n
    return [(x + r * math.cos(TURN * i / n), y + (ry or r) * math.sin(TURN * i / n)) for i in range(n)]


def star(x, y, r, turn=0.0):
    return [(x + (r if i % 2 == 0 else r * 0.382) * math.sin(turn + math.pi * i / 5), y + (r if i % 2 == 0 else r * 0.382) * math.cos(turn + math.pi * i / 5)) for i in range(9, -1, -1)]


def area(p):
    x, y = p[:, 0], p[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


def inset(points, by):
    """The outline moved inward."""
    p = np.array(points, float)
    if area(p) < 0:
        p = p[::-1]
    a, b = unit(p - np.roll(p, 1, 0)), unit(np.roll(p, -1, 0) - p)
    na, nb = np.stack([-a[:, 1], a[:, 0]], 1), np.stack([-b[:, 1], b[:, 0]], 1)
    n = unit(na + nb)
    return p + n * (by / np.maximum((n * na).sum(1), 0.4))[:, None]


def _cross(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def triangulate(outline, holes=()):
    """Cuts an outline with holes into triangles, by clipping ears."""
    rings = [np.array(outline, float)] + [np.array(h, float) for h in holes]
    rings = [r[::-1] if (area(r) < 0) == (i == 0) else r for i, r in enumerate(rings)]
    points = np.concatenate(rings)
    start, ring, others = len(rings[0]), list(range(len(rings[0]))), []
    for r in rings[1:]:
        others.append(list(range(start, start + len(r))))
        start += len(r)
    others.sort(key=lambda h: -points[h][:, 0].max())
    while others:                                  # a bridge from every hole to the outside
        hole = others.pop(0)
        k = int(np.argmax(points[hole][:, 0]))
        hole = hole[k:] + hole[:k]
        m = points[hole[0]]
        loops = [ring, hole] + others
        a = np.concatenate([points[l] for l in loops])
        b = np.concatenate([np.roll(points[l], -1, 0) for l in loops])
        for i in sorted(range(len(ring)), key=lambda i: np.sum((points[ring[i]] - m) ** 2)):
            p = points[ring[i]]
            before, after = points[ring[i - 1]], points[ring[(i + 1) % len(ring)]]
            ok = (_cross(after - p, m - p) > 0 and _cross(m - p, before - p) > 0) if _cross(p - before, after - p) > 0 else not (_cross(before - p, m - p) > 0 and _cross(m - p, after - p) > 0)
            if not ok:
                continue
            d1, d2 = _cross(b - a, m - a), _cross(b - a, p - a)
            d3, d4 = _cross(p - m, a - m), _cross(p - m, b - m)
            if not np.any((d1 * d2 < -1e-16) & (d3 * d4 < -1e-16)):
                ring = ring[:i + 1] + hole + [hole[0]] + ring[i:]
                break
        else:
            raise ValueError("no way out of a hole")
    faces = []

    def worth(i):
        n = len(ring)
        ia, ib, ic = ring[i - 1], ring[i], ring[(i + 1) % n]
        a, b, c = points[ia], points[ib], points[ic]
        size = _cross(b - a, c - a)
        if size <= 1e-13:
            return -1.0
        q = points[ring]
        within = (_cross(b - a, q - a) >= -1e-13) & (_cross(c - b, q - b) >= -1e-13) & (_cross(a - c, q - c) >= -1e-13)
        same = np.array([np.sum((q - w) ** 2, 1) < 1e-18 for w in (a, b, c)]).any(0)
        if np.any(within & ~same):
            return -1.0
        return size / max(np.sum((a - b) ** 2), np.sum((b - c) ** 2), np.sum((c - a) ** 2))

    good = [worth(i) for i in range(len(ring))]
    while len(ring) > 3:
        i = int(np.argmax(good))
        if good[i] < 0:
            good = [worth(k) for k in range(len(ring))]
            i = int(np.argmax(good))
            if good[i] < 0:                        # only lines are left here
                i = min(range(len(ring)), key=lambda k: abs(_cross(points[ring[k]] - points[ring[k - 1]], points[ring[(k + 1) % len(ring)]] - points[ring[k - 1]])))
        faces.append((ring[i - 1], ring[i], ring[(i + 1) % len(ring)]))
        del ring[i], good[i]
        for k in (i - 1, i % len(ring)):
            good[k] = worth(k)
    faces.append(tuple(ring))
    faces = np.array(faces)
    a, b, c = (points[faces[:, k]] for k in range(3))
    return points, faces[np.abs(_cross(b - a, c - a)) > 1e-12]


def flip(p, flat, faces, bow):
    """Swaps the diagonals of neighbors where the other one lies closer to the surface, or
    where both do and it makes better triangles. bow: how far a line is off the surface."""
    faces = [list(f) for f in faces]
    for _ in range(8):
        sides = {}
        for t, f in enumerate(faces):
            for k in range(3):
                sides.setdefault((min(f[k], f[k - 1]), max(f[k], f[k - 1])), []).append(t)
        pairs = []
        for (a, b), pair in sides.items():
            if len(pair) == 2:
                f, g = faces[pair[0]], faces[pair[1]]
                c, d = next(i for i in f if i != a and i != b), next(i for i in g if i != a and i != b)
                if f[(f.index(a) + 1) % 3] != b:
                    a, b = b, a
                pairs.append((a, b, c, d, pair[0], pair[1]))
        if not pairs:
            break
        q = np.array(pairs)
        a, b, c, d = (q[:, k] for k in range(4))
        turn = lambda i, j, k: _cross(flat[j] - flat[i], flat[k] - flat[i])
        size = np.abs(turn(a, b, c)) + np.abs(turn(a, b, d))
        fits = (turn(a, d, c) > 0.02 * size) & (turn(d, b, c) > 0.02 * size)
        now, then = bow(a, b), bow(c, d)
        corner = lambda i, j, k: np.arccos(np.clip((unit(p[j] - p[i]) * unit(p[k] - p[i])).sum(1), -1, 1))
        sharp = corner(c, a, b) + corner(d, a, b) > math.pi + 0.02
        level = np.maximum(now, then) < 0.0012
        want = fits & np.where(level, sharp, then < now * 0.75)
        changed, touched = 0, set()
        for a, b, c, d, t, u in q[want].tolist():
            if t in touched or u in touched:
                continue
            faces[t], faces[u] = [a, d, c], [d, b, c]
            touched.update((t, u))
            changed += 1
        if not changed:
            break
    return np.array(faces)


def lay(outline, holes, on, longest, off):
    """An outline laid on a surface, in triangles small enough to follow it."""
    flat, faces = triangulate(outline, holes)
    spot = lambda q: np.stack(np.broadcast_arrays(*on(q[:, 0], q[:, 1])), -1).astype(float)
    p = spot(flat)
    bow = lambda a, b: np.linalg.norm(spot((flat[a] + flat[b]) / 2) - (p[a] + p[b]) / 2, axis=1)
    faces = flip(p, flat, faces, bow)
    for _ in range(9):
        sides = np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), 1)
        sides, back = np.unique(sides, axis=0, return_inverse=True)
        back = back.reshape(3, -1).T
        half = (flat[sides[:, 0]] + flat[sides[:, 1]]) / 2
        there = spot(half)
        a, b = p[sides[:, 0]], p[sides[:, 1]]
        split = (np.linalg.norm(a - b, axis=1) > longest) | (np.linalg.norm(there - (a + b) / 2, axis=1) > off)
        if not split.any():
            break
        number = np.where(split, len(flat) + np.cumsum(split) - 1, -1)
        flat, p = np.concatenate([flat, half[split]]), np.concatenate([p, there[split]])
        new = []
        for f, s in zip(faces.tolist(), back.tolist()):
            m = [int(number[k]) for k in s]
            count = sum(k >= 0 for k in m)
            if count == 0:
                new.append(f)
            elif count == 3:
                new += [[f[0], m[0], m[2]], [m[0], f[1], m[1]], [m[2], m[1], f[2]], [m[0], m[1], m[2]]]
            else:
                k = next(k for k in range(3) if (m[k] >= 0 and count == 1) or (m[k] < 0 and count == 2))
                x, y, z = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
                if count == 1:
                    new += [[x, m[k], z], [m[k], y, z]]
                else:
                    my, mz = m[(k + 1) % 3], m[(k + 2) % 3]
                    new.append([my, z, mz])
                    new += [[x, y, my], [x, my, mz]] if np.sum((p[x] - p[my]) ** 2) < np.sum((p[y] - p[mz]) ** 2) else [[x, y, mz], [y, my, mz]]
        faces = flip(p, flat, np.array(new), bow)
    e = 1e-4
    across = spot(flat + [e, 0]) - spot(flat - [e, 0])
    up = spot(flat + [0, e]) - spot(flat - [0, e])
    return p, faces, unit(np.cross(across, up))


# --- surfaces to lay things on -------------------------------------------------------

def left(x):       return lambda u, v: (x + 0 * u, v, u)
def right(x):      return lambda u, v: (x + 0 * u, v, -u)
def front(z):      return lambda u, v: (-u, v, z + 0 * u)
def rear(z):       return lambda u, v: (u, v, z + 0 * u)
def top(y):        return lambda u, v: (u, y + 0 * u, -v)


def tilted(at, across, up):
    at, across, up = np.array(at, float), unit(across), unit(up)
    return lambda u, v: tuple(at[k] + across[k] * u + up[k] * v for k in range(3))


# --- a vehicle -----------------------------------------------------------------------

class Vehicle:
    """Parts by the name of their paint. far leaves out what cannot be seen from 200 m."""

    def __init__(self, far=False):
        SIMPLE[0] = far
        self.far, self.parts, self.places = far, [], [(np.eye(3), np.zeros(3))]

    def at(self, move=(0, 0, 0), x=0.0, y=0.0, z=0.0, mirror=False):
        """Use with "with": moves and turns (in radians) what is made inside it."""
        (ca, sa), (cb, sb), (cc, sc) = ((math.cos(a), math.sin(a)) for a in (x, y, z))
        turn = np.array([[cb, 0, sb], [0, 1, 0], [-sb, 0, cb]]) @ np.array([[1, 0, 0], [0, ca, -sa], [0, sa, ca]]) @ np.array([[cc, -sc, 0], [sc, cc, 0], [0, 0, 1]])
        if mirror:
            turn = np.diag([-1.0, 1, 1]) @ turn
        return _Place(self, turn, np.array(move, float) * ([-1, 1, 1] if mirror else 1))

    def both(self):
        """The same on the left and on the right: for _ in car.both(). Build the +x side."""
        for mirror in (False, True):
            with self.at(mirror=mirror):
                yield -1 if mirror else 1

    def put(self, look, p, faces, smooth=42.0, closed=True, dirt=0.0, wear=0.0, small=False, keep=False):
        turn, move = self.places[-1]
        p = np.asarray(p, float) @ turn.T + move
        faces = np.asarray(faces, int)
        if np.linalg.det(turn) < 0:
            faces = faces[:, ::-1]
        if closed:
            m = p - p.mean(0)
            if np.einsum("ij,ij->i", m[faces[:, 0]], np.cross(m[faces[:, 1]], m[faces[:, 2]])).sum() < 0:
                faces = faces[:, ::-1]
        if self.far and not keep:
            size = np.sort(np.ptp(p, 0))
            if small or size[2] < 0.30 or size[1] < 0.05:
                return
        self.parts.append([look, p, faces, smooth, dirt, wear])

    # Pressed sheets and what is painted on them.

    def sheet(self, look, on, outline, holes=(), thick=0.006, longest=0.30, off=0.004, bead=0.0, smooth=42.0, back=True, **more):
        if self.far:
            longest, off, bead = max(longest * 3, 0.9), max(off * 6, 0.03), 0.0
        p, f, n = lay(outline, holes, on, longest, off)
        if self.far and not back:
            self.put(look, p, f, smooth, False, **more)
            return
        q, count = p - n * thick, len(p)
        edges = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
        have = {(int(a), int(b)) for a, b in edges}
        rim = [(a, b) for a, b in have if (b, a) not in have]
        rims = [t for a, b in rim for t in ((b, a, a + count), (b, a + count, b + count))]
        self.put(look, np.concatenate([p, q]), np.concatenate([f, f[:, ::-1] + count, np.array(rims)]), smooth, False, **more)
        if bead:
            self.bead(look, on, outline, bead, lift=-thick / 2, **more)

    def skin(self, look, on, across, up, thick=0.007, **more):
        """A sheet with no holes, laid out in rows, for hoods and other long bends."""
        if self.far:
            across, up = [across[i] for i in range(0, len(across), 2)], [up[0], up[len(up) // 2], up[-1]]
        u, v = np.meshgrid(np.array(across, float), np.array(up, float))
        p = np.stack(np.broadcast_arrays(*on(u.reshape(-1), v.reshape(-1))), -1).reshape(len(up), len(across), 3)
        self.grid(look, p, thick, smooth=50, **more)

    def bead(self, look, on, line, radius, sides=6, lift=0.0, closed=True, **more):
        """A rolled edge along a line on a surface."""
        q = np.array(line, float)
        e = 1e-4
        spot = lambda q: np.stack(np.broadcast_arrays(*on(q[:, 0], q[:, 1])), -1).astype(float)
        n = unit(np.cross(spot(q + [e, 0]) - spot(q - [e, 0]), spot(q + [0, e]) - spot(q - [0, e])))
        self.tube(look, spot(q) + n * lift, radius, sides, closed=closed, **more)

    def mark(self, look, on, outline, holes=(), lift=0.0025, longest=0.12, off=0.0015, **more):
        """Paint on a surface, or a dark gap in it."""
        if self.far:
            longest, off = 0.6, 0.01
            more.setdefault("keep", False)
        p, f, n = lay(outline, holes, on, longest, off)
        self.put(look, p + n * (lift * (3 if self.far else 1)), f, 60, False, **more)

    def gap(self, look, on, line, wide=0.006, lift=0.0015, closed=False):
        """A thin line on a surface, such as the gap round a door."""
        if self.far:
            return
        q = np.array(line, float)
        a = unit(np.roll(q, -1, 0) - q)
        b = np.roll(a, 1, 0)
        if not closed:
            a[-1], b[0] = b[-1], a[0]
        n = unit(np.stack([-(a + b)[:, 1], (a + b)[:, 0]], 1)) * wide / 2
        e = 1e-4
        spot = lambda q: np.stack(np.broadcast_arrays(*on(q[:, 0], q[:, 1])), -1).astype(float)
        up = unit(np.cross(spot(q + [e, 0]) - spot(q - [e, 0]), spot(q + [0, e]) - spot(q - [0, e]))) * lift
        p, m = np.concatenate([spot(q + n) + up, spot(q - n) + up]), len(q)
        faces = [t for i in range(m - (not closed)) for j in [(i + 1) % m] for t in ((i, i + m, j + m), (i, j + m, j))]
        self.put(look, p, faces, 60, False)

    def write(self, look, on, text, x, y, high, wide=None, stroke=None, **more):
        """Block letters, x is their middle and y their lower edge."""
        wide = wide or high * 0.56
        stroke = stroke or high * 0.17
        gap = wide * 0.34
        full = len(text) * (wide + gap) - gap
        for i, letter in enumerate(text):
            for shape in LETTERS.get(letter, []):
                line = np.array(shape, float) * [wide - stroke, high - stroke] + [x - full / 2 + i * (wide + gap) + stroke / 2, y + stroke / 2]
                closed = shape[0] == shape[-1] and len(shape) > 2
                self._stroke(look, on, line[:-1] if closed else line, stroke, closed, **more)

    def _stroke(self, look, on, q, wide, closed, fine=0.0, lift=0.0025, **more):
        if fine:                                   # short pieces, to follow a round tank
            ends = np.concatenate([q, q[:1]]) if closed else q
            q = [a + (b - a) * k / n for a, b in zip(ends, ends[1:]) for n in [max(math.ceil(abs(b[1] - a[1]) / fine), 1)] for k in range(n)]
            q = np.array(q if closed else q + [ends[-1]])
        a = unit(np.roll(q, -1, 0) - q)
        b = np.roll(a, 1, 0)
        if not closed:
            a[-1], b[0] = b[-1], a[0]
            q = q.copy()
            q[0] -= a[0] * wide / 2
            q[-1] += a[-1] * wide / 2
        na, nb = np.stack([-a[:, 1], a[:, 0]], 1), np.stack([-b[:, 1], b[:, 0]], 1)
        n = unit(na + nb)
        n = n * (wide / 2 / np.maximum((n * na).sum(1), 0.5))[:, None]
        e = 1e-4
        spot = lambda q: np.stack(np.broadcast_arrays(*on(q[:, 0], q[:, 1])), -1).astype(float)
        up = unit(np.cross(spot(q + [e, 0]) - spot(q - [e, 0]), spot(q + [0, e]) - spot(q - [0, e]))) * lift
        p, m = np.concatenate([spot(q + n) + up, spot(q - n) + up]), len(q)
        faces = [t for i in range(m - (not closed)) for j in [(i + 1) % m] for t in ((i, i + m, j + m), (i, j + m, j))]
        self.put(look, p, faces, 60, False, small=True, **more)

    # Solid things.

    def box(self, look, middle, size, bevel=0.0, x=0.0, y=0.0, z=0.0, **more):
        h = np.array(size, float) / 2
        with self.at(middle, x, y, z):
            if bevel <= 0 or self.far:
                p = np.array([[i, j, k] for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]) * h
                f = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
                self.put(look, p, f, 30, **more)
                return
            b = min(bevel, h.min() * 0.95)
            p, f, number = [], [], {}
            for s in [(i, j, k) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]:
                for axis in range(3):
                    number[s, axis] = len(p)
                    p.append([s[a] * (h[a] - (0 if a == axis else b)) for a in range(3)])
            for axis in range(3):
                u, v = [a for a in range(3) if a != axis]
                for side in (-1, 1):
                    def corner(su, sv, on=axis):
                        s = [0, 0, 0]
                        s[axis], s[u], s[v] = side, su, sv
                        return number[tuple(s), on]
                    quad = [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)]
                    f += [(quad[0], quad[1], quad[2]), (quad[0], quad[2], quad[3])]
                for su in (-1, 1):                 # the edges along this axis
                    for sv in (-1, 1):
                        ends = []
                        for side in (-1, 1):
                            s = [0, 0, 0]
                            s[axis], s[u], s[v] = side, su, sv
                            ends.append((number[tuple(s), u], number[tuple(s), v]))
                        f += [(ends[0][0], ends[0][1], ends[1][1]), (ends[0][0], ends[1][1], ends[1][0])]
            for s in [(i, j, k) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]:
                f.append((number[s, 0], number[s, 1], number[s, 2]))
            p = np.array(p)
            f = np.array([t if np.cross(p[t[1]] - p[t[0]], p[t[2]] - p[t[0]]) @ p[list(t)].mean(0) > 0 else t[::-1] for t in f])
            self.put(look, p, f, 58, **more)

    def block(self, look, on, outline, deep, bevel=0.004, **more):
        """A flat shape with some thickness behind it and bevelled edges."""
        p = np.array(outline, float)
        p = p[::-1] if area(p) < 0 else p
        spot = lambda q: np.stack(np.broadcast_arrays(*on(q[:, 0], q[:, 1])), -1).astype(float)
        n = np.cross(spot(p[:1] + [1, 0]) - spot(p[:1]), spot(p[:1] + [0, 1]) - spot(p[:1]))[0]
        n = unit(n)
        if bevel <= 0 or self.far:
            rings = [(p, 0.0), (p, -deep)]
        else:
            q = inset(p, bevel)
            rings = [(q, 0.0), (p, -bevel), (p, bevel - deep), (q, -deep)]
        m, points, faces = len(p), [], []
        for flat, z in rings:
            points.append(spot(flat) + n * z)
        for r in range(len(rings) - 1):
            for i in range(m):
                j = (i + 1) % m
                faces += [(r * m + i, (r + 1) * m + i, (r + 1) * m + j), (r * m + i, (r + 1) * m + j, r * m + j)]
        _, cap = triangulate(rings[0][0])
        faces += [tuple(t) for t in cap] + [tuple(t[::-1] + (len(rings) - 1) * m) for t in cap]
        self.put(look, np.concatenate(points), faces, 50, **more)

    def tube(self, look, path, radius, sides=8, closed=False, caps=True, **more):
        p = np.array(path, float)
        m = len(p)
        if self.far and np.max(radius) < 0.022 and not more.get("keep"):
            return
        sides = 4 if self.far else sides
        ahead = unit(np.roll(p, -1, 0) - p)
        behind = np.roll(ahead, 1, 0)
        if not closed:
            ahead[-1], behind[0] = behind[-1], ahead[0]
        t = unit(ahead + behind)
        side = unit(np.cross(t[0], [0.0, 1, 0] if abs(t[0][1]) < 0.9 else [1.0, 0, 0]))
        rings = []
        r = np.broadcast_to(radius, (m,))
        frames = []
        for i in range(m):
            side = unit(side - t[i] * (side @ t[i]))
            frames.append((side, np.cross(t[i], side)))
        if closed:                                 # spread the twist, so the ends meet
            last = unit(frames[-1][0] - t[0] * (frames[-1][0] @ t[0]))
            twist = math.atan2(last @ frames[0][1], last @ frames[0][0])
        for i in range(m):
            a, b = frames[i]
            for k in range(sides):
                w = TURN * (k + 0.5) / sides - (twist * i / m if closed else 0)
                rings.append(p[i] + (a * math.cos(w) + b * math.sin(w)) * r[i])
        faces = []
        for i in range(m - (not closed)):
            j = (i + 1) % m
            for k in range(sides):
                l = (k + 1) % sides
                faces += [(i * sides + k, i * sides + l, j * sides + l), (i * sides + k, j * sides + l, j * sides + k)]
        if not closed and caps:
            for k in range(1, sides - 1):
                faces += [(0, k + 1, k), ((m - 1) * sides, (m - 1) * sides + k, (m - 1) * sides + k + 1)]
        self.put(look, rings, faces, 50, **more)

    def rod(self, look, a, b, radius, sides=8, **more):
        self.tube(look, [a, b], radius, sides, **more)

    def beam(self, look, path, profile, up=(0, 1, 0), **more):
        """A profile (across, up) pushed along a path, such as a frame rail or a bumper."""
        p, q = np.array(path, float), np.array(profile, float)
        ahead = unit(np.diff(p, axis=0))
        points, m = [], len(q)
        for i in range(len(p)):
            a, b = ahead[max(i - 1, 0)], ahead[min(i, len(ahead) - 1)]
            t = unit(a + b)
            side = unit(np.cross(a, up))
            over = np.cross(side, a)
            for u, v in q:                         # cut off square to the bend
                w = side * u + over * v
                points.append(p[i] + w - a * (w @ t) / (a @ t))
        faces = [t for i in range(len(p) - 1) for k in range(m) for l in [(k + 1) % m]
                 for t in ((i * m + k, i * m + l, (i + 1) * m + l), (i * m + k, (i + 1) * m + l, (i + 1) * m + k))]
        _, cap = triangulate(q)
        faces += [tuple(t) for t in cap] + [tuple(t[::-1] + (len(p) - 1) * m) for t in cap]
        n = len(p) * m
        if area(q) < 0:                            # triangulate turned it around
            faces[-2 * len(cap):] = [tuple(m - 1 - np.array(t)) for t in cap] + [tuple(m - 1 - t[::-1] + n - m) for t in cap]
        self.put(look, points, faces, 35, **more)

    def lathe(self, look, line, at=(0, 0, 0), axis=(0, 1, 0), sides=16, smooth=42.0, ring=False, squash=1.0, **more):
        """An outline (distance from the axis, place along it) spun round. Goes out from the
        axis at the back, along the outside, and in again at the front."""
        axis = unit(axis)
        a = unit(np.cross(axis, [0.0, 1, 0] if abs(axis[1]) < 0.9 else [0.0, 0, 1]))
        b = np.cross(axis, a) * squash
        sides = min(sides, 8) if self.far else sides
        points, faces, rows = [], [], []
        for r, h in line:
            if r < 1e-6:
                rows.append([len(points)] * sides)
                points.append(np.array(at) + axis * h)
            else:
                rows.append(list(range(len(points), len(points) + sides)))
                points += [np.array(at) + axis * h + (a * math.cos(TURN * k / sides) + b * math.sin(TURN * k / sides)) * r for k in range(sides)]
        if ring:
            rows.append(rows[0])
        for low, high in zip(rows, rows[1:]):
            for k in range(sides):
                l = (k + 1) % sides
                faces += [t for t in ((low[k], low[l], high[l]), (low[k], high[l], high[k])) if len(set(t)) == 3]
        self.put(look, points, faces, smooth, False, **more)

    def pillow(self, look, middle, size, power=3.0, rows=6, sides=12, flat=None, x=0.0, y=0.0, z=0.0, **more):
        """Something stuffed: a cushion, a bag, a roll of canvas."""
        flat = flat or power
        rows, sides = (3, 6) if self.far else (rows, sides)
        bend = lambda t, n: np.sign(t) * np.abs(t) ** (2 / n)
        points, faces = [[0, -0.5, 0]], []
        for r in range(1, rows):
            v = math.pi * (r / rows - 0.5)
            for k in range(sides):
                w = TURN * (k + 0.5) / sides
                points.append([bend(math.cos(v), flat) * bend(math.cos(w), power) / 2, bend(math.sin(v), flat) / 2, bend(math.cos(v), flat) * bend(math.sin(w), power) / 2])
        points.append([0, 0.5, 0])
        for k in range(sides):
            l = (k + 1) % sides
            faces += [(0, 1 + k, 1 + l), (len(points) - 1, 1 + (rows - 2) * sides + l, 1 + (rows - 2) * sides + k)]
            for r in range(rows - 2):
                a, b = 1 + r * sides, 1 + (r + 1) * sides
                faces += [(a + k, b + k, b + l), (a + k, b + l, a + l)]
        with self.at(middle, x, y, z):
            self.put(look, np.array(points) * size, faces, 80, **more)

    def grid(self, look, points, thick=0.0, closed=False, **more):
        """A net of points [row][column], open or thick, or joined into a pipe."""
        g = np.array(points, float)
        rows, cols = g.shape[:2]
        p = g.reshape(-1, 3)
        faces = []
        for r in range(rows - 1):
            for c in range(cols - (not closed)):
                d = (c + 1) % cols
                a, b, e, f = r * cols + c, r * cols + d, (r + 1) * cols + d, (r + 1) * cols + c
                faces += [(a, b, e), (a, e, f)]
        faces = np.array(faces)
        if more.pop("around", False):              # it goes round something, so it looks away from that
            w = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
            if np.sum(w * (p[faces].mean(1) - p.mean(0))) < 0:
                faces = faces[:, ::-1]
        if thick:
            n = np.zeros_like(p)
            w = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
            for k in range(3):
                np.add.at(n, faces[:, k], w)
            count = len(p)
            have = {(int(a), int(b)) for k in range(3) for a, b in zip(faces[:, k], faces[:, (k + 1) % 3])}
            rims = [t for a, b in have if (b, a) not in have for t in ((b, a, a + count), (b, a + count, b + count))]
            p = np.concatenate([p, p - unit(n) * thick])
            faces = np.concatenate([faces, faces[:, ::-1] + count] + ([np.array(rims)] if rims else []))
        self.put(look, p, faces, more.pop("smooth", 70), bool(more.pop("solid", False)), **more)

    def bolt(self, look, at, axis, r=0.010, high=0.008, sides=5, **more):
        self.lathe(look, [(r, -0.002), (r * 0.9, high), (0, high)], at, axis, sides, small=True, **more)

    # Wheels.

    def wheel(self, middle, radius, wide, rim, kind, lugs=22, sides=24, spin=0.0, drum=True, flat=True, dirt=0.18):
        """A wheel whose outside looks to +x. kind: combat, front or rear (see _rim)."""
        x, y, z = middle
        half = wide / 2
        deep = radius * 0.050
        body = radius - deep
        first = len(self.parts)
        with self.at((x, y, z)):
            if self.far:
                self.lathe("rubber", [(rim, -half * 0.8), (radius - 0.03, -half), (radius, -half * 0.7), (radius, half * 0.7), (radius - 0.03, half), (rim, half * 0.8)], axis=(1, 0, 0), sides=8, ring=True, keep=True, dirt=dirt)
                self.lathe("rim", [(0, -half * 0.5), (rim * 1.02, -half * 0.6), (rim * 1.02, half * 0.7), (rim * 0.85, half * 0.3), (0, half * 0.6)], axis=(1, 0, 0), sides=8, keep=True, dirt=dirt)
            else:
                wall = (radius - rim)
                line = [(rim, -half * 0.62), (rim + wall * 0.12, -half * 0.80), (rim + wall * 0.45, -half), (body - wall * 0.16, -half * 0.97), (body - 0.004, -half * 0.72),
                        (body - 0.004, half * 0.72), (body - wall * 0.16, half * 0.97), (rim + wall * 0.50, half), (rim + wall * 0.12, half * 0.80), (rim, half * 0.62)]
                self.lathe("rubber", line, axis=(1, 0, 0), sides=12 if kind == "inner" else sides, ring=True, smooth=60, dirt=dirt + 0.05)
                self._tread(radius, body, half, wall, lugs, spin, dirt, kind)
                if kind == "inner":
                    self.lathe("rim", [(rim * 0.98, -half * 0.60), (rim * 1.08, half * 0.78), (rim * 0.95, half * 0.60), (0, half * 0.4)], axis=(1, 0, 0), sides=14, dirt=dirt)
                    self.lathe("rim", [(0, -half * 0.35), (rim * 0.92, -half * 0.30), (rim * 1.08, -half * 0.78), (rim * 0.98, -half * 0.60)], axis=(1, 0, 0), sides=14, dirt=dirt)
                    if drum:
                        self.lathe("rim", [(0, -half * 1.30), (rim * 0.70, -half * 1.25), (rim * 0.74, -half * 1.10), (rim * 0.74, -half * 0.30)], axis=(1, 0, 0), sides=14, dirt=dirt + 0.2)
                else:
                    self._rim(kind, rim, half, drum, dirt)
        if flat:                                   # the weight on it
            for part in self.parts[first:]:
                low = part[1][:, 1]
                part[1][:, 1] = np.where(low < 0.05, np.maximum(low, 0.0), low)
        return first

    def _tread(self, radius, body, half, wall, lugs, spin, dirt, kind):
        points, faces = [], []
        whole = [(radius, -half * 0.10), (radius - 0.004, half * 0.82), (body - wall * 0.20, half * 1.015)]
        for side in (-1, 1):
            hidden = kind == "inner" or kind == "rear" and side < 0        # between two wheels
            rows = whole[:2] if hidden else whole
            for i in range(lugs):
                middle = TURN * (i + (0.5 if side > 0 else 0)) / lugs + spin
                base = len(points)
                for k, (r, h) in enumerate(rows):
                    deep = max(r - body, 0.0) + 0.006 if k < 2 else 0.014
                    w = TURN / lugs * (0.27 if k < 2 else 0.24)
                    for a, d in ((middle - w, 0.0), (middle + w, 0.0), (middle + w * 1.12, deep), (middle - w * 1.12, deep)):
                        points.append((side * h, math.cos(a) * (r - d), math.sin(a) * (r - d)))
                for k in range(len(rows) - 1):
                    a, b = base + k * 4, base + k * 4 + 4
                    quads = [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1), (a + 3, a, b, b + 3)]
                    for q in quads:
                        q = q if side > 0 else q[::-1]
                        faces += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
                end = (base, base + 3, base + 2, base + 1)
                end = end if side > 0 else end[::-1]
                faces += [(end[0], end[1], end[2]), (end[0], end[2], end[3])]
        p, f = np.array(points), np.array(faces)
        a, b, c = (p[f[:, k]] for k in range(3))   # the lugs look away from the axis
        top_ = f[0]
        if np.cross(p[top_[1]] - p[top_[0]], p[top_[2]] - p[top_[0]]) @ (p[top_[0]] * [0, 1, 1]) < 0:
            f = f[:, ::-1]
        self.put("rubber", p, f, 35, False, dirt=dirt, wear=0.0)

    def _rim(self, kind, rim, half, drum, dirt):
        axis = (1, 0, 0)
        self.lathe("rim", [(rim * 0.90, -half * 0.60), (rim * 1.07, -half * 0.72), (rim * 1.10, -half * 0.80), (rim * 1.03, -half * 0.84), (rim * 0.86, -half * 0.6)], axis=axis, sides=14, ring=True, dirt=dirt)
        if kind == "combat":                       # two pressed halves held by a ring of bolts
            self.lathe("rim", [(rim * 1.03, half * 0.62), (rim * 1.10, half * 0.80), (rim * 1.04, half * 0.86), (rim * 0.99, half * 0.70), (rim * 0.93, half * 0.36), (rim * 0.80, half * 0.30), (rim * 0.70, half * 0.38), (rim * 0.62, half * 0.62), (rim * 0.50, half * 0.70),
                               (rim * 0.30, half * 0.70), (rim * 0.27, half * 1.02), (rim * 0.22, half * 1.12), (0, half * 1.14)], axis=axis, sides=20, dirt=dirt, smooth=35)
            for i in range(8):
                a = TURN * i / 8
                self.bolt("rim", (half * 0.32, math.cos(a) * rim * 0.80, math.sin(a) * rim * 0.80), axis, 0.011, 0.014, dirt=dirt)
            for i in range(5):
                a = TURN * i / 5 + 0.3
                self.bolt("steel", (half * 0.70, math.cos(a) * rim * 0.39, math.sin(a) * rim * 0.39), axis, 0.010, 0.018, dirt=dirt)
        else:
            out = 1.0 if kind == "front" else -1.0
            face = [(rim * 1.03, half * 0.62), (rim * 1.09, half * 0.80), (rim * 1.04, half * 0.88), (rim * 0.98, half * 0.74), (rim * 0.92, half * 0.42)]
            if kind == "front":                    # the pressed disc bulges out
                face += [(rim * 0.88, half * 0.42), (rim * 0.72, half * 0.86), (rim * 0.60, half * 1.05), (rim * 0.40, half * 1.08), (rim * 0.36, half * 1.10)]
                hub = [(rim * 0.36, half * 1.08), (rim * 0.34, half * 1.32), (rim * 0.27, half * 1.42), (rim * 0.18, half * 1.44), (rim * 0.16, half * 1.56), (0, half * 1.58)]
                studs, seat = half * 1.06, rim * 0.50
            else:                                  # and on a dual wheel it goes in
                face += [(rim * 0.88, half * 0.20), (rim * 0.76, -half * 0.45), (rim * 0.62, -half * 0.72), (rim * 0.40, -half * 0.74), (rim * 0.36, -half * 0.74)]
                hub = [(rim * 0.36, -half * 0.76), (rim * 0.33, half * 0.10), (rim * 0.36, half * 0.12), (rim * 0.36, half * 0.24), (rim * 0.22, half * 0.36), (0, half * 0.38)]
                studs, seat = -half * 0.72, rim * 0.50
            self.lathe("rim", face + [(0, face[-1][1])], axis=axis, sides=20 if kind == "front" else 18, dirt=dirt, smooth=35)
            self.lathe("rim", hub, axis=axis, sides=12, dirt=dirt, smooth=35)
            h0, h1 = face[5], face[6]
            slope = unit([h1[0] - h0[0], h1[1] - h0[1]])
            for i in range(6):                     # hand holes, and the wheel nuts between them
                a = TURN * i / 6
                spot = lambda u, v, a=a: _polar((h0[0] + h1[0]) / 2 + slope[0] * v, (h0[1] + h1[1]) / 2 + slope[1] * v, a, u)
                self.mark("black", spot, circle(0, 0, rim * 0.13, 10, rim * 0.062) if out > 0 else circle(0, 0, rim * 0.13, 10, rim * 0.085)[::-1], lift=0.004, longest=1, off=1, small=True)
                a += TURN / 12
                self.bolt("steel" if i % 3 else "rim", (studs, math.cos(a) * seat, math.sin(a) * seat), axis, 0.017, 0.030, dirt=dirt)
        if drum:
            self.lathe("rim", [(0, -half * 1.25), (rim * 0.72, -half * 1.20), (rim * 0.76, -half * 1.05), (rim * 0.76, -half * 0.10), (0, -half * 0.10)], axis=axis, sides=14, dirt=dirt + 0.2)
        else:
            self.lathe("rim", [(0, -half * 0.12), (rim * 0.72, -half * 0.12), (rim * 0.88, -half * 0.60), (rim * 0.92, -half * 0.55), (0, 0)], axis=axis, sides=14, dirt=dirt)

    # The finished file.

    def save(self, path, cell=0.016, rays=110):
        looks, total = finish(self.parts, cell, rays, self.far)
        write_glb(path, looks)
        return total


def _polar(r, h, a, across):
    w = a + across / np.maximum(r, 1e-3)
    return (h + 0 * w, np.cos(w) * r, np.sin(w) * r)


class _Place:
    def __init__(self, car, turn, move):
        self.car, self.turn, self.move = car, turn, move

    def __enter__(self):
        turn, move = self.car.places[-1]
        self.car.places.append((turn @ self.turn, turn @ self.move + move))

    def __exit__(self, *_):
        self.car.places.pop()


# --- normals, and how much light gets where -------------------------------------------

def corners(p, faces, smooth):
    """A normal for each corner of each triangle. Bends sharper than smooth stay sharp."""
    _, same = np.unique(np.round(p, 5), axis=0, return_inverse=True)
    same = same.reshape(-1)
    n = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
    flat = unit(n)
    at = same[faces].reshape(-1)
    owner = np.repeat(np.arange(len(faces)), 3)
    weight = np.empty(len(at))
    for k in range(3):
        a, b = unit(p[faces[:, (k + 1) % 3]] - p[faces[:, k]]), unit(p[faces[:, (k + 2) % 3]] - p[faces[:, k]])
        weight[k::3] = np.arccos(np.clip((a * b).sum(1), -1, 1)) * np.linalg.norm(n, axis=1)
    order = np.argsort(at, kind="stable")
    starts = np.searchsorted(at[order], np.arange(at.max() + 2))
    out = np.empty((len(at), 3))
    limit = math.cos(math.radians(smooth))
    for v in range(len(starts) - 1):
        some = order[starts[v]:starts[v + 1]]
        if len(some) == 0:
            continue
        f = flat[owner[some]]
        near = (f @ f.T) > limit
        out[some] = (near * weight[some][None]) @ f
    out = unit(out)
    bad = np.linalg.norm(out, axis=1) < 0.5
    out[bad] = flat[owner[bad]]
    return out.reshape(-1, 3, 3)


def finish(parts, cell, rays, far):
    """Joins the parts by paint, works out how much sky each corner sees, and drops
    the triangles nobody can see."""
    look, tri, nor, dirt, wear = [], [], [], [], []
    for title, p, f, smooth, d, w in parts:
        size = np.linalg.norm(np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), axis=1)
        f = f[size > 1e-9]
        if len(f) == 0:
            continue
        tri.append(p[f]); nor.append(corners(p, f, smooth))
        look += [title] * len(f)
        dirt.append(np.full(len(f), d)); wear.append(np.full(len(f), w))
    look, tri, nor = np.array(look), np.concatenate(tri), np.concatenate(nor)
    dirt, wear = np.concatenate(dirt), np.concatenate(wear)
    solid = look != "pane"
    rng = np.random.default_rng(1)
    size = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
    count = np.where(solid, np.ceil(size / (cell * cell) * 2.5) + 1, 0).astype(int)
    some = np.repeat(np.arange(len(tri)), count)
    a, b = rng.random(len(some)), rng.random(len(some))
    a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
    cloud = tri[some, 0] + (tri[some, 1] - tri[some, 0]) * a[:, None] + (tri[some, 2] - tri[some, 0]) * b[:, None]
    low, high = cloud[:, [0, 2]].min(0) - 0.15, cloud[:, [0, 2]].max(0) + 0.15
    spots = (tri + nor * 0.012).reshape(-1, 3)
    way = nor.reshape(-1, 3)
    flat = unit(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]))
    middles = np.concatenate([tri.mean(1)] + [tri.mean(1) * 0.35 + tri[:, k] * 0.65 for k in range(3)]) + np.tile(flat, (4, 1)) * 0.004
    seen = np.zeros(len(middles), bool)
    light, full = np.zeros(len(spots)), np.full(len(spots), 1e-6)
    for i in range(rays):
        y = 1 - (i + 0.5) * 2 / rays
        w = i * 2.399963
        d = np.array([math.cos(w) * math.sqrt(1 - y * y), y, math.sin(w) * math.sqrt(1 - y * y)])
        u = unit(np.cross(d, [0.0, 1, 0] if abs(y) < 0.9 else [1.0, 0, 0]))
        v = np.cross(d, u)
        q = np.stack([cloud @ u, cloud @ v], 1) / cell
        base = np.floor(q.min(0)).astype(int) - 2
        wide = np.floor(q.max(0)).astype(int) - base + 4
        key = (np.floor(q[:, 0]).astype(int) - base[0]) * wide[1] + np.floor(q[:, 1]).astype(int) - base[1]
        depth = np.full(wide[0] * wide[1], -1e9)
        np.maximum.at(depth, key, cloud @ d)

        def open_(p, spare):
            c = np.stack([p @ u, p @ v], 1) / cell
            c = np.clip(np.floor(c).astype(int) - base, 0, wide - 1)
            return depth[c[:, 0] * wide[1] + c[:, 1]] < p @ d + spare
        lean = way @ d
        amount = np.ones(len(spots))
        if y < 0:                                  # light from the ground, dark below the vehicle
            hit = spots[:, [0, 2]] - d[[0, 2]] * (spots[:, 1:2] / d[1])
            amount = np.where(((hit > low) & (hit < high)).all(1), 0.06, 0.40)
        facing = np.maximum(lean, 0)
        slack = 0.012 + cell * np.sqrt(np.maximum(1 - lean ** 2, 0)) / np.maximum(lean, 0.15) * 0.8
        light += facing * amount * open_(spots, slack)
        full += facing * (0.40 if y < 0 else 1.0)
        if y > -0.75:
            seen |= open_(middles, 0.010 + cell) & (np.tile(flat, (4, 1)) @ d > -0.05)
    shade = np.clip(1 - (light / full) * 1.06, 0, 1).reshape(-1, 3)
    use = seen.reshape(4, -1).any(0) | ~solid | (size > 0.006)      # a large one may show in a corner
    if far:
        use[:] = True
    out = {}
    for title in dict.fromkeys(look):
        pick = use & (look == title)
        if not pick.any():
            continue
        p, n, s = tri[pick].reshape(-1, 3), nor[pick].reshape(-1, 3), shade[pick].reshape(-1)
        d, w = np.repeat(dirt[pick], 3), np.repeat(wear[pick], 3)
        splash = (0.10 if title == "rubber" else 0.0 if title == "black" else 0.45) * (1 - step(0.25, 1.15, p[:, 1])) * (0.6 + 0.4 * step(0.3, 0.9, np.abs(n[:, 2])))
        grime = np.clip(d + splash, 0.02, 1.0)
        grime = np.where(w > grime, -w, grime)
        rows = np.round(np.concatenate([p, n * 0.2, s[:, None] * 0.05, grime[:, None] * 0.05], 1), 4)
        _, first, index = np.unique(rows, axis=0, return_index=True, return_inverse=True)
        shape = Shape()
        shape.add([tuple(map(float, x)) for x in p[first]], [tuple(map(float, x)) for x in n[first]], [(float(a), float(b)) for a, b in zip(s[first], grime[first])], [int(i) for i in index.reshape(-1)])
        out[title] = shape
    print(f"  {len(look)} triangles made, {int(use.sum())} can be seen, " + ", ".join(f"{k} {len(v.index) // 3}" for k, v in out.items()))
    return out, int(use.sum())


# Strokes of block letters, in a square from 0 to 1.
_O = [(0.0, 0.18), (0.25, 0.0), (0.75, 0.0), (1.0, 0.18), (1.0, 0.82), (0.75, 1.0), (0.25, 1.0), (0.0, 0.82), (0.0, 0.18)]
LETTERS = {
    "0": [_O], "O": [_O], "1": [[(0.2, 0.8), (0.5, 1.0), (0.5, 0.0)]], "2": [[(0.0, 0.82), (0.25, 1.0), (0.75, 1.0), (1.0, 0.82), (1.0, 0.62), (0.0, 0.0), (1.0, 0.0)]],
    "3": [[(0.0, 0.85), (0.25, 1.0), (0.75, 1.0), (1.0, 0.85), (1.0, 0.65), (0.7, 0.52), (1.0, 0.38), (1.0, 0.15), (0.75, 0.0), (0.25, 0.0), (0.0, 0.15)]],
    "4": [[(0.75, 0.0), (0.75, 1.0), (0.0, 0.28), (1.0, 0.28)]], "5": [[(1.0, 1.0), (0.05, 1.0), (0.0, 0.55), (0.7, 0.6), (1.0, 0.42), (1.0, 0.18), (0.75, 0.0), (0.25, 0.0), (0.0, 0.15)]],
    "6": [[(0.9, 1.0), (0.3, 1.0), (0.0, 0.75), (0.0, 0.18), (0.25, 0.0), (0.75, 0.0), (1.0, 0.18), (1.0, 0.42), (0.75, 0.56), (0.0, 0.5)]], "7": [[(0.0, 1.0), (1.0, 1.0), (0.35, 0.0)]],
    "8": [[(0.25, 0.52), (0.0, 0.35), (0.0, 0.15), (0.25, 0.0), (0.75, 0.0), (1.0, 0.15), (1.0, 0.35), (0.75, 0.52), (0.95, 0.7), (0.95, 0.85), (0.75, 1.0), (0.25, 1.0), (0.05, 0.85), (0.05, 0.7), (0.25, 0.52)]],
    "9": [[(0.1, 0.0), (0.7, 0.0), (1.0, 0.25), (1.0, 0.82), (0.75, 1.0), (0.25, 1.0), (0.0, 0.82), (0.0, 0.6), (0.25, 0.44), (1.0, 0.5)]],
    "A": [[(0.0, 0.0), (0.5, 1.0), (1.0, 0.0)], [(0.25, 0.32), (0.75, 0.32)]], "B": [[(0.0, 0.0), (0.0, 1.0), (0.75, 1.0), (0.95, 0.85), (0.95, 0.65), (0.75, 0.52), (1.0, 0.38), (1.0, 0.15), (0.75, 0.0), (0.0, 0.0)], [(0.0, 0.52), (0.75, 0.52)]],
    "C": [[(1.0, 0.8), (0.75, 1.0), (0.25, 1.0), (0.0, 0.8), (0.0, 0.2), (0.25, 0.0), (0.75, 0.0), (1.0, 0.2)]], "E": [[(1.0, 1.0), (0.0, 1.0), (0.0, 0.0), (1.0, 0.0)], [(0.0, 0.52), (0.8, 0.52)]],
    "F": [[(1.0, 1.0), (0.0, 1.0), (0.0, 0.0)], [(0.0, 0.52), (0.8, 0.52)]], "G": [[(1.0, 0.8), (0.75, 1.0), (0.25, 1.0), (0.0, 0.8), (0.0, 0.2), (0.25, 0.0), (0.75, 0.0), (1.0, 0.2), (1.0, 0.45), (0.6, 0.45)]],
    "H": [[(0.0, 0.0), (0.0, 1.0)], [(1.0, 0.0), (1.0, 1.0)], [(0.0, 0.5), (1.0, 0.5)]], "I": [[(0.5, 0.0), (0.5, 1.0)]], "K": [[(0.0, 0.0), (0.0, 1.0)], [(1.0, 1.0), (0.1, 0.42)], [(0.35, 0.58), (1.0, 0.0)]],
    "L": [[(0.0, 1.0), (0.0, 0.0), (1.0, 0.0)]], "M": [[(0.0, 0.0), (0.0, 1.0), (0.5, 0.35), (1.0, 1.0), (1.0, 0.0)]], "N": [[(0.0, 0.0), (0.0, 1.0), (1.0, 0.0), (1.0, 1.0)]],
    "R": [[(0.0, 0.0), (0.0, 1.0), (0.75, 1.0), (1.0, 0.85), (1.0, 0.62), (0.75, 0.48), (0.0, 0.48)], [(0.55, 0.48), (1.0, 0.0)]],
    "S": [[(1.0, 0.85), (0.75, 1.0), (0.25, 1.0), (0.0, 0.85), (0.0, 0.65), (0.25, 0.54), (0.75, 0.46), (1.0, 0.35), (1.0, 0.15), (0.75, 0.0), (0.25, 0.0), (0.0, 0.15)]],
    "T": [[(0.0, 1.0), (1.0, 1.0)], [(0.5, 1.0), (0.5, 0.0)]], "U": [[(0.0, 1.0), (0.0, 0.18), (0.25, 0.0), (0.75, 0.0), (1.0, 0.18), (1.0, 1.0)]], "W": [[(0.0, 1.0), (0.22, 0.0), (0.5, 0.7), (0.78, 0.0), (1.0, 1.0)]],
    "X": [[(0.0, 0.0), (1.0, 1.0)], [(0.0, 1.0), (1.0, 0.0)]], "Y": [[(0.0, 1.0), (0.5, 0.48), (1.0, 1.0)], [(0.5, 0.48), (0.5, 0.0)]], "P": [[(0.0, 0.0), (0.0, 1.0), (0.75, 1.0), (1.0, 0.85), (1.0, 0.6), (0.75, 0.45), (0.0, 0.45)]],
    "D": [[(0.0, 0.0), (0.0, 1.0), (0.7, 1.0), (1.0, 0.8), (1.0, 0.2), (0.7, 0.0), (0.0, 0.0)]], "V": [[(0.0, 1.0), (0.5, 0.0), (1.0, 1.0)]], ".": [[(0.42, 0.0), (0.58, 0.0)]], "-": [[(0.1, 0.5), (0.9, 0.5)]],
}

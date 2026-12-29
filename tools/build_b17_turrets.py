"""Builds the shells of the B-17's top and ball turrets, after photographs.

    python tools/build_b17_turrets.py

Each shell is a shape round a middle point. The windows are given as distances:
below zero is glass, above zero is metal. The metal is cut along that line and gets
a second layer inside, a rolled edge and rivets. The front is -Z, as in the game.
"""
import math

import numpy as np

from prepare_models import MODELS, Shape, write_glb

THICK = 0.012


def smooth_max(sides, corner):
    """Inside all of these at once, with round corners."""
    a = np.stack(np.broadcast_arrays(*sides)) + corner
    return np.sqrt((np.maximum(a, 0) ** 2).sum(0)) + np.minimum(a.max(0), 0) - corner


# --- the top turret: a Sperry A-1 ---------------------------------------------

TOP_WIDE, TOP_HIGH, TOP_BEND = 0.585, 0.535, 2.7
TOP_GUN = 0.218


def top_far(d):
    out = (np.abs(np.hypot(d[..., 0], d[..., 2]) / TOP_WIDE) ** TOP_BEND + np.abs(d[..., 1] / TOP_HIGH) ** TOP_BEND) ** (-1 / TOP_BEND)
    return out


def top_windows(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    over = np.arctan2(y, -z) * 0.56            # along the front and over the top
    front = smooth_max([x - 0.146, 0.095 - over, over - 0.985, (x - 0.146) * 0.707 + (0.095 - over) * 0.707 + 0.045], 0.025)
    slot = smooth_max([np.abs(x - TOP_GUN) - 0.041, 0.170 - over, over - 0.83], 0.040)
    round_ = np.arctan2(z, x) * 0.50
    side = smooth_max([0.292 - x, 0.095 - y, -0.55 - round_, round_ - 0.080], 0.060)
    back = smooth_max([0.136 - z, 0.095 - y], 0.050)
    return {"glass": np.minimum(np.minimum(front, side), back), "open": slot}


# --- the ball turret, also by Sperry --------------------------------------------

BALL, BALL_FLAT = 0.6045, 0.470               # the sides are flat
BALL_GUN = 0.361


def ball_far(d):
    return np.minimum(BALL, BALL_FLAT / np.maximum(np.abs(d[..., 0]), 1e-6))


def ball_windows(p):
    d = p / np.linalg.norm(p, axis=-1, keepdims=True)
    away = np.arccos(np.clip(-d[..., 2], -1, 1)) * BALL
    out = away - 0.268                         # the round one between the gunner's feet
    turn = np.arctan2(d[..., 1], d[..., 0])
    for middle in (-128, -90, -52, 52, 90, 128):
        off = np.abs((turn - math.radians(middle) + math.pi) % math.tau - math.pi) * np.maximum(np.sin(away / BALL) * BALL, 0.05)
        out = np.minimum(out, smooth_max([off - 0.26 * away - 0.004, 0.328 - away, away - 0.500], 0.020))
    flat = np.where(np.abs(p[..., 0]) > BALL_FLAT - 0.004, 0.0, 1.0)
    out = np.minimum(out, smooth_max([np.abs(p[..., 2] - 0.215) - 0.046, np.abs(p[..., 1] - 0.150) - 0.066], 0.022) + flat)
    return {"glass": out}


def ball_door(p):
    """The door in the gunner's back. Only its edge shows."""
    return np.where(p[..., 2] > 0, smooth_max([np.abs(p[..., 0]) - 0.265, np.abs(p[..., 1] + 0.02) - 0.375], 0.10), 1.0)


# --- making the shapes -----------------------------------------------------------

class Shell:
    def __init__(self, far, grid, faces):
        self.far, self.faces = far, faces
        self.ways = grid / np.linalg.norm(grid, axis=1, keepdims=True)
        self.looks = {}

    def on(self, p, up=0.0):
        """The spot on the shell in this direction, and lifted off it by this much."""
        d = p / np.linalg.norm(p, axis=-1, keepdims=True)
        q = d * self.far(d)[..., None]
        return q + self.normal(q) * up if up else q

    def normal(self, p):
        def level(q):
            size = np.linalg.norm(q, axis=-1)
            return size / self.far(q / size[..., None])
        n = np.stack([level(p + np.eye(3)[k] * 1e-4) - level(p - np.eye(3)[k] * 1e-4) for k in range(3)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)

    def shape(self, look):
        return self.looks.setdefault("prop_" + look, Shape())

    def put(self, look, points, normals, index):
        self.shape(look).add([tuple(map(float, p)) for p in points], [tuple(map(float, n)) for n in normals],
                             [(0.0, 0.0)] * len(points), [int(i) for i in index])

    def cut(self, inside):
        """Splits the surface where inside() passes zero. Returns the ways to all the
        corners, the triangles outside, those within, and the lines along the cut."""
        ways, new, cuts = list(self.ways), {}, []
        value = inside(self.on(self.ways))
        value = np.where(np.abs(value) < 1e-9, 1e-9, value)
        out, within = [], []

        def cross(a, b):
            key = (min(a, b), max(a, b))
            if key not in new:
                low, high = (a, b) if value[a] < value[b] else (b, a)
                p, q = self.ways[low], self.ways[high]
                for _ in range(14):
                    m = (p + q) * 0.5
                    if inside(self.on(m[None]))[0] < 0:
                        p = m
                    else:
                        q = m
                new[key] = len(ways)
                ways.append((p + q) * 0.5 / np.linalg.norm((p + q) * 0.5))
            return new[key]

        for f in self.faces:
            low = [i for i in range(3) if value[f[i]] < 0]
            if not low:
                out.append(f)
            elif len(low) == 3:
                within.append(f)
            else:
                alone = low[0] if len(low) == 1 else next(i for i in range(3) if value[f[i]] > 0)
                a, b, c = f[alone], f[(alone + 1) % 3], f[(alone + 2) % 3]
                ab, ac = cross(a, b), cross(a, c)
                one, two = [(a, ab, ac)], [(ab, b, c), (ab, c, ac)]
                (within if len(low) == 1 else out).extend(one)
                (out if len(low) == 1 else within).extend(two)
                cuts.append((ab, ac))
        return np.array(ways), out, within, cuts

    def lines(self, ways, cuts):
        """Joins the pieces of the cut into long lines. True for the closed ones."""
        near = {}
        for a, b in cuts:
            near.setdefault(a, []).append(b)
            near.setdefault(b, []).append(a)
        left = set(near)
        while left:
            ends = [i for i in left if len(near[i]) == 1]
            line = [ends[0] if ends else next(iter(left))]
            left.discard(line[0])
            while True:
                ahead = [i for i in near[line[-1]] if i in left]
                if not ahead:
                    break
                line.append(ahead[0])
                left.discard(ahead[0])
            if len(line) > 3:
                yield even(ways[line], self, not ends), not ends

    def sheet(self, look, ways, faces, up, back=False):
        used = sorted({i for f in faces for i in f})
        if not used:
            return
        place = {i: k for k, i in enumerate(used)}
        p = self.on(ways[used])
        n = self.normal(p)
        self.put(look, p + n * up, -n if back else n, [place[i] for f in faces for i in (f[::-1] if back else f)])

    def hose(self, look, points, radius, closed, flat=1.0, sides=8):
        """A rolled edge along the shell. flat below 1 makes it lie low."""
        n = self.normal(points)
        along = np.roll(points, -1, 0) - np.roll(points, 1, 0) if closed else np.gradient(points, axis=0)
        along /= np.linalg.norm(along, axis=1, keepdims=True)
        side = np.cross(along, n)
        ring = [(math.cos(k * math.tau / sides), math.sin(k * math.tau / sides)) for k in range(sides)]
        p, m = [], []
        for i in range(len(points)):
            for c, s in ring:
                p.append(points[i] + (side[i] * c + n[i] * s * flat) * radius)
                m.append(side[i] * c + n[i] * s)
        many, index = len(points), []
        for i in range(many if closed else many - 1):
            for k in range(sides):
                a, b = i * sides + k, i * sides + (k + 1) % sides
                c, d = (a + sides) % (many * sides), (b + sides) % (many * sides)
                index += [a, b, c, b, d, c]
        self.put(look, p, m, faced(p, m, index))

    def rivets(self, look, points, closed, apart, size=0.0055):
        step = np.linalg.norm(np.diff(points, axis=0), axis=1)
        far = np.concatenate([[0], np.cumsum(step)])
        many = max(2, round(far[-1] / apart))
        for t in np.linspace(0, far[-1], many, endpoint=not closed):
            self.rivet(look, np.array([np.interp(t, far, points[:, k]) for k in range(3)]), size)

    def rivet(self, look, at, size=0.0055, sides=7):
        at = self.on(at[None])[0]
        self.stud(look, at, self.normal(at[None])[0], size, sides)

    def stud(self, look, at, n, size, sides=7, tall=0.55):
        u = np.cross(n, [0.0, 1.0, 0.0] if abs(n[1]) < 0.9 else [1.0, 0.0, 0.0])
        u /= np.linalg.norm(u)
        v = np.cross(n, u)
        p, m = [at + n * size * tall], [n]
        for wide, high, lean in ((0.72, tall * 0.8, 0.7), (1.0, 0.0, 0.25)):
            for k in range(sides):
                way = u * math.cos(k * math.tau / sides) + v * math.sin(k * math.tau / sides)
                p.append(at + way * size * wide + n * size * high)
                w = way * (1 - lean) + n * lean
                m.append(w / np.linalg.norm(w))
        index = []
        for k in range(sides):
            j = (k + 1) % sides
            index += [0, 1 + k, 1 + j, 1 + k, 1 + sides + k, 1 + j, 1 + j, 1 + sides + k, 1 + sides + j]
        self.put(look, p, m, faced(p, m, index))

    def aside(self, points, inside, by):
        """The same line, moved away from the window."""
        for _ in range(3):
            slope = np.stack([inside(self.on(points + np.eye(3)[k] * 1e-3)) - inside(self.on(points - np.eye(3)[k] * 1e-3)) for k in range(3)], -1)
            slope /= np.maximum(np.linalg.norm(slope, axis=1, keepdims=True), 1e-9)
            points = self.on(points + slope * (by - inside(self.on(points)))[:, None] * 0.8)
        return points

    def lathe(self, look, base, way, rows, sides=28):
        """rows: how far along, how wide."""
        way = np.array(way, float)
        u = np.array([1.0, 0, 0]) if abs(way[0]) < 0.9 else np.array([0, 1.0, 0])
        v = np.cross(way, u)
        p, m = [], []
        for i, (far, wide) in enumerate(rows):
            a, b = rows[max(i - 1, 0)], rows[min(i + 1, len(rows) - 1)]
            rise = np.array([b[0] - a[0], a[1] - b[1]])
            rise = rise / max(np.linalg.norm(rise), 1e-9)
            for k in range(sides):
                out = u * math.cos(k * math.tau / sides) + v * math.sin(k * math.tau / sides)
                p.append(np.array(base) + way * far + out * wide)
                m.append(out * rise[0] + way * rise[1])
        index = []
        for i in range(len(rows) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                a, b, c, d = i * sides + k, i * sides + j, (i + 1) * sides + k, (i + 1) * sides + j
                index += [a, b, c, b, d, c]
        self.put(look, p, m, faced(p, m, index))

    def box(self, look, middle, size):
        for axis in range(3):
            for s in (-1, 1):
                u, v = (axis + 1) % 3, (axis + 2) % 3
                p = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.array(middle, float)
                    q[axis] += s * size[axis] / 2
                    q[u] += a * size[u] / 2
                    q[v] += b * size[v] / 2
                    p.append(q)
                n = [np.eye(3)[axis] * s] * 4
                self.put(look, p, n, faced(p, n, [0, 1, 2, 0, 2, 3]))


def faced(p, m, index):
    """Turns every triangle the way its normals point."""
    out = []
    for i in range(0, len(index), 3):
        a, b, c = index[i:i + 3]
        way = np.cross(np.subtract(p[b], p[a]), np.subtract(p[c], p[a]))
        out += [a, b, c] if way @ (np.array(m[a]) + m[b] + m[c]) >= 0 else [a, c, b]
    return out


def even(ways, shell, closed, step=0.010):
    p = shell.on(ways)
    if closed:
        p = np.concatenate([p, p[:1]])
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    many = max(4, round(far[-1] / step))
    t = np.linspace(0, far[-1], many + 1)[:-1] if closed else np.linspace(0, far[-1], many + 1)
    return shell.on(np.stack([np.interp(t, far, p[:, k]) for k in range(3)], -1))


def grid(rows, sides, axis):
    """Rings round an axis. rows: angles from it. Facing out."""
    a, b = (axis + 1) % 3, (axis + 2) % 3
    p = np.zeros((len(rows) * sides, 3))
    for r, tilt in enumerate(rows):
        for k in range(sides):
            p[r * sides + k, axis] = math.cos(tilt)
            p[r * sides + k, a] = math.sin(tilt) * math.cos(k * math.tau / sides)
            p[r * sides + k, b] = math.sin(tilt) * math.sin(k * math.tau / sides)
    faces = []
    for r in range(len(rows) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            c, d, e, f = r * sides + k, r * sides + j, (r + 1) * sides + k, (r + 1) * sides + j
            faces += [(c, e, d), (d, e, f)]
    return p, faces


def build_shell(shell, windows, edge, apart):
    parts = windows(shell.on(shell.ways))
    everything = lambda p: np.minimum.reduce(list(windows(p).values()))
    ways, metal, _, cuts = shell.cut(everything)
    shell.sheet("green", ways, metal, 0.0)
    shell.sheet("enamel", ways, metal, -THICK, True)
    for line, closed in shell.lines(ways, cuts):
        n = shell.normal(line)
        shell.hose("edge", line - n * THICK * 0.5, edge, closed)
        ring = np.concatenate([line, line[:1]]) if closed else line
        shell.rivets("edge", shell.aside(ring, everything, 0.0165), closed, apart)
    if "glass" in parts:
        ways, _, glass, _ = shell.cut(lambda p: windows(p)["glass"])
        shell.sheet("glass", ways, glass, -THICK * 0.5)


def save(shell, title):
    write_glb(MODELS / f"prop_{title}.glb", shell.looks)


def top():
    rows = np.concatenate([[1e-4], np.linspace(0, math.pi / 2, 64)[1:]])
    shell = Shell(top_far, *grid(rows, 176, 1))
    build_shell(shell, top_windows, 0.0085, 0.052)
    ring = lambda y, r: np.array([(math.cos(a) * r, y, math.sin(a) * r) for a in np.linspace(0, math.tau, 144, endpoint=False)])
    band = shell.on(ring(0.058, TOP_WIDE))
    shell.hose("green", band, 0.007, True, 0.6)
    save(shell, "b17_top_shell")


def ball():
    flat = math.acos(BALL_FLAT / BALL)
    half = np.concatenate([[1e-4], np.linspace(0, flat, 20)[1:], np.linspace(flat, math.pi / 2, 28)[1:]])
    shell = Shell(ball_far, *grid(np.concatenate([half, math.pi - half[-2::-1]]), 176, 0))
    build_shell(shell, ball_windows, 0.0085, 0.050)
    around = np.linspace(0, math.tau, 145)
    for s in (-1, 1):
        # Where the flat side meets the round body.
        rim = math.sqrt(BALL ** 2 - BALL_FLAT ** 2)
        ring = lambda r: np.array([(s * BALL_FLAT, math.cos(a) * r, math.sin(a) * r) for a in around])
        shell.hose("green", shell.on(ring(rim)[:-1]), 0.0075, True)
        shell.rivets("edge", ring(rim - 0.022), True, 0.060)
        # A long bulge over each gun, with the square plate it comes out of.
        shell.lathe("green", (s * BALL_GUN, 0, 0), (0, 0, -1),
                    [(0.18, 0.020), (0.24, 0.050), (0.30, 0.066), (0.40, 0.076), (0.50, 0.077), (0.565, 0.072), (0.575, 0.066), (0.575, 0.036)])
        shell.box("edge", (s * BALL_GUN, 0, -0.581), (0.118, 0.118, 0.014))
        shell.lathe("rim", (s * BALL_GUN, 0, 0), (0, 0, -1), [(0.586, 0.052), (0.600, 0.050), (0.604, 0.046), (0.604, 0.030)])
        for x in (-0.046, 0.046):
            for y in (-0.046, 0.046):
                shell.stud("steel", np.array([s * BALL_GUN + x, y, -0.588]), np.array([0, 0, -1.0]), 0.0085, 6, 0.9)
    # The seams between the sheets run round the ball, from side to side.
    band = np.linspace(-0.455, 0.455, 80)
    for tilt in (math.radians(100), math.radians(-100), math.radians(152)):
        way = np.array([0, math.sin(tilt), -math.cos(tilt)])
        line = shell.on(np.array([(x, way[1] * 0.4, way[2] * 0.4) for x in band]))
        shell.hose("green", line, 0.010, False, 0.30)
        shell.rivets("edge", line, False, 0.045, 0.0045)
    ways, _, _, cuts = shell.cut(ball_door)
    for line, closed in shell.lines(ways, cuts):
        shell.hose("green", line, 0.007, closed, 0.7)
        shell.rivets("edge", shell.aside(np.concatenate([line, line[:1]]), ball_door, 0.020), closed, 0.055)
    for y in (-0.20, 0.16):
        shell.box("steel", shell.on(np.array([[0.275, y, 0.50]]), 0.006)[0], (0.030, 0.075, 0.030))
    shell.box("steel", shell.on(np.array([[-0.225, 0.02, 0.50]]), 0.012)[0], (0.022, 0.110, 0.022))
    save(shell, "b17_ball_shell")


if __name__ == "__main__":
    top()
    ball()

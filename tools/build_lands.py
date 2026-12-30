"""Shapes the three lands round the home island that have hills: a volcano, an atoll and a river valley.

    python tools/build_lands.py [volcano|atoll|valley ...] [--look=folder]

Each is a square of 16.4 km. For every one it writes to assets/textures:
  land_<name>_height.png  meters above the sea as 16-bit floats, their two bytes as gray and alpha
  land_<name>.png         red: how far inland, 2 m a step, 128 is the shore. green: woods on land,
                          depth in water. blue: light on the slopes, half is level ground in the sun.
                          alpha: bare rock on land, river mud in water
  land_<name>_chart.png   the same land as the navigator's chart shows it
scripts/relief.gd and shaders/ground.gdshader read them. Everything here is in meters from the
middle of the square, x to the east and z to the south; the pictures have north at the top.

The valleys are worn by water: rain is gathered downhill and wears the ground away where
most of it runs, over and over.
"""
import pathlib
import sys

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/textures"
SIZE = 16384.0
N = 1024                      # pixels of what is written
M = 512                       # and of the ground that is worn down
SUN = np.array([-0.62, 0.50, -0.42]) / np.linalg.norm([-0.62, 0.50, -0.42])     # x east, up, z south. As in outside_world.gd
# Where the middle of each square is in the world. The same is in scripts/relief.gd.
PLACES = {"volcano": (-22000.0, -15000.0), "atoll": (23000.0, -13000.0), "valley": (-12000.0, -36500.0)}


def grid(n):
    line = ((np.arange(n) + 0.5) / n - 0.5) * SIZE
    return np.meshgrid(line, line)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def noise(x, z, wide, seed, octaves=4):
    """Between about -1 and 1, with bumps this many meters wide."""
    total = np.zeros_like(x)
    size, most = 1.0, 0.0
    for k in range(octaves):
        dice = np.random.default_rng(seed * 101 + k)
        table = dice.uniform(-1.0, 1.0, (257, 257))
        u = x / wide * 2 ** k + 1000.0 + 37.7 * k
        v = z / wide * 2 ** k + 1000.0 + 11.3 * k
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        fu, fv = u - i, v - j
        fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
        i, j = i % 256, j % 256
        total += size * ((table[j, i] * (1 - fu) + table[j, i + 1] * fu) * (1 - fv) + (table[j + 1, i] * (1 - fu) + table[j + 1, i + 1] * fu) * fv)
        most += size
        size *= 0.5
    return total / most * 1.6


def distance(inside, step):
    """Meters to the edge of a shape, below zero outside it. Not beyond 40 steps."""
    def far(mask):
        reach = 40
        best = np.where(mask, 0.0, 1e6)
        for axis in (0, 1):
            from_ = best
            best = from_.copy()
            for k in range(1, reach + 1):
                for way in (k, -k):
                    moved = np.roll(from_, way, axis)
                    cut = [slice(None)] * 2
                    cut[axis] = slice(0, k) if way > 0 else slice(-k, None)
                    moved[tuple(cut)] = 1e6
                    np.minimum(best, moved + k * k, out=best)
        return np.sqrt(np.minimum(best, reach * reach))
    out = (far(~inside) - far(inside)) * step
    for _ in range(3):       # without the steps of the grid
        for axis in (0, 1):
            out = (np.roll(out, 1, axis) + 2.0 * out + np.roll(out, -1, axis)) / 4.0
    return out


def to_line(x, z, points):
    """Meters to a line through these points."""
    best = np.full_like(x, 1e9)
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
        np.minimum(best, np.hypot(x - ax - t * dx, z - az - t * dz), out=best)
    return best


def curve(points, each=14):
    """Rounds the corners of a line."""
    p = np.array([points[0]] + list(points) + [points[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for t in np.linspace(0.0, 1.0, each, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(p[-1])]


def shrink(a, n):
    return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((n, n), Image.BOX))


def grow(a, n):
    return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((n, n), Image.BICUBIC))


def wear(height, lift, base, steps, k, power=0.45):
    """Lets water run down the ground and wear it away. lift: meters it rises each step. base: where it stays at 0."""
    n = height.shape[0]
    dx = SIZE / n
    h = height.astype(float).copy()
    h[base] = 0.0
    index = np.arange(n * n).reshape(n, n)
    ways = [(dj, di) for dj in (-1, 0, 1) for di in (-1, 0, 1) if dj or di]
    fixed = base.ravel().copy()
    border = np.zeros((n, n), bool)
    border[[0, -1], :] = border[:, [0, -1]] = True
    fixed |= border.ravel()
    for _ in range(steps):
        h += np.where(base, 0.0, lift)
        # Each spot drains to its steepest neighbor.
        best = np.zeros((n, n))
        to = index.copy()
        length = np.full((n, n), dx)
        for dj, di in ways:
            there = np.full((n, n), np.inf)
            js, je, is_, ie = max(0, -dj), n - max(0, dj), max(0, -di), n - max(0, di)
            there[js:je, is_:ie] = h[js + dj:je + dj, is_ + di:ie + di]
            far = dx * np.hypot(dj, di)
            drop = (h - there) / far
            better = drop > best
            best[better] = drop[better]
            to[better] = (index + dj * n + di)[better]
            length[better] = far
        flat = h.ravel()
        order = np.argsort(flat)
        rain = [1.0] * (n * n)
        to_ = to.ravel().tolist()
        for i in order[::-1].tolist():
            j = to_[i]
            if j != i:
                rain[j] += rain[i]
        bite = (k * np.power(np.array(rain) * dx * dx, power) / length.ravel()).tolist()
        new = flat.tolist()
        still = fixed.tolist()
        for i in order.tolist():
            j = to_[i]
            if j != i and not still[i]:
                new[i] = (new[i] + bite[i] * new[j]) / (1.0 + bite[i])
        h = np.array(new).reshape(n, n)
        # Soil creeps down the slopes.
        h[1:-1, 1:-1] += 0.06 * (h[:-2, 1:-1] + h[2:, 1:-1] + h[1:-1, :-2] + h[1:-1, 2:] - 4.0 * h[1:-1, 1:-1])
        h[base] = 0.0
    return h


def light(h):
    """How bright the slopes are, 1 on level ground, with the shadows that hills throw."""
    dx = SIZE / h.shape[0]
    gz, gx = np.gradient(h, dx)
    long = np.sqrt(gx * gx + gz * gz + 1.0)
    toward = np.clip((-gx * SUN[0] + SUN[1] - gz * SUN[2]) / long, 0.0, None)
    way = np.array([SUN[0], SUN[2]]) / np.hypot(SUN[0], SUN[2])
    climb = SUN[1] / np.hypot(SUN[0], SUN[2])
    clear = np.ones_like(h)
    rows, cols = np.indices(h.shape)
    for step in range(1, 110):
        far = step * dx * 1.0
        j = np.clip(np.round(rows + way[1] * step).astype(int), 0, h.shape[0] - 1)
        i = np.clip(np.round(cols + way[0] * step).astype(int), 0, h.shape[1] - 1)
        clear = np.minimum(clear, 1.0 - np.clip((h[j, i] - h - far * climb) / 14.0, 0.0, 1.0))
    hollow = np.clip((h - grow(shrink(h, 64), h.shape[0])) / 90.0, -1.0, 1.0)        # valleys see less of the sky
    return np.clip((0.40 + 0.10 * hollow) + 0.60 * toward / SUN[1] * clear, 0.0, 1.99)


# --- the lands ---------------------------------------------------------------

def volcano():
    x, z = grid(N)
    qx, qz = x + 1500.0, z + 1200.0
    a = np.arctan2(qz, qx)
    far = 4800.0 + 520.0 * np.sin(2 * a + 2.4) + 300.0 * np.sin(3 * a + 0.4) + 150.0 * np.sin(7 * a) + 260.0 * noise(x, z, 2600.0, 3)
    land = far - np.hypot(qx, qz)
    # The cove with the harbor in the north-east.
    cove = np.hypot((x - 1700.0) / 1.15, z + 5050.0) - 1300.0 - 70.0 * noise(x, z, 700.0, 8)
    shore = distance(np.minimum(land, cove) > 0.0, SIZE / N)
    # Level ground: the plain with the airfield, and the town by the harbor.
    plain = np.hypot((x - 300.0) / 1.75, z - 2100.0) + 160.0 * noise(x, z, 1500.0, 5)
    town = np.hypot((x - 1700.0) / 1.15, z + 3300.0) + 120.0 * noise(x, z, 1100.0, 6)
    level = np.minimum(smooth(950.0, 2300.0, plain), smooth(850.0, 1900.0, town))
    peak = np.hypot(x + 2600.0, z + 1900.0)
    cone = 980.0 * np.exp(-(peak / 2350.0) ** 1.18) + 120.0 * np.exp(-np.hypot(x + 4600.0, z - 900.0) / 900.0)
    ramp = smooth(-30.0, 900.0, np.minimum(land, cove)) * level
    rough = cone * ramp * (1.0 + 0.16 * noise(x, z, 1300.0, 12)) + 26.0 * ramp * noise(x, z, 420.0, 14)
    small = shrink(np.maximum(rough, 0.0), M) * 1.12
    base = (shrink(shore, M) < 10.0) | (shrink(level, M) < 0.02)
    h = grow(wear(small, 1.4 * shrink(ramp, M) * smooth(20.0, 500.0, small), base, 26, 0.13), N)
    h = h * (930.0 / h.max())
    # The crater.
    rim = 360.0 * (1.0 + 0.34 * noise(x + 0.0, z, 620.0, 21))
    h = np.where(peak < rim * 1.6, h - 190.0 * (1.0 - smooth(rim * 0.25, rim * 1.10, peak)), h)
    h += 7.0 * noise(x, z, 130.0, 31, 3) * smooth(20.0, 120.0, h)
    h = np.maximum(h, 0.0) * smooth(4.0, 160.0, shore) * smooth(0.0, 0.10, level)
    bare = np.maximum(smooth(560.0, 830.0, h + 90.0 * noise(x, z, 500.0, 41)), 1.0 - smooth(rim * 1.0, rim * 1.5, peak))
    woods = np.where(h > 6.0, 0.80 + 0.35 * noise(x, z, 700.0, 51), 0.42 + 0.55 * noise(x, z, 900.0, 52))
    return x, z, shore, h, woods, bare, 0.55 + 0.0 * x


def atoll():
    x, z = grid(N)
    a = np.arctan2(z, x)
    r = np.hypot(x, z)
    ring = 4250.0 + 260.0 * np.sin(2 * a + 1.0) + 150.0 * np.sin(5 * a) - 120.0 * np.sin(3 * a + 1.0)
    off = r - ring + 190.0 * (noise(x, z, 1100.0, 61, 3) - 0.5) * smooth(0.0, 300.0, r - ring)
    u, v = np.cos(a) * 5200.0, np.sin(a) * 5200.0
    # The reef breaks the surface in a string of islets.
    wide = 120.0 + 330.0 * noise(u, v, 1700.0, 63, 3) + 40.0 * noise(x, z, 260.0, 64, 3)
    islets = np.minimum(wide, 300.0) - np.abs(off + 40.0 * noise(x, z, 900.0, 66))
    # The long one in the south, with the depot, and the passage for ships in the west.
    long = 470.0 * (1.0 - np.sqrt(((x - 0.0) / 1750.0) ** 2 + ((z - 4250.0) / 480.0) ** 2)) + 60.0 * noise(x, z, 600.0, 67)
    passage = np.abs(z + 500.0 + 260.0 * (noise(x, z, 1200.0, 68, 3) - 0.5)) + np.where(x > 0, 9999.0, 0.0)
    islets = np.where(passage < 480.0, -200.0, islets)
    shore = distance(np.maximum(islets, long) > 0.0, SIZE / N)
    # How deep the water is: the reef flat, the lagoon with its coral heads, and the ocean.
    reef = np.where(off > 0.0, smooth(210.0, 620.0, off), 0.0)
    heads = smooth(0.35, 0.62, noise(x, z, 420.0, 71)) * smooth(300.0, 800.0, -off)
    lagoon = smooth(240.0, 1500.0, -off) * 0.42 * (1.0 - 0.75 * heads)
    deep = np.where(off > 0.0, reef, lagoon)
    deep = np.maximum(deep, 0.55 * smooth(460.0, 160.0, passage) * smooth(1300.0, 500.0, np.abs(off)))
    h = 0.0 * x
    woods = 0.55 + 0.75 * noise(x, z, 420.0, 73) * smooth(20.0, 120.0, shore)
    return x, z, shore, h, woods, 0.0 * x, deep


RIVER = curve([(-1500, -8900), (-1700, -7200), (-2700, -5400), (-2300, -3300), (-1300, -2000), (0, -1500), (1200, -1450), (2250, -600), (2700, 1300), (2350, 3300), (2900, 5300), (3150, 7800)])


def valley():
    x, z = grid(N)
    wx = x + PLACES["valley"][0]
    # The same coast as in scripts/land.gd.
    coast = -29500.0 + 1500.0 * np.sin(wx / 7000.0 + 1.0) + 500.0 * np.sin(wx / 2100.0) - (z + PLACES["valley"][1])
    way = to_line(x, z, RIVER)
    half = 44.0 + 34.0 * smooth(-3000.0, 6500.0, z)
    river = way - half - 7.0 * noise(x, z, 300.0, 80, 2)
    shore = np.clip(np.minimum(coast, river), -260.0, 260.0)
    # The sea is smooth here right up to the edge, where the flat country takes over.
    edge = SIZE * 0.5 * (1.0 - ((np.abs(x) / SIZE * 2) ** 2.8 + (np.abs(z) / SIZE * 2) ** 2.8) ** (1 / 2.8))
    shore = np.where((river > coast + 40.0) | (coast < -20.0), np.clip(coast, -260.0, 260.0), shore)
    # Mountains rise from the valley floor, the plain along the coast and the country behind.
    floor = way + 300.0 * noise(x, z, 1800.0, 82)
    side = np.where(x > np.interp(z, [p[1] for p in RIVER], [p[0] for p in RIVER]), 1.0, 0.0)
    level = smooth(650.0, 2300.0, floor) * smooth(1700.0, 3900.0, coast + 500.0 * noise(x, z, 2300.0, 84)) * smooth(350.0, 2900.0, edge + np.minimum(edge, 900.0) * 0.95 * noise(x, z, 2600.0, 85))
    yard = np.hypot((x - 0.0) / 0.8, (z + 700.0) / 1.25)
    level = np.minimum(level, smooth(1000.0, 2200.0, yard + 150.0 * noise(x, z, 900.0, 86)))
    lift = level * (0.85 + 0.45 * noise(x, z, 3600.0, 87, 3)) * (0.86 + 0.14 * side)
    base = shrink(level, M) < 0.015
    start = 60.0 * shrink(np.maximum(level * (1.0 + noise(x, z, 800.0, 88)), 0.0), M)
    h = grow(wear(start, 16.0 * shrink(np.maximum(lift, 0.0), M), base, 44, 0.30), N)
    h = h * (720.0 / h.max())
    h += 8.0 * noise(x, z, 150.0, 90, 3) * smooth(15.0, 120.0, h)
    h = np.maximum(h, 0.0) * smooth(0.0, 0.12, level)
    gz, gx = np.gradient(h, SIZE / N)
    steep = np.hypot(gx, gz)
    bare = smooth(0.95, 1.45, steep + 0.22 * noise(x, z, 260.0, 91)) * 0.7 + smooth(560.0, 720.0, h + 70.0 * noise(x, z, 400.0, 92)) * 0.5
    woods = smooth(12.0, 60.0, h) * (0.86 + 0.35 * noise(x, z, 800.0, 93))
    # Orchards and clumps on the plains are the flat country's own.
    deep = np.where((river < 60.0) & (coast > -60.0), 0.12, smooth(0.0, 520.0, -coast))
    # The river brings mud down, which spreads out a little way off its mouth.
    off = np.hypot(np.maximum(river, 0.0), np.maximum(-coast, 0.0))
    return x, z, shore, h, woods, np.clip(bare, 0, 1), deep, 1.0 - smooth(60.0, 700.0, off)


# --- what is written ---------------------------------------------------------

def write(name, look):
    made = {"volcano": volcano, "atoll": atoll, "valley": valley}[name]()
    x, z, shore, h, woods, bare, deep = made[:7]
    if name == "volcano":       # the sea bed falls away fast
        deep = smooth(0.0, 520.0, -shore)
        d = np.hypot(x + 1500.0, z + 1200.0) - 4800.0
        deep = np.maximum(deep, smooth(100.0, 900.0, d)) * np.where(shore > 0, 0, 1)
    mud = made[7] if len(made) > 7 else 0.0 * x
    water = shore < 0.0
    red = np.clip(128.0 + shore / 2.0, 0, 255)
    green = np.where(water, deep, np.clip(woods, 0, 1)) * 255.0
    blue = light(h) * 127.5
    alpha = np.where(water, mud, np.clip(bare, 0, 1)) * 255.0
    Image.fromarray(np.dstack([red, green, blue, alpha]).round().clip(0, 255).astype(np.uint8), "RGBA").save(OUT / f"land_{name}.png", optimize=True)
    raw = h.astype("<f2")
    raw[raw < 0.05] = 0.0
    Image.fromarray(np.frombuffer(raw.tobytes(), np.uint8).reshape(N, N, 2), "LA").save(OUT / f"land_{name}_height.png", optimize=True)
    chart(name, x, z, shore, h)
    print(f"{name}: highest {h.max():.0f} m, {100.0 * (shore > 0).mean():.0f}% land")
    if look:
        sea = np.array([30, 70, 95.0]) * (1 - deep[..., None] * 0.7) + 40 * (1 - deep[..., None])
        ground = np.array([88, 104, 52.0]) * (1 - np.clip(woods, 0, 1)[..., None] * 0.55)
        ground = ground * (1 - np.clip(bare, 0, 1)[..., None]) + np.array([110, 100, 88.0]) * np.clip(bare, 0, 1)[..., None]
        ground = np.where((shore < 40)[..., None], np.array([190, 170, 130.0]), ground)
        whole = np.where(water[..., None], sea, ground * light(h)[..., None])
        Image.fromarray(whole.clip(0, 255).astype(np.uint8)).save(pathlib.Path(look) / f"{name}.png")


def chart(name, x, z, shore, h):
    """Printed like the rest of the chart: tinted land, brown lines of equal height, an inked shore."""
    ink, brown, blue = np.array([0.13, 0.12, 0.11]), np.array([0.45, 0.27, 0.13]), np.array([0.16, 0.33, 0.46])
    color = np.zeros((N, N, 3))
    cover = np.zeros((N, N))

    def lay(tone, how_much):
        nonlocal color, cover
        how_much = np.clip(how_much, 0.0, 1.0)
        total = how_much + cover * (1.0 - how_much)
        color = np.where(total[..., None] > 0, (tone * how_much[..., None] + color * (cover * (1.0 - how_much))[..., None]) / np.maximum(total, 1e-6)[..., None], 0)
        cover = total

    def line(value, at, half):
        gz, gx = np.gradient(value)
        return np.clip(half + 0.5 - np.abs(value - at) / np.maximum(np.hypot(gx, gz), 1e-6), 0.0, 1.0)

    mainland = name == "valley"
    step = SIZE / N
    if not mainland:
        lay(np.array([0.36, 0.56, 0.66]), 0.34 * smooth(-240.0, -150.0, shore) * (shore < 0))
        lay(np.array([0.84, 0.75, 0.53]), smooth(-step, step, shore))
    else:
        lay(np.array([0.62, 0.74, 0.76]), smooth(step, -step, shore) * (to_line(x, z, RIVER) < 110.0))
    smoothed = grow(shrink(h, 256), N)
    for at in range(60, 1000, 90):
        lay(brown, line(smoothed, float(at), 0.9) * (0.75 if at % 180 == 60 else 0.5) * (smoothed > 5))
    inked = line(np.clip(shore, -200, 200), 0.0, 1.5 if not mainland else 1.1)
    if mainland:
        inked = inked * (to_line(x, z, RIVER) < 200.0) * (shore > -30.0)
    lay(ink, inked)
    if not mainland:
        a = np.arctan2(z, x) * 90.0
        lay(blue, line(np.clip(shore, -230, 200), -190.0, 0.9) * (np.sin(a * 2.0) > -0.2) * 0.9)
    Image.fromarray((np.dstack([color, cover]) * 255).round().clip(0, 255).astype(np.uint8), "RGBA").save(OUT / f"land_{name}_chart.png", optimize=True)


if __name__ == "__main__":
    look = next((x.split("=", 1)[1] for x in sys.argv[1:] if x.startswith("--look=")), None)
    for which in [x for x in sys.argv[1:] if not x.startswith("--")] or list(PLACES):
        write(which, look)

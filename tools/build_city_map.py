"""Draws the map for the high mission: a city on a river delta, its bay and islands.

    python tools/build_city_map.py [folder for a preview]

The shapes follow Hiroshima as it was in 1945, put in by hand from latitudes and
longitudes and roughened: seven arms of the river, the T-shaped bridge, the castle
and its parade ground, the hills all round, and the islands of the bay. Writes
  assets/textures/bay_map.png    192 km wide: land, how near the shore, height, light on the hills
  assets/textures/city_land.png  16.4 km around the bridge: land, light on the hills, height
  assets/textures/city_map.png   the same place: colors of the streets and blocks, and where there are any
scripts/land.gd and shaders/city.gdshader read them. Everything here is in kilometers
from the bridge, x to the east and y to the north; the pictures have north at the top.
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/textures"
BAY = 192.0
CITY = 16.384
SUN = np.array([-0.62, 0.42, 0.50])          # x east, y north, up. As in outside_world.gd
SUN = SUN / np.linalg.norm(SUN)
dice = np.random.default_rng(1945)

COAST = [(-96, -42), (-81, -44), (-70, -46), (-58, -44), (-46, -49), (-38, -51), (-29.5, -49.5), (-26, -44), (-24, -36), (-20.5, -31), (-19.5, -26.2),
         (-20.4, -19.5), (-18.6, -15), (-16.7, -11.8), (-13.5, -8.4), (-10.8, -5.7), (-8.2, -4.7), (-5.5, -3.9), (-4.2, -3.35), (-3.0, -2.95), (-2.55, -2.95),
         (-2.35, -3.95), (-1.35, -4.1), (-1.1, -4.45), (-0.4, -4.55), (-0.1, -4.2), (0.55, -4.35), (0.8, -3.95), (0.95, -4.4), (1.0, -5.3), (1.9, -5.45),
         (2.4, -4.6), (2.85, -3.9), (3.05, -3.3), (3.6, -3.9), (4.4, -4.3), (5.0, -3.4), (6.0, -2.75), (7.0, -2.65), (7.1, -3.1), (6.0, -3.6), (5.4, -4.6),
         (5.2, -6.2), (5.7, -7.6), (6.3, -9.2), (6.0, -11.8), (7.1, -15.0), (7.4, -17.0), (8.9, -16.4), (10.0, -18.0), (12.5, -20.6), (15.3, -19.3), (18.8, -20.6),
         (22.7, -19.5), (25.2, -18.0), (27, -15.6), (30.5, -13.0), (33.7, -9.5), (37.5, -9.0), (41.9, -7.3), (45.0, -8.2), (49, -6.8), (53.5, -3.4), (57.5, -0.7),
         (63.0, -0.4), (68.5, 1.0), (74.0, -1.5), (79.0, 0.5), (87, 6), (91.0, 3.0), (96, 5)]
SHIKOKU = [(96, -44), (86, -46), (75, -47.5), (65.7, -51.7), (58.0, -45.5), (54.0, -38.5), (50, -35.6), (45.0, -40.0), (37.0, -47.5), (29.0, -53.0), (22.7, -58.4),
           (19.0, -66.0), (14.0, -74.0), (2.5, -87), (-6.0, -96), (96, -96)]
# The islands: middle, half their length and width, how far turned.
ISLES = [(-1.6, -9.5, 1.9, 1.25, 70), (0.95, -6.35, 0.75, 0.45, 80), (1.2, -13.8, 3.3, 2.3, 50), (-2.8, -17.0, 3.2, 2.0, 95), (1.6, -18.6, 4.6, 2.0, 60), (-3.0, -23.0, 4.5, 2.8, 75),
         (-14.4, -14.4, 4.9, 1.9, 48), (7, -31.7, 6.2, 3.9, 25), (13.5, -28.0, 3.0, 1.6, 40), (20, -24, 2.6, 2.0, 0), (25.4, -24, 3.2, 1.9, 10), (34.6, -24, 3.8, 2.4, 20),
         (41, -17.3, 5.0, 4.0, 60), (50.1, -16.2, 6.0, 4.4, 45), (59.3, -11.8, 4.8, 2.6, 30), (65.7, -10.7, 4.2, 3.2, 80), (68.5, -3.6, 4.6, 2.6, 5), (59.3, -20.6, 3.8, 2.8, 40),
         (55.6, -28.4, 5.4, 3.6, 60), (15.3, -47.3, 3.9, 2.2, 30), (8.0, -45.0, 2.0, 1.2, 60), (-9.0, -53.0, 13.5, 3.3, 8), (-14.5, -30.0, 2.0, 1.3, 70), (74.0, -13.0, 2.4, 1.6, 20),
         (-1.0, -36.5, 1.5, 0.9, 30), (2.0, -29.0, 1.2, 0.8, 80), (-36.0, -57.0, 3.0, 1.8, 40), (-8.5, -11.0, 0.35, 0.25, 0), (-7.0, -19.5, 0.5, 0.3, 50)]
# Bays that cut into them.
BIGHTS = [(-0.4, -15.4, 1.5, 0.9, 80), (1.0, -21.4, 1.2, 0.6, 60)]
# Level ground: the delta with its valleys, and towns along the coast.
FLATS = [[(-3.0, -2.9), (-3.4, -1.0), (-2.9, 0.6), (-2.6, 1.8), (-1.5, 3.0), (-1.3, 5), (-2.2, 7), (-2.0, 9.5), (-3.0, 12), (-1.0, 13), (0.8, 11), (0.6, 9), (1.0, 6), (1.7, 4.2),
          (1.9, 2.9), (1.45, 2.2), (2.0, 1.15), (3.2, 1.2), (4.2, 0.8), (5.0, 1.7), (5.5, 0.6), (4.7, -0.5), (5.3, -1.3), (7.0, -1.4), (8.6, -0.8), (8.7, -1.9), (7.2, -3.0),
          (6.0, -3.5), (4.8, -3.1), (4.0, -2.3), (3.4, -3.7), (2.5, -5.6), (-2.6, -5.6)],
         [(-8.6, -5.4), (-7.2, -2.8), (-6.4, -2.9), (-6.3, -4.6)], [(-13.0, -8.6), (-11.2, -4.6), (-8.6, -3.9), (-8.0, -5.2), (-10.6, -6.6)],
         [(-21, -21), (-21.6, -27), (-24.5, -28), (-23, -23)], [(7.6, -17.4), (8.2, -14.6), (9.6, -14.4), (10.6, -18.2)], [(13.0, -21), (14.0, -17.4), (16.4, -17.0), (17.0, -20.4)],
         [(83, 3), (81, 9), (88, 12), (96, 10), (96, 3)], [(-60, -47), (-58, -40), (-49, -42), (-46, -50)], [(18, -64), (24, -55), (32, -56), (30, -66), (20, -70)],
         [(56, -48), (66, -54), (80, -50), (96, -48), (96, -42), (60, -42)]]
# The arms of the river, from the west: points and half their width in kilometers.
RIVERS = {
    "ota": ([(-3.2, 13), (-1.6, 10.5), (-0.7, 8.2), (-0.9, 6.6), (0.2, 5.0), (0.95, 3.7), (1.0, 2.75), (0.5, 2.3), (0.05, 1.75), (-0.08, 1.0), (0.0, 0.06)], 0.075, 0.075),
    "yamate": ([(0.10, 1.90), (-0.35, 1.82), (-1.2, 1.62), (-2.05, 1.15), (-2.42, 0.2), (-2.45, -0.8), (-2.3, -1.9), (-2.45, -3.3)], 0.045, 0.075),
    "fukushima": ([(-1.2, 1.62), (-1.62, 0.8), (-1.72, -0.3), (-1.95, -1.3), (-2.3, -1.9)], 0.035, 0.045),
    "tenma": ([(-0.05, 1.45), (-0.65, 1.20), (-0.92, 0.6), (-1.02, -0.3), (-1.12, -1.2), (-1.15, -2.4), (-1.25, -4.4)], 0.050, 0.090),
    "honkawa": ([(0.0, 0.06), (-0.17, -0.22), (-0.27, -0.6), (-0.36, -1.1), (-0.42, -1.8), (-0.32, -2.7), (-0.25, -4.6)], 0.060, 0.115),
    "motoyasu": ([(0.0, 0.06), (0.13, -0.22), (0.13, -0.7), (0.20, -1.3), (0.33, -2.2), (0.60, -3.4), (0.75, -4.4)], 0.042, 0.085),
    "kyobashi": ([(1.0, 2.75), (1.32, 2.1), (1.62, 1.45), (1.60, 0.5), (1.56, -0.5), (1.45, -1.4), (1.18, -2.5), (1.02, -3.6), (0.85, -4.6)], 0.045, 0.080),
    "enko": ([(1.62, 1.45), (2.02, 0.85), (2.18, 0.1), (2.75, -0.45), (2.92, -1.4), (2.72, -2.6), (2.95, -4.1)], 0.040, 0.085),
}
HILLS = [(2.02, -1.25, 0.24, 0.52, 71), (2.35, 1.75, 0.75, 0.40, 139), (-0.75, -3.75, 0.16, 0.20, 40), (3.75, -3.1, 0.50, 0.60, 160), (0.95, -6.35, 0.40, 0.55, 57)]
RAIL = [(-13, -6.9), (-8.0, -4.3), (-5.5, -3.55), (-4.0, -2.4), (-3.0, -0.75), (-2.85, 0.35), (-2.2, 1.35), (-1.2, 1.80), (-0.2, 1.95), (0.6, 1.62), (1.5, 0.95), (2.35, 0.28), (3.4, 0.05), (4.7, -1.2), (6.4, -2.0), (8.4, -2.4)]
TURN = np.deg2rad(7.0)                        # how far the streets are turned from north


def grid(size, wide):
    """x and y of every pixel, in kilometers."""
    a = (np.arange(size) + 0.5) / size * wide - wide / 2
    return np.meshgrid(a.astype(np.float32), -a.astype(np.float32))


def to_pixels(points, size, wide):
    return [((x + wide / 2) / wide * size, (wide / 2 - y) / wide * size) for x, y in points]


def rough(points, step, much):
    """Puts bends into a line, a few at every scale."""
    line = [np.array(p, float) for p in points]
    while max(np.linalg.norm(b - a) for a, b in zip(line, line[1:])) > step:
        out = [line[0]]
        for a, b in zip(line, line[1:]):
            long = np.linalg.norm(b - a)
            if long > step:
                side = np.array([-(b - a)[1], (b - a)[0]])
                out.append((a + b) / 2 + side * dice.normal(0, much))
            out.append(b)
        line = out
    return [tuple(p) for p in line]


def oval(x, y, long, wide, turn, step=0.12):
    a = np.linspace(0, np.pi * 2, 14, endpoint=False)
    k = 1 + dice.normal(0, 0.16, 14)
    t = np.deg2rad(turn)
    p, q = np.cos(a) * long * k, np.sin(a) * wide * k
    out = [(x + u * np.cos(t) - v * np.sin(t), y + u * np.sin(t) + v * np.cos(t)) for u, v in zip(p, q)]
    return rough(out + out[:1], step, 0.17)


def noise(size, cells, seed):
    """Smooth noise from -1 to 1 with that many cells across."""
    r = np.random.default_rng(seed)
    small = Image.fromarray(r.uniform(-1, 1, (cells + 3, cells + 3)).astype(np.float32))
    big = small.resize((size, size), Image.BICUBIC, box=(1, 1, cells + 1, cells + 1))
    return np.asarray(big)


def ridges(size, wide, across, octaves, seed):
    """Mountains worn by water, from 0 to 1. across: kilometers of the largest ones.

    Every octave counts for less where the ones before it are steep. That leaves sharp
    ridges with side valleys and smooth slopes between them.
    """
    x, y = grid(size, wide)
    values = np.random.default_rng(seed).uniform(0, 1, 0x10000).astype(np.float32)
    u, v = x / across, y / across
    out, much, total = np.zeros_like(x), 1.0, 0.0
    dx, dy = np.zeros_like(x), np.zeros_like(x)
    for i in range(octaves):
        iu, iv = np.floor(u).astype(np.int32), np.floor(v).astype(np.int32)
        fu, fv = u - iu, v - iv
        at = lambda a, b: values[((iu + a) * 7919 + (iv + b) * 104729 + i * 31337) & 0xFFFF]
        p, q, r, t = at(0, 0), at(1, 0), at(0, 1), at(1, 1)
        su, sv = fu * fu * fu * (fu * (fu * 6 - 15) + 10), fv * fv * fv * (fv * (fv * 6 - 15) + 10)
        n = p + (q - p) * su + (r - p) * sv + (p - q - r + t) * su * sv
        dx += (30 * fu * fu * (fu * (fu - 2) + 1)) * ((q - p) + (p - q - r + t) * sv)
        dy += (30 * fv * fv * (fv * (fv - 2) + 1)) * ((r - p) + (p - q - r + t) * su)
        out += much * n / (1 + dx * dx + dy * dy)
        total += much
        much *= 0.5
        u, v = 1.6 * u - 1.2 * v, 1.2 * u + 1.6 * v
    out /= total
    return np.clip((out - 0.05) / 0.55, 0, 1)


def blur(a, r):
    reach = int(np.ceil(r * 2.5))
    k = np.exp(-0.5 * (np.arange(-reach, reach + 1) / r) ** 2)
    a = a.astype(np.float32)
    for axis in (0, 1):
        wide = np.pad(a, [(reach, reach) if i == axis else (0, 0) for i in (0, 1)], "edge")
        n = a.shape[axis]
        a = sum(np.take(wide, range(i, i + n), axis) * w for i, w in enumerate((k / k.sum()).astype(np.float32)))
    return a


def distance(mask, pixel):
    """Kilometers from every pixel to the nearest one in the mask (jump flooding)."""
    n = mask.shape[0]
    ys, xs = np.mgrid[0:n, 0:n].astype(np.int32)
    bx = np.where(mask, xs, -99999)
    by = np.where(mask, ys, -99999)
    step = n // 2
    while step >= 1:
        for dy in (-step, 0, step):
            for dx in (-step, 0, step):
                if dx == dy == 0:
                    continue
                ax, ay = np.full_like(bx, -99999), np.full_like(by, -99999)
                sy = slice(max(dy, 0), n + min(dy, 0)); ty = slice(max(-dy, 0), n + min(-dy, 0))
                sx = slice(max(dx, 0), n + min(dx, 0)); tx = slice(max(-dx, 0), n + min(-dx, 0))
                ax[ty, tx], ay[ty, tx] = bx[sy, sx], by[sy, sx]
                nearer = (ax - xs).astype(np.float32) ** 2 + (ay - ys).astype(np.float32) ** 2 < (bx - xs).astype(np.float32) ** 2 + (by - ys).astype(np.float32) ** 2
                bx, by = np.where(nearer, ax, bx), np.where(nearer, ay, by)
        step //= 2
    return np.sqrt((bx - xs).astype(np.float32) ** 2 + (by - ys).astype(np.float32) ** 2) * pixel


def light(height, pixel):
    """Sunlight on the slopes, 1 on level ground. height in meters, pixel in meters."""
    gy, gx = np.gradient(height, pixel)
    n = np.stack([-gx * 1.5, gy * 1.5, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=0)
    return np.clip((n * SUN[:, None, None]).sum(0) / SUN[2], 0.15, 1.95)


def byte(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


# --- the outlines, the same for both maps -------------------------------------

coast = rough(COAST[:16], 0.35, 0.13) + rough(COAST[15:46], 0.30, 0.03)[1:] + rough(COAST[45:], 0.35, 0.13)[1:]
shikoku = rough(SHIKOKU[:-2], 0.35, 0.12)
isles = [oval(*i) for i in ISLES]
bights = [oval(*b) for b in BIGHTS]
rivers = {}
for name, (line, a, b) in RIVERS.items():
    bent = rough(line, 0.25, 0.035)
    rivers[name] = (bent, np.linspace(a, b, len(bent)))


def land_mask(size, wide, fine=2):
    """1 on land, 0 on water, with soft edges."""
    n = size * fine
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    d.polygon(to_pixels(coast + [(120, 5), (120, 120), (-120, 120), (-120, -42)], n, wide), fill=255)
    d.polygon(to_pixels(shikoku + [(-6, -120), (120, -120), (120, -44)], n, wide), fill=255)
    for i in isles:
        d.polygon(to_pixels(i, n, wide), fill=255)
    for b in bights:
        d.polygon(to_pixels(b, n, wide), fill=0)
    scale = n / wide
    for line, half in rivers.values():
        for (a, b), w in zip(zip(line, line[1:]), half):
            pa, pb = to_pixels([a, b], n, wide)
            d.line([pa, pb], fill=0, width=max(int(round(w * 2 * scale)), 1))
            r = w * scale
            d.ellipse([pb[0] - r, pb[1] - r, pb[0] + r, pb[1] + r], fill=0)
    return np.asarray(im.resize((size, size), Image.BOX)).astype(np.float32) / 255


def flat_mask(size, wide):
    im = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(im)
    for f in FLATS:
        d.polygon(to_pixels(rough(f + f[:1], 0.8, 0.10) if f is not FLATS[0] else f, size, wide), fill=255)
    return np.asarray(im) > 127


def add_hills(height, x, y):
    for cx, cy, rx, ry, up in HILLS:
        r = np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
        height = np.maximum(height, up * np.clip(1.25 - r, 0, 1) ** 1.2 * 1.15)
    return height


def main():
    # --- the bay ---
    n = 2048
    pixel = BAY / n
    x, y = grid(n, BAY)
    land = land_mask(n, BAY)
    from_sea = distance(land < 0.5, pixel)
    from_flat = distance(flat_mask(n, BAY) | (land < 0.5), pixel)
    far_north = np.clip((y + 10) / 60, 0, 1)
    peaks = ridges(n, BAY, 9.0, 8, 300)
    rise = 1 - np.exp(-from_flat / 1.5)
    height = land * rise * (60 + 900 * peaks * (1 + 0.5 * far_north) + 100 * far_north)
    height *= np.clip(from_sea / 0.35, 0.1, 1)
    big = blur(height, 0.8)
    near = np.clip(blur(land, 1.0), 0, 1)
    wide = blur(land, 14)
    out = np.dstack([byte(near), byte(wide), byte(big / 1200), byte(light(big, pixel * 1000) / 2)])
    Image.fromarray(out).save(OUT / "bay_map.png", optimize=True)

    # --- around the city ---
    n = 2048
    pixel = CITY / n
    x, y = grid(n, CITY)
    mask = land_mask(n, CITY)
    k = BAY / 2048
    box = [(BAY - CITY) / 2 / k, (BAY - CITY) / 2 / k, (BAY + CITY) / 2 / k, (BAY + CITY) / 2 / k]
    crop = np.asarray(Image.fromarray(height.astype(np.float32)).resize((n, n), Image.BICUBIC, box=box))
    dry = distance(flat_mask(n, CITY) | (mask < 0.5), pixel)
    gullies = ridges(n, CITY, 1.1, 6, 500)
    fine = np.maximum(crop, 0) * (0.75 + 0.6 * gullies) * np.clip(dry / 0.30, 0, 1)
    fine = add_hills(fine, x, y) * (mask > 0.5)
    fine = blur(fine, 1.2)
    shade = light(fine, pixel * 1000)

    # Streets and blocks, at twice that size.
    m = 4096
    X, Y = grid(m, CITY)
    up = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((m, m), Image.BILINEAR))
    hill = up(fine)
    level = np.clip(1.3 - hill / 14.0, 0, 1)
    middle = np.hypot(X - 0.3, (Y + 0.6) * 0.9)
    valley = np.exp(-((X - np.interp(Y, [2, 4, 6, 8], [0.2, 0.8, -0.4, -0.8])) / 0.9) ** 2) * (Y > 1.8) * np.exp(-(Y - 2) / 4.5)
    west = np.exp(-((Y + 4.0 + (X + 6) * 0.3) / 0.5) ** 2) * (X < -3.0) * 0.6
    east = np.exp(-((Y + 1.6) / 0.9) ** 2) * (X > 3.0) * (X < 8.2) * 0.75
    lumps = up(noise(1024, 30, 71)) * 0.22 + up(noise(1024, 90, 72)) * 0.12
    built = np.maximum(np.maximum(1.35 - middle / 3.6, valley * 0.9), np.maximum(west, east)) + lumps
    built = np.clip((built - 0.12) * 3.0, 0, 1) * level
    built[(Y < -3.0) & (middle > 2.6)] *= 0.8

    c, s = np.cos(TURN), np.sin(TURN)
    U, V = X * c + Y * s, -X * s + Y * c        # along the streets
    # Blocks of a hundred meters or so, with their rows shifted by quarter.
    quarter = (np.floor(U / 0.9) * 7 + np.floor(V / 1.1) * 13).astype(int)
    wide_, deep = 0.118 + 0.022 * (quarter % 3), 0.072 + 0.016 * (quarter % 4)
    bu, bv = U / wide_, V / deep
    iu, iv = np.floor(bu).astype(int), np.floor(bv).astype(int)
    fu, fv = (bu - iu) * wide_, (bv - iv) * deep
    edge = np.minimum(np.minimum(fu, wide_ - fu), np.minimum(fv, deep - fv))
    key = ((iu * 73856093) ^ (iv * 19349663) ^ (quarter * 83492791)) & 0xFFFF
    luck = np.random.default_rng(5).uniform(0, 1, (4, 0x10000)).astype(np.float32)
    tone, brown, use, _ = (l[key] for l in luck)
    # Roof tiles: gray, bluish or brown. These are the colors as the light leaves them, not as saved.
    color = np.stack([0.098 + 0.050 * tone + 0.040 * brown, 0.096 + 0.050 * tone + 0.014 * brown, 0.096 + 0.052 * tone - 0.012 * brown], -1)
    yard = use > 0.965                            # schools, temples, open lots
    color[yard] = (0.24, 0.205, 0.145)
    park = use < 0.035
    color[park] = (0.052, 0.078, 0.032)
    modern = (use > 0.93) & ~yard & (middle < 1.6)
    color[modern] = (0.27, 0.26, 0.24)
    street = np.array([0.190, 0.172, 0.140])
    lane = np.clip((0.0055 - edge) / 0.004 + 0.5, 0, 1)[..., None]
    color = color * (1 - lane) + street * lane
    cover = built.copy()
    # Out of town, blocks thin out one by one.
    cover = np.where(built < 0.98, np.clip((built - tone * 0.85) * 5 + 0.2, 0, 1), 1.0)
    cover[park] = np.minimum(cover[park], 0.9)

    paint = Image.new("RGBA", (m, m), (0, 0, 0, 0))
    d = ImageDraw.Draw(paint)
    px = m / CITY

    def srgb(rgb):
        return tuple(int(round(255 * (12.92 * v if v < 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055))) for v in rgb)

    def line(points, wide, rgb, a=255):
        d.line(to_pixels(points, m, CITY), fill=srgb(rgb) + (a,), width=max(int(round(wide * px)), 1), joint="curve")

    def box_(cx, cy, w, h, rgb, turn=TURN, a=255):
        p = [(cx + u * np.cos(turn) - v * np.sin(turn), cy + u * np.sin(turn) + v * np.cos(turn)) for u, v in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))]
        d.polygon(to_pixels(p, m, CITY), fill=srgb(rgb) + (a,))
        return p

    SAND, PALE, ROOF, DARK = (0.285, 0.245, 0.170), (0.34, 0.32, 0.28), (0.13, 0.125, 0.12), (0.075, 0.07, 0.065)
    # Fire lanes torn through the wooden town that summer.
    for a, b, w in [((-2.3, -0.62), (2.0, -0.30), 0.085), ((0.95, 0.35), (1.15, -1.9), 0.050), ((-0.70, 0.9), (-0.62, -1.7), 0.045), ((-2.2, -1.65), (1.3, -1.35), 0.045)]:
        line([a, b], w, (0.250, 0.215, 0.155))
    # The avenues with their trams.
    for road in ([(-2.9, -0.05), (-1.3, -0.12), (-0.35, 0.02), (0.35, 0.03), (1.1, -0.02), (2.2, 0.08)], [(0.62, 0.05), (0.70, -1.2), (0.95, -2.6), (1.35, -4.7)],
                 [(0.70, -1.2), (1.5, -1.05), (1.78, -0.6), (2.15, 0.1)], [(-0.30, 0.02), (-0.35, 1.8)], [(0.62, 0.05), (0.95, 1.3)], [(-1.9, -2.9), (-1.0, -2.75), (0.1, -2.6), (1.0, -2.55), (2.6, -2.4)],
                 [(-6.5, -4.0), (-4.2, -2.75), (-2.95, -1.2), (-2.9, 0.1)], [(2.2, 0.1), (3.6, -0.5), (5.0, -1.6), (7.6, -2.3)], [(-0.2, 1.8), (0.6, 3.0), (0.3, 4.9), (-0.5, 7.0)]):
        line(road, 0.026, street * 0.95)
    # The army's parade grounds and the castle inside its moat.
    box_(0.16, 0.50, 0.42, 0.62, SAND)
    box_(2.95, 0.72, 0.85, 0.34, SAND)
    for i in range(6):
        for k in range(3):
            box_(0.92 + i * 0.045, 0.35 + k * 0.17, 0.018, 0.14, ROOF)
    box_(0.60, 0.72, 0.40, 0.44, (0.055, 0.080, 0.034))
    # Factories by the water, the port and the small airfield.
    for cx, cy, many in [(-1.72, -3.45, 7), (-0.82, -4.15, 6), (5.0, -1.45, 7), (1.75, -4.6, 6)]:
        box_(cx, cy, 0.62, 0.52, (0.20, 0.185, 0.155))
        for i in range(many):
            box_(cx - 0.24 + i * 0.48 / (many - 1), cy + 0.04, 0.055, 0.36, (0.17, 0.165, 0.16) if i % 3 else (0.25, 0.245, 0.235))
    box_(0.27, -3.65, 0.42, 1.10, (0.105, 0.130, 0.055))
    line([(0.22, -3.15), (0.32, -4.18)], 0.075, PALE)
    for i in range(7):
        box_(1.18 + i * 0.13, -5.22, 0.07, 0.20, (0.21, 0.20, 0.19))
    line(RAIL, 0.030, (0.120, 0.105, 0.090))
    line([(2.35, 0.28), (2.3, -0.9), (2.05, -2.0), (1.75, -3.2), (1.75, -4.4)], 0.014, (0.120, 0.105, 0.090))
    box_(2.35, 0.26, 0.62, 0.12, (0.125, 0.110, 0.095), turn=-0.12)
    box_(2.25, 0.17, 0.12, 0.035, PALE, turn=-0.12)
    # Large roofs in the middle: the bank, the town hall, the exhibition hall with its dome.
    for cx, cy, w, h in [(0.42, -0.15, 0.040, 0.050), (0.40, -0.62, 0.050, 0.060), (0.215, 0.0, 0.030, 0.050), (0.60, -0.05, 0.050, 0.060), (0.55, -0.25, 0.035, 0.040), (0.85, -0.12, 0.045, 0.045)]:
        box_(cx, cy, w, h, (0.36, 0.35, 0.325))
    over = np.asarray(paint).astype(np.float32) / 255
    linear = np.where(over[..., :3] < 0.04045, over[..., :3] / 12.92, ((over[..., :3] + 0.055) / 1.055) ** 2.4)
    a = over[..., 3:4]
    color = color * (1 - a) + linear * a
    cover = np.maximum(cover * (1 - a[..., 0]), a[..., 0] * np.where(hill > 25, 0.2, 1.0))

    # Water again, and the bridges over it. A bridge counts as land.
    water = 1 - np.asarray(Image.fromarray(byte(mask)).resize((m, m), Image.BILINEAR)).astype(np.float32) / 255
    moat = Image.new("L", (m, m), 0)
    dm = ImageDraw.Draw(moat)
    for w, h, fill in ((0.46, 0.50, 255), (0.34, 0.38, 0)):
        p = [(0.60 + u * np.cos(TURN) - v * np.sin(TURN), 0.72 + u * np.sin(TURN) + v * np.cos(TURN)) for u, v in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))]
        dm.polygon(to_pixels(p, m, CITY), fill=fill)
    water = np.maximum(water, np.asarray(moat).astype(np.float32) / 255)
    bridges = Image.new("L", (m, m), 0)
    db = ImageDraw.Draw(bridges)

    def bridge(points, wide):
        db.line(to_pixels(points, m, CITY), fill=255, width=max(int(round(wide * px)), 2))

    bridge([(-0.22, 0.015), (0.24, 0.035)], 0.026)          # the T: across the river
    bridge([(0.0, 0.025), (-0.005, -0.14)], 0.022)          # and down to the island
    for road in ([(-2.9, -0.05), (-1.3, -0.12), (-0.35, 0.02)], [(0.35, 0.03), (1.1, -0.02), (2.2, 0.08)], [(-1.9, -2.9), (-1.0, -2.75), (0.1, -2.6), (1.0, -2.55), (2.6, -2.4)],
                 [(-2.6, -0.62), (0.4, -0.42)], [(-2.7, 0.75), (-0.5, 0.60)], [(-0.75, -1.62), (0.5, -1.55)], [(1.2, -0.95), (1.9, -0.92)], [(1.2, 0.62), (1.9, 0.55)], [(1.9, -0.55), (3.3, -0.75)], RAIL):
        bridge(road, 0.017)
    b = np.asarray(bridges).astype(np.float32) / 255 * (water > 0.3)
    color = color * (1 - b[..., None]) + np.array(PALE) * b[..., None]
    cover = np.maximum(cover, b)
    water = np.minimum(water, 1 - b)
    cover *= 1 - np.clip(water, 0, 1)

    saved = np.where(color < 0.0031308, color * 12.92, 1.055 * np.clip(color, 0.0001, 1) ** (1 / 2.4) - 0.055)
    # The last bits of color hold nothing, and without them the file is half the size.
    rgb = (byte(saved) // 3 * 3)
    rgb[cover < 0.01] = 70
    Image.fromarray(np.dstack([rgb, byte(np.round(cover * 15) / 15)])).save(OUT / "city_map.png", optimize=True)
    dry_ = np.asarray(Image.fromarray(byte(1 - water)).resize((n, n), Image.BOX))
    Image.fromarray(np.dstack([dry_, byte(shade / 2), byte(fine / 1200)])).save(OUT / "city_land.png", optimize=True)

    if len(sys.argv) > 1:
        see = pathlib.Path(sys.argv[1])
        sea = np.array([0.02, 0.06, 0.09])
        green = np.array([0.05, 0.075, 0.03])
        def show(l, sh, up_, col=None, cov=None):
            g = green * sh[..., None] * 2.2
            if col is not None:
                g = g * (1 - cov[..., None]) + col * 2.5 * cov[..., None]
            g = g * l[..., None] + sea * 1.5 * (1 - l[..., None])
            return byte(np.clip(g, 0, 1) ** (1 / 2.2))
        Image.fromarray(show(land, light(big, BAY / 2048 * 1000), big)).resize((1400, 1400)).save(see / "bay.jpg", quality=90)
        full = show(1 - water, up(shade), hill, color, cover)
        Image.fromarray(full).resize((1400, 1400), Image.LANCZOS).save(see / "city.jpg", quality=90)
        k = int(m / 2)
        Image.fromarray(full[k - 700:k + 700, k - 700:k + 700]).save(see / "middle.jpg", quality=90)


main()

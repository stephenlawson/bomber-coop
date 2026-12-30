"""Builds the jeep and the trucks from the real vehicles' measurements.

    python tools/build_vehicles.py [jeep] [cargo_truck] [cargo_truck_open] [fuel_truck] [japanese_truck]

Makes assets/models/site_<name>.glb and a simple site_<name>_far.glb for each, on the
ground at y 0, the front at -z. The materials' names say which paint they get in
scripts/scenery_models.gd. The texture coordinates are not for textures: the first is
how little light gets to a corner, the second how dirty it is, or below zero how worn.
shaders/prop.gdshader reads them. Needs numpy. vehicle_shapes.py has the tools.
"""
import math
import sys

import numpy as np

from prepare_models import MODELS
from vehicle_shapes import SIMPLE, Vehicle, circle, front, left, oblong, rear, right, rounded, star, step, tilted, top, unit


def turned(points):
    """An outline drawn as (z, y) for the +x side, where forward is to the right."""
    return [(-z, y) for z, y in points]


def wrapped(half, end, radius, ahead=1.0):
    """The back of a body with round corners, seen from behind: across 0 is the middle,
    and past the corners it runs forward along the sides. ahead=-1 is a front."""
    bend = radius * math.pi / 2
    flat = half - radius

    def on(u, v):
        a = np.abs(u)
        t = np.clip((a - flat) / radius, 0, math.pi / 2)
        x = np.minimum(a, flat) + radius * np.sin(t)
        z = end - ahead * (radius * (1 - np.cos(t)) + np.maximum(a - flat - bend, 0))
        return np.sign(u) * x * ahead, v, z
    on.at = lambda z: flat + bend + abs(end - z) - radius
    return on


def pathway(points, radius=0.0, steps=5):
    """A bent line in the side view (z, y), by the length along it: place and normal."""
    p = np.array(_softened(points, radius, steps), float)
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])

    def at(v):
        z, y = np.interp(v, long, p[:, 0]), np.interp(v, long, p[:, 1])
        e = 0.004
        dz = np.interp(v + e, long, p[:, 0]) - np.interp(v - e, long, p[:, 0])
        dy = np.interp(v + e, long, p[:, 1]) - np.interp(v - e, long, p[:, 1])
        size = np.maximum(np.hypot(dz, dy), 1e-9)
        return z, y, dy / size, -dz / size
    at.long = long[-1]
    at.where = lambda z: float(np.interp(-z, -p[:, 0], long))
    return at


def _softened(points, radius, steps):
    if not np.any(radius):
        return points
    radii = [0] + ([radius] * (len(points) - 2) if np.isscalar(radius) else list(radius)) + [0]
    far = (points[0][0], points[0][1])
    loop = rounded(list(points), radii, steps)
    return loop if loop[0] == far else loop


def mudguard(path, edge, roll=0.02):
    """A fender: (x, length along the path), its outer edge past "edge" rolled down."""
    def on(u, v):
        z, y, nz, ny = path(v)
        t = np.clip((u - edge) / roll, 0, math.pi / 2)
        down = roll * (1 - np.cos(t)) + np.maximum(u - edge - roll * math.pi / 2, 0)
        return np.minimum(u, edge) + roll * np.sin(t), y - ny * down, z - nz * down
    return on


def bonnet(rows, corner, crown=0.0):
    """A hood between frames (z, half its width, top, how far the sides go down). Across
    runs from 0 in the middle: 1 is the start of the round corner, 2 its end, 3 the
    lower edge of the side. Up is -z."""
    r = np.array(sorted(rows, key=lambda row: -row[0]), float)

    def on(u, v):
        half, high, drop = (np.interp(v, -r[:, 0], r[:, k]) for k in (1, 2, 3))
        a = np.abs(u)
        c = np.interp(v, -r[:, 0], np.broadcast_to(corner, len(r)))
        t = np.clip(a - 1, 0, 1) * math.pi / 2
        x = np.minimum(a, 1) * (half - c) + c * np.sin(t)
        y = high - crown * (np.minimum(a, 1) ** 2) - c * (1 - np.cos(t)) - np.maximum(a - 2, 0) * (drop - c)
        return np.sign(u) * x, y, -v
    return on


BEND = [-3, -2, -1.67, -1.33, -1, -0.75, -0.40, 0, 0.40, 0.75, 1, 1.33, 1.67, 2, 3]    # across a hood


def arc(a, b, sag, steps=8, side=(0, -1, 0)):
    a, b, side = np.array(a, float), np.array(b, float), np.array(side, float)
    return [tuple(a + (b - a) * t + side * sag * 4 * t * (1 - t)) for t in np.linspace(0, 1, steps + 1)]


def bent(points, radius, steps=4):
    """A line in space with round corners."""
    p = [np.array(q, float) for q in points]
    steps = 1 if SIMPLE[0] else steps
    out = [p[0]]
    for i in range(1, len(p) - 1):
        a, b = p[i - 1] - p[i], p[i + 1] - p[i]
        back = min(radius, np.linalg.norm(a) * 0.49, np.linalg.norm(b) * 0.49)
        a, b = p[i] + unit(a) * back, p[i] + unit(b) * back
        out += [a * (1 - t) ** 2 + p[i] * 2 * t * (1 - t) + b * t * t for t in np.linspace(0, 1, steps + 1)]
    return out + [p[-1]]


def hoop(middle, radius, axis, n=20):
    n = min(n, 8) if SIMPLE[0] else n
    axis = unit(axis)
    a = unit(np.cross(axis, [0.0, 1, 0] if abs(axis[1]) < 0.9 else [1.0, 0, 0]))
    b = np.cross(axis, a)
    return [np.array(middle) + (a * math.cos(math.tau * i / n) + b * math.sin(math.tau * i / n)) * radius for i in range(n)]


def spring(car, x, z, y, long, leaves=5, wide=0.05, thick=0.009, sag=0.07):
    """A leaf spring under an axle."""
    for i in range(1 if car.far else min(leaves, 4)):
        half = long / 2 * (1 - i * 0.8 / leaves)
        low = lambda t: y - sag * (1 - (t * half / (long / 2)) ** 2) - i * thick
        path = [(x, low(t), z + t * half) for t in np.linspace(-1, 1, 5)]
        car.beam("rim", path, [(-wide / 2, -thick / 2), (wide / 2, -thick / 2), (wide / 2, thick / 2), (-wide / 2, thick / 2)], dirt=0.5)
    for end in (-1, 1):
        car.box("rim", (x, y + 0.03, z + end * long / 2), (wide * 0.8, 0.09, 0.03), dirt=0.5)
    for end in (-0.05, 0.05):
        car.tube("rim", [(x - wide * 0.6, y - sag - leaves * thick, z + end), (x - wide * 0.6, y + 0.05, z + end)], 0.007, 5, dirt=0.5, small=True)


def axle(car, half, y, z, tube=0.045, ball=0.15, off=0.0, nose=-1):
    car.rod("rim", (-half, y, z), (half, y, z), tube, 8, dirt=0.5)
    car.pillow("rim", (off, y, z), (ball * 2, ball * 2, ball * 1.7), 2.2, 6, 10, dirt=0.5)
    car.lathe("rim", [(ball * 0.62, 0), (ball * 0.45, ball * 0.7), (ball * 0.25, ball * 1.2), (0, ball * 1.2)], (off, y, z + nose * ball * 0.5), (0, 0, nose), 10, dirt=0.5)


def lamp(car, at, radius, deep, glass="lamp", shell="green", sides=16, ring="steel", axis=(0, 0, -1)):
    """A headlight: a bowl, a rim and domed glass."""
    r = radius
    car.lathe(shell, [(0, -deep), (r * 0.45, -deep * 0.94), (r * 0.80, -deep * 0.62), (r * 0.98, -deep * 0.12), (r, 0), (r * 0.93, r * 0.02)], at, axis, sides, dirt=0.1)
    car.tube(ring, hoop(np.array(at) + np.array(axis) * r * 0.03, r * 0.965, axis, sides), r * 0.07, 5, closed=True, small=True)
    if glass == "lamp" and not car.far:             # you look into the bowl behind the glass
        car.lathe("lamp", [(r * 0.93, r * 0.025), (r * 0.78, -r * 0.20), (r * 0.50, -r * 0.38), (r * 0.22, -r * 0.45), (0, -r * 0.46)], at, axis, sides)
        car.lathe("ivory", [(r * 0.10, -r * 0.45), (r * 0.13, -r * 0.22), (r * 0.08, -r * 0.12), (0, -r * 0.10)], at, axis, 8, small=True)
        car.lathe("pane", [(r * 0.94, r * 0.03), (r * 0.70, r * 0.14), (r * 0.38, r * 0.22), (0, r * 0.25)], at, axis, sides)
    else:
        car.lathe(glass, [(r * 0.92, r * 0.03), (r * 0.70, r * 0.14), (r * 0.38, r * 0.22), (0, r * 0.25)], at, axis, sides, small=radius < 0.09)


def steering_wheel(car, middle, axis, radius, foot):
    axis = unit(axis)
    car.tube("black", hoop(middle, radius, axis, 24), 0.0125, 6, closed=True, keep=True)
    a = unit(np.cross(axis, [1.0, 0, 0]))
    b = np.cross(axis, a)
    low = np.array(middle) - axis * 0.035
    for w in (0.3, 0.3 + math.tau / 3, 0.3 + math.tau * 2 / 3):
        car.tube("steel", [low, np.array(middle) + (a * math.cos(w) + b * math.sin(w)) * radius], 0.006, 5, small=True)
    car.lathe("black", [(0.032, -0.01), (0.030, 0.012), (0.018, 0.020), (0, 0.022)], low, axis, 10, small=True)
    car.rod("green", low, foot, 0.019, 8)


# --- the jeep: a Willys MB of 1943 ---------------------------------------------------

def jeep(car):
    fore, aft, track, tire = -1.11, 0.92, 0.6225, 0.365
    tub = wrapped(0.725, 1.42, 0.07)
    s = tub.at
    side = [(0, 0.50), (s(1.32), 0.50), (s(1.245), 0.795), (s(0.60), 0.795), (s(0.475), 0.455), (s(-0.53), 0.455), (s(-0.53), 1.000), (s(-0.25), 1.012), (s(-0.13), 0.615), (s(0.38), 0.615), (s(0.52), 0.965), (0, 0.965)]
    round_ = [0, 0.05, 0.11, 0.11, 0.06, 0.02, 0.02, 0.05, 0.13, 0.13, 0.09, 0]
    half = rounded(side, round_, 6)
    half = half[1:-1]
    outline = half + [(-u, v) for u, v in reversed(half)]
    car.sheet("green", tub, outline, thick=0.007, longest=0.24, off=0.004, bead=0.0085)
    car.box("green", (0, 0.505, -0.02), (1.43, 0.022, 1.02), dirt=0.55)
    car.box("green", (0, 0.505, 0.95), (0.98, 0.022, 0.92), dirt=0.55)
    for k in range(7):                              # ribs in the floor
        car.box("green", (0, 0.519, -0.05 + k * 0.17), (1.10, 0.012, 0.030), 0.005, dirt=0.55, small=True)
    for _ in car.both():
        car.box("green", (0.603, 0.803, 0.92), (0.232, 0.014, 0.86), 0.005, dirt=0.2)      # over the back wheel
        car.box("green", (0.488, 0.65, 0.92), (0.012, 0.30, 0.86), dirt=0.3)
        for z in (0.496, 1.344):
            car.box("rim", (0.603, 0.65, z), (0.232, 0.30, 0.012), dirt=0.3)
        car.box("rim", (0.70, 0.50, 0.13), (0.035, 0.07, 0.62), 0.008, dirt=0.4)

    # The cowl, the dashboard and the windshield.
    cowl = bonnet([(-0.20, 0.728, 1.030, 0.06), (-0.40, 0.728, 1.040, 0.06), (-0.545, 0.700, 1.036, 0.08)], 0.045, 0.010)
    car.skin("green", cowl, BEND, [0.205, 0.30, 0.40, 0.47, 0.540])
    wall = rear(-0.225)
    car.sheet("green", wall, oblong(-0.715, 0.775, 0.715, 1.012, 0.03), thick=0.02, longest=0.25)
    car.sheet("green", lambda u, v: (u, v, -0.50 - 0.10 * step(0.75, 0.5, v)), oblong(-0.71, 0.49, 0.71, 1.0), thick=0.01, longest=0.3)
    car.bead("green", wall, [(-0.71, 0.778), (0.71, 0.778)], 0.012, closed=False)
    for x, y, r in ((0.0, 0.905, 0.050), (-0.105, 0.935, 0.030), (-0.105, 0.865, 0.030), (0.105, 0.935, 0.030), (0.105, 0.865, 0.030)):
        car.lathe("steel", [(r, -0.004), (r, 0.006), (r * 0.86, 0.008), (r * 0.84, 0.003), (0, 0.003)], (x, y, -0.225), (0, 0, 1), 14, small=True)
        car.mark("black", rear(-0.2215), circle(x, y, r * 0.84, 14), small=True)
        car.mark("ivory", rear(-0.2205), [(x - r * 0.05, y - r * 0.1), (x + r * 0.05, y - r * 0.1), (x + r * 0.45, y + r * 0.6), (x + r * 0.40, y + r * 0.62)], small=True)
    for x in (-0.24, -0.20, 0.20, 0.25, 0.30):
        car.lathe("black", [(0.007, 0), (0.007, 0.016), (0.013, 0.018), (0.011, 0.026), (0, 0.027)], (x, 0.850, -0.225), (0, 0, 1), 8, small=True)
    car.mark("steel", wall, oblong(0.38, 0.87, 0.52, 0.94), small=True)            # data plates
    car.mark("steel", wall, oblong(0.54, 0.87, 0.64, 0.94), small=True)
    lean = 0.17
    with car.at((0, 1.050, -0.425), x=lean):
        glass = front(0.0)
        panes = [oblong(0.028, 0.085, 0.640, 0.510, 0.025), oblong(-0.640, 0.085, -0.028, 0.510, 0.025)]
        car.sheet("green", glass, oblong(-0.700, 0.0, 0.700, 0.565, 0.055), panes, thick=0.022, longest=0.5)
        car.bead("green", glass, oblong(-0.692, 0.008, 0.692, 0.557, 0.05), 0.013, lift=-0.011)
        for pane in panes:
            car.bead("edge", glass, pane, 0.0075, 5, lift=0.002, small=True)
            car.mark("pane", glass, pane, lift=-0.010, longest=1, keep=True)
        for x in (-0.33, 0.33):
            car.rod("black", (x, 0.525, -0.018), (x + 0.10, 0.215, -0.016), 0.005, 5, small=True)
            car.box("black", (x + 0.104, 0.205, -0.012), (0.012, 0.20, 0.010), z=0.31, small=True)
            car.box("rim", (x, 0.532, -0.010), (0.05, 0.035, 0.045), 0.008, small=True)
        for x in (-0.700, 0.700):                   # hinge arms at both ends
            car.box("green", (x, 0.055, 0.005), (0.028, 0.15, 0.055), 0.008)
            car.bolt("steel", (x + math.copysign(0.013, x), 0.02, 0.0), (x, 0, 0), 0.018, 0.012)
        car.tube("green", bent([(-0.705, 0.30, 0.0), (-0.80, 0.33, -0.01), (-0.80, 0.36, -0.01)], 0.03), 0.007, 6, small=True)
        car.lathe("green", [(0, 0.012), (0.040, 0.010), (0.056, 0.0), (0.056, -0.006), (0, -0.006)], (-0.80, 0.40, -0.01), (0.15, 0, -1), 14)
        car.lathe("mirror", [(0.052, 0.007), (0, 0.0075)], (-0.80, 0.40, -0.01), (-0.15, 0, 1), 14, small=True)
    steering_wheel(car, (-0.335, 1.085, 0.045), (0, 0.66, 0.75), 0.205, (-0.345, 0.62, -0.50))
    for x, z, high, tilt in ((0.0, -0.10, 0.36, 0.22), (0.075, 0.03, 0.24, 0.10), (0.125, 0.03, 0.24, 0.02), (-0.06, -0.25, 0.30, 0.30)):
        car.tube("black", bent([(x, 0.52, z), (x, 0.52 + high * 0.5, z), (x - 0.02, 0.52 + high, z + high * tilt)], 0.08), 0.008, 5, small=True)
        car.pillow("black", (x - 0.02, 0.525 + high, z + high * tilt), (0.036, 0.036, 0.036), 2, 5, 8, small=True)
    car.pillow("rim", (0.02, 0.55, -0.16), (0.36, 0.16, 0.62), 3.5, 5, 10, dirt=0.3)     # the hump over the gearbox

    # Seats: canvas over tube frames.
    for x in (-0.355, 0.355):
        car.pillow("cloth", (x, 0.690, 0.205), (0.46, 0.105, 0.44), 7, 6, 16, flat=2.8, x=-0.10, dirt=0.15)
        car.pillow("cloth", (x, 0.905, 0.475), (0.45, 0.33, 0.085), 5, 6, 16, flat=4, x=-0.16, dirt=0.12)
        for e in (-0.215, 0.215):
            car.tube("green", bent([(x + e, 0.52, -0.01), (x + e, 0.645, -0.01), (x + e, 0.630, 0.42), (x + e, 1.03, 0.51)], 0.06), 0.0125, 6)
            car.rod("green", (x + e, 0.63, 0.40), (x + e, 0.52, 0.42), 0.012, 6, small=True)
        car.rod("green", (x - 0.215, 1.03, 0.51), (x + 0.215, 1.03, 0.51), 0.0125, 6)
    car.pillow("cloth", (0, 0.745, 1.10), (0.92, 0.11, 0.40), 9, 6, 20, flat=2.8, dirt=0.15)
    car.pillow("cloth", (0, 0.930, 1.325), (0.90, 0.30, 0.085), 7, 6, 20, flat=4, x=-0.14, dirt=0.12)
    for e in (-0.44, 0.44):
        car.tube("green", bent([(e, 0.52, 0.93), (e, 0.70, 0.93), (e, 0.69, 1.30), (e, 1.05, 1.36)], 0.05), 0.0125, 6)
    car.rod("green", (-0.44, 1.05, 1.36), (0.44, 1.05, 1.36), 0.0125, 6)

    # The hood, the grille and what is behind them.
    hood = bonnet([(-0.535, 0.668, 1.034, 0.150), (-1.410, 0.480, 0.985, 0.110)], [0.045, 0.040], 0.014)
    car.skin("green", hood, BEND, [0.555, 0.60, 0.77, 0.94, 1.11, 1.28, 1.38, 1.412], 0.008)
    car.tube("green", [hood(u, np.array(0.552)) for u in np.linspace(-2, 2, 17)], 0.010, 6, small=True)
    car.box("black", (0, 0.72, -0.95), (0.62, 0.46, 0.80), dirt=0.3)
    nose = wrapped(0.478, -1.428, 0.028, -1.0)
    slots = [oblong(x - 0.0155, 0.585, x + 0.0155, 0.905, 0.0155, 2) for x in np.arange(-4, 5) * 0.0565]
    eyes = [circle(x, 0.800, 0.088, 20) for x in (-0.368, 0.368)] + [circle(x, 0.640, 0.036, 12) for x in (-0.368, 0.368)]
    car.sheet("green", nose, rounded([(-0.55, 0.500), (0.55, 0.500), (0.55, 0.930), (0.44, 0.974), (-0.44, 0.974), (-0.55, 0.930)], [0.0, 0.0, 0.03, 0.05, 0.05, 0.03]), [] if car.far else slots + eyes, thick=0.018, longest=0.20)
    if car.far:
        for x in np.arange(-4, 5) * 0.0565:
            car.mark("black", nose, oblong(x - 0.0155, 0.585, x + 0.0155, 0.905), keep=True)
        for x in (-0.368, 0.368):
            car.mark("lamp", nose, circle(x, 0.800, 0.080, 8), keep=True)
    car.box("black", (0, 0.74, -1.34), (0.78, 0.42, 0.07), dirt=0.25)
    for x in (-0.368, 0.368):
        lamp(car, (x, 0.800, -1.422), 0.084, 0.10)
        car.lathe("lamp", [(0.033, -0.01), (0.031, 0.004), (0.018, 0.010), (0, 0.011)], (x, 0.640, -1.420), (0, 0, -1), 12, small=True)
    for e in (-0.29, 0.29):                         # blocks the folded windshield lies on
        car.box("rim", (e, 0.992, -1.20), (0.055, 0.030, 0.075), 0.006, small=True)
    for m in car.both():
        for z in (-0.72, -1.27):                    # hood catches
            v = -z
            x, y, _ = hood(np.array(2.6), np.array(v))
            car.box("rim", (x + 0.006, y - 0.015, z), (0.014, 0.075, 0.030), 0.004, small=True)
            car.rod("steel", (x + 0.012, y - 0.045, z - 0.012), (x + 0.012, y + 0.018, z - 0.012), 0.004, 5, small=True)

    # Fenders: flat on top, the edge rolled down, then down to the step.
    line = pathway([(-0.500, 0.475), (-0.735, 0.868), (-1.440, 0.868), (-1.452, 0.810)], [0.14, 0.022], 6)
    wing = mudguard(line, 0.765, 0.020)
    end = line.long
    for _ in car.both():
        shape = rounded([(0.44, end), (0.46, 0.55), (0.665, 0.42), (0.665, 0.0), (0.822, 0.0), (0.822, end - 0.09), (0.775, end)], [0, 0.0, 0.03, 0, 0, 0.06, 0.03])
        car.sheet("green", wing, shape, thick=0.007, longest=0.24, off=0.0045, dirt=0.12)
        car.sheet("rim", right(0.47), turned([(-1.40, 0.866), (-0.60, 0.866), (-0.52, 0.50), (-0.70, 0.50), (-0.80, 0.62), (-1.34, 0.62)]), thick=0.006, longest=0.4, dirt=0.4)
        car.sheet("rim", front(-0.545), oblong(-0.70, 0.47, -0.42, 0.99), thick=0.006, longest=0.4, dirt=0.3)
    with car.at((-0.66, 0.90, -1.30)):              # the blackout driving light and its guard
        lamp(car, (0, 0.045, 0), 0.052, 0.07, "black", ring="green", sides=12)
        car.tube("green", bent([(-0.075, -0.03, -0.045), (-0.075, 0.11, -0.045), (0.075, 0.11, -0.045), (0.075, -0.03, -0.045)], 0.06), 0.006, 5, small=True)

    # What is underneath.
    for _ in car.both():
        car.beam("rim", [(0.36, 0.44, 1.40), (0.36, 0.44, 0.60), (0.36, 0.42, 0.10), (0.36, 0.42, -0.80), (0.36, 0.45, -1.62)], oblong(-0.022, -0.045, 0.022, 0.045), dirt=0.45)
        spring(car, 0.44, fore, 0.365, 0.92, 4, 0.045, 0.009, 0.05)
        spring(car, 0.52, aft, 0.365, 1.06, 5, 0.045, 0.009, 0.05)
        car.rod("rim", (0.42, 0.40, fore + 0.02), (0.40, 0.66, fore + 0.10), 0.018, 8, dirt=0.4)
        car.wheel((track, tire, fore), tire, 0.168, 0.212, "combat", 19, 24, 0.13)
        car.wheel((track, tire, aft), tire, 0.168, 0.212, "combat", 19, 24, 0.31)
    axle(car, 0.56, tire, fore, 0.038, 0.125, 0.18, 1)
    axle(car, 0.56, tire, aft, 0.038, 0.125, 0.18, -1)
    car.pillow("rim", (0.02, 0.42, -0.25), (0.34, 0.26, 0.62), 3, 6, 10, dirt=0.5)
    for a, b in (((0.12, 0.42, 0.05), (0.18, 0.375, 0.76)), ((0.14, 0.40, -0.45), (0.18, 0.375, -0.95))):
        car.rod("steel", a, b, 0.026, 8, dirt=0.6)
    car.rod("rim", (-0.54, 0.33, fore + 0.12), (0.54, 0.33, fore + 0.12), 0.013, 6, dirt=0.5)
    car.lathe("rust", [(0.0, -0.24), (0.055, -0.23), (0.062, -0.21), (0.062, 0.21), (0.055, 0.23), (0, 0.24)], (0.47, 0.375, 0.22), (0, 0, 1), 10, dirt=0.4)
    car.tube("rust", bent([(0.47, 0.375, 0.45), (0.47, 0.34, 0.55), (0.72, 0.33, 0.62)], 0.06), 0.020, 7, dirt=0.4)

    # Bumpers, hook, lights, spare wheel, can and tools.
    car.beam("green", [(-0.665, 0.520, -1.630), (0.665, 0.520, -1.630)], rounded([(-0.020, -0.052), (0.032, -0.052), (0.032, 0.052), (-0.020, 0.052)], [0.004, 0.016, 0.016, 0.004], 3), wear=0.45, dirt=0.1)
    for _ in car.both():
        car.box("rim", (0.36, 0.520, -1.585), (0.08, 0.075, 0.06), 0.006, dirt=0.3)
        for x in (0.33, 0.39):
            car.bolt("steel", (x, 0.52, -1.660), (0, 0, -1), 0.010, 0.009)
        car.tube("green", bent([(0.27, 0.500, 1.43), (0.27, 0.500, 1.515), (0.55, 0.500, 1.515), (0.55, 0.500, 1.43)], 0.05), 0.022, 7, wear=0.4)
        car.tube("rim", bent([(0.735, 0.900, 0.74), (0.765, 0.900, 0.75), (0.765, 0.900, 0.93), (0.735, 0.900, 0.94)], 0.02), 0.007, 6, small=True)
        car.lathe("redlamp", [(0.026, -0.01), (0.026, 0.004), (0.022, 0.008), (0, 0.009)], (0.732, 0.880, 1.33), (1, 0, 0), 12, small=True)
        car.lathe("rim", [(0.034, -0.03), (0.036, 0.010), (0.030, 0.014), (0, 0.014)], (0.625, 0.700, 1.445), (0, 0, 1), 12, small=True)
        car.lathe("redlamp", [(0.026, 0.014), (0.018, 0.018), (0, 0.019)], (0.625, 0.700, 1.445), (0, 0, 1), 10, small=True)
    car.box("rim", (0, 0.45, 1.44), (0.16, 0.11, 0.05), 0.008, dirt=0.3)
    car.tube("steel", bent([(0, 0.45, 1.46), (0, 0.45, 1.53), (0, 0.51, 1.55), (0, 0.50, 1.49)], 0.03), 0.016, 7, dirt=0.3)
    with car.at((0.27, 0.800, 1.525), y=-math.pi / 2):
        car.wheel((0, 0, 0), tire, 0.168, 0.212, "combat", 19, 24, 0.05, drum=False, flat=False, dirt=0.15)
    car.rod("rim", (0.27, 0.80, 1.40), (0.27, 0.80, 1.50), 0.05, 8)
    jerrycan(car, (-0.445, 0.555, 1.525))
    for y in (0.65, 0.85):
        car.box("cloth", (-0.445, y, 1.522), (0.362, 0.030, 0.182), small=True)
    car.box("rim", (-0.445, 0.545, 1.52), (0.38, 0.02, 0.20), 0.004)
    tools(car, -0.742)

    # Markings.
    ring = circle(0, 0.99, 0.225, 32)
    flat_hood = lambda u, v: hood(u / (0.62 - (v - 0.535) * 0.215), v)
    car.mark("white", flat_hood, ring, [circle(0, 0.99, 0.203, 32)], longest=0.10, keep=True)
    car.mark("white", flat_hood, star(0, 0.99, 0.195), longest=0.10, keep=True)
    for mirror in (1, -1):
        def plate(u, v, m=mirror):                  # along the side of the hood
            return hood(m * (2 + (1.0 - v)), 0.555 + (u if m > 0 else 0.857 - u))
        car.write("white", lambda u, v: plate(u, 0.02 + v / 0.115), "20317164", 0.46, 0.012, 0.062)
    car.mark("white", tub, star(s(-0.375), 0.800, 0.085))
    car.mark("white", tub, star(-s(-0.375), 0.800, 0.085))
    car.mark("white", tub, star(0.0 - 0.15, 0.885, 0.050), small=True)
    car.write("white", front(-1.6625), "20 AF", 0.52, 0.495, 0.050)
    car.write("white", front(-1.6625), "SV 14", -0.52, 0.495, 0.050)


def jerrycan(car, foot):
    """The five gallon can: three handles, and a pressed cross on its sides."""
    x, y, z = foot
    with car.at((x, y, z)):
        body = rounded([(-0.170, 0), (0.170, 0), (0.170, 0.400), (0.105, 0.462), (-0.170, 0.462)], [0.03, 0.03, 0.04, 0.03, 0.04], 3)
        car.block("green", rear(0.080), body, 0.160, 0.016, dirt=0.1)
        for sign in (-1, 1):
            face = rear(0.0805) if sign > 0 else front(-0.0805)
            car.gap("rim", face, [(-0.115, 0.07), (0.115, 0.36)], 0.020, 0.001)
            car.gap("rim", face, [(-0.115, 0.36), (0.115, 0.07)], 0.020, 0.0012)
        for e in (-0.045, 0.0, 0.045):
            car.tube("green", bent([(-0.125, 0.455, e), (-0.125, 0.505, e), (0.055, 0.505, e), (0.055, 0.455, e)], 0.02, 2), 0.008, 5, small=True)
        car.lathe("green", [(0.030, 0), (0.032, 0.03), (0.024, 0.038), (0, 0.038)], (0.125, 0.435, 0), (0.65, 0.75, 0), 10, small=True)


def tools(car, x):
    """Axe and shovel strapped to the left side."""
    car.tube("wood", [(x, 0.560, 0.42), (x, 0.565, 0.10), (x, 0.555, -0.36)], [0.015, 0.014, 0.017], 7, small=False)
    car.block("rim", left(x - 0.010), rounded([(-0.335, 0.60), (-0.415, 0.60), (-0.430, 0.515), (-0.325, 0.450), (-0.320, 0.515)], 0.012, 2), 0.022, 0.006, keep=False)
    car.tube("wood", [(x, 0.500, -0.46), (x, 0.500, 0.12)], 0.016, 7)
    blade = rounded([(0.12, 0.485), (0.17, 0.425), (0.35, 0.430), (0.43, 0.500), (0.35, 0.570), (0.17, 0.575), (0.12, 0.515)], [0.01, 0.03, 0.05, 0.05, 0.05, 0.03, 0.01], 3)
    car.sheet("rim", lambda u, v: (x - 0.012 - 0.020 * np.cos((v - 0.5) * 18), v, u), blade, thick=0.004, longest=0.1, off=0.003, dirt=0.3)
    car.tube("wood", bent([(x, 0.500, -0.46), (x, 0.555, -0.50), (x, 0.555, -0.56), (x, 0.445, -0.56), (x, 0.445, -0.50), (x, 0.500, -0.46)], 0.02, 2), 0.010, 5, small=True)
    for z in (-0.20, 0.06):
        car.box("belt", (x - 0.002, 0.53, z), (0.042, 0.125, 0.024), 0.006, small=True)


# --- cabs, hoods and loads of the trucks -------------------------------------------------

class Cabin:
    """A closed cab with round corners and a round roof. Across is the way round it from
    the middle of the front, toward the left side (-x), and up is the height."""

    def __init__(self, half, fore, aft, low, high, corners, shoulder, crown=0.03, lean=0.0, belt=1.5):
        self.half, self.fore, self.aft, self.low, self.high, self.shoulder, self.crown, self.lean, self.belt = half, fore, aft, low, high, shoulder, crown, lean, belt
        self.rf, self.rb = corners
        self.a = np.cumsum([half - self.rf, self.rf * math.pi / 2, aft - fore - self.rf - self.rb, self.rb * math.pi / 2, half - self.rb])
        self.over = high - shoulder + shoulder * math.pi / 2

    def __call__(self, u, v):
        a, r = np.abs(u), self.shoulder
        t1, t2 = np.clip((a - self.a[0]) / self.rf, 0, math.pi / 2), np.clip((a - self.a[2]) / self.rb, 0, math.pi / 2)
        x = np.minimum(a, self.a[0]) + self.rf * np.sin(t1) - self.rb * (1 - np.cos(t2)) - np.maximum(a - self.a[3], 0)
        z = self.fore + self.rf * (1 - np.cos(t1)) + np.clip(a - self.a[1], 0, self.a[2] - self.a[1]) + self.rb * np.sin(t2)
        t = np.clip((v - self.high + r) / r, 0, math.pi / 2)
        s = 1 - np.clip(v - self.over, 0, 1)
        d = r * (1 - np.cos(t))
        middle = (self.fore + self.aft) / 2
        x, z = (x - np.sin(t1 + t2) * d) * s, middle + (z + np.cos(t1 + t2) * d - middle) * s
        y = np.minimum(v, self.high - r) + r * np.sin(t) + self.crown * (1 - s * s)
        z = z + self.lean * np.maximum(y - self.belt, 0) * np.clip((self.aft - z) / (self.aft - self.fore), 0, 1)
        return -np.sign(u) * x, y, z

    def side(self, z):
        """How far round a place on the left side is. The right side is minus this."""
        return self.a[1] + z - self.fore - self.rf

    def rear(self, x):
        return self.a[4] + x

    def shell(self, car, look, holes, thick=0.03, longest=0.45, off=0.007):
        end = self.high - self.shoulder
        car.sheet(look, self, [(-self.a[4], self.low), (self.a[4], self.low), (self.a[4], end), (-self.a[4], end)], holes, thick, longest, off)
        a, bend = self.a, np.linspace(0, 1, 6)
        half = [0.0, a[0] * 0.55] + list(a[0] + (a[1] - a[0]) * bend) + [(a[1] + a[2]) / 2] + list(a[2] + (a[3] - a[2]) * bend) + [a[3] + (a[4] - a[3]) * 0.45, a[4]]
        car.skin(look, self, [-u for u in half[:0:-1]] + half, [end + self.shoulder * math.pi / 2 * t for t in (0, 0.25, 0.5, 0.75, 1)] + [self.over + t for t in (0.25, 0.6, 0.985)], thick)
        for hole in holes:
            car.bead(look, self, hole, 0.009, 4, lift=0.001, small=True)
            car.mark("pane", self, hole, lift=-thick * 0.6, longest=0.6, off=0.01, keep=True)


def door(car, cab, z0, z1, low, high, window, corner=0.05):
    """Both doors: a gap all round, a sill under the window, hinges and a handle."""
    for m in (1, -1):
        line = rounded([(m * cab.side(z), y) for z, y in ((z0, low), (z1, low), (z1, high), (z0, high))], [corner * 1.6, corner, corner, corner * 1.6], 3)
        car.gap("black", cab, line, 0.011, 0.002, closed=True)
        car.bead("green", cab, [(m * cab.side(z0 + 0.03), window - 0.055), (m * cab.side(z1 - 0.03), window - 0.055)], 0.010, 5, closed=False, small=True)
        x = -m * (cab.half + 0.012)
        for y in (low + 0.16, window - 0.10):
            car.tube("rim", [(x, y - 0.045, z0 - 0.004), (x, y + 0.045, z0 - 0.004)], 0.013, 6, small=True)
        car.tube("steel", bent([(x + m * 0.02, window - 0.13, z1 - 0.09), (x - m * 0.035, window - 0.13, z1 - 0.09), (x - m * 0.035, window - 0.13, z1 - 0.21)], 0.02, 2), 0.009, 5, small=True)


def side_of(hood, m, start, long, up=2.85):
    """The side of a hood as a surface that reads from left to right, y in meters."""
    def on(u, v):
        x, y0, _ = hood(np.array(2.0), start + u * 0 + long / 2)
        _, y1, _ = hood(np.array(3.0), start + u * 0 + long / 2)
        return hood(m * (3 - v / (y0 - y1)), start + (u if m > 0 else long - u))
    return on


def louvers(car, hood, first, last, count, low, high, wide=0.045):
    """Slots pressed out of both sides of a hood. Heights go from 2 at the top to 3."""
    for m in (1, -1):
        for v in np.linspace(first, last, count):
            top_, bottom = (np.array(hood(np.array(m * q), np.array(v))) for q in (low, high))
            ahead = np.array(hood(np.array(m * low), np.array(v + 0.01))) - top_
            ahead = unit(ahead)
            out = np.array([m, 0.0, 0]) * 0.020
            a, b = top_ - ahead * wide / 2, bottom - ahead * wide / 2
            c, d = top_ + ahead * wide * 0.35, bottom + ahead * wide * 0.35
            down = unit(bottom - top_) * 0.02
            p = [a + out, b + out, c, d, a - down, b + down, a, b]
            car.put("green", p, [(0, 1, 3), (0, 3, 2), (0, 2, 4), (1, 5, 3)], 60, False, small=True) if m < 0 else car.put("green", p, [(0, 3, 1), (0, 2, 3), (0, 4, 2), (1, 3, 5)], 60, False, small=True)
            car.put("black", [a + out * 0.9, b + out * 0.9, b, a], [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)], 60, False, small=True)


def bow(half, low, high, square=2.6, n=24, spring_=0.0):
    """The shape of a hoop that holds canvas: straight sides, then a flat arch."""
    line = []
    for i in range(n + 1):
        t = math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        line.append((math.copysign(abs(c) ** (2 / square), c) * half, low + s ** (2 / square) * (high - low)))
    return line


def canvas(car, half, hem, low, high, places, seed=3):
    """Canvas over hoops: it hangs in between, is drawn tight at them and creased."""
    rng = np.random.default_rng(seed)
    count = 7 if car.far else 16
    each = 2 if car.far else 4
    zs, sag = [], []
    for a, b in zip(places, places[1:]):
        for t in np.arange(each) / each:
            zs.append(a + (b - a) * t); sag.append(math.sin(math.pi * t) ** 0.8)
    zs.append(places[-1]); sag.append(0.0)
    arch = np.array(bow(half, low, high, 2.5, count))
    rows = []
    phase = rng.random(8) * 6
    for z, s in zip(zs, sag):
        row = []
        side = [(half, hem + (low - hem) * t) for t in (0, 0.35, 0.7)]
        line = np.array(side + [tuple(p) for p in arch] + [(-x, y) for x, y in side[::-1]])
        long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        for (x, y), l in zip(line, long):
            up = step(low, high, y)
            n = unit(np.array([x / half ** 2, max(y - low, 0) / (high - low) ** 2]))
            # drawn into the gap between the hoops, and creases that run to where it is tied
            fold = 0.016 * math.sin(l * 9 + z * 5 + phase[0]) * s + 0.008 * math.sin(z * 11 + l * 4 + phase[1]) * (1 - up) + 0.010 * math.sin(l * 15 - z * 10 + phase[2]) * s
            deep = s * (0.062 * up + 0.004 * (1 - up)) - abs(fold)
            hang = 0.018 * math.sin(z * 8 + phase[3]) + 0.022 * s if y <= hem + 0.01 else 0.0
            row.append((x - n[0] * deep, y - n[1] * deep + hang, z))
        rows.append(row)
    car.grid("tarp", rows, 0.0 if car.far else 0.012, around=True)
    return rows


def pair(car, x, y, z, radius, wide, rim, apart, lugs=16, sides=18, spin=0.0):
    """Two wheels side by side at the end of a back axle, on the +x side."""
    car.wheel((x + apart / 2, y, z), radius, wide, rim, "rear", lugs, sides, spin, drum=False)
    if car.far:
        return
    car.wheel((x - apart / 2, y, z), radius, wide, rim, "inner", lugs, sides, spin + 0.1)


def planks(car, on, x0, x1, y0, y1, count, thick=0.03, look="wood", gap=0.008, **more):
    """Boards side by side, seen from outside."""
    high = (y1 - y0) / count
    for i in range(count):
        car.block(look, on, [(x0, y0 + i * high), (x1, y0 + i * high), (x1, y0 + (i + 1) * high - gap), (x0, y0 + (i + 1) * high - gap)], thick, 0.004, **more)


def seat(car, half, y, z, long=0.45, back=0.48):
    car.pillow("belt", (0, y, z), (half * 2, 0.16, long), 8, 5, 16, flat=3, dirt=0.12)
    car.pillow("belt", (0, y + back * 0.62, z + long * 0.52), (half * 2, back, 0.13), 7, 5, 16, flat=4, x=-0.14, dirt=0.12)


def mirror_(car, foot, m, y):
    x, z = foot
    car.tube("rim", bent([(x, y - 0.32, z), (x + m * 0.17, y - 0.28, z - 0.03), (x + m * 0.19, y + 0.10, z - 0.04)], 0.06), 0.009, 5)
    car.tube("rim", [(x, y + 0.05, z), (x + m * 0.185, y - 0.03, z - 0.035)], 0.007, 5, small=True)
    with car.at((x + m * 0.195, y, z - 0.045), y=-m * 0.15):
        car.box("green", (0, 0, 0), (0.135, 0.20, 0.022), 0.010, keep=True)
        car.mark("mirror", rear(0.0112), oblong(-0.056, -0.088, 0.056, 0.088, 0.01), lift=0.001, small=True)


def tail_lamp(car, at, r=0.035):
    x, y, z = at
    car.lathe("rim", [(0, -0.05), (r * 0.9, -0.04), (r * 1.1, 0.010), (r * 0.9, 0.014), (0, 0.014)], at, (0, 0, 1), 12, small=True)
    car.lathe("redlamp", [(r * 0.8, 0.013), (r * 0.5, 0.020), (0, 0.021)], at, (0, 0, 1), 10, small=True)


def pintle(car, y, z):
    car.box("rim", (0, y, z), (0.20, 0.17, 0.04), 0.01, dirt=0.3)
    car.tube("rim", bent([(0, y + 0.03, z), (0, y + 0.03, z + 0.11), (0, y - 0.05, z + 0.12), (0, y - 0.05, z + 0.03)], 0.04), 0.024, 7, dirt=0.3)


# --- the cargo truck: a GMC CCKW-353 -------------------------------------------------

def cargo_truck(car, covered=True):
    tire, rim = 0.465, 0.262
    fore, aft = -2.62, (0.98, 2.10)
    cab = Cabin(0.815, -1.60, -0.36, 1.04, 2.235, (0.13, 0.17), 0.125, 0.045, 0.12, 1.62)
    L = cab.side
    screens = [oblong(0.030, 1.665, 0.690, 2.065, 0.045), oblong(-0.690, 1.665, -0.030, 2.065, 0.045)]
    if car.far:
        screens = [oblong(-0.690, 1.665, 0.690, 2.065)]
    doors = [oblong(L(-1.335), 1.665, L(-0.605), 2.060, 0.06), oblong(-L(-0.605), 1.665, -L(-1.335), 2.060, 0.06)]
    behind = [oblong(cab.a[4] - 0.30, 1.70, cab.a[4] - 0.02, 2.00, 0.04)]
    cab.shell(car, "green", screens + doors + ([] if car.far else behind))
    door(car, cab, -1.425, -0.525, 1.07, 2.115, 1.665)
    car.box("black", (0, 1.06, -0.98), (1.56, 0.03, 1.16), dirt=0.4)
    car.sheet("green", rear(-1.34), oblong(-0.78, 1.30, 0.78, 1.63), thick=0.03, longest=0.6)
    seat(car, 0.70, 1.33, -0.75, 0.46, 0.55)
    steering_wheel(car, (-0.38, 1.66, -1.10), (0, 0.80, 0.60), 0.215, (-0.40, 1.15, -1.52))
    for x in (0.05, 0.13):
        car.tube("black", [(x, 1.06, -1.20), (x - 0.02, 1.40, -1.08)], 0.010, 5, small=True)
    for x in (-0.36, 0.36):
        car.rod("black", (x, 2.055, -1.565), (x + 0.13, 1.76, -1.605), 0.006, 5, small=True)
    car.box("green", (0, 1.645, -1.625), (0.62, 0.02, 0.10), 0.008, small=True)            # the vent in the cowl
    for m in (-1, 1):
        mirror_(car, (m * 0.80, -1.44), m, 1.86)

    # The hood opens in two halves from a hinge in the middle. Louvers in its sides.
    hood = bonnet([(-1.585, 0.660, 1.605, 0.47), (-3.085, 0.385, 1.485, 0.42)], [0.10, 0.085], 0.045)
    car.skin("green", hood, BEND, [1.575, 1.62, 1.95, 2.30, 2.65, 3.0, 3.075, 3.085], 0.012)
    car.tube("green", [hood(np.array(0.0), np.array(v)) for v in (1.60, 3.07)], 0.011, 6)
    louvers(car, hood, 1.90, 2.86, 5 if car.far else 15, 2.30, 2.82)
    for m in (1, -1):
        for v in (1.80, 2.95):
            x, y, z = hood(np.array(m * 2.55), np.array(v))
            car.box("rim", (x + m * 0.008, y, z), (0.018, 0.10, 0.035), 0.005, small=True)
    car.box("black", (0, 1.05, -2.35), (0.72, 0.66, 1.42), dirt=0.3)
    shell = wrapped(0.400, -3.115, 0.060, -1.0)
    core = oblong(-0.300, 0.865, 0.300, 1.395, 0.06)
    car.sheet("green", shell, rounded([(-0.47, 0.76), (0.47, 0.76), (0.47, 1.36), (0.27, 1.475), (-0.27, 1.475), (-0.47, 1.36)], [0, 0, 0.12, 0.14, 0.14, 0.12]), [core], 0.03, 0.4, 0.005)
    car.bead("green", shell, core, 0.012, 5, small=True)
    car.box("black", (0, 1.12, -3.055), (0.66, 0.58, 0.02))
    if not car.far:
        for x in np.linspace(-0.27, 0.27, 13):
            car.box("rim", (x, 1.13, -3.075), (0.006, 0.53, 0.012), small=True)
    car.lathe("steel", [(0.045, 0), (0.048, 0.02), (0.02, 0.035), (0, 0.035)], (0, 1.475, -3.07), (0, 1, 0), 10, small=True)
    for m in (-1, 1):
        lamp(car, (m * 0.545, 1.245, -3.13), 0.098, 0.13)
        car.rod("rim", (m * 0.545, 1.09, -3.08), (m * 0.545, 1.16, -3.08), 0.022, 6)
        for e in (-0.055, 0.055):                   # a guard in front of each lamp
            car.tube("green", bent([(m * 0.545 + e, 1.09, -3.23), (m * 0.545 + e, 1.375, -3.23), (m * 0.545 + e, 1.375, -3.05)], 0.08), 0.007, 5, small=True)
        car.tube("green", [(m * 0.545 - 0.11, 1.245, -3.235), (m * 0.545 + 0.11, 1.245, -3.235)], 0.007, 5, small=True)
        car.lathe("lamp", [(0.030, -0.03), (0.030, 0.005), (0.015, 0.012), (0, 0.013)], (m * 0.76, 1.155, -3.12), (0, 0, -1), 10, small=True)
        car.box("rim", (m * 0.76, 1.14, -3.09), (0.055, 0.075, 0.055), 0.015, small=True)

    # The brush guard of flat bars, and the bumper.
    for x in np.linspace(-0.42, 0.42, 5 if car.far else 9):
        car.tube("green", bent([(x, 0.70, -3.345), (x, 1.33, -3.345), (x * 0.95, 1.455, -3.13)], 0.14), 0.012, 6, keep=True)
    for y in (0.86, 1.10, 1.32):
        car.beam("green", [(-0.45, y, -3.335), (0.45, y, -3.335)], [(-0.004, -0.022), (0.004, -0.022), (0.004, 0.022), (-0.004, 0.022)])
    car.beam("green", bent([(-1.05, 0.655, -3.30), (-0.94, 0.655, -3.385), (0.94, 0.655, -3.385), (1.05, 0.655, -3.30)], 0.05, 2), rounded([(-0.035, -0.115), (0.035, -0.115), (0.035, 0.115), (-0.035, 0.115)], 0.014, 2), wear=0.4, dirt=0.12)
    for m in (-1, 1):
        car.tube("rim", bent([(m * 0.43, 0.66, -3.40), (m * 0.43, 0.66, -3.49), (m * 0.43, 0.575, -3.48), (m * 0.43, 0.575, -3.41)], 0.035), 0.017, 7)
        for e in (-0.05, 0.05):
            car.bolt("steel", (m * 0.62 + e, 0.66, -3.4205), (0, 0, -1), 0.014, 0.012)

    # Fenders, running boards and what sits on them.
    line = pathway([(-1.62, 0.640), (-1.84, 0.640), (-2.13, 1.095), (-3.02, 1.095), (-3.255, 0.835)], [0.10, 0.24, 0.20], 6)
    wing = mudguard(line, 1.055, 0.030)
    for _ in car.both():
        end = line.long
        shape = rounded([(0.38, end - 0.02), (0.38, 1.10), (0.62, 0.30), (0.62, 0.0), (1.125, 0.0), (1.125, end - 0.10), (1.05, end)], [0.03, 0.05, 0.05, 0, 0, 0.06, 0.03])
        car.sheet("green", wing, shape, thick=0.008, longest=0.30, off=0.006, dirt=0.12)
        car.sheet("rim", right(0.44), turned([(-3.05, 1.09), (-1.62, 1.09), (-1.62, 0.70), (-2.0, 0.70), (-2.2, 0.90), (-3.0, 0.90)]), thick=0.008, longest=0.7, dirt=0.4)
        car.box("green", (0.855, 0.628, -1.05), (0.47, 0.030, 1.16), 0.008, dirt=0.35, wear=0.0)
        for k in range(6):                          # treads on the running board
            car.box("rim", (0.90 + k * 0.03 - 0.06, 0.646, -1.05), (0.008, 0.007, 1.02), dirt=0.4, small=True)
        for z in (-1.50, -0.62):
            car.box("rim", (0.70, 0.59, z), (0.42, 0.05, 0.05), dirt=0.4)
        car.sheet("rim", right(0.62), turned([(-1.60, 1.06), (-0.40, 1.06), (-0.40, 0.65), (-1.60, 0.65)]), thick=0.008, longest=0.7, dirt=0.35)
    with car.at((0.845, 0.845, 0.055)):             # the fuel tank on the right
        car.block("green", rear(0.30), oblong(-0.225, -0.215, 0.225, 0.215, 0.085, 4), 0.60, 0.018, dirt=0.2)
        for z in (-0.18, 0.18):
            car.tube("rim", [(x, y, z) for x, y in oblong(-0.232, -0.222, 0.232, 0.222, 0.09, 3)], 0.010, 5, closed=True, small=True)
        car.lathe("rim", [(0.045, 0), (0.048, 0.05), (0.02, 0.06), (0, 0.06)], (0.10, 0.205, -0.1), (0.3, 1, 0), 10, small=True)
    with car.at((-0.845, 0.845, 0.04)):             # and a box for tools on the left
        car.box("green", (0, 0, 0), (0.42, 0.40, 0.60), 0.014, dirt=0.2)
        car.gap("black", left(-0.2105), oblong(-0.27, -0.17, 0.27, 0.14, 0.01), 0.010, closed=True)
        for z in (-0.15, 0.15):
            car.box("rim", (-0.213, 0.14, z), (0.010, 0.07, 0.030), 0.003, small=True)

    chassis(car, tire, rim, fore, aft, 0.79, 0.205)
    cargo_bed(car, covered)

    # Markings.
    for m in (1, -1):
        car.mark("white", cab, star(m * L(-0.975), 1.36, 0.165))
        car.write("white", side_of(hood, m, 1.95, 0.80), "4243817", 0.40, 0.318, 0.075)
    flat_hood = lambda u, v: hood(u / (0.56 - (v - 1.585) * 0.18), v)
    car.mark("white", flat_hood, star(0, 2.33, 0.21), longest=0.12, keep=True)
    car.write("white", front(-3.4205), "20 AF", 0.79, 0.625, 0.070)
    car.write("white", front(-3.4205), "SV 27", -0.81, 0.625, 0.070)


def chassis(car, tire, rim, fore, aft, track, wide):
    """The frame, axles and wheels of the GMC."""
    rail = rounded([(-0.032, -0.085), (0.032, -0.085), (0.032, 0.085), (-0.032, 0.085)], 0.0)
    for _ in car.both():
        car.beam("rim", [(0.43, 0.735, 3.32), (0.43, 0.735, -1.3), (0.40, 0.70, -3.34)], rail, dirt=0.4)
        spring(car, 0.50, fore, 0.60, 1.10, 5, 0.065, 0.012, 0.06)
        car.wheel((track, tire, fore), tire, wide, rim, "front", 18, 22, 0.13)
        for i, z in enumerate(aft):
            pair(car, 0.866, tire, z, tire, wide, rim, 0.236, 16, 18, 0.2 + i * 0.13)
        for i in range(1 if car.far else 4):        # the long spring over both back axles
            long = 0.62 - i * 0.09
            car.beam("rim", [(0.52, 0.565 + i * 0.016, 1.54 - long), (0.52, 0.66 + i * 0.016, 1.54), (0.52, 0.565 + i * 0.016, 1.54 + long)], [(-0.04, -0.007), (0.04, -0.007), (0.04, 0.007), (-0.04, 0.007)], dirt=0.5)
        car.box("rim", (0.50, 0.66, 1.54), (0.14, 0.18, 0.16), 0.02, dirt=0.4)
        flap = lambda u, v: (u, v, 2.665 + 0.05 * step(1.0, 0.35, v) + 0.006 * np.sin(u * 30))
        car.sheet("rubber", flap, oblong(0.63, 0.36, 1.09, 1.08, 0.03, 2), thick=0.012, longest=0.25, off=0.012, dirt=0.35)
        car.tube("rim", bent([(0.33, 0.70, 3.32), (0.33, 0.70, 3.46), (0.62, 0.70, 3.46), (0.62, 0.70, 3.32)], 0.06), 0.028, 7, wear=0.4)
    for z in (-1.9, -0.25, 1.0, 2.2, 3.25):
        car.box("rim", (0, 0.735, z), (0.86, 0.14, 0.06), dirt=0.4)
    axle(car, 0.72, tire, fore, 0.052, 0.17, 0.0, 1)
    for z in aft:
        axle(car, 0.60, tire, z, 0.058, 0.18, 0.0, -1)
    for a, b in (((0, 0.62, -1.15), (0, 0.50, -2.35)), ((0, 0.62, -0.55), (0, 0.50, 0.72)), ((0.1, 0.62, -0.55), (0.1, 0.66, 1.0)), ((0.1, 0.66, 1.0), (0, 0.50, 1.86))):
        car.rod("rim", a, b, 0.036, 7, dirt=0.5)
    car.pillow("rim", (0, 0.66, -0.85), (0.42, 0.36, 0.70), 3, 6, 10, dirt=0.4)
    car.lathe("rust", [(0, -0.36), (0.075, -0.35), (0.085, -0.32), (0.085, 0.32), (0.075, 0.35), (0, 0.36)], (0.30, 0.60, 0.10), (0, 0, 1), 10, dirt=0.4)
    car.tube("rust", bent([(0.30, 0.60, 0.40), (0.30, 0.56, 0.52), (0.62, 0.55, 0.53)], 0.08), 0.030, 7, dirt=0.4)
    pintle(car, 0.735, 3.355)


def cargo_bed(car, covered):
    """Wooden boards in a steel frame, with troop seats that fold up as the sides."""
    z0, z1, half, floor = -0.225, 3.40, 1.055, 1.175
    middle, long = (z0 + z1) / 2, z1 - z0
    for i in range(3 if car.far else 9):            # the floor
        n = 3 if car.far else 9
        w = 2 * half / n
        car.box("wood", (-half + (i + 0.5) * w, floor - 0.02, middle), (w - 0.007, 0.04, long), 0.003, dirt=0.35, keep=True)
    for z in np.linspace(z0 + 0.12, z1 - 0.12, 6):
        car.box("rim", (0, floor - 0.085, z), (2.05, 0.09, 0.07), dirt=0.35)
    for m in (-1, 1):
        car.box("rim", (m * 0.43, 0.90, 1.6), (0.075, 0.16, long), 0.0, dirt=0.4)
    stakes = np.linspace(z0 + 0.05, z1 - 0.05, 7)
    channel = [(-0.034, -0.016), (0.034, -0.016), (0.034, 0.016), (-0.034, 0.016)]
    for _ in car.both():
        car.beam("green", [(half + 0.012, floor - 0.035, z1), (half + 0.012, floor - 0.035, z0)], rounded([(-0.030, -0.075), (0.022, -0.075), (0.022, 0.060), (-0.030, 0.060)], 0.008, 2), dirt=0.2)
        side = right(half)
        planks(car, side, -z1, -z0, floor + 0.03, floor + 0.37, 2, 0.026, "edge", dirt=0.12)
        for y in (1.665, 1.800, 1.935):             # the seats, folded up
            car.block("edge", side, oblong(-z1 + 0.01, y - 0.05, -z0 - 0.01, y + 0.05), 0.024, 0.005, dirt=0.05)
        for z in stakes:
            car.box("green", (half + 0.018, 1.60, z), (0.030, 0.88, 0.062), 0.006, dirt=0.08)
            for y in (1.27, 1.44, 1.665, 1.800, 1.935):
                car.bolt("rim", (half + 0.033, y, z), (1, 0, 0), 0.011, 0.007)
        for z in stakes[1::2]:
            car.box("rim", (half - 0.055, 1.62, z), (0.030, 0.045, 0.030), small=True)
        for z in stakes[:-1]:                       # hooks for the ropes
            car.tube("rim", bent([(half + 0.03, floor - 0.02, z + 0.29), (half + 0.055, floor - 0.02, z + 0.29), (half + 0.055, floor + 0.03, z + 0.29)], 0.01, 1), 0.007, 4, small=True)
        car.lathe("redlamp", [(0.036, -0.004), (0.036, 0.006), (0.028, 0.010), (0, 0.011)], (half + 0.034, floor - 0.035, z1 - 0.20), (1, 0, 0), 10, small=True)
    planks(car, front(z0), -half, half, floor + 0.03, floor + 0.79, 4, 0.03, "edge", dirt=0.1)
    for x in (-0.95, -0.35, 0.35, 0.95):
        car.box("green", (x, floor + 0.40, z0 - 0.012), (0.06, 0.80, 0.028), 0.005)
    planks(car, rear(z1 + 0.03), -half + 0.02, half - 0.02, floor + 0.01, floor + 0.50, 3, 0.03, "green", dirt=0.18)      # the tailgate
    for x in (-0.98, -0.40, 0.40, 0.98):
        car.box("green", (x, floor + 0.24, z1 + 0.040), (0.07, 0.56, 0.022), 0.005, dirt=0.12)
        car.tube("rim", [(x - 0.05, floor - 0.02, z1 + 0.03), (x + 0.05, floor - 0.02, z1 + 0.03)], 0.018, 6, small=True)
    car.box("green", (0, floor - 0.06, z1), (2.16, 0.12, 0.05), 0.008, dirt=0.2)
    car.mark("white", rear(z1 + 0.0305), star(0, floor + 0.25, 0.145), keep=True)
    car.write("white", rear(z1 + 0.0315), "4243817", -0.69, floor + 0.36, 0.052)
    for m in (-1, 1):
        car.tube("steel", arc((m * (half + 0.02), 1.98, z1 + 0.02), (m * 0.98, floor + 0.46, z1 + 0.06), 0.03, 6, (0, 0, -1)), 0.006, 4, small=True)
        tail_lamp(car, (m * 0.80, 1.02, 3.40), 0.040)
        car.box("rim", (m * 0.80, 1.06, 3.37), (0.10, 0.12, 0.03), small=True)
    if not covered:
        return
    hem, low, high = 1.545, 2.20, 2.79
    places = np.linspace(z0 - 0.01, z1 + 0.02, 6)
    for z in places:
        inside = [(x * 0.975, y - 0.018, min(max(z, z0 + 0.03), z1 - 0.02)) for x, y in [(1.075, 1.70)] + bow(1.085, low, high, 2.5, 10) + [(-1.075, 1.70)]]
        car.tube("wood", inside, 0.018, 5)
    rows = canvas(car, 1.118, hem, low, high, places)
    ends = rows[0]
    middle_ = np.array(ends).mean(0)
    # The front is closed. At the back the curtain is rolled up and tied.
    ring = [np.array(p) for p in ends]
    count = len(ring)
    faces = [(i, i + 1, count) for i in range(count - 1)] + [(i + 1, i, count) for i in range(count - 1)] + [(count - 1, 0, count), (0, count - 1, count)]
    car.put("tarp", ring + [middle_ + [0, 0, 0.05]], faces, 30, False)
    curtain = [(x * 0.955, y - 0.075 - 0.025 * math.sin(i * 1.9), z1 + 0.005) for i, (x, y) in enumerate(bow(1.10, low + 0.05, high, 2.5, 16)) if y > low + 0.12]
    car.tube("tarp", curtain, [0.030] + [0.062 + 0.008 * (i % 2) for i in range(len(curtain) - 2)] + [0.030], 8)
    for x in (-0.75, -0.25, 0.25, 0.75):
        y = np.interp(x, *zip(*sorted((p[0], p[1]) for p in curtain)))
        car.tube("belt", hoop((x, y, z1 + 0.005), 0.072, (1, 0, 0), 9), 0.008, 4, closed=True, small=True)
    for m in (-1, 1):                               # ropes along the lower edge
        for a, b in zip(stakes, stakes[1:]):
            c = (a + b) / 2
            for z in (c - 0.20, c + 0.20):
                car.tube("belt", [(m * 1.124, hem + 0.05, z), (m * 1.115, floor + 0.02, c)], 0.0055, 4, small=True)


# --- the fuel truck: a cab-over tractor and an F-1 trailer of 4,000 gallons -----------

def fuel_truck(car):
    tire, rim, wide = 0.51, 0.262, 0.250
    fore, aft = -5.28, -2.62
    cab = Cabin(1.045, -6.235, -4.76, 1.16, 2.545, (0.17, 0.12), 0.115, 0.045, 0.06, 1.75)
    L = cab.side
    screens = [oblong(0.035, 1.76, 0.830, 2.285, 0.05), oblong(-0.830, 1.76, -0.035, 2.285, 0.05)]
    if car.far:
        screens = [oblong(-0.830, 1.76, 0.830, 2.285)]
    doors = [oblong(L(-5.80), 1.80, L(-5.08), 2.285, 0.07), oblong(-L(-5.08), 1.80, -L(-5.80), 2.285, 0.07)]
    behind = [oblong(cab.a[4] - 0.42, 1.85, cab.a[4] - 0.03, 2.20, 0.05), oblong(-cab.a[4] + 0.03, 1.85, -cab.a[4] + 0.42, 2.20, 0.05)]
    cab.shell(car, "green", screens + doors + ([] if car.far else behind))
    door(car, cab, -5.92, -4.97, 1.20, 2.350, 1.80)
    car.box("black", (0, 1.18, -5.50), (2.02, 0.03, 1.40), dirt=0.4)
    car.pillow("rim", (0, 1.38, -5.35), (0.72, 0.55, 1.25), 5, 6, 12, flat=5, dirt=0.2)    # the hump over the engine
    for x in (-0.66, 0.66):
        with car.at((x, 0, 0)):
            seat(car, 0.27, 1.46, -5.22, 0.44, 0.52)
    steering_wheel(car, (-0.62, 1.84, -5.66), (0, 0.88, 0.47), 0.235, (-0.62, 1.22, -5.99))
    car.sheet("green", rear(-5.98), oblong(-0.98, 1.42, 0.98, 1.73), thick=0.04, longest=0.8)
    for x in (-0.42, 0.42):
        car.rod("black", (x, 2.270, -6.225), (x + 0.16, 1.89, -6.25), 0.007, 5, small=True)
    for m in (-1, 1):
        mirror_(car, (m * 1.03, -5.99), m, 2.02)
        lamp(car, (m * 0.80, 1.385, -6.29), 0.100, 0.09)
        car.tube("green", hoop((m * 0.80, 1.385, -6.325), 0.115, (0, 0, 1), 12), 0.007, 5, closed=True, small=True)
        car.box("rim", (m * 0.80, 1.60, -6.245), (0.07, 0.05, 0.06), 0.012, small=True)
        car.lathe("lamp", [(0.024, 0), (0.016, 0.006), (0, 0.007)], (m * 0.80, 1.60, -6.275), (0, 0, -1), 8, small=True)

    # The radiator in the front of the cab, behind a guard of upright bars.
    face = front(-6.245)
    core = oblong(-0.42, 0.80, 0.42, 1.56, 0.07)
    car.sheet("green", face, rounded([(-0.52, 0.70), (0.52, 0.70), (0.52, 1.64), (-0.52, 1.64)], 0.08), [core], 0.05, 0.6)
    car.box("green", (0, 1.17, -6.165), (1.03, 0.93, 0.10), 0.01)
    car.box("black", (0, 1.18, -6.215), (0.90, 0.82, 0.016))
    for x in np.linspace(-0.40, 0.40, 7 if car.far else 13):
        car.tube("green", bent([(x, 0.66, -6.365), (x, 1.53, -6.365), (x, 1.62, -6.25)], 0.08, 3), 0.011, 5, keep=True)
    for y in (0.90, 1.22, 1.50):
        car.beam("green", [(-0.43, y, -6.353), (0.43, y, -6.353)], [(-0.004, -0.024), (0.004, -0.024), (0.004, 0.024), (-0.004, 0.024)])
    car.box("green", (0, 1.05, -6.18), (1.90, 0.24, 0.04), 0.01, dirt=0.15)
    car.beam("green", [(-1.12, 0.655, -6.405), (1.12, 0.655, -6.405)], rounded([(-0.040, -0.120), (0.040, -0.120), (0.040, 0.120), (-0.040, 0.120)], 0.014, 2), wear=0.4, dirt=0.12)
    for m in (-1, 1):
        car.tube("rim", bent([(m * 0.52, 0.66, -6.43), (m * 0.52, 0.66, -6.52), (m * 0.52, 0.565, -6.51), (m * 0.52, 0.565, -6.44)], 0.035), 0.019, 7)

    # Fenders and steps under the cab.
    line = pathway([(-4.55, 0.78), (-4.72, 1.16), (-5.85, 1.16), (-6.02, 0.66)], [0.24, 0.26], 6)
    wing = mudguard(line, 1.130, 0.030)
    back_line = pathway([(-1.94, 0.86), (-2.12, 1.16), (-3.12, 1.16), (-3.30, 0.86)], [0.22, 0.22], 5)
    for _ in car.both():
        car.skin("green", wing, [0.72, 0.95, 1.13, 1.146, 1.161, 1.195], line.long * np.linspace(0, 1, 21), 0.008, dirt=0.12)
        car.skin("green", mudguard(back_line, 1.10, 0.025), [0.58, 0.85, 1.10, 1.113, 1.126, 1.16], back_line.long * np.linspace(0, 1, 15), 0.008, dirt=0.15)
        for y, x in ((0.56, 1.02), (0.86, 0.98)):
            car.box("green", (x, y, -4.38), (0.36, 0.03, 0.34), 0.008, dirt=0.35)
        for z in (-4.52, -4.24):
            car.box("rim", (0.84, 0.75, z), (0.04, 0.50, 0.03), dirt=0.3)
        car.box("green", (0.86, 0.80, -3.72), (0.42, 0.44, 0.78), 0.05, dirt=0.2)           # tank and tool boxes
        car.gap("black", right(1.0705), oblong(3.42, 0.63, 4.02, 0.96, 0.02), 0.010, closed=True)
        rail = [(-0.035, -0.10), (0.035, -0.10), (0.035, 0.10), (-0.035, 0.10)]
        car.beam("rim", [(0.43, 0.84, -1.95), (0.43, 0.84, -6.36)], rail, dirt=0.4)
        spring(car, 0.50, fore, 0.66, 1.15, 5, 0.075, 0.013, 0.06)
        spring(car, 0.50, aft, 0.68, 1.25, 6, 0.075, 0.013, 0.07)
        car.wheel((0.865, tire, fore), tire, wide, rim, "front", 18, 22, 0.13)
        pair(car, 0.855, tire, aft, tire, wide, rim, 0.290, 16, 18, 0.4)
    axle(car, 0.74, tire, fore, 0.055, 0.17, 0.12, 1)
    axle(car, 0.58, tire, aft, 0.065, 0.20, 0.0, -1)
    for z in (-6.1, -4.6, -3.4, -2.0):
        car.box("rim", (0, 0.84, z), (0.86, 0.15, 0.07), dirt=0.4)
    car.rod("rim", (0, 0.66, -4.70), (0, 0.55, -2.85), 0.040, 7, dirt=0.5)
    car.pillow("rim", (0, 0.72, -4.95), (0.44, 0.40, 0.80), 3, 6, 10, dirt=0.4)
    with car.at((0, 1.50, -4.44), y=math.pi / 2):   # the spare wheel stands behind the cab
        car.wheel((0, 0, 0), tire, wide, rim, "front", 17, 20, 0.2, drum=False, flat=False, dirt=0.1)
    car.box("rim", (0, 1.12, -4.44), (0.20, 0.44, 0.10), 0.01)
    for x in (-0.70, 0.70):
        car.lathe("green", [(0, -0.30), (0.10, -0.28), (0.13, -0.22), (0.13, 0.22), (0.10, 0.28), (0, 0.30)], (x, 1.17, -4.42), (1, 0, 0), 12, dirt=0.1)
    car.tube("black", bent([(-0.25, 1.35, -4.70), (-0.25, 1.80, -4.55), (-0.22, 1.35, -4.00), (-0.20, 1.30, -3.45)], 0.25, 5), 0.016, 5)
    car.lathe("rim", [(0, -0.06), (0.44, -0.05), (0.46, -0.01), (0.45, 0.02), (0, 0.03)], (0, 1.055, aft), (0, 1, 0), 18, dirt=0.4)     # the fifth wheel
    car.box("rim", (0, 0.98, aft), (0.80, 0.10, 0.55), 0.02, dirt=0.4)

    tank_trailer(car, tire, rim, wide)
    for m in (1, -1):
        car.mark("white", cab, star(m * L(-5.45), 1.51, 0.180), keep=True)
    car.write("white", front(-6.4455), "20 AF", 0.80, 0.625, 0.075)
    car.write("white", front(-6.4455), "SV 6", -0.82, 0.625, 0.075)


def tank_trailer(car, tire, rim, wide):
    a, b, middle = 1.105, 0.615, 1.915
    z0, z1 = -3.50, 4.10
    seams = [-2.18, -0.86, 0.46, 1.78, 3.10]
    line = [(0, z0), (0.45, z0 + 0.015), (0.78, z0 + 0.055), (0.93, z0 + 0.105), (0.985, z0 + 0.165), (1.0, z0 + 0.25)]
    for z in seams:
        line += [(1.0, z - 0.02), (1.006, z - 0.007), (1.006, z + 0.007), (1.0, z + 0.02)] if not car.far else []
    line += [(1.0, z1 - 0.25), (0.985, z1 - 0.165), (0.93, z1 - 0.105), (0.78, z1 - 0.055), (0.45, z1 - 0.015), (0, z1)]
    # spun round, then pressed to an oval
    sides = 16 if car.far else 36
    first = len(car.parts)
    points, faces = [], []
    for r, z in line:
        points += [(a * r * math.cos(math.tau * k / sides), middle + b * r * math.sin(math.tau * k / sides), z) for k in range(sides)]
    for i in range(len(line) - 1):
        for k in range(sides):
            l = (k + 1) % sides
            faces += [(i * sides + k, i * sides + l, (i + 1) * sides + l), (i * sides + k, (i + 1) * sides + l, (i + 1) * sides + k)]
    car.put("green", points, faces, 40, keep=True)

    turns = np.linspace(-math.pi / 2, math.pi / 2, sides // 2 + 1)

    def flank(m):                                   # the flat pieces of its side, as you look at them
        return lambda u, v: (m * np.interp(v, middle + b * np.sin(turns), a * np.cos(turns)), v, -m * u)
    for m in (1, -1):
        car.gap("rim", flank(m), [(-3.2, middle + 0.02), (3.8, middle + 0.02)] if m < 0 else [(-3.8, middle + 0.02), (3.2, middle + 0.02)], 0.010)

    # The walkway on top, with manholes, vents and a rail.
    deck = middle + b + 0.055
    for _ in car.both():
        car.beam("green", [(0.27, deck, z0 + 0.35), (0.27, deck, z1 - 0.25)], [(-0.015, -0.03), (0.015, -0.03), (0.015, 0.02), (-0.015, 0.02)], wear=0.3)
        car.tube("green", bent([(0.33, deck - 0.05, z0 + 0.40), (0.33, deck + 0.115, z0 + 0.40), (0.33, deck + 0.115, z1 - 0.30), (0.33, deck - 0.05, z1 - 0.30)], 0.06), 0.013, 6, keep=True)
        for z in seams:
            car.box("green", (0.27, deck - 0.055, z), (0.03, 0.09, 0.05))
    holes = (-1.95, 0.30, 2.55)
    for i in range(6 if car.far else 30):           # its open steel boards
        n = 6 if car.far else 30
        z = z0 + 0.42 + (z1 - z0 - 0.75) * (i + 0.5) / n
        if min(abs(z - h) for h in holes) > 0.31:
            car.box("edge", (0, deck, z), (0.53, 0.016, 0.165), dirt=0.25)
    for z in holes:
        car.lathe("green", [(0.265, -0.11), (0.265, 0.035), (0.295, 0.040), (0.295, 0.062), (0.255, 0.072), (0.10, 0.088), (0, 0.090)], (0, deck, z), (0, 1, 0), 20, dirt=0.1, keep=True)
        for k in range(6):
            w = math.tau * k / 6 + 0.3
            car.bolt("steel", (math.cos(w) * 0.275, deck + 0.060, z + math.sin(w) * 0.275), (0, 1, 0), 0.016, 0.028)
        car.lathe("rim", [(0.05, 0), (0.05, 0.07), (0.075, 0.08), (0.06, 0.12), (0, 0.13)], (0, deck + 0.085, z), (0, 1, 0), 10, small=True)

    # The frame under it, saddles, the landing legs and the wheels.
    low = middle - b
    for m in car.both():
        rail = [(-0.04, -0.10), (0.04, -0.10), (0.04, 0.10), (-0.04, 0.10)]
        car.beam("rim", [(0.46, 1.235, 5.95), (0.46, 1.235, z0 + 0.15)], rail, dirt=0.3)
        for z in [z0 + 0.45] + ([] if car.far else seams):               # cradles that carry the tank
            cradle = [(0.36, 1.30), (0.62, 1.22), (0.90, 1.46), (0.985, 1.65), (1.03, 1.65), (1.02, 1.46), (0.80, 1.16), (0.36, 1.16)]
            car.block("rim", rear(z + 0.025), cradle, 0.05, 0.0, dirt=0.2)
        car.beam("green", [(1.06, 1.30, 4.15), (1.06, 1.30, z0 + 0.45)], [(-0.02, -0.05), (0.025, -0.05), (0.025, 0.05), (-0.02, 0.05)], dirt=0.2)
        for z in (-2.7, -1.4, 0.0, 1.3, 2.4):
            car.box("rim", (0.78, 1.235, z), (0.62, 0.05, 0.05), dirt=0.3)
        car.lathe("green", [(0, -1.75), (0.085, -1.75), (0.095, -1.74), (0.095, 1.74), (0.085, 1.75), (0, 1.75)], (0.94, 1.115, 0.45), (0, 0, 1), 12, dirt=0.2)      # tubes for the long hoses
        car.lathe("steel", [(0.082, 0), (0.030, 0.012), (0, 0.012)], (0.94, 1.115, 2.20), (0, 0, 1), 10, small=True)
        car.box("rim", (0.60, 0.98, -1.55), (0.12, 0.50, 0.12), 0.01, dirt=0.25)            # landing legs
        car.box("steel", (0.60, 0.56, -1.55), (0.085, 0.44, 0.085), 0.008, dirt=0.35)
        car.lathe("rim", [(0, -0.03), (0.15, -0.03), (0.19, 0.0), (0.18, 0.02), (0.06, 0.05), (0, 0.05)], (0.60, 0.33, -1.55), (0, 1, 0), 12, dirt=0.4)
        car.rod("rim", (0.60, 0.85, -1.50), (0.46, 1.18, -0.80), 0.022, 6, dirt=0.3)
        for i, z in enumerate((3.16, 4.30)):
            pair(car, 0.855, tire, z, tire, wide, rim, 0.290, 16, 18, 0.25 + i * 0.2)
            if m > 0:
                axle(car, 0.60, tire, z, 0.06, 0.09, 0.0, 1)
        for z in (3.16, 4.30):
            spring(car, 0.50, z, 0.76, 1.02, 5, 0.075, 0.013, 0.09)
        for z in (3.73, 2.63, 4.83):
            car.box("rim", (0.50, 1.00, z), (0.09, 0.34, 0.12), 0.01, dirt=0.35)
        cover = pathway([(4.90, 0.80), (4.76, 1.135), (2.70, 1.135), (2.56, 0.80)], [0.20, 0.20], 5)
        car.skin("green", mudguard(cover, 1.105, 0.025), [0.56, 0.85, 1.105, 1.118, 1.131, 1.165], cover.long * np.linspace(0, 1, 21), 0.008, dirt=0.18)
        flap = lambda u, v: (u, v, 4.985 + 0.05 * step(1.0, 0.35, v))
        car.sheet("rubber", flap, oblong(0.60, 0.34, 1.12, 0.98, 0.03, 2), thick=0.012, longest=0.3, off=0.012, dirt=0.35)
    car.rod("rim", (-0.60, 0.80, -1.55), (0.60, 0.80, -1.55), 0.025, 6, dirt=0.3)
    car.tube("rim", bent([(0.66, 0.92, -1.55), (0.80, 0.92, -1.55), (0.80, 0.80, -1.50), (0.88, 0.80, -1.50)], 0.02, 2), 0.011, 5, small=True)
    for z in (-3.0, -1.0, 1.0, 5.0):
        car.box("rim", (0, 1.235, z), (0.92, 0.14, 0.07), dirt=0.3)
    car.box("rim", (0, 1.13, -2.62), (0.86, 0.03, 1.0), 0.01, dirt=0.35)

    # The pump room at the back: open doors, hoses on reels, meters and valves.
    c0, c1, half, floor, roof = 4.13, 5.86, 1.085, 1.16, 2.335
    room = wrapped(half, c1, 0.09)
    s = room.at
    way = oblong(-0.90, floor + 0.06, 0.90, roof - 0.13, 0.05)
    car.sheet("green", room, [(-s(c0), floor), (s(c0), floor), (s(c0), roof), (-s(c0), roof)], [way], 0.03, 0.9, 0.007, dirt=0.1)
    car.bead("green", room, way, 0.014, 5)
    lid = lambda u, v: (u, roof + 0.035 * (1 - (u / half) ** 2) - 0.0, -v)
    car.sheet("green", lid, oblong(-half - 0.03, -c1 - 0.04, half + 0.03, -c0 + 0.02, 0.10), thick=0.03, longest=0.5, off=0.006)
    car.box("green", (0, floor, (c0 + c1) / 2), (2.14, 0.04, c1 - c0 - 0.04), dirt=0.3)
    car.sheet("rim", rear(c0 + 0.62), oblong(-1.05, floor, 1.05, roof), thick=0.02, longest=0.6)
    for m in (1, -1):                               # louvered doors in the sides
        car.gap("black", room, oblong(min(m * s(4.30), m * s(5.55)), floor + 0.08, max(m * s(4.30), m * s(5.55)), roof - 0.10, 0.03), 0.011, closed=True)
        car.gap("black", room, [(m * s(4.925), floor + 0.08), (m * s(4.925), roof - 0.10)], 0.009)
        if not car.far:
            for z in (4.61, 5.24):
                for k in range(8):
                    car.box("green", (m * (half + 0.004), floor + 0.22 + k * 0.055, z), (0.022, 0.034, 0.36), z=m * 0.5, small=True)
        for z in (4.86, 4.99):
            car.box("rim", (m * (half + 0.012), 1.86, z), (0.022, 0.10, 0.028), 0.006, small=True)
    for x in (-0.47, 0.47):
        reel(car, (x, 1.70, 5.42), 0.40, 0.42)
    for x in (-0.88, 0.0, 0.88):
        car.box("rim", (x, 1.70, 5.42), (0.03, 0.92, 0.10), 0.008)
    for x in (-0.18, 0.18):                         # meters over the hoses
        car.lathe("rim", [(0, -0.06), (0.085, -0.06), (0.095, 0.0), (0.085, 0.02), (0, 0.02)], (x * 1.0, 2.125, 5.60), (0, 0, 1), 14, small=True)
        car.mark("ivory", rear(5.6215), circle(x, 2.125, 0.070, 14), small=True)
        car.mark("black", rear(5.6225), [(x - 0.005, 2.115), (x + 0.005, 2.115), (x + 0.040, 2.165), (x + 0.034, 2.169)], small=True)
    car.tube("rim", bent([(-0.70, 1.24, 5.62), (0.70, 1.24, 5.62)], 0.1), 0.040, 8, dirt=0.2)
    for x in (-0.45, 0.0, 0.45):
        car.tube("rim", hoop((x, 1.34, 5.70), 0.055, (0, 0.5, 1), 10), 0.009, 5, closed=True, small=True)
        car.rod("steel", (x, 1.25, 5.64), (x, 1.34, 5.70), 0.010, 5, small=True)
    with car.at((0.985, 1.36, 5.905)):              # an extinguisher by the opening
        car.lathe("red", [(0, -0.17), (0.050, -0.17), (0.055, -0.15), (0.055, 0.11), (0.035, 0.15), (0.015, 0.17), (0, 0.18)], (0, 0, 0.03), (0, 1, 0), 10, small=True)
    car.box("green", (0, 0.86, 6.03), (2.06, 0.035, 0.34), 0.008, dirt=0.35)               # a step to stand on
    for x in (-0.80, 0.80):
        car.box("rim", (x, 1.03, 5.93), (0.05, 0.36, 0.05), dirt=0.3)
    car.beam("green", [(-1.10, 0.70, 6.28), (1.10, 0.70, 6.28)], rounded([(-0.035, -0.09), (0.035, -0.09), (0.035, 0.09), (-0.035, 0.09)], 0.012, 2), wear=0.4, dirt=0.15)
    for x in (-0.46, 0.46):
        car.beam("rim", [(x, 1.16, 5.92), (x, 0.70, 6.24)], [(-0.03, -0.04), (0.03, -0.04), (0.03, 0.04), (-0.03, 0.04)], dirt=0.3)
        tail_lamp(car, (x * 2.1, 0.99, 5.90), 0.045)
    # Markings.
    for m in (1, -1):
        side = flank(m)
        shift = 0.30 * m
        car.write("white", side, "FLAMMABLE", shift, 1.985, 0.245, 0.150, 0.042, fine=0.13 if car.far else 0.04, lift=0.02 if car.far else 0.007, keep=True)
        car.write("white", side, "NO SMOKING WITHIN 50 FEET", shift, 1.735, 0.120, 0.070, 0.019, fine=0.04, lift=0.007)
        car.mark("white", side, star(m * 2.55, 1.93, 0.250), longest=0.08, lift=0.005, keep=True)
        car.write("white", side, "4000 GALS. 100 OCT.", m * -2.42, 1.95, 0.085, fine=0.05, lift=0.006)
    car.write("white", rear(c1 + 0.001), "FLAMMABLE", 0, roof - 0.105, 0.085)


def reel(car, middle, radius, wide):
    """A drum with a hose wound on it, its axis across."""
    x, y, z = middle
    axis = (1, 0, 0)
    if car.far:
        return
    for e in (-1, 1):
        car.lathe("rim", [(0, -0.008), (radius, -0.008), (radius + 0.012, 0), (radius, 0.008), (0, 0.008)], (x + e * wide / 2, y, z), axis, 20)
    turns = 6
    bump = wide * 0.92 / turns
    line = [(0.0, -wide * 0.46)]
    for i in range(turns):                          # the hose, turn beside turn
        h = -wide * 0.46 + i * bump
        line += [(radius * 0.74, h), (radius * 0.80, h + bump * 0.25), (radius * 0.80, h + bump * 0.75)]
    line += [(radius * 0.74, wide * 0.46), (0, wide * 0.46)]
    car.lathe("rubber", line, middle, axis, 16, smooth=70, dirt=0.05)
    car.tube("rubber", bent([(x + 0.05, y - radius * 0.60, z + radius * 0.5), (x + 0.08, y - radius - 0.05, z + radius * 0.55), (x + 0.10, 1.22, z + 0.35), (x + 0.02, 1.22, z + 0.12)], 0.10), 0.026, 7)
    car.lathe("steel", [(0, 0), (0.020, 0), (0.034, 0.03), (0.034, 0.10), (0.018, 0.13), (0.014, 0.24), (0, 0.24)], (x + 0.12, 1.24, z + 0.34), (0.2, 0.9, 0.35), 9, small=True)


# --- the Japanese army truck: like the Toyota and Nissan trucks of 1937 to 1942 -------

def japanese_truck(car):
    tire, rim, wide = 0.445, 0.262, 0.190
    fore, aft = -1.87, 1.36
    cab = Cabin(0.790, -0.92, 0.26, 0.98, 2.150, (0.20, 0.27), 0.185, 0.070, 0.20, 1.48)
    L = cab.side
    screens = [oblong(-0.605, 1.545, 0.605, 1.935, 0.075)]
    doors = [oblong(L(-0.655), 1.545, L(-0.08), 1.905, 0.08), oblong(-L(-0.08), 1.545, -L(-0.655), 1.905, 0.08)]
    behind = [oblong(cab.a[4] - 0.24, 1.60, cab.a[4] - 0.02, 1.85, 0.06)]
    cab.shell(car, "green", screens + doors + ([] if car.far else behind), off=0.007)
    door(car, cab, -0.715, -0.015, 1.00, 1.960, 1.545, 0.07)
    car.bead("green", cab, [(-cab.a[4] + 0.01, 1.475), (cab.a[4] - 0.01, 1.475)] if car.far else [(u, 1.475) for u in np.linspace(-cab.a[4] + 0.01, cab.a[4] - 0.01, 60)], 0.009, 4, closed=False, small=True)
    car.box("black", (0, 0.995, -0.33), (1.50, 0.03, 1.08), dirt=0.4)
    car.sheet("green", rear(-0.70), oblong(-0.74, 1.20, 0.74, 1.50), thick=0.03, longest=0.6)
    seat(car, 0.64, 1.23, -0.13, 0.42, 0.52)
    steering_wheel(car, (0.34, 1.52, -0.47), (0, 0.76, 0.65), 0.205, (0.35, 1.05, -0.86))     # on the right, as in Japan
    car.rod("black", (0.10, 1.905, -0.845), (0.24, 1.62, -0.91), 0.006, 5, small=True)
    mirror_(car, (0.775, -0.75), 1, 1.70)

    # A narrow rounded hood behind a tall radiator.
    hood = bonnet([(-0.905, 0.640, 1.478, 0.44), (-1.30, 0.545, 1.440, 0.44), (-2.225, 0.330, 1.335, 0.42)], [0.23, 0.215, 0.165], 0.030)
    car.skin("green", hood, BEND, [0.895, 0.94, 1.12, 1.30, 1.60, 1.90, 2.17, 2.225], 0.012)
    car.tube("steel", [hood(np.array(0.0), np.array(v)) for v in (0.92, 1.30, 2.22)], 0.009, 5, small=True)
    louvers(car, hood, 1.20, 2.02, 4 if car.far else 13, 2.25, 2.75)
    for m in (1, -1):
        for v in (1.10, 2.13):
            x, y, z = hood(np.array(m * 2.75), np.array(v))
            car.box("rim", (x + m * 0.008, y, z), (0.018, 0.08, 0.030), 0.005, small=True)
    car.box("black", (0, 0.95, -1.55), (0.60, 0.56, 1.10), dirt=0.3)
    bulge = lambda u, v: (-np.sign(u) * (np.minimum(np.abs(u), 0.27) + 0.09 * np.sin(np.clip((np.abs(u) - 0.27) / 0.09, 0, math.pi / 2))), v,
                          -2.300 + 0.16 * u * u + 0.09 * (1 - np.cos(np.clip((np.abs(u) - 0.27) / 0.09, 0, math.pi / 2))) + np.maximum(np.abs(u) - 0.27 - 0.1414, 0) + 0.10 * step(1.12, 1.36, v) * (v - 1.12) / 0.24)
    core = rounded([(-0.225, 0.74), (0.225, 0.74), (0.240, 1.10), (0.150, 1.265), (-0.150, 1.265), (-0.240, 1.10)], [0.06, 0.06, 0.10, 0.09, 0.09, 0.10])
    car.sheet("green", bulge, rounded([(-0.44, 0.62), (0.44, 0.62), (0.44, 1.12), (0.22, 1.345), (-0.22, 1.345), (-0.44, 1.12)], [0, 0, 0.18, 0.13, 0.13, 0.18]), [core], 0.03, 0.35, 0.005)
    car.bead("edge", bulge, core, 0.012, 5)
    car.box("black", (0, 0.99, -2.225), (0.56, 0.60, 0.02))
    for x in np.linspace(-0.20, 0.20, 5 if car.far else 13):
        reach = 1.255 - max(abs(x) - 0.13, 0) * 1.5
        car.tube("rim", [(x, 0.745, -2.285 + 0.16 * x * x), (x, 1.12, -2.285 + 0.16 * x * x), (x, reach, -2.245 + 0.16 * x * x)], 0.0065, 4, small=False, keep=True)
    car.lathe("steel", [(0.036, 0), (0.040, 0.02), (0.016, 0.032), (0, 0.032)], (0, 1.345, -2.17), (0, 1, 0), 10, small=True)
    for m in (-1, 1):
        lamp(car, (m * 0.475, 1.135, -2.285), 0.102, 0.17)
        car.rod("rim", (m * 0.475, 0.92, -2.20), (m * 0.475, 1.05, -2.20), 0.018, 6)
    car.rod("rim", (-0.475, 0.985, -2.20), (0.475, 0.985, -2.20), 0.013, 6)
    car.beam("green", bent([(-0.90, 0.60, -2.60), (-0.78, 0.60, -2.685), (0.78, 0.60, -2.685), (0.90, 0.60, -2.60)], 0.07, 3), rounded([(-0.010, -0.065), (0.010, -0.065), (0.010, 0.065), (-0.010, 0.065)], 0.0), wear=0.4, dirt=0.12)
    for m in (-1, 1):
        car.beam("rim", [(m * 0.36, 0.60, -2.67), (m * 0.36, 0.66, -2.30)], [(-0.012, -0.03), (0.012, -0.03), (0.012, 0.03), (-0.012, 0.03)], dirt=0.2)
        car.tube("rim", bent([(m * 0.36, 0.60, -2.69), (m * 0.36, 0.60, -2.76), (m * 0.36, 0.53, -2.75), (m * 0.36, 0.53, -2.70)], 0.03), 0.014, 6)

    # Fenders that sweep down into the running boards.
    line = pathway([(-0.70, 0.555), (-1.06, 0.555), (-1.42, 1.000), (-2.02, 1.020), (-2.36, 0.660)], [0.30, 0.42, 0.36], 9)

    def wing(u, v):                                 # crowned across, unlike the American ones
        z, y, nz, ny = line(v)
        t = np.clip((u - 0.56) / 0.40, 0, 1)
        down = 0.075 * t ** 2.6 + np.maximum(u - 0.945, 0) * 1.6
        return np.minimum(u, 0.945 + (u - 0.945) * 0.35), y - ny * down, z - nz * down
    for _ in car.both():
        end = line.long
        shape = rounded([(0.30, end), (0.31, 1.45), (0.50, 0.66), (0.56, 0.45), (0.56, 0.0), (0.990, 0.0), (0.990, end - 0.16), (0.90, end)], [0.02, 0.1, 0.1, 0.05, 0, 0, 0.12, 0.06])
        car.sheet("green", wing, shape, thick=0.008, longest=0.24, off=0.005, dirt=0.12)
        car.sheet("rim", right(0.40), turned([(-2.15, 0.99), (-0.92, 0.99), (-0.92, 0.62), (-1.35, 0.62), (-1.50, 0.80), (-2.10, 0.80)]), thick=0.008, longest=0.7, dirt=0.4)
        car.box("green", (0.755, 0.548, -0.24), (0.42, 0.028, 0.98), 0.008, dirt=0.35)
        car.sheet("rim", right(0.56), turned([(-0.92, 1.00), (0.24, 1.00), (0.24, 0.57), (-0.92, 0.57)]), thick=0.008, longest=0.7, dirt=0.35)
        rail = [(-0.028, -0.075), (0.028, -0.075), (0.028, 0.075), (-0.028, 0.075)]
        car.beam("rim", [(0.40, 0.71, 2.55), (0.40, 0.71, -1.0), (0.36, 0.66, -2.42)], rail, dirt=0.4)
        spring(car, 0.44, fore, 0.56, 0.95, 5, 0.055, 0.011, 0.07)
        spring(car, 0.44, aft, 0.60, 1.20, 6, 0.060, 0.012, 0.08)
        car.wheel((0.725, tire, fore), tire, wide, rim, "front", 19, 22, 0.13)
        pair(car, 0.745, tire, aft, tire, wide, rim, 0.222, 17, 18, 0.3)
    car.rod("rim", (-0.60, 0.42, fore), (0.60, 0.42, fore), 0.040, 8, dirt=0.5)
    axle(car, 0.52, tire, aft, 0.055, 0.17, 0.0, -1)
    car.rod("rim", (0, 0.62, -0.40), (0, 0.48, 1.15), 0.034, 7, dirt=0.5)
    car.pillow("rim", (0, 0.66, -0.68), (0.36, 0.34, 0.62), 3, 6, 10, dirt=0.4)
    for z in (-1.0, 0.45, 1.9, 2.5):
        car.box("rim", (0, 0.71, z), (0.80, 0.12, 0.05), dirt=0.4)
    car.lathe("rust", [(0, -0.30), (0.060, -0.29), (0.068, -0.27), (0.068, 0.27), (0.060, 0.29), (0, 0.30)], (-0.27, 0.56, 0.25), (0, 0, 1), 10, dirt=0.4)
    with car.at((0.66, 0.735, 0.585)):              # fuel tank
        car.block("green", rear(0.24), oblong(-0.20, -0.16, 0.20, 0.16, 0.05, 3), 0.48, 0.015, dirt=0.25)
    pintle(car, 0.71, 2.57)

    # The bed: boards on cross beams, three sides that drop.
    z0, z1, half, floor = 0.36, 2.66, 0.985, 1.02
    n = 3 if car.far else 8
    for i in range(n):
        w = 2 * half / n
        car.box("wood", (-half + (i + 0.5) * w, floor - 0.018, (z0 + z1) / 2), (w - 0.007, 0.036, z1 - z0), 0.003, dirt=0.35, keep=True)
    for z in np.linspace(z0 + 0.10, z1 - 0.10, 5):
        car.box("wood", (0, floor - 0.085, z), (1.90, 0.095, 0.075), 0.005, dirt=0.4)
    for m in (-1, 1):
        car.box("wood", (m * 0.40, floor - 0.175, (z0 + z1) / 2), (0.075, 0.09, z1 - z0 - 0.05), dirt=0.4)
    for _ in car.both():
        planks(car, right(half + 0.030), -z1, -z0, floor + 0.005, floor + 0.415, 3, 0.028, "wood", dirt=0.10)
        for z in np.linspace(z0 + 0.22, z1 - 0.22, 4):
            car.box("green", (half + 0.036, floor + 0.20, z), (0.012, 0.44, 0.055), 0.004, dirt=0.1)
            car.tube("rim", [(half + 0.036, floor - 0.025, z - 0.045), (half + 0.036, floor - 0.025, z + 0.045)], 0.014, 6, small=True)
            for y in (0.07, 0.21, 0.35):
                car.bolt("rim", (half + 0.042, floor + y, z), (1, 0, 0), 0.010, 0.006)
        car.beam("green", [(half + 0.016, floor + 0.418, z1), (half + 0.016, floor + 0.418, z0)], [(-0.019, -0.012), (0.019, -0.012), (0.019, 0.008), (-0.019, 0.008)], wear=0.4)
        for z in (z0 - 0.02, z1 + 0.012):
            car.box("green", (half + 0.012, floor + 0.20, z), (0.055, 0.46, 0.045), 0.006, dirt=0.1)
        car.tube("rim", bent([(half + 0.045, floor + 0.33, z1 - 0.06), (half + 0.062, floor + 0.33, z1 + 0.0), (half + 0.045, floor + 0.33, z1 + 0.045)], 0.02, 2), 0.008, 5, small=True)
        tail_lamp(car, (0.72, 0.82, 2.64), 0.036)
    planks(car, rear(z1 + 0.030), -half, half, floor + 0.005, floor + 0.415, 3, 0.028, "wood", dirt=0.15)
    for x in (-0.70, 0.0, 0.70):
        car.box("green", (x, floor + 0.20, z1 + 0.036), (0.055, 0.44, 0.012), 0.004, dirt=0.12)
    planks(car, front(z0 - 0.005), -half, half, floor + 0.005, floor + 0.58, 4, 0.030, "wood", dirt=0.1)      # the headboard and its rack
    for x in (-0.80, 0.0, 0.80):
        car.box("wood", (x, floor + 0.44, z0 - 0.028), (0.07, 0.94, 0.045), 0.005)
    car.box("wood", (0, floor + 0.895, z0 - 0.028), (1.90, 0.075, 0.055), 0.008)
    car.tube("cloth", [(-0.80, floor + 0.115, 0.56), (-0.40, floor + 0.125, 0.57), (0.05, floor + 0.12, 0.555), (0.45, floor + 0.125, 0.57), (0.82, floor + 0.11, 0.56)], [0.085, 0.112, 0.118, 0.110, 0.080], 10, dirt=0.1)     # a rolled canvas
    for x in (-0.45, 0.10, 0.55):
        car.tube("belt", hoop((x, floor + 0.12, 0.563), 0.119, (1, 0, 0), 12), 0.007, 4, closed=True, small=True)


MAKES = {"jeep": jeep, "cargo_truck": cargo_truck, "cargo_truck_open": lambda car: cargo_truck(car, False), "fuel_truck": fuel_truck, "japanese_truck": japanese_truck}

if __name__ == "__main__":
    for title in sys.argv[1:] or MAKES:
        for far in (False, True):
            car = Vehicle(far)
            MAKES[title](car)
            car.save(MODELS / f"site_{title}{'_far' if far else ''}.glb", rays=48 if far else 110)

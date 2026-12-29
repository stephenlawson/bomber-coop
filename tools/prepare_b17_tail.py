"""Measures the B-17's tail windows on the model, for the frames round them.

    python tools/prepare_b17_tail.py

Writes assets/models/b17_tail_room.json: lines of points on the right side of the
skin, each with the way straight out. scripts/b17_tail_room.gd builds on them.
"""
import json, math

from prepare_models import MODELS, Glb

# Seen from the side, as along and up. Corners go round the way a clock does.
WINDOWS = [[(10.097, 0.963), (10.330, 0.957), (10.339, 0.568), (10.106, 0.584)],
           [(10.415, 0.943), (10.733, 0.912), (10.765, 0.488), (10.424, 0.542)]]
SILL = [(9.70, 0.520), (10.0, 0.505), (10.4, 0.480), (10.7, 0.448), (10.86, 0.430)]
POSTS = [[(10.060, 0.48), (10.060, 0.70), (10.055, 0.92), (10.052, 0.99)], [(10.377, 0.47), (10.377, 0.70), (10.373, 0.88), (10.370, 0.965)]]
CORNER = [(10.735, 0.948), (10.800, 0.80), (10.852, 0.68), (10.872, 0.60), (10.878, 0.50), (10.878, 0.43)]


def rounded(corners, radius=0.045, steps=6):
    out = []
    for i, c in enumerate(corners):
        a, b = corners[i - 1], corners[(i + 1) % 4]
        toward = lambda p: tuple((p[k] - c[k]) / math.dist(p, c) for k in range(2))
        u, v = toward(a), toward(b)
        for k in range(steps + 1):
            t = k / steps           # a curve from one side to the other, pulled to the corner
            w = ((1 - t) ** 2 * radius, t ** 2 * radius)
            out.append((c[0] + u[0] * w[0] + v[0] * w[1], c[1] + u[1] * w[0] + v[1] * w[1]))
    return dense(out + out[:1], 0.03)[:-1]


def dense(line, step):
    out = [line[0]]
    for a, b in zip(line, line[1:]):
        many = max(1, round(math.dist(a, b) / step))
        out += [(a[0] + (b[0] - a[0]) * i / many, a[1] + (b[1] - a[1]) * i / many) for i in range(1, many + 1)]
    return out


def skin():
    faces = []
    for node, look, points, normals, uvs, index in Glb(MODELS / "b17.glb").parts(lambda p, w: p):
        if look != "b17_hull":
            continue
        for t in range(0, len(index), 3):
            trio = [(points[i], normals[i]) for i in index[t:t + 3]]
            if max(p[2] for p, _ in trio) > 9.5 and min(p[0] for p, _ in trio) > -0.01:
                faces.append(trio)
    return faces


def lift(faces, spots):
    """From the side view to the skin, coming from the right."""
    out = []
    for z, y in spots:
        best = None
        for (p, n), (q, m), (r, o) in faces:
            d = (q[1] - r[1]) * (p[2] - r[2]) + (r[2] - q[2]) * (p[1] - r[1])
            if abs(d) < 1e-12:
                continue
            a = ((q[1] - r[1]) * (z - r[2]) + (r[2] - q[2]) * (y - r[1])) / d
            b = ((r[1] - p[1]) * (z - r[2]) + (p[2] - r[2]) * (y - r[1])) / d
            c = 1 - a - b
            if min(a, b, c) < -1e-6:
                continue
            x = a * p[0] + b * q[0] + c * r[0]
            if best is None or x > best[0]:
                way = [a * n[k] + b * m[k] + c * o[k] for k in range(3)]
                size = math.hypot(*way)
                best = (x, y, z, *(v / size for v in way))
        if best:
            out.append([round(v, 4) for v in best])
        else:
            print("nothing at", z, y)
    return out


def main():
    faces = skin()
    out = {"windows": [lift(faces, rounded(w)) for w in WINDOWS], "sill": lift(faces, dense(SILL, 0.05)),
           "posts": [lift(faces, dense(p, 0.05)) for p in POSTS], "corner": lift(faces, dense(CORNER, 0.03))}
    (MODELS / "b17_tail_room.json").write_text(json.dumps(out, separators=(",", ":")))
    for key, line in out.items():
        print(key, [len(x) for x in line] if key in ("windows", "posts") else len(line))


main()

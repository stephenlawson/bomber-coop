"""Turns the downloaded Sketchfab models into game-ready files: the B-17, the
airman and the props. The B-29 has its own script, prepare_b29.py.

    python tools/prepare_models.py <folder with the .glb downloads>

Needs Pillow. The links are in docs/assets.md. You only need this to change how
a model is converted, because the results are already in assets/.

What it does: removes parts the game does not want, puts everything in meters
facing -Z, shrinks textures, records the bomber's shape and windows so the
inside can be built to fit, and gives the airman a skeleton.
"""
import array, io, json, math, struct, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
MODELS, TEXTURES = ROOT / "assets/models", ROOT / "assets/textures"
TYPES = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
SAVES, SAVING = ThreadPoolExecutor(8), []

# The bomber sits on its tailwheel in the file, so it is tipped level. It is 8%
# larger than life, for headroom in the waist.
PITCH, SCALE, DROP = math.radians(5.4), 0.70, 2.25


def times(a, b):
    return [[sum(a[r][k] * b[k][c] for k in range(4)) for c in range(4)] for r in range(4)]


def apply(m, p, w=1.0):
    return tuple(m[r][0] * p[0] + m[r][1] * p[1] + m[r][2] * p[2] + m[r][3] * w for r in range(3))


def unit(v):
    n = math.sqrt(sum(x * x for x in v)) or 1.0
    return tuple(x / n for x in v)


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


class Glb:
    """Reads the parts of a .glb this script needs."""
    def __init__(self, path):
        raw = Path(path).read_bytes()
        size = struct.unpack("<I", raw[12:16])[0]
        self.j, self.data = json.loads(raw[20:20 + size]), raw[28 + size:]
        self.at = {}
        same = [[float(r == c) for c in range(4)] for r in range(4)]
        for root in self.j["scenes"][self.j.get("scene", 0)]["nodes"]:
            self._place(root, same)

    def _place(self, i, parent):
        node = self.j["nodes"][i]
        if "matrix" in node:
            local = [[node["matrix"][c * 4 + r] for c in range(4)] for r in range(4)]
        else:
            (x, y, z, w), s = node.get("rotation", [0, 0, 0, 1]), node.get("scale", [1, 1, 1])
            turn = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                    [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                    [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
            move = node.get("translation", [0, 0, 0])
            local = [[turn[r][c] * s[c] for c in range(3)] + [move[r]] for r in range(3)] + [[0, 0, 0, 1]]
        self.at[i] = times(parent, local)
        for child in node.get("children", []):
            self._place(child, self.at[i])

    def read(self, i):
        a = self.j["accessors"][i]
        view = self.j["bufferViews"][a["bufferView"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        n, kind = WIDTH[a["type"]], TYPES[a["componentType"]]
        size = struct.calcsize(kind) * n
        step = view.get("byteStride", size)
        out = array.array(kind)
        for k in range(a["count"]) if step != size else []:
            out.frombytes(self.data[start + k * step:start + k * step + size])
        if step == size:
            out.frombytes(self.data[start:start + size * a["count"]])
        return list(out) if n == 1 else [tuple(out[k:k + n]) for k in range(0, len(out), n)]

    def image(self, texture):
        view = self.j["bufferViews"][self.j["images"][self.j["textures"][texture]["source"]]["bufferView"]]
        start = view.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.data[start:start + view["byteLength"]]))

    def parts(self, convert):
        """Every mesh as (name, material name, points, normals, uvs, indices)."""
        for i, node in enumerate(self.j["nodes"]):
            if "mesh" not in node or i not in self.at:
                continue
            m = self.at[i]
            flipped = (m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
                       + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])) < 0
            for prim in self.j["meshes"][node["mesh"]]["primitives"]:
                if prim.get("mode", 4) != 4:
                    continue        # drawing lines, not surfaces
                a = prim["attributes"]
                points = [convert(apply(m, p), 1.0) for p in self.read(a["POSITION"])]
                normals = [unit(convert(apply(m, p, 0.0), 0.0)) for p in self.read(a["NORMAL"])]
                uvs = self.read(a["TEXCOORD_0"]) if "TEXCOORD_0" in a else [(0.0, 0.0)] * len(points)
                index = self.read(prim["indices"])
                if flipped:
                    index = [index[k + o] for k in range(0, len(index), 3) for o in (0, 2, 1)]
                yield node.get("name", ""), self.j["materials"][prim["material"]]["name"], points, normals, uvs, index


class Shape:
    """Triangles that share one material."""
    def __init__(self):
        self.points, self.normals, self.uvs, self.index = [], [], [], []
        self.poses = {}          # name -> the same points and normals somewhere else, to blend to

    def add(self, points, normals, uvs, index, keep=None):
        base, used = len(self.points), {}
        for k in range(0, len(index), 3):
            trio = index[k:k + 3]
            if keep and not keep([points[i] for i in trio]):
                continue
            for i in trio:
                if i not in used:
                    used[i] = base + len(used)
                    self.points.append(points[i]); self.normals.append(normals[i]); self.uvs.append(uvs[i])
                self.index.append(used[i])


def write_glb(path, shapes, bones=None, weights=None):
    """shapes: {material: Shape}. bones: [(name, parent index, position)]."""
    blob, views, accessors = bytearray(), [], []

    def put(values, kind, form, limits=False):
        flat = array.array(kind, [x for v in values for x in v] if WIDTH.get(form, 16) > 1 else values)
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(flat) * flat.itemsize})
        blob.extend(flat.tobytes())
        entry = {"bufferView": len(views) - 1, "componentType": {v: k for k, v in TYPES.items()}[kind], "count": len(values), "type": form}
        if limits:
            entry["min"] = [min(v[k] for v in values) for k in range(3)]
            entry["max"] = [max(v[k] for v in values) for k in range(3)]
        accessors.append(entry)
        return len(accessors) - 1

    doc = {"asset": {"version": "2.0", "generator": "bomber-coop prepare_models.py"}, "scene": 0, "nodes": [], "meshes": [], "materials": []}
    roots = []
    for name, s in shapes.items():
        attributes = {"POSITION": put(s.points, "f", "VEC3", True), "NORMAL": put(s.normals, "f", "VEC3"), "TEXCOORD_0": put(s.uvs, "f", "VEC2")}
        if weights:
            attributes["JOINTS_0"] = put([w[0] for w in weights[name]], "H", "VEC4")
            attributes["WEIGHTS_0"] = put([w[1] for w in weights[name]], "f", "VEC4")
        poses = [{"POSITION": put([[b - a for a, b in zip(p, q)] for p, q in zip(s.points, t.points)], "f", "VEC3", True),
                  "NORMAL": put([[b - a for a, b in zip(p, q)] for p, q in zip(s.normals, t.normals)], "f", "VEC3")} for t in s.poses.values()]
        doc["materials"].append({"name": name})
        doc["meshes"].append({"name": name, "primitives": [{"attributes": attributes, "indices": put(s.index, "I", "SCALAR"), "material": len(doc["materials"]) - 1}]})
        if poses:
            doc["meshes"][-1]["primitives"][0]["targets"] = poses
            doc["meshes"][-1].update(weights=[0.0] * len(poses), extras={"targetNames": list(s.poses)})
        roots.append(len(doc["nodes"]))
        doc["nodes"].append({"name": name, "mesh": len(doc["meshes"]) - 1, **({"skin": 0} if weights else {})})
    if bones:
        first = len(doc["nodes"])
        for i, (name, parent, at) in enumerate(bones):
            origin = bones[parent][2] if parent >= 0 else (0, 0, 0)
            node = {"name": name, "translation": [at[k] - origin[k] for k in range(3)]}
            children = [first + k for k, b in enumerate(bones) if b[1] == i]
            if children:
                node["children"] = children
            doc["nodes"].append(node)
        inverse = [(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -at[0], -at[1], -at[2], 1) for _, _, at in bones]
        doc["skins"] = [{"joints": [first + k for k in range(len(bones))], "skeleton": first, "inverseBindMatrices": put(inverse, "f", "MAT4")}]
        roots.append(first)
    doc.update(scenes=[{"nodes": roots}], bufferViews=views, accessors=accessors, buffers=[{"byteLength": len(blob)}])
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(f"{path.name}: {sum(len(s.index) for s in shapes.values()) // 3} triangles, {len(blob) / 1e6:.1f} MB")


def save_textures(glb, names, size, glass=()):
    """names: {material name in the file: our name}."""
    def save(image, path, limit):
        if max(image.size) > limit:
            image = image.resize((limit, limit), Image.LANCZOS)
        image.save(path, quality=90) if path.suffix == ".jpg" else image.save(path)

    for material in glb.j["materials"]:
        ours = names.get(material["name"])
        if not ours:
            continue
        look = material["pbrMetallicRoughness"]
        limit = size[ours] if isinstance(size, dict) else size
        for key, info in (("color", look.get("baseColorTexture")), ("rough", look.get("metallicRoughnessTexture")), ("normal", material.get("normalTexture"))):
            if info:
                image = glb.image(info["index"])
                SAVING.append(SAVES.submit(save, image.convert("RGB"), TEXTURES / f"{ours}_{key}.jpg", limit))
                if key == "color" and ours in glass:
                    # Window glass is the part of the paint with alpha near 208. Paint
                    # specks are filled in, and it is kept soft and full size, so
                    # window edges come out smooth.
                    mask = image.getchannel("A").point(lambda a: max(0, min(255, (255 - a) * 255 // 47)))
                    mask = mask.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
                    save(mask.filter(ImageFilter.GaussianBlur(4)), TEXTURES / f"{ours}_glass.png", 4096)


def bomber(folder):
    glb = Glb(folder / "b17_bomber_midland_dime.glb")
    names = {"MainHull": "b17_hull", "Engines": "b17_engines", "EngineShellWWheels": "b17_nacelles",
             "Tail_TBTurrets": "b17_fin", "RearWings": "b17_tail", "RightFrontWing": "b17_wing_r",
             "LeftFrontWing": "b17_wing_l", "Tires_Nav": "b17_lights"}
    # The fuselage's own axes are square to the plane. Undo its turn, then tip level.
    body = next(i for i, n in enumerate(glb.j["nodes"]) if n.get("name", "").startswith("MainFuselage2") and "mesh" in n)
    m = glb.at[body]
    size2 = sum(m[k][0] ** 2 for k in range(3))
    cos, sin = math.cos(PITCH), math.sin(PITCH)

    def convert(p, w):
        q = [p[k] - m[k][3] * w for k in range(3)]
        x, y, z = (sum(m[r][c] * q[r] for r in range(3)) / size2 for c in range(3))
        return (z * SCALE, (-x * sin + y * cos) * SCALE - DROP * w, -(x * cos + y * sin) * SCALE)

    # The game draws spinning propellers, the wheels are up, and the turrets, guns
    # and nose glass are better ones: see scripts/b17_guns.gd.
    skipped = ("Propeller", "Tire", "Wheel_Support", "RearWheel", "Lateral", "TopTurret", "BallTurret", "BallStabilizer", "GunBarrel", "FrontGunCapsule")
    shapes, engines, shell, wings = {}, [], [], []
    for name, material, points, normals, uvs, index in glb.parts(convert):
        low = [min(p[k] for p in points) for k in range(3)]
        high = [max(p[k] for p in points) for k in range(3)]
        middle = [(low[k] + high[k]) / 2 for k in range(3)]
        if name.startswith("EngineInside"):
            engines.append([round(middle[0], 3), round(middle[1], 3), round(low[2], 3)])
        if name.startswith(skipped):
            continue
        if "FrontWing" in material:
            wings.append((names[material], points, normals, uvs, index))
            continue
        if not name.startswith("Nose"):
            # The navigator's dome on top of the nose is black in the file.
            keep = (lambda t: max(p[1] for p in t) < 0.9) if material == "Tires_Nav" else None
            shapes.setdefault(names[material], Shape()).add(points, normals, uvs, index, keep)
        if material == "MainHull":
            shell += [[(points[i], uvs[i]) for i in index[k:k + 3]] for k in range(0, len(index), 3)]
    big = {n: 4096 if n in ("b17_hull", "b17_wing_l", "b17_wing_r") else 2048 for n in names.values()}
    save_textures(glb, names, big, glass=("b17_hull",))
    hull_map(shell, glb.image(glb.j["materials"][2]["pbrMetallicRoughness"]["baseColorTexture"]["index"]).getchannel("A"), engines)
    for job in SAVING:
        job.result()
    whole = shapes["b17_hull"]
    shapes["b17_hull"] = trim_hull(whole)
    clear_waist_windows(whole)
    for ours, *mesh in wings:
        shapes[ours] = trim_wing(*mesh)
    write_glb(MODELS / "b17.glb", shapes)


def depth_test():
    """Gives a function: how far a point is inside the fuselage skin."""
    shape = json.loads((MODELS / "hull_shape.json").read_text())

    def depth(p):
        row = shape["rows"][min(len(shape["rows"]) - 1, max(0, round((p[2] - shape["first"]) / shape["step"])))]
        angle = (math.atan2(p[0], p[1] - row["y"]) + math.pi) / math.tau * 72
        i, w = int(angle), angle - int(angle)
        return row["r"][i % 72] * (1 - w) + row["r"][(i + 1) % 72] * w - math.hypot(p[0], p[1] - row["y"])
    return depth


def trim_hull(s):
    """Removes the flat cap behind the nose glass and anything standing in the cabin."""
    depth, out = depth_test(), Shape()
    glass = Image.open(TEXTURES / "b17_hull_glass.png")

    def keep(t, uv):
        x, y, z = (sum(p[k] for p in t) / 3 for k in range(3))
        inside = min(depth(p) for p in t)       # the whole triangle, or it leaves a hole outside
        cap = all(-11.50 < p[2] < -11.40 for p in t) and max(p[2] for p in t) - min(p[2] for p in t) < 0.02
        in_cabin = -6.0 < z < 4.2 and inside > 0.04
        cockpit_floor = -10.0 < z <= -6.0 and y < 0 and inside > 0.04
        ball_ring = all(abs(p[0]) < 0.6 and -0.95 < p[2] < 0.75 for p in t) and -0.80 < max(p[1] for p in t) < 0
        gun_mount = 1.45 < z < 2.1 and 0.08 < y < 0.5 and abs(x) > 1.0 and \
            glass.getpixel((int(uv[0] % 1 * glass.width), int(uv[1] % 1 * glass.height))) < 128
        return not (cap or in_cabin or cockpit_floor or ball_ring or gun_mount)
    index = []
    for k in range(0, len(s.index), 3):
        trio = s.index[k:k + 3]
        if keep([s.points[i] for i in trio], [sum(s.uvs[i][e] for i in trio) / 3 for e in (0, 1)]):
            index += trio
    out.add(s.points, s.normals, s.uvs, index)
    print(f"   cut {(len(s.index) - len(out.index)) // 3} triangles from the hull")
    return out


def clear_waist_windows(s):
    """The windows have a gun mount painted across them. The game has real guns."""
    path = TEXTURES / "b17_hull_glass.png"
    mask = Image.open(path)
    size, pixels = mask.width, mask.load()
    for side in (-1, 1):
        spots = [s.uvs[i] for i in s.index if s.points[i][0] * side > 0.7 and 1.2 < s.points[i][2] < 2.4 and -0.3 < s.points[i][1] < 1.1]
        box = [int(f(uv[k] % 1 for uv in spots) * size) for f, k in ((min, 0), (min, 1), (max, 0), (max, 1))]
        filled = 0
        for y in range(box[1], box[3]):
            glass = [x for x in range(box[0], box[2]) if pixels[x, y] > 127]
            if glass:
                filled += glass[-1] - glass[0] + 1 - len(glass)
                for x in range(glass[0], glass[-1]):
                    pixels[x, y] = 255
        print(f"   waist window {side}: texture box {box}, cleared {filled} pixels")
    mask.save(path)


def trim_wing(points, normals, uvs, index):
    """Removes the part of a wing that is inside the fuselage."""
    depth = depth_test()
    inside = lambda p: depth(p) > 0.015

    out = Shape()
    todo = [[(points[i], normals[i], uvs[i]) for i in index[k:k + 3]] for k in range(0, len(index), 3)]
    while todo:
        t = todo.pop()
        within = [inside(v[0]) for v in t]
        longest = max(range(3), key=lambda k: math.dist(t[k][0], t[(k + 1) % 3][0]))
        a, b, c = t[longest], t[(longest + 1) % 3], t[(longest + 2) % 3]
        # Cut triangles near the body into small ones, then drop those inside.
        if min(abs(v[0][0]) for v in t) < 1.45 and math.dist(a[0], b[0]) > 0.03:
            half = tuple(tuple((x + y) / 2 for x, y in zip(p, q)) for p, q in zip(a, b))
            todo += [[a, half, c], [half, b, c]]
        elif not any(within):
            base = len(out.points)
            for p, n, uv in t:
                out.points.append(p); out.normals.append(unit(n)); out.uvs.append(uv)
            out.index += [base, base + 1, base + 2]
    return weld(out)


def weld(s):
    seen, out = {}, Shape()
    for i in s.index:
        key = (s.points[i], s.normals[i], s.uvs[i])
        if key not in seen:
            seen[key] = len(out.points)
            out.points.append(s.points[i]); out.normals.append(s.normals[i]); out.uvs.append(s.uvs[i])
        out.index.append(seen[key])
    return out


def hull_map(shell, alpha, engines):
    """How far the skin is from the center line, every 10 cm and 5 degrees."""
    pixels, n, step, sides = alpha.load(), alpha.size[0], 0.1, 72
    first, rows = -12.1, []
    count = int((10.8 - first) / step)
    reaching = [[] for _ in range(count)]
    for t in shell:
        reach = [(v[0][2] - first) / step for v in t]
        for zi in range(max(0, int(min(reach)) - 1), min(count, int(max(reach)) + 2)):
            reaching[zi].append(t)
    for zi in range(count):
        z, cuts = first + zi * step + 0.0007, []
        for t in reaching[zi]:
            hit = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                p, q = t[a], t[b]
                if (p[0][2] - z) * (q[0][2] - z) < 0:
                    w = (z - p[0][2]) / (q[0][2] - p[0][2])
                    hit.append([p[0][k] + w * (q[0][k] - p[0][k]) for k in (0, 1)] + [p[1][k] + w * (q[1][k] - p[1][k]) for k in (0, 1)])
            if len(hit) == 2:
                cuts.append(hit)
        middle = [p[1] for c in cuts for p in c if abs(p[0]) < 0.35] or [0.0]
        center = (min(middle) + max(middle)) / 2
        radius, glass = [], ""
        for i in range(sides):
            angle = i * math.tau / sides - math.pi
            dx, dy, best = math.sin(angle), math.cos(angle), None
            for p, q in cuts:
                ex, ey = q[0] - p[0], q[1] - p[1]
                den = dx * ey - dy * ex
                if abs(den) < 1e-9:
                    continue
                t = (p[0] * ey - (p[1] - center) * ex) / den
                w = (p[0] * dy - (p[1] - center) * dx) / den
                if t > 0 and -1e-6 <= w <= 1 + 1e-6 and (best is None or t > best[0]):
                    best = (t, p[2] + w * (q[2] - p[2]), p[3] + w * (q[3] - p[3]))
            radius.append(round(best[0], 3) if best else None)
            glass += "1" if best and pixels[int(best[1] * n) % n, int(best[2] * n) % n] < 232 else "0"
        for i in range(sides):      # the hole under the fin
            if radius[i] is None:
                near = [radius[(i + d * o) % sides] for d in range(1, 9) for o in (-1, 1) if radius[(i + d * o) % sides]]
                radius[i] = near[0] if near else 0.1
        rows.append({"y": round(center, 3), "r": radius, "glass": glass})
    engines.sort()
    (MODELS / "hull_shape.json").write_text(json.dumps({"first": first, "step": step, "engines": engines, "rows": rows}, separators=(",", ":")))
    print(f"hull_shape.json: {len(rows)} rings, engines at {engines}")


def prop(folder, source, ours, names, size, scale, turn=0.0, keep=None, skip=(), middle=True):
    """A single object. turn is degrees about the vertical axis."""
    glb = Glb(folder / source)
    cos, sin = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    found = [p for p in glb.parts(lambda p, w: p) if p[1] not in skip]
    if keep:
        found = [(a, b, c, d, e, [i for k in range(0, len(f), 3) if keep([c[j] for j in f[k:k + 3]]) for i in f[k:k + 3]]) for a, b, c, d, e, f in found]
    used = [p[2][i] for p in found for i in p[5]]
    low = [min(p[k] for p in used) for k in range(3)]
    high = [max(p[k] for p in used) for k in range(3)]
    origin = [(low[k] + high[k]) / 2 for k in range(3)] if middle else [0, 0, 0]
    shapes = {}
    for _, material, points, normals, uvs, index in found:
        spin = lambda p: (p[0] * cos + p[2] * sin, p[1], -p[0] * sin + p[2] * cos)
        points = [spin([(p[k] - origin[k]) * scale for k in range(3)]) for p in points]
        shapes.setdefault(names[material], Shape()).add(points, [spin(p) for p in normals], uvs, index)
    write_glb(MODELS / f"{ours}.glb", shapes)
    print("   size", [round((high[k] - low[k]) * scale, 2) for k in range(3)])
    save_textures(glb, names, size)


def airman(folder):
    glb = Glb(folder / "russian_pilot.glb")
    names = {"Material.006": "airman_face", "Material.003": "airman_straps", "Material.007": "airman_skin", "Material.002": "airman_suit", "Material.004": "airman_mouth"}
    turned = lambda p, w: (-p[0] * 0.01, p[1] * 0.01, -p[2] * 0.01)
    shapes, heads = {}, {}
    for name, material, points, normals, uvs, index in glb.parts(turned):
        if material == "Material.001":
            continue        # his own helmet
        on_head = material in ("Material.006", "Material.004") or material == "Material.007" and points[0][1] > 1.5
        (heads if on_head else shapes).setdefault(names[material], Shape()).add(points, normals, uvs, index)
    save_textures(glb, {k: v for k, v in names.items() if v != "airman_face"}, 2048)      # the face uses the skin picture

    # Joints, measured from the model's own arms and legs.
    suit = shapes["airman_suit"].points
    def average(low, high):
        near = [p for p in suit if low <= p[1] <= high and p[0] > 0.02]
        return tuple(sum(p[k] for p in near) / len(near) for k in range(3))
    knee, ankle = average(0.47, 0.55), average(0.10, 0.16)
    hand = max(shapes["airman_skin"].points, key=lambda p: p[0])
    shoulder = (0.175, 1.455, 0.055)
    elbow = tuple(shoulder[k] + (hand[k] - shoulder[k]) * 0.46 for k in range(3))
    hip = (0.095, 0.93, knee[2])
    print("   joints", [[round(x, 2) for x in j] for j in (hip, knee, ankle, shoulder, elbow, hand)])
    other = lambda p: (-p[0], p[1], p[2])
    bones = [("trunk", -1, (0, 0.95, 0.05)), ("head", 0, (0, 1.53, 0.05)),
             ("shoulder_r", 0, shoulder), ("elbow_r", 2, elbow), ("shoulder_l", 0, other(shoulder)), ("elbow_l", 4, other(elbow)),
             ("hip_r", 0, hip), ("knee_r", 6, knee), ("hip_l", 0, other(hip)), ("knee_l", 8, other(knee))]
    axis = unit([hand[k] - shoulder[k] for k in range(3)])
    bend = sum((elbow[k] - shoulder[k]) * axis[k] for k in range(3))

    def influence(p):
        w = [0.0] * len(bones)
        side = p[0] > 0
        q = p if side else other(p)
        away = [q[k] - shoulder[k] for k in range(3)]
        along = sum(away[k] * axis[k] for k in range(3))
        off = math.sqrt(max(0.0, sum(x * x for x in away) - along * along))
        reach = max(0.10, 0.13 - along * 0.05)
        arm = smooth(-0.05, 0.09, along) * (1 - smooth(reach, reach + 0.04, off)) if along < 0.25 else float(off < 0.2)
        lower = smooth(bend - 0.06, bend + 0.06, along)
        a = 2 if side else 4
        w[a], w[a + 1] = arm * (1 - lower), arm * lower
        leg = (1 - smooth(0.76, 0.98, p[1])) * (1 - arm)
        right = smooth(-0.05, 0.05, p[0])
        shin = 1 - smooth(knee[1] - 0.07, knee[1] + 0.07, p[1])
        for b, share in ((6, right), (8, 1 - right)):
            w[b], w[b + 1] = leg * share * (1 - shin), leg * share * shin
        w[0] = max(0.0, 1 - sum(w))
        return w

    weights = {}
    for name, s in shapes.items():
        # Points that share a spot move together. Then even out over neighbors.
        spot = [tuple(round(x, 4) for x in p) for p in s.points]
        value, near = {k: influence(k) for k in set(spot)}, {k: set() for k in set(spot)}
        for k in range(0, len(s.index), 3):
            trio = [spot[i] for i in s.index[k:k + 3]]
            for x in trio:
                near[x].update(trio)
        for _ in range(4):
            value = {k: [sum(value[o][b] for o in near[k] or [k]) / len(near[k] or [k]) for b in range(len(bones))] for k in value}
        weights[name] = []
        for k in spot:
            top = sorted(range(len(bones)), key=lambda b: -value[k][b])[:4]
            total = sum(value[k][b] for b in top)
            weights[name].append((tuple(top), tuple(value[k][b] / total for b in top)))
    write_glb(MODELS / "airman.glb", shapes, bones, weights)

    # The head is separate and rigid, with the helmet, goggles and mask fitted on.
    gear = Glb(folder / "ww2_raf_fighter_pilot_helmet.glb")
    source = {m["name"]: gear.j["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"] for m in gear.j["materials"]}
    kinds = ["gear_metal", "gear_leather", "gear_lining", "gear_straps", "gear_mask", "gear_lens", "gear_wires"]
    fit = 0.80
    onto = lambda p, w: (-(p[0] * fit + 0.008 * w), p[1] * fit + 1.63 * w, -(p[2] * fit + 0.024 * w))
    for name, material, points, normals, uvs, index in gear.parts(onto):
        if not material.startswith("Wires"):
            heads.setdefault(kinds[source[material]], Shape()).add(points, normals, uvs, index)
    neck = bones[1][2]
    for s in heads.values():
        s.points = [tuple(p[k] - neck[k] for k in range(3)) for p in s.points]
    write_glb(MODELS / "airman_head.glb", heads)
    first = {}
    for m in gear.j["materials"]:
        first.setdefault(kinds[source[m["name"]]], m["name"])
    save_textures(gear, {v: k for k, v in first.items() if k not in ("gear_lens", "gear_wires")}, 1024)


def main():
    folder = Path(sys.argv[1])
    MODELS.mkdir(parents=True, exist_ok=True)
    TEXTURES.mkdir(parents=True, exist_ok=True)
    jobs = sys.argv[2:] or ["bomber", "airman", "props"]
    if "airman" in jobs:
        airman(folder)
    if "props" in jobs:
        prop(folder, "m2_browning.glb", "browning", {"blinn2SG": "browning_a", "blinn3SG": "browning_b"}, 2048, 0.83,
             keep=lambda t: max(p[1] for p in t) > 0.055, skip=("blinn1SG",), middle=False)
        prop(folder, "an-m64a1_aerial_bomb__general_purpose.glb", "bomb", {"bomb500lb": "bomb"}, 2048, 1.0, 180)
        prop(folder, "rbm._radio_station_ussr.glb", "radio", {"BoxRBM": "radio_box", "DetailsRBM": "radio_details"}, 2048, 0.0125, 90, skip=("GlassRBM",))
        prop(folder, "free_old_war_ammo_case_ww1-ww2.glb", "ammo_case", {"DefaultMaterial": "ammo_case"}, 2048, 0.066)
        prop(folder, "fire_extinguisher.glb", "extinguisher", {"DefaultMaterial": "extinguisher"}, 2048, 0.0006)
    if "bomber" in jobs:
        bomber(folder)
    for job in SAVING:
        job.result()


if __name__ == "__main__":
    main()

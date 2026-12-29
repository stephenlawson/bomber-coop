"""Builds the B-29 from two downloads: the outside and the cockpit.

    python tools/prepare_b29.py <folder with the .glb downloads>

The two models were made by different people, so the cockpit is moved and
reshaped slightly until its window frames sit in the skin of the outside model.
Then the painted-on windows are cut away. Where the skin is cut is stored as a
picture, b29_cut.png: along the plane from left to right, around it from top to
bottom. Colors for the cockpit are chosen here, because the file has none.
"""
import collections, json, math, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from prepare_models import MODELS, TEXTURES, Glb, Shape, unit, weld, write_glb

OUTSIDE, COCKPIT = "boeing_b-29a_superfortress__its_hawg_wild.glb", "boeing_b-29_superfortress_cockpit.glb"
CENTER = -0.22              # height of the middle of the round fuselage
FIRST, STEP, SIDES = -15.0, 0.1, 72
RING = -14.48               # the nose cone is all glass in front of this
CUT_FROM, CUT_LONG, CUT_SIZE = -15.0, 21.0, (4096, 1024)
SHELL_END = -12.38          # the cockpit file's own walls are used up to here
INSET = 0.988               # the cockpit sits just inside the skin
SIDE_BLISTER, TOP_BLISTER, ASTRODOME = (0.11, 1.75, 0.40), (1.47, 0.33), (-8.70, 0.19)
TURRETS = {"upper_front": (1.17, -10.65), "lower_front": (-1.66, -10.50), "upper_back": (1.18, 3.17), "lower_back": (-0.54, 8.90)}


class Piece:
    """A connected group of triangles."""
    def __init__(self, material, corners):
        self.material, self.corners = material, corners
        self.low = [min(c[0][k] for c in corners) for k in range(3)]
        self.high = [max(c[0][k] for c in corners) for k in range(3)]
        self.mid = [(a + b) / 2 for a, b in zip(self.low, self.high)]
        self.size = [b - a for a, b in zip(self.low, self.high)]

    def triangles(self):
        return [self.corners[k:k + 3] for k in range(0, len(self.corners), 3)]


def pieces(glb, convert, together=False):
    """Splits a file into pieces. together: pieces may mix materials."""
    ids, root, corners = {}, [], []

    def find(a):
        while root[a] != a:
            root[a] = root[root[a]]
            a = root[a]
        return a

    for name, material, points, normals, uvs, index in glb.parts(convert):
        for i in index:
            key = (tuple(round(v, 4) for v in points[i]), None if together else (name, material))
            if key not in ids:
                ids[key] = len(root)
                root.append(len(root))
            corners.append((ids[key], material, (points[i], normals[i], uvs[i])))
    for k in range(0, len(corners), 3):
        a = find(corners[k][0])
        root[find(corners[k + 1][0])] = a
        root[find(corners[k + 2][0])] = a
    groups = collections.defaultdict(list)
    for number, material, corner in corners:
        groups[find(number)].append((material, corner))
    out = []
    for group in groups.values():
        piece = Piece(collections.Counter(m for m, _ in group).most_common(1)[0][0], [c for _, c in group])
        piece.materials = [m for m, _ in group[::3]]
        out.append(piece)
    return out


def add(shapes, name, triangles):
    s = shapes.setdefault(name, Shape())
    for t in triangles:
        for p, n, uv in t:
            s.index.append(len(s.points))
            s.points.append(tuple(round(v, 4) for v in p))
            s.normals.append(tuple(round(v, 3) for v in unit(n)))
            s.uvs.append(tuple(round(v, 5) for v in uv))


def rings(triangles, first, count):
    """Distance from the center line to the outermost surface, all around."""
    rows, reaching = [], [[] for _ in range(count)]
    for t in triangles:
        along = [(c[0][2] - first) / STEP for c in t]
        for i in range(max(0, int(min(along)) - 1), min(count, int(max(along)) + 2)):
            reaching[i].append([c[0] for c in t])
    for i in range(count):
        z, cuts = first + i * STEP + 0.0007, []
        for t in reaching[i]:
            hit = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                p, q = t[a], t[b]
                if (p[2] - z) * (q[2] - z) < 0:
                    w = (z - p[2]) / (q[2] - p[2])
                    hit.append((p[0] + w * (q[0] - p[0]), p[1] + w * (q[1] - p[1]) - CENTER))
            if len(hit) == 2:
                cuts.append(hit)
        row = []
        for k in range(SIDES):
            angle, best = k * math.tau / SIDES - math.pi, None
            dx, dy = math.sin(angle), math.cos(angle)
            for p, q in cuts:
                ex, ey = q[0] - p[0], q[1] - p[1]
                den = dx * ey - dy * ex
                if abs(den) > 1e-9:
                    t, w = (p[0] * ey - p[1] * ex) / den, (p[0] * dy - p[1] * dx) / den
                    if t > 0 and -1e-6 <= w <= 1 + 1e-6 and (best is None or t > best):
                        best = t
            row.append(best)
        rows.append(row)
    return rows


def outside(folder, shapes):
    glb = Glb(folder / OUTSIDE)
    found = pieces(glb, lambda p, w: (-p[0], p[1] - 2.7 * w, -p[2]))
    hubs = [(x, y, z) for x, y, z in ((-4.27, -0.22, -8.99), (4.27, -0.22, -8.99), (-9.42, 0.44, -8.64), (9.42, 0.44, -8.64))]
    skin, left_out = [], collections.Counter()
    palette = glb.image(0).convert("RGB")
    for p in found:
        x, y, z = p.mid
        r, g, b = palette.getpixel((int(p.corners[0][2][0] % 1 * palette.width), 1))
        p.red = r > 120 and g < 70 and b < 70
        if p.material.startswith("b29_"):
            name = p.material.replace("_paint", "")
            if p.size[2] > 25:          # the fuselage
                keep = [t for t in p.triangles() if min(c[0][2] for c in t) > RING - 0.25]
                add(shapes, name.replace("b29_", "b29_skin_"), keep)
                skin += keep
            else:
                add(shapes, name, lift(p.triangles()))
            continue
        if p.material == "PaletteMaterial002":      # glass
            # The side windows are open, for the guns.
            if z > -14 and abs(x) < 1.0:
                add(shapes, "b29_dome", roomier(p.triangles()) if z > 0 else p.triangles())
            continue
        why = drop(p, hubs)
        if why:
            left_out[why] += 1
            continue
        name = "b29_parts"
        for turret, (ty, tz) in TURRETS.items():
            if math.hypot(x, z - tz) < (1.75 if p.size[2] > 0.9 and p.size[0] < 0.1 else 0.72) and abs(y - ty) < 0.5 and abs(x) < 0.8:
                name = "gun" if p.size[0] < 0.2 else f"turret_{turret}_dome"
            elif math.hypot(x, z - tz) < 2.2 and abs(y - ty) < 0.5 and abs(x) < 0.4 and p.size[0] < 0.12 and p.size[2] > 0.3:
                name = "gun"
        if name == "gun" or z > 14.2 and abs(y - 0.58) < 0.04 and abs(x) < 0.13 and p.size[0] < 0.1:
            left_out["plain gun barrels"] += 1      # the game has better ones, which move
            continue
        add(shapes, name, lift(p.triangles()) if name == "b29_parts" else p.triangles())
    print("left out:", dict(left_out))
    for key, names in (("color", ("baseColorTexture",)), ("rough", ("metallicRoughnessTexture",)), ("normal", ("normalTexture",))):
        for m in glb.j["materials"]:
            info = m.get(names[0]) or m["pbrMetallicRoughness"].get(names[0])
            if not info or m["name"][-1] in "345":
                continue
            image = glb.image(info["index"]).convert("RGB")
            if m["name"] == "PaletteMaterial001":
                # One stripe per color. Made larger so the stripes stay clean.
                image.resize((1024, 32), Image.NEAREST).save(TEXTURES / f"b29_parts_{key}.png")
            elif m["name"].startswith("b29_"):
                name = f"{m['name'].replace('_paint', '')}_{key}"
                # Hard paint edges turn blotchy as jpg.
                image.save(TEXTURES / f"{name}.png") if key == "color" else image.save(TEXTURES / f"{name}.jpg", quality=92)
    return skin, hubs


def lift(triangles):
    """Pulls the roots of the fin and antennas up out of the cabin roof."""
    def up(p):
        roof = CENTER + math.sqrt(max(0.0, 1.455 ** 2 - p[0] ** 2))
        return (p[0], roof, p[2]) if abs(p[0]) < 0.6 and 0.75 < p[1] < roof and -12.0 < p[2] < 5.2 else p
    return [[(up(a), n, uv) for a, n, uv in t] for t in triangles]


def roomier(triangles):
    """The top gunner's dome is too low for his sight, so it is made bigger."""
    up = lambda p: (p[0] * 1.27, 1.17 + (p[1] - 1.20) * 1.75, TOP_BLISTER[0] + (p[2] - TOP_BLISTER[0]) * 1.20)
    return [[(up(a), n, uv) for a, n, uv in t] for t in triangles]


def drop(p, hubs):
    """Why a small part of the outside model is not wanted, or None."""
    (x, y, z), low, high = p.mid, p.low, p.high
    for hx, hy, hz in hubs:
        if low[2] > hz - 0.15 and high[2] < hz + 0.40 and 0.3 < math.hypot(x - hx, y - hy) < 3.0 and max(p.size) > 0.2:
            return "propeller blades"
    if z < -11.3 and high[1] < -0.95 or abs(abs(x) - 4.27) < 1.0 and -6.2 < z < -0.4 and low[1] < -1.25 and high[1] < 0.3:
        return "landing gear"
    if z < -11.4 and high[1] > 0.30 and abs(x) < 1.4 or low[2] < -14.3:
        return "painted windows and old nose"
    if abs(x) > 1.0 and -12.0 < z < -5.0 and -0.2 < y < 1.0 and abs(x) < 1.6 and max(p.size) < 0.6:
        return "postwar lettering"
    if p.red and max(p.size) > 0.3 and p.size[1] < 3:
        return "postwar red stripes"
    if abs(abs(x) - 1.45) < 0.25 and abs(z - SIDE_BLISTER[1]) < 0.15 and abs(y - SIDE_BLISTER[0]) < 0.2 and max(p.size) < 1.1:
        return "rims of the side windows"   # they poke through the wall
    if z < -9.5 and abs(x) < 1.0 and -1.1 < low[1] and high[1] < 1.0:
        return "inside the cabin"
    return None


# --- cockpit ---------------------------------------------------------------

def fit(folder, skin_rows):
    """Reshapes the cockpit so its windows and walls meet the skin."""
    glb = Glb(folder / COCKPIT)
    start = lambda p, w: (p[2] * 0.0277, (p[1] + w) * 0.0277 - 0.2 * w, -p[0] * 0.0277 - 14.87 * w)
    found = pieces(glb, start, together=True)
    count, half = 22, SIDES // 2
    glass = [t for p in found for t, m in zip(p.triangles(), p.materials) if m.startswith("Translucent")]
    sheet = [t for p in found for t, m in zip(p.triangles(), p.materials) if m.startswith("auto")]
    glass, sheet = rings(glass, -14.5, count), rings(sheet, -14.5, count)
    # How much bigger the skin is than the cockpit, for each ring and each 5
    # degrees from the top down to 110. Below that is the floor.
    grid = []
    for i in range(count):
        ours, row = skin_rows[round((-14.5 - FIRST) / STEP) + i], []
        for k in range(23):
            both = [half + k, (half - k) % SIDES]
            source = glass if k <= 13 or i == 0 else sheet
            theirs = [source[i][j] for j in both if source[i][j]]
            skin = [ours[j] for j in both if ours[j]]
            row.append(sum(skin) / len(skin) / (sum(theirs) / len(theirs)) if theirs and skin else None)
        known = [k for k, v in enumerate(row) if v]
        for k in range(23):
            if row[k] is None:
                lo = max((j for j in known if j < k), default=known[0])
                hi = min((j for j in known if j > k), default=known[-1])
                row[k] = row[lo] if lo == hi else row[lo] + (row[hi] - row[lo]) * (k - lo) / (hi - lo)
        grid.append(row)
    def soften(line, reach):
        return [sum(line[max(0, k - reach):k + reach + 1]) / len(line[max(0, k - reach):k + reach + 1]) for k in range(len(line))]
    grid = [soften(row, 2) for row in grid]
    grid = [list(row) for row in zip(*[soften(list(column), 2) for column in zip(*grid)])]
    print("cockpit fit, top / 45 / 90 degrees:", [tuple(round(row[k], 3) for k in (0, 9, 18)) for row in grid[::4]])

    def move(p):
        i = min(count - 1.001, max(0.0, (p[2] + 14.5) / STEP))
        k = min(21.999, abs(math.degrees(math.atan2(p[0], p[1] - CENTER))) / 5)
        u, v = i - int(i), k - int(k)
        a, b = grid[int(i)], grid[int(i) + 1]
        scale = ((a[int(k)] * (1 - v) + a[int(k) + 1] * v) * (1 - u) + (b[int(k)] * (1 - v) + b[int(k) + 1] * v) * u)
        # Flush at the windows, well inside the skin below them.
        scale *= INSET - 0.022 * min(1.0, max(0.0, (k - 14.5) / 2)) * min(1.0, max(0.0, (p[2] - RING) / 0.15))
        return (p[0] * scale, CENTER + (p[1] - CENTER) * scale, p[2])
    for p in found:
        materials = p.materials
        p.__init__(p.material, [(move(a), b, c) for a, b, c in p.corners])
        p.materials = materials
    return found


def paint(p):
    """The color of a cockpit piece, from its size and place."""
    (x, y, z), s, big = p.mid, p.size, max(p.size)
    x = abs(x)
    if z < -13.98 and big > 0.35 and s[0] > 0.3 and y < 0.1 and len(p.corners) > 60000:
        return "steel"                      # the bombsight
    if len(p.corners) in (192,) or s[0] > 1.5 or abs(s[2] - s[1]) > 5:
        return "frame"
    if 0.03 < s[0] < 0.13 and s[1] > 0.95 and s[2] < 0.2:
        return "alloy"                      # the two bent poles
    if y > 0.40:
        return "frame"                      # everything around the windows
    if x > 1.0 and y > 0.3 and z > -12.4:
        return "frame"                      # escape hatch
    if x > 0.4 and x < 1.1 and y < 0.3 and -12.98 < z < -12.05:
        if s[0] > 0.40 and s[1] > 0.65 or s[0] > 0.40 and s[1] < 0.2:
            return "leather"
        if s[2] > 0.3 and s[0] < 0.12 and s[1] < 0.08 and y > -0.3:
            return "leather"                # armrests
        return "olive" if s[1] > 0.6 else "steel"
    if s[0] > 0.4 and 0.2 < s[1] < 0.35 and s[2] < 0.1:
        return "rubber"                     # control wheels
    if x < 0.3 and y < -0.5:
        return "olive"
    if y < -0.1 and -13.65 < z < -13.35 and s[1] > 0.2:
        return "alloy"                      # rudder pedals
    if big < 0.05:
        return ("red", "yellow", "alloy", "alloy", "steel")[int(abs(p.mid[0] * 700 + p.mid[2] * 300)) % 5]
    if big > 0.14 or x > 0.9:
        return "panel"
    return "steel"


def cockpit(folder, skin_rows, shapes):
    found = fit(folder, skin_rows)
    walls = max((p for p in found if not p.material.startswith("Translucent")), key=lambda p: p.size[2])
    glass, count = [], collections.Counter()
    hatch = [p for p in found if p.mid[0] > 1.0 and p.mid[1] > 0.3 and p.mid[2] > SHELL_END and max(p.size) < 0.9]
    for p in found:
        if p is walls:
            for t, material in zip(p.triangles(), p.materials):
                if max(c[0][2] for c in t) < SHELL_END:
                    n = unit(tuple(sum(c[1][k] for c in t) for k in range(3)))
                    x, y = (sum(c[0][k] for c in t) / 3 for k in (0, 1))
                    if abs(math.atan2(x, y - CENTER)) > math.radians(80) and n[0] * x + n[1] * (y - CENTER) > 0.5 * math.hypot(x, y - CENTER):
                        continue        # the outer face, hidden behind the real skin
                    floor = n[1] > 0.7 and all(c[0][1] < -0.55 for c in t)
                    add(shapes, "cockpit_floor" if floor else "cockpit_frame", [t])
            continue
        if p.mid[2] > SHELL_END and p not in hatch:
            continue
        name = None
        for t, material in zip(p.triangles(), p.materials):
            if material.startswith("Translucent"):
                add(shapes, "b29_glass", [t])
                if max(p.size) > 0.4:
                    glass.append([c[0] for c in t])
            else:
                name = name or ("frame" if p.mid[2] < -14.4 and p.size[1] > 1.2 else paint(p))
                mine = "leather" if material.startswith("post-") else name
                add(shapes, "cockpit_" + mine, [t])
        count[name] += 1
    # The escape hatch window is on both sides of the real plane.
    for p in hatch:
        for t, material in zip(p.triangles(), p.materials):
            other = [((-a[0], a[1], a[2]), (-n[0], n[1], n[2]), uv) for a, n, uv in (t[0], t[2], t[1])]
            see = material.startswith("Translucent")
            add(shapes, "b29_glass" if see else "cockpit_frame", [other])
            if see:
                glass.append([c[0] for c in other])
    print("cockpit pieces:", dict(count))
    return glass


def cut_map(glass):
    """Draws where the skin has windows."""
    wide, tall = CUT_SIZE
    image = Image.new("L", CUT_SIZE, 0)
    pen = ImageDraw.Draw(image)
    spot = lambda p: ((p[2] - CUT_FROM) / CUT_LONG * wide, (math.atan2(p[0], p[1] - CENTER) / math.tau + 0.5) * tall)
    for t in glass:
        if max(p[2] for p in t) > RING - 0.1:
            pen.polygon([spot(p) for p in t], fill=255)
    # Join panes across the frames between them, which the cockpit file supplies.
    grown = image.filter(ImageFilter.MaxFilter(19)).filter(ImageFilter.MinFilter(13))
    pen = ImageDraw.Draw(grown)
    pen.rectangle([0, 0, spot((0, 1, RING))[0], tall], fill=255)
    for side in (-1, 1):
        y, z, r = SIDE_BLISTER
        pen.polygon([spot((side * math.sqrt(1.46 ** 2 - (y + math.sin(a) * r - CENTER) ** 2), y + math.sin(a) * r, z + math.cos(a) * r))
                     for a in (k * math.tau / 64 for k in range(64))], fill=255)
    for z, r in (TOP_BLISTER, ASTRODOME):
        pen.polygon([spot((math.sin(a) * r, 1.23, z + math.cos(a) * r)) for a in (k * math.tau / 64 for k in range(64))], fill=255)
    grown = grown.filter(ImageFilter.GaussianBlur(1.0))
    grown.save(TEXTURES / "b29_cut.png")
    return grown


def main():
    folder = Path(sys.argv[1])
    shapes = {}
    skin, hubs = outside(folder, shapes)
    rows = rings(skin, FIRST, int((6.0 - FIRST) / STEP) + 1)
    glass = cockpit(folder, rows, shapes)
    cut = cut_map(glass)
    pixels, table = cut.load(), []
    for i, row in enumerate(rows):
        last = next((r for r in row if r), 0.3)
        radius = []
        for r in row:
            last = r or last
            radius.append(round(last, 3))
        x = min(CUT_SIZE[0] - 1, max(0, int((FIRST + i * STEP - CUT_FROM) / CUT_LONG * CUT_SIZE[0])))
        flags = "".join("1" if pixels[x, int(k / SIDES * CUT_SIZE[1])] > 127 else "0" for k in range(SIDES))
        table.append({"y": CENTER, "r": radius, "glass": flags})
    (MODELS / "b29_shape.json").write_text(json.dumps({"first": FIRST, "step": STEP, "engines": hubs, "rows": table}, separators=(",", ":")))
    shapes = {n: weld(s) for n, s in shapes.items()}
    write_glb(MODELS / "b29.glb", {n: s for n, s in shapes.items() if n.startswith(("b29_", "turret_")) and n != "b29_glass"})
    write_glb(MODELS / "b29_cockpit.glb", {n: s for n, s in shapes.items() if n.startswith("cockpit_") or n == "b29_glass"})
    for n, s in shapes.items():
        lo, hi = ([round(f(p[k] for p in s.points), 2) for k in range(3)] for f in (min, max))
        print(f"   {n}: {len(s.index) // 3}", lo, hi)


if __name__ == "__main__":
    main()

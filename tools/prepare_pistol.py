"""Turns the Colt 1911 by Hung Do (Sketchfab, CC BY 4.0) into game files.

    python tools/prepare_pistol.py colt_1911.glb

The model is one mesh, so this takes it apart: slide, hammer, trigger and
magazine become files of their own and can move. It also makes the textures
smaller and turns gloss and shine into the roughness and metal the game uses.

It also makes the hand that holds it, out of the crew's own right hand and
sleeve: the open fingers are bent round the grip, joint by joint.
"""
import sys
import numpy as np
from PIL import Image

from prepare_models import MODELS, Glb, Shape, write_glb

SIZE = 0.2160 / 462.6            # the real one is 8 1/2 inches long
GRIP = (62.0, 0.0, 150.0)        # the middle of the hand, which becomes the origin
TEXTURES = MODELS.parent / "textures"


def which(low, high):
    """The part of the pistol that a loose piece of the mesh belongs to."""
    x, y, z = low
    X, Y, Z = high
    if x > 50 and X < 120 and z > 200 and Z > 270:
        return "hammer"
    if x < -60 and X < -30 and z > 140 and Z < 200 and Y < 6:
        return "trigger"
    if X < -240:
        return "slide"               # the plug below the barrel
    if y > -16 and Y < 16 and (z < 5 and x > -60 and X < 105 or Z < 251 and Z - z < 27 and X - x > 60):
        return "magazine"            # with the seven cartridges in it
    if Z > 250 and z > 205 and not (x < -320 and X > -100 and z > 239) and not (Y < -8 and x > 20):
        return "slide"
    return "frame"


def main(path):
    glb = Glb(path)
    shapes = {}
    for _node, _look, points, normals, uvs, index in glb.parts(lambda p, w: (p[0], -p[2], p[1])):
        points = np.array(points)
        _, same = np.unique(np.round(points, 2), axis=0, return_inverse=True)
        same = same.ravel()
        triangles = np.array(index).reshape(-1, 3)
        above = list(range(same.max() + 1))

        def top(a):
            while above[a] != a:
                above[a] = above[above[a]]
                a = above[a]
            return a

        for a, b, c in same[triangles]:
            r = top(a)
            above[top(b)] = r
            above[top(c)] = r
        owner = np.array([top(a) for a in same[triangles[:, 0]]])
        for piece in np.unique(owner):
            mine = triangles[owner == piece]
            corners = points[mine.ravel()]
            title = which(corners.min(0), corners.max(0))
            # Muzzle to -Z, sights to +Y.
            place = lambda p, m=1.0, o=(0, 0, 0): [((q[1] - o[1]) * m, (q[2] - o[2]) * m, (q[0] - o[0]) * m) for q in p]
            shapes.setdefault(title, Shape()).add(place(points, SIZE, GRIP), place(normals), uvs, mine.ravel().tolist())
    for title, shape in shapes.items():
        write_glb(MODELS / f"colt_{title}.glb", {"colt": shape})
        print(title, len(shape.index) // 3, "triangles")

    look = glb.j["materials"][0]
    shine = look["extensions"]["KHR_materials_pbrSpecularGlossiness"]
    picture = lambda t: np.asarray(glb.image(t["index"]).convert("RGBA").resize((2048, 2048), Image.LANCZOS), dtype=np.float32) / 255
    color = picture(shine["diffuseTexture"])[..., :3]
    gloss = picture(shine["specularGlossinessTexture"])
    shade = picture(look["occlusionTexture"])[..., :1]
    metal = np.clip((gloss[..., :3].max(-1, keepdims=True) - 0.16) / 0.06, 0, 1)
    # Brighter than the original, which was made for studio lamps and not for a dim cabin.
    paint = (color * 1.5 * (1 - metal) + gloss[..., :3] * 1.75 * metal) * (0.45 + 0.55 * shade)
    save = lambda a, name: Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(TEXTURES / f"colt_{name}.jpg", quality=90)
    save(paint, "color")
    save(np.concatenate([shade, 1 - gloss[..., 3:4], metal], -1), "rough")
    save(picture(look["normalTexture"])[..., :3], "normal")


# The airman's right hand, measured in centimeters: along the middle finger,
# towards the thumb, and out of its back.
MIDDLE = np.array((0.65389412, 0.98639641, 0.11687015))
AXES = np.array(((0.72246521, -0.68879513, -0.06004409), (-0.0486505, 0.03597754, -0.99809067), (0.69859896, 0.71546574, -0.00826226)))
# Knuckle, two joints and tip of each finger.
FINGERS = {
    "index": ((-1.6, 2.1), (2.7, 2.6), (5.0, 3.0), (7.2, 3.4)),
    "middle": ((-1.0, -0.5), (3.6, -0.4), (6.2, -0.4), (8.6, -0.4)),
    "ring": ((-1.2, -2.9), (2.2, -3.7), (4.6, -4.25), (6.6, -4.9)),
    "little": ((-2.0, -4.8), (0.4, -5.55), (2.4, -6.3), (4.0, -6.8)),
    "thumb": ((-8.0, 3.2), (-4.9, 5.3), (-2.0, 6.9), (0.8, 8.4)),
}
# How the hand meets the pistol: turned across it, tipped up, and where the
# middle finger's knuckle goes. Centimeters: right, up, back from the middle of
# the grip, which is 2.9 wide and leans 16.6 degrees.
ACROSS, UP = -20, 12
KNUCKLE = (2.45, -0.2, -0.45)
# Where each joint after the knuckle wants to go. First how far the knuckle moves.
WRAP = {
    "index": ((0, 0, 0), (2.2, 0.9, -4.6), (0.9, 0.9, -6.2), (-1.2, 0.8, -5.6)),
    "middle": ((0, 0, 0), (2.0, -1.5, -4.1), (-1.0, -1.7, -4.4), (-2.15, -1.6, -1.6)),
    "ring": ((0, 0.3, -0.2), (2.0, -3.3, -3.5), (-1.0, -3.5, -3.8), (-2.15, -3.4, -1.0)),
    "little": ((-0.1, 0.9, -0.7), (1.95, -4.65, -3.0), (-0.9, -5.0, -3.3), (-2.05, -4.95, -0.6)),
    "thumb": ((0, 0, -0.3), (-0.6, 1.3, 2.9), (-2.15, 1.5, -0.3), (-2.45, 0.5, -3.9)),
}


# Round grips that the crew hold in both hands: radius in centimeters.
POSTS = {"grip": 2.5, "grip_thin": 1.45, "grip_thick": 3.0}
WRIST = (44, 66)                 # degrees down, and out to the side
JOINT = np.array((0.027, 0.004, 0.080))


def turning(axis, angle):
    x, y, z = axis / np.linalg.norm(axis)
    c, s = np.cos(angle), np.sin(angle)
    k = np.array(((0, -z, y), (z, 0, -x), (-y, x, 0)))
    return np.eye(3) + s * k + (1 - c) * k @ k


def rounded(shape):
    """Cuts every triangle into four and pushes the new corners out onto a curve."""
    points, normals, uvs = np.array(shape.points), np.array(shape.normals), np.array(shape.uvs)
    _, same = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    same = same.ravel()
    total = np.zeros((same.max() + 1, 3))
    np.add.at(total, same, normals)
    normals = total[same]            # one normal for each place, or it would crack open along the seams
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    t = np.array(shape.index).reshape(-1, 3)
    edges = np.sort(np.concatenate([t[:, (0, 1)], t[:, (1, 2)], t[:, (2, 0)]]), axis=1)
    edges, which_edge = np.unique(edges, axis=0, return_inverse=True)
    a, b = points[edges[:, 0]], points[edges[:, 1]]
    na, nb = normals[edges[:, 0]], normals[edges[:, 1]]
    middle = (a + b) / 2
    onto = lambda p, n: middle - ((middle - p) * n).sum(1, keepdims=True) * n
    middle = middle * 0.3 + (onto(a, na) + onto(b, nb)) * 0.35
    between = na + nb
    between /= np.maximum(np.linalg.norm(between, axis=1, keepdims=True), 1e-9)
    ab, bc, ca = (which_edge.ravel().reshape(3, -1) + len(points))
    out = Shape()
    out.points = np.concatenate([points, middle]).tolist()
    out.normals = np.concatenate([normals, between]).tolist()
    out.uvs = np.concatenate([uvs, (uvs[edges[:, 0]] + uvs[edges[:, 1]]) / 2]).tolist()
    out.index = np.stack([t[:, 0], ab, ca, ab, t[:, 1], bc, ca, bc, t[:, 2], ab, bc, ca], 1).ravel().tolist()
    return out


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def closed(points, faces, hold, wrap=WRAP):
    """The open hand (centimeters, in its own axes) bent round the grip. hold turns
    its axes into the pistol's and says where the middle knuckle goes. wrap says
    where the joints go, or how thick the round post is that they close about."""
    basis, origin = hold
    into = lambda p: (np.array(p, float) - origin) @ basis.T
    moves = [(np.eye(3), np.zeros(3), np.zeros(3))]
    weights = np.zeros((len(points), 1 + 3 * len(FINGERS)))
    away = np.full((len(points), len(FINGERS)), 9.0)
    lines = []
    for k, (title, line) in enumerate(FINGERS.items()):
        line = [np.array((*p, -0.15 if title == "thumb" else 0.1)) for p in line]
        shift, *goals = round_post(line, hold, wrap, title) if isinstance(wrap, float) else wrap[title]
        at, turn = line[0] + np.array(shift, float) @ basis.T, np.eye(3)
        for i in range(3):
            along = line[i + 1] - line[i]
            now, goal = turn @ along, into(goals[i]) - at
            angle = np.arccos(np.clip(now @ goal / np.linalg.norm(now) / np.linalg.norm(goal), -1, 1))
            turn = turning(np.cross(now, goal), angle) @ turn
            moves.append((turn, at, line[i]))
            at = at + turn @ along
            wrap is WRAP and print(f"   {title:7} joint {i + 1} at", (at @ basis + origin).round(2), "bent", round(np.degrees(angle)))
            a, b = line[i], line[i + 1]
            t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), -0.2 if i == 0 else 0, 1.6 if i == 2 else 1)
            away[:, k] = np.minimum(away[:, k], np.linalg.norm((points - a - t[:, None] * (b - a))[:, :2], axis=1))
        lines.append(line)
    nearest = away.argmin(1)
    for k, line in enumerate(lines):
        mine = (nearest == k) * smooth((1.7 - away[:, k]) / 0.6)
        weights[:, 0] += (nearest == k) * (1 - mine)
        share = mine
        for i in range(3):
            along = line[i + 1] - line[i]
            reach = (points - line[i]) @ along / np.linalg.norm(along)
            wide = (1.8 if k == 4 else 0.9) if i == 0 else 0.45
            w = smooth((reach + wide) / (2 * wide))
            weights[:, 3 * k + i if i else 0] += share * (1 - w)
            share = share * w
        weights[:, 3 * k + 3] += share
    # Even out over the neighbors, so that the skin folds and does not tear.
    places, same = np.unique(points.round(4), axis=0, return_inverse=True)
    same = same.ravel()
    even = np.zeros((len(places), weights.shape[1]))
    even[same] = weights
    ends = same[np.concatenate([faces[:, (0, 1)], faces[:, (1, 2)], faces[:, (2, 0)]])]
    count = np.bincount(ends.ravel(), minlength=len(places))[:, None]
    for _ in range(8):
        total = np.zeros_like(even)
        np.add.at(total, ends[:, 0], even[ends[:, 1]])
        np.add.at(total, ends[:, 1], even[ends[:, 0]])
        even = (even + total / count) / 2
    weights = even[same]
    return sum(weights[:, k:k + 1] * ((points - m[2]) @ m[0].T + m[1]) for k, m in enumerate(moves))


def round_post(line, hold, thick, title):
    """Goals for the joints of one finger, round an upright post of this radius."""
    basis, origin = hold
    if title == "thumb":            # up the inside, to the trigger between the grips
        out = thick + 0.95
        return (0, 0, 0), (-0.25 * out, 2.9, 0.95 * out), (-0.93 * out, 3.5, 0.35 * out), (-1.02 * out, 3.6, -0.35 * out - 1.0)
    high = {"index": 1.75, "middle": -0.35, "ring": -2.35, "little": -4.1}[title]
    out = thick + (0.80 if title == "little" else 0.90)
    x, y, z = line[0] @ basis + origin
    angle = np.arctan2(-z, x)
    goals = [(0, (high - y) * 0.45, 0)]
    for i in range(3):
        angle += 2 * np.arcsin(min(np.linalg.norm(line[i + 1] - line[i]) / (2 * out), 0.95))
        goals.append((np.cos(angle) * out, high, -np.sin(angle) * out))
    return goals


def facing(points, faces):
    """Normals of a bent surface."""
    _, same = np.unique(points.round(4), axis=0, return_inverse=True)
    same = same.ravel()
    flat = np.cross(points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]])
    total = np.zeros((same.max() + 1, 3))
    for k in range(3):
        np.add.at(total, same[faces[:, k]], flat)
    out = total[same]
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def post_hand(title, thick, open_hand, cuff):
    """Both hands closed round the upright post of a machine gun's grip. The origin
    is in the middle of the post and the gun points to -Z."""
    p, faces, outward, whole = open_hand
    lifted = turning(np.array((1.0, 0, 0)), np.radians(8))
    basis = np.array(((0, 0, -1.0), (0, 1.0, 0), (1.0, 0, 0))) @ turning(np.array((0, 1.0, 0)), np.radians(-28)).T @ lifted.T
    out = thick + 1.0
    origin = np.array((np.cos(0.10) * out, 0.35, -np.sin(0.10) * out)) - np.array((*FINGERS["middle"][0], 0.1)) @ basis
    bent = closed(p, faces, (basis, origin), thick) @ basis + origin
    normals = facing(bent, faces) * outward
    for side, sign in (("r", 1.0), ("l", -1.0)):
        shape = Shape()
        shape.points = (bent * (sign / 100, 0.01, 0.01)).tolist()
        shape.normals = (normals * (sign, 1, 1)).tolist()
        shape.uvs = whole.uvs
        shape.index = (faces if side == "r" else faces[:, ::-1]).ravel().tolist()
        write_glb(MODELS / f"{title}_{side}.glb", {"airman_skin": shape})
    print(title, "cuff at", ((cuff @ basis + origin) / 100).round(4).tolist(), "along", (np.array((1.0, 0, 0)) @ basis).round(3).tolist())


# The left hand under a magazine: along its fingers, and which way its back faces.
# Here it is still a right one, seen in a mirror. Then the joints as in WRAP, but
# measured from the middle of the magazine's foot: holding it, and letting go.
UNDER = ((-0.55, 0.50, -0.67), (0.10, -1.0, -0.35))
UNDER_KNUCKLE = (-1.7, -1.5, -0.9)
HOLDS = {
    "index": ((0, 0, 0), (-1.7, 2.4, -3.2), (-1.55, 4.6, -2.6), (-1.45, 6.6, -2.2)),
    "middle": ((0, 0, 0), (-2.0, 2.8, -1.7), (-1.6, 5.3, -1.0), (-1.45, 7.5, -0.8)),
    "ring": ((0, 0, 0), (-2.4, 2.2, 0.2), (-1.7, 4.4, 0.5), (-1.45, 6.4, 0.5)),
    "little": ((0, 0, 0), (-2.6, 1.0, 1.6), (-1.9, 2.8, 1.7), (-1.5, 4.4, 1.6)),
    "thumb": ((-0.3, 0.2, 0), (1.9, -0.9, -0.3), (1.35, 1.8, -0.5), (1.15, 4.4, -0.7)),
}
LETS_GO = {
    "index": ((0, 0, 0), (-3.4, 1.8, -3.6), (-4.0, 3.9, -4.0), (-4.2, 5.8, -4.2)),
    "middle": ((0, 0, 0), (-4.2, 1.9, -2.0), (-4.9, 4.2, -2.0), (-5.0, 6.4, -2.0)),
    "ring": ((0, 0, 0), (-4.4, 1.2, 0.0), (-5.2, 3.3, 0.2), (-5.3, 5.2, 0.2)),
    "little": ((0, 0, 0), (-4.2, 0.4, 1.6), (-5.0, 2.1, 1.8), (-5.2, 3.7, 1.8)),
    "thumb": ((0, 0, 0), (3.2, -1.4, -0.8), (4.2, 1.2, -1.3), (4.6, 3.9, -1.7)),
}


def under_hand(open_hand, sleeve):
    """The left hand that brings a new magazine, once holding it and once open."""
    p, faces, outward, whole = open_hand
    along = np.array(UNDER[0]) / np.linalg.norm(UNDER[0])
    back = np.array(UNDER[1]) - along * (along @ np.array(UNDER[1]))
    back /= np.linalg.norm(back)
    basis = np.array((along, np.cross(back, along), back))
    origin = np.array(UNDER_KNUCKLE) - np.array((*FINGERS["middle"][0], 0.1)) @ basis
    shapes = {}
    for wrap in (HOLDS, LETS_GO):
        for look, (q, f, out_, shape_) in {"airman_skin": open_hand, "airman_suit": sleeve}.items():
            bent = (closed(q, f, (basis, origin), wrap) if look == "airman_skin" else q) @ basis + origin
            shape = Shape()
            shape.points = (bent * (-0.01, 0.01, 0.01)).tolist()
            shape.normals = (facing(bent, f) * out_ * (-1, 1, 1)).tolist()
            shape.uvs, shape.index = shape_.uvs, f[:, ::-1].ravel().tolist()
            if wrap is HOLDS:
                shapes[look] = shape
            elif look == "airman_skin":
                shapes[look].poses["open"] = shape
    write_glb(MODELS / "colt_left.glb", shapes)


def hand():
    # Along the hand, towards the thumb, out of its back, in the pistol's axes.
    lifted = turning(np.array((1.0, 0, 0)), np.radians(UP))
    basis = np.array(((0, 0, -1.0), (0, 1.0, 0), (1.0, 0, 0))) @ turning(np.array((0, 1.0, 0)), np.radians(ACROSS)).T @ lifted.T
    middle = np.array((*FINGERS["middle"][0], 0.1))
    origin = np.array(KNUCKLE) - middle @ basis
    shapes, arm, open_hand = {}, {}, None
    for _node, look, points, normals, uvs, index in Glb(MODELS / "airman.glb").parts(lambda p, w: p):
        if look not in ("airman_skin", "airman_suit"):
            continue
        out = Shape()
        out.add(points, normals, uvs, index, lambda t: min(p[0] for p in t) > (0.5 if look == "airman_skin" else 0.40))
        out = rounded(rounded(out))
        faces = np.array(out.index).reshape(-1, 3)
        p = (np.array(out.points) - MIDDLE) @ AXES.T * 100
        n = np.array(out.normals) @ AXES.T
        outward = np.sign((facing(p, faces) * n).sum())
        if look == "airman_skin":
            open_hand = p, faces, outward, out
            p = closed(p, faces, (basis, origin))
        else:
            sleeve = p, faces, outward, out
            cuff = p[p[:, 0] > p[:, 0].max() - 0.8].mean(0)
        p = p @ basis + origin
        out.points, out.normals = (p / 100).tolist(), (facing(p, faces) * outward).tolist()
        if look == "airman_skin":
            shapes[look] = out      # the airmen have their own sleeves
        # For the player's own eyes the wrist is bent, or the forearm would be in them.
        behind = -((p - origin) @ basis.T)[:, 0]
        bent = p / 100
        for i, w in enumerate(np.clip((behind - 6.5) / 6.0, 0, 1)):
            turn = turning(np.array((0, 1.0, 0)), np.radians(WRIST[1]) * w) @ turning(np.array((1.0, 0, 0)), np.radians(WRIST[0]) * w)
            bent[i] = turn @ (bent[i] - JOINT) + JOINT
        arm[look] = Shape()
        arm[look].points, arm[look].normals = bent.tolist(), (facing(bent * 100, faces) * outward).tolist()
        arm[look].uvs, arm[look].index = out.uvs, out.index
    write_glb(MODELS / "colt_hand.glb", shapes)
    write_glb(MODELS / "colt_arm.glb", arm)
    print("cuff in the airman", (MIDDLE + AXES.T @ cuff / 100).round(4).tolist())
    under_hand(open_hand, sleeve)
    for title, thick in POSTS.items():
        post_hand(title, thick, open_hand, cuff)
    # Where the pistol goes when the crew's own arm holds it, for pistol.gd.
    print("in the airman: basis", (AXES.T @ basis).round(5).tolist(), "origin", (MIDDLE - AXES.T @ basis @ origin / 100).round(5).tolist())


if __name__ == "__main__":
    if len(sys.argv) > 1:
        main(sys.argv[1])
    hand()

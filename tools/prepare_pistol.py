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
    if y > -16 and Y < 16 and (z < 5 and x > -60 and X < 105 or Z < 251 and Z - z < 27 and X - x > 60):
        return "magazine"            # with the seven cartridges in it
    if Z > 250 and z > 205 and not (x < -320 and X > -100 and z > 239) and not (Y < -8 and x > 20):
        return "slide"
    if X < -240:
        return "slide"               # the plug below the barrel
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
# Knuckle, two joints and tip of each finger, and how far each joint bends:
# sideways at the knuckle, then towards the palm at all three, in degrees.
FINGERS = {
    "index": (((-1.6, 2.1), (2.7, 2.6), (5.0, 3.0), (7.2, 3.4)), 7, (12, 50, 36)),
    "middle": (((-1.0, -0.5), (3.6, -0.4), (6.2, -0.4), (8.6, -0.4)), 0, (78, 88, 38)),
    "ring": (((-1.2, -2.9), (2.2, -3.7), (4.6, -4.25), (6.6, -4.9)), -12, (80, 88, 38)),
    "little": (((-2.0, -4.8), (0.4, -5.55), (2.4, -6.3), (4.0, -6.8)), -16, (80, 84, 38)),
    "thumb": (((-8.0, 3.2), (-4.9, 5.3), (-2.0, 6.9), (0.8, 8.4)), 0, (0, 0, 0)),
}
THUMB = ((-8.0, 3.0, -0.2), (-5.4, 4.0, -2.6), (-2.7, 3.7, -4.45), (0.4, 3.3, -4.75))     # over to the other side
LEAN = np.radians(15)            # of the grip
HOLD = np.array((0.0265, -0.0115, -0.0185))      # where the middle knuckle's zero goes, in the pistol


WRIST = (62, 20)                 # degrees down, and out to the side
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


def hand():
    lifts = np.array((0.0, 0.0, 1.0))
    joints = {}
    for title, (line, aside, bends) in FINGERS.items():
        line = [np.array((*p, 0.1)) for p in line]
        turn, at, chain = np.eye(3), line[0], []
        for i in range(3):
            along = line[i + 1] - line[i]
            across = np.cross(along, lifts)
            if i == 0:
                turn = turn @ turning(lifts, np.radians(-aside))
            if title == "thumb":
                now, goal = turn @ along, np.array(THUMB[i + 1]) - at
                angle = np.arccos(np.clip(now @ goal / np.linalg.norm(now) / np.linalg.norm(goal), -1, 1))
                turn = turning(np.cross(now, goal), angle) @ turn
            else:
                turn = turn @ turning(across, -np.radians(bends[i]))
            chain.append((turn, at, line[i]))
            at = at + turn @ along
        joints[title] = (line, chain)

    def bend(point, normal):
        """Where a point of the open hand goes, blending over each joint."""
        best, off = None, 1.35
        for title, (line, chain) in joints.items():
            for i in range(3):
                a, b = line[i], line[i + 1]
                t = np.clip((point - a) @ (b - a) / ((b - a) @ (b - a)), -0.2 if i == 0 else 0, 1.6 if i == 2 else 1)
                d = np.linalg.norm((point - a - t * (b - a))[:2])
                if d < off:
                    best, off = title, d
        if best is None:
            return point, normal
        line, chain = joints[best]
        share, moves = [1.0], [(np.eye(3), np.zeros(3), np.zeros(3))]
        for i, move in enumerate(chain):
            along = line[i + 1] - line[i]
            reach = (point - line[i]) @ along / np.linalg.norm(along)
            wide = (1.6 if best == "thumb" else 1.0) if i == 0 else 0.45
            w = np.clip((reach + wide) / (2 * wide), 0, 1)
            w = w * w * (3 - 2 * w)
            share[-1:] = [share[-1] * (1 - w), share[-1] * w]
            moves.append(move)
        there = sum(w * (m[0] @ (point - m[2]) + m[1]) for w, m in zip(share, moves))
        turned = sum(w * (m[0] @ normal) for w, m in zip(share, moves))
        return there, turned / max(np.linalg.norm(turned), 1e-6)

    # Along the hand is forward and a little down, the thumb is up along the grip.
    pistol = np.array(((0, -np.sin(LEAN), -np.cos(LEAN)), (0, np.cos(LEAN), -np.sin(LEAN)), (1, 0, 0)))
    shapes, arm = {}, {}
    for _node, look, points, normals, uvs, index in Glb(MODELS / "airman.glb").parts(lambda p, w: p):
        if look not in ("airman_skin", "airman_suit"):
            continue
        out = Shape()
        out.add(points, normals, uvs, index, lambda t: min(p[0] for p in t) > (0.5 if look == "airman_skin" else 0.40))
        for i in range(len(out.points)):
            p, n = AXES @ (np.array(out.points[i]) - MIDDLE) * 100, AXES @ np.array(out.normals[i])
            if look == "airman_skin":
                p, n = bend(p, n)
            out.points[i], out.normals[i] = tuple(p / 100 @ pistol + HOLD), tuple(n @ pistol)
        if look == "airman_skin":
            shapes[look] = rounded(rounded(out))      # the airmen have their own sleeves
        # For the player's own eyes the wrist is bent, or the forearm would be in them.
        for i in range(len(out.points)):
            behind = -((np.array(out.points[i]) - HOLD) @ pistol.T)[0] * 100
            w = np.clip((behind - 6.5) / 6.0, 0, 1)
            turn = turning(np.array((0, 1.0, 0)), np.radians(WRIST[1]) * w) @ turning(np.array((1.0, 0, 0)), np.radians(WRIST[0]) * w)
            out.points[i] = tuple(turn @ (np.array(out.points[i]) - JOINT) + JOINT)
            out.normals[i] = tuple(turn @ np.array(out.normals[i]))
        arm[look] = rounded(rounded(out))
    write_glb(MODELS / "colt_hand.glb", shapes)
    write_glb(MODELS / "colt_arm.glb", arm)
    # Where the pistol goes when the crew's own arm holds it, for pistol.gd.
    print("in the airman: basis", (AXES.T @ pistol).round(5).tolist(), "origin", (MIDDLE - AXES.T @ pistol @ HOLD).round(5).tolist())


if __name__ == "__main__":
    if len(sys.argv) > 1:
        main(sys.argv[1])
    hand()

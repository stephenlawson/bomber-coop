"""Turns the Colt 1911 by Hung Do (Sketchfab, CC BY 4.0) into game files.

    python tools/prepare_pistol.py colt_1911.glb

The model is one mesh, so this takes it apart: slide, hammer, trigger and
magazine become files of their own and can move. It also makes the textures
smaller and turns gloss and shine into the roughness and metal the game uses.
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


if __name__ == "__main__":
    main(sys.argv[1])

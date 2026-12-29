"""Turns the B-17 turrets and bombsight made with ChatGPT into game files.

    python tools/prepare_b17_guns.py assets/incoming

Like prepare_props.py, it keeps the shapes and drops the textures. Forward is
+Z in these files, and scripts/b17_guns.gd turns them around.
"""
import math, sys
from pathlib import Path

from prepare_models import MODELS, Glb, Shape, write_glb


def wanted(title, node, look, corners):
    low, high = min(p[1] for p in corners), max(p[1] for p in corners)
    if title == "ball_turret":
        return node != "Suspension"        # it would come up through the cabin floor
    if title == "top_turret":
        # The column stands in the cockpit, and the gear ring was never outside.
        gears = look == "ink" and high < 0.90 and min(math.hypot(p[0], p[2]) for p in corners) > 0.55
        return node == "Crown" and low > 0.78 and not gears
    return True


def convert(path, ours):
    shapes = {}
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        shapes.setdefault("prop_" + look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), index,
                                                       lambda t: wanted(path.stem, node, look, t))
    write_glb(MODELS / f"prop_{ours}.glb", {k: s for k, s in shapes.items() if s.index})


if __name__ == "__main__":
    for title, ours in (("ball_turret", "b17_ball"), ("top_turret", "b17_top"), ("norden_bombsight", "bombsight")):
        convert(next(Path(sys.argv[1]).rglob(title + ".glb")), ours)

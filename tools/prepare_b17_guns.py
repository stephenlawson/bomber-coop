"""Turns the B-17 turrets, nose and tail made with ChatGPT into game files.

    python tools/prepare_b17_guns.py assets/incoming

Like prepare_props.py, it keeps the shapes and drops the textures. The turrets
come in an older version too, in B17-detailed, so the newest file is used.
"""
import math, sys
from pathlib import Path

from prepare_models import MODELS, Glb, Shape, write_glb

BARREL_ENDS = 1.32       # the tail's own barrels carry on from here


def wanted(title, node, look, corners):
    low, high = min(p[1] for p in corners), max(p[1] for p in corners)
    if title == "ball_turret":
        return node != "Suspension"        # it would come up through the cabin floor
    if title == "top_turret":
        # The column stands in the cockpit, and the gear ring was never outside.
        gears = look in ("ink", "black", "steel", "rim") and high < 0.90 and min(math.hypot(p[0], p[2]) for p in corners) > 0.55
        lid = node == "Crown" and low > 1.28 and all(math.hypot(p[0], p[2]) < 0.235 for p in corners)
        return node != "Column" and low > 0.78 and not gears and not lid      # the gunner looks out through the top
    if title == "B17-nose":
        return node != "Deck"              # the plane has a floor, cut to its own shape
    if title == "B17-tail" and node == "Armor":
        return False                       # it would stand outside; b17_tail_room.gd makes the plate
    if title == "B17-tail" and node == "Guns":
        x = [p[0] for p in corners]      # it has a second gunsight, which the game puts outside the window
        return max(p[2] for p in corners) < BARREL_ENDS and not (high > 0.875 and min(x) > -0.16 and max(x) < 0.16)
    return True


def convert(path, ours, guns=None):
    """guns: True for only the guns, which swing by themselves, and False for the rest."""
    shapes = {}
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        if guns is not None and guns != (node == "Guns"):
            continue
        shapes.setdefault("prop_" + look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), index,
                                                       lambda t: wanted(path.stem, node, look, t))
    write_glb(MODELS / f"prop_{ours}.glb", {k: s for k, s in shapes.items() if s.index})


if __name__ == "__main__":
    find = lambda title: next(Path(sys.argv[1]).rglob(title + ".glb"))
    convert(find("B17-nose"), "b17_nose")
    for title, ours in (("ball_turret", "b17_ball"), ("top_turret", "b17_top"), ("B17-tail", "b17_tail")):
        convert(find(title), ours, False)
        convert(find(title), ours + "_guns", True)

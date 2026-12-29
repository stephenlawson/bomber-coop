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
        if node == "Guns":                 # the bulge in the ball's side covers this part
            return not any(-0.68 < p[2] < -0.36 and math.hypot(abs(p[0]) - 0.388, p[1] - 0.65) > 0.070 for p in corners)
        return node not in ("Suspension", "Ball") and all(math.dist(p, (0, 0.65, 0)) < 0.63 for p in corners)
    if title == "top_turret":
        # The column would stand in the cockpit, and build_b17_turrets.py makes the dome.
        return node not in ("Column", "Crown") and low > 0.78
    if title == "B17-nose":
        # b17_nose.gd builds the floor, table, seats, oxygen and the arm of the yoke.
        # The switchboard has its own file, without its legs, and hangs on the wall.
        if node in ("Switchboard", "BombRelease"):
            return low > 0.52 and look not in ("copper", "rubber")
        return node not in ("Deck", "NavTable", "TableSupport", "Seat", "Oxygen", "ChinMount")
    if title == "B17-tail" and node == "Armor":
        return False                       # it would stand outside; b17_tail_room.gd makes the plate
    if title == "B17-tail" and node == "Guns":
        x = [p[0] for p in corners]      # it has a second gunsight, which the game puts outside the window
        return max(p[2] for p in corners) < BARREL_ENDS and not (high > 0.875 and min(x) > -0.16 and max(x) < 0.16)
    return True


def convert(path, ours, guns=None, only=None, but=()):
    """guns: True for only the guns, which swing by themselves, and False for the rest.
    only and but: names of parts to take or leave out."""
    shapes = {}
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        if guns is not None and guns != (node == "Guns"):
            continue
        if only and node not in only or node in but:
            continue
        shapes.setdefault("prop_" + look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), index,
                                                       lambda t: wanted(path.stem, node, look, t))
    write_glb(MODELS / f"prop_{ours}.glb", {k: s for k, s in shapes.items() if s.index})


if __name__ == "__main__":
    find = lambda title: next(Path(sys.argv[1]).rglob(title + ".glb"))
    panel = ("Switchboard", "BombRelease")
    convert(find("B17-nose"), "b17_nose", but=panel + ("DriftMeter",))
    convert(find("B17-nose"), "b17_nose_panel", only=panel)
    convert(find("B17-nose"), "b17_nose_drift", only=("DriftMeter",))
    for title, ours in (("ball_turret", "b17_ball"), ("top_turret", "b17_top"), ("B17-tail", "b17_tail")):
        convert(find(title), ours, False)
        convert(find(title), ours + "_guns", True)

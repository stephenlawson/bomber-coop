"""Turns the airfield and harbor models made with ChatGPT into game files.

    python tools/prepare_scenery.py assets/incoming

Keeps the shapes and drops the textures: scripts/scenery_kit.gd paints each
piece by its name, so a whole truck is drawn in one go.
"""
import sys
from pathlib import Path

from prepare_models import MODELS, Glb, Shape, write_glb

NAMES = ("fuel_truck", "jeep", "bomb_cart", "control_tower", "quonset_hut", "work_stand", "cargo_ship", "dock_crane")


def convert(path):
    shapes = {}
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        shapes.setdefault(look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), index)
    write_glb(MODELS / f"site_{path.stem}.glb", shapes)


if __name__ == "__main__":
    for title in NAMES:
        convert(next(Path(sys.argv[1]).rglob(title + ".glb")))

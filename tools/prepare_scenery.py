"""Turns the airfield and harbor models made with ChatGPT into game files.

    python tools/prepare_scenery.py assets/incoming [names]

Keeps the shapes and drops the textures: scripts/scenery_kit.gd paints each
piece by its name, so a whole truck is drawn in one go.
"""
import math
import sys
from pathlib import Path

from prepare_models import MODELS, Glb, Shape, write_glb

# The jeep and the trucks are not here: tools/build_vehicles.py makes better ones.
NAMES = ("bomb_cart", "control_tower", "quonset_hut", "work_stand", "cargo_ship", "dock_crane",
         "power_cart", "bomb_stack", "aa_gun", "searchlight",
         "boxcar", "coal_wagon", "tank_wagon", "locomotive", "fuel_tank", "water_tower", "hangar", "gun_director", "rangefinder")

# Parts that move get a file of their own: where the hinge is, and by how many
# degrees the part was modeled raised. The game wants it level.
MOVING = {
    "aa_gun": {"Upper": ("turn", (0, 0.82, 0), 0.0), "WheelControl": ("turn", (0, 0.82, 0), 0.0), "Barrel": ("barrel", (0, 1.60, 0), 26.4)},
    "searchlight": {"Yoke": ("yoke", (0, 0.84, 0), 0.0), "Crank": ("yoke", (0, 0.84, 0), 0.0), "Drum": ("drum", (0, 1.96, 0), 14.3)},
    "gun_director": {"Azimuth": ("turn", (0, 1.15, 0), 0.0), "Control": ("turn", (0, 1.15, 0), 0.0), "Optics": ("scope", (0, 1.86, 0), 0.0)},
    "rangefinder": {"Azimuth": ("turn", (0, 1.15, 0), 0.0), "Control": ("turn", (0, 1.15, 0), 0.0), "Rangefinder": ("tube", (0, 1.55, 0), 0.0)},
}


def convert(path):
    files = {}
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        moving = [m for start, m in MOVING.get(path.stem, {}).items() if node.startswith(start)]
        piece, hinge, raised = moving[0] if moving else ("", (0, 0, 0), 0.0)
        c, s = math.cos(math.radians(raised)), math.sin(math.radians(raised))
        level = lambda p: (p[0], p[1] * c + p[2] * s, p[2] * c - p[1] * s)
        points = [level([p[k] - hinge[k] for k in range(3)]) for p in points]
        normals = [level(n) for n in normals]
        files.setdefault(piece, {}).setdefault(look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), index)
    for piece, shapes in files.items():
        write_glb(MODELS / f"site_{path.stem}{'_' + piece if piece else ''}.glb", shapes)


if __name__ == "__main__":
    for title in sys.argv[2:] or NAMES:
        convert(next(Path(sys.argv[1]).rglob(title + ".glb")))

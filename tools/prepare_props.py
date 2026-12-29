"""Turns the equipment made with ChatGPT into game files.

    python tools/prepare_props.py assets/incoming [names]

Keeps the shapes and drops the textures: the game paints each piece with its
own worn metal, canvas and leather, so everything on board matches.
"""
import sys
from pathlib import Path

from prepare_models import MODELS, Glb, Shape, write_glb

# How far the top gunner's seat and footrest go up, so his head is in the dome.
CHAIR_LIFT = 0.60


# Models whose parts move: which file each part goes to, and its hinge.
PARTS = {
    "b17_main_gear": {"Leg": ("b17_gear_leg", (0, 0, 0)), "Wheel": ("b17_gear_leg", (0, 0, 0)),
                      "Brace_Tube": ("b17_gear_tube", (0, 0.05, 1.0)), "Brace_Rod": ("b17_gear_rod", (0, -0.93, -0.52))},
    "b17_bomb_bay_doors": {"Door_L": ("b17_bay_door_left", (-0.87, -0.91, 0)), "Door_R": ("b17_bay_door_right", (0.87, -0.91, 0))},
    "first_aid_kit": {"Pouch": ("first_aid_pouch", (0, 0, 0)), "Packet": ("first_aid_pouch", (0, 0, 0)),
                      "Flap": ("first_aid_flap", (0, 0.10, 0.09)), "Bandage": ("first_aid_bandage", (-0.05, 0.04, 0.05))},
}


def pieces(name, node, y):
    """Which game file a triangle belongs to. Moving parts get their own."""
    if name == "top_gunner_chair":
        return "chair_seat" if y > 0.5 else "chair_base"
    if name == "waist_gun":
        return {"Display": "waist_gun_top", "Mount": "waist_gun_yoke", "Belt": "waist_gun_belt"}.get(node, "waist_gun_post")
    if name == "tail_gunner_station":
        # The tail is too shallow for its legs, so the seat hangs from the hull.
        return "tail_seat" if y > 0.36 and not node.startswith("Sight") else None
    return name


MIDDLE = 0.3        # height of the middle of the B-17's round belly


def split_outside(points, normals, index):
    """The bay doors are one color. Outside they need the paint of the belly."""
    out, inside = [], []
    for k in range(0, len(index), 3):
        three = index[k:k + 3]
        outward = sum(normals[i][0] * points[i][0] + normals[i][1] * (points[i][1] - MIDDLE) for i in three)
        far = sum((points[i][0] ** 2 + (points[i][1] - MIDDLE) ** 2) ** 0.5 for i in three)
        (out if outward > 0.6 * far else inside).extend(three)
    return out, inside


def convert(path):
    name, files = path.stem, {}
    lift = CHAIR_LIFT if name == "top_gunner_chair" else 0.0
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        split = {}
        for t in range(0, len(index), 3):
            three = index[t:t + 3]
            piece = PARTS[name][node][0] if name in PARTS else pieces(name, node, max(points[k][1] for k in three))
            if piece is None or piece == "tail_seat" and min(points[k][1] for k in three) < 0.27:
                continue
            split.setdefault(piece, []).extend(three)
            if node == "Display" and min(points[k][2] for k in three) > 0.262:
                split.setdefault("gun_barrel", []).extend(three)      # the turrets use the same barrel
        hx, hy, hz = PARTS[name][node][1] if name in PARTS else (0, 0, 0)
        points = [(x - hx, y - hy + (lift if y > 0.22 else 0.0), z - hz) for x, y, z in points]
        if name == "b17_bomb_bay_doors":
            piece, part = split.popitem()
            out, part = split_outside([(x + hx, y + hy, z) for x, y, z in points], normals, part)
            files.setdefault(piece, {}).setdefault("prop_belly", Shape()).add(points, normals, [(0.0, 0.0)] * len(points), out)
            split[piece] = part
        for piece, part in split.items():
            files.setdefault(piece, {}).setdefault("prop_" + look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), part)
    for piece, shapes in files.items():
        write_glb(MODELS / f"prop_{piece}.glb", shapes)


if __name__ == "__main__":
    wanted = ["top_gunner_chair", "engineer_panel", "radar_station", "radio_station", "oxygen_bottle",
              "waist_gun", "radio_desk",
              "bomb_500lb", "crew_bunk", "navigator_table", "side_gunner_seat", "tail_gunner_station",
              "b17_main_gear", "b17_tail_wheel", "b17_bomb_rack", "b17_bomb_bay_doors", "first_aid_kit"]
    for title in sys.argv[2:] or wanted:
        convert(next(Path(sys.argv[1]).rglob(title + ".glb")))

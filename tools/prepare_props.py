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
    "first_aid_kit": {"Pouch": ("first_aid_pouch", (0, 0, 0)), "Packet": ("first_aid_pouch", (0, 0, 0)),
                      "Flap": ("first_aid_flap", (0, 0.10, 0.09)), "Bandage": ("first_aid_bandage", (-0.05, 0.04, 0.05))},
}


def pieces(name, node, y):
    """Which game file a triangle belongs to. Moving parts get their own."""
    if name == "gunner_sight":
        return "sight_head" if node == "Sight" else None        # it hangs from the roof here
    if name == "top_gunner_chair":
        return "chair_seat" if y > 0.5 else "chair_base"
    if name == "waist_gun":
        return {"Display": "waist_gun_top", "Mount": "waist_gun_yoke", "Belt": "waist_gun_belt"}.get(node, "waist_gun_post")
    if name == "tail_gunner_station":
        # The tail is too shallow for its legs, so the seat hangs from the hull.
        return "tail_sight" if node.startswith("Sight") else ("tail_seat" if y > 0.36 else None)
    return name


def in_the_way(corners, look):
    """A lens that blocks the view through the glass, and loose rings below."""
    lens = all(abs(x) < 0.062 and 0.297 < y < 0.424 for x, y, z in corners)
    mount = all(abs(x) < 0.040 and 0.262 < y < 0.424 for x, y, z in corners)
    rings = look == "rim" and all(abs(x) < 0.13 and y < 0.132 for x, y, z in corners)
    return lens or mount or rings


def convert(path):
    name, files = path.stem, {}
    lift = CHAIR_LIFT if name == "top_gunner_chair" else 0.0
    for node, look, points, normals, uvs, index in Glb(path).parts(lambda p, w: p):
        if name == "gunner_sight" and look == "glass":
            continue        # the game draws the glass, with its glowing ring
        split = {}
        for t in range(0, len(index), 3):
            three = index[t:t + 3]
            if node == "Sight" and in_the_way([points[k] for k in three], look):
                continue
            piece = PARTS[name][node][0] if name in PARTS else pieces(name, node, max(points[k][1] for k in three))
            if piece is None or piece == "tail_seat" and min(points[k][1] for k in three) < 0.27:
                continue
            split.setdefault(piece, []).extend(three)
            if node == "Display" and min(points[k][2] for k in three) > 0.262:
                split.setdefault("gun_barrel", []).extend(three)      # the turrets use the same barrel
        hx, hy, hz = PARTS[name][node][1] if name in PARTS else (0, 0, 0)
        points = [(x - hx, y - hy + (lift if y > 0.22 else 0.0), z - hz) for x, y, z in points]
        for piece, part in split.items():
            files.setdefault(piece, {}).setdefault("prop_" + look, Shape()).add(points, normals, [(0.0, 0.0)] * len(points), part)
    for piece, shapes in files.items():
        write_glb(MODELS / f"prop_{piece}.glb", shapes)


if __name__ == "__main__":
    wanted = ["gunner_sight", "top_gunner_chair", "engineer_panel", "radar_station", "radio_station", "oxygen_bottle",
              "waist_gun", "radio_desk",
              "bomb_500lb", "crew_bunk", "navigator_table", "side_gunner_seat", "tail_gunner_station",
              "b17_main_gear", "b17_tail_wheel", "b17_bomb_rack", "first_aid_kit"]
    for title in sys.argv[2:] or wanted:
        convert(next(Path(sys.argv[1]).rglob(title + ".glb")))

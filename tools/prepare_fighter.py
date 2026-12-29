"""Builds the enemy fighter from the downloaded Zero.

    python tools/prepare_fighter.py <folder with the .glb download>

The model stands on its wheels. This levels it, turns the nose towards -Z, and
leaves out the landing gear and the propeller blades (the game draws the
spinning propeller itself).
"""
import math, sys
from pathlib import Path
from PIL import Image
from prepare_b29 import add, pieces
from prepare_models import MODELS, TEXTURES, Glb, weld, write_glb

SOURCE = "mitsubishi_a6m5_zero__61-120.glb"
LEAN = math.radians(8.2)        # how far the nose points up when parked
CENTER = (0.0, 1.70, 1.0)       # becomes 0, 0, 0
HUB = (2.03, 4.05)              # height and depth of the propeller, as parked


def level(p, w):
    x, y, z = -(p[0] - CENTER[0] * w), p[1] - CENTER[1] * w, -(p[2] - CENTER[2] * w)
    return (x, y * math.cos(LEAN) + z * math.sin(LEAN), z * math.cos(LEAN) - y * math.sin(LEAN))


def wanted(low, high):
    """low and high are corners of a small part, as parked."""
    if low[2] > 3.6 and max(abs(low[0]), abs(high[0]), abs(low[1] - HUB[0]), abs(high[1] - HUB[0])) > 0.55:
        return False            # propeller blades
    if high[1] < 1.02 and low[2] > 0.5 or low[1] < 0.95 and low[2] > 1.4:
        return False            # wheels, legs and doors
    return not (high[1] < 0.75 and high[2] < -3.0)    # tail wheel


def main():
    glb = Glb(Path(sys.argv[1]) / SOURCE)
    parked, shapes, left_out = pieces(glb, lambda p, w: p), {}, 0
    names = [m["name"] for m in glb.j["materials"]]
    palettes = [n for n in names if n.startswith("Palette") and n[-1] != "2"]
    for p in parked:
        if p.material not in ("zero_paint_top", "zero_paint_side", "zero_paint_bottom") and not wanted(p.low, p.high):
            left_out += 1
            continue
        corners = [(level(a, 1.0), level(n, 0.0), uv) for a, n, uv in p.corners]
        if p.material in palettes:
            # All the small color stripes go into one picture, under each other.
            row = (palettes.index(p.material) + 0.5) / len(palettes)
            corners = [(a, n, (uv[0], row)) for a, n, uv in corners]
            name = "zero_parts"
        else:
            name = "zero_glass" if p.material.startswith("Palette") else p.material.replace("_paint", "")
        add(shapes, name, [corners[k:k + 3] for k in range(0, len(corners), 3)])
    print("left out", left_out, "parts")
    write_glb(MODELS / "zero.glb", {name: weld(s) for name, s in shapes.items()})
    for key, slot in (("color", "baseColorTexture"), ("rough", "metallicRoughnessTexture")):
        sheet = Image.new("RGB", (1024, 32 * len(palettes)))
        for i, n in enumerate(palettes):
            info = glb.j["materials"][names.index(n)]["pbrMetallicRoughness"][slot]
            sheet.paste(glb.image(info["index"]).convert("RGB").resize((1024, 32), Image.NEAREST), (0, 32 * i))
        sheet.save(TEXTURES / f"zero_parts_{key}.png")
    for m in glb.j["materials"]:
        if m["name"].startswith("zero_"):
            name = m["name"].replace("_paint", "")
            glb.image(m["pbrMetallicRoughness"]["baseColorTexture"]["index"]).convert("RGB").save(TEXTURES / f"{name}_color.png")
            glb.image(m["normalTexture"]["index"]).convert("RGB").save(TEXTURES / f"{name}_normal.jpg", quality=92)


if __name__ == "__main__":
    main()

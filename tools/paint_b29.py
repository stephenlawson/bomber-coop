"""Takes the scalloped black off the B-29's belly, engines and wings.

    python tools/paint_b29.py

The downloaded model is painted as a night bomber, with black arches along its
sides that look like something dark poking through. Most B-29s were bare metal all
over. Run it after prepare_b29.py. Running it twice changes nothing.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

TEXTURES = Path(__file__).resolve().parent.parent / "assets" / "textures"
BLACK = 60         # darker than this is black paint


def load(name):
    return Image.open(TEXTURES / name).convert("RGB")


def black(color, start):
    """The black area that the point at start belongs to. The rubber edges of the
    fin are black as well, and stay."""
    dark = color.convert("L").point(lambda v: 255 if v < BLACK else 0)
    if dark.getpixel(start) == 0:
        return None
    ImageDraw.floodfill(dark, start, 128)
    area = dark.point(lambda v: 255 if v == 128 else 0)
    return area.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))


def metal_from(image, box):
    """The bare metal inside box, mirrored over and over until it fills a picture."""
    piece = image.crop(box)
    wide, high = piece.size
    out = Image.new("RGB", image.size)
    for i in range(image.width // wide + 1):
        for k in range(image.height // high + 1):
            part = piece.transpose(Image.FLIP_LEFT_RIGHT) if i % 2 else piece
            out.paste(part.transpose(Image.FLIP_TOP_BOTTOM) if k % 2 else part, (i * wide, k * high))
    return out


def strip(name, box):
    color, rough = load(f"{name}_color.png"), load(f"{name}_rough.jpg")
    area = black(color, (color.width // 2, color.height - 40))
    if area is None:
        print(name, "is bare already")
        return
    color.paste(metal_from(color, box), mask=area)
    color.save(TEXTURES / f"{name}_color.png")
    rough = rough.resize(color.size)
    rough.paste(metal_from(rough, box), mask=area)
    rough.save(TEXTURES / f"{name}_rough.jpg", quality=92)
    print(name, "stripped")


def main():
    strip("b29_side", (60, 10, 1100, 260))
    strip("b29_nac_side", (900, 10, 2020, 90))
    # Above and below are laid out alike, down to the yellow wing tips.
    # Only the tailplane's rubber edges reach too far in, and would show on the belly.
    for ending, kind in ((".png", "color"), (".jpg", "rough")):
        under = load(f"b29_top_{kind}{ending}")
        wide, high = under.size
        left, right, up, down = round(wide * 0.462), round(wide * 0.538), round(high * 0.13), round(high * 0.21)
        under.paste(under.crop((left, up + round(high * 0.10), right, down + round(high * 0.10))), (left, up))
        under.save(TEXTURES / f"b29_bottom_{kind}{ending}", quality=92)
    top = load("b29_nac_top_color.png")
    top.save(TEXTURES / "b29_nac_bottom_color.png")
    Image.new("RGB", (64, 64), (255, 66, 228)).save(TEXTURES / "b29_nac_bottom_rough.jpg", quality=95)
    # Stripe 15 of the small parts' colors is the wheel doors and a band round each engine.
    for kind, metal in (("color", (176, 178, 181)), ("rough", (255, 70, 235))):
        parts = load(f"b29_parts_{kind}.png")
        wide = parts.width // 32
        parts.paste(metal, (15 * wide, 0, 16 * wide, parts.height))
        parts.save(TEXTURES / f"b29_parts_{kind}.png")


main()

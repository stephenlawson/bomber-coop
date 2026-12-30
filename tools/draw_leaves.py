"""Draws the sprays of leaves that the trees and bushes are made of.

    python tools/draw_leaves.py

Makes assets/textures/leaves.png: two sprays side by side, one with big glossy
leaves and one with many small ones. Red is how light a leaf is, green how
yellow, blue its veins, and alpha cuts it out. shaders/leaves.gdshader does the
coloring. Needs Pillow.
"""
import math
import pathlib
import random

from PIL import Image, ImageDraw

SIZE = 512          # one spray
MORE = 4            # drawn larger, then shrunk
OUT = pathlib.Path(__file__).parent.parent / "assets/textures/leaves.png"


def leaf(draw, x, y, turn, long, wide, light, warm):
    """One leaf with a point, a midrib and a lighter and a darker half."""
    def at(t, side):
        w = wide * math.sin(math.pi * min(1.0, t ** 0.75)) * (1.0 - 0.25 * t) * side
        bend = math.sin(t * 2.0) * long * 0.06
        return (x + math.cos(turn) * t * long - math.sin(turn) * (w + bend), y + math.sin(turn) * t * long + math.cos(turn) * (w + bend))
    steps = [i / 12 for i in range(13)]
    middle = [at(t, 0) for t in steps]
    for side, tone in ((1, 1.0), (-1, 0.80)):
        edge = [at(t, side) for t in steps]
        draw.polygon(middle + edge[::-1], fill=(int(light * tone), int(warm), 40, 255))
        for i in (3, 5, 7, 9):
            draw.line([middle[i], tuple(a * 0.72 + b * 0.28 for a, b in zip(edge[min(12, i + 2)], middle[i]))], fill=(int(light * tone * 1.12), int(warm), 150, 255), width=MORE)
    draw.line(middle, fill=(min(255, int(light * 1.25)), int(warm), 255, 255), width=MORE * 2)


def spray(seed, twigs, leaves, long, wide):
    rng = random.Random(seed)
    full = SIZE * MORE
    picture = Image.new("RGBA", (full, full), (90, 90, 0, 0))
    draw = ImageDraw.Draw(picture)
    todo = []
    for i in range(twigs):
        turn = i * math.tau / twigs + rng.uniform(-0.25, 0.25)
        far = full * rng.uniform(0.27, 0.40)
        end = (full / 2 + math.cos(turn) * far, full / 2 + math.sin(turn) * far)
        draw.line([(full / 2, full / 2), end], fill=(60, 200, 0, 255), width=MORE * 3)
        for n in range(leaves):
            t = (n + 0.6) / leaves
            side = 1 if n % 2 else -1
            size = rng.uniform(0.75, 1.15) * (1.0 - 0.25 * t)
            todo.append((1.0 - t + rng.uniform(-0.2, 0.2), full / 2 + math.cos(turn) * far * t, full / 2 + math.sin(turn) * far * t,
                         turn + side * rng.uniform(0.45, 1.05) * (1.0 - 0.6 * t), full * long * size, full * wide * size))
    todo.sort(key=lambda one: one[0], reverse=True)
    # The ones underneath are darker. That is what gives the spray its depth.
    for i, one in enumerate(todo):
        leaf(draw, *one[1:], 95 + 110 * i / len(todo) + rng.uniform(-22, 22), rng.uniform(40, 200))
    picture = picture.resize((SIZE, SIZE), Image.LANCZOS)
    # Leaf color runs on under the cut edge, so that far away no dark rim shows.
    flat = Image.composite(picture.convert("RGB"), Image.new("RGB", picture.size, (130, 110, 40)), picture.getchannel("A"))
    flat.putalpha(picture.getchannel("A"))
    return flat


def main():
    out = Image.new("RGBA", (SIZE * 2, SIZE))
    out.paste(spray(3, 11, 7, 0.185, 0.046), (0, 0))
    out.paste(spray(8, 16, 10, 0.115, 0.030), (SIZE, 0))
    out.save(OUT, optimize=True)
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()

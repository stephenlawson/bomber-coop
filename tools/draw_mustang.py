"""Draws the markings of our escort fighter.

    python tools/draw_mustang.py

Makes assets/textures/mustang_marks.png for shaders/mustang.gdshader. The upper
half is the star with its bars, the lower half the number on the body (left) and
the serial number on the fin (right). Needs Pillow.
"""
import math
import pathlib

from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).parent.parent / "assets/textures/mustang_marks.png"
WIDE, HIGH, MORE = 1024, 1024, 3
BLUE, WHITE, BLACK = (13, 21, 45), (214, 214, 208), (16, 16, 17)
# Painted with a square brush: each digit is one or two strokes on a 2 by 4 grid.
DIGITS = {
    "0": [[(0, 0), (2, 0), (2, 4), (0, 4), (0, 0)]], "1": [[(1, 0), (1, 4)]], "2": [[(0, 0), (2, 0), (2, 2), (0, 2), (0, 4), (2, 4)]],
    "3": [[(0, 0), (2, 0), (2, 4), (0, 4)], [(0.5, 2), (2, 2)]], "4": [[(0, 0), (0, 2), (2, 2)], [(2, 0), (2, 4)]],
    "5": [[(2, 0), (0, 0), (0, 2), (2, 2), (2, 4), (0, 4)]], "6": [[(2, 0), (0, 0), (0, 4), (2, 4), (2, 2), (0, 2)]],
    "7": [[(0, 0), (2, 0), (2, 1), (1, 4)]], "8": [[(0, 0), (2, 0), (2, 4), (0, 4), (0, 0)], [(0, 2), (2, 2)]],
    "9": [[(2, 2), (0, 2), (0, 0), (2, 0), (2, 4), (0, 4)]],
}


def write(draw, text, box, thick):
    x0, y0, x1, y1 = box
    step = (x1 - x0) / len(text)
    unit_x, unit_y = step * 0.62 / 2, (y1 - y0) / 4
    for i, digit in enumerate(text):
        for stroke in DIGITS[digit]:
            line = [(x0 + step * (i + 0.19) + a * unit_x, y0 + b * unit_y) for a, b in stroke]
            draw.line(line, fill=BLACK + (255,), width=thick)
            for x, y in line:
                draw.rectangle([x - thick / 2, y - thick / 2, x + thick / 2, y + thick / 2], fill=BLACK + (255,))


def main():
    big = Image.new("RGBA", (WIDE * MORE, HIGH * MORE), BLUE + (0,))
    draw = ImageDraw.Draw(big)
    unit = WIDE * MORE / 2                  # the disc is 0.92 of this across
    mx, my = unit, unit * 0.5
    def bar(far, up, color):
        draw.rectangle([mx - unit * far, my - unit * (up + 0.02), mx + unit * far, my + unit * (up - 0.02)], fill=color + (255,))
    bar(0.92, 0.155, BLUE)
    bar(0.865, 0.10, WHITE)
    r = unit * 0.46
    draw.ellipse([mx - r, my - r, mx + r, my + r], fill=BLUE + (255,))
    points = []
    for i in range(10):
        r = unit * 0.42 * (1.0 if i % 2 == 0 else 0.382)
        points.append((mx + math.sin(i * math.pi / 5) * r, my - math.cos(i * math.pi / 5) * r))
    draw.polygon(points, fill=WHITE + (255,))
    write(draw, "158", (30 * MORE, 600 * MORE, 490 * MORE, 940 * MORE), 46 * MORE)
    write(draw, "472587", (532 * MORE, 690 * MORE, 1000 * MORE, 850 * MORE), 17 * MORE)
    small = big.resize((WIDE, HIGH), Image.LANCZOS)
    small.save(OUT, optimize=True)
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()

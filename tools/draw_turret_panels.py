"""Draws the panels, dials and labels inside the B-17's ball and top turrets.

    python tools/draw_turret_panels.py

One picture holds them all. scripts/turret_kit.gd knows where each one is.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).parent.parent / "assets/textures/turret_panels.png"
MORE = 2                                      # drawn larger, then made smaller
WHITE, INK = (222, 220, 205), (17, 19, 18)
im = Image.new("RGB", (1024 * MORE, 1024 * MORE), INK)
d = ImageDraw.Draw(im)


def font(size):
    for name in ("arialbd.ttf", "DejaVuSans-Bold.ttf", "Arial Bold.ttf"):
        try:
            return ImageFont.truetype(name, int(size * MORE))
        except OSError:
            pass
    return ImageFont.load_default(int(size * MORE))


def box(x, y, w, h, fill, edge=None, wide=2, corner=0):
    d.rounded_rectangle([x * MORE, y * MORE, (x + w) * MORE - 1, (y + h) * MORE - 1], corner * MORE, fill, edge, wide * MORE)


def text(x, y, words, size, fill=WHITE):
    d.text((x * MORE, y * MORE), words, fill=fill, font=font(size), anchor="mm")


def disc(x, y, r, fill, edge=None, wide=2):
    d.ellipse([(x - r) * MORE, (y - r) * MORE, (x + r) * MORE, (y + r) * MORE], fill, edge, int(wide * MORE))


def line(x1, y1, x2, y2, fill=WHITE, wide=2):
    d.line([x1 * MORE, y1 * MORE, x2 * MORE, y2 * MORE], fill, int(wide * MORE))


def screws(x, y, w, h, off=16, r=7):
    for sx in (x + off, x + w - off):
        for sy in (y + off, y + h - off):
            disc(sx, sy, r, (120, 122, 118), (40, 42, 40), 1)
            line(sx - r * 0.6, sy - r * 0.5, sx + r * 0.6, sy + r * 0.5, (45, 46, 44), 1.5)


def dial(x, y, r, first, last, step, marks, title, at, red=None):
    disc(x, y, r, (12, 13, 13), (92, 94, 90), r * 0.07)
    if red:
        a, b = (135 + 270 * (v - first) / (last - first) for v in red)
        q = r * 0.86
        d.arc([(x - q) * MORE, (y - q) * MORE, (x + q) * MORE, (y + q) * MORE], a, b, (150, 32, 24), int(r * 0.09 * MORE))
    count = round((last - first) / step)
    for i in range(count + 1):
        a = math.radians(135 + 270 * i / count)
        big = i % marks == 0
        c, s = math.cos(a), math.sin(a)
        line(x + c * r * 0.87, y + s * r * 0.87, x + c * r * (0.68 if big else 0.77), y + s * r * (0.68 if big else 0.77), WHITE, r * (0.035 if big else 0.018))
        if big:
            text(x + c * r * 0.52, y + s * r * 0.52, f"{first + i * step:g}", r * 0.19)
    text(x, y + r * 0.66, title, r * 0.14)
    a = math.radians(135 + 270 * (at - first) / (last - first))
    line(x - math.cos(a) * r * 0.18, y - math.sin(a) * r * 0.18, x + math.cos(a) * r * 0.72, y + math.sin(a) * r * 0.72, (236, 232, 205), r * 0.045)
    disc(x, y, r * 0.09, (60, 61, 58))


# The ball gunner's switch box: 512 x 416 at 0, 0.
box(0, 0, 512, 416, (20, 23, 22))
box(8, 8, 496, 400, (22, 25, 24), (52, 55, 52), 2, 10)
screws(0, 0, 512, 416, 24, 9)
for x, top, name in ((96, "ON", "MAIN"), (256, "ON", "GUNS"), (416, "ON", "SUIT")):
    text(x, 138, top, 20)
    text(x, 280, "OFF", 20)
    text(x, 316, name, 26)
    text(x, 342, "SWITCH", 17)
text(176, 60, "SIGHT", 28)
text(336, 60, "POWER UNIT", 28)
line(40, 100, 472, 100, (110, 110, 102), 1.5)
text(256, 378, "TURRET  24 V.  D.C.", 18, (170, 168, 155))

# Oxygen: 256 x 416 at 512, 0.
box(512, 0, 256, 416, (84, 88, 84))
screws(512, 0, 256, 416, 16, 6)
box(560, 14, 160, 34, (18, 19, 19), (150, 150, 142), 1)
text(640, 31, "OXYGEN", 26)
dial(640, 136, 80, 0, 500, 25, 4, "LBS. SQ. IN.", 385, (0, 100))
text(640, 236, "SUPPLY", 15, (225, 222, 208))
disc(640, 318, 74, (12, 13, 13), (150, 150, 142), 5)
text(640, 282, "FLOW", 17)
d.pieslice([600 * MORE, 292 * MORE, 680 * MORE, 348 * MORE], 200, 340, (225, 222, 208))
box(604, 318, 72, 14, (225, 222, 208), None, 0, 6)
text(640, 358, "INDICATOR", 15)

# A small dial: 256 x 256 at 768, 0.
box(768, 0, 256, 256, INK)
dial(896, 128, 122, 0, 90, 5, 3, "DEGREES", 32)

# A maker's plate: 256 x 160 at 768, 256.
box(768, 256, 256, 160, (128, 130, 124), (40, 41, 39), 2, 8)
box(778, 266, 236, 30, (24, 26, 25))
text(896, 281, "TURRET, LOWER", 20)
for i, words in enumerate(("TYPE     A-2", "SERIAL   2 1 4 7", "ORDER   42 - 8371")):
    text(896, 318 + i * 30, words, 17, (24, 25, 24))
    line(786, 332 + i * 30, 1006, 332 + i * 30, (70, 72, 68), 1)

# The cushion: 512 x 256 at 0, 416.
box(0, 416, 512, 256, (62, 42, 31))
for y in range(416, 672, 4):
    line(0, y, 512, y, (56, 37, 27), 1)
for x in range(0, 512, 4):
    line(x, 416, x, 672, (68, 46, 34), 0.5)
text(256, 510, "TYPE  B - 11", 34, (128, 112, 78))
text(256, 560, "SEAT  BOTTOM", 34, (128, 112, 78))

# The front of a sight: 256 x 256 at 512, 416.
box(512, 416, 256, 256, (18, 20, 19))
screws(512, 416, 256, 256, 18, 7)
text(640, 505, "ON", 13)
text(640, 586, "OFF", 13)
box(588, 622, 104, 30, (128, 130, 124), (40, 41, 39), 1)
text(640, 631, "SIGHT, COMPUTING", 9, (24, 25, 24))
text(640, 643, "TYPE  K-4", 9, (24, 25, 24))

# Fuses and breakers for the top turret: 256 x 256 at 768, 416.
box(768, 416, 256, 256, (20, 22, 21), (70, 73, 69), 3)
screws(768, 416, 256, 256, 14, 6)
for row in range(4):
    for column in range(5):
        x, y = 808 + column * 44, 458 + row * 54
        disc(x, y, 12, (42, 44, 42), (150, 150, 140), 2)
        disc(x, y, 5, (206, 200, 180) if (row * 5 + column) % 4 else (150, 60, 40))
        text(x, y + 24, ("5", "10", "15", "20", "30")[(row + column) % 5], 12)

# Stenciled notes: 512 x 96 at 0, 672, and 512 x 96 at 512, 672.
box(0, 672, 512, 96, (24, 29, 24))
text(256, 705, "KEEP HANDS CLEAR", 34)
text(256, 742, "TURRET MOVES WHEN POWER IS ON", 22)
box(512, 672, 512, 96, (24, 29, 24))
text(768, 705, "STOW GUNS AFT  -  LEVEL", 30)
text(768, 742, "BEFORE LEAVING TURRET", 24)

im = im.resize((1024, 1024), Image.LANCZOS)
# Used for years: worn a little, never quite even.
wear = Image.effect_noise((256, 256), 34).resize((1024, 1024), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3))
im = Image.composite(im, Image.blend(im, Image.new("RGB", im.size, (70, 66, 56)), 0.22), wear.point(lambda v: 255 if v < 128 else max(0, 255 - (v - 128) * 9)))
im.save(OUT)
print(OUT, OUT.stat().st_size)

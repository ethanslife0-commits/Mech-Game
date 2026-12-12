"""Draws the top-down (3/4 view) props for the shop map: trash, tires, junk, cobwebs,
the workbench, dumpster, bay doors, office furniture, Reggie's lawn chair and Rob's car.
Each prop is saved to assets/props/<name>.png with its ground contact at the bottom center.

Run: python tools/make_props.py
"""
import math
import random

from PIL import Image

from artkit import Canvas, ROOT, INK, rgba, dark, light, mix, chaikin

OUT = ROOT / "assets" / "props"
SS = 4
OL = 2.2


def C(w, h):
    return Canvas(w, h, SS, ol=OL)


def save(c, name):
    c.save(OUT / f"{name}.png", crop=True)


# ------------------------------------------------------------------ trash
BAG_COLORS = {"black": (52, 56, 64), "green": (64, 104, 70), "blue": (70, 96, 140)}


def trash_bag(name, color, seed):
    rnd = random.Random(seed)
    c = C(40, 40)
    base = rgba(color)
    pts = [(8, 34), (5, 26), (8, 17), (14, 12), (17, 8), (20, 10), (23, 8), (26, 12), (32, 17), (35, 26), (32, 34)]
    pts = [(x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1)) for x, y in pts]
    c.poly(pts, base, smooth=2)

    def m(l):
        l.poly(pts, (255, 255, 255), outline=False, smooth=2)

    def sh(l):
        l.ell((14, 22, 42, 44), dark(base, 0.35), outline=False)

    def hl(l):
        l.ell((10, 15, 17, 24), light(base, 0.45), outline=False)

    c.shaded(m, sh, hl)
    c.line([(17, 15), (20, 20), (24, 15)], dark(base, 0.5), w=1.2)
    c.line([(18, 9), (20, 5), (22, 9)], INK, w=1.8)   # tie
    save(c, name)


def boxes():
    c = C(46, 44)
    card = (196, 150, 98)
    for (x, y, w, h, top) in [(4, 18, 22, 20, 8), (20, 22, 22, 16, 7), (10, 6, 18, 14, 6)]:
        c.rect((x, y + top, x + w, y + h + top), dark(card, 0.18), r=1)
        c.poly([(x, y + top), (x + 3, y), (x + w + 3, y), (x + w, y + top)], card)
        c.line([(x + w / 2 + 1.5, y), (x + w / 2, y + top)], dark(card, 0.35), w=1.4)
    save(c, "boxes")


def tire_flat(c, cx, cy, rx=12, ry=7, side=6):
    rub = (40, 40, 46)
    c.rect((cx - rx, cy, cx + rx, cy + side), dark(rub, 0.1), r=0, outline=False)
    c.ell((cx - rx, cy - ry + side, cx + rx, cy + ry + side), rub)
    c.rect((cx - rx, cy, cx + rx, cy + side), rub, outline=False)
    c.line([(cx - rx, cy), (cx - rx, cy + side)], INK)
    c.line([(cx + rx, cy), (cx + rx, cy + side)], INK)
    c.ell((cx - rx, cy - ry, cx + rx, cy + ry), (58, 58, 66))
    c.ell((cx - rx * .5, cy - ry * .5, cx + rx * .5, cy + ry * .5), (24, 22, 26), w=1.4)
    c.arc((cx - rx * .85, cy - ry * .8, cx + rx * .85, cy + ry * .8), 200, 300, (96, 96, 106), w=1.3)


def tire_old():
    c = C(34, 30)
    tire_flat(c, 17, 12)
    save(c, "tire_old")


def tire_lean():
    """A tire standing on its edge."""
    c = C(30, 34)
    c.ell((5, 3, 25, 31), (40, 40, 46))
    c.ell((9, 7, 21, 27), (66, 66, 74), w=1.6)
    c.ell((12, 11, 18, 23), (24, 22, 26), w=1.4)
    for k in range(6):
        y = 6 + k * 4
        c.line([(6 + (0 if k % 2 else 1), y), (8, y + 2)], (70, 70, 80), w=1)
    save(c, "tire_lean")


def tire_stack(name="tire_stack", n=4):
    c = C(40, 20 + n * 8 + 10)
    top = 10
    for i in range(n):
        tire_flat(c, 20, top + (n - 1 - i) * 8 + 4, rx=15, ry=8, side=7)
    save(c, name)


def junk_pile():
    rnd = random.Random(7)
    c = C(60, 44)
    # rusty sheet, pipe, bucket, scrap
    c.poly([(6, 36), (4, 26), (22, 18), (30, 28), (24, 38)], (160, 92, 56), smooth=1)
    c.line([(10, 28), (22, 24)], (120, 64, 40), w=1.2)
    c.line([(18, 34), (52, 20)], INK, w=5.5)
    c.line([(18, 34), (52, 20)], (150, 156, 168), w=3)
    c.rect((34, 24, 50, 38), (88, 112, 150), r=2)
    c.ell((34, 21, 50, 27), (64, 84, 116))
    c.poly([(26, 18), (36, 10), (46, 14), (40, 22)], (120, 124, 134))
    tire_flat(c, 46, 30, rx=9, ry=5, side=4)
    c.poly([(2, 40), (12, 36), (20, 40), (10, 43)], (110, 90, 70))
    save(c, "junk_pile")


def cobweb(name, flip=False):
    c = C(40, 40)
    lay = c.layer()
    o = (2, 2)
    for a in range(0, 91, 18):
        r = math.radians(a)
        lay.line([o, (o[0] + math.cos(r) * 36, o[1] + math.sin(r) * 36)], (235, 235, 240), w=1.1)
    for rr in (10, 18, 26, 34):
        pts = []
        for a in range(0, 91, 18):
            r = math.radians(a)
            sag = 0.88 if a % 36 else 1.0
            pts.append((o[0] + math.cos(r) * rr * sag, o[1] + math.sin(r) * rr * sag))
        lay.line(pts, (235, 235, 240), w=1.0)
    c.put(lay, alpha=210)
    c.ell((19, 19, 25, 25), INK, outline=False)   # spider
    for dx in (-3, 3):
        c.line([(22, 22), (22 + dx * 1.6, 19)], INK, w=0.8)
        c.line([(22, 22), (22 + dx * 1.6, 25)], INK, w=0.8)
    im = c.final(crop=True)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"{name}.png")
    print("wrote", name, im.size)


# ------------------------------------------------------------------ furniture
WOOD = (176, 118, 70)
METAL = (120, 128, 140)


def workbench(name, buried):
    c = C(120, 76)
    x0, x1, top, depth, h = 8, 112, 24, 16, 26
    # legs and shelf
    for x in (x0 + 4, x1 - 9):
        c.rect((x, top + depth, x + 5, top + depth + h + 4), dark(METAL, 0.2), r=1)
    c.rect((x0 + 2, top + depth + h - 6, x1 - 2, top + depth + h - 1), dark(WOOD, 0.3), r=1)
    # front edge and top
    c.rect((x0, top + depth - 1, x1, top + depth + 7), dark(WOOD, 0.22), r=2)
    c.poly([(x0, top + depth), (x0 + 5, top), (x1 - 5, top), (x1, top + depth)], WOOD)
    for k in range(1, 5):
        y = top + k * depth / 5
        c.line([(x0 + 3 + k, y), (x1 - 3 - k, y)], dark(WOOD, 0.12), w=0.9)
    # vise on the right
    c.rect((x1 - 22, top - 4, x1 - 8, top + 8), (70, 90, 130), r=2)
    c.rect((x1 - 26, top + 1, x1 - 4, top + 4), (150, 156, 168), r=1, w=1.4)
    if buried:
        rnd = random.Random(3)
        # piled boxes, a bag, cans, rags, papers
        c.rect((x0 + 6, top - 16, x0 + 30, top + 8), (196, 150, 98), r=1)
        c.poly([(x0 + 6, top - 16), (x0 + 9, top - 22), (x0 + 33, top - 22), (x0 + 30, top - 16)], light((196, 150, 98), .15))
        c.poly([(x0 + 30, top + 10), (x0 + 28, top - 2), (x0 + 38, top - 12), (x0 + 50, top - 8), (x0 + 54, top + 10)], (52, 56, 64), smooth=2)
        for i in range(5):
            cx = x0 + 58 + i * 7 + rnd.uniform(-1, 1)
            c.rect((cx, top - 4 - (i % 2) * 3, cx + 6, top + 8), [(200, 60, 50), (60, 120, 180), (220, 190, 60)][i % 3], r=1, w=1.4)
        c.poly([(x0 + 22, top + 12), (x0 + 40, top + 6), (x0 + 60, top + 13), (x0 + 44, top + 18)], (230, 226, 210), w=1.6)
        c.poly([(x1 - 40, top + 4), (x1 - 26, top - 6), (x1 - 12, top + 2), (x1 - 22, top + 12)], (110, 116, 126))
        c.line([(x0 + 2, top + 30), (x0 + 30, top + 26)], (150, 156, 168), w=2.2)
    else:
        # tools laid out neatly
        c.line([(x0 + 14, top + 8), (x0 + 34, top + 5)], (190, 196, 206), w=2.2)
        c.rect((x0 + 40, top + 3, x0 + 50, top + 10), (200, 60, 50), r=1, w=1.4)
        c.line([(x0 + 56, top + 9), (x0 + 72, top + 5)], (150, 156, 168), w=1.8)
        c.ell((x0 + 76, top + 4, x0 + 84, top + 10), (220, 190, 60), w=1.4)
    save(c, name)


def dumpster():
    c = C(96, 76)
    green = (52, 120, 84)
    x0, x1, top, depth, h = 8, 88, 14, 20, 34
    c.rect((x0 + 2, top + depth, x1 - 2, top + depth + h), dark(green, 0.15), r=2)
    for x in range(x0 + 12, x1 - 6, 14):
        c.line([(x, top + depth + 4), (x, top + depth + h - 4)], dark(green, 0.35), w=1.2)
    c.rect((x0 + 8, top + depth + h - 2, x0 + 16, top + depth + h + 5), INK, r=2, outline=False)
    c.rect((x1 - 16, top + depth + h - 2, x1 - 8, top + depth + h + 5), INK, r=2, outline=False)
    c.poly([(x0, top + depth), (x0 + 6, top), (x1 - 6, top), (x1, top + depth)], light(green, 0.08))
    c.line([(x0 + 3, top + depth / 2), (x1 - 3, top + depth / 2)], dark(green, 0.3), w=1.4)
    c.poly([(x0 + 2, top + depth + 2), (x0 + 4, top - 4), (x1 - 40, top - 8), (x1 - 42, top + depth - 4)], (60, 64, 70))
    c.rect((x0 + 24, top + depth + 10, x0 + 60, top + depth + 18), (240, 236, 220), r=2, w=1.4)
    save(c, "dumpster")


def desk():
    c = C(80, 64)
    x0, x1, top, depth, h = 6, 74, 14, 16, 22
    c.rect((x0 + 2, top + depth, x1 - 2, top + depth + h), dark(WOOD, 0.28), r=2)
    c.rect((x0 + 8, top + depth + 4, x0 + 28, top + depth + 10), dark(WOOD, 0.12), r=1, w=1.3)
    c.rect((x0 + 8, top + depth + 12, x0 + 28, top + depth + 18), dark(WOOD, 0.12), r=1, w=1.3)
    c.poly([(x0, top + depth), (x0 + 4, top), (x1 - 4, top), (x1, top + depth)], dark(WOOD, 0.08))
    # rotary phone
    c.rect((x1 - 26, top + 2, x1 - 10, top + 12), (40, 36, 40), r=3, w=1.4)
    c.line([(x1 - 28, top + 3), (x1 - 8, top + 3)], (40, 36, 40), w=3)
    c.ell((x1 - 22, top + 4, x1 - 14, top + 10), (200, 200, 190), w=1)
    # papers, mug
    c.poly([(x0 + 8, top + 6), (x0 + 24, top + 3), (x0 + 28, top + 12), (x0 + 12, top + 14)], (238, 234, 220), w=1.3)
    c.ell((x0 + 32, top + 4, x0 + 39, top + 10), (200, 60, 50), w=1.3)
    save(c, "desk")


def office_chair():
    c = C(30, 40)
    c.rect((7, 4, 23, 18), (50, 54, 62), r=5)
    c.rect((5, 16, 25, 24), (60, 64, 74), r=4)
    c.line([(15, 24), (15, 32)], INK, w=2.4)
    c.line([(8, 34), (22, 34)], INK, w=2.2)
    save(c, "office_chair")


def corkboard():
    c = C(46, 34)
    c.rect((3, 3, 43, 31), (190, 140, 90), r=2)
    c.rect((6, 6, 40, 28), (204, 160, 108), r=1, outline=False)
    rnd = random.Random(11)
    for i in range(6):
        x = 8 + (i % 3) * 11 + rnd.uniform(-1, 1)
        y = 8 + (i // 3) * 10 + rnd.uniform(-1, 1)
        c.rect((x, y, x + 9, y + 8), (236, 226, 170) if i % 2 else (240, 238, 228), w=1)
        c.ell((x + 3.5, y - 0.5, x + 5.5, y + 1.5), (200, 50, 50), outline=False)
    save(c, "corkboard")


def certificate():
    c = C(30, 26)
    c.rect((2, 2, 28, 24), (196, 150, 60), r=1)
    c.rect((5, 5, 25, 21), (250, 246, 230), r=0, w=1)
    for y in (9, 12, 15):
        c.line([(8, y), (22, y)], (150, 140, 120), w=0.9)
    c.ell((17, 15, 23, 21), (200, 50, 50), w=0.9)
    save(c, "certificate")


def lawn_chair():
    c = C(36, 44)
    alu = (200, 206, 216)
    web = [(46, 140, 120), (240, 236, 220)]
    c.rect((7, 4, 29, 24), alu, r=2)
    for i in range(5):
        c.rect((8.5, 6 + i * 3.6, 27.5, 8 + i * 3.6), web[i % 2], outline=False)
    c.rect((6, 22, 30, 32), alu, r=2)
    for i in range(3):
        c.rect((7.5, 23.5 + i * 2.8, 28.5, 25 + i * 2.8), web[i % 2], outline=False)
    c.line([(6, 32), (6, 40)], INK, w=1.6)
    c.line([(30, 32), (30, 40)], INK, w=1.6)
    c.line([(4, 22), (4, 14)], alu, w=2.4)
    c.line([(32, 22), (32, 14)], alu, w=2.4)
    save(c, "lawn_chair")


def cane():
    c = C(14, 40)
    c.line([(7, 38), (7, 8)], (110, 70, 40), w=2.6)
    c.arc((1, 2, 13, 14), 180, 360, (110, 70, 40), w=2.6)
    save(c, "cane")


# ------------------------------------------------------------------ bay doors
DOOR_W, DOOR_H = 126, 96


def bay_door_half():
    """Bay 1's roll-up door, dented and stuck halfway down."""
    c = Canvas(DOOR_W, DOOR_H, SS, ol=OL)
    steel = (178, 184, 196)
    bottom = 50
    c.rect((0, 0, DOOR_W, bottom), steel, r=0)
    for y in range(6, bottom, 7):
        c.line([(1, y), (DOOR_W - 1, y)], dark(steel, 0.25), w=1.1)
    # dents
    c.ell((28, 18, 50, 34), dark(steel, 0.12), w=1.0)
    c.arc((30, 20, 48, 32), 200, 320, light(steel, 0.4), w=1.0)
    c.ell((82, 30, 96, 42), dark(steel, 0.15), w=1.0)
    # rust streaks
    for x in (14, 70, 108):
        c.line([(x, 8), (x + 1, 30)], (160, 92, 56, 255), w=1.2)
    # crooked bottom bar
    c.poly([(0, bottom - 4), (DOOR_W, bottom + 2), (DOOR_W, bottom + 6), (0, bottom)], dark(steel, 0.3))
    c.rect((54, bottom - 2, 72, bottom + 5), (60, 60, 66), r=2, w=1.2)
    c.save(OUT / "bay_door_half.png", crop=False)


def bay_door_boarded():
    c = Canvas(DOOR_W, DOOR_H, SS, ol=OL)
    c.rect((0, 0, DOOR_W, DOOR_H), (40, 34, 36), r=0, outline=False)
    wood = (170, 128, 82)
    for i, (y0, y1, tilt) in enumerate([(6, 20, 3), (28, 42, -4), (52, 66, 2), (74, 88, -2)]):
        c.poly([(-2, y0), (DOOR_W + 2, y0 + tilt), (DOOR_W + 2, y1 + tilt), (-2, y1)], wood if i % 2 else dark(wood, 0.1))
        for x in (10, DOOR_W - 12):
            yy = (y0 + y1) / 2 + tilt * x / DOOR_W
            c.ell((x - 1.6, yy - 1.6, x + 1.6, yy + 1.6), (60, 60, 66), outline=False)
    c.poly([(8, 2), (20, 2), (DOOR_W - 6, DOOR_H - 2), (DOOR_W - 18, DOOR_H - 2)], light(wood, 0.08))
    c.save(OUT / "bay_door_boarded.png", crop=False)


# ------------------------------------------------------------------ cars
def car_side_view(name, body, trim, rims, glass=(46, 62, 96)):
    """A car seen from the 3/4 camera, pointing right: roof on top, the near side below."""
    c = C(176, 92)
    L, R = 8, 168
    top_y, mid_y, bot_y = 20, 46, 70
    shadow = c.layer()
    shadow.ell((L + 4, bot_y - 6, R - 4, bot_y + 14), (0, 0, 0), outline=False)
    c.put(shadow, alpha=70, blur=2)
    # wheels behind the body (far side peeks)
    for wx in (L + 34, R - 34):
        c.ell((wx - 15, bot_y - 18, wx + 15, bot_y + 8), (28, 26, 30))
    # side of the body
    side = [(L, mid_y + 4), (L + 6, mid_y - 2), (R - 6, mid_y - 2), (R, mid_y + 6), (R - 2, bot_y - 2), (L + 2, bot_y - 2)]
    c.poly(side, dark(body, 0.15), smooth=1)
    # top of the body (hood, roof, trunk)
    topf = [(L + 2, mid_y), (L + 8, top_y + 10), (R - 14, top_y + 6), (R - 2, mid_y + 2)]
    c.poly(topf, body, smooth=1)
    # cabin roof and windows
    cab = [(L + 48, mid_y - 2), (L + 58, top_y - 4), (R - 66, top_y - 6), (R - 52, mid_y - 4)]
    c.poly(cab, glass, smooth=1)
    c.poly([(L + 62, mid_y - 8), (L + 66, top_y + 2), (R - 72, top_y), (R - 62, mid_y - 9)], light(body, 0.1), smooth=1)
    # side windows on the near side
    c.poly([(L + 50, mid_y + 2), (L + 60, mid_y - 3), (R - 60, mid_y - 3), (R - 50, mid_y + 2)], glass, w=1.6)
    # trim stripe, door line, handle
    c.line([(L + 6, mid_y + 12), (R - 6, mid_y + 12)], trim, w=3)
    c.line([(L + 88, mid_y + 2), (L + 88, bot_y - 4)], INK, w=1.2)
    c.rect((L + 94, mid_y + 6, L + 102, mid_y + 9), light(body, 0.4), r=1, w=0.8)
    # lights
    c.rect((R - 6, mid_y + 4, R, mid_y + 10), (255, 246, 200), r=1, w=1.2)
    c.rect((L, mid_y + 4, L + 5, mid_y + 10), (230, 50, 50), r=1, w=1.2)
    # near wheels
    for wx in (L + 36, R - 36):
        c.ell((wx - 16, bot_y - 16, wx + 16, bot_y + 12), (34, 32, 36))
        c.ell((wx - 9, bot_y - 9, wx + 9, bot_y + 5), rims, w=1.4)
        for k in range(5):
            a = math.radians(k * 72)
            c.line([(wx, bot_y - 2), (wx + math.cos(a) * 7, bot_y - 2 + math.sin(a) * 6)], dark(rims, 0.35), w=1.1)
    # glossy highlight
    hl = c.layer()
    hl.line([(L + 14, top_y + 14), (L + 44, top_y + 10)], (255, 255, 255), w=2)
    hl.line([(R - 46, top_y + 10), (R - 20, top_y + 12)], (255, 255, 255), w=2)
    c.put(hl, alpha=150)
    save(c, name)


# ------------------------------------------------------------------ driveway
def driveway():
    """A curb cut so cars and people can get from the street into the front lot.
    Built from the map's own concrete so it matches."""
    base = Image.open(ROOT / "assets" / "maps" / "reggies_shop_base.png").convert("RGBA")
    x0, x1 = 196, 662
    patch = base.crop((x0, 846, x1, 880))       # clean lot concrete above the curb
    out = Image.new("RGBA", (x1 - x0, 34), (0, 0, 0, 0))
    out.paste(patch, (0, 0))
    # soft edges so it blends into the curb on each side
    a = Image.new("L", out.size, 255)
    for x in range(10):
        v = int(255 * x / 10)
        for y in range(out.height):
            a.putpixel((x, y), min(a.getpixel((x, y)), v))
            a.putpixel((out.width - 1 - x, y), min(a.getpixel((out.width - 1 - x, y)), v))
    out.putalpha(a)
    out.save(OUT / "driveway.png")
    print("wrote driveway", out.size)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for i, (k, col) in enumerate(BAG_COLORS.items()):
        trash_bag(f"trash_bag_{k}", col, i)
    boxes()
    tire_old()
    tire_lean()
    tire_stack()
    junk_pile()
    cobweb("cobweb_left")
    cobweb("cobweb_right", flip=True)
    workbench("workbench_buried", True)
    workbench("workbench", False)
    dumpster()
    desk()
    office_chair()
    corkboard()
    certificate()
    lawn_chair()
    cane()
    bay_door_half()
    bay_door_boarded()
    car_side_view("car_rob", (128, 52, 168), (240, 200, 60), (240, 200, 60))
    driveway()


if __name__ == "__main__":
    main()

"""Draws the side-view backdrops and props for story cutscenes (placeholder art until the
real cutscene art arrives). Writes to assets/story/.

  flashback_garage   Scene 1: Reggie's shop years ago, busy and golden
  shop_front         Scene 1 ending: the shop's front and sign (bright)
  shop_front_faded   ...and the same front today (faded, broken)
  ridgeline          Scene 2: Ridgeline Auto Care, cold and corporate
  ridgeline_front    ...the office's front wall with its window (drawn over the actors)
  street             Scene 2 montage: three shops on a rainy street
  apartment          Scene 3: the player's apartment at night
  props: car_side_red, car_side_silver, creeper_legs, reggie_arm, tool_916, tool_10mm,
         screwdriver, dollar, box_things, phone_table

Run: python tools/make_story_art.py
"""
import colorsys
import math
import random
import sys

from PIL import Image, ImageChops

from artkit import Canvas, ROOT, INK, rgba, dark, light, mix

sys.path.insert(0, str(ROOT / "tools"))
import make_title_art as title  # noqa: E402  (reuses the title screen's car)

OUT = ROOT / "assets" / "story"
SS = 2
H = 1080
FLOOR = 820


def C(w, h=H, fill=(0, 0, 0, 0)):
    return Canvas(w, h, SS, fill=fill, ol=6)


# ================================================================== helpers
def wall_and_floor(c, w, wall_top, wall_bot, floor_top, floor_bot, seam=(0, 0, 0, 40)):
    c.gradient((0, 0, w, FLOOR), wall_top, wall_bot)
    c.gradient((0, FLOOR, w, H), floor_top, floor_bot)
    c.line([(-10, FLOOR), (w + 10, FLOOR)], INK, w=6)


def hazard(c, w, y):
    c.rect((-10, y - 22, w + 10, y + 6), (245, 196, 30), 0)
    lay = c.layer()
    for x in range(-60, w + 60, 70):
        lay.poly([(x, y - 22), (x + 35, y - 22), (x + 5, y + 6), (x - 30, y + 6)], (40, 34, 36), outline=False)
    c.put(lay)
    c.line([(-10, y - 22), (w + 10, y - 22)], INK, w=5)


def lamp(c, x, y, warm=True, beam_to=FLOOR, beam_w=260, alpha=55):
    col = (255, 236, 180) if warm else (220, 240, 255)
    c.line([(x, 0), (x, y - 30)], INK, w=4)
    c.poly([(x - 60, y), (x - 34, y - 34), (x + 34, y - 34), (x + 60, y)], (70, 76, 86))
    c.ell((x - 30, y - 12, x + 30, y + 14), col, w=4)
    beam = c.layer()
    beam.poly([(x - 50, y + 4), (x + 50, y + 4), (x + beam_w, beam_to), (x - beam_w, beam_to)], col, outline=False)
    c.put(beam, alpha=alpha, blur=14)


def tire_side(c, cx, cy, r, tread=True):
    c.ell((cx - r, cy - r, cx + r, cy + r), (38, 38, 44))
    c.ell((cx - r * .62, cy - r * .62, cx + r * .62, cy + r * .62), (70, 70, 80), w=4)
    c.ell((cx - r * .38, cy - r * .38, cx + r * .38, cy + r * .38), (150, 154, 166), w=4)
    if tread:
        for k in range(14):
            a = k * math.tau / 14
            c.line([(cx + math.cos(a) * r * .82, cy + math.sin(a) * r * .82),
                    (cx + math.cos(a) * r * .97, cy + math.sin(a) * r * .97)], (64, 64, 72), w=3)


def tools_on_board(c, x0, y0, x1, y1, rnd):
    c.rect((x0, y0, x1, y1), (196, 150, 98), 8)
    dots = c.layer()
    for y in range(y0 + 22, y1 - 10, 26):
        for x in range(x0 + 22, x1 - 10, 26):
            dots.ell((x - 3, y - 3, x + 3, y + 3), (120, 86, 52), outline=False)
    c.put(dots)
    grey = (178, 184, 196)
    x = x0 + 40
    while x < x1 - 60:
        kind = rnd.choice(["wrench", "hammer", "pliers", "screw"])
        top = y0 + 40 + rnd.randint(0, 40)
        if kind == "wrench":
            c.line([(x, top), (x, top + 150)], grey, w=12)
            c.ell((x - 16, top - 18, x + 16, top + 14), grey, w=5)
        elif kind == "hammer":
            c.line([(x, top + 20), (x, top + 170)], (150, 96, 54), w=14)
            c.rect((x - 34, top, x + 34, top + 30), (110, 116, 126), 4)
        elif kind == "pliers":
            c.line([(x - 8, top), (x - 14, top + 130)], (200, 60, 50), w=10)
            c.line([(x + 8, top), (x + 14, top + 130)], (200, 60, 50), w=10)
        else:
            c.line([(x, top), (x, top + 80)], grey, w=6)
            c.rect((x - 9, top + 80, x + 9, top + 150), (60, 130, 200), 6)
        x += rnd.randint(70, 95)


def rain_streaks(c, box, n, seed, alpha=80):
    rnd = random.Random(seed)
    lay = c.layer()
    x0, y0, x1, y1 = box
    for _ in range(n):
        x = rnd.uniform(x0, x1)
        y = rnd.uniform(y0, y1)
        l = rnd.uniform(20, 50)
        lay.line([(x, y), (x - l * .25, y + l)], (220, 230, 245), w=2)
    c.put(lay, alpha=alpha)


def save(c, name, rgb=True):
    c.save(OUT / f"{name}.png", rgb=rgb)


# ================================================================== backdrops
def flashback_garage():
    W = 2600
    rnd = random.Random(1)
    c = C(W, fill=(0, 0, 0, 255))
    wall_and_floor(c, W, (238, 222, 190), (220, 200, 166), (222, 92, 80), (180, 60, 56))
    for x in range(0, W, 300):
        c.line([(x, 0), (x, FLOOR - 100)], (196, 176, 144), w=3)
    c.rect((-10, FLOOR - 110, W + 10, FLOOR - 20), (120, 128, 140), 0)
    hazard(c, W, FLOOR)
    for i in range(-10, 11):
        c.line([(W / 2 + i * 210, FLOOR + 8), (W / 2 + i * 520, H)], (160, 50, 48), w=3)
    # open roll-up door with a sunny lot outside
    c.rect((80, 120, 780, FLOOR), (40, 34, 36), 0)
    c.gradient((92, 200, 768, FLOOR - 6), (120, 190, 240), (250, 226, 170))
    c.ell((560, 230, 680, 350), (255, 248, 210), outline=False)
    glow = c.layer()
    glow.ell((480, 150, 760, 430), (255, 240, 180), outline=False)
    c.put(glow, alpha=110, blur=30)
    c.poly([(92, 640), (300, 600), (520, 620), (768, 590), (768, FLOOR - 6), (92, FLOOR - 6)], (190, 180, 168), outline=False)
    for hx, hw, hh, col in [(110, 160, 110, (214, 120, 100)), (300, 140, 90, (120, 150, 200)), (600, 150, 120, (230, 200, 130))]:
        c.rect((hx, 640 - hh, hx + hw, 640), col, 2)
        c.poly([(hx - 10, 640 - hh), (hx + hw / 2, 640 - hh - 50), (hx + hw + 10, 640 - hh)], dark(col, 0.25))
    c.ell((150, 380, 330, 560), (70, 150, 70))
    c.rect((230, 540, 250, 650), (110, 80, 50), 0)
    c.rect((80, 120, 780, 210), (190, 196, 206), 0)
    for y in range(132, 210, 16):
        c.line([(84, y), (776, y)], (150, 156, 168), w=3)
    c.rect((60, 100, 800, FLOOR), None, 0, w=10)
    beam = c.layer()
    beam.poly([(100, 220), (760, 200), (1500, H), (300, H)], (255, 236, 170), outline=False)
    c.put(beam, alpha=50, blur=24)
    # tire wall
    for sy in (330, 520, 710):
        c.rect((840, sy, 1400, sy + 14), (140, 146, 158), 2)
    for sy in (330, 520, 710):
        for k in range(6):
            tire_side(c, 890 + k * 92, sy - 56, 56)
        for k in range(3):
            tx = 905 + k * 190
            c.rect((tx, sy + 18, tx + 60, sy + 46), (250, 240, 120), 3, w=3)
    c.line([(840, 120), (840, 820)], (110, 116, 126), w=10)
    c.line([(1400, 120), (1400, 820)], (110, 116, 126), w=10)
    # pegboard and radio
    tools_on_board(c, 1460, 280, 1880, 620, rnd)
    c.rect((1470, 230, 1700, 246), (150, 96, 54), 2)
    c.rect((1500, 150, 1660, 232), (60, 64, 74), 14)
    c.ell((1514, 164, 1574, 224), (40, 40, 46), w=4)
    c.ell((1586, 164, 1646, 224), (40, 40, 46), w=4)
    c.line([(1520, 150), (1560, 110)], INK, w=4)
    for k, (nx, ny) in enumerate([(1690, 150), (1740, 110), (1790, 160)]):
        c.ell((nx, ny + 30, nx + 26, ny + 50), INK, outline=False)
        c.line([(nx + 24, ny + 40), (nx + 24, ny)], INK, w=5)
        c.line([(nx + 24, ny), (nx + 40, ny + 12)], INK, w=5)
    # calendar
    c.rect((1960, 200, 2100, 360), (250, 246, 236), 3)
    c.rect((1960, 200, 2100, 250), (200, 60, 50), 3)
    for r in range(4):
        for k in range(5):
            c.rect((1972 + k * 25, 262 + r * 23, 1990 + k * 25, 278 + r * 23), (210, 206, 196), 1, w=1)
    # counter with register
    c.rect((1960, 600, 2580, 640), (150, 96, 54), 6)
    c.rect((1975, 636, 2565, FLOOR + 40), (176, 118, 70), 4)
    for x in range(2060, 2560, 120):
        c.line([(x, 650), (x, FLOOR + 30)], (150, 96, 54), w=4)
    c.rect((2280, 500, 2460, 600), (90, 96, 108), 10)
    c.rect((2300, 470, 2440, 520), (60, 64, 74), 6)
    c.rect((2318, 482, 2420, 508), (150, 230, 160), 3, w=3)
    c.rect((2290, 590, 2450, 610), (70, 76, 86), 3)
    c.ell((2120, 574, 2160, 602), (220, 190, 60), w=4)
    # toolbox and the upside-down bucket
    c.rect((1500, 640, 1690, 880), (200, 50, 44), 8)
    for y in range(680, 860, 44):
        c.line([(1506, y), (1684, y)], dark((200, 50, 44), 0.35), w=4)
        c.rect((1570, y + 10, 1620, y + 18), (214, 220, 230), 3, w=3)
    c.ell((1508, 868, 1540, 900), INK, outline=False)
    c.ell((1650, 868, 1682, 900), INK, outline=False)
    c.poly([(1720, 900), (1736, 820), (1834, 820), (1850, 900)], (240, 140, 40))
    c.line([(1724, 884), (1846, 884)], dark((240, 140, 40), 0.3), w=4)
    # lamps
    for x in (1100, 1700, 2300):
        lamp(c, x, 90, True)
    save(c, "flashback_garage")


def facade(c, W, faded):
    rnd = random.Random(5)
    stucco = (236, 224, 200) if not faded else (186, 180, 168)
    trim = (200, 60, 50) if not faded else (140, 96, 88)
    if faded:
        c.gradient((0, 0, W, FLOOR), (150, 158, 168), (200, 200, 196))
    else:
        c.gradient((0, 0, W, FLOOR), (110, 180, 236), (250, 230, 180))
        c.ell((1820, 40, 1960, 180), (255, 248, 210), outline=False)
    # building
    c.rect((160, 120, 2040, FLOOR), stucco, 0)
    c.rect((150, 100, 2050, 140), trim, 4)
    # sign board (text is added in the game)
    c.rect((340, 160, 1860, 390), trim, 10)
    c.rect((364, 182, 1836, 368), (250, 244, 228) if not faded else (206, 200, 188), 6)
    # bay doors
    for x0 in (360, 980):
        c.rect((x0, 440, x0 + 540, FLOOR), (40, 34, 36), 0)
        c.gradient((x0 + 10, 450, x0 + 530, FLOOR - 4), (60, 54, 56), (150, 60, 56) if not faded else (90, 70, 66))
        c.rect((x0 - 14, 426, x0 + 554, 446), trim, 3)
    if not faded:
        for x0 in (360, 980):
            c.rect((x0 + 4, 446, x0 + 536, 500), (190, 196, 206), 0)
            for y in range(456, 500, 14):
                c.line([(x0 + 6, y), (x0 + 534, y)], (150, 156, 168), w=3)
    else:
        # bay 1 stuck halfway and dented, bay 2 boarded up
        steel = (150, 154, 160)
        c.rect((364, 446, 896, 640), steel, 0)
        for y in range(460, 640, 18):
            c.line([(366, y), (894, y)], dark(steel, 0.25), w=3)
        c.ell((470, 500, 580, 570), dark(steel, 0.12), w=3)
        c.ell((700, 560, 770, 610), dark(steel, 0.15), w=3)
        c.poly([(364, 630), (896, 650), (896, 664), (364, 644)], dark(steel, 0.3))
        wood = (150, 116, 80)
        for i, y in enumerate(range(470, 800, 70)):
            tilt = (-1) ** i * 10
            c.poly([(970, y), (1530, y + tilt), (1530, y + tilt + 46), (970, y + 46)], wood)
        c.poly([(990, 450), (1040, 450), (1520, 812), (1470, 812)], light(wood, .1))
    # office window and door
    c.rect((1620, 460, 1820, 640), (40, 34, 36), 6)
    c.rect((1632, 472, 1808, 628), (150, 190, 220) if not faded else (120, 126, 128), 2)
    c.rect((1860, 470, 1990, FLOOR), (110, 70, 44) if not faded else (90, 74, 64), 4)
    c.ell((1960, 640, 1976, 656), (220, 190, 60), w=3)
    if faded:
        for _ in range(26):
            x, y = rnd.uniform(1640, 1800), rnd.uniform(480, 620)
            c.ell((x, y, x + rnd.uniform(14, 40), y + rnd.uniform(8, 20)), (100, 100, 96), outline=False)
        c.line([(1660, 480), (1700, 560), (1690, 620)], INK, w=3)
        # peeling paint, cracks, rust and grime
        for _ in range(40):
            x, y = rnd.uniform(170, 2030), rnd.uniform(130, FLOOR - 20)
            if 360 < x < 1530 and y > 420:
                continue
            r = rnd.uniform(10, 34)
            c.poly([(x, y), (x + r, y - r * .4), (x + r * 1.3, y + r * .5), (x + r * .2, y + r * .7)],
                   (156, 150, 140), outline=False)
        for _ in range(9):
            x = rnd.uniform(200, 2000)
            y = rnd.uniform(150, 700)
            pts = [(x, y)]
            for k in range(4):
                x += rnd.uniform(-20, 20)
                y += rnd.uniform(20, 40)
                pts.append((x, y))
            c.line(pts, (90, 80, 76), w=3)
        for x in (420, 900, 1300, 1700):
            c.line([(x, 390), (x + 4, 470)], (150, 92, 56), w=6)
    # ground
    c.gradient((0, FLOOR, W, H), (196, 190, 180) if not faded else (150, 148, 144), (166, 160, 152) if not faded else (120, 118, 116))
    c.line([(-10, FLOOR), (W + 10, FLOOR)], INK, w=6)
    if faded:
        for _ in range(30):
            x = rnd.uniform(0, W)
            hgt = rnd.uniform(20, 60)
            c.line([(x, FLOOR + 6), (x + rnd.uniform(-10, 10), FLOOR - hgt)], (90, 130, 60), w=5)
        c.line([(600, 900), (680, 960), (760, 950), (840, 1040)], (90, 86, 80), w=4)


def shop_front(faded):
    W = 2200
    c = C(W, fill=(0, 0, 0, 255))
    facade(c, W, faded)
    save(c, "shop_front_faded" if faded else "shop_front")


def ridgeline():
    W = 2600
    c = C(W, fill=(0, 0, 0, 255))
    wall_and_floor(c, W, (222, 228, 234), (204, 212, 220), (160, 166, 174), (122, 128, 138))
    c.rect((-10, 520, W + 10, 560), (40, 100, 180), 0, outline=False)
    c.line([(-10, 520), (W + 10, 520)], (30, 70, 130), w=3)
    c.line([(-10, 560), (W + 10, 560)], (30, 70, 130), w=3)
    c.rect((300, 180, 960, 300), (40, 100, 180), 12)       # logo plate (name added in game)
    c.rect((316, 196, 944, 284), (250, 252, 255), 8, w=3)
    for x in range(0, W, 260):
        c.line([(x, 0), (x, FLOOR)], (196, 204, 212), w=2)
    # floor shine
    shine = c.layer()
    for x in range(0, W, 340):
        shine.poly([(x, FLOOR + 10), (x + 120, FLOOR + 10), (x + 40, H), (x - 80, H)], (255, 255, 255), outline=False)
    c.put(shine, alpha=30, blur=8)
    # two-post lift
    for x in (520, 1420):
        c.rect((x, 290, x + 60, FLOOR + 10), (240, 196, 40), 4)
        c.rect((x - 20, FLOOR - 10, x + 80, FLOOR + 20), (90, 96, 108), 4)
        c.line([(x + 30, 300), (x + 30, FLOOR - 20)], dark((240, 196, 40), 0.3), w=4)
    c.rect((520, 280, 1480, 300), (90, 96, 108), 4)
    # office: back wall, blinds, desk, cabinet (the front wall with its window is a separate overlay)
    c.rect((1800, 120, 2600, FLOOR), (226, 216, 196), 0, outline=False)
    c.rect((2000, 220, 2300, 440), (240, 244, 248), 4)
    for y in range(232, 436, 14):
        c.line([(2004, y), (2296, y)], (190, 196, 204), w=3)
    c.rect((2340, 500, 2460, FLOOR), (150, 156, 168), 4)
    for y in (560, 660, 760):
        c.line([(2344, y), (2456, y)], INK, w=3)
        c.rect((2380, y - 30, 2420, y - 22), (200, 206, 216), 2, w=2)
    c.rect((1960, 650, 2300, 680), (120, 90, 64), 4)
    c.rect((1980, 680, 2000, FLOOR), (90, 70, 50), 0)
    c.rect((2260, 680, 2280, FLOOR), (90, 70, 50), 0)
    c.rect((2120, 600, 2220, 652), (40, 44, 52), 6)
    c.rect((2150, 640, 2190, 652), (70, 76, 86), 2, w=2)
    # fluorescent tubes
    for x in (300, 1000, 1700, 2350):
        c.rect((x - 150, 40, x + 150, 70), (90, 96, 108), 6)
        c.rect((x - 136, 62, x + 136, 76), (240, 250, 255), 6, w=3)
        beam = c.layer()
        beam.poly([(x - 140, 76), (x + 140, 76), (x + 300, FLOOR), (x - 300, FLOOR)], (220, 240, 255), outline=False)
        c.put(beam, alpha=26, blur=16)
    save(c, "ridgeline")

    # the office's front wall: a big window and a door gap, drawn over anyone inside
    o = C(W)
    o.rect((1780, 100, W + 10, FLOOR + 4), (214, 222, 230), 0)
    o.rect((1780, 100, W + 10, 130), (40, 100, 180), 0)
    win = (2010, 380, 2530, 790)
    o.rect(win, (40, 46, 56), 6)
    clear = o.layer()
    clear.rect((win[0] + 14, win[1] + 14, win[2] - 14, win[3] - 14), (255, 255, 255), 0, outline=False)
    o.img = ImageChops.subtract(o.img, Image.merge("RGBA", [Image.new("L", o.img.size, 0)] * 3 + [clear.mask()]))
    glass = o.layer()
    glass.rect((win[0] + 14, win[1] + 14, win[2] - 14, win[3] - 14), (170, 200, 230), 0, outline=False)
    o.put(glass, alpha=60)
    refl = o.layer()
    refl.poly([(win[0] + 60, win[3] - 14), (win[0] + 180, win[1] + 14), (win[0] + 240, win[1] + 14), (win[0] + 120, win[3] - 14)], (255, 255, 255), outline=False)
    o.put(refl, alpha=50)
    o.line([((win[0] + win[2]) / 2, win[1] + 14), ((win[0] + win[2]) / 2, win[3] - 14)], (40, 46, 56), w=8)
    # door gap at the left of the office wall
    gap = o.layer()
    gap.rect((1820, 300, 1960, FLOOR + 6), (255, 255, 255), 0, outline=False)
    o.img = ImageChops.subtract(o.img, Image.merge("RGBA", [Image.new("L", o.img.size, 0)] * 3 + [gap.mask()]))
    o.rect((1812, 292, 1968, FLOOR), None, 0, w=8)
    o.rect((2120, 790, 2420, 812), (40, 100, 180), 4)
    save(o, "ridgeline_front", rgb=False)


def street():
    W = 3800
    rnd = random.Random(9)
    c = C(W, fill=(0, 0, 0, 255))
    c.gradient((0, 0, W, FLOOR), (92, 100, 114), (150, 156, 166))
    for x in range(0, W, 230):
        hgt = rnd.randint(260, 480)
        c.rect((x, FLOOR - 600 - hgt * .2, x + 210, FLOOR), (110, 118, 132), 0, outline=False)
    shops = [
        (200, 1100, (120, 140, 160), "door", 940),
        (1350, 2250, (170, 90, 76), "glass", 2060),
        (2500, 3400, (200, 180, 140), "window", 3200),
    ]
    for x0, x1, col, kind, door_x in shops:
        c.rect((x0, 120, x1, FLOOR), col, 0)
        c.rect((x0 - 10, 100, x1 + 10, 130), dark(col, .35), 4)
        c.rect((x0 + 100, 160, x1 - 100, 270), (240, 236, 226), 8)    # name board (text in game)
        if kind == "door":
            c.rect((x0 + 60, 380, x0 + 640, FLOOR), (170, 176, 186), 0)
            for y in range(394, FLOOR, 18):
                c.line([(x0 + 62, y), (x0 + 638, y)], (130, 136, 148), w=3)
        else:
            c.rect((x0 + 80, 360, x0 + 620, 660), (40, 46, 56), 6)
            c.rect((x0 + 94, 374, x0 + 606, 646), (130, 150, 170), 2)
            rain_streaks(c, (x0 + 94, 374, x0 + 606, 646), 30, x0, 60)
        c.rect((door_x, 420, door_x + 120, FLOOR), (60, 54, 56) if kind != "glass" else (90, 120, 150), 4)
        c.ell((door_x + 96, 620, door_x + 110, 634), (220, 190, 60), w=3)
        c.rect((door_x - 20, 400, door_x + 140, 420), dark(col, .4), 3)
        if kind == "window":
            c.rect((2700, 420, 3000, 540), (240, 236, 226), 6)     # NOT HIRING card (text in game)
    # sidewalk, curb, street
    c.gradient((0, FLOOR, W, 1000), (124, 126, 132), (100, 102, 110))
    c.line([(-10, FLOOR), (W + 10, FLOOR)], INK, w=6)
    for x in range(0, W, 240):
        c.line([(x, FLOOR + 4), (x - 30, 1000)], (88, 90, 98), w=3)
    c.rect((-10, 1000, W + 10, 1024), (150, 152, 160), 0)
    c.gradient((0, 1024, W, H), (52, 54, 62), (40, 42, 50))
    refl = c.layer()
    for x0, x1, col, kind, door_x in shops:
        refl.rect((x0, FLOOR + 6, x1, FLOOR + 120), col, 0, outline=False)
    c.put(refl, alpha=60, blur=6)
    for px in (700, 1900, 2900, 3500):
        c.ell((px - 120, 930, px + 120, 970), (80, 90, 108), w=3)
    rain_streaks(c, (0, 0, W, H), 900, 3, 70)
    save(c, "street")


def apartment():
    W = 1920
    rnd = random.Random(4)
    c = C(W, fill=(0, 0, 0, 255))
    wall_and_floor(c, W, (62, 64, 98), (52, 54, 84), (96, 70, 56), (70, 50, 42))
    for x in range(0, W, 90):
        c.line([(x, 0), (x, FLOOR)], (70, 72, 108), w=6)
    for y in range(FLOOR + 40, H, 60):
        c.line([(0, y), (W, y)], (80, 58, 46), w=3)
    # window with the city at night and rain
    win = (1140, 170, 1660, 560)
    c.rect(win, (30, 26, 30), 8)
    c.gradient((win[0] + 16, win[1] + 16, win[2] - 16, win[3] - 16), (24, 28, 52), (60, 52, 80))
    for k in range(9):
        bx = win[0] + 20 + k * 56
        bh = rnd.randint(120, 260)
        c.rect((bx, win[3] - 16 - bh, bx + 48, win[3] - 16), (34, 36, 58), 0, outline=False)
        for wy in range(win[3] - bh, win[3] - 30, 26):
            if rnd.random() < .5:
                c.rect((bx + 10, wy, bx + 20, wy + 10), (250, 220, 130), 0, outline=False)
    rain_streaks(c, (win[0] + 16, win[1] + 16, win[2] - 16, win[3] - 16), 120, 2, 110)
    c.line([((win[0] + win[2]) / 2, win[1]), ((win[0] + win[2]) / 2, win[3])], (30, 26, 30), w=10)
    c.rect((win[0] - 20, win[3] - 6, win[2] + 20, win[3] + 16), (90, 84, 96), 4)
    # TV on a stand
    c.rect((160, 700, 620, FLOOR + 30), (70, 52, 44), 6)
    c.rect((180, 380, 600, 660), (20, 20, 24), 12)
    c.rect((200, 400, 580, 640), (60, 110, 150), 4)
    for _ in range(140):
        x, y = rnd.uniform(204, 576), rnd.uniform(404, 636)
        c.rect((x, y, x + 8, y + 4), (140, 180, 210), 0, outline=False)
    c.rect((360, 660, 420, 700), (20, 20, 24), 2)
    glow = c.layer()
    glow.ell((60, 300, 720, 900), (90, 150, 210), outline=False)
    c.put(glow, alpha=40, blur=40)
    # table with bills and noodles
    c.rect((760, 640, 1400, 672), (120, 84, 60), 6)
    c.rect((790, 672, 816, FLOOR + 40), (96, 66, 48), 0)
    c.rect((1344, 672, 1370, FLOOR + 40), (96, 66, 48), 0)
    for k in range(5):
        x = 800 + k * 60 + rnd.uniform(-10, 10)
        c.poly([(x, 640), (x + 70, 634), (x + 76, 646), (x + 6, 650)], (240, 236, 224), w=3)
    c.rect((860, 600, 896, 634), (240, 236, 224), 3, w=3)
    c.line([(870, 610), (890, 610)], (200, 60, 50), w=3)
    c.poly([(1180, 560), (1260, 560), (1250, 640), (1190, 640)], (250, 246, 236))
    c.rect((1176, 552, 1264, 568), (220, 60, 50), 3)
    c.line([(1236, 540), (1280, 470)], (200, 170, 120), w=4)
    c.line([(1246, 544), (1292, 478)], (200, 170, 120), w=4)
    # a lamp that's off
    c.rect((1500, 500, 1520, FLOOR), (60, 58, 66), 0)
    c.poly([(1440, 500), (1470, 400), (1550, 400), (1580, 500)], (180, 170, 150))
    save(c, "apartment")


# ================================================================== props
def recolor_car(hue_shift, sat_mul, val_add, name):
    car = title.car(title.Art()).img
    car = car.resize((car.width // title.SS, car.height // title.SS), Image.LANCZOS)
    bb = car.getchannel("A").getbbox()
    car = car.crop(bb)
    px = car.load()
    for y in range(car.height):
        for x in range(car.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.40 < h < 0.56 and s > 0.35:      # the teal paint
                h = (h + hue_shift) % 1.0
                s = min(1.0, s * sat_mul)
                v = min(1.0, v + val_add)
            rr, gg, bb2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb2 * 255), a)
    OUT.mkdir(parents=True, exist_ok=True)
    car.save(OUT / f"{name}.png", optimize=True)
    print("wrote", name, car.size)


def creeper_legs():
    c = C(300, 120)
    c.rect((10, 80, 250, 96), (60, 64, 74), 6)
    for x in (30, 220):
        c.ell((x - 10, 92, x + 10, 112), INK, outline=False)
    pants = (52, 56, 62)
    c.rect((0, 50, 200, 84), pants, 14)
    c.line([(20, 66), (190, 64)], dark(pants, .3), w=3)
    c.rect((190, 40, 236, 86), (110, 70, 40), 10)
    c.rect((226, 30, 270, 86), (110, 70, 40), 12)
    c.line([(232, 48), (262, 48)], (220, 190, 120), w=3)
    save(c, "creeper_legs", rgb=False)


def reggie_arm():
    c = C(70, 150)
    c.rect((18, 60, 52, 150), (61, 111, 180), 8)
    c.rect((14, 52, 56, 70), (244, 241, 234), 6)
    c.ell((14, 10, 56, 60), (141, 85, 36))
    for k in range(4):
        x = 20 + k * 9
        c.rect((x, 0, x + 8, 30), (141, 85, 36), 4, w=3)
    save(c, "reggie_arm", rgb=False)


def tool(name, kind):
    c = C(120, 60)
    grey = (200, 206, 216)
    if kind == "wrench":
        c.line([(14, 30), (90, 30)], grey, w=10)
        c.ell((84, 14, 116, 46), grey, w=5)
        c.ell((96, 24, 106, 36), (60, 60, 66), outline=False)
        c.poly([(4, 22), (18, 22), (22, 30), (18, 38), (4, 38)], grey)
    else:
        c.rect((4, 22, 54, 38), (220, 60, 50), 8)
        c.line([(54, 30), (112, 30)], grey, w=6)
    save(c, name, rgb=False)


def dollar():
    c = C(90, 46)
    c.rect((3, 3, 87, 43), (150, 196, 130), 4)
    c.rect((10, 9, 80, 37), None, 2, w=2)
    c.ell((34, 12, 56, 34), (120, 170, 104), w=2)
    save(c, "dollar", rgb=False)


def box_things():
    c = C(150, 120)
    card = (196, 150, 98)
    c.poly([(30, 20), (60, 6), (64, 30)], (90, 170, 90))      # plant leaves
    c.poly([(60, 30), (74, 0), (86, 28)], (70, 150, 80))
    c.rect((90, 14, 116, 44), (200, 60, 50), 4)                 # mug
    c.rect((44, 20, 74, 46), (240, 236, 224), 2)                # framed photo
    c.rect((10, 40, 140, 116), card, 4)
    c.poly([(10, 40), (0, 24), (60, 28), (60, 40)], light(card, .12))
    c.poly([(140, 40), (150, 24), (90, 28), (90, 40)], light(card, .12))
    c.line([(20, 70), (130, 70)], dark(card, .25), w=3)
    save(c, "box_things", rgb=False)


def phone_table():
    c = C(120, 40)
    c.rect((6, 14, 114, 32), (24, 24, 28), 6)
    c.rect((12, 16, 108, 24), (90, 150, 220), 3, w=2)
    save(c, "phone_table", rgb=False)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    only = sys.argv[1:]
    jobs = {
        "flashback": flashback_garage,
        "front": lambda: (shop_front(False), shop_front(True)),
        "ridgeline": ridgeline,
        "street": street,
        "apartment": apartment,
        "props": lambda: (recolor_car(0.47, 1.1, 0.0, "car_side_red"), recolor_car(0.0, 0.08, 0.12, "car_side_silver"),
                          creeper_legs(), reggie_arm(), tool("tool_916", "wrench"), tool("tool_10mm", "wrench"),
                          tool("screwdriver", "screw"), dollar(), box_things(), phone_table()),
    }
    for k, fn in jobs.items():
        if not only or k in only:
            fn()


if __name__ == "__main__":
    main()

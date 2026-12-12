"""Draws the title / menu background: a muscle car parked inside Reggie's garage at dusk,
in the same thick-outline cartoon style as the map. Writes assets/ui/title_bg.png.

Run: python tools/make_title_art.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H = 2400, 1080
SS = 2
OUT = Path(__file__).resolve().parent.parent / "assets" / "ui" / "title_bg.png"

INK = (30, 22, 26, 255)
OL = 7          # outline width (final pixels)
FLOOR_Y = 790


def chaikin(pts, n=2, closed=True):
    for _ in range(n):
        out = []
        m = len(pts) if closed else len(pts) - 1
        for i in range(m):
            p, q = pts[i], pts[(i + 1) % len(pts)]
            out += [(p[0] * .75 + q[0] * .25, p[1] * .75 + q[1] * .25), (p[0] * .25 + q[0] * .75, p[1] * .25 + q[1] * .75)]
        pts = out
    return pts


def S(pts):
    return [(x * SS, y * SS) for x, y in pts]


def B(box):
    return [v * SS for v in box]


class Art:
    def __init__(self):
        self.img = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 255))
        self.d = ImageDraw.Draw(self.img)

    def poly(self, pts, fill, outline=True, w=OL):
        p = S(pts)
        self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + [p[0]], fill=INK, width=w * SS, joint="curve")

    def rect(self, box, fill, r=0, outline=True, w=OL):
        self.d.rounded_rectangle(B(box), radius=r * SS, fill=fill, outline=INK if outline else None,
                                 width=w * SS if outline else 0)

    def ell(self, box, fill, outline=True, w=OL):
        self.d.ellipse(B(box), fill=fill, outline=INK if outline else None, width=w * SS if outline else 0)

    def line(self, pts, fill=INK, w=OL):
        self.d.line(S(pts), fill=fill, width=int(w * SS), joint="curve")

    def layer(self):
        return Layer()

    def put(self, layer, alpha=255, mask=None, blur=0):
        im = layer.img
        if blur:
            im = im.filter(ImageFilter.GaussianBlur(blur * SS))
        if alpha != 255:
            a = im.getchannel("A").point(lambda v: v * alpha // 255)
            im.putalpha(a)
        if mask is not None:
            im.putalpha(ImageChops.multiply(im.getchannel("A"), mask))
        self.img.alpha_composite(im)


class Layer(Art):
    def __init__(self):
        self.img = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def mask(self):
        return self.img.getchannel("A")


def gradient(box, top, bottom):
    x0, y0, x1, y1 = box
    g = Image.new("RGBA", ((x1 - x0) * SS, (y1 - y0) * SS))
    gd = ImageDraw.Draw(g)
    for y in range(g.height):
        t = y / max(1, g.height - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
        gd.line([(0, y), (g.width, y)], fill=c)
    return g


# ---------------------------------------------------------------- scene
def background(a):
    # back wall
    a.img.paste(gradient((0, 0, W, FLOOR_Y), (226, 210, 182), (204, 186, 156)), (0, 0))
    # wall panels / seams
    for x in range(0, W, 300):
        a.line([(x, 0), (x, FLOOR_Y - 100)], (180, 162, 134, 255), 3)
    # wainscot
    a.rect((-10, FLOOR_Y - 110, W + 10, FLOOR_Y - 20), (120, 128, 140, 255), 0)
    a.line([(0, FLOOR_Y - 70), (W, FLOOR_Y - 70)], (95, 102, 114, 255), 3)
    # floor
    a.img.paste(gradient((0, FLOOR_Y, W, H), (214, 84, 74), (176, 58, 54)), (0, FLOOR_Y * SS))
    a.line([(-10, FLOOR_Y), (W + 10, FLOOR_Y)], INK, 6)
    # hazard stripe along the wall
    a.rect((-10, FLOOR_Y - 22, W + 10, FLOOR_Y + 8), (245, 196, 30, 255), 0)
    stripes = a.layer()
    for x in range(-60, W + 60, 70):
        stripes.poly([(x, FLOOR_Y - 22), (x + 35, FLOOR_Y - 22), (x + 5, FLOOR_Y + 8), (x - 30, FLOOR_Y + 8)], (40, 34, 36, 255), outline=False)
    a.put(stripes)
    a.line([(-10, FLOOR_Y - 22), (W + 10, FLOOR_Y - 22)], INK, 5)
    # floor seams (perspective)
    for i in range(-8, 9):
        x0 = W / 2 + i * 210
        a.line([(x0, FLOOR_Y + 8), (W / 2 + i * 520, H)], (160, 50, 48, 180), 3)
    for y in (870, 980):
        a.line([(0, y), (W, y)], (160, 50, 48, 160), 3)


def pegboard(a):
    a.rect((120, 230, 600, 590), (196, 150, 98, 255), 10)
    dots = a.layer()
    for y in range(260, 575, 26):
        for x in range(150, 580, 26):
            dots.ell((x - 3, y - 3, x + 3, y + 3), (120, 86, 52, 255), outline=False)
    a.put(dots)
    grey = (178, 184, 196, 255)
    # wrenches
    for i, x in enumerate(range(170, 330, 34)):
        ln = 120 + i * 14
        a.line([(x, 280), (x, 280 + ln)], INK, 18)
        a.line([(x, 280), (x, 280 + ln)], grey, 9)
        a.ell((x - 14, 262, x + 14, 292), grey)
        a.rect((x - 5, 258, x + 5, 272), (196, 150, 98, 255), 0, outline=False)
    # hammer
    a.line([(420, 300), (420, 470)], INK, 22)
    a.line([(420, 300), (420, 470)], (176, 120, 60, 255), 12)
    a.rect((380, 280, 470, 315), (90, 96, 110, 255), 6)
    # screwdrivers
    for k, x in enumerate((500, 540)):
        col = [(200, 50, 40, 255), (240, 190, 30, 255)][k]
        a.rect((x - 12, 290, x + 12, 360), col, 8)
        a.line([(x, 360), (x, 450)], INK, 10)
        a.line([(x, 360), (x, 450)], grey, 4)
    # red tool chest
    a.rect((150, 610, 520, 900), (200, 52, 44, 255), 14)
    for k in range(5):
        y = 640 + k * 48
        a.rect((175, y, 495, y + 38), (220, 70, 58, 255), 6, w=5)
        a.rect((300, y + 14, 370, y + 22), (210, 214, 222, 255), 3, w=3)
    a.rect((165, 900, 200, 925), (40, 40, 44, 255), 4, w=4)
    a.rect((470, 900, 505, 925), (40, 40, 44, 255), 4, w=4)


def roll_door(a):
    x0, y0, x1, y1 = 1760, 150, 2330, FLOOR_Y - 20
    # outside at dusk
    sky = gradient((x0, y0, x1, y1), (255, 160, 80), (110, 70, 140))
    a.img.paste(sky, (x0 * SS, y0 * SS))
    out = a.layer()
    out.rect((x0, y1 - 120, x1, y1), (70, 64, 90, 255), 0, outline=False)
    out.ell((2050, 360, 2200, 510), (255, 220, 150, 255), outline=False)
    out.line([(1880, y1 - 120), (1880, 420)], (40, 36, 60, 255), 10)
    out.line([(1880, 425), (1930, 425)], (40, 36, 60, 255), 10)
    out.ell((1915, 418, 1950, 440), (255, 230, 160, 255), outline=False)
    a.put(out)
    # door slats, half open
    a.rect((x0, y0, x1, 470), (214, 218, 226, 255), 0)
    for y in range(y0 + 40, 470, 40):
        a.line([(x0, y), (x1, y)], (150, 156, 170, 255), 4)
    a.rect((x0 + 200, 440, x1 - 200, 462), (120, 124, 134, 255), 4, w=4)
    # blue frame like the map's bay frames
    a.rect((x0 - 40, y0 - 40, x0 + 6, y1), (61, 111, 180, 255), 4)
    a.rect((x1 - 6, y0 - 40, x1 + 40, y1), (61, 111, 180, 255), 4)
    a.rect((x0 - 40, y0 - 60, x1 + 40, y0 + 4), (61, 111, 180, 255), 4)


def tires(a):
    for k in range(3):
        y = 870 - k * 62
        a.rect((2170, y - 60, 2350, y), (40, 38, 42, 255), 26)
        a.line([(2190, y - 30), (2330, y - 30)], (70, 68, 74, 255), 4)


def lights(a):
    beams = a.layer()
    for x in (420, 1120, 1820):
        beams.poly([(x - 110, 60), (x + 110, 60), (x + 420, H), (x - 420, H)], (255, 236, 170, 255), outline=False)
    a.put(beams, alpha=34, blur=20)
    for x in (420, 1120, 1820):
        a.line([(x - 60, 0), (x - 60, 38)], INK, 6)
        a.line([(x + 60, 0), (x + 60, 38)], INK, 6)
        a.rect((x - 130, 36, x + 130, 66), (70, 76, 86, 255), 8)
        a.rect((x - 112, 60, x + 112, 74), (255, 246, 210, 255), 4, w=4)


# ---------------------------------------------------------------- the car
CAR_BODY = (28, 160, 168, 255)
CAR_DARK = (18, 112, 122, 255)
CAR_LIGHT = (110, 214, 214, 255)
GLASS = (34, 48, 78, 255)
CHROME = (214, 220, 230, 255)
CHROME_D = (140, 148, 162, 255)
WHEELS = [(760, 877), (1430, 877)]   # drawn 28 px high; the whole car is moved down 28 px
WR = 90
CAR_DY = 28


def car_profile():
    pts = [(560, 872), (532, 838), (528, 790), (548, 752), (640, 738), (760, 732), (900, 724),
           (950, 640), (1010, 606), (1120, 600), (1200, 606), (1290, 700), (1330, 716),
           (1540, 726), (1640, 740), (1690, 760), (1700, 800), (1690, 850), (1660, 874)]
    return chaikin(pts, 2)


def car(a, reflection=False):
    body_pts = car_profile()
    lay = a.layer()
    # body
    lay.poly(body_pts, CAR_BODY, w=OL)
    bm = Layer()
    bm.poly(body_pts, (255, 255, 255, 255), outline=False)
    bmask = bm.mask()
    shade = Layer()
    shade.rect((500, 812, 1720, 900), CAR_DARK, 0, outline=False)
    shade.poly([(560, 760), (1660, 770), (1660, 780), (560, 770)], CAR_LIGHT, outline=False)
    lay.put(shade, mask=bmask)
    # racing stripe
    st = Layer()
    st.poly([(520, 784), (1710, 790), (1710, 806), (520, 800)], (246, 244, 236, 255), outline=False)
    lay.put(st, mask=bmask)
    # windows
    win = [(975, 636), (1020, 614), (1112, 610), (1186, 616), (1262, 700), (965, 704)]
    lay.poly(chaikin(win, 1), GLASS, w=6)
    lay.line([(1110, 612), (1120, 704)], CAR_BODY, 16)
    lay.line([(1110, 612), (1120, 704)], INK, 4)
    refl = Layer()
    refl.poly([(1000, 700), (1050, 612), (1080, 612), (1030, 700)], (255, 255, 255, 255), outline=False)
    refl.poly([(1160, 700), (1196, 628), (1212, 640), (1180, 700)], (255, 255, 255, 255), outline=False)
    wm = Layer()
    wm.poly(chaikin(win, 1), (255, 255, 255, 255), outline=False)
    lay.put(refl, alpha=70, mask=wm.mask())
    # door lines, handle, mirror
    lay.line([(950, 720), (946, 866)], INK, 4)
    lay.line([(1290, 716), (1296, 866)], INK, 4)
    lay.rect((1210, 742, 1250, 752), CHROME, 4, w=3)
    lay.poly([(1268, 690), (1300, 676), (1316, 694), (1290, 708)], CAR_BODY, w=5)
    # hood scoop
    lay.poly([(1440, 726), (1460, 706), (1560, 712), (1570, 730)], CAR_DARK, w=5)
    # wheel arches
    for cx, cy in WHEELS:
        lay.ell((cx - WR - 16, cy - WR - 16, cx + WR + 16, cy + WR + 16), (24, 20, 24, 255), outline=False)
        lay.d.arc(B((cx - WR - 18, cy - WR - 18, cx + WR + 18, cy + WR + 18)), 180, 360, fill=INK, width=OL * SS)
    # bumpers
    lay.rect((1650, 800, 1716, 840), CHROME, 14, w=5)
    lay.rect((516, 800, 572, 840), CHROME, 14, w=5)
    # head and tail lights
    lay.ell((1662, 752, 1698, 788), (255, 246, 200, 255), w=5)
    lay.rect((530, 758, 548, 792), (230, 40, 40, 255), 4, w=4)
    # exhaust
    lay.rect((560, 862, 640, 878), CHROME_D, 6, w=4)
    # wheels
    for cx, cy in WHEELS:
        lay.ell((cx - WR, cy - WR, cx + WR, cy + WR), (34, 32, 36, 255))
        lay.ell((cx - WR + 16, cy - WR + 16, cx + WR - 16, cy + WR - 16), (54, 52, 58, 255), outline=False)
        r = 60
        lay.ell((cx - r, cy - r, cx + r, cy + r), CHROME, w=5)
        lay.ell((cx - r + 10, cy - r + 10, cx + r - 10, cy + r - 10), CHROME_D, outline=False)
        for k in range(5):
            ang = math.radians(k * 72 - 90)
            ang2 = ang + math.radians(16)
            ang3 = ang - math.radians(16)
            lay.poly([(cx + math.cos(ang3) * 14, cy + math.sin(ang3) * 14), (cx + math.cos(ang3) * 52, cy + math.sin(ang3) * 52),
                      (cx + math.cos(ang2) * 52, cy + math.sin(ang2) * 52), (cx + math.cos(ang2) * 14, cy + math.sin(ang2) * 14)],
                     CHROME, w=4)
        lay.ell((cx - 16, cy - 16, cx + 16, cy + 16), CAR_BODY, w=4)
        lay.d.arc(B((cx - WR + 8, cy - WR + 8, cx + WR - 8, cy + WR - 8)), 200, 260, fill=(110, 108, 118, 255), width=6 * SS)
    # glossy highlights
    hl = Layer()
    hl.line([(620, 748), (900, 740)], (255, 255, 255, 255), 6)
    hl.line([(1340, 724), (1600, 734)], (255, 255, 255, 255), 6)
    hl.line([(1030, 608), (1150, 604)], (255, 255, 255, 255), 5)
    lay.put(hl, alpha=150)
    lay.img = ImageChops.offset(lay.img, 0, CAR_DY * SS)
    return lay


def compose():
    a = Art()
    background(a)
    pegboard(a)
    roll_door(a)
    tires(a)
    # floor shadow under the car
    sh = a.layer()
    sh.ell((480, 950, 1760, 1030), (0, 0, 0, 255), outline=False)
    a.put(sh, alpha=120, blur=14)
    c = car(a)
    # reflection on the floor
    refl = c.img.transpose(Image.FLIP_TOP_BOTTOM)
    off = Image.new("RGBA", refl.size, (0, 0, 0, 0))
    off.paste(refl, (0, (2 * 995 - H) * SS))
    fade = gradient((0, 0, W, H), (0, 0, 0), (0, 0, 0)).getchannel("R")
    m = Image.new("L", off.size, 0)
    md = ImageDraw.Draw(m)
    for y in range(1000 * SS, H * SS):
        t = 1 - (y - 1000 * SS) / ((H - 1000) * SS)
        md.line([(0, y), (off.width, y)], fill=int(60 * t))
    off.putalpha(ImageChops.multiply(off.getchannel("A"), m))
    a.img.alpha_composite(off)
    a.put(c)
    # headlight beam
    beam = a.layer()
    beam.poly([(1690, 798), (2400, 668), (2400, 988)], (255, 244, 200, 255), outline=False)
    a.put(beam, alpha=60, blur=16)
    glow = a.layer()
    glow.ell((1640, 758, 1720, 838), (255, 250, 220, 255), outline=False)
    glow.ell((505, 778, 570, 828), (255, 60, 50, 255), outline=False)
    a.put(glow, alpha=170, blur=12)
    lights(a)
    final = a.img.resize((W, H), Image.LANCZOS).convert("RGB")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT, optimize=True)
    print("wrote", OUT)


if __name__ == "__main__":
    compose()

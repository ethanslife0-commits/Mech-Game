"""Draws the Chapter 1 props and cars in the same top-down 3/4 style as tools/make_props.py:
thick dark outlines, flat cartoon colors with soft shading, light from the top left, and you
see the top of things plus their south face.

Anchor: every prop has its "feet" (where it touches the ground) at the BOTTOM CENTER of the
image, like the shop props, unless its note below says otherwise:
  lift_down / lift_up    the car on the lift sits with its center at LIFT_CAR_CENTER from the
                         image's top-left (printed when you run this)
  shop_lights, string_lights, security_camera, open_sign, closed_sign: hang on walls/overhead,
                         so the bottom center is where they hang from / mount
  lights_glow, flashlight_cone, light_pool: light textures (grey on black, opaque), not props.
                         flashlight_cone's light source is at its left-middle.
Cars face up (front at the top); we see the roof and the back bumper. Each customer car in
assets/cars/ has a <name>_mask.png: white where the body paint is, so the game can tint it
(draw the mask over the car with a multiply blend and modulate = paint color; the base paint
is light silver, so it takes any color and keeps its shading).

Run: python tools/make_props2.py            (writes assets/props2/ and assets/cars/)
     python tools/make_props2.py preview    (also writes tests/output/props2_preview.png)
"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

from artkit import Canvas, ROOT, INK, CLEAR, rgba, dark, light, mix, chaikin

OUT = ROOT / "assets" / "props2"
CARS = ROOT / "assets" / "cars"
PREVIEW = ROOT / "tests" / "output"
SS = 4
OL = 2.2
WRITTEN = []          # (folder, name) for the preview sheet

WOOD = (176, 118, 70)
METAL = (120, 128, 140)
STEEL = (178, 184, 196)
CHROME = (214, 220, 230)
RUST = (156, 86, 50)
GLASS = (58, 78, 112)
SILVER = (206, 208, 214)      # neutral paint for tintable cars


def C(w, h, ol=OL):
    return Canvas(w, h, SS, ol=ol)


def save(c, name, folder=OUT, crop=True):
    im = c.save(folder / f"{name}.png", crop=crop)
    WRITTEN.append((folder, name))
    return im


def text(c, xy, s, size, fill, stroke=0, stroke_fill=INK):
    """Text with Pillow's built-in font (Aileron, public domain)."""
    font = ImageFont.load_default(size=size * c.ss)
    c.d.text((xy[0] * c.ss, xy[1] * c.ss), s, font=font, fill=rgba(fill), anchor="mm",
             stroke_width=int(stroke * c.ss), stroke_fill=rgba(stroke_fill))


def shadow(c, box, alpha=70, blur=2, ell=True):
    lay = c.layer()
    (lay.ell if ell else lay.rect)(box, (20, 10, 20), outline=False)
    c.put(lay, alpha=alpha, blur=blur)


def gloss(c, pts, alpha=140, w=1.6):
    lay = c.layer()
    lay.line(pts, (255, 255, 255), w=w)
    c.put(lay, alpha=alpha)


def clip_tint(c, clip_fn, shape_fn, color, alpha, blur=0):
    """Paint shape_fn's shapes in color, only inside clip_fn's shapes."""
    m = c.layer()
    clip_fn(m)
    lay = c.layer()
    shape_fn(lay, color)
    c.put(lay, alpha=alpha, mask=m.mask(), blur=blur)


def box3(c, x0, x1, top_y, face_y, bot_y, top, face=None, r=2, w=None):
    """A box seen from above: its top (top_y..face_y) and south face (face_y..bot_y)."""
    face = face or dark(top, .22)
    c.rect((x0, face_y - 1, x1, bot_y), face, r=r, w=w)
    c.rect((x0, top_y, x1, face_y), top, r=r, w=w)
    c.line([(x0 + 2.5, top_y + 2), (x1 - 2.5, top_y + 2)], light(top, .35), w=1)


def tire_top(c, cx, cy, rx=12, ry=7, side=6):
    """A tire lying flat (copied look from make_props.tire_flat)."""
    rub = (40, 40, 46)
    c.rect((cx - rx, cy, cx + rx, cy + side), dark(rub, 0.1), outline=False)
    c.ell((cx - rx, cy - ry + side, cx + rx, cy + ry + side), rub)
    c.rect((cx - rx, cy, cx + rx, cy + side), rub, outline=False)
    c.line([(cx - rx, cy), (cx - rx, cy + side)], INK)
    c.line([(cx + rx, cy), (cx + rx, cy + side)], INK)
    c.ell((cx - rx, cy - ry, cx + rx, cy + ry), (58, 58, 66))
    c.ell((cx - rx * .5, cy - ry * .5, cx + rx * .5, cy + ry * .5), (24, 22, 26), w=1.4)
    c.arc((cx - rx * .85, cy - ry * .8, cx + rx * .85, cy + ry * .8), 200, 300, (96, 96, 106), w=1.3)


def tire_stand(c, cx, cy, r, w=1.6):
    """A tire standing on its edge, seen face on."""
    c.ell((cx - r, cy - r, cx + r, cy + r), (40, 40, 46), w=w)
    c.ell((cx - r * .62, cy - r * .62, cx + r * .62, cy + r * .62), (150, 154, 164), w=w * .8)
    c.ell((cx - r * .28, cy - r * .28, cx + r * .28, cy + r * .28), (90, 92, 100), w=w * .7)
    c.arc((cx - r * .85, cy - r * .85, cx + r * .85, cy + r * .85), 200, 280, (90, 90, 100), w=1.1)


# ====================================================================== cars
# Body plans (pixels, top-down, facing up): width, length, rear face height, then the
# lengths of hood, windshield, roof, rear glass from the front; the rest is the trunk.
CAR_TYPES = {
    "sedan":     dict(W=104, L=200, RF=18, hood=56, ws=22, roof=54, rw=30),
    "hatchback": dict(W=98, L=172, RF=24, hood=44, ws=22, roof=66, rw=30),
    "coupe":     dict(W=104, L=196, RF=16, hood=70, ws=24, roof=40, rw=30),
    "suv":       dict(W=112, L=210, RF=32, hood=52, ws=18, roof=110, rw=12, rear_glass=True, rails=True),
    "pickup":    dict(W=110, L=216, RF=20, hood=58, ws=18, roof=42, rw=6, bed=86),
    "minivan":   dict(W=110, L=206, RF=32, hood=34, ws=26, roof=118, rw=12, rear_glass=True),
    "luxury":    dict(W=108, L=216, RF=18, hood=64, ws=24, roof=56, rw=30),
    "lowrider":  dict(W=116, L=250, RF=30, hood=84, ws=20, roof=0, rw=0, convertible=True),
}


class Car:
    """Draws one car into a canvas plus a matching paint mask."""

    def __init__(self, kind, paint, top_pad=8, **opt):
        self.t = dict(CAR_TYPES[kind])
        self.t.update(opt.pop("dims", {}))
        self.kind, self.paint, self.o = kind, paint, opt
        t = self.t
        self.W, self.L, self.RF = t["W"], t["L"], t["RF"]
        self.iw = self.W + 24
        self.F = top_pad
        self.ih = self.F + self.L + self.RF + 6
        self.c = C(self.iw, self.ih, ol=2.4)
        self.m = Canvas(self.iw, self.ih, SS)          # paint mask
        self.cx = self.iw / 2
        self.rnd = random.Random(opt.get("seed", 1))

    # paint shapes go on the car and on the mask; anything else only on the car,
    # and is cut out of the mask (glass, lights, chrome, tape...)
    def ppoly(self, pts, col, smooth=0, w=None, outline=True):
        self.c.poly(pts, col, smooth=smooth, w=w, outline=outline)
        self.m.poly(pts, (255, 255, 255), outline=False, smooth=smooth)

    def prect(self, box, col, r=0, w=None, outline=True):
        self.c.rect(box, col, r=r, w=w, outline=outline)
        self.m.rect(box, (255, 255, 255), r=r, outline=False)

    def xpoly(self, pts, col, smooth=0, w=None, outline=True):
        self.c.poly(pts, col, smooth=smooth, w=w, outline=outline)
        self.m.poly(pts, CLEAR, outline=False, smooth=smooth)

    def xrect(self, box, col, r=0, w=None, outline=True):
        self.c.rect(box, col, r=r, w=w, outline=outline)
        self.m.rect(box, CLEAR, r=r, outline=False)

    def xell(self, box, col, w=None, outline=True):
        self.c.ell(box, col, w=w, outline=outline)
        self.m.ell(box, CLEAR, outline=False)

    def xline(self, pts, col, w):
        self.c.line(pts, col, w=w)
        self.m.line(pts, CLEAR, w=w)

    # ------------------------------------------------------------------
    def body_pts(self):
        cx, F, L, hw = self.cx, self.F, self.L, self.W / 2
        return [(cx - hw + 9, F), (cx + hw - 9, F), (cx + hw - 1, F + 12), (cx + hw, F + L * .24),
                (cx + hw - 1.5, F + L * .5), (cx + hw, F + L * .78), (cx + hw - 2, F + L - 8),
                (cx + hw - 7, F + L), (cx - hw + 7, F + L), (cx - hw + 2, F + L - 8), (cx - hw, F + L * .78),
                (cx - hw + 1.5, F + L * .5), (cx - hw, F + L * .24), (cx - hw + 1, F + 12)]

    def draw(self):
        o, t, c = self.o, self.t, self.c
        cx, F, L, RF, W = self.cx, self.F, self.L, self.RF, self.W
        hw = W / 2
        p = self.paint
        # shadow on the ground, falling to the lower right
        shadow(c, (cx - hw + 6, F + 18, cx + hw + 8, F + L + RF + 4), 80, 3, ell=False)
        # wheels poke out at the sides
        axles = [F + L * .2, F + L * .77]
        tw = 13 if self.kind != "lowrider" else 12
        for i, ay in enumerate(axles):
            for s in (-1, 1):
                if (i, s) in o.get("missing_wheels", ()):
                    c.rect((cx + s * (hw - 4) - 5, ay - 6, cx + s * (hw - 4) + 5, ay + 8), (150, 150, 146), r=1, w=1.6)
                    continue
                x = cx + s * (hw - 3)
                c.rect((x - tw / 2, ay - 16, x + tw / 2, ay + 16), (36, 36, 42), r=4)
                c.line([(x - tw / 2 + 2.5, ay - 12), (x - tw / 2 + 2.5, ay + 12)], (80, 80, 90), w=1)
        self.rear_face()
        # body
        pts = self.body_pts()
        self.ppoly(pts, p, smooth=1, w=2.6)
        clip = lambda l: l.poly(pts, (255, 255, 255), outline=False, smooth=1)
        clip_tint(c, clip, lambda l, col: l.rect((cx + hw * .35, F - 4, cx + hw + 4, F + L + 4), col, outline=False), dark(p, .5), 70, blur=5)
        clip_tint(c, clip, lambda l, col: l.rect((cx - hw - 4, F - 4, cx - hw * .4, F + L + 4), col, outline=False), light(p, .6), 60, blur=5)
        if o.get("two_tone"):
            a, b = o["two_tone"]
            clip_tint(c, clip, lambda l, col: l.rect((cx - hw - 4, F + L * a, cx + hw + 4, F + L * b), col, outline=False), o["two_tone_col"], 255)
        if o.get("patches"):
            for (fx, fy, rw, rh, col) in o["patches"]:
                clip_tint(c, clip, lambda l, col2, fx=fx, fy=fy, rw=rw, rh=rh: l.poly(
                    _blob(cx + fx * hw, F + fy * L, rw, rh, self.rnd), col2, outline=False, smooth=1), col, 255)
        # parts by type
        if self.kind == "pickup":
            self.cabin_and_bed()
        elif t.get("convertible"):
            self.convertible()
        else:
            self.cabin()
        self.front()
        if o.get("hood_up"):
            self.hood_up()
        if o.get("no_hood"):
            self.engine_bay(F + 6, F + t["hood"] - 2, empty=True)
        self.details()
        c.poly(pts, None, smooth=1, w=2.6)

    def rear_face(self):
        o, t, c = self.o, self.t, self.c
        cx, F, L, RF, W = self.cx, self.F, self.L, self.RF, self.W
        hw = W / 2
        y0, y1 = F + L - 10, F + L + RF
        face = dark(self.paint, .28)
        self.prect((cx - hw + 3, y0, cx + hw - 3, y1 - 2), face, r=6, w=2.6)
        # tires touching the ground under the bumper
        for s in (-1, 1):
            c.rect((cx + s * (hw - 13) - 8, y1 - 8, cx + s * (hw - 13) + 8, y1 + 1), (30, 30, 36), r=2, w=1.8)
        if t.get("rear_glass"):
            gy0, gy1 = F + L + 1, F + L + RF * .52
            self.xrect((cx - hw + 14, gy0, cx + hw - 14, gy1), self.glass(), r=3, w=1.8)
            gloss(c, [(cx - hw + 20, gy1 - 3), (cx - hw + 30, gy0 + 3)], 90, 1.4)
        if self.kind == "pickup":
            # tailgate lines
            c.line([(cx - hw + 8, F + L + 4), (cx + hw - 8, F + L + 4)], dark(face, .3), w=1)
        by = y1 - 9
        bumper = CHROME if o.get("chrome") else (66, 66, 74)
        if not o.get("no_bumper"):
            self.xrect((cx - hw + 2, by, cx + hw - 2, by + 6), bumper, r=3, w=2)
            if o.get("chrome"):
                gloss(c, [(cx - hw + 8, by + 1.6), (cx + hw - 20, by + 1.6)], 200, 1)
        ly = F + L + (RF * .55 if t.get("rear_glass") else 1)
        lh = 7 if RF < 24 else 8
        for s in (-1, 1):
            lx = cx + s * (hw - 12)
            col = (110, 40, 40) if o.get("lights_off") else (226, 60, 52)
            self.xrect((lx - 8, ly, lx + 8, ly + lh), col, r=2, w=1.6)
            if not o.get("lights_off"):
                self.xrect((lx - 7 + (s > 0) * 9, ly + 1, lx - 2 + (s > 0) * 9, ly + lh - 1), (250, 160, 70), r=1, outline=False)
        if o.get("tape_light"):
            lx = cx + hw - 12
            self.xline([(lx - 10, ly + 1), (lx + 9, ly + lh - 1)], (200, 200, 196), 3)
        if o.get("plates", True):
            pw = 22
            self.xrect((cx - pw / 2, by - 9, cx + pw / 2, by - 1), o.get("plate_col", (236, 232, 210)), r=1, w=1.4)
            c.line([(cx - 6, by - 5), (cx + 6, by - 5)], (60, 80, 140), w=1.2)
        elif o.get("plate_bracket"):
            c.rect((cx - 11, by - 9, cx + 11, by - 1), None, r=1, w=1.2, outline=(40, 40, 44))
            for s in (-1, 1):
                c.ell((cx + s * 7 - 1, by - 6, cx + s * 7 + 1, by - 4), (160, 160, 166), outline=False)
        if o.get("exhaust"):
            for k in range(2):
                ex = cx + hw - 28 + k * 9
                self.xell((ex - 4.5, by + 1, ex + 4.5, by + 8), CHROME, w=1.6)
                c.ell((ex - 2.5, by + 2.6, ex + 2.5, by + 6.4), (30, 28, 34), outline=False)
                gloss(c, [(ex - 3, by + 2.2), (ex, by + 1.6)], 255, 1)
        if o.get("continental"):
            self.continental(by)
        clip_tint(c, lambda l: l.rect((cx - hw + 3, y0, cx + hw - 3, y1 - 2), (255,) * 3, r=6, outline=False),
                  lambda l, col: l.rect((cx - hw, y0, cx + hw, y0 + 8), col, outline=False), light(face, .4), 90, blur=2)

    def glass(self):
        return (34, 34, 42) if self.o.get("tinted") else GLASS

    def cabin(self):
        t, c, o = self.t, self.c, self.o
        cx, F, W = self.cx, self.F, self.W
        hw = W / 2
        ws0 = F + t["hood"]
        ws1 = ws0 + t["ws"]
        r1 = ws1 + t["roof"]
        rw1 = r1 + t["rw"]
        rf = hw - 15          # half width of the roof
        g = self.glass()
        # side glass slivers beside the roof (the cabin is narrower than the body)
        for s in (-1, 1):
            self.xpoly([(cx + s * (hw - 7), ws0 + 6), (cx + s * (rf + 1), ws1), (cx + s * (rf + 1), r1),
                        (cx + s * (hw - 8), rw1 - 4)], dark(g, .1), w=1.6)
        self.xpoly([(cx - hw + 8, ws0), (cx + hw - 8, ws0), (cx + rf, ws1), (cx - rf, ws1)], g, w=2)
        if t["rw"]:
            self.xpoly([(cx - rf, r1), (cx + rf, r1), (cx + hw - 9, rw1), (cx - hw + 9, rw1)], g, w=2)
        roof_col = o.get("roof_col", light(self.paint, .08))
        self.ppoly([(cx - rf, ws1), (cx + rf, ws1), (cx + rf, r1), (cx - rf, r1)], roof_col, w=2.2)
        if o.get("roof_col"):
            self.m.poly([(cx - rf, ws1), (cx + rf, ws1), (cx + rf, r1), (cx - rf, r1)], CLEAR, outline=False)
        # reflections
        gloss(c, [(cx - hw + 16, ws0 + t["ws"] - 4), (cx - hw + 26, ws0 + 3)], 120, 2)
        gloss(c, [(cx - hw + 30, ws0 + t["ws"] - 3), (cx - hw + 34, ws0 + 5)], 80, 1.2)
        if t["rw"]:
            gloss(c, [(cx - rf + 4, rw1 - 4), (cx - rf + 12, r1 + 4)], 100, 1.8)
        gloss(c, [(cx - rf + 5, ws1 + 6), (cx - rf + 5, r1 - 8)], 110, 1.6)
        if t.get("rails"):
            for s in (-1, 1):
                c.line([(cx + s * (rf - 4), ws1 + 8), (cx + s * (rf - 4), r1 - 8)], (60, 60, 68), w=3)
        if o.get("sunroof"):
            self.xrect((cx - 14, ws1 + 10, cx + 14, ws1 + 30), g, r=2, w=1.6)
        self.cabin_box = (ws0, ws1, r1, rw1, rf)
        if o.get("cracked"):
            fx, fy = cx + hw * .3, ws0 + t["ws"] * .45
            for k in range(7):
                a = k * math.tau / 7 + .3
                c.line([(fx, fy), (fx + math.cos(a) * 16, fy + math.sin(a) * 7)], (210, 226, 240), w=0.8)
        if o.get("lightbar"):
            ly = ws1 + 14
            self.xrect((cx - rf + 2, ly, cx, ly + 9), (226, 50, 50), r=2, w=1.8)
            self.xrect((cx, ly, cx + rf - 2, ly + 9), (50, 90, 226), r=2, w=1.8)
            gloss(c, [(cx - rf + 5, ly + 2.5), (cx - 4, ly + 2.5)], 200, 1.2)
            gloss(c, [(cx + 4, ly + 2.5), (cx + rf - 5, ly + 2.5)], 200, 1.2)
            text(c, (cx, r1 - 12), o.get("roof_num", "12"), 10, (30, 30, 34))

    def cabin_and_bed(self):
        t, c, o = self.t, self.c, self.o
        cx, F, W, L = self.cx, self.F, self.W, self.L
        hw = W / 2
        self.cabin()
        ws0, ws1, r1, rw1, rf = self.cabin_box
        # cab back wall, then the open bed
        b0 = rw1 + 2
        self.prect((cx - hw + 5, rw1 - 2, cx + hw - 5, b0 + 3), dark(self.paint, .12), r=1, w=2)
        bed = (cx - hw + 8, b0 + 3, cx + hw - 8, F + L - 6)
        self.xrect(bed, (64, 60, 66), r=2, w=2.2)
        for x in range(int(bed[0]) + 7, int(bed[2]) - 3, 8):
            c.line([(x, bed[1] + 3), (x, bed[3] - 3)], (82, 78, 86), w=1.6)
            c.line([(x + 1.5, bed[1] + 3), (x + 1.5, bed[3] - 3)], (46, 44, 50), w=0.8)
        for s in (-1, 1):
            wx = cx + s * (hw - 14)
            c.rect((wx - 7, F + L * .77 - 14, wx + 7, F + L * .77 + 14), (78, 74, 80), r=5, w=1.6)
        clip_tint(c, lambda l: l.rect(bed, (255,) * 3, outline=False),
                  lambda l, col: l.rect((bed[0], bed[1], bed[2], bed[1] + 10), col, outline=False), (10, 6, 12), 110, blur=3)
        for item in o.get("bed_items", ()):
            item(self, bed)

    def convertible(self):
        """Open top: windshield frame, then the tuck-and-roll interior."""
        t, c, o = self.t, self.c, self.o
        cx, F, W, L = self.cx, self.F, self.W, self.L
        hw = W / 2
        ws0 = F + t["hood"]
        ws1 = ws0 + t["ws"]
        i1 = ws1 + 74
        g = self.glass()
        self.xpoly([(cx - hw + 9, ws0), (cx + hw - 9, ws0), (cx + hw - 13, ws1), (cx - hw + 13, ws1)], g, w=2)
        self.xline([(cx - hw + 9, ws0), (cx + hw - 9, ws0)], CHROME, 2.6)
        self.xline([(cx - hw + 13, ws1), (cx + hw - 13, ws1)], CHROME, 2.6)
        gloss(c, [(cx - hw + 18, ws1 - 3), (cx - hw + 26, ws0 + 3)], 150, 2)
        cab = (cx - hw + 10, ws1 + 1, cx + hw - 10, i1)
        self.xrect(cab, (240, 232, 216), r=10, w=2.2)
        # seats with rolled pleats
        seat = (232, 222, 204)
        for (sy0, sy1) in ((ws1 + 8, ws1 + 32), (ws1 + 42, i1 - 6)):
            for s in ((-1, 1) if sy0 < ws1 + 20 else (0,)):
                if s == 0:
                    box = (cx - hw + 15, sy0, cx + hw - 15, sy1)
                else:
                    box = (cx + (-hw + 15 if s < 0 else 3), sy0, cx + (-3 if s < 0 else hw - 15), sy1)
                c.rect(box, seat, r=5, w=1.6)
                for k in range(1, 6):
                    x = box[0] + (box[2] - box[0]) * k / 6
                    c.line([(x, box[1] + 3), (x, box[3] - 3)], dark(seat, .16), w=1)
        # steering wheel (driver on the left)
        sx, sy = cx - hw * .42, ws1 + 6
        c.ell((sx - 10, sy - 4, sx + 10, sy + 6), None, w=2.2)
        c.ell((sx - 10, sy - 4, sx + 10, sy + 6), None, w=1, outline=CHROME)
        clip_tint(c, lambda l: l.rect(cab, (255,) * 3, r=10, outline=False),
                  lambda l, col: l.rect((cab[0], cab[1], cab[0] + 14, cab[3]), col, outline=False), (255, 255, 255), 50, blur=3)
        self.cabin_box = (ws0, ws1, i1, i1, hw - 14)

    def front(self):
        t, c, o = self.t, self.c, self.o
        cx, F, W = self.cx, self.F, self.W
        hw = W / 2
        # grille lip and headlights on the nose
        self.xrect((cx - hw * .42, F - 1, cx + hw * .42, F + 4), CHROME if o.get("chrome") else (60, 60, 68), r=2, w=1.6)
        for s in (-1, 1):
            hx = cx + s * (hw - 17)
            col = (70, 70, 78) if o.get("lights_off") else (250, 246, 210)
            self.xrect((hx - 9, F + 1, hx + 9, F + 7), col, r=2, w=1.6)
        # hood seams and side mirrors
        hood_end = F + t["hood"]
        if not o.get("hood_up") and not o.get("no_hood"):
            for s in (-1, 1):
                c.line([(cx + s * hw * .55, F + 10), (cx + s * hw * .5, hood_end - 3)], dark(self.paint, .22), w=1.1)
            gloss(c, [(cx - hw * .35, F + 12), (cx - hw * .3, hood_end - 8)], 120, 2.2)
        for s in (-1, 1):
            mx = cx + s * (hw + 3)
            self.ppoly([(cx + s * (hw - 2), hood_end + 2), (mx + s * 3, hood_end + 1), (mx + s * 4, hood_end + 7), (cx + s * (hw - 2), hood_end + 9)],
                       self.paint, w=1.6)

    def engine_bay(self, y0, y1, empty=False):
        c, cx, hw = self.c, self.cx, self.W / 2
        bay = (cx - hw + 9, y0, cx + hw - 9, y1)
        self.xrect(bay, (46, 44, 52), r=4, w=2)
        if not empty:
            c.rect((cx - hw + 14, y0 + 2, cx + hw - 14, y0 + 8), (70, 72, 80), r=1, w=1.2)    # radiator
            for x in range(int(cx - hw + 17), int(cx + hw - 14), 4):
                c.line([(x, y0 + 3), (x, y0 + 7)], (40, 40, 46), w=0.8)
            c.rect((cx - 16, y0 + 12, cx + 16, y1 - 4), (120, 124, 134), r=3, w=1.6)           # engine
            c.rect((cx - 12, y0 + 14, cx + 12, y1 - 8), self.o.get("valve_col", (200, 56, 50)), r=2, w=1.4)
            c.ell((cx - 9, y0 + 16, cx + 9, y0 + 28), CHROME, w=1.6)                             # air filter
            c.ell((cx - 4, y0 + 19, cx + 4, y0 + 25), (150, 156, 166), outline=False)
            c.rect((cx + hw - 30, y0 + 12, cx + hw - 16, y0 + 24), (36, 36, 40), r=1, w=1.4)    # battery
            c.ell((cx + hw - 28, y0 + 13, cx + hw - 25, y0 + 16), (220, 60, 50), outline=False)
            c.rect((cx - hw + 15, y0 + 14, cx - hw + 26, y0 + 26), (230, 210, 80), r=2, w=1.2)  # fluid tank
            c.line([(cx - hw + 20, y0 + 26), (cx - 16, y0 + 30)], (30, 30, 34), w=1.6)
        else:
            c.rect((cx - 14, y0 + 10, cx + 10, y1 - 6), RUST, r=3, w=1.6)
            c.line([(cx - hw + 14, y0 + 8), (cx + 4, y1 - 8)], (30, 30, 34), w=1.4)
            c.ell((cx + 12, y0 + 12, cx + 22, y0 + 20), (110, 110, 116), w=1.2)

    def hood_up(self):
        """Hood propped open: the engine shows, the hood panel stands up past the nose."""
        t, c = self.t, self.c
        cx, F, hw = self.cx, self.F, self.W / 2
        self.engine_bay(F + 6, F + t["hood"] - 2)
        under = dark(self.paint, .4)
        top_y = F - t["hood"] * .55
        panel = [(cx - hw + 12, F + 4), (cx + hw - 12, F + 4), (cx + hw - 16, top_y), (cx - hw + 16, top_y)]
        c.line([(cx + hw * .5, F + 18), (cx + hw * .45, top_y + 10)], (190, 196, 206), w=1.6)   # prop rod
        self.ppoly(panel, under, w=2.2)
        c.rect((cx - hw + 22, top_y + 6, cx + hw - 22, F - 2), (64, 60, 66), r=3, outline=False)   # insulation pad
        for k in range(4):
            y = top_y + 8 + k * (F - top_y - 12) / 4
            c.line([(cx - hw + 26, y), (cx + hw - 26, y)], (80, 76, 84), w=1)
        self.m.rect((cx - hw + 22, top_y + 6, cx + hw - 22, F - 2), CLEAR, outline=False)

    def continental(self, by):
        """Lowrider continental kit: a spare wheel in a chrome ring behind the bumper."""
        c, cx = self.c, self.cx
        cy = by - 8
        r = 15
        self.xell((cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3), self.paint, w=2.2)
        self.m.ell((cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3), (255, 255, 255), outline=False)
        self.xell((cx - r, cy - r, cx + r, cy + r), CHROME, w=1.8)
        self.xell((cx - r + 4, cy - r + 4, cx + r - 4, cy + r - 4), (236, 196, 90), w=1.2)
        for k in range(16):
            a = k * math.tau / 16
            c.line([(cx, cy), (cx + math.cos(a) * (r - 5), cy + math.sin(a) * (r - 5))], (250, 226, 150), w=0.7)
        c.ell((cx - 4, cy - 4, cx + 4, cy + 4), CHROME, w=1.2)
        gloss(c, [(cx - 9, cy - 8), (cx - 3, cy - 12)], 255, 1.4)

    def details(self):
        o, c = self.o, self.c
        cx, F, L, hw = self.cx, self.F, self.L, self.W / 2
        for (x, y, rx, ry) in o.get("rust", ()):
            lay = c.layer()
            lay.poly(_blob(cx + x * hw, F + y * L, rx, ry, self.rnd), RUST, outline=False, smooth=1)
            lay.poly(_blob(cx + x * hw, F + y * L, rx * .5, ry * .5, self.rnd), dark(RUST, .25), outline=False, smooth=1)
            c.put(lay, alpha=220, mask=self.m.mask())
        for (x, y, r) in o.get("dents", ()):
            px, py = cx + x * hw, F + y * L
            c.arc((px - r, py - r * .6, px + r, py + r * .6), 200, 340, dark(self.paint, .35), w=1.2)
            c.arc((px - r, py - r * .6 + 1.5, px + r, py + r * .6 + 1.5), 20, 160, light(self.paint, .4), w=1)
        for (x0, y0, x1, y1) in o.get("tape", ()):
            self.xline([(cx + x0 * hw, F + y0 * L), (cx + x1 * hw, F + y1 * L)], (198, 200, 204), 4)
            c.line([(cx + x0 * hw, F + y0 * L), (cx + x1 * hw, F + y1 * L)], (226, 228, 232), w=1.4)
        for (x, y, ln, lean) in o.get("antennas", ()):
            bx, by = cx + x * hw, F + y * L
            tx, ty = bx + lean * 1.5, by - ln * 1.5
            c.ell((bx - 2.5, by - 1.5, bx + 2.5, by + 1.5), (40, 40, 44), w=1)
            self.xline([(bx, by), (tx, ty)], (40, 40, 46), 2.0)
            c.line([(bx, by), (tx, ty)], (190, 196, 206), w=0.8)
            c.ell((tx - 2, ty - 2, tx + 2, ty + 2), self.rnd.choice([(230, 60, 50), (240, 200, 60), (40, 40, 44)]), w=1)
        if o.get("dish"):
            x, y = cx + o["dish"][0] * hw, F + o["dish"][1] * L
            c.line([(x, y + 4), (x, y - 6)], (40, 40, 46), w=1.6)
            c.ell((x - 10, y - 16, x + 10, y - 2), (226, 226, 220), w=1.6)
            c.ell((x - 2, y - 11, x + 2, y - 7), (60, 60, 66), outline=False)
        if o.get("side_chrome"):
            for sd in (-1, 1):
                x = cx + sd * (hw - 3)
                self.xline([(x, F + 16), (x, F + L - 14)], CHROME, 2.2)
                gloss(c, [(x - sd * .4, F + 20), (x - sd * .4, F + L * .6)], 220, .8)
        if o.get("pinstripes"):
            gold = (246, 206, 110)
            for s in (-1, 1):
                c.line([(cx, F + 18), (cx + s * 12, F + 30), (cx + s * 26, F + 26), (cx + s * 22, F + 40), (cx + s * 8, F + 46)], gold, w=0.9, smooth=2)
                c.line([(cx, F + L - 16), (cx + s * 14, F + L - 26), (cx + s * 30, F + L - 22), (cx + s * 26, F + L - 34)], gold, w=0.9, smooth=2)
        if o.get("flake"):
            lay = c.layer()
            for _ in range(500):
                x, y = self.rnd.uniform(cx - hw, cx + hw), self.rnd.uniform(F, F + L + self.RF)
                lay.ell((x - .5, y - .5, x + .5, y + .5), (255, 230, 240), outline=False)
            c.put(lay, alpha=120, mask=self.m.mask())
        if o.get("stripes"):
            # racing stripes over the roof and trunk (the hood is up, so they start at the cabin)
            lay = c.layer()
            for s in (-1, 1):
                lay.rect((cx + s * 9 - 5, F + self.t["hood"], cx + s * 9 + 5, F + L + self.RF), o["stripes"], outline=False)
            c.put(lay, alpha=230, mask=self.m.mask())
        if o.get("text_trunk"):
            text(c, (cx, F + L - 18), o["text_trunk"], 10, (250, 250, 246), stroke=.8, stroke_fill=(20, 20, 26))
        if o.get("bungee"):
            y = F + L - 22
            c.line([(cx - hw + 14, y + 4), (cx, y + 9), (cx + hw - 14, y + 4)], (226, 70, 40), w=1.6)
        if o.get("hood_text"):
            text(c, (cx, F + 30), o["hood_text"], 9, (40, 40, 46))
        if o.get("sparkle"):
            for (x, y, r) in o["sparkle"]:
                px, py = cx + x * hw, F + y * L
                c.line([(px - r, py), (px + r, py)], (255, 255, 255), w=1)
                c.line([(px, py - r), (px, py + r)], (255, 255, 255), w=1)

    def save(self, name, folder=CARS, mask=False):
        self.draw()
        im = self.c.final(crop=False)
        im.save(folder / f"{name}.png", optimize=True)
        WRITTEN.append((folder, name))
        print("wrote", (folder / f"{name}.png").relative_to(ROOT), im.size)
        if mask:
            mk = self.m.img.resize((self.iw, self.ih), Image.LANCZOS)
            a = mk.getchannel("A")
            white = Image.new("RGBA", mk.size, (255, 255, 255, 255))
            white.putalpha(ImageChops.multiply(a, im.getchannel("A")))
            white.save(folder / f"{name}_mask.png", optimize=True)
            print("wrote", (folder / f"{name}_mask.png").relative_to(ROOT), white.size)
        return im


def _blob(cx, cy, rx, ry, rnd, n=9, j=.3):
    pts = []
    for i in range(n):
        a = math.tau * i / n
        r = 1 + rnd.uniform(-j, j)
        pts.append((cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r))
    return pts


# bed items for pickups
def bed_toolbox(car, bed):
    c = car.c
    x0, y0, x1, y1 = bed
    c.rect((x0 - 4, y0 - 2, x1 + 4, y0 + 14), (196, 202, 212), r=2, w=2)
    for x in range(int(x0), int(x1), 6):
        c.line([(x, y0 + 1), (x + 4, y0 + 11)], (160, 166, 178), w=0.8)
    gloss(c, [(x0 + 2, y0 + 2), (x1 - 30, y0 + 2)], 200, 1)


def bed_spare_and_gear(car, bed):
    c = car.c
    x0, y0, x1, y1 = bed
    tire_top(c, x0 + 22, y1 - 30, 16, 10, 6)
    c.rect((x1 - 34, y1 - 48, x1 - 8, y1 - 26), (200, 60, 50), r=2, w=1.8)       # gas can
    c.rect((x1 - 26, y1 - 52, x1 - 18, y1 - 47), (60, 60, 66), r=1, w=1)
    c.rect((x0 + 8, y0 + 24, x0 + 40, y0 + 40), (196, 150, 98), r=1, w=1.8)       # box
    c.line([(x0 + 24, y0 + 24), (x0 + 24, y0 + 40)], dark((196, 150, 98), .3), w=1)


def bed_junk(car, bed):
    c = car.c
    x0, y0, x1, y1 = bed
    tire_top(c, x1 - 22, y0 + 26, 14, 8, 5)
    c.poly([(x0 + 6, y1 - 10), (x0 + 30, y1 - 30), (x0 + 44, y1 - 20), (x0 + 22, y1 - 4)], RUST, w=1.6)
    c.line([(x0 + 10, y0 + 18), (x0 + 40, y0 + 50)], (150, 156, 168), w=3)


def cars():
    CARS.mkdir(parents=True, exist_ok=True)
    # customer cars: neutral silver, tintable
    for kind in ("sedan", "hatchback", "coupe", "suv", "pickup", "minivan"):
        opt = {}
        if kind == "pickup":
            opt["bed_items"] = (bed_spare_and_gear,)
        if kind == "suv":
            opt["dims"] = {}
        Car(kind, SILVER, seed=len(kind), **opt).save(kind, mask=True)
    Car("hatchback", (70, 120, 196), seed=4, cracked=True, tape_light=True,
        tape=[(-.5, .31, .1, .4), (-.2, .3, .3, .42), (.3, .05, .7, .12), (-.8, .7, -.5, .9), (.55, .62, .85, .7)],
        dents=[(.5, .2, 8), (-.6, .8, 7)], rust=[(.7, .95, 6, 3)]).save("hatchback_taped")
    Car("minivan", (214, 200, 170), seed=5, top_pad=48, dish=(.0, .66),
        antennas=[(-.55, .3, 34, -6), (-.2, .28, 44, -2), (.15, .32, 38, 4), (.5, .29, 30, 8), (-.6, .52, 28, -10),
                  (.6, .5, 36, 10), (-.35, .45, 22, 0), (.3, .78, 40, 6), (-.62, .8, 26, -8), (.58, .9, 20, 6),
                  (-.8, .12, 18, -6), (.8, .14, 16, 6)]).save("minivan_antennas")
    Car("luxury", (34, 34, 42), seed=6, tinted=True, chrome=True, sunroof=True).save("luxury_black")
    Car("sedan", (44, 50, 64), seed=7, tinted=True, lights_off=True, plates=False, plate_bracket=True).save("no_plates")
    Car("sedan", (36, 36, 44), seed=8, chrome=False, lightbar=True, roof_col=(240, 240, 236), two_tone=(.36, .62), two_tone_col=(240, 240, 236),
        text_trunk="POLICE", plate_col=(236, 232, 210)).save("police_cruiser")
    Car("sedan", (196, 176, 136), seed=9, cracked=True, bungee=True, roof_col=(186, 170, 140),
        patches=[(-.75, .2, 12, 22, (150, 152, 156)), (.6, .55, 10, 18, (120, 140, 110))],
        dents=[(.4, .1, 9), (-.5, .62, 8), (.6, .9, 7)], rust=[(-.8, .95, 8, 4), (.7, .3, 5, 3), (.2, .97, 6, 3)]).save("sedan_beat_up")


def special_vehicles():
    # the player's truck: faded sky blue with a cream roof, chrome toolbox, worn but cared for
    Car("pickup", (104, 164, 196), seed=11, chrome=True, dims={"W": 116, "L": 220},
        roof_col=(240, 230, 206), bed_items=(bed_toolbox, bed_spare_and_gear),
        patches=[(-.8, .14, 10, 16, (168, 168, 160))], rust=[(.82, .96, 7, 3), (-.84, .82, 5, 3)],
        dents=[(.55, .45, 8)]).save("truck", folder=OUT)
    # Scene 9: an old beater pickup with one beautiful thing on it, the exhaust
    Car("pickup", (176, 92, 72), seed=12, exhaust=True, bed_items=(bed_junk,),
        rust=[(-.6, .12, 12, 7), (.5, .3, 9, 5), (.8, .7, 8, 12), (-.3, .9, 14, 5)], dents=[(-.5, .5, 10)],
        patches=[(.6, .1, 12, 10, (150, 152, 156))]).save("junk_truck", folder=OUT)
    # wrecks for the junkyard
    Car("sedan", (110, 150, 150), seed=13, no_hood=True, cracked=True, plates=False, missing_wheels=((0, 1),),
        rust=[(-.6, .2, 14, 8), (.6, .5, 10, 14), (-.2, .9, 16, 6), (.3, .7, 8, 6)], dents=[(.5, .82, 10)]).save("wreck_car_1", folder=OUT)
    Car("coupe", (190, 150, 70), seed=14, cracked=True, no_bumper=True, lights_off=True, plates=False,
        missing_wheels=((1, -1), (0, -1)), rust=[(.6, .2, 12, 10), (-.6, .6, 12, 18), (.1, .95, 18, 5)],
        patches=[(-.3, .15, 16, 10, (150, 152, 156))]).save("wreck_car_2", folder=OUT)
    Car("hatchback", (150, 70, 66), seed=15, no_hood=True, lights_off=True, plates=False, missing_wheels=((1, 1),),
        rust=[(.5, .4, 14, 16), (-.7, .8, 10, 8), (0, .1, 10, 5)], dents=[(-.4, .5, 9)]).save("wreck_car_3", folder=OUT)
    # Lucky's street cars, hoods up
    Car("coupe", (236, 120, 40), seed=16, top_pad=50, hood_up=True, stripes=(30, 30, 36), chrome=True,
        valve_col=(40, 40, 46)).save("street_car_hood_up_1", folder=OUT)
    Car("sedan", (120, 200, 90), seed=17, top_pad=40, hood_up=True, roof_col=(60, 60, 70),
        valve_col=(60, 110, 210)).save("street_car_hood_up_2", folder=OUT)
    # the finale car: candy paint lowrider with gold pinstripes, chrome and a continental kit
    Car("lowrider", (176, 20, 60), seed=18, chrome=True, continental=True, pinstripes=True, side_chrome=True, flake=True,
        sparkle=[(-.5, .1, 4), (.3, .75, 3), (-.2, .9, 3)]).save("lowrider_show_car", folder=OUT)


# ====================================================================== shop
LIFT_CAR_CENTER = None


def lift(up):
    """Two-post lift for Bay 1. Posts stand left and right of a car ~120 wide; four swing arms
    reach under the car's lift points. Up: the carriages and arms ride higher on the posts."""
    global LIFT_CAR_CENTER
    w, h = 200, 300
    c = C(w, h)
    cx, cy = w / 2, 190           # car center on the floor
    LIFT_CAR_CENTER = (cx, cy)
    post_x = (cx - 80, cx + 80)
    base_y = cy + 12              # posts stand a little behind the car's middle
    post_h = 150
    lift_h = 44 if up else 0
    red = (204, 56, 46)
    # floor plates and the hose cover across the bay
    shadow(c, (cx - 96, base_y - 8, cx + 100, base_y + 8), 60, 2, ell=False)
    c.rect((cx - 70, base_y - 4, cx + 70, base_y + 4), (240, 196, 50), r=2, w=1.8)
    for x in range(int(cx - 66), int(cx + 66), 10):
        c.line([(x, base_y - 3), (x + 5, base_y + 3)], (50, 44, 40), w=1.6)
    for px in post_x:
        c.rect((px - 15, base_y - 8, px + 15, base_y + 6), (110, 116, 126), r=2, w=2)
    # arms: from each post's carriage to pads under the car (front and back)
    for px in post_x:
        s = -1 if px < cx else 1
        ay = base_y - 10 - lift_h
        for pad_dy in (-62, 52):
            pad = (cx + s * 44, cy + pad_dy - lift_h)
            c.line([(px, ay), pad], INK, w=7)
            c.line([(px, ay), pad], (176, 182, 192), w=4)
            c.line([(px, ay - 1), (pad[0], pad[1] - 1)], (220, 224, 232), w=1)
            c.ell((pad[0] - 7, pad[1] - 5, pad[0] + 7, pad[1] + 5), (50, 50, 56), w=1.8)
            c.ell((pad[0] - 4, pad[1] - 3, pad[0] + 4, pad[1] + 2), (230, 190, 50), outline=False)
    # posts: tall red columns, we see their face and a cap
    for px in post_x:
        top = base_y - post_h
        c.rect((px - 11, top, px + 11, base_y), red, r=2, w=2.4)
        c.line([(px - 6, top + 6), (px - 6, base_y - 6)], light(red, .35), w=1.6)
        c.line([(px + 6, top + 6), (px + 6, base_y - 6)], dark(red, .3), w=1.4)
        c.rect((px - 13, top - 6, px + 13, top + 4), (90, 96, 106), r=2, w=2)
        # carriage
        cy0 = base_y - 30 - lift_h
        c.rect((px - 14, cy0, px + 14, cy0 + 22), (90, 96, 106), r=2, w=2)
        c.line([(px - 10, cy0 + 4), (px + 10, cy0 + 4)], (150, 156, 166), w=1)
    # overhead bar between the posts (clearance bar) and the control box
    top = base_y - post_h
    c.rect((post_x[0] - 4, top - 4, post_x[1] + 4, top + 4), (90, 96, 106), r=2, w=2)
    c.rect((post_x[0] + 14, base_y - 80, post_x[0] + 26, base_y - 62), (60, 64, 72), r=2, w=1.6)
    c.ell((post_x[0] + 17, base_y - 77, post_x[0] + 23, base_y - 71), (80, 200, 90), outline=False)
    name = "lift_up" if up else "lift_down"
    save(c, name, crop=False)


def shop_lights():
    """Long fluorescent fixture hanging from the ceiling, seen from above."""
    c = C(110, 30)
    c.line([(20, 2), (24, 10)], (60, 60, 66), w=1)
    c.line([(90, 2), (86, 10)], (60, 60, 66), w=1)
    c.rect((6, 10, 104, 20), (226, 228, 232), r=3, w=2.2)
    c.line([(10, 12.5), (100, 12.5)], (255, 255, 255), w=1.2)
    c.rect((8, 19, 102, 26), (255, 250, 220), r=2, w=1.8)      # the glowing tubes peeking out under
    c.line([(12, 22.5), (98, 22.5)], (255, 255, 255), w=1.6)
    save(c, "shop_lights", crop=False)


def light_texture(name, w, h, fn):
    """A soft light shape, grey on black, for Light2D textures and additive glows."""
    im = Image.new("L", (w, h), 0)
    px = im.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = max(0, min(255, int(fn(x, y) * 255)))
    out = Image.merge("RGBA", (im, im, im, Image.new("L", (w, h), 255)))
    OUT.mkdir(parents=True, exist_ok=True)
    out.save(OUT / f"{name}.png", optimize=True)
    WRITTEN.append((OUT, name))
    print("wrote", f"assets/props2/{name}.png", out.size)


def lights_glow():
    """A warm pool of light under a ceiling fixture (use additive blend). Transparent edges."""
    w, h = 320, 200
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y in range(h):
        for x in range(w):
            dx, dy = (x - w / 2) / (w / 2), (y - h / 2) / (h / 2)
            d = math.sqrt(dx * dx * .9 + dy * dy)
            a = max(0.0, 1 - d) ** 1.8
            px[x, y] = (255, 246, 220, int(a * 200))
    im.save(OUT / "lights_glow.png", optimize=True)
    WRITTEN.append((OUT, "lights_glow"))
    print("wrote assets/props2/lights_glow.png", im.size)


def tire_machine():
    """Tire changer: cabinet with a turntable on top, a tower and mount head, a foot pedal."""
    c = C(76, 96)
    body = (204, 56, 46)
    shadow(c, (8, 78, 74, 94), 70, 2)
    box3(c, 10, 62, 40, 56, 90, body)
    for k in range(3):
        c.rect((18 + k * 12, 84, 26 + k * 12, 92), (60, 60, 66), r=1, w=1.4)       # pedals
    c.ell((14, 34, 58, 58), (150, 156, 166), w=2)                                    # turntable
    for k in range(4):
        a = k * math.pi / 2 + .4
        c.line([(36, 46), (36 + math.cos(a) * 18, 46 + math.sin(a) * 10)], (80, 84, 92), w=2)
    c.ell((30, 42, 42, 50), (90, 94, 104), w=1.4)
    # tower behind on the right, with the swing arm and mount head
    c.rect((54, 8, 64, 52), (90, 96, 106), r=2, w=2)
    c.line([(56, 12), (56, 48)], (150, 156, 166), w=1.2)
    c.rect((32, 10, 62, 18), (90, 96, 106), r=2, w=2)
    c.rect((32, 16, 40, 34), (150, 156, 166), r=1, w=1.8)
    c.poly([(30, 34), (42, 34), (38, 40), (32, 40)], (60, 60, 66), w=1.4)
    # bead breaker paddle on the left side
    c.rect((2, 54, 12, 74), (90, 96, 106), r=2, w=1.8)
    gloss(c, [(16, 44), (22, 38)], 160, 1.4)
    save(c, "tire_machine")


def oil_jug(c, x, y, col=(230, 190, 50), s=1.0):
    c.rect((x, y, x + 9 * s, y + 13 * s), col, r=2, w=1.4)
    c.rect((x + 2 * s, y - 3 * s, x + 5 * s, y), (40, 40, 44), r=1, w=1)
    c.rect((x + 1.5 * s, y + 5 * s, x + 7.5 * s, y + 9 * s), (240, 236, 220), r=0, w=0.8)


def small_box(c, x, y, w, h, col=(196, 150, 98)):
    c.rect((x, y + 3, x + w, y + h), dark(col, .15), r=1, w=1.4)
    c.rect((x, y, x + w, y + 4), col, r=1, w=1.4)
    c.line([(x + w / 2, y), (x + w / 2, y + 4)], dark(col, .35), w=0.8)


def parts_shelf_side():
    """Tall metal shelving against the left wall, seen from above: a long top deck with stock,
    and the narrow south end showing the shelf levels."""
    w, h = 52, 270
    c = C(w, h)
    frame = (90, 110, 150)
    top_y, face_y, bot = 4, 200, 266
    shadow(c, (10, 20, 52, 268), 60, 3, ell=False)
    # south end (the face): uprights and three levels with things on them
    c.rect((4, face_y, 48, bot), (70, 70, 78), r=1, w=2.2)
    for y in (face_y + 20, face_y + 42, bot - 3):
        c.rect((4, y - 3, 48, y), (176, 182, 192), r=0, w=1.4)
    oil_jug(c, 9, face_y + 4, (60, 120, 200))
    oil_jug(c, 22, face_y + 4)
    small_box(c, 10, face_y + 26, 26, 13)
    tire_stand(c, 24, bot - 13, 9)
    for x in (4, 44):
        c.rect((x, face_y - 2, x + 4, bot + 2), frame, r=1, w=1.4)
    # the top deck seen from above
    c.rect((2, top_y, 50, face_y + 2), (176, 182, 192), r=2, w=2.2)
    c.rect((6, top_y + 4, 46, face_y - 2), (150, 156, 166), r=1, outline=False)
    rnd = random.Random(3)
    y = top_y + 8
    while y < face_y - 22:
        k = rnd.random()
        if k < .35:
            small_box(c, 8 + rnd.uniform(0, 6), y, 28, 18, rnd.choice([(196, 150, 98), (210, 170, 110)]))
            y += 24
        elif k < .7:
            for i in range(3):
                oil_jug(c, 9 + i * 11, y, rnd.choice([(230, 190, 50), (60, 120, 200), (200, 60, 50)]))
            y += 19
        else:
            tire_top(c, 26, y + 6, 14, 8, 4)
            y += 24
    for x in (2, 46):
        for yy in (top_y, face_y - 4):
            c.rect((x, yy, x + 4, yy + 4), frame, r=1, w=1)
    gloss(c, [(5, 10), (5, face_y - 10)], 120, 1)
    save(c, "parts_shelf_side", crop=False)


SHELF_BACK = dict(w=284, h=70, levels=(24, 46, 66), bays=3)


def parts_shelf_back():
    """Shelving against the back wall: we see its front, three bays by three levels, empty
    shelves so the stock overlays (shelf_items_*) can fill them."""
    w, h = SHELF_BACK["w"], SHELF_BACK["h"]
    c = C(w, h)
    frame = (90, 110, 150)
    c.rect((4, 2, w - 4, h - 2), (64, 64, 72), r=1, w=2.2)          # back panel in shadow
    for y in SHELF_BACK["levels"]:
        c.rect((4, y - 4, w - 4, y), (186, 190, 200), r=0, w=1.6)
        c.line([(6, y - 3), (w - 6, y - 3)], (230, 232, 238), w=0.8)
    c.rect((2, 0, w - 2, 5), (186, 190, 200), r=1, w=1.8)            # top
    for k in range(SHELF_BACK["bays"] + 1):
        x = 4 + k * (w - 12) / SHELF_BACK["bays"]
        c.rect((x, 0, x + 4, h), frame, r=1, w=1.6)
        c.line([(x + 1.2, 2), (x + 1.2, h - 2)], light(frame, .4), w=.8)
    save(c, "parts_shelf_back", crop=False)


def shelf_items(name, kind):
    """Stock for one shelf bay of parts_shelf_back (about 88 x 20; bottom = the shelf)."""
    c = C(88, 22)
    rnd = random.Random(len(name))
    if kind == "oil":
        for i in range(7):
            oil_jug(c, 4 + i * 11.5, 7, rnd.choice([(230, 190, 50), (60, 120, 200), (200, 60, 50), (60, 150, 90)]))
    elif kind == "tires":
        for i in range(5):
            tire_stand(c, 12 + i * 16, 12, 9.5)
    else:
        x = 3
        for i in range(4):
            bw = rnd.uniform(16, 22)
            bh = rnd.uniform(11, 17)
            small_box(c, x, 21 - bh, bw, bh, rnd.choice([(196, 150, 98), (210, 170, 110), (150, 170, 200)]))
            x += bw + 2
    save(c, name, crop=False)


def bay_door_closed():
    """Bay 1's roll-up door, fixed and closed: same size and placement as props/bay_door_half."""
    c = Canvas(126, 96, SS, ol=OL)
    door = (226, 228, 232)
    c.rect((0, 0, 126, 96), door, r=0)
    for y in range(7, 90, 7):
        c.line([(1, y), (125, y)], dark(door, .22), w=1.1)
        c.line([(1, y + 1.4), (125, y + 1.4)], (255, 255, 255), w=0.6)
    c.rect((0, 0, 126, 5), dark(door, .3), r=0, w=1.4)                         # hood at the top
    hl = c.layer()
    hl.rect((0, 0, 40, 96), (255, 255, 255), outline=False)
    c.put(hl, alpha=40, blur=8)
    c.rect((0, 88, 126, 96), (150, 156, 168), r=0, w=1.6)                     # bottom bar
    c.rect((54, 82, 72, 90), (60, 60, 66), r=2, w=1.2)                        # handle
    c.rect((100, 74, 108, 84), (60, 60, 66), r=1, w=1)                        # lock
    c.save(OUT / "bay_door_closed.png", crop=False)
    WRITTEN.append((OUT, "bay_door_closed"))


def cot():
    """Folding camp cot, long side facing us."""
    c = C(110, 50)
    canvas = (96, 120, 72)
    shadow(c, (8, 32, 106, 48), 60, 2)
    for x in (12, 96):
        c.line([(x, 30), (x - 4, 44)], (150, 156, 166), w=2)
        c.line([(x, 30), (x + 4, 44)], (150, 156, 166), w=2)
    c.rect((6, 6, 104, 30), canvas, r=4)
    c.rect((6, 26, 104, 33), dark(canvas, .25), r=3)
    c.line([(6, 6), (104, 6)], (150, 156, 166), w=2.4)
    c.rect((10, 8, 30, 22), (236, 232, 220), r=5, w=1.6)                      # pillow
    c.poly([(40, 8), (100, 9), (100, 28), (44, 28)], (150, 70, 60), w=1.6)    # blanket
    for x in (56, 72, 88):
        c.line([(x, 9), (x - 2, 28)], dark((150, 70, 60), .25), w=1)
    gloss(c, [(42, 11), (70, 11)], 90, 1.2)
    save(c, "cot")


def small_tv():
    """Old TV on a little stand."""
    c = C(50, 64)
    shadow(c, (6, 54, 48, 64), 60, 2)
    for x in (12, 38):
        c.line([(x, 46), (x, 60)], (60, 60, 66), w=2)
    box3(c, 8, 42, 40, 44, 50, (150, 100, 60))
    c.rect((6, 4, 44, 38), (110, 104, 100), r=4)
    c.rect((6, 2, 44, 8), (140, 134, 128), r=3)
    c.rect((10, 10, 36, 32), (60, 90, 100), r=5, w=1.8)
    gloss(c, [(13, 26), (20, 13)], 120, 1.6)
    c.ell((37, 12, 42, 17), (40, 40, 44), w=1)
    c.ell((37, 21, 42, 26), (40, 40, 44), w=1)
    c.line([(20, 2), (14, -4)], INK, w=1.2)
    c.line([(30, 2), (36, -4)], INK, w=1.2)
    save(c, "small_tv")


def envelope():
    c = C(26, 18)
    c.rect((5, 1, 21, 6), (120, 170, 100), r=1, w=1.2)          # bills peeking out
    c.rect((3, 4, 23, 16), (226, 206, 160), r=1, w=1.6)
    c.poly([(3, 4), (13, 10), (23, 4)], (210, 188, 140), w=1.2)
    c.rect((3, 14, 23, 16), dark((226, 206, 160), .2), r=0, w=1)
    save(c, "envelope")


def flyer():
    c = C(20, 24)
    c.poly([(2, 4), (17, 2), (18, 22), (3, 22)], (248, 244, 230), w=1.4)
    c.rect((5, 5, 15, 11), (220, 80, 60), r=0, outline=False)
    for y in (14, 17, 20):
        c.line([(5, y), (15, y - .3)], (110, 110, 120), w=0.8)
    save(c, "flyer")


def certificate2():
    c = C(30, 26)
    c.rect((2, 2, 28, 24), (70, 110, 170), r=1)
    c.rect((5, 5, 25, 21), (250, 246, 230), r=0, w=1)
    for y in (9, 12, 15):
        c.line([(8, y), (22, y)], (150, 140, 120), w=0.9)
    c.ell((17, 15, 23, 21), (230, 190, 60), w=0.9)
    save(c, "certificate2")


def hang_sign(name, word, col):
    """Small sign hanging from a hook on a string; the hook is at the top center."""
    c = C(50, 34)
    c.line([(25, 1), (8, 12)], (90, 80, 70), w=1)
    c.line([(25, 1), (42, 12)], (90, 80, 70), w=1)
    c.ell((23, 0, 27, 4), (150, 156, 166), w=1)
    c.rect((4, 11, 46, 31), (250, 246, 236), r=3, w=1.8)
    c.rect((6, 13, 44, 29), col, r=2, outline=False)
    text(c, (25, 21.5), word, 9 if len(word) < 6 else 7.5, (255, 255, 255), stroke=0.6, stroke_fill=dark(col, .4))
    save(c, name, crop=False)


def coffee_mug():
    c = C(14, 14)
    c.arc((7, 4, 13, 11), 270, 90, INK, w=1.6)
    c.rect((2, 3, 10, 12), (200, 60, 50), r=2, w=1.4)
    c.ell((2, 1.5, 10, 5), (70, 44, 30), w=1.2)
    save(c, "coffee_mug")


# ====================================================================== night / junkyard
def tire_pile():
    """A big messy heap of old tires: a hiding spot."""
    c = C(100, 74)
    shadow(c, (6, 54, 100, 74), 80, 3)
    rnd = random.Random(21)
    spots = [(24, 56), (50, 58), (76, 56), (36, 42), (64, 42), (50, 28), (18, 40), (82, 40), (46, 14)]
    for (x, y) in spots:
        if rnd.random() < .3 and y > 30:
            tire_stand(c, x + rnd.uniform(-2, 2), y - 6, 13)
        else:
            tire_top(c, x + rnd.uniform(-3, 3), y - 8 + rnd.uniform(-2, 2), 16, 9, 6)
    tire_stand(c, 88, 58, 11)
    save(c, "tire_pile")


def floodlight_pole():
    """Tall pole with a two-lamp head; the base sits on the ground at the bottom center."""
    c = C(70, 230)
    cx = 35
    shadow(c, (cx - 12, 220, cx + 20, 230), 70, 2)
    c.rect((cx - 9, 218, cx + 9, 228), (150, 150, 146), r=2, w=2)
    c.rect((cx - 4, 28, cx + 4, 222), (130, 136, 146), r=2, w=2.2)
    c.line([(cx - 1.5, 32), (cx - 1.5, 218)], (200, 206, 216), w=1)
    c.rect((cx + 3, 150, cx + 11, 170), (90, 96, 106), r=1, w=1.6)           # junction box
    for k in range(4):
        y = 70 + k * 30
        c.line([(cx - 4, y), (cx + 4, y)], (90, 96, 106), w=1.2)            # climbing pegs
    c.rect((cx - 28, 20, cx + 28, 28), (90, 96, 106), r=2, w=2)              # cross arm
    for s in (-1, 1):
        lx = cx + s * 18
        c.poly([(lx - 13, 6), (lx + 13, 6), (lx + 11, 22), (lx - 11, 22)], (70, 76, 86), w=2)
        c.rect((lx - 10, 18, lx + 10, 25), (255, 246, 200), r=2, w=1.6)
        gloss(c, [(lx - 9, 9), (lx - 2, 9)], 120, 1)
    save(c, "floodlight_pole")


def radio_crate():
    c = C(44, 48)
    wood = (186, 140, 90)
    shadow(c, (4, 38, 44, 48), 60, 2)
    box3(c, 4, 40, 18, 28, 46, wood)
    for y in (32, 39):
        c.line([(6, y), (38, y)], dark(wood, .35), w=1)
    text(c, (22, 36), "", 6, INK)
    # boombox on top
    c.rect((8, 6, 36, 22), (50, 52, 60), r=3, w=1.8)
    c.line([(12, 6), (16, 0), (28, 0), (32, 6)], INK, w=1.6)
    for x in (15, 29):
        c.ell((x - 5, 9, x + 5, 19), (90, 94, 104), w=1.2)
        c.ell((x - 2, 12, x + 2, 16), (30, 30, 34), outline=False)
    c.rect((19, 9, 25, 13), (120, 220, 160), r=1, w=0.8)
    c.line([(34, 6), (42, -2)], (150, 156, 166), w=1)
    save(c, "radio_crate")


def dog():
    """Junkyard dog standing, side on, facing right (flip it for left)."""
    c = C(50, 38)
    fur = (120, 84, 56)
    shadow(c, (6, 30, 46, 38), 60, 2)
    for x in (13, 19, 33, 39):
        c.rect((x - 2.4, 22, x + 2.4, 34), dark(fur, .15) if x in (19, 39) else fur, r=1.5, w=1.6)
    c.line([(8, 14), (2, 8)], INK, w=4)                                         # tail
    c.line([(8, 14), (2, 8)], fur, w=2)
    c.rect((8, 11, 40, 26), fur, r=7)                                           # body
    c.rect((12, 12, 34, 18), light(fur, .2), r=4, outline=False)
    c.rect((14, 20, 36, 26), (60, 44, 36), r=4, outline=False)
    c.rect((8, 11, 40, 26), None, r=7)
    c.ell((32, 3, 48, 17), fur)                                                 # head
    c.rect((42, 9, 50, 16), light(fur, .15), r=3)                               # muzzle
    c.ell((47, 9, 50, 12), INK, outline=False)                                  # nose
    c.poly([(34, 6), (36, 0), (40, 5)], dark(fur, .3), w=1.4)                   # ear
    c.ell((41, 7, 44, 10), INK, outline=False)
    c.rect((34, 14, 40, 18), (200, 50, 46), r=1, w=1)                           # collar
    save(c, "dog")


def fence_gap():
    """A cut hole in chain-link fence with the flap bent out. Feet = the fence's ground line."""
    sys.path.insert(0, str(ROOT / "tools"))
    import make_maps as mm
    w, h = 110, 74
    c = Canvas(w, h, 2, ol=3.0)
    y = 58
    rnd = random.Random(2)
    lay = c.layer()
    mm.chainlink(lay, (0, y - 50, w, y), rnd)
    hm = mm.Mask(c, 255)
    hm.poly(mm.hole_shape(w / 2 - 8, y, 50, 42), 0)
    ramp = c.layer()        # fade the mesh out at the left and right ends so it blends into a map fence
    c.put(lay, mask=hm.im)
    mm.fence_hole_edges(c, w / 2 - 8, y, 50, 42, rnd)
    im = c.final(crop=False)
    a = im.getchannel("A")
    fade = Image.new("L", im.size, 255)
    px = fade.load()
    for x in range(w):
        v = int(255 * min(1, x / 10, (w - 1 - x) / 10))
        for yy in range(h):
            px[x, yy] = v
    im.putalpha(ImageChops.multiply(a, fade))
    im.save(OUT / "fence_gap.png", optimize=True)
    WRITTEN.append((OUT, "fence_gap"))
    print("wrote assets/props2/fence_gap.png", im.size)


def flashlight_cone():
    w, h = 512, 256

    def f(x, y):
        dx = x / w
        dy = (y - h / 2) / (h / 2)
        if dx <= 0:
            return 0
        spread = 0.08 + dx * 0.92        # beam widens away from the lens
        edge = max(0.0, 1 - abs(dy) / spread)
        edge = edge ** 0.7
        fall = (1 - dx) ** 1.3 * min(1, dx * 30)
        return edge * fall
    light_texture("flashlight_cone", w, h, f)


def light_pool():
    w = 512

    def f(x, y):
        d = math.hypot(x - w / 2, y - w / 2) / (w / 2)
        return max(0.0, 1 - d) ** 1.6
    light_texture("light_pool", w, w, f)


# ====================================================================== Lucky's
def food_truck():
    """Food truck parked facing down: we see its roof and its front (windshield, grille).
    The serving window is on its west side with the awning out."""
    w, L, face = 150, 232, 40
    c = C(w + 10, L + face + 10)
    cx = 80
    body = (90, 190, 186)
    cream = (246, 236, 210)
    x0, x1 = cx - 60, cx + 60
    shadow(c, (x0 + 4, 30, x1 + 12, L + face + 8), 80, 3, ell=False)
    for y in (40, L - 30):
        for s in (-1, 1):
            c.rect((cx + s * 58 - 6, y - 16, cx + s * 58 + 6, y + 16), (36, 36, 42), r=4)
    # front face (south): windshield, grille, bumper, headlights
    fy0, fy1 = L - 4, L + face
    c.rect((x0 + 4, fy0, x1 - 4, fy1 - 2), body, r=6, w=2.6)
    c.rect((x0 + 12, fy0 + 4, x1 - 12, fy0 + 18), GLASS, r=3, w=1.8)
    gloss(c, [(x0 + 18, fy0 + 15), (x0 + 26, fy0 + 6)], 140, 1.6)
    c.rect((cx - 18, fy0 + 22, cx + 18, fy0 + 30), CHROME, r=2, w=1.6)
    for s in (-1, 1):
        c.ell((cx + s * 40 - 6, fy0 + 21, cx + s * 40 + 6, fy0 + 31), (250, 246, 210), w=1.6)
    c.rect((x0 + 2, fy1 - 9, x1 - 2, fy1 - 2), CHROME, r=3, w=1.8)
    for s in (-1, 1):
        c.rect((cx + s * 44 - 8, fy1 - 6, cx + s * 44 + 8, fy1 + 2), (30, 30, 36), r=2, w=1.6)
    # roof
    c.rect((x0, 10, x1, L), cream, r=10, w=2.6)
    c.rect((x0, L - 70, x1, L), body, r=10, outline=False)
    c.rect((x0, 10, x1, L), None, r=10, w=2.6)
    c.line([(x0 + 2, L - 70), (x1 - 2, L - 70)], dark(body, .3), w=1.4)
    for (vx, vy) in ((cx - 20, 50), (cx + 22, 110)):
        c.rect((vx - 14, vy - 10, vx + 14, vy + 10), (176, 182, 192), r=2, w=1.8)
        for k in range(4):
            c.line([(vx - 10, vy - 6 + k * 4), (vx + 10, vy - 6 + k * 4)], (120, 126, 136), w=1)
    c.ell((cx + 14, 150, cx + 36, 162), (150, 156, 166), w=1.6)          # chimney cap
    gloss(c, [(x0 + 8, 20), (x0 + 8, L - 80)], 120, 2)
    # awning out to the west over the serving window, striped
    aw = [(x0 + 2, 70), (x0 - 4, 70), (x0 - 4, 170), (x0 + 2, 170)]
    lay = c.layer()
    for i, y in enumerate(range(70, 170, 12)):
        lay.rect((x0 - 8, y, x0 + 4, y + 12), (230, 80, 70) if i % 2 == 0 else (250, 246, 236), outline=False)
    c.put(lay)
    c.rect((x0 - 8, 70, x0 + 4, 170), None, r=1, w=2)
    # menu board sign on the roof edge
    c.rect((cx - 34, L - 60, cx + 34, L - 40), (250, 230, 120), r=3, w=2)
    text(c, (cx, L - 50), "TACOS", 11, (200, 50, 46), stroke=.6, stroke_fill=(120, 30, 30))
    save(c, "food_truck")


def picnic_table():
    c = C(96, 64)
    wood = (186, 132, 82)
    shadow(c, (6, 46, 96, 64), 70, 2)
    for x in (16, 80):
        c.line([(x, 34), (x - 6, 54)], dark(wood, .3), w=3)
        c.line([(x, 34), (x + 6, 54)], dark(wood, .3), w=3)
    box3(c, 2, 94, 46, 50, 54, wood)                    # front bench
    box3(c, 6, 90, 4, 8, 12, light(wood, .05))          # back bench
    box3(c, 8, 88, 14, 36, 41, wood)                    # table top
    for x in (28, 48, 68):
        c.line([(x, 15), (x, 35)], dark(wood, .2), w=1)
    gloss(c, [(12, 17), (40, 17)], 100, 1.2)
    c.ell((60, 20, 72, 26), (240, 236, 226), w=1.2)     # paper plate
    c.rect((32, 20, 38, 28), (220, 60, 50), r=1, w=1)   # hot sauce
    save(c, "picnic_table")


def string_lights():
    """One sagging span of party bulbs. Ends are at (0, 4) and (width, 4); stretch it on x."""
    w, h = 320, 44
    c = C(w, h)
    pts = [(x, 4 + 26 * math.sin(math.pi * x / w)) for x in range(0, w + 1, 8)]
    c.line(pts, (40, 36, 40), w=1.4)
    cols = [(255, 220, 120), (255, 150, 110), (140, 220, 255), (255, 240, 190), (190, 255, 150)]
    for i, x in enumerate(range(12, w - 4, 22)):
        y = 4 + 26 * math.sin(math.pi * x / w)
        col = cols[i % len(cols)]
        glow = c.layer()
        glow.ell((x - 8, y - 2, x + 8, y + 14), col, outline=False)
        c.put(glow, alpha=90, blur=3)
        c.line([(x, y), (x, y + 3)], (40, 36, 40), w=1.4)
        c.ell((x - 3.5, y + 2, x + 3.5, y + 11), col, w=1.2)
        c.ell((x - 1.5, y + 3.5, x + .5, y + 6), (255, 255, 255), outline=False)
    save(c, "string_lights", crop=False)


def jukebox():
    c = C(50, 70)
    shadow(c, (4, 60, 50, 70), 70, 2)
    wood = (150, 70, 50)
    c.rect((6, 22, 44, 66), wood, r=3)
    c.ell((6, 2, 44, 42), wood)
    c.rect((6, 22, 44, 66), None, r=3)
    c.rect((7, 21, 43, 26), wood, outline=False)
    # glowing tube arch
    for k, col in enumerate([(255, 120, 60), (255, 220, 90), (120, 220, 255)]):
        c.arc((10 + k * 3, 6 + k * 3, 40 - k * 3, 38 - k * 3), 180, 360, col, w=2.2)
    c.rect((12, 22, 38, 36), (40, 40, 50), r=2, w=1.6)                       # record window
    c.ell((18, 25, 32, 33), (20, 20, 24), w=1)
    c.ell((23, 27.5, 27, 30.5), (230, 60, 60), outline=False)
    c.rect((12, 40, 38, 48), (250, 240, 200), r=1, w=1.2)                    # song cards
    for x in range(15, 37, 5):
        c.line([(x, 42), (x, 46)], (150, 140, 120), w=.8)
    c.rect((12, 52, 38, 62), (176, 182, 192), r=1, w=1.4)                    # speaker grille
    for x in range(15, 37, 3):
        c.line([(x, 53), (x, 61)], (110, 116, 126), w=.7)
    gloss(c, [(10, 30), (14, 12)], 140, 1.4)
    save(c, "jukebox")


def canopy_post():
    """One of the old gas canopy posts, with its concrete foot."""
    c = C(34, 170)
    cx = 17
    shadow(c, (cx - 8, 158, cx + 16, 170), 70, 2)
    c.rect((cx - 13, 152, cx + 13, 168), (196, 188, 176), r=2, w=2)
    c.rect((cx - 7, 4, cx + 7, 156), (236, 232, 224), r=1, w=2.2)
    for y in range(20, 150, 28):
        c.rect((cx - 7, y, cx + 7, y + 10), (204, 56, 46), outline=False)
    c.rect((cx - 7, 4, cx + 7, 156), None, r=1, w=2.2)
    c.line([(cx - 3.5, 8), (cx - 3.5, 150)], (255, 255, 255), w=1)
    c.rect((cx - 10, 0, cx + 10, 6), (150, 156, 166), r=1, w=1.8)
    save(c, "canopy_post")


# ====================================================================== Vega's
def turntable():
    """Round display platform for the show car, seen from above at an angle (an ellipse)."""
    w, h = 300, 270
    c = C(w + 10, h + 26)
    cx, cy = (w + 10) / 2, h / 2 + 4
    rx, ry = w / 2, h / 2
    side = 16
    shadow(c, (cx - rx + 10, cy - ry + 26, cx + rx + 10, cy + ry + side + 6), 70, 4)
    c.ell((cx - rx, cy - ry + side, cx + rx, cy + ry + side), (60, 60, 70))
    c.rect((cx - rx, cy, cx + rx, cy + side), (60, 60, 70), outline=False)
    c.line([(cx - rx, cy), (cx - rx, cy + side)], INK, w=2.4)
    c.line([(cx + rx, cy), (cx + rx, cy + side)], INK, w=2.4)
    # little lights round the rim
    for k in range(18):
        a = math.pi * k / 17
        x = cx - math.cos(a) * (rx - 6)
        y = cy + math.sin(a) * (ry - 2) + side * .55
        c.ell((x - 2.5, y - 2.5, x + 2.5, y + 2.5), (255, 236, 160), w=1)
    c.ell((cx - rx, cy - ry, cx + rx, cy + ry), (196, 200, 210), w=2.6)
    c.ell((cx - rx + 10, cy - ry + 9, cx + rx - 10, cy + ry - 9), (150, 156, 168), w=1.6)
    for k in range(12):
        a = math.tau * k / 12
        c.line([(cx + math.cos(a) * 20, cy + math.sin(a) * 18), (cx + math.cos(a) * (rx - 12), cy + math.sin(a) * (ry - 10))],
               (170, 176, 188), w=1)
    hl = c.layer()
    hl.ell((cx - rx * .8, cy - ry * .85, cx - rx * .05, cy - ry * .15), (255, 255, 255), outline=False)
    c.put(hl, alpha=60, blur=14)
    c.ell((cx - 14, cy - 12, cx + 14, cy + 12), (120, 126, 136), w=1.6)
    save(c, "turntable")


def trophy(c, x, y, s, col=(236, 196, 70)):
    c.rect((x - 5 * s, y - 4 * s, x + 5 * s, y), (60, 50, 50), r=1, w=1.2)
    c.line([(x, y - 4 * s), (x, y - 8 * s)], col, w=2 * s)
    c.poly([(x - 6 * s, y - 16 * s), (x + 6 * s, y - 16 * s), (x + 3 * s, y - 8 * s), (x - 3 * s, y - 8 * s)], col, w=1.2)
    c.arc((x - 9 * s, y - 16 * s, x - 3 * s, y - 10 * s), 90, 270, col, w=1.2)
    c.arc((x + 3 * s, y - 16 * s, x + 9 * s, y - 10 * s), 270, 90, col, w=1.2)
    c.line([(x - 3 * s, y - 14 * s), (x - 2 * s, y - 10 * s)], (255, 250, 220), w=1)


def trophy_shelf():
    w, h = 130, 74
    c = C(w, h)
    wood = (90, 52, 40)
    c.rect((4, 4, w - 4, h - 2), dark(wood, .2), r=2, w=2.2)
    for y in (34, 66):
        c.rect((4, y - 4, w - 4, y), light(wood, .2), r=0, w=1.6)
    c.rect((2, 1, w - 2, 6), light(wood, .1), r=1, w=1.8)
    rnd = random.Random(31)
    for i, x in enumerate(range(16, w - 8, 20)):
        trophy(c, x, 30, rnd.uniform(.8, 1.15), rnd.choice([(236, 196, 70), (206, 212, 222), (210, 140, 80)]))
    for i, x in enumerate(range(14, w - 8, 26)):
        if i % 2:
            trophy(c, x + 4, 62, 1.2)
        else:
            c.rect((x - 8, 46, x + 10, 62), (236, 196, 70), r=1, w=1.4)            # plaque
            c.rect((x - 5, 49, x + 7, 59), (60, 40, 40), r=0, outline=False)
    save(c, "trophy_shelf")


def tool_chest():
    c = C(70, 66)
    red = (200, 40, 50)
    shadow(c, (4, 50, 70, 66), 70, 2)
    for x in (12, 58):
        c.ell((x - 4, 56, x + 4, 63), (40, 40, 44), w=1.4)
    box3(c, 6, 64, 4, 18, 58, red)
    for k, y in enumerate(range(21, 56, 7)):
        c.line([(9, y), (61, y)], dark(red, .4), w=1)
        c.rect((26, y + 2, 44, y + 4), CHROME, r=1, outline=False)
    c.rect((14, 6, 30, 14), (40, 40, 46), r=1, w=1.2)              # a ratchet tray on top
    c.line([(36, 10), (54, 8)], CHROME, w=2)
    gloss(c, [(9, 8), (9, 52)], 120, 1.4)
    save(c, "tool_chest")


def security_camera():
    """Small wall camera on its bracket; the mount is at the top center."""
    c = C(30, 24)
    c.rect((12, 1, 18, 6), (200, 200, 196), r=1, w=1.4)
    c.line([(15, 6), (15, 10)], (60, 60, 66), w=2)
    c.poly([(5, 8), (24, 8), (26, 16), (7, 18)], (226, 226, 220), w=1.8)
    c.ell((20, 13, 27, 20), (40, 40, 46), w=1.4)
    c.ell((22, 15, 25, 18), (90, 120, 160), outline=False)
    c.ell((7, 10, 10, 13), (230, 40, 40), outline=False)
    save(c, "security_camera", crop=False)


def guard_booth():
    """Guard booth for x 1150-1290, y 700-820 on Vega's map: 140 x 120, feet at the bottom."""
    w, h = 140, 120
    c = C(w, h)
    wall = (236, 222, 200)
    roof_y1 = 46
    c.rect((6, roof_y1 - 2, w - 6, h - 2), wall, r=0)
    c.rect((6, h - 14, w - 6, h - 2), (134, 40, 52), r=0)
    c.rect((14, roof_y1 + 10, 84, roof_y1 + 44), (226, 184, 92), r=1, w=2.2)     # big window
    c.rect((18, roof_y1 + 14, 80, roof_y1 + 40), (100, 140, 184), r=0, w=1.4)
    gloss(c, [(24, roof_y1 + 36), (34, roof_y1 + 16)], 110, 2)
    c.line([(49, roof_y1 + 14), (49, roof_y1 + 40)], (226, 184, 92), w=2)
    c.rect((96, roof_y1 + 8, 126, h - 2), (120, 90, 70), r=0, w=2)               # door
    c.rect((101, roof_y1 + 14, 121, roof_y1 + 30), (100, 140, 184), r=0, w=1.2)
    c.ell((118, roof_y1 + 44, 122, roof_y1 + 48), (226, 184, 92), w=.8)
    c.rect((6, roof_y1 - 2, w - 6, h - 2), None, r=0, w=2.4)
    c.rect((0, 2, w, roof_y1), (196, 98, 66), r=2, w=2.6)                         # tile roof
    for y in range(8, roof_y1 - 2, 8):
        for x in range(4 + (y // 8 % 2) * 7, w - 4, 14):
            c.arc((x, y - 2, x + 14, y + 6), 0, 180, dark((196, 98, 66), .3), w=1)
    hl = c.layer()
    hl.rect((0, 2, 50, roof_y1), (255, 255, 255), outline=False)
    c.put(hl, alpha=40, blur=8)
    c.rect((0, roof_y1 - 5, w, roof_y1 + 1), dark((196, 98, 66), .2), r=0, w=2)
    save(c, "guard_booth", crop=False)


def loading_dock_crates():
    c = C(130, 76)
    wood = (196, 150, 98)
    shadow(c, (6, 56, 130, 76), 70, 2)
    box3(c, 6, 50, 32, 42, 72, wood)
    box3(c, 46, 96, 36, 46, 74, light(wood, .05))
    box3(c, 14, 46, 6, 14, 34, light(wood, .08))
    box3(c, 96, 124, 50, 56, 72, (110, 130, 170))
    for (x0, x1, y0, y1) in ((6, 50, 42, 72), (46, 96, 46, 74), (14, 46, 14, 34)):
        c.line([(x0 + 2, y0 + 2), (x1 - 2, y1 - 2)], dark(wood, .25), w=1.4)
        c.line([(x0 + 2, (y0 + y1) / 2), (x1 - 2, (y0 + y1) / 2)], dark(wood, .25), w=1)
    text(c, (71, 60), "FRAGILE", 6, (190, 50, 46))
    c.rect((60, 30, 84, 38), (60, 140, 220), r=1, w=1)        # shrink-wrap tag
    save(c, "loading_dock_crates")


# ====================================================================== main
def preview():
    PREVIEW.mkdir(parents=True, exist_ok=True)
    ims = []
    for folder, name in WRITTEN:
        im = Image.open(folder / f"{name}.png").convert("RGBA")
        ims.append((name, im))
    cols_w = 1600
    x = y = 10
    rh = 0
    pos = []
    for name, im in ims:
        if x + im.width > cols_w:
            x, y = 10, y + rh + 24
            rh = 0
        pos.append((x, y))
        x += im.width + 14
        rh = max(rh, im.height)
    sheet = Image.new("RGBA", (cols_w, y + rh + 30), (150, 140, 135, 255))
    d = ImageDraw.Draw(sheet)
    for (name, im), (px, py) in zip(ims, pos):
        sheet.alpha_composite(im, (px, py))
        d.text((px, py + im.height + 2), name, fill=(30, 22, 26))
    sheet.save(PREVIEW / "props2_preview.png")
    print("wrote tests/output/props2_preview.png", sheet.size)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # shop
    lift(False)
    lift(True)
    print("lift: car center is at", LIFT_CAR_CENTER, "from the image's top-left")
    shop_lights()
    lights_glow()
    tire_machine()
    parts_shelf_side()
    parts_shelf_back()
    shelf_items("shelf_items_oil", "oil")
    shelf_items("shelf_items_tires", "tires")
    shelf_items("shelf_items_boxes", "boxes")
    bay_door_closed()
    cot()
    small_tv()
    envelope()
    flyer()
    certificate2()
    hang_sign("open_sign", "OPEN", (60, 150, 80))
    hang_sign("closed_sign", "CLOSED", (200, 56, 50))
    coffee_mug()
    # night
    tire_pile()
    floodlight_pole()
    radio_crate()
    dog()
    fence_gap()
    flashlight_cone()
    light_pool()
    # Lucky's
    food_truck()
    picnic_table()
    string_lights()
    jukebox()
    canopy_post()
    # Vega's
    turntable()
    trophy_shelf()
    tool_chest()
    security_camera()
    guard_booth()
    loading_dock_crates()
    # vehicles
    special_vehicles()
    cars()
    if "preview" in sys.argv[1:]:
        preview()


if __name__ == "__main__":
    main()

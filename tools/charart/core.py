"""Drawing core for the character part generator (see tools/make_character_parts.py).

Every part sheet has the same grid: 5 columns (idle, walk 1-4) x 3 rows (front, back, side
facing right). Frames are 96 x 160 (drawn at half size in the world, so they stay sharp on
phones). Feet are at the bottom center.

Parts are drawn in greys with dark outlines; the game tints them. A part can have up to four
sheets drawn in this order:  _b (fixed colors, under)  main (tint 1)  _a (tint 2)  _f (fixed, on top)
"""
import math
from PIL import Image, ImageDraw, ImageChops

FW, FH = 96, 160
OY = 16                      # headroom: everything is drawn this far down so tall hair/hats fit
COLS, ROWS = 5, 3
SS = 4                       # supersampling
FRONT, BACK, SIDE = 0, 1, 2

INK = (30, 22, 26, 255)
L = (255, 255, 255, 255)     # lit
M = (226, 226, 226, 255)     # mid
S = (190, 190, 190, 255)     # shade
D = (150, 150, 150, 255)     # deep shade
OUTLINE = 2.4                # outline width in frame pixels

# (leg swing -1..1, body bob) per column. Column 0 = idle.
CYCLE = [(0, 0), (1, 0), (0, -2), (-1, 0), (0, -2)]


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def chaikin(pts, n=3, closed=True):
    """Rounds off a rough polygon into a smooth blob."""
    for _ in range(n):
        out = []
        m = len(pts) if closed else len(pts) - 1
        for i in range(m):
            p, q = pts[i], pts[(i + 1) % len(pts)]
            out.append((p[0] * 0.75 + q[0] * 0.25, p[1] * 0.75 + q[1] * 0.25))
            out.append((p[0] * 0.25 + q[0] * 0.75, p[1] * 0.25 + q[1] * 0.75))
        if not closed:
            out = [pts[0]] + out + [pts[-1]]
        pts = out
    return pts


def mirror(pts, cx=48):
    return [(2 * cx - x, y) for x, y in pts]


class Pose:
    """Where the body parts are in one frame."""

    def __init__(self, row, col):
        sw, bob = CYCLE[col]
        self.row, self.col, self.sw, self.bob = row, col, sw, bob
        self.front, self.back, self.side = row == FRONT, row == BACK, row == SIDE
        b = bob
        if self.side:
            self.hc = (50, 42 + b)
            self.torso = (37, 70 + b, 63, 102 + b)
            hip = (50, 102 + b)
            if sw != 0:
                a = math.radians(22)
                fwd = (hip[0] + math.sin(a) * 30, 133)
                bwd = (hip[0] - math.sin(a) * 30, 133)
                far, near = (fwd, bwd) if sw > 0 else (bwd, fwd)
            else:
                far, near = (hip[0] - 3, 133), (hip[0] + 5, 128)
            self.legs = [((hip[0] - 1, hip[1]), far), ((hip[0] + 1, hip[1]), near)]
            sh = (50, 77 + b)
            aa = math.radians(-26 * sw)
            self.arms = [(sh, (sh[0] + math.sin(aa) * 25, sh[1] + math.cos(aa) * 25))]
            back_a = math.radians(26 * sw)
            self.back_arm = ((47, 77 + b), (47 + math.sin(back_a) * 24, 77 + b + math.cos(back_a) * 24))
        else:
            self.hc = (48, 42 + b)
            self.torso = (30, 70 + b, 66, 102 + b)
            lift_l = 5 if sw > 0 else 0
            lift_r = 5 if sw < 0 else 0
            self.legs = [((40, 101 + b), (40, 133 - lift_l)), ((56, 101 + b), (56, 133 - lift_r))]
            s = sw * 2
            self.arms = [((31, 77 + b), (27, 100 + b + s)), ((65, 77 + b), (69, 100 + b - s))]
            self.back_arm = None

    # helpers
    def y(self, v):
        return v + self.bob


class Pen:
    """One frame of one sheet, drawn supersampled."""

    def __init__(self):
        self.img = Image.new("RGBA", (FW * SS, FH * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    # ---- shape primitives: ('ell', box) ('rr', box, r) ('cap', p0, p1, w) ('poly', pts) ('ln', pts, w)
    @staticmethod
    def _draw(d, sh, color, g):
        k = sh[0]
        if k == "ell":
            x0, y0, x1, y1 = sh[1]
            d.ellipse([(x0 - g) * SS, (y0 - g + OY) * SS, (x1 + g) * SS, (y1 + g + OY) * SS], fill=color)
        elif k == "rr":
            x0, y0, x1, y1 = sh[1]
            r = sh[2]
            d.rounded_rectangle([(x0 - g) * SS, (y0 - g + OY) * SS, (x1 + g) * SS, (y1 + g + OY) * SS],
                                radius=max(0, (r + g)) * SS, fill=color)
        elif k == "cap":
            p0, p1, w = sh[1], sh[2], sh[3]
            rad = w / 2 + g
            d.line([(p0[0] * SS, (p0[1] + OY) * SS), (p1[0] * SS, (p1[1] + OY) * SS)], fill=color, width=int(2 * rad * SS))
            for p in (p0, p1):
                d.ellipse([(p[0] - rad) * SS, (p[1] - rad + OY) * SS, (p[0] + rad) * SS, (p[1] + rad + OY) * SS], fill=color)
        elif k == "poly":
            pts = [(x * SS, (y + OY) * SS) for x, y in sh[1]]
            d.polygon(pts, fill=color)
            if g > 0:
                d.line(pts + [pts[0]], fill=color, width=int(2 * g * SS), joint="curve")
                for x, y in pts:
                    d.ellipse([x - g * SS, y - g * SS, x + g * SS, y + g * SS], fill=color)
        elif k == "ln":
            pts = [(x * SS, (y + OY) * SS) for x, y in sh[1]]
            w = sh[2] + 2 * g
            d.line(pts, fill=color, width=max(1, int(w * SS)), joint="curve")
            for x, y in (pts[0], pts[-1]):
                d.ellipse([x - w / 2 * SS, y - w / 2 * SS, x + w / 2 * SS, y + w / 2 * SS], fill=color)

    def mask_of(self, shapes):
        m = Image.new("L", self.img.size, 0)
        md = ImageDraw.Draw(m)
        for sh in shapes:
            self._draw(md, sh, 255, 0)
        return m

    def group(self, shapes, fill=L, outline=OUTLINE, rim=True):
        """Outlined, filled shapes merged into one blob. Returns its mask for shading."""
        if outline:
            for sh in shapes:
                self._draw(self.d, sh, INK, outline)
        for sh in shapes:
            self._draw(self.d, sh, fill, 0)
        mask = self.mask_of(shapes)
        if rim and fill == L:
            self.rim(mask)
        return mask

    def paint(self, mask, shapes, color):
        """Paint shapes, but only inside mask (for shading, stripes, patterns)."""
        tmp = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        td = ImageDraw.Draw(tmp)
        for sh in shapes:
            self._draw(td, sh, color, 0)
        if mask is not None:
            a = ImageChops.multiply(tmp.getchannel("A"), mask)
            tmp.putalpha(a)
        self.img.alpha_composite(tmp)

    def rim(self, mask, dx=-3, dy=-3, color=S, hi=True):
        """Soft lighting: shade the lower-right edge of a shape, light the upper-left."""
        shifted = ImageChops.offset(mask, int(dx * SS), int(dy * SS))
        crescent = ImageChops.subtract(mask, shifted)
        tmp = Image.new("RGBA", self.img.size, color)
        tmp.putalpha(crescent)
        self.img.alpha_composite(tmp)

    def lines(self, pts, w=1.3, color=INK, mask=None):
        self.paint(mask, [("ln", pts, w)], color)

    def shape(self, sh, color, mask=None):
        self.paint(mask, [sh], color)

    def empty(self):
        return self.img.getbbox() is None


class Canvas:
    """All the sheets one part draws into for one frame, keyed (part, tint)."""

    def __init__(self):
        self.pens = {}

    def pen(self, part="", tint="m"):
        key = (part, tint)
        if key not in self.pens:
            self.pens[key] = Pen()
        return self.pens[key]

    # shortcuts
    @property
    def m(self):
        return self.pen("", "m")

    @property
    def a(self):
        return self.pen("", "a")

    @property
    def f(self):
        return self.pen("", "f")

    @property
    def b(self):
        return self.pen("", "b")


TINT_SUFFIX = {"b": "_b", "m": "", "a": "_a", "f": "_f"}


def render_item(fn):
    """Runs a part's draw function over every frame. Returns {file_suffix: sheet image}."""
    sheets = {}
    for row in range(ROWS):
        for col in range(COLS):
            c = Canvas()
            fn(c, Pose(row, col))
            for (part, tint), pen in c.pens.items():
                if pen.empty():
                    continue
                suffix = ("_" + part if part else "") + TINT_SUFFIX[tint]
                if suffix not in sheets:
                    sheets[suffix] = Image.new("RGBA", (FW * COLS, FH * ROWS), (0, 0, 0, 0))
                small = pen.img.resize((FW, FH), Image.LANCZOS)
                sheets[suffix].paste(small, (col * FW, row * FH))
    return sheets


# ---- placement helpers (head-relative and erasing) ----------------------

def H(p, pts):
    """Points given relative to the head center."""
    return [(p.hc[0] + x, p.hc[1] + y) for x, y in pts]


def HB(p, box):
    x0, y0, x1, y1 = box
    return (p.hc[0] + x0, p.hc[1] + y0, p.hc[0] + x1, p.hc[1] + y1)


def HP(p, x, y):
    return (p.hc[0] + x, p.hc[1] + y)


def erase(pen, shapes):
    """Cut shapes out of what's already drawn (holes, rips)."""
    m = pen.mask_of(shapes)
    a = ImageChops.subtract(pen.img.getchannel("A"), m)
    pen.img.putalpha(a)


def blob(pts, n=3):
    return ("poly", chaikin(pts, n))

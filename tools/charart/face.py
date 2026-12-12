"""Body, head and face parts."""
from .core import *

WHITE = (250, 250, 246, 255)
PUPIL = (24, 18, 22, 255)
SHINE = (255, 255, 255, 255)


# ---------------------------------------------------------------- body
def body_base(c, p):
    """Skin under the clothes: legs, torso, hands and arms (arms are their own sheet so they
    draw over the shirt)."""
    m = c.m
    legs = [("cap", h, (a[0], a[1] - 2), 14) for h, a in p.legs]
    if p.side:
        if p.back_arm:
            sh, hand = p.back_arm
            mk = m.group([("cap", sh, hand, 10), ("ell", (hand[0] - 5, hand[1] - 5, hand[0] + 5, hand[1] + 5))], fill=S)
        m.group(legs[:1], fill=S)
        m.group(legs[1:])
    else:
        m.group(legs)
    x0, y0, x1, y1 = p.torso
    m.group([("rr", (x0 + 1, y0, x1 - 1, y1), 9)])
    # arms (drawn over the shirt; sleeves draw over these)
    ar = c.pen("arms")
    for sh, hand in p.arms:
        ar.group([("cap", sh, hand, 10)])
        mk = ar.group([("ell", (hand[0] - 5.5, hand[1] - 5, hand[0] + 5.5, hand[1] + 6))])
        if not p.side:
            ar.lines([(hand[0] - 2, hand[1] + 3), (hand[0] - 1, hand[1] + 5)], 0.9, mask=mk)


# ---------------------------------------------------------------- heads
HEAD_SHAPES = {
    "round": lambda p: [("ell", HB(p, (-25, -25, 25, 25)))],
    "oval": lambda p: [("ell", HB(p, (-23, -27, 23, 26)))],
    "square": lambda p: [("rr", HB(p, (-25, -24, 25, 25)), 13)],
    "heart": lambda p: [blob(H(p, [(-26, -10), (-20, -24), (0, -28), (20, -24), (26, -10), (23, 8), (10, 22), (0, 27), (-10, 22), (-23, 8)]))],
    "wide": lambda p: [("ell", HB(p, (-28, -24, 28, 24)))],
    "long": lambda p: [("rr", HB(p, (-23, -27, 23, 27)), 18)],
}


def make_head(shape):
    def draw(c, p):
        m = c.m
        # neck
        if p.side:
            m.group([("rr", (p.hc[0] - 7, p.y(60), p.hc[0] + 5, p.y(76)), 3)], fill=S)
        else:
            m.group([("rr", (p.hc[0] - 6, p.y(60), p.hc[0] + 6, p.y(76)), 3)], fill=S)
        shapes = HEAD_SHAPES[shape](p)
        if p.side:
            shapes = [("ell", HB(p, (-25, -25, 25, 25)))] if shape in ("round", "heart") else shapes
            mk = m.group(shapes)
            ear = m.group([("ell", HB(p, (-9, -4, -1, 9)))])
            m.lines(H(p, [(-3, -1), (-6, 2.5), (-3, 6)]), 1.1, color=D, mask=ear)
            # jaw shadow
            m.paint(mk, [("ell", HB(p, (-14, 14, 16, 34)))], (236, 236, 236, 255))
        else:
            w = 28 if shape == "wide" else 25
            for sx in (-1, 1):
                ear = m.group([("ell", HB(p, (sx * w - 5, -6, sx * w + 5, 10)))])
                m.lines(H(p, [(sx * (w - 1), -1), (sx * (w + 1), 3), (sx * (w - 1), 7)]), 1.1, color=D, mask=ear)
            mk = m.group(shapes)
            if p.back:
                m.lines(H(p, [(-4, 20), (0, 22), (4, 20)]), 1.0, color=D, mask=mk)
    return draw


# ---------------------------------------------------------------- eyes
def eye_pos(p):
    if p.side:
        return [HP(p, 14, 4)]
    return [HP(p, -9, 4), HP(p, 9, 4)]


def make_eyes(kind):
    """Eye whites on _b, iris tinted (eye color) on main, pupils/lids/lashes on _f."""
    def draw(c, p):
        if p.back:
            return
        sq = 0.62 if p.side else 1.0          # side view eyes are narrower
        for i, (x, y) in enumerate(eye_pos(p)):
            out = -1 if (i == 0 and not p.side) else 1   # which way is "outer"
            ox = x + (1.5 if p.side else 0)
            if kind == "dots":
                c.f.shape(("ell", (x - 3 * sq, y - 4, x + 3 * sq, y + 4)), PUPIL)
                c.f.shape(("ell", (x - 1.6 * sq, y - 2.6, x, y - 1)), SHINE)
                continue
            if kind == "happy":
                c.f.lines([(x - 5 * sq, y + 2), (x, y - 3), (x + 5 * sq, y + 2)], 2.0)
                continue
            w, h, ir = {"round": (5, 6, 3.6), "big": (6.5, 7.5, 4.6), "sleepy": (5.2, 6, 3.6),
                        "narrow": (6, 3.4, 3.0), "almond": (6, 4.6, 3.4), "lashes": (5, 6, 3.6),
                        "determined": (5.5, 6, 3.4), "tired": (5, 5.6, 3.4), "wide": (6, 7, 2.8),
                        "starry": (6, 7, 4.4)}[kind]
            w *= sq
            if kind == "almond":
                white = ("poly", chaikin([(x - w, y), (x - w * 0.3, y - h), (x + w * 0.6, y - h), (x + w, y - 1),
                                          (x + w * 0.4, y + h * 0.9), (x - w * 0.5, y + h * 0.8)], 2))
            else:
                white = ("ell", (x - w, y - h, x + w, y + h))
            wm = c.b.group([white], fill=WHITE, outline=1.6, rim=False)
            ix = ox + (0.5 if not p.side else 1.5)
            iy = y + (1.0 if kind != "narrow" else 0.3)
            irx = ir * (0.75 if p.side else 1)
            c.m.paint(wm, [("ell", (ix - irx, iy - ir, ix + irx, iy + ir))], L)
            c.m.paint(wm, [("ell", (ix - irx, iy - ir, ix + irx, iy - ir * 0.2))], S)
            c.f.paint(wm, [("ell", (ix - irx * 0.5, iy - ir * 0.5, ix + irx * 0.5, iy + ir * 0.5))], PUPIL)
            c.f.paint(wm, [("ell", (ix - irx * 0.75, iy - ir * 0.9, ix - irx * 0.05, iy - ir * 0.2))], SHINE)
            if kind in ("big", "starry"):
                c.f.paint(wm, [("ell", (ix + irx * 0.3, iy + ir * 0.3, ix + irx * 0.7, iy + ir * 0.7))], SHINE)
            # upper lid
            lid_w = 2.2
            if kind == "sleepy":
                lid_y = y - h * 0.15
                c.f.paint(wm, [("rr", (x - w - 1, y - h - 2, x + w + 1, lid_y), 1)], (0, 0, 0, 0))
                erase(c.b, [("rr", (x - w - 2, y - h - 3, x + w + 2, lid_y), 1)])
                erase(c.m, [("rr", (x - w - 2, y - h - 3, x + w + 2, lid_y), 1)])
                erase(c.f, [("rr", (x - w - 2, y - h - 3, x + w + 2, lid_y - 1), 1)])
                c.f.lines([(x - w - 0.5, lid_y), (x + w + 0.5, lid_y)], 2.2)
                continue
            if kind == "determined":
                y_in = y - h * 0.3
                y_out = y - h - 0.5
                if p.side:
                    pts = [(x - w, y_out), (x + w, y_in)]
                else:
                    pts = [(x + out * w, y_out), (x - out * w, y_in)]
                cut = [("poly", [pts[0], pts[1], (pts[1][0], y - h - 4), (pts[0][0], y - h - 4)])]
                for pen in (c.b, c.m, c.f):
                    erase(pen, cut)
                c.f.lines(pts, 2.4)
                continue
            c.f.paint(None, [("ln", [(x - w, y - h * 0.3), (x - w * 0.5, y - h * 0.95), (x + w * 0.5, y - h * 0.95),
                                     (x + w, y - h * 0.3)], lid_w)], INK)
            if kind == "lashes":
                if p.side:
                    tips = [(x + w + 1, y - h), (x + w + 3, y - h * 0.4)]
                    base = [(x + w * 0.4, y - h * 0.9), (x + w * 0.9, y - h * 0.5)]
                else:
                    tips = [(x + out * (w + 3), y - h * 0.9), (x + out * (w + 2), y - h * 0.2)]
                    base = [(x + out * w * 0.6, y - h * 0.85), (x + out * w, y - h * 0.4)]
                for b0, t in zip(base, tips):
                    c.f.lines([b0, t], 1.5)
            if kind == "tired":
                c.f.lines([(x - w * 0.8, y + h + 1.5), (x, y + h + 2.6), (x + w * 0.8, y + h + 1.5)], 1.0,
                          color=(120, 90, 100, 200))
            if kind == "starry":
                c.f.paint(wm, [("poly", [(ix, iy - 2), (ix + 0.6, iy - 0.6), (ix + 2, iy), (ix + 0.6, iy + 0.6),
                                         (ix, iy + 2), (ix - 0.6, iy + 0.6), (ix - 2, iy), (ix - 0.6, iy - 0.6)])], SHINE)
    return draw


# ---------------------------------------------------------------- brows
def make_brows(kind):
    def draw(c, p):
        if p.back:
            return
        for i, (x, y) in enumerate(eye_pos(p)):
            y -= 11
            out = -1 if (i == 0 and not p.side) else 1
            if p.side:
                out = 1
                x += 1
            sq = 0.7 if p.side else 1.0
            def X(t):
                return x + out * t * sq
            w = {"normal": 2.6, "thick": 4.2, "thin": 1.6, "arched": 2.4, "angry": 3.0, "worried": 2.6,
                 "straight": 2.8, "unibrow": 3.2, "bushy": 4.6, "short": 3.0}[kind]
            if kind == "arched":
                pts = [(X(-5), y + 2), (X(0), y - 2.5), (X(5), y + 1)]
            elif kind == "angry":
                pts = [(X(-5), y + 2.5), (X(5), y - 2)]
            elif kind == "worried":
                pts = [(X(-5), y - 1.5), (X(5), y + 2)]
            elif kind == "straight":
                pts = [(X(-5), y), (X(5), y)]
            elif kind == "short":
                pts = [(X(-1), y), (X(3), y)]
            elif kind == "unibrow":
                if p.side:
                    pts = [(X(-6), y), (X(0), y - 1.5), (X(5), y)]
                else:
                    pts = [(X(-9), y + 0.5), (X(0), y - 1), (X(5), y + 0.5)]
            else:
                pts = [(X(-5), y + 1), (X(0), y - 1.5), (X(5), y + 0.5)]
            mk = c.m.group([("ln", pts, w)], outline=0.9, rim=False)
            if kind == "bushy":
                for t in (-4, -1, 2, 5):
                    c.m.lines([(X(t), y - 1), (X(t + 1.5), y - 4)], 1.6)
            c.m.paint(mk, [("ln", [(a, b + w * 0.35) for a, b in pts], w * 0.4)], S)
    return draw


# ---------------------------------------------------------------- noses
def make_nose(kind):
    def draw(c, p):
        if p.back:
            return
        m = c.m
        if p.side:
            x, y = HP(p, 24, 5)
            shapes = {
                "button": [("ell", (x - 3, y + 1, x + 4, y + 8))],
                "small": [("ell", (x - 2, y + 2, x + 2.5, y + 7))],
                "long": [("poly", [(x - 1, y - 4), (x + 6, y + 7), (x - 1, y + 8)])],
                "wide": [("ell", (x - 3, y + 1, x + 5, y + 9))],
                "pointy": [("poly", [(x - 1, y - 2), (x + 7, y + 6), (x, y + 8)])],
                "round": [("ell", (x - 3, y, x + 6, y + 9))],
                "hooked": [blob([(x - 1, y - 4), (x + 5, y + 2), (x + 6, y + 6), (x + 2, y + 9), (x - 1, y + 8)], 2)],
                "line": [("ell", (x - 2, y + 2, x + 3, y + 7))],
            }[kind]
            mk = m.group(shapes, rim=False)
            m.rim(mk, -1.5, -1.5)
            m.lines([(x - 1, y + 7), (x + 1, y + 7.5)], 1.0, color=D)
            return
        x, y = HP(p, 0, 10)
        if kind == "line":
            m.lines([(x - 0.5, y - 4), (x + 1.5, y + 1), (x - 1.5, y + 2)], 1.3, color=INK)
            return
        if kind == "small":
            m.shape(("ell", (x - 2.5, y - 1, x + 2.5, y + 2.5)), D)
            return
        shapes = {
            "button": [("ell", (x - 3.5, y - 2.5, x + 3.5, y + 3))],
            "long": [("poly", chaikin([(x, y - 9), (x + 3.5, y + 2), (x, y + 4), (x - 3.5, y + 2)], 2))],
            "wide": [("ell", (x - 5.5, y - 2.5, x + 5.5, y + 3.5))],
            "pointy": [("poly", [(x, y - 7), (x + 3.5, y + 3), (x - 3.5, y + 3)])],
            "round": [("ell", (x - 4.5, y - 4, x + 4.5, y + 4))],
            "hooked": [("poly", chaikin([(x, y - 8), (x + 3, y - 2), (x + 3.5, y + 3), (x - 3.5, y + 3), (x - 2, y - 2)], 2))],
        }[kind]
        mk = m.group(shapes, outline=1.3, rim=False)
        m.rim(mk, -1.6, -1.6)
        for sx in (-1, 1):
            m.shape(("ell", (x + sx * 2 - 1, y + 1, x + sx * 2 + 1, y + 2.4)), D)
    return draw


# ---------------------------------------------------------------- mouths
TEETH = (250, 250, 245, 255)
MOUTH_IN = (90, 30, 40, 255)
TONGUE = (226, 112, 120, 255)


def make_mouth(kind):
    """Lines and teeth are fixed (_f). Lips, where a mouth has them, are tinted (lip color)."""
    def draw(c, p):
        if p.back:
            return
        if p.side:
            x, y = HP(p, 19, 16)
            if kind in ("grin", "open", "gap", "o"):
                mk = c.f.group([("poly", chaikin([(x - 2, y - 2), (x + 5, y - 2), (x + 4, y + 3), (x, y + 3)], 2))],
                               fill=MOUTH_IN, outline=1.3, rim=False)
                if kind in ("grin", "gap"):
                    c.f.paint(mk, [("rr", (x - 3, y - 3, x + 6, y - 0.6), 0)], TEETH)
            elif kind == "lips":
                c.m.group([("ell", (x - 1, y - 2.5, x + 5, y + 2.5))], outline=1.1, rim=False)
                c.f.lines([(x - 1, y), (x + 5, y)], 1.0)
            elif kind in ("frown", "serious"):
                c.f.lines([(x - 1, y + 1), (x + 4, y)], 1.6)
            else:
                c.f.lines([(x - 1, y - 1), (x + 3, y + 1), (x + 5, y)], 1.6)
            return
        x, y = HP(p, 0, 16)
        if kind == "smile":
            c.f.lines([(x - 6, y - 1.5), (x - 3, y + 1.5), (x + 3, y + 1.5), (x + 6, y - 1.5)], 1.8)
        elif kind == "neutral":
            c.f.lines([(x - 4, y), (x + 4, y)], 1.8)
        elif kind == "smirk":
            c.f.lines([(x - 5, y + 0.5), (x + 2, y + 0.5), (x + 6, y - 2.5)], 1.8)
        elif kind == "serious":
            c.f.lines([(x - 5, y + 1), (x, y), (x + 5, y + 1)], 1.8)
        elif kind == "frown":
            c.f.lines([(x - 5, y + 2), (x, y - 0.5), (x + 5, y + 2)], 1.8)
        elif kind == "o":
            c.f.group([("ell", (x - 2.5, y - 2.5, x + 2.5, y + 3))], fill=MOUTH_IN, outline=1.3, rim=False)
        elif kind == "lips":
            mk = c.m.group([blob([(x - 6, y), (x - 3, y - 2.5), (x, y - 1.5), (x + 3, y - 2.5), (x + 6, y),
                                  (x + 3, y + 3), (x - 3, y + 3)], 2)], outline=1.2, rim=False)
            c.m.paint(mk, [("rr", (x - 7, y + 0.5, x + 7, y + 4), 1)], S)
            c.f.lines([(x - 5.5, y), (x + 5.5, y)], 1.0)
        else:   # open mouths: grin, open, gap
            shape = blob([(x - 7, y - 2), (x + 7, y - 2), (x + 5, y + 4), (x, y + 6), (x - 5, y + 4)], 2)
            mk = c.f.group([shape], fill=MOUTH_IN, outline=1.4, rim=False)
            if kind in ("grin", "gap"):
                c.f.paint(mk, [("rr", (x - 8, y - 3, x + 8, y + 0.8), 0)], TEETH)
                if kind == "gap":
                    c.f.paint(mk, [("rr", (x - 0.6, y - 3, x + 0.6, y + 1), 0)], MOUTH_IN)
            if kind == "open":
                c.f.paint(mk, [("ell", (x - 4, y + 1.5, x + 4, y + 8))], TONGUE)
    return draw


# ---------------------------------------------------------------- marks
FRECKLE = (150, 85, 55, 150)
BLUSH = (240, 110, 120, 90)
SCAR = (255, 236, 230, 170)
SCAR_LINE = (150, 80, 80, 170)


def make_marks(kind):
    def draw(c, p):
        f = c.f
        side = p.side
        if p.back:
            return
        cheeks = [HP(p, 16, 10)] if side else [HP(p, -13, 10), HP(p, 13, 10)]
        if kind == "freckles":
            for cx, cy in cheeks:
                for dx, dy in ((-3, -1), (0, 1), (3, -1), (-1, 3), (2, 3), (4, 1)):
                    f.shape(("ell", (cx + dx - 0.8, cy + dy - 0.8, cx + dx + 0.8, cy + dy + 0.8)), FRECKLE)
            if not side:
                for dx in (-2, 0, 2):
                    x, y = HP(p, dx, 6)
                    f.shape(("ell", (x - 0.7, y - 0.7, x + 0.7, y + 0.7)), FRECKLE)
        elif kind == "blush":
            for cx, cy in cheeks:
                f.shape(("ell", (cx - 5, cy - 2.5, cx + 5, cy + 2.5)), BLUSH)
        elif kind == "cheek_scar":
            cx, cy = cheeks[-1]
            f.lines([(cx - 3, cy - 5), (cx + 2, cy + 4)], 2.0, color=SCAR)
            for t in (0.25, 0.5, 0.75):
                px, py = lerp((cx - 3, cy - 5), (cx + 2, cy + 4), t)
                f.lines([(px - 2, py + 0.5), (px + 2, py - 0.5)], 0.8, color=SCAR_LINE)
        elif kind == "eye_scar":
            ex, ey = eye_pos(p)[-1]
            f.lines([(ex + 1, ey - 16), (ex - 1, ey + 12)], 1.8, color=SCAR_LINE)
        elif kind == "mole":
            x, y = HP(p, 20 if side else 8, 19)
            f.shape(("ell", (x - 1.2, y - 1.2, x + 1.2, y + 1.2)), (80, 45, 35, 230))
        elif kind == "bandage":
            cx, cy = cheeks[0]
            mk = f.group([("rr", (cx - 6, cy - 2.6, cx + 6, cy + 2.6), 2)], fill=(236, 196, 150, 255), outline=1.1, rim=False)
            f.paint(mk, [("rr", (cx - 2, cy - 2.6, cx + 2, cy + 2.6), 0)], (214, 170, 125, 255))
        elif kind == "grease":
            cx, cy = cheeks[-1]
            f.shape(blob([(cx - 5, cy - 2), (cx + 4, cy - 4), (cx + 6, cy), (cx - 2, cy + 2)], 2), (40, 36, 40, 120))
            x, y = HP(p, 14 if side else -6, -16)
            f.shape(blob([(x - 4, y), (x + 3, y - 2), (x + 4, y + 1), (x - 2, y + 2)], 2), (40, 36, 40, 100))
        elif kind == "beauty_mark":
            x, y = HP(p, 17, 0) if side else HP(p, 14, 1)
            f.shape(("ell", (x - 1, y - 1, x + 1, y + 1)), (60, 35, 30, 255))
        elif kind == "forehead_scar":
            x, y = HP(p, 10 if side else 4, -16)
            f.lines([(x - 5, y + 2), (x + 4, y - 2)], 1.8, color=SCAR)
    return draw


# ---------------------------------------------------------------- facial hair
def make_facial_hair(kind):
    def draw(c, p):
        m = c.m
        if p.back:
            if kind in ("full", "long", "chinstrap"):
                for sx in (-1, 1):
                    m.group([("poly", H(p, [(sx * 24, 8), (sx * 25, 14), (sx * 21, 18)]))], fill=S)
            return
        x, y = (p.hc[0], p.hc[1])
        stub = (255, 255, 255, 90)
        if p.side:
            jaw_front = 22
            if kind == "stubble":
                m.paint(None, [blob(H(p, [(-2, 8), (14, 12), (22, 17), (18, 25), (6, 25), (-1, 16)]), 2)], stub)
            elif kind in ("full", "long", "chinstrap", "goatee", "soul"):
                if kind == "full":
                    pts = [(-3, 4), (2, 4), (12, 12), (17, 19), (23, 20), (22, 28), (14, 30), (3, 25), (-2, 14)]
                elif kind == "long":
                    pts = [(-3, 4), (2, 4), (12, 12), (17, 19), (23, 20), (21, 34), (12, 42), (6, 36), (-2, 14)]
                elif kind == "chinstrap":
                    pts = [(-3, 4), (0, 4), (6, 16), (14, 23), (22, 22), (22, 26), (12, 28), (2, 22), (-2, 12)]
                elif kind == "goatee":
                    pts = [(15, 20), (22, 20), (22, 28), (17, 29)]
                else:
                    pts = [(18, 20), (21, 20), (21, 24), (19, 24)]
                mk = m.group([blob(H(p, pts), 2)])
                for t in range(3):
                    m.lines(H(p, [(6 + t * 5, 18 + t * 2), (8 + t * 5, 24 + t * 2)]), 1.0, color=S, mask=mk)
            if kind in ("mustache", "full", "long", "handlebar", "goatee"):
                pts = [(14, 13), (23, 12), (24, 15), (16, 16)]
                if kind == "handlebar":
                    pts = [(13, 13), (23, 12), (24, 15), (16, 16), (12, 17), (11, 14)]
                m.group([blob(H(p, pts), 2)])
            if kind == "sideburns":
                m.group([("rr", HB(p, (-2, 4, 4, 16)), 2)])
            return
        if kind == "stubble":
            m.paint(None, [blob(H(p, [(-23, 4), (-14, 14), (-6, 22), (0, 24), (6, 22), (14, 14), (23, 4), (22, 14),
                                      (14, 24), (0, 27), (-14, 24), (-22, 14)]), 2)], stub)
            return
        if kind == "sideburns":
            for sx in (-1, 1):
                m.group([("rr", HB(p, (sx * 23 - 2.5, 0, sx * 23 + 2.5, 14)), 2)])
            return
        if kind in ("full", "long", "chinstrap"):
            if kind == "full":
                pts = [(-25, 0), (-21, 0), (-16, 12), (-8, 19), (8, 19), (16, 12), (21, 0), (25, 0),
                       (24, 16), (14, 28), (0, 31), (-14, 28), (-24, 16)]
            elif kind == "long":
                pts = [(-25, 0), (-21, 0), (-16, 12), (-8, 19), (8, 19), (16, 12), (21, 0), (25, 0),
                       (24, 18), (14, 34), (0, 44), (-14, 34), (-24, 18)]
            else:
                pts = [(-25, 0), (-22, 0), (-14, 18), (-6, 24), (6, 24), (14, 18), (22, 0), (25, 0),
                       (23, 16), (12, 27), (0, 29), (-12, 27), (-23, 16)]
            mk = m.group([blob(H(p, pts), 2)])
            erase(m, [("ell", HB(p, (-8, 11, 8, 21)))])
            for t in (-12, -6, 0, 6, 12):
                m.lines(H(p, [(t, 22), (t + 1, 27)]), 1.0, color=S, mask=mk)
        if kind == "goatee":
            mk = m.group([blob(H(p, [(-6, 20), (6, 20), (5, 28), (0, 31), (-5, 28)]), 2)])
        if kind == "soul":
            m.group([blob(H(p, [(-2, 20), (2, 20), (1, 25), (-1, 25)]), 1)])
        if kind in ("mustache", "full", "long", "goatee"):
            m.group([blob(H(p, [(-9, 14), (-3, 11), (0, 12), (3, 11), (9, 14), (6, 16), (0, 15), (-6, 16)]), 2)])
        if kind == "handlebar":
            m.group([blob(H(p, [(-12, 10), (-10, 14), (-3, 11), (0, 12), (3, 11), (10, 14), (12, 10), (13, 14),
                                (8, 17), (0, 15), (-8, 17), (-13, 14)]), 2)])
    return draw


# ---------------------------------------------------------------- earrings
def make_earrings(kind):
    def draw(c, p):
        if p.back:
            lobes = [HP(p, -25, 10), HP(p, 25, 10)]
        elif p.side:
            lobes = [HP(p, -1, 10)]
        else:
            lobes = [HP(p, -25, 10), HP(p, 25, 10)]
        for x, y in lobes:
            if kind == "studs":
                mk = c.m.group([("ell", (x - 1.8, y - 1.8, x + 1.8, y + 1.8))], outline=1.0, rim=False)
                c.f.shape(("ell", (x - 1, y - 1.2, x, y - 0.2)), (255, 255, 255, 220))
            elif kind == "hoops":
                c.m.lines([(x, y), (x - 2.5, y + 2.5), (x - 2, y + 6), (x, y + 7), (x + 2, y + 6), (x + 2.5, y + 2.5), (x, y)], 1.6)
            elif kind == "dangles":
                c.m.lines([(x, y), (x, y + 4)], 1.0)
                c.m.group([("poly", [(x, y + 3), (x + 2.2, y + 6), (x, y + 9), (x - 2.2, y + 6)])], outline=1.0, rim=False)
            elif kind == "double":
                for dy in (-3.2, 0.5):
                    c.m.group([("ell", (x - 1.5, y + dy - 1.5, x + 1.5, y + dy + 1.5))], outline=0.9, rim=False)
    return draw


# ---------------------------------------------------------------- glasses
LENS_CLEAR = (200, 230, 255, 70)
LENS_DARK = (30, 30, 40, 230)
GLINT = (255, 255, 255, 180)


def make_glasses(kind):
    def draw(c, p):
        if p.back:
            if kind != "none":
                for sx in (-1, 1):
                    c.m.lines(H(p, [(sx * 22, -1), (sx * 26, 0)]), 1.5)
            return
        dark = kind in ("sunglasses", "aviators", "shades")
        lens = LENS_DARK if dark else LENS_CLEAR
        if p.side:
            x, y = HP(p, 15, 4)
            box = {"round": (x - 3.5, y - 5, x + 3.5, y + 5), "square": (x - 3.5, y - 4.5, x + 3.5, y + 4.5),
                   "thin": (x - 3.5, y - 3.5, x + 3.5, y + 3.5), "sunglasses": (x - 3.5, y - 4, x + 4, y + 4),
                   "aviators": (x - 3.5, y - 4, x + 3.5, y + 6), "safety": (x - 4, y - 6, x + 6, y + 5),
                   "shades": (x - 3, y - 4, x + 6, y + 3)}[kind]
            c.f.shape(("rr", box, 2), lens)
            c.m.lines([box[0:2], (box[0], box[3])], 1.6)
            c.m.lines([(box[0], y - 2), HP(p, -1, 0)], 1.6)
            c.f.lines([(box[0] + 1.5, box[1] + 2), (box[0] + 3, box[1] + 1)], 0.9, color=GLINT)
            return
        if kind == "safety":
            mk = c.f.group([blob(H(p, [(-17, -4), (17, -4), (19, 2), (16, 10), (4, 11), (0, 8), (-4, 11), (-16, 10), (-19, 2)]), 2)],
                           fill=LENS_CLEAR, outline=0, rim=False)
            c.m.lines(H(p, [(-18, -4), (18, -4)]), 1.8)
            c.m.lines(H(p, [(-18, -4), (-24, -1)]), 1.6)
            c.m.lines(H(p, [(18, -4), (24, -1)]), 1.6)
            c.f.lines(H(p, [(-13, -1), (-10, -2)]), 1.0, color=GLINT)
            return
        for sx in (-1, 1):
            x, y = HP(p, sx * 9.5, 4)
            if kind == "round":
                sh = ("ell", (x - 6.5, y - 6.5, x + 6.5, y + 6.5))
            elif kind == "square":
                sh = ("rr", (x - 7, y - 6, x + 7, y + 6), 2)
            elif kind == "thin":
                sh = ("rr", (x - 7, y - 4, x + 7, y + 4.5), 2)
            elif kind == "sunglasses":
                sh = ("rr", (x - 7.5, y - 5, x + 7.5, y + 5.5), 3)
            elif kind == "aviators":
                sh = blob([(x - 7, y - 5), (x + 7, y - 5), (x + 6.5, y + 3), (x + sx * 2, y + 7.5), (x - sx * 3, y + 7), (x - 7, y + 2)], 2)
            else:  # shades: one wide bar each side
                sh = ("rr", (x - 8, y - 4, x + 8, y + 3.5), 1.5)
            c.f.shape(sh, lens)
            ring = Pen.mask_of(c.m, [sh])
            c.m.group([sh], outline=1.7, rim=False)
            erase(c.m, [(sh[0], (sh[1][0] + 1.4, sh[1][1] + 1.4, sh[1][2] - 1.4, sh[1][3] - 1.4), *sh[2:])] if sh[0] != "poly" else [("poly", [(px + (1.3 if px < x else -1.3), py + (1.3 if py < y else -1.3)) for px, py in sh[1]])])
            c.f.lines([(x - 4, y - 2), (x - 2, y - 4)], 1.0, color=GLINT)
            c.m.lines(H(p, [(sx * 16, 2), (sx * 24, 0)]), 1.6)
        c.m.lines(H(p, [(-3, 2), (0, 1), (3, 2)]), 1.6)
    return draw

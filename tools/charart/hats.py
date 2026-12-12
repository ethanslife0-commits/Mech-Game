"""Hats. Main sheet takes the hat color, _a the second color. Points are head-relative."""
from .core import *

WHITE = (250, 250, 246, 255)


def crown(c, p, top=-38, bottom=-8, width=29, pen=None):
    pen = pen or c.m
    if p.side:
        pts = [(24, bottom), (22, -24), (12, top + 2), (-4, top), (-20, top + 6), (-28, -18), (-29, bottom)]
    else:
        w = width
        pts = [(-w, bottom), (-w + 1, -22), (-w + 8, top + 4), (0, top), (w - 8, top + 4), (w - 1, -22), (w, bottom)]
    return pen.group([blob(H(p, pts), 2)])


def panel_lines(pen, p, mk):
    if p.side:
        pen.lines(H(p, [(2, -38), (6, -10)]), 1.0, color=S, mask=mk)
        return
    for x in (-10, 10):
        pen.lines(H(p, [(x * 0.5, -38), (x, -10)]), 1.0, color=S, mask=mk)
    pen.shape(("ell", HB(p, (-2, -40, 2, -36))), L)


def cap(c, p, backwards=False, trucker=False):
    if trucker:
        mk = crown(c, p, -40)
        if p.side:
            c.a.paint(mk, [blob(H(p, [(-30, -10), (-28, -30), (-4, -42), (-2, -10)]), 1)], L)
            for x in range(-26, -2, 3):
                c.f.lines(H(p, [(x, -34), (x, -10)]), 0.5, color=(0, 0, 0, 60), mask=mk)
        elif p.back:
            c.a.paint(mk, [("rr", HB(p, (-32, -44, 32, -6)), 0)], L)
            for x in range(-26, 28, 3):
                c.f.lines(H(p, [(x, -38), (x, -8)]), 0.5, color=(0, 0, 0, 60), mask=mk)
        else:
            c.a.group([blob(H(p, [(-16, -10), (-15, -30), (0, -37), (15, -30), (16, -10)]), 2)], outline=1.2)
    else:
        mk = crown(c, p)
        panel_lines(c.m, p, mk)
    show_brim_front = (p.front and not backwards) or (p.back and backwards)
    if p.side:
        if backwards:
            c.a.group([blob(H(p, [(-26, -16), (-42, -12), (-44, -8), (-26, -8)]), 1)])
        else:
            c.a.group([blob(H(p, [(20, -14), (40, -12), (44, -8), (22, -6)]), 1)])
    elif show_brim_front:
        c.a.group([blob(H(p, [(-26, -10), (-20, -14), (20, -14), (26, -10), (22, -2), (0, 0), (-22, -2)]), 2)])
        c.a.paint(None, [("ln", H(p, [(-18, -2.5), (0, -1), (18, -2.5)]), 1.8)], S)
    else:
        c.m.group([("rr", HB(p, (-8, -14, 8, -8)), 2)], fill=S, outline=1.2, rim=False)
        c.f.shape(("rr", HB(p, (-5, -12, 5, -9)), 1), (30, 30, 30, 120))


def beanie(c, p):
    mk = crown(c, p, -40, -6, 30)
    for x in range(-26, 28, 4):
        c.m.lines(H(p, [(x, -34), (x * 1.05, -14)]), 0.8, color=S, mask=mk)
    if p.side:
        c.a.group([("rr", HB(p, (-30, -16, 25, -6)), 4)])
    else:
        c.a.group([("rr", HB(p, (-31, -16, 31, -5)), 5)])
    c.a.group([("ell", HB(p, (-6, -48, 6, -37)))])


def bucket(c, p):
    mk = crown(c, p, -40, -10, 25)
    c.m.lines(H(p, [(-24, -18), (24, -18)]), 1.0, color=S, mask=mk)
    if p.side:
        c.a.group([blob(H(p, [(-36, -6), (-26, -14), (26, -14), (36, -6), (30, 0), (-30, 0)]), 2)])
    else:
        c.a.group([blob(H(p, [(-36, -2), (-28, -14), (28, -14), (36, -2), (30, 2), (-30, 2)]), 2)])
    c.a.paint(None, [("ln", H(p, [(-30, -3), (30, -3)]), 1)], S)


def cowboy(c, p):
    if p.side:
        brim = [(-44, -10), (-30, -18), (30, -18), (44, -12), (42, -6), (30, -12), (-30, -12), (-42, -4)]
    else:
        brim = [(-46, -12), (-30, -20), (30, -20), (46, -12), (42, -6), (26, -10), (-26, -10), (-42, -6)]
    c.m.group([blob(H(p, brim), 2)])
    mk = c.m.group([blob(H(p, [(-20, -16), (-22, -38), (-12, -46), (0, -40), (12, -46), (22, -38), (20, -16)]), 2)])
    c.a.paint(mk, [("rr", HB(p, (-24, -24, 24, -18), ), 0)], L)
    c.a.lines(H(p, [(-21, -24), (21, -24)]), 1.0)


def hardhat(c, p):
    mk = crown(c, p, -44, -10, 29)
    if p.side:
        c.m.group([blob(H(p, [(-32, -12), (-26, -16), (26, -16), (38, -10), (34, -6), (-30, -6)]), 2)])
    else:
        c.m.group([blob(H(p, [(-34, -8), (-28, -14), (28, -14), (34, -8), (28, -4), (-28, -4)]), 2)])
    c.m.group([("rr", HB(p, (-3, -45, 3, -12) if not p.side else (-2, -44, 4, -12)), 2)], outline=1.1)
    c.a.paint(mk, [("rr", HB(p, (-30, -20, 30, -16)), 0)], L)
    c.f.paint(mk, [("ell", HB(p, (-18, -38, -8, -30)))], (255, 255, 255, 140))


def bandana(c, p):
    mk = crown(c, p, -36, -10, 28)
    for i in range(10):
        x = -22 + (i * 11) % 44
        y = -32 + (i * 7) % 20
        c.f.shape(("ell", HB(p, (x - 1.4, y - 1.4, x + 1.4, y + 1.4))), WHITE)
    if p.back or p.side:
        bx = -26 if p.side else 0
        c.a.group([blob(H(p, [(bx, -12), (bx - 8, -2), (bx - 3, 0), (bx + 1, -10)]), 1),
                   blob(H(p, [(bx, -12), (bx + 6, -1), (bx + 1, 1), (bx - 2, -9)]), 1)])
    c.m.lines(H(p, [(-28, -10), (28, -10)]) if not p.side else H(p, [(-28, -10), (24, -10)]), 1.2, mask=None)


def headband(c, p):
    if p.side:
        mk = c.m.group([blob(H(p, [(-28, -16), (-24, -26), (22, -24), (25, -16)]), 1)])
    else:
        mk = c.m.group([("rr", HB(p, (-28, -24, 28, -15)), 4)])
    c.a.paint(mk, [("rr", HB(p, (-30, -21, 30, -18)), 0)], L)


def flatcap(c, p):
    if p.side:
        mk = c.m.group([blob(H(p, [(-28, -10), (-28, -26), (-10, -38), (16, -34), (36, -16), (30, -10)]), 2)])
        c.a.group([blob(H(p, [(22, -14), (38, -12), (36, -8), (20, -8)]), 1)])
    else:
        mk = c.m.group([blob(H(p, [(-30, -8), (-31, -24), (-14, -38), (14, -38), (31, -24), (30, -8)]), 2)])
        if p.front:
            c.a.group([blob(H(p, [(-24, -12), (24, -12), (22, -4), (-22, -4)]), 2)])
    c.m.lines(H(p, [(-20, -30), (18, -22)]), 1.0, color=S, mask=mk)


def welding(c, p):
    mk = crown(c, p, -36, -8, 28)
    for i in range(12):
        x = -22 + (i * 13) % 44
        y = -32 + (i * 5) % 20
        c.a.paint(mk, [("ell", HB(p, (x - 3, y - 3, x + 3, y + 3)))], L)
    if p.front:
        c.m.group([("rr", HB(p, (-28, -12, 28, -6)), 2)], outline=1.2)


def beret(c, p):
    if p.side:
        c.m.group([blob(H(p, [(-32, -18), (-30, -32), (-8, -40), (18, -34), (24, -22), (8, -18)]), 3)])
    else:
        c.m.group([blob(H(p, [(-30, -14), (-34, -28), (-14, -40), (14, -40), (34, -30), (24, -14)]), 3)])
    c.a.group([("rr", HB(p, (-1, -45, 2, -39)), 1)], outline=1.0)


STYLES = [
    ("cap", "Ball Cap", cap),
    ("backwards", "Backwards Cap", lambda c, p: cap(c, p, backwards=True)),
    ("trucker", "Trucker Cap", lambda c, p: cap(c, p, trucker=True)),
    ("beanie", "Beanie", beanie),
    ("bucket", "Bucket Hat", bucket),
    ("cowboy", "Cowboy Hat", cowboy),
    ("hardhat", "Hard Hat", hardhat),
    ("welding", "Welding Cap", welding),
    ("bandana", "Bandana", bandana),
    ("headband", "Headband", headband),
    ("flatcap", "Flat Cap", flatcap),
    ("beret", "Beret", beret),
]

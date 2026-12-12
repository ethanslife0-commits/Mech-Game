"""Tops, bottoms, shoes and gloves.

Tops draw the torso on the main sheets and the sleeves on the "sl" sheets (sleeves go over
the arms, which go over the torso). Main sheets take the first color, _a the second color.
"""
from .core import *

BUTTON = (235, 235, 225, 255)
METAL = (200, 200, 210, 255)
METAL_D = (120, 120, 135, 255)
WHITE = (250, 250, 246, 255)
SOLE_W = (245, 243, 236, 255)
SOLE_D = (60, 52, 50, 255)


# ================================================================== tops
def torso_shapes(p, bulk=0):
    x0, y0, x1, y1 = p.torso
    if p.side:
        return [("rr", (x0 - 1 - bulk, y0 - 1, x1 + 1 + bulk, y1 + 3), 8)]
    return [("poly", chaikin([(x0 - 1 - bulk, y0 + 3), (x0 + 7, y0 - 1 - bulk * 0.5), (x1 - 7, y0 - 1 - bulk * 0.5),
                              (x1 + 1 + bulk, y0 + 3), (x1 + 2 + bulk, y1 + 3), (x0 - 2 - bulk, y1 + 3)], 2))]


def arm_point(arm, t):
    return lerp(arm[0], arm[1], t)


def sleeves(c, p, length, width=13.5, tint="m", cuff=None, puffy=False):
    """length: fraction of the arm covered (0.45 short, 0.9 long)."""
    pen = c.pen("sl", tint)
    for arm in p.arms:
        end = arm_point(arm, length)
        st = (arm[0][0], arm[0][1] - 1)
        mk = pen.group([("cap", st, end, width)])
        if puffy:
            for t in (0.3, 0.6):
                a = arm_point(arm, t)
                pen.lines([(a[0] - 6, a[1]), (a[0] + 6, a[1] + 1)], 1.0, color=D, mask=mk)
        if cuff:
            a = arm_point(arm, length - 0.08)
            pen.lines([(a[0] - 7, a[1]), (a[0] + 7, a[1] + 0.5)], 1.1, color=INK, mask=mk)
            if cuff == "rib":
                for k in (-4, -1.5, 1, 3.5):
                    pen.lines([(end[0] + k, a[1] + 1), (end[0] + k, end[1] + 3)], 0.7, color=S, mask=mk)
    return pen


def back_sleeve(c, p, length, width=13, pen=None):
    if not p.side or not p.back_arm:
        return
    pen = pen or c.m
    sh, hand = p.back_arm
    pen.group([("cap", sh, lerp(sh, hand, length), width)], fill=S)


def neck_hole(p):
    x = p.hc[0]
    y = p.torso[1]
    return x, y


def crew(pen, p, mask=None, tint_fill=L):
    x, y = neck_hole(p)
    if p.side:
        pen.group([("ln", [(x - 4, y + 1), (x + 4, y), (x + 7, y + 2)], 3)], fill=tint_fill, outline=1.2, rim=False)
    elif p.back:
        pen.lines([(x - 7, y + 1), (x, y + 2.5), (x + 7, y + 1)], 1.3)
    else:
        pen.group([("ln", [(x - 7, y), (x - 4, y + 4), (x, y + 5), (x + 4, y + 4), (x + 7, y)], 3)], fill=tint_fill, outline=1.2, rim=False)


def vneck(pen, p):
    x, y = neck_hole(p)
    if p.front:
        erase(pen, [("poly", [(x - 6, y - 2), (x + 6, y - 2), (x, y + 11)])])
        pen.lines([(x - 6, y), (x, y + 10), (x + 6, y)], 2.2)
    else:
        crew(pen, p)


def collar(pen, p, fill=L):
    x, y = neck_hole(p)
    if p.side:
        pen.group([("poly", [(x - 6, y - 4), (x + 4, y - 2), (x + 9, y + 4), (x + 2, y + 3), (x - 6, y + 2)])], fill=fill, outline=1.4, rim=False)
    elif p.back:
        pen.group([("rr", (x - 9, y - 4, x + 9, y + 2), 2)], fill=fill, outline=1.4, rim=False)
    else:
        for sx in (-1, 1):
            pen.group([("poly", [(x + sx * 1, y + 6), (x + sx * 8, y - 3), (x + sx * 11, y + 1), (x + sx * 7, y + 9)])], fill=fill, outline=1.4, rim=False)


def buttons(pen, p, n=3, line=True, color=BUTTON, start=7):
    x, y = neck_hole(p)
    if p.back:
        return
    if p.side:
        x = p.torso[2] + 0.5
        if line:
            pen.lines([(x, y + 4), (x, p.torso[3] + 2)], 1.0)
        return
    if line:
        pen.lines([(x, y + start - 2), (x, p.torso[3] + 3)], 1.0)
    for i in range(n):
        yy = y + start + i * 8
        pen.group([("ell", (x - 1.6 + 2.2, yy - 1.6, x + 1.6 + 2.2, yy + 1.6))], fill=color, outline=0.8, rim=False)


def hem(pen, p, mask, color=INK, w=1.0, dy=0):
    x0, y0, x1, y1 = p.torso
    pen.lines([(x0 - 2, y1 - 1 + dy), (x1 + 2, y1 - 1 + dy)], w, color=color, mask=mask)


def folds(pen, p, mask):
    x0, y0, x1, y1 = p.torso
    if p.side:
        pen.lines([(x0 + 6, y1 - 8), (x0 + 10, y1 - 2)], 1.0, color=S, mask=mask)
        return
    pen.lines([(x0 + 6, y0 + 10), (x0 + 9, y0 + 18)], 1.0, color=S, mask=mask)
    pen.lines([(x1 - 8, y1 - 10), (x1 - 4, y1 - 2)], 1.0, color=S, mask=mask)


def make_top(sleeve=0.45, neck="crew", sleeve_cuff=None, bulk=0, extra=None, sleeve_tint="m", puffy=False, sleeve_w=13.5):
    def draw(c, p):
        if sleeve > 0:
            back_sleeve(c, p, sleeve, sleeve_w, pen=c.pen("", sleeve_tint))
        mk = c.m.group(torso_shapes(p, bulk))
        folds(c.m, p, mk)
        hem(c.m, p, mk, color=S, w=1.4)
        if neck == "crew":
            crew(c.m, p)
        elif neck == "v":
            vneck(c.m, p)
        elif neck == "collar":
            collar(c.m, p)
        if sleeve > 0:
            sleeves(c, p, sleeve, sleeve_w, tint=sleeve_tint, cuff=sleeve_cuff, puffy=puffy)
        if extra:
            extra(c, p, mk)
    return draw


# ---- extras for specific tops
def tank_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    if p.side:
        erase(c.m, [("ell", (p.hc[0] - 9, y0 - 4, p.hc[0] + 8, y0 + 12))])
        c.m.lines([(p.hc[0] - 9, y0 + 1), (p.hc[0] - 2, y0 + 12), (p.hc[0] + 8, y0 + 4)], 1.6)
        return
    for sx in (-1, 1):
        ax = p.hc[0] + sx * 18
        erase(c.m, [("ell", (ax - 6, y0 - 6, ax + 6, y0 + 13))])
    erase(c.m, [("ell", (p.hc[0] - 8, y0 - 6, p.hc[0] + 8, y0 + 8))])
    for sx in (-1, 1):
        ax = p.hc[0] + sx * 18
        c.m.lines([(ax - sx * 6, y0 - 1), (ax - sx * 5, y0 + 8), (ax + sx * 1, y0 + 13)], 1.6)
    c.m.lines([(p.hc[0] - 8, y0 - 1), (p.hc[0], y0 + 8), (p.hc[0] + 8, y0 - 1)], 1.6)


def hoodie_extra(c, p, mk):
    x, y = neck_hole(p)
    x0, y0, x1, y1 = p.torso
    if p.back:
        c.m.group([blob([(x - 15, y - 3), (x + 15, y - 3), (x + 13, y + 14), (x, y + 20), (x - 13, y + 14)], 2)])
        c.a.paint(None, [("ell", (x - 9, y - 4, x + 9, y + 3))], L)
        return
    if p.side:
        c.m.group([blob([(x - 14, y - 4), (x - 2, y - 5), (x + 2, y + 2), (x - 6, y + 12), (x - 16, y + 8)], 2)])
        c.f.lines([(x + 6, y + 3), (x + 7, y + 12)], 1.0, color=WHITE)
        c.m.lines([(x0 + 8, y1 - 10), (x1 - 2, y1 - 10)], 1.1, mask=mk)
        return
    c.m.group([blob([(x - 14, y - 2), (x - 6, y - 5), (x + 6, y - 5), (x + 14, y - 2), (x + 10, y + 6), (x, y + 8), (x - 10, y + 6)], 2)])
    c.a.group([blob([(x - 8, y - 3), (x + 8, y - 3), (x + 6, y + 3), (x, y + 4), (x - 6, y + 3)], 2)], outline=1.0)
    for sx in (-1, 1):
        c.f.lines([(x + sx * 3, y + 5), (x + sx * 3.5, y + 15)], 1.1, color=WHITE)
        c.f.shape(("ell", (x + sx * 3.5 - 1.3, y + 14.5, x + sx * 3.5 + 1.3, y + 17)), WHITE)
    c.m.group([("rr", (x - 12, y1 - 14, x + 12, y1 - 3), 4)], outline=1.2)
    c.m.lines([(x0 - 1, y1), (x1 + 1, y1)], 1.0, color=S, mask=mk)


def polo_extra(c, p, mk):
    collar(c.a, p)
    if p.front:
        x, y = neck_hole(p)
        c.m.lines([(x, y + 5), (x, y + 15)], 1.0)
        for yy in (y + 8, y + 13):
            c.f.shape(("ell", (x + 1, yy - 1.3, x + 3.6, yy + 1.3)), BUTTON)


def plaid(c, p, mk):
    x0, y0, x1, y1 = p.torso
    sh = []
    for xx in range(int(x0) - 4, int(x1) + 6, 8):
        sh.append(("rr", (xx, y0 - 4, xx + 3, y1 + 4), 0))
    for yy in range(int(y0), int(y1) + 4, 8):
        sh.append(("rr", (x0 - 4, yy, x1 + 4, yy + 3), 0))
    c.a.paint(mk, sh, (255, 255, 255, 200))
    # same pattern on the sleeves
    slm = c.pen("sl").mask_of([("cap", a[0], arm_point(a, 0.62), 13.5) for a in p.arms])
    shs = []
    for a in p.arms:
        for t in (0.15, 0.4):
            q = arm_point(a, t)
            shs.append(("rr", (q[0] - 8, q[1], q[0] + 8, q[1] + 3), 0))
        shs.append(("rr", (a[0][0] - 1.5, a[0][1] - 4, a[0][0] + 1.5, arm_point(a, 0.7)[1]), 0))
    c.pen("sl", "a").paint(slm, shs, (255, 255, 255, 200))
    collar(c.m, p)
    buttons(c, p) if False else buttons(c.f, p, 3)


def workshirt_extra(c, p, mk):
    collar(c.m, p)
    buttons(c.f, p, 3)
    x0, y0, x1, y1 = p.torso
    if p.front:
        for px in (x0 + 4, x1 - 13):
            c.m.group([("rr", (px, y0 + 9, px + 9, y0 + 18), 1.5)], outline=1.0)
            c.m.lines([(px, y0 + 12), (px + 9, y0 + 12)], 0.9)
        c.f.group([("ell", (x1 - 13, y0 + 4, x1 - 3, y0 + 8.5))], fill=WHITE, outline=1.0, rim=False)
        c.a.lines([(x1 - 11, y0 + 6.2), (x1 - 5, y0 + 6.2)], 1.0, color=L)
    elif p.side:
        c.m.group([("rr", (x1 - 10, y0 + 9, x1 - 2, y0 + 18), 1.5)], outline=1.0)
    else:
        c.m.lines([(x0 + 2, y0 + 8), (x1 - 2, y0 + 8)], 1.0, color=S, mask=mk)


def jacket_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    if p.front:
        c.f.lines([(x, y + 2), (x, y1 + 3)], 1.6, color=METAL)
        c.f.shape(("rr", (x - 1.5, y + 14, x + 1.5, y + 19), 0.5), METAL_D)
        for sx in (-1, 1):
            c.m.lines([(x + sx * 9, y1 - 10), (x + sx * 13, y1 - 2)], 1.1, mask=mk)
    elif p.side:
        c.f.lines([(x1, y + 3), (x1 + 1, y1 + 3)], 1.4, color=METAL)
    c.a.paint(mk, [("rr", (x0 - 4, y1 - 2, x1 + 4, y1 + 4), 0)], L)
    c.a.lines([(x0 - 2, y1 - 2), (x1 + 2, y1 - 2)], 1.0)
    collar(c.m, p)


def leather_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    if p.front:
        c.f.lines([(x - 4, y + 2), (x + 6, y1 + 2)], 1.6, color=METAL)
        for sx in (-1, 1):
            c.m.group([("poly", [(x + sx * 2, y), (x + sx * 13, y - 2), (x + sx * 9, y + 14)])], outline=1.3)
        c.m.paint(mk, [("ln", [(x0 + 4, y0 + 6), (x0 + 6, y0 + 22)], 2.5)], (255, 255, 255, 255))
        c.f.paint(mk, [("ln", [(x0 + 4, y0 + 6), (x0 + 5, y0 + 14)], 1.3)], (255, 255, 255, 120))
        c.f.shape(("rr", (x0 + 2, y1 - 1, x1 - 2, y1 + 3), 1), (30, 30, 30, 255))
        c.f.shape(("rr", (x - 3, y1 - 0.5, x + 3, y1 + 2.5), 0.5), METAL)
    else:
        collar(c.m, p)


def vest_extra(c, p, mk):
    """Main color = the shirt underneath, second color = the vest."""
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    if p.front:
        for sx in (-1, 1):
            pts = [(x + sx * 4, y - 1), (x + sx * 16, y - 2), (x + sx * 19, y + 2), (x + sx * 19.5, y1 + 3), (x + sx * 2, y1 + 3), (x + sx * 2, y + 12)]
            vm = c.a.group([("poly", chaikin(pts, 1))])
            c.a.lines([(x + sx * 9, y1 - 9), (x + sx * 15, y1 - 9)], 1.0, mask=vm)
    elif p.side:
        c.a.group([("rr", (x0 + 1, y0, x1 - 3, y1 + 3), 6)])
    else:
        c.a.group([("poly", chaikin([(x0, y0 + 2), (x - 6, y0), (x + 6, y0), (x1, y0 + 2), (x1 + 1, y1 + 3), (x0 - 1, y1 + 3)], 1))])
        c.a.lines([(x0 + 4, y0 + 14), (x1 - 4, y0 + 14)], 1.0, color=S)


def sweater_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    c.a.paint(mk, [("rr", (x0 - 4, y0 + 10, x1 + 4, y0 + 15), 0), ("rr", (x0 - 4, y0 + 18, x1 + 4, y0 + 20), 0)], L)
    for k in range(int(x0), int(x1) + 1, 3):
        c.m.lines([(k, y1 - 1), (k, y1 + 2)], 0.7, color=S, mask=mk)
    c.m.lines([(x0 - 1, y1 - 2), (x1 + 1, y1 - 2)], 1.0, mask=mk)


def jersey_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    if not p.side:
        c.a.paint(mk, [("rr", (x0 - 4, y0 + 4, x0 + 3, y1 + 4), 0), ("rr", (x1 - 3, y0 + 4, x1 + 4, y1 + 4), 0)], L)
        # a big "8" on the chest (front) or back
        cy = y0 + (20 if p.back else 21)
        for dy in (-4.5, 4):
            c.a.group([("ell", (x - 4.5, cy + dy - 4.5, x + 4.5, cy + dy + 4.5))], outline=1.0, rim=False)
            erase(c.a, [("ell", (x - 1.6, cy + dy - 1.8, x + 1.6, cy + dy + 1.8))])
    else:
        c.a.paint(mk, [("rr", (x - 5, y0 - 4, x + 1, y1 + 4), 0)], L)
    # sleeve stripes
    pen = c.pen("sl", "a")
    for a in p.arms:
        q = arm_point(a, 0.36)
        pen.paint(c.pen("sl").mask_of([("cap", a[0], arm_point(a, 0.45), 13.5)]),
                  [("rr", (q[0] - 9, q[1] - 1.5, q[0] + 9, q[1] + 1.5), 0)], L)


def coverall_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    collar(c.m, p)
    if p.front:
        c.f.lines([(x, y + 3), (x, y1 + 3)], 1.4, color=METAL)
        for px in (x0 + 3, x1 - 12):
            c.m.group([("rr", (px, y0 + 8, px + 9, y0 + 18), 1.5)], outline=1.0)
            c.m.lines([(px, y0 + 11), (px + 9, y0 + 11)], 0.9)
    c.a.paint(mk, [("rr", (x0 - 4, y0 + 22, x1 + 4, y0 + 26), 0)], L)
    c.f.paint(mk, [("rr", (x0 - 4, y0 + 23.3, x1 + 4, y0 + 24.7), 0)], (225, 230, 235, 200))
    pen = c.pen("sl", "a")
    for a in p.arms:
        q = arm_point(a, 0.7)
        pen.paint(c.pen("sl").mask_of([("cap", a[0], arm_point(a, 0.9), 13.5)]),
                  [("rr", (q[0] - 9, q[1] - 2, q[0] + 9, q[1] + 2), 0)], L)


def raglan_extra(c, p, mk):
    if p.front:
        x, y = neck_hole(p)
        x0, y0, x1, y1 = p.torso
        for sx in (-1, 1):
            c.a.paint(mk, [("poly", [(x + sx * 6, y - 2), (x + sx * 22, y - 4), (x + sx * 22, y + 12)])], L)
            c.a.lines([(x + sx * 6, y), (x + sx * 18, y + 12)], 1.1)
    crew(c.m, p)


def puffer_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    for yy in range(int(y0) + 8, int(y1) + 2, 7):
        c.m.lines([(x0 - 3, yy), (x1 + 3, yy)], 1.1, color=D, mask=mk)
    x, y = neck_hole(p)
    if p.front:
        c.m.group([("rr", (x - 10, y - 5, x + 10, y + 4), 4)])
        c.f.lines([(x, y - 3), (x, y1 + 3)], 1.4, color=METAL)
    elif p.side:
        c.m.group([("rr", (x - 8, y - 5, x + 8, y + 4), 4)])
    else:
        c.m.group([("rr", (x - 11, y - 5, x + 11, y + 3), 4)])


def apron_extra(c, p, mk):
    """Main color = the shirt, second color = a shop apron."""
    x0, y0, x1, y1 = p.torso
    x, y = neck_hole(p)
    if p.front:
        am = c.a.group([("poly", chaikin([(x - 9, y + 6), (x + 9, y + 6), (x + 10, y + 14), (x + 15, y + 18),
                                         (x + 15, y1 + 10), (x - 15, y1 + 10), (x - 15, y + 18), (x - 10, y + 14)], 1))])
        c.a.group([("rr", (x - 8, y1 - 4, x + 8, y1 + 4), 1)], outline=1.0)
        c.a.lines([(x, y1 - 4), (x, y1 + 4)], 0.9)
        for sx in (-1, 1):
            c.a.lines([(x + sx * 8, y + 7), (x + sx * 9, y - 2)], 1.8)
    elif p.back:
        for sx in (-1, 1):
            c.a.lines([(x + sx * 10, y0 - 1), (x - sx * 12, y1 - 4)], 2.0)
        c.a.lines([(x0, y1 - 2), (x1, y1 - 2)], 2.2)
    else:
        c.a.group([("rr", (x1 - 6, y0 + 6, x1 + 3, y1 + 10), 2)])


def dress_extra(c, p, mk):
    collar(c.m, p)
    buttons(c.f, p, 4, start=6)


TOPS = [
    ("tee", "T-Shirt", make_top(0.45)),
    ("vtee", "V-Neck", make_top(0.45, neck="v")),
    ("tank", "Tank Top", make_top(0, neck=None, extra=tank_extra)),
    ("longsleeve", "Long Sleeve", make_top(0.9, sleeve_cuff="line", sleeve_w=12.5)),
    ("hoodie", "Hoodie", make_top(0.92, neck=None, sleeve_cuff="rib", bulk=1, extra=hoodie_extra, sleeve_w=13.5)),
    ("polo", "Polo", make_top(0.42, neck=None, sleeve_cuff="line", extra=polo_extra)),
    ("flannel", "Flannel", make_top(0.62, neck=None, sleeve_cuff="line", extra=plaid)),
    ("workshirt", "Work Shirt", make_top(0.45, neck=None, sleeve_cuff="line", extra=workshirt_extra)),
    ("dress", "Button-Up", make_top(0.9, neck=None, sleeve_cuff="line", extra=dress_extra, sleeve_w=12.5)),
    ("coveralls", "Coveralls", make_top(0.9, neck=None, sleeve_cuff="line", extra=coverall_extra)),
    ("apron", "Shop Apron", make_top(0.45, extra=apron_extra)),
    ("jacket", "Zip Jacket", make_top(0.92, neck=None, sleeve_cuff="rib", bulk=1, extra=jacket_extra)),
    ("leather", "Leather Jacket", make_top(0.92, neck=None, sleeve_cuff="line", bulk=1, extra=leather_extra)),
    ("puffer", "Puffer", make_top(0.92, neck=None, sleeve_cuff="line", bulk=3, extra=puffer_extra, puffy=True, sleeve_w=15)),
    ("vest", "Vest", make_top(0.45, extra=vest_extra)),
    ("sweater", "Sweater", make_top(0.92, sleeve_cuff="rib", extra=sweater_extra)),
    ("jersey", "Jersey", make_top(0.45, neck="v", extra=jersey_extra)),
    ("raglan", "Raglan", make_top(0.9, neck=None, sleeve_cuff="line", sleeve_tint="a", extra=raglan_extra, sleeve_w=12.5)),
]


# ================================================================== bottoms
def leg_end(hip, ankle, t):
    return lerp(hip, ankle, t)


def make_bottom(length=0.97, width=16.5, extra=None, cuffs=False, skirt=False):
    def draw(c, p):
        x0, y0, x1, y1 = p.torso
        hips = ("rr", (x0 + 1, y1 - 7, x1 - 1, y1 + 7), 5)
        if skirt:
            if p.side:
                sh = [("poly", chaikin([(x0 + 1, y1 - 7), (x1 - 1, y1 - 7), (x1 + 3, y1 + 18), (x0 - 3, y1 + 18)], 1))]
            else:
                sh = [("poly", chaikin([(x0 + 1, y1 - 7), (x1 - 1, y1 - 7), (x1 + 6, y1 + 18), (x0 - 6, y1 + 18)], 1))]
            mk = c.m.group(sh)
            for k in (-10, -3, 4, 11):
                xx = p.hc[0] + k
                c.m.lines([(xx, y1), (xx + k * 0.3, y1 + 17)], 1.0, color=S, mask=mk)
            c.m.lines([(x0, y1 - 4), (x1, y1 - 4)], 1.0, mask=mk)
            if extra:
                extra(c, p, mk)
            return
        legs = [("cap", h, leg_end(h, (a[0], a[1] - 8), length), width) for h, a in p.legs]
        if p.side:
            c.m.group([legs[0]], fill=S)
            mk = c.m.group([hips, legs[1]])
        else:
            mk = c.m.group([hips] + legs)
            c.m.lines([(p.hc[0], y1 - 1), (p.hc[0], y1 + 7)], 1.0, mask=mk)
        for h, a in p.legs:
            e = leg_end(h, (a[0], a[1] - 8), length)
            if cuffs:
                c.m.group([("cap", (e[0] - 0.1, e[1] - 2), (e[0] + 0.1, e[1] - 2), width + 1)], outline=1.2)
            # knee crease
            k = leg_end(h, a, 0.55)
            if length > 0.6:
                c.m.lines([(k[0] - 3, k[1]), (k[0] + 2, k[1] + 1)], 0.9, color=S, mask=mk)
        c.m.lines([(x0 + 1, y1 - 3), (x1 - 1, y1 - 3)], 0.9, color=S, mask=mk)
        if extra:
            extra(c, p, mk)
    return draw


def jeans_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    if p.front:
        for sx in (-1, 1):
            c.m.lines([(p.hc[0] + sx * 13, y1 - 3), (p.hc[0] + sx * 9, y1 + 2), (p.hc[0] + sx * 4, y1 - 3)], 0.9, mask=mk)
            c.f.shape(("ell", (p.hc[0] + sx * 13 - 0.9, y1 - 3.4, p.hc[0] + sx * 13 + 0.9, y1 - 1.6)), (210, 150, 70, 255))
    elif p.back:
        for sx in (-1, 1):
            c.m.group([("rr", (p.hc[0] + sx * 9 - 5, y1, p.hc[0] + sx * 9 + 5, y1 + 7), 2)], outline=1.0)
    for h, a in p.legs:
        c.m.lines([(h[0] + 6, h[1] + 4), (a[0] + 6, a[1] - 3)], 0.8, color=S, mask=mk)


def ripped_extra(c, p, mk):
    jeans_extra(c, p, mk)
    for i, (h, a) in enumerate(p.legs):
        if p.side and i == 0:
            continue
        k = leg_end(h, a, 0.55)
        erase(c.m, [("ell", (k[0] - 4, k[1] - 2.5, k[0] + 4, k[1] + 2.5))])
        for dx in (-3, 0, 3):
            c.f.lines([(k[0] + dx - 1, k[1] - 2), (k[0] + dx + 1, k[1] + 2)], 0.7, color=WHITE)
        t = leg_end(h, a, 0.25)
        c.f.lines([(t[0] - 3, t[1]), (t[0] + 3, t[1])], 0.8, color=WHITE)


def cargo_extra(c, p, mk):
    for i, (h, a) in enumerate(p.legs):
        if p.side and i == 0:
            continue
        sx = -1 if (i == 0 and not p.side) else 1
        q = leg_end(h, a, 0.4)
        px = q[0] + sx * 3 if not p.side else q[0]
        c.m.group([("rr", (px - 5, q[1] - 4, px + 5, q[1] + 6), 1.5)], outline=1.0)
        c.a.group([("rr", (px - 5.5, q[1] - 5, px + 5.5, q[1] - 1), 1.2)], outline=1.0)


def work_extra(c, p, mk):
    for i, (h, a) in enumerate(p.legs):
        if p.side and i == 0:
            continue
        k = leg_end(h, a, 0.58)
        c.a.group([("rr", (k[0] - 6.5, k[1] - 4, k[0] + 6.5, k[1] + 5), 2.5)], outline=1.0)
    belt_extra(c, p, mk)


def belt_extra(c, p, mk):
    x0, y0, x1, y1 = p.torso
    c.f.group([("rr", (x0, y1 - 7, x1, y1 - 3), 0.5)], fill=(60, 45, 35, 255), outline=1.0, rim=False)
    if not p.back:
        bx = p.hc[0] + (8 if p.side else 0)
        c.f.group([("rr", (bx - 3, y1 - 8, bx + 3, y1 - 2), 0.5)], fill=METAL, outline=1.0, rim=False)


def jogger_extra(c, p, mk):
    for i, (h, a) in enumerate(p.legs):
        if p.side and i == 0:
            continue
        sx = -1 if (i == 0 and not p.side) else 1
        off = sx * 6 if not p.side else 0
        c.a.lines([(h[0] + off, h[1]), (a[0] + off, a[1] - 7)], 2.2, mask=mk)
        e = (a[0], a[1] - 4)
        c.m.group([("rr", (e[0] - 7, e[1] - 3, e[0] + 7, e[1] + 2), 2)], outline=1.1)
    x0, y0, x1, y1 = p.torso
    c.m.lines([(x0 + 2, y1 - 5), (x1 - 2, y1 - 5)], 0.8, color=S, mask=mk)


def skirt_extra(c, p, mk):
    pass


BOTTOMS = [
    ("jeans", "Jeans", make_bottom(extra=jeans_extra)),
    ("work", "Work Pants", make_bottom(extra=work_extra)),
    ("cargo", "Cargo Pants", make_bottom(extra=cargo_extra)),
    ("joggers", "Joggers", make_bottom(0.9, 16, extra=jogger_extra)),
    ("slacks", "Slacks", make_bottom(extra=belt_extra)),
    ("ripped", "Ripped Jeans", make_bottom(extra=ripped_extra)),
    ("cuffed", "Cuffed Jeans", make_bottom(0.9, extra=jeans_extra, cuffs=True)),
    ("shorts", "Shorts", make_bottom(0.45, 17)),
    ("cargo_shorts", "Cargo Shorts", make_bottom(0.5, 17.5, extra=cargo_extra)),
    ("skirt", "Skirt", make_bottom(skirt=True, extra=skirt_extra)),
]


# ================================================================== shoes
def shoe_box(p, a, ext=0, tall=0):
    ax, ay = a
    if p.side:
        return (ax - 6, ay - 3 - tall, ax + 12 + ext, ay + 8)
    if p.back:
        return (ax - 7.5, ay - 3 - tall, ax + 7.5, ay + 8)
    return (ax - 8, ay - 3 - tall, ax + 8, ay + 8)


def make_shoe(kind):
    def draw(c, p):
        for i, (h, a) in enumerate(p.legs):
            far = p.side and i == 0
            fill = S if far else L
            tall = {"hightops": 7, "boots": 9, "steel": 9, "cowboy": 12}.get(kind, 0)
            ext = {"cowboy": 2, "dress": 2}.get(kind, 0)
            box = shoe_box(p, a, ext, tall)
            x0, y0, x1, y1 = box
            if kind == "cowboy" and p.side:
                sh = [("poly", chaikin([(x0, y0), (x0 + 9, y0), (x0 + 9, y1 - 6), (x1, y1 - 2), (x1 - 1, y1), (x0, y1)], 1))]
            else:
                sh = [("rr", box, 5 if kind not in ("boots", "steel", "cowboy") else 3)]
            mk = c.m.group(sh, fill=fill)
            # soles
            sole = SOLE_W if kind in ("sneakers", "hightops", "running", "slipons") else SOLE_D
            c.f.paint(mk, [("rr", (x0 - 1, y1 - 2.6, x1 + 1, y1 + 1), 0)], sole)
            c.f.lines([(x0 + 1, y1 - 2.6), (x1 - 1, y1 - 2.6)], 0.8)
            if kind in ("sneakers", "hightops", "running", "boots", "steel"):
                lx = (x0 + x1) / 2 + (3 if p.side else 0)
                n = 4 if tall else 2
                for k in range(n):
                    yy = y0 + 2.5 + k * 2.6
                    c.f.lines([(lx - 2.5, yy), (lx + 2.5, yy + 0.6)], 0.9, color=WHITE if kind != "boots" else (230, 210, 170, 255), mask=mk)
            if kind == "hightops" and not p.back:
                cx = x1 - 4 if p.side else (x0 + x1) / 2
                c.f.paint(mk, [("ell", (cx - 4.5, y1 - 7, cx + 4.5, y1 - 1))], SOLE_W)
                c.a.paint(mk, [("ell", (x0 + 1, y0 + 4, x0 + 6, y0 + 9))], L)
            if kind in ("sneakers", "running"):
                c.a.paint(mk, [("ln", [(x0 + 2, y1 - 5), ((x0 + x1) / 2, y1 - 6.5), (x1 - 2, y1 - 9)], 2.0)], L)
            if kind == "steel":
                tx = x1 - 4 if p.side else (x0 + x1) / 2
                c.f.paint(mk, [("ell", (tx - 6, y1 - 8, tx + 6, y1))], METAL)
                c.f.lines([(tx - 4, y1 - 6), (tx - 1, y1 - 7)], 0.8, color=WHITE)
            if kind == "boots":
                tx = x1 - 4 if p.side else (x0 + x1) / 2
                c.a.paint(mk, [("ell", (tx - 6, y1 - 8, tx + 6, y1))], L)
                c.m.lines([(x0, y0 + 3), (x1, y0 + 3)], 1.0, mask=mk)
            if kind == "cowboy":
                c.a.lines([(x0 + 2, y0 + 3), ((x0 + x1) / 2, y0 + 7), (x0 + 7, y0 + 11)], 1.2, mask=mk)
            if kind == "slipons":
                for k in range(int(x0), int(x1), 3):
                    for j, yy in enumerate(range(int(y0) + 1, int(y1) - 3, 3)):
                        if (k // 3 + j) % 2 == 0:
                            c.a.paint(mk, [("rr", (k, yy, k + 3, yy + 3), 0)], L)
            if kind == "dress":
                c.f.paint(mk, [("ell", (x0 + 3, y0 + 2, x0 + 8, y0 + 4.5))], (255, 255, 255, 170))
    return draw


SHOES = [(k, n, make_shoe(k)) for k, n in [
    ("sneakers", "Sneakers"), ("hightops", "High-Tops"), ("running", "Runners"), ("slipons", "Slip-Ons"),
    ("boots", "Work Boots"), ("steel", "Steel Toes"), ("cowboy", "Cowboy Boots"), ("dress", "Dress Shoes")]]


# ================================================================== gloves
def make_glove(kind):
    def draw(c, p):
        for sh, hand in p.arms:
            hx, hy = hand
            big = {"work": 1.5, "mechanic": 1.0, "latex": 0.4, "fingerless": 0.8}[kind]
            cuff_t = 0.78 if kind == "work" else 0.86
            cuff = lerp(sh, hand, cuff_t)
            if kind != "latex":
                c.m.group([("cap", cuff, lerp(sh, hand, 0.95), 11.5 + big)])
            mk = c.m.group([("ell", (hx - 5.5 - big, hy - 5 - big, hx + 5.5 + big, hy + 6 + big))])
            if kind == "latex":
                c.f.shape(("ell", (hx - 3, hy - 3, hx - 1, hy - 1)), (255, 255, 255, 170))
            if kind == "mechanic":
                c.f.paint(mk, [("ell", (hx - 2, hy - 1, hx + 6, hy + 7))], (60, 60, 64, 255))
            if kind == "fingerless" and not p.side:
                erase(c.m, [("rr", (hx - 7, hy + 3, hx + 7, hy + 9), 2)])
                c.m.lines([(hx - 6, hy + 3), (hx + 6, hy + 3)], 1.2)
            if kind == "work":
                c.m.lines([(cuff[0] - 6, cuff[1] + 1), (cuff[0] + 6, cuff[1] + 1)], 1.0)
    return draw


GLOVES = [(k, n, make_glove(k)) for k, n in [
    ("work", "Work Gloves"), ("mechanic", "Mechanic"), ("latex", "Nitrile"), ("fingerless", "Fingerless")]]

"""Draws the Chapter 1 location maps in the same top-down 3/4 style as Reggie's shop map
(bright cartoon colors, thick dark outlines, soft shading, light from the top left).
Everything follows "Map layouts" in docs/CHAPTER1_PLAN.md: walls, stacks, fences, buildings
and doors are where that list says, because the level scenes use the same numbers.

  junkyard_base.png      1600 x 1200   dirt yard, chain-link fence, crushed-car rows, guard shack
  junkyard_fence_front.png              the south fence on its own (draw over actors, see below)
  luckys_base.png        1400 x 1000   old gas station lot, store room, pump island
  luckys_floor.png                      ...the same map with the store's front wall taken out
  luckys_front_wall.png                 ...that front wall on its own (a WallOccluder)
  vega_garage_base.png   1400 x 1100   show garage with a checker floor, fenced back lot
  vega_garage_floor.png                 ...the same map with the garage's front wall taken out
  vega_garage_front_wall.png            ...that front wall on its own (a WallOccluder)

Maps are drawn in daytime colors; the game darkens night levels and adds real lights.
Things you can use or that move (cars, the floodlight, tire piles...) are props from
tools/make_props2.py, not part of the map.

Front walls work like the shop's (see tools/make_wall_overlays.py): the "_floor" map has the
floor where the front wall was, and the "_front_wall" sprite goes in Actors at its bottom edge
so characters behind it draw under it. The numbers are printed when you run this.

Run: python tools/make_maps.py            (writes assets/maps/)
     python tools/make_maps.py preview    (also writes tests/output/maps_preview.png)
"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

from artkit import Canvas, ROOT, INK, CLEAR, rgba, dark, light, mix

MAPS = ROOT / "assets" / "maps"
PREVIEW = ROOT / "tests" / "output"
SS = 2          # maps are drawn at 2x and scaled down, like the other art
OL = 3.0        # outline width in final pixels (the shop map's are about 3)

# Colors sampled from reggies_shop_base.png so the new places sit next to it.
CONCRETE = (198, 170, 150)
CAP = (240, 226, 214)           # wall tops
WALL_FACE = (228, 196, 182)     # wall faces
SHOP_RED = (214, 72, 64)
SLATE = (92, 112, 140)
ASPHALT = (124, 109, 116)
SIDEWALK = (224, 180, 150)
GRASS = (104, 178, 72)
STEEL = (150, 158, 170)


# ================================================================== texture helpers
def value_noise(size, cell, seed):
    """Smooth random blotches about `cell` pixels across (an L image of `size`)."""
    w, h = size
    rnd = random.Random(seed)
    sw, sh = w // cell + 3, h // cell + 3
    small = Image.frombytes("L", (sw, sh), rnd.randbytes(sw * sh))
    big = small.resize((sw * cell, sh * cell), Image.BICUBIC)
    return big.crop((cell, cell, cell + w, cell + h)).filter(ImageFilter.GaussianBlur(cell / 4))


def fbm(size, seed, cells):
    """Layers of noise from big blotches to fine grain, mixed by weight."""
    out = None
    total = 0.0
    for i, (cell, wt) in enumerate(cells):
        n = value_noise(size, max(1, cell), seed * 31 + i)
        if out is None:
            out, total = n, wt
        else:
            total += wt
            out = Image.blend(out, n, wt / total)
    return ImageOps.autocontrast(out, cutoff=1)


def grain(size, seed):
    rnd = random.Random(seed)
    return Image.frombytes("L", size, rnd.randbytes(size[0] * size[1]))


class Mask:
    """An L mask the size of a canvas, drawn in final-pixel coordinates."""

    def __init__(self, c, fill=0):
        self.c = c
        self.im = Image.new("L", c.img.size, fill)
        self.d = ImageDraw.Draw(self.im)

    def rect(self, box, v=255, r=0):
        self.d.rounded_rectangle(self.c.B(box), radius=r * self.c.ss, fill=v)
        return self

    def poly(self, pts, v=255, smooth=0):
        from artkit import chaikin
        if smooth:
            pts = chaikin(pts, smooth)
        self.d.polygon(self.c.S(pts), fill=v)
        return self

    def ell(self, box, v=255):
        self.d.ellipse(self.c.B(box), fill=v)
        return self

    def line(self, pts, w, v=255):
        self.d.line(self.c.S(pts), fill=v, width=max(1, int(w * self.c.ss)), joint="curve")
        return self

    def blur(self, r):
        self.im = self.im.filter(ImageFilter.GaussianBlur(r * self.c.ss))
        return self


def paint(c, mask, lo, hi, seed, cells=((90, 0.6), (26, 0.3), (6, 0.1)), alpha=255):
    """Fill a masked area with a mottled texture running from color lo to color hi."""
    n = fbm(c.img.size, seed, [(int(k * c.ss), wt) for k, wt in cells])
    tex = ImageOps.colorize(n, lo[:3], hi[:3]).convert("RGBA")
    m = mask.im if isinstance(mask, Mask) else mask
    if alpha != 255:
        m = m.point(lambda v: v * alpha // 255)
    tex.putalpha(m)
    c.img.alpha_composite(tex)


def tint(c, mask, color, alpha):
    """Lay a flat color over a masked area (shadows, highlights, glazes)."""
    lay = Image.new("RGBA", c.img.size, rgba(color))
    m = mask.im if isinstance(mask, Mask) else mask
    lay.putalpha(m.point(lambda v: v * alpha // 255))
    c.img.alpha_composite(lay)


def speckle(c, box, n, colors, rnd, size=(0.8, 1.8), alpha=(90, 200)):
    """Small grit: gravel, sand, dust."""
    lay = c.layer()
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        r = rnd.uniform(*size)
        col = rgba(rnd.choice(colors), rnd.randint(*alpha))
        lay.d.ellipse(c.B((x - r, y - r * 0.8, x + r, y + r * 0.8)), fill=col)
    c.put(lay)


def blob(cx, cy, rx, ry, rnd, n=12, j=0.25):
    pts = []
    for i in range(n):
        a = math.tau * i / n
        r = 1 + rnd.uniform(-j, j)
        pts.append((cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r))
    return pts


def soft_shadow(c, shape_fn, alpha=70, blur=4, color=(40, 26, 34)):
    """A soft shadow; shape_fn draws into a Mask."""
    m = Mask(c)
    shape_fn(m)
    m.blur(blur)
    tint(c, m, color, alpha)


def oil_stain(c, x, y, r, rnd):
    m = Mask(c).poly(blob(x, y, r, r * 0.62, rnd, 14, 0.3), smooth=2).blur(r * 0.15)
    tint(c, m, (52, 40, 44), 70)
    m2 = Mask(c).poly(blob(x + rnd.uniform(-r, r) * .2, y, r * .55, r * .35, rnd, 10, .3), smooth=2).blur(r * .12)
    tint(c, m2, (40, 30, 36), 70)
    # thin oily sheen catching the light
    m3 = Mask(c).line([(x - r * .4, y - r * .15), (x, y - r * .3), (x + r * .3, y - r * .2)], 1.4).blur(0.6)
    tint(c, m3, (150, 140, 190), 60)


def crack(c, x, y, length, ang, rnd, col=(70, 56, 60), edge=None, w=1.4, branch=2):
    """A jagged crack with a lighter lip under it (light from the top left)."""
    pts = [(x, y)]
    for _ in range(int(length / 7)):
        ang += rnd.uniform(-0.6, 0.6)
        x += math.cos(ang) * 7
        y += math.sin(ang) * 7
        pts.append((x, y))
    if edge:
        c.line([(px + 0.8, py + 1.0) for px, py in pts], edge, w=w * 0.8)
    c.line(pts, col, w=w)
    if branch and len(pts) > 4:
        bx, by = pts[rnd.randint(1, len(pts) - 2)]
        crack(c, bx, by, length * 0.4, ang + rnd.choice((-1, 1)) * 0.9, rnd, col, edge, w * 0.8, branch - 1)
    return pts


def tire_tracks(c, path, rnd, gauge=24, alpha=34, col=(70, 52, 48)):
    """Two worn wheel ruts along a path."""
    lay = Mask(c)
    from artkit import chaikin
    pts = chaikin(path, 3, closed=False)
    for side in (-1, 1):
        off = []
        for i, (px, py) in enumerate(pts):
            qx, qy = pts[min(i + 1, len(pts) - 1)]
            if i == len(pts) - 1:
                qx, qy = px + (px - pts[i - 1][0]), py + (py - pts[i - 1][1])
            dx, dy = qx - px, qy - py
            ln = math.hypot(dx, dy) or 1
            off.append((px - dy / ln * gauge / 2 * side, py + dx / ln * gauge / 2 * side))
        lay.line(off, 9)
    lay.blur(1.6)
    tint(c, lay, col, alpha)
    # tread marks: short dashes across each rut
    tr = Mask(c)
    for side in (-1, 1):
        for i in range(0, len(pts) - 1):
            px, py = pts[i]
            qx, qy = pts[i + 1]
            dx, dy = qx - px, qy - py
            ln = math.hypot(dx, dy) or 1
            steps = int(ln / 5)
            for k in range(steps):
                t = k / max(1, steps)
                cx, cy = px + dx * t, py + dy * t
                nx, ny = -dy / ln, dx / ln
                ox, oy = cx + nx * gauge / 2 * side, cy + ny * gauge / 2 * side
                tr.line([(ox - nx * 3.5, oy - ny * 3.5), (ox + nx * 3.5, oy + ny * 3.5)], 1.2)
    tr.blur(0.5)
    tint(c, tr, col, alpha // 2)


GREENS = [(86, 150, 60), (110, 172, 70), (70, 128, 54)]


def weeds(c, x, y, rnd, s=1.0, dry=False):
    """A tuft of grass blades fanning up from (x, y)."""
    base = (150, 150, 80) if dry else rnd.choice(GREENS)
    n = rnd.randint(5, 8)
    blades = []
    for i in range(n):
        a = math.radians(-90 + rnd.uniform(-55, 55))
        ln = rnd.uniform(7, 13) * s
        bend = rnd.uniform(-3, 3) * s
        tip = (x + math.cos(a) * ln + bend, y + math.sin(a) * ln)
        mid = (x + math.cos(a) * ln * .5 + bend * .3, y + math.sin(a) * ln * .5)
        blades.append([(x + rnd.uniform(-2, 2) * s, y), mid, tip])
    for b in blades:
        c.line(b, INK, w=2.6 * s)
    for b in blades:
        c.line(b, base, w=1.3 * s)
    for b in blades[:3]:
        c.line(b[1:], light(base, 0.3), w=0.8 * s)


def bush(c, cx, cy, r, rnd, col=(96, 176, 64)):
    """A round leafy bush like the ones in front of Reggie's shop."""
    pts = []
    n = 14
    for i in range(n):
        a = math.tau * i / n
        rr = r * (1.0 if i % 2 == 0 else 0.84) * rnd.uniform(0.95, 1.05)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.86))
    soft_shadow(c, lambda m: m.ell((cx - r * .9 + 4, cy - r * .3 + 6, cx + r + 6, cy + r * .9 + 6)), 70, 3)
    c.poly(pts, col, smooth=1)

    def sh(l):
        l.ell((cx - r * .4, cy - r * .1, cx + r * 1.4, cy + r * 1.3), dark(col, 0.3), outline=False)

    def hl(l):
        l.ell((cx - r * .75, cy - r * .75, cx + r * .1, cy + r * .05), light(col, 0.35), outline=False)

    def m(l):
        l.poly(pts, (255, 255, 255), outline=False, smooth=1)

    c.shaded(m, sh, hl)
    for _ in range(5):
        a = rnd.uniform(0, math.tau)
        rr = rnd.uniform(0.2, 0.7) * r
        px, py = cx + math.cos(a) * rr, cy + math.sin(a) * rr * .8
        c.arc((px - 4, py - 3, px + 4, py + 3), 200, 340, dark(col, 0.35), w=1.1)


def tree_top(c, cx, cy, r, rnd, col=(92, 172, 60)):
    """A big round tree crown seen from above (map edges only)."""
    soft_shadow(c, lambda m: m.ell((cx - r + 14, cy - r + 18, cx + r + 18, cy + r + 18)), 80, 8)
    lobes = [(cx + math.cos(a) * r * .55, cy + math.sin(a) * r * .5, r * rnd.uniform(.5, .62))
             for a in [i * math.tau / 7 + rnd.uniform(-.2, .2) for i in range(7)]]
    lobes.append((cx, cy, r * .6))
    for (x, y, rr) in lobes:
        c.ell((x - rr, y - rr, x + rr, y + rr), col)
    for (x, y, rr) in lobes:
        c.ell((x - rr + 3, y - rr + 3, x + rr - 3, y + rr - 3), col, outline=False)
    hl = c.layer()
    for (x, y, rr) in lobes:
        hl.ell((x - rr * .8, y - rr * .85, x + rr * .2, y + rr * .1), light(col, 0.3), outline=False)
    sh = c.layer()
    for (x, y, rr) in lobes:
        sh.ell((x - rr * .1, y - rr * .05, x + rr, y + rr), dark(col, 0.25), outline=False)
    c.put(sh, alpha=150)
    c.put(hl, alpha=200)


def palm_top(c, cx, cy, r, rnd):
    """A palm crown from above: long fronds radiating out."""
    soft_shadow(c, lambda m: m.ell((cx - r * .7 + 16, cy - r * .7 + 20, cx + r * .7 + 16, cy + r * .7 + 20)), 70, 8)
    col = (84, 150, 66)
    fr = []
    for i in range(9):
        a = i * math.tau / 9 + rnd.uniform(-.15, .15)
        ln = r * rnd.uniform(.85, 1.05)
        tip = (cx + math.cos(a) * ln, cy + math.sin(a) * ln * .85 + 6)
        nx, ny = -math.sin(a), math.cos(a)
        mid = (cx + math.cos(a) * ln * .55, cy + math.sin(a) * ln * .5)
        wdt = r * 0.2
        fr.append([(cx, cy), (mid[0] + nx * wdt, mid[1] + ny * wdt), tip, (mid[0] - nx * wdt, mid[1] - ny * wdt)])
    for f in sorted(fr, key=lambda f: f[2][1]):
        c.poly(f, col, smooth=1)
        c.line([f[0], ((f[1][0] + f[3][0]) / 2, (f[1][1] + f[3][1]) / 2), f[2]], dark(col, .35), w=1.3)
        c.line([f[0], f[1]], light(col, .25), w=1.2)
    c.ell((cx - 9, cy - 8, cx + 9, cy + 8), (140, 100, 60))


# ================================================================== built pieces
def wall_box(c, x0, x1, cap_y0, cap_y1, face_y1, cap=CAP, face=WALL_FACE, band=None, band_h=16):
    """A straight east-west wall: the top (cap) and the south face hanging below it."""
    c.rect((x0, cap_y1, x1, face_y1), face, r=0)
    m = Mask(c).rect((x0, cap_y1, x1, face_y1))
    # face is lighter near the top, darker at the floor (bounce light)
    g = Mask(c).rect((x0, cap_y1, x1, cap_y1 + 10)).blur(4)
    tint(c, ImageChops.multiply(g.im, m.im), (255, 255, 255), 50)
    if band:
        c.rect((x0, face_y1 - band_h, x1, face_y1), band, r=0)
        c.line([(x0 + 2, face_y1 - band_h + 1.5), (x1 - 2, face_y1 - band_h + 1.5)], light(band, .25), w=1.2)
    c.rect((x0, cap_y0, x1, cap_y1), cap, r=1)
    c.line([(x0 + 3, cap_y0 + 2), (x1 - 3, cap_y0 + 2)], light(cap, .5), w=1.2)


def wall_side(c, x0, x1, y0, y1, cap=CAP):
    """A north-south wall: from above you only see its top."""
    c.rect((x0, y0, x1, y1), cap, r=1)
    c.line([(x0 + 2, y0 + 3), (x0 + 2, y1 - 3)], light(cap, .5), w=1.2)
    c.line([(x1 - 2.5, y0 + 3), (x1 - 2.5, y1 - 3)], dark(cap, .12), w=1.2)


def chainlink(c, box, rnd, spacing=7, col=(168, 174, 184), alpha=190):
    """Diamond wire mesh filling a box."""
    x0, y0, x1, y1 = box
    lay = c.layer()
    h = y1 - y0
    for x in range(int(x0 - h - spacing), int(x1 + h + spacing), spacing):
        lay.line([(x, y1), (x + h, y0)], dark(col, .35), w=1.4)
        lay.line([(x, y0), (x + h, y1)], dark(col, .35), w=1.4)
    for x in range(int(x0 - h - spacing), int(x1 + h + spacing), spacing):
        lay.line([(x, y1), (x + h, y0)], col, w=0.8)
        lay.line([(x, y0), (x + h, y1)], col, w=0.8)
    m = Mask(c).rect(box)
    c.put(lay, alpha=alpha, mask=m.im)


def hole_shape(hx, y, hw, hh):
    """A rough arch cut up from the ground, wide enough to crawl through."""
    from artkit import chaikin
    pts = [(hx - hw / 2, y + 1), (hx - hw / 2 + 3, y - hh * .55), (hx - hw * .3, y - hh * .92), (hx + hw * .05, y - hh),
           (hx + hw * .35, y - hh * .85), (hx + hw / 2 - 2, y - hh * .5), (hx + hw / 2, y + 1)]
    return chaikin(pts, 2)


def fence_hole_edges(c, hx, y, hw, hh, rnd):
    """Cut wire ends round the hole and the cut piece bent out toward the viewer on the right."""
    edge = hole_shape(hx, y, hw, hh)
    c.line(edge[1:-1], (96, 100, 110), w=1.6)
    for k, (ex, ey) in enumerate(edge[1:-1]):
        if k % 2:
            continue
        dx, dy = hx - ex, (y - hh / 2) - ey
        ln = math.hypot(dx, dy) or 1
        c.line([(ex, ey), (ex + dx / ln * 4 + rnd.uniform(-1, 1), ey + dy / ln * 4)], (206, 210, 218), w=0.9)
    # the flap: hinged on the hole's right edge, pulled out and down onto the ground
    hinge_top, hinge_bot = (hx + hw / 2 - 2, y - hh * .5), (hx + hw / 2, y)
    flap = [hinge_top, (hx + hw / 2 + 14, y - hh * .2), (hx + hw / 2 + 22, y + 14), hinge_bot]
    soft_shadow(c, lambda m: m.poly([(p[0] + 3, p[1] + 4) for p in flap]), 60, 2)
    fl = c.layer()
    chainlink(fl, (hx, y - hh, hx + hw + 30, y + 20), rnd, spacing=6, alpha=255)
    c.put(fl, mask=Mask(c).poly(flap).im)
    c.line([flap[0], flap[1], flap[2], flap[3]], (200, 206, 214), w=1.4)
    c.line([flap[0], flap[1], flap[2], flap[3]], (96, 100, 110), w=0.6)


def fence_h(c, x0, x1, y, h, rnd, holes=(), post_every=96, gate=None):
    """An east-west chain-link fence standing on line y. We see its whole face.
    holes: (x_center, width, height) cut openings at the bottom; gate: (x0, x1) chained gate."""
    soft_shadow(c, lambda m: m.rect((x0, y - 2, x1, y + 9)), 55, 3)
    # mesh, minus the holes
    lay = c.layer()
    chainlink(lay, (x0, y - h + 4, x1, y), rnd)
    hm = Mask(c, 255)
    for hx, hw, hh in holes:
        hm.poly(hole_shape(hx, y, hw, hh), 0)
    c.put(lay, mask=hm.im)
    for hx, hw, hh in holes:
        fence_hole_edges(c, hx, y, hw, hh, rnd)
    # rails
    c.line([(x0, y - h + 3), (x1, y - h + 3)], INK, w=4.6)
    c.line([(x0, y - h + 3), (x1, y - h + 3)], (176, 182, 192), w=2.4)
    c.line([(x0, y - h + 2.2), (x1, y - h + 2.2)], (220, 224, 230), w=0.8)
    c.line([(x0, y - 1), (x1, y - 1)], (110, 116, 126), w=1.2)
    if gate:
        gx0, gx1 = gate
        c.rect((gx0, y - h + 1, gx1, y), None, r=0, w=2.6)
        c.line([(gx0, y - h + 1), (gx1, y)], (176, 182, 192), w=2.0)
        c.line([((gx0 + gx1) / 2, y - h + 1), ((gx0 + gx1) / 2, y)], INK, w=3.4)
        c.line([((gx0 + gx1) / 2, y - h + 1), ((gx0 + gx1) / 2, y)], (176, 182, 192), w=1.6)
        cx = (gx0 + gx1) / 2
        # chain and padlock
        c.line([(cx - 12, y - h * .55), (cx - 4, y - h * .45), (cx + 4, y - h * .45), (cx + 12, y - h * .55)], (90, 92, 98), w=2.2)
        c.rect((cx - 4, y - h * .45, cx + 4, y - h * .45 + 8), (210, 170, 60), r=1, w=1.2)
        # warning sign
        sx = gx0 + 14
        c.rect((sx, y - h * .7, sx + 30, y - h * .7 + 18), (238, 232, 216), r=1, w=1.6)
        c.rect((sx + 3, y - h * .7 + 3, sx + 27, y - h * .7 + 7), (204, 52, 46), outline=False)
        for k in range(2):
            c.line([(sx + 4, y - h * .7 + 10 + k * 3.5), (sx + 26 - k * 6, y - h * .7 + 10 + k * 3.5)], (90, 80, 80), w=1)
    posts = list(range(int(x0), int(x1) + 1, post_every))
    if posts[-1] < x1 - 20:
        posts.append(int(x1))
    if gate:
        posts += [gate[0], gate[1]]
    for px in posts:
        if any(abs(px - hx) < hw / 2 + 6 for hx, hw, hh in holes):
            continue
        c.rect((px - 3.2, y - h - 2, px + 3.2, y + 1), (168, 174, 186), r=1.5, w=2.0)
        c.line([(px - 1.2, y - h + 1), (px - 1.2, y - 1)], (226, 230, 236), w=1.0)
        c.ell((px - 4.2, y - h - 5, px + 4.2, y - h + 1), (190, 196, 206), w=1.8)


def fence_v(c, x, y0, y1, h, rnd, post_every=96):
    """A north-south fence: seen almost edge-on, so it's a thin strip with posts."""
    soft_shadow(c, lambda m: m.rect((x + 2, y0, x + 10, y1)), 50, 3)
    lay = c.layer()
    chainlink(lay, (x - 4, y0 - h * .25, x + 4, y1), rnd, spacing=5)
    c.put(lay)
    c.line([(x - 4.5, y0 - h * .25), (x - 4.5, y1)], INK, w=1.6)
    c.line([(x + 4.5, y0 - h * .25), (x + 4.5, y1)], INK, w=1.6)
    c.line([(x, y0 - h * .25), (x, y1)], INK, w=4.0)
    c.line([(x, y0 - h * .25), (x, y1)], (190, 196, 206), w=2.0)
    for py in range(int(y0), int(y1) + 1, post_every):
        c.rect((x - 4, py - 12, x + 4, py + 2), (168, 174, 186), r=1.5, w=2.0)
        c.ell((x - 4.6, py - 15, x + 4.6, py - 8), (196, 200, 210), w=1.8)


def hazard_stripes(c, box, a=(245, 190, 40), b=(46, 38, 40), step=12, vertical=False):
    x0, y0, x1, y1 = box
    c.rect(box, a, r=0, outline=False)
    lay = c.layer()
    if vertical:
        for y in range(int(y0 - (x1 - x0)), int(y1 + step), step * 2):
            lay.poly([(x0, y), (x1, y + (x1 - x0)), (x1, y + (x1 - x0) + step), (x0, y + step)], b, outline=False)
    else:
        for x in range(int(x0 - (y1 - y0)), int(x1 + step), step * 2):
            lay.poly([(x, y0), (x + step, y0), (x + step + (y1 - y0), y1), (x + (y1 - y0), y1)], b, outline=False)
    c.put(lay, mask=Mask(c).rect(box).im)


def text(c, xy, s, size, fill, stroke=0, stroke_fill=INK, anchor="mm", spacing=0):
    """Text with Pillow's built-in font (Aileron, public domain), drawn at canvas scale."""
    font = ImageFont.load_default(size=size * c.ss)
    x, y = xy
    if spacing:
        widths = [font.getlength(ch) for ch in s]
        total = sum(widths) + spacing * c.ss * (len(s) - 1)
        cx = x * c.ss - total / 2
        for ch, wd in zip(s, widths):
            c.d.text((cx + wd / 2, y * c.ss), ch, font=font, fill=rgba(fill), anchor="mm",
                     stroke_width=int(stroke * c.ss), stroke_fill=rgba(stroke_fill))
            cx += wd + spacing * c.ss
        return
    c.d.text((x * c.ss, y * c.ss), s, font=font, fill=rgba(fill), anchor=anchor,
             stroke_width=int(stroke * c.ss), stroke_fill=rgba(stroke_fill))


def finish(c, seed):
    """Scale down and add a whisper of grain so flat fills feel painted, like the shop map."""
    im = c.img.resize((c.w, c.h), Image.LANCZOS).convert("RGB")
    g = grain(im.size, seed).filter(ImageFilter.GaussianBlur(0.6))
    g = ImageOps.autocontrast(g)
    lo = Image.new("RGB", im.size, (0, 0, 0))
    hi = Image.new("RGB", im.size, (255, 255, 255))
    im = Image.composite(Image.blend(im, hi, 0.035), Image.blend(im, lo, 0.035), g)
    # gentle sunlight falloff from the top left, like the shop map's lighting
    diag = Image.new("L", (2, 2))
    diag.putdata([255, 150, 150, 40])
    diag = diag.resize(im.size, Image.BILINEAR)
    warm = Image.blend(im, Image.new("RGB", im.size, (255, 236, 210)), 0.06)
    shade = Image.blend(im, Image.new("RGB", im.size, (60, 36, 60)), 0.07)
    return Image.composite(warm, shade, diag)


def save_map(im, name):
    MAPS.mkdir(parents=True, exist_ok=True)
    path = MAPS / name
    im.save(path, optimize=True)
    print("wrote", path.relative_to(ROOT), im.size, f"{path.stat().st_size // 1024} KB")


def save_front_wall(full, floor, box, base_y, name_wall, name_floor, cuts=()):
    """Splits a front wall off the map: the wall alone (with doorways see-through) and the
    map with floor drawn where the wall was. Same scheme as tools/make_wall_overlays.py."""
    x0, y0, x1, y1 = box
    wall = full.crop(box).convert("RGBA")
    m = Image.new("L", wall.size, 255)
    d = ImageDraw.Draw(m)
    for cx0, cy0, cx1, cy1 in cuts:
        d.rectangle([cx0 - x0, cy0 - y0, cx1 - x0 - 1, cy1 - y0 - 1], fill=0)
    wall.putalpha(m)
    MAPS.mkdir(parents=True, exist_ok=True)
    wall.save(MAPS / name_wall, optimize=True)
    save_map(floor, name_floor)
    print("wrote", name_wall, wall.size, "-> WallOccluder position", (x0, base_y), "offset", (0, y0 - base_y))


# ================================================================== junkyard
JUNK_COLORS = [(190, 86, 70), (104, 146, 186), (74, 146, 132), (212, 170, 70), (222, 216, 202),
               (80, 112, 86), (160, 102, 66), (76, 78, 90), (176, 178, 186), (146, 112, 170), (226, 128, 60)]
RUST = (156, 86, 50)
DIRT_LO, DIRT_HI = (156, 124, 98), (196, 166, 132)


def worn_path(c, pts, width, color, alpha):
    """A lighter trodden strip of ground along a path."""
    m = Mask(c).line(pts, width).blur(width * .35)
    tint(c, m, color, alpha)


def rust_patches(c, clip, box, rnd, n=3):
    x0, y0, x1, y1 = box
    m = Mask(c)
    for _ in range(n):
        cx, cy = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        m.poly(blob(cx, cy, rnd.uniform(6, 16), rnd.uniform(3, 7), rnd, 10, .4), smooth=1)
    m.blur(0.8)
    mm = ImageChops.multiply(m.im, clip)
    paint(c, mm, dark(RUST, .2), light(RUST, .15), rnd.randint(0, 9999), ((6, .6), (2, .4)), alpha=210)


def crushed_slab(c, x0, x1, ya, yb, col, rnd):
    """One flattened car seen from its side: a long crumpled slab with a squashed window
    strip, empty wheel arches, creases and rust."""
    w, h = x1 - x0, yb - ya
    n = 10
    top = [(x0 + 5 + k * (w - 10) / n, ya + rnd.uniform(-1.8, 1.8)) for k in range(n + 1)]
    bot = [(x1 - 4 - k * (w - 8) / n, yb + rnd.uniform(-1.2, 0.4)) for k in range(n + 1)]
    pts = ([(x0 + 2, yb - 1), (x0 - 1, ya + h * .6), (x0 + 2, ya + h * .15)] + top +
           [(x1 - 1, ya + h * .2), (x1 + 1, ya + h * .65), (x1 - 2, yb - 1)] + bot)
    c.poly(pts, col, outline=False)
    clip = Mask(c).poly(pts).im
    # round the slab: lit top edge, darker underside
    hl = Mask(c).rect((x0, ya - 2, x1, ya + h * .35)).blur(2)
    tint(c, ImageChops.multiply(hl.im, clip), (255, 250, 240), 55)
    sh = Mask(c).rect((x0, ya + h * .62, x1, yb + 2)).blur(2)
    tint(c, ImageChops.multiply(sh.im, clip), (40, 20, 36), 70)
    # squashed window strip
    if rnd.random() < .85:
        wx0, wx1 = x0 + w * rnd.uniform(.22, .3), x0 + w * rnd.uniform(.62, .72)
        win = [(wx0, ya + h * .16), (wx1, ya + h * .14), (wx1 + 5, ya + h * .4), (wx0 + w * .2, ya + h * .46), (wx0 - 4, ya + h * .38)]
        c.poly(win, (50, 58, 78), w=1.2)
        for _ in range(2):
            sx = rnd.uniform(wx0 + 4, wx1 - 4)
            c.line([(sx, ya + h * .2), (sx + rnd.uniform(-6, 6), ya + h * .38)], (176, 196, 214), w=0.8)
    # chrome trim on some cars
    if rnd.random() < .5:
        c.line([(x0 + w * .06, ya + h * .55), (x1 - w * .06, ya + h * .52)], (206, 210, 216), w=1.2)
    # empty wheel arches, sometimes with a rim stub left in
    for fx in (0.17, 0.81):
        cx = x0 + w * fx + rnd.uniform(-4, 4)
        hole = c.layer()
        hole.ell((cx - 12, yb - h * .5, cx + 12, yb + h * .5), (42, 34, 40), outline=False)
        if rnd.random() < .4:
            hole.ell((cx - 7, yb - h * .3, cx + 7, yb + h * .3), (150, 154, 162), outline=False)
        c.put(hole, mask=clip)
        c.arc((cx - 12, yb - h * .5, cx + 12, yb + h * .5), 185, 355, INK, w=1.4)
    # crumple creases: a dark fold with a lit edge beside it
    for _ in range(rnd.randint(2, 4)):
        cx = x0 + rnd.uniform(.08, .92) * w
        lean = rnd.uniform(-6, 6)
        c.line([(cx, ya + 1), (cx + lean * .5, ya + h * .5), (cx + lean, yb - 1)], dark(col, .38), w=1.0)
        c.line([(cx + 1.3, ya + 1), (cx + lean * .5 + 1.3, ya + h * .5), (cx + lean + 1.3, yb - 1)], light(col, .3), w=0.7)
    rust_patches(c, clip, (x0, ya, x1, yb), rnd, rnd.randint(1, 3))
    # a light at one end and a bumper stub
    if rnd.random() < .5:
        c.rect((x1 - 7, ya + h * .25, x1 - 1, ya + h * .55), (226, 76, 54), r=1, w=1)
    else:
        c.rect((x0 + 1, ya + h * .25, x0 + 7, ya + h * .55), (236, 230, 200), r=1, w=1)
    bx = x0 - 3 if rnd.random() < .5 else x1 - 8
    c.rect((bx, yb - h * .42, bx + 11, yb - h * .14), (140, 142, 150), r=1, w=1.2)
    c.poly(pts, None, w=2.2)


def crushed_stack(c, x0, x1, y0, y1, rnd):
    """A solid stack of crushed cars filling exactly (x0, y0)-(x1, y1) on the map:
    the crumpled roof of the top car, then the stacked sides facing the camera."""
    soft_shadow(c, lambda m: m.poly([(x0 + 10, y1 - 4), (x1 + 14, y1 - 4), (x1 + 22, y1 + 12), (x0 + 16, y1 + 12)]), 90, 5)
    soft_shadow(c, lambda m: m.rect((x1 - 6, y0 + 20, x1 + 18, y1 + 6)), 80, 6)
    top_d = 30
    face = (y1 - y0) - top_d
    n = 3
    cols = rnd.sample(JUNK_COLORS, n)
    edges = [y0 + top_d + face * k / n for k in range(n + 1)]
    # bottom car first; each car above throws a dark line of shadow onto the one below
    for i in reversed(range(n)):
        ya, yb = edges[i] - 1, edges[i + 1]
        if i < n - 1:
            pass
        crushed_slab(c, x0 + rnd.uniform(0, 7), x1 - rnd.uniform(0, 7), ya, yb, cols[i], rnd)
        if i > 0:
            soft_shadow(c, lambda m, yy=ya: m.rect((x0 + 4, yy - 1, x1 - 4, yy + 4)), 110, 1.5)
    # top: the roof of the highest car, flattened and creased
    tc = light(cols[0], .12)
    tp = [(x0 + 4, y0 + top_d + 1), (x0 + 3, y0 + 12), (x0 + 12, y0 + 2), (x0 + 70, y0 + rnd.uniform(0, 3)),
          (x1 - 60, y0 + rnd.uniform(0, 3)), (x1 - 8, y0 + 3), (x1 - 3, y0 + 14), (x1 - 4, y0 + top_d + 1)]
    c.poly(tp, tc, outline=False)
    clip = Mask(c).poly(tp).im
    w = x1 - x0
    gx0, gx1 = rnd.uniform(.26, .34), rnd.uniform(.6, .7)
    glass = [(x0 + w * gx0, y0 + 7), (x0 + w * gx1, y0 + 5), (x0 + w * gx1 + 6, y0 + top_d - 7),
             (x0 + w * (gx0 + gx1) / 2, y0 + top_d - 4), (x0 + w * gx0 - 5, y0 + top_d - 8)]
    c.poly(glass, (58, 70, 92), w=1.3)
    cx, cy = x0 + w * (gx0 + gx1) / 2 + rnd.uniform(-10, 10), y0 + top_d / 2
    for k in range(6):
        a = k * math.tau / 6 + rnd.uniform(-.3, .3)
        c.line([(cx, cy), (cx + math.cos(a) * 14, cy + math.sin(a) * 7)], (186, 204, 222), w=0.7)
    for _ in range(4):
        fx = rnd.uniform(x0 + 12, x1 - 12)
        c.line([(fx, y0 + 4), (fx + rnd.uniform(-8, 8), y0 + top_d - 2)], dark(tc, .28), w=1.0)
        c.line([(fx + 1.3, y0 + 4), (fx + rnd.uniform(-8, 8) + 1.3, y0 + top_d - 2)], light(tc, .3), w=0.6)
    rust_patches(c, clip, (x0, y0, x1, y0 + top_d), rnd, 2)
    hl = Mask(c).rect((x0, y0, x0 + w * .5, y0 + 10)).blur(4)
    tint(c, ImageChops.multiply(hl.im, clip), (255, 250, 240), 60)
    c.poly(tp, None, w=2.4)
    # sometimes a loose tire left lying on top
    if rnd.random() < .4:
        tx = rnd.choice((x0 + 30, x1 - 34))
        c.ell((tx - 14, y0 + 6, tx + 14, y0 + 22), (44, 44, 50), w=1.8)
        c.ell((tx - 7, y0 + 10, tx + 7, y0 + 18), (110, 110, 118), w=1.2)


def junkyard():
    W, H = 1600, 1200
    rnd = random.Random(1600)
    c = Canvas(W, H, SS, fill=rgba(DIRT_LO), ol=OL)

    # ground: scrubby grass outside, a dirt road along the bottom, the dirt yard inside
    paint(c, Mask(c, 255), (96, 150, 64), (132, 182, 84), 11, ((60, .6), (14, .3), (4, .1)))
    road = Mask(c).rect((0, 1164, W, H))
    paint(c, road, (158, 128, 102), (190, 162, 132), 12, ((50, .5), (10, .4), (3, .1)))
    yard = Mask(c).rect((40, 40, 1560, 1160)).rect((1560, 320, 1580, 420))
    paint(c, yard, DIRT_LO, DIRT_HI, 13, ((160, .55), (40, .3), (8, .15)))
    # patches of gravel and packed earth
    for _ in range(12):
        x, y = rnd.uniform(100, 1500), rnd.uniform(100, 1100)
        m = Mask(c).poly(blob(x, y, rnd.uniform(60, 130), rnd.uniform(40, 80), rnd, 12, .3), smooth=2).blur(10)
        mm = ImageChops.multiply(m.im, yard.im)
        paint(c, mm, (168, 150, 128), (200, 186, 160), rnd.randint(0, 999), ((12, .5), (3, .5)), alpha=110)
        speckle(c, (x - 110, y - 70, x + 110, y + 70), 160, [(120, 108, 96), (226, 214, 196), (140, 130, 120)], rnd, size=(1, 2.2))
    # darker damp earth at the foot of the fences
    edge = Mask(c).rect((40, 40, 1560, 1160)).im
    inner = Mask(c).rect((70, 70, 1530, 1130)).blur(18).im
    tint(c, ImageChops.subtract(edge, inner), (110, 84, 64), 60)
    speckle(c, (40, 40, 1560, 1160), 3600, [(120, 100, 84), (214, 196, 170), (110, 104, 100), (92, 76, 66)], rnd)
    speckle(c, (0, 1164, W, H), 300, [(120, 100, 84), (206, 190, 166)], rnd)

    # trodden lanes, then tire tracks: in at the gate, up the middle walkway, along the lanes
    lanes = [[(820, 1180), (820, 980), (822, 800), (800, 590), (700, 560), (400, 556), (120, 570)],
             [(822, 810), (900, 806), (1200, 800), (1480, 820)],
             [(820, 600), (960, 580), (1300, 560), (1420, 480), (1430, 330)],
             [(822, 1050), (600, 1046), (300, 1040), (160, 1080), (160, 1180)]]
    for p in lanes:
        worn_path(c, p, 60, (214, 190, 158), 50)
    for i, p in enumerate(lanes):
        tire_tracks(c, p, rnd, alpha=44 if i == 0 else 34)
    tire_tracks(c, [(0, 1182), (600, 1180), (1200, 1184), (1600, 1180)], rnd, alpha=36)
    for (x, y, r) in [(620, 600, 40), (1010, 820, 30), (300, 1060, 36), (1260, 1080, 26), (180, 330, 30)]:
        m = Mask(c).poly(blob(x, y, r, r * .45, rnd, 12, .25), smooth=2).blur(6)
        tint(c, m, (118, 88, 70), 60)
    for (x, y, r) in [(700, 520, 22), (440, 800, 16), (980, 600, 20), (1260, 700, 26), (360, 1090, 18),
                      (1100, 320, 14), (950, 1010, 22), (260, 520, 14), (1480, 600, 18), (640, 220, 20)]:
        oil_stain(c, x, y, r, rnd)
    # clumps of weeds that took over quiet corners
    for (x, y, n) in [(90, 120, 9), (1500, 520, 7), (100, 700, 8), (1490, 1100, 8), (300, 140, 5), (1060, 1120, 6)]:
        for _ in range(n):
            weeds(c, x + rnd.uniform(-36, 36), y + rnd.uniform(-20, 20), rnd, rnd.uniform(.9, 1.3), dry=rnd.random() < .3)

    # scrap bits lying flat (not obstacles): sheet metal, hubcaps, bolts
    for _ in range(22):
        x, y = rnd.uniform(70, 1530), rnd.uniform(90, 1130)
        if any(x0 - 20 < x < x1 + 20 and y0 - 30 < y < y1 + 20 for (x0, x1, y0, y1) in _junk_solids() + [(1290, 1530, 110, 320)]):
            continue
        kind = rnd.random()
        if kind < .35:
            r = rnd.uniform(5, 7)
            c.ell((x - r, y - r * .7, x + r, y + r * .7), (186, 190, 198), w=1.6)
            c.ell((x - r * .45, y - r * .32, x + r * .45, y + r * .32), (132, 136, 146), w=1.0)
        elif kind < .7:
            pts = blob(x, y, rnd.uniform(8, 14), rnd.uniform(4, 7), rnd, 6, .35)
            c.poly(pts, rnd.choice([RUST, (150, 154, 164), (120, 124, 132)]), w=1.6)
            c.line(pts[:3], light(RUST, .3), w=0.8)
        else:
            for _ in range(3):
                bx, by = x + rnd.uniform(-6, 6), y + rnd.uniform(-4, 4)
                c.ell((bx - 1.6, by - 1.2, bx + 1.6, by + 1.2), (96, 98, 106), w=0.8)

    # outside the fence: bushes peeking in at the sides and top
    for y in range(60, 1160, 90):
        bush(c, 8 + rnd.uniform(-6, 6), y + rnd.uniform(-20, 20), rnd.uniform(16, 22), rnd)
        bush(c, 1594 + rnd.uniform(-6, 6), y + rnd.uniform(-20, 20), rnd.uniform(16, 22), rnd)

    # fence: east side jogs out round the dog pen
    FH = 54
    fence_h(c, 40, 1560, 40, FH, rnd)
    fence_v(c, 40, 40, 1160, FH, rnd)
    fence_v(c, 1560, 40, 320, FH, rnd)
    fence_v(c, 1580, 320, 420, FH, rnd, post_every=100)
    fence_v(c, 1560, 420, 1160, FH, rnd)
    for x in range(56, 1550, 23):
        if rnd.random() < .7:
            weeds(c, x + rnd.uniform(-6, 6), 46 + rnd.uniform(0, 8), rnd, rnd.uniform(.8, 1.2), dry=rnd.random() < .4)
    for y in range(60, 1150, 26):
        for fx in (50, 1550):
            if rnd.random() < .6:
                weeds(c, fx + rnd.uniform(-2, 6) * (1 if fx < 100 else -1), y, rnd, rnd.uniform(.8, 1.1), dry=rnd.random() < .5)

    dog_pen(c, rnd)
    guard_shack(c, rnd)
    # pad for the floodlight pole (the pole itself is a prop) and its cable to the shack
    c.line([(1192, 420), (1240, 380), (1280, 330), (1330, 302)], (40, 40, 46), w=2.4, smooth=2)
    c.rect((1164, 408, 1196, 426), (186, 180, 172), r=2, w=2.2)
    c.line([(1167, 411), (1193, 411)], (214, 210, 204), w=1.2)

    # crushed-car rows (solid). Top row first so lower rows overlap correctly.
    for (x0, x1, y0, y1) in _junk_solids():
        crushed_stack(c, x0, x1, y0, y1, random.Random(x0 * 7 + y0))
    for (x0, x1, y0, y1) in _junk_solids():
        for x in range(int(x0) + 8, int(x1) - 4, 16):
            if rnd.random() < .5:
                weeds(c, x + rnd.uniform(-5, 5), y1 + 2, rnd, rnd.uniform(.7, 1.0), dry=rnd.random() < .5)

    # south fence last: it's in front of everything inside the yard
    fence_h(c, 40, 1560, 1160, FH, rnd, holes=[JUNK_HOLE], gate=(770, 870))
    for x in range(60, 1550, 30):
        if abs(x - 160) > 46 and not 760 < x < 880 and rnd.random() < .6:
            weeds(c, x + rnd.uniform(-6, 6), 1166, rnd, rnd.uniform(.8, 1.1), dry=True)
    im = finish(c, 5)
    save_map(im, "junkyard_base.png")
    # the south fence alone, so actors inside the yard can draw behind it
    box = (0, 1160 - FH - 8, W, 1176)
    fence = Canvas(W, H, SS, ol=OL)
    fence_h(fence, 40, 1560, 1160, FH, random.Random(5), holes=[JUNK_HOLE], gate=(770, 870))
    fence_im = fence.img.resize((W, H), Image.LANCZOS).crop(box)
    fence_im.save(MAPS / "junkyard_fence_front.png", optimize=True)
    print("wrote junkyard_fence_front.png", fence_im.size, "-> WallOccluder position", (0, 1160),
          "offset", (0, box[1] - 1160))
    return im


JUNK_HOLE = (160, 50, 42)     # the cut hole at (160, 1140): center x, width, height up from the fence foot


def _junk_solids():
    rows = [(380, 470), (640, 730), (880, 960)]
    out = []
    for i, (y0, y1) in enumerate(rows):
        xs = [(220, 420), (540, 760), (880, 1100)] + ([(1220, 1420)] if i == 2 else [])
        out += [(x0, x1, y0, y1) for x0, x1 in xs]
    return out


def guard_shack(c, rnd):
    """Guard shack x 1300-1520, y 120-300: tin roof on top, south face with the door at x 1400."""
    x0, x1, y0, y1 = 1300, 1520, 120, 300
    roof_y1 = 206
    soft_shadow(c, lambda m: m.poly([(x1 - 4, y0 + 20), (x1 + 26, y0 + 40), (x1 + 26, y1 + 14), (x0 + 20, y1 + 14), (x0 + 10, y1)]), 80, 6)
    face = (150, 190, 172)
    c.rect((x0 + 6, roof_y1 - 4, x1 - 6, y1), face, r=0)
    for y in range(roof_y1 + 6, y1 - 2, 9):
        c.line([(x0 + 8, y), (x1 - 8, y)], dark(face, .14), w=1.0)
        c.line([(x0 + 8, y + 1.4), (x1 - 8, y + 1.4)], light(face, .2), w=0.6)
    c.rect((x0 + 6, y1 - 12, x1 - 6, y1), dark(face, .35), r=0)
    # window with a crooked blind
    c.rect((x0 + 28, roof_y1 + 18, x0 + 78, roof_y1 + 56), (236, 230, 216), r=1, w=2.4)
    c.rect((x0 + 33, roof_y1 + 22, x0 + 73, roof_y1 + 52), (110, 150, 190), r=0, w=1.6)
    c.poly([(x0 + 33, roof_y1 + 22), (x0 + 73, roof_y1 + 22), (x0 + 73, roof_y1 + 36), (x0 + 33, roof_y1 + 30)], (232, 224, 196), w=1.2)
    for k in range(3):
        c.line([(x0 + 34, roof_y1 + 24 + k * 3), (x0 + 72, roof_y1 + 24 + k * 3 + k * 1.4)], dark((232, 224, 196), .15), w=0.6)
    c.line([(x0 + 38, roof_y1 + 40), (x0 + 50, roof_y1 + 46)], (190, 214, 236), w=1.4)
    # door at x 1400 (its bottom is the face's bottom edge, y 300)
    c.rect((1380, roof_y1 + 12, 1420, y1), (236, 230, 216), r=0, w=2.4)
    c.rect((1384, roof_y1 + 16, 1416, y1), (128, 90, 62), r=0, w=1.8)
    c.rect((1390, roof_y1 + 22, 1410, roof_y1 + 36), (110, 150, 190), r=0, w=1.4)
    c.ell((1409, roof_y1 + 52, 1413, roof_y1 + 56), (220, 190, 80), w=1)
    c.rect((1436, roof_y1 + 16, 1500, roof_y1 + 34), (238, 232, 216), r=1, w=2)
    text(c, (1468, roof_y1 + 25.5), "OFFICE", 12, (60, 50, 54))
    c.rect((1446, roof_y1 + 44, 1490, roof_y1 + 66), (204, 52, 46), r=1, w=1.8)
    text(c, (1468, roof_y1 + 51), "NO", 8, (250, 244, 230))
    text(c, (1468, roof_y1 + 60), "ENTRY", 8, (250, 244, 230))
    # AC unit sticking out on the side
    c.rect((x1 - 4, roof_y1 + 20, x1 + 12, roof_y1 + 46), (196, 196, 190), r=2, w=2)
    for k in range(4):
        c.line([(x1 - 1, roof_y1 + 25 + k * 5), (x1 + 9, roof_y1 + 25 + k * 5)], (120, 120, 116), w=0.8)
    # tin roof with an overhang that shades the top of the face
    soft_shadow(c, lambda m: m.rect((x0 + 6, roof_y1, x1 - 6, roof_y1 + 10)), 90, 2)
    roof = [(x0, y0), (x1, y0), (x1, roof_y1), (x0, roof_y1)]
    c.poly(roof, (176, 178, 184), w=3.0)
    clip = Mask(c).poly(roof).im
    lay = c.layer()
    for x in range(x0 + 6, x1, 10):
        lay.line([(x, y0 + 2), (x, roof_y1 - 2)], (140, 142, 150), w=2.2)
        lay.line([(x + 3, y0 + 2), (x + 3, roof_y1 - 2)], (206, 208, 214), w=1.2)
    c.put(lay, mask=clip)
    rust_patches(c, clip, (x0, y0, x1, roof_y1), rnd, 5)
    for x in (x0 + 40, x0 + 130, x1 - 30):
        m = Mask(c).line([(x, y0 + 30), (x + 2, roof_y1 - 4)], 4).blur(2)
        tint(c, ImageChops.multiply(m.im, clip), RUST, 120)
    c.rect((x0, roof_y1 - 7, x1, roof_y1), (150, 152, 160), r=0, w=2.2)
    hl = Mask(c).rect((x0, y0, x0 + 80, roof_y1)).blur(20)
    tint(c, ImageChops.multiply(hl.im, clip), (255, 255, 255), 40)
    c.ell((x0 + 160, y0 + 30, x0 + 176, y0 + 42), (120, 124, 132), w=2)
    c.ell((x0 + 164, y0 + 33, x0 + 172, y0 + 39), (50, 50, 56), outline=False)
    c.ell((x0 + 40, y0 + 40, x0 + 72, y0 + 62), (44, 44, 50), w=2)
    c.ell((x0 + 49, y0 + 46, x0 + 63, y0 + 56), (90, 90, 96), w=1.4)
    # concrete stoop under the door
    c.rect((1374, y1, 1426, y1 + 10), (196, 190, 182), r=1, w=2.2)
    c.line([(1376, y1 + 2), (1424, y1 + 2)], (222, 218, 212), w=1)


def dog_pen(c, rnd):
    """The dog's pen behind the shack, x 1530-1580, y 320-420."""
    m = Mask(c).rect((1530, 320, 1580, 420))
    paint(c, m, (132, 106, 84), (160, 132, 104), 41, ((16, .6), (4, .4)))
    speckle(c, (1532, 322, 1578, 418), 120, [(110, 90, 70), (190, 170, 140)], rnd)
    hx0, hx1, hy0, hy1 = 1540, 1574, 334, 374
    soft_shadow(c, lambda mm: mm.rect((hx0 + 4, hy0 + 6, hx1 + 6, hy1 + 4)), 70, 2)
    c.rect((hx0 + 2, hy0 + 18, hx1 - 2, hy1), (186, 120, 72), r=0, w=2.2)
    c.ell((1550, hy0 + 26, 1564, hy1 + 10), (46, 32, 30), w=1.8)
    c.rect((hx0 + 2, hy1 - 1, hx1 - 2, hy1 + 1), (186, 120, 72), outline=False)
    c.poly([(hx0 - 2, hy0 + 20), (hx0 + 2, hy0), (hx1 - 2, hy0), (hx1 + 2, hy0 + 20)], (196, 72, 60), w=2.2)
    c.line([((hx0 + hx1) / 2, hy0 + 1), ((hx0 + hx1) / 2, hy0 + 19)], dark((196, 72, 60), .3), w=1.0)
    c.ell((1544, 394, 1558, 402), (60, 110, 190), w=1.6)
    c.ell((1547, 395.5, 1555, 399.5), (150, 200, 236), outline=False)
    c.line([(1562, 406), (1572, 402)], (240, 234, 220), w=2.4)
    fence_v(c, 1530, 320, 420, 40, rnd, post_every=100)
    fence_h(c, 1530, 1580, 320, 30, rnd, post_every=50)
    fence_h(c, 1530, 1580, 420, 30, rnd, post_every=50)


# ================================================================== Lucky's
LOT_LO, LOT_HI = (120, 104, 112), (152, 136, 140)
PAD_LO, PAD_HI = (190, 168, 152), (212, 192, 176)


def joints(c, box, step, col, alpha=255, w=1.2):
    """Expansion joints in a concrete slab."""
    x0, y0, x1, y1 = box
    lay = c.layer()
    for x in range(int(x0) + step, int(x1), step):
        lay.line([(x, y0 + 2), (x, y1 - 2)], col, w=w)
    for y in range(int(y0) + step, int(y1), step):
        lay.line([(x0 + 2, y), (x1 - 2, y)], col, w=w)
    c.put(lay, alpha=alpha)


def luckys():
    W, H = 1400, 1000
    rnd = random.Random(1400)
    c = Canvas(W, H, SS, fill=rgba(LOT_LO), ol=OL)

    paint(c, Mask(c, 255), (92, 160, 64), (128, 188, 84), 21, ((60, .6), (14, .3), (4, .1)))
    lot = Mask(c).rect((80, 80, 1340, 940))
    paint(c, lot, LOT_LO, LOT_HI, 22, ((140, .5), (30, .3), (4, .2)))
    speckle(c, (80, 80, 1340, 940), 3800, [(100, 88, 96), (176, 164, 166), (204, 192, 188)], rnd, size=(0.6, 1.3))
    # concrete: the apron in front of the store and the pad round the pumps
    for box, seed in (((96, 370, 560, 432), 23), ((560, 150, 1040, 410), 24)):
        m = Mask(c).rect(box, r=4)
        paint(c, m, PAD_LO, PAD_HI, seed, ((50, .6), (10, .3), (3, .1)))
        joints(c, box, 60, (160, 140, 126))
        c.rect(box, None, r=4, w=2.0, outline=(130, 112, 108))
        tint(c, Mask(c).rect((box[0], box[3] - 4, box[2], box[3] + 3)).blur(2), (60, 40, 50), 50)
    speckle(c, (560, 150, 1040, 410), 700, [(160, 140, 126), (226, 210, 196)], rnd)
    # patched asphalt and tar-sealed cracks: an old lot fixed again and again
    for (x, y, rx, ry) in [(630, 700, 70, 44), (1060, 470, 66, 34), (240, 860, 60, 36), (980, 860, 50, 30)]:
        pts = blob(x, y, rx, ry, rnd, 9, .18)
        paint(c, Mask(c).poly(pts, smooth=1), (104, 92, 102), (126, 114, 122), rnd.randint(0, 99), ((14, .7), (3, .3)))
        c.poly(pts, None, w=1.4, outline=(70, 60, 70), smooth=1)
    for _ in range(24):
        x, y = rnd.uniform(100, 1320), rnd.uniform(440, 920)
        pts = crack(c, x, y, rnd.uniform(40, 100), rnd.uniform(0, math.tau), rnd, col=(64, 52, 62), edge=(176, 164, 166), w=1.6)
        if rnd.random() < .45:
            px, py = rnd.choice(pts)
            weeds(c, px, py, rnd, .8)
    for (x, y, r) in [(310, 560, 24), (540, 620, 18), (1150, 670, 28), (760, 820, 20), (980, 300, 14),
                      (700, 360, 16), (420, 860, 18), (1240, 420, 16), (1150, 250, 22)]:
        oil_stain(c, x, y, r, rnd)

    # faded parking stalls (street cars park in two of the left ones and the right one)
    paint_line = (232, 226, 206)
    for x in (245, 355, 465, 575):
        tint(c, Mask(c).line([(x, 470), (x, 740)], 5).blur(0.5), paint_line, 140)
    for x in (1095, 1205):
        tint(c, Mask(c).line([(x, 540), (x, 780)], 5).blur(.5), paint_line, 140)
    paint(c, Mask(c).rect((80, 460, 1340, 790)), LOT_LO, LOT_HI, 99, ((5, 1),), alpha=70)
    arr = Mask(c).poly([(690, 870), (710, 870), (710, 812), (728, 812), (700, 780), (672, 812), (690, 812)])
    tint(c, arr.blur(.6), paint_line, 90)
    # a big faded four-leaf clover painted in the middle of the lot, Lucky's trademark
    cl = Mask(c)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        cl.ell((830 + dx * 26 - 28, 600 + dy * 22 - 24, 830 + dx * 26 + 28, 600 + dy * 22 + 24))
    cl.line([(830, 610), (850, 660)], 8)
    paint(c, cl.blur(.8), (96, 150, 90), (130, 176, 112), 98, ((6, .5), (2, .5)), alpha=120)

    # fences: wood plank fence along the top and both sides
    wood_fence_h(c, 60, 1360, 76, 44, rnd)
    wood_fence_v(c, 1352, 76, 944, 44)
    wood_fence_v(c, 72, 76, 944, 44)
    for x in range(90, 1340, 22):
        if rnd.random() < .6:
            weeds(c, x + rnd.uniform(-5, 5), 84 + rnd.uniform(0, 6), rnd, rnd.uniform(.8, 1.15), dry=rnd.random() < .3)
    for y in range(100, 930, 24):
        for fx, d in ((88, 1), (1338, -1)):
            if rnd.random() < .5:
                weeds(c, fx + rnd.uniform(0, 6) * d, y, rnd, rnd.uniform(.8, 1.05))
    for x in (30, 1376):
        for y in range(120, 920, 110):
            bush(c, x + rnd.uniform(-8, 8), y + rnd.uniform(-20, 20), rnd.uniform(18, 24), rnd)

    # extension cord from the store's side wall round to where the food truck parks
    c.line([(522, 340), (548, 392), (700, 418), (980, 416), (1060, 380), (1092, 300), (1110, 280)], (230, 120, 40), w=2.0, smooth=2)

    pump_island(c, rnd)
    store(c, rnd)

    # sidewalk and curb with a driveway cut, street along the bottom
    side = Mask(c).rect((0, 940, W, 972))
    paint(c, side, dark(SIDEWALK, .05), light(SIDEWALK, .05), 31, ((40, .6), (8, .4)))
    for x in range(0, W, 64):
        if not 560 < x < 860:
            c.line([(x, 941), (x, 971)], dark(SIDEWALK, .18), w=1.2)
    street = Mask(c).rect((0, 972, W, H))
    paint(c, street, dark(ASPHALT, .08), ASPHALT, 32, ((40, .6), (6, .4)))
    c.rect((-4, 968, 560, 976), (214, 202, 192), r=0, w=2)
    c.rect((860, 968, W + 4, 976), (214, 202, 192), r=0, w=2)
    c.poly([(540, 973), (572, 941), (848, 941), (880, 973)], dark(SIDEWALK, .06), outline=False)
    c.line([(540, 973), (572, 941)], dark(SIDEWALK, .3), w=1.2)
    c.line([(880, 973), (848, 941)], dark(SIDEWALK, .3), w=1.2)
    c.line([(0, 940), (572, 940)], dark(SIDEWALK, .3), w=1.4)
    c.line([(848, 940), (W, 940)], dark(SIDEWALK, .3), w=1.4)
    for x in range(0, W, 110):
        c.rect((x + 20, 990, x + 70, 994), (238, 226, 190), r=1, outline=False)
    im = finish(c, 6)
    save_map(im, "luckys_base.png")
    return c, im


def wood_fence_h(c, x0, x1, y, h, rnd):
    soft_shadow(c, lambda m: m.rect((x0, y - 2, x1, y + 10)), 60, 3)
    wood = (176, 128, 86)
    for x in range(int(x0), int(x1), 12):
        col = mix(wood, dark(wood, .2), rnd.random() * .6)
        top = y - h + rnd.uniform(-1.5, 1.5)
        c.poly([(x, y), (x, top + 3), (x + 6, top), (x + 12, top + 3), (x + 12, y)], col, w=1.8)
        c.line([(x + 2.5, top + 5), (x + 2.5, y - 3)], light(col, .2), w=1)
    c.rect((x0, y - h * .72, x1, y - h * .72 + 5), dark(wood, .25), r=0, w=1.6)
    c.rect((x0, y - h * .28, x1, y - h * .28 + 5), dark(wood, .25), r=0, w=1.6)


def wood_fence_v(c, x, y0, y1, h):
    soft_shadow(c, lambda m: m.rect((x + 3, y0, x + 12, y1)), 50, 3)
    wood = (176, 128, 86)
    c.rect((x - 5, y0 - h * .2, x + 5, y1), wood, r=1, w=2.2)
    for y in range(int(y0), int(y1), 12):
        c.line([(x - 4, y), (x + 4, y)], dark(wood, .3), w=1)
    c.line([(x - 2.6, y0), (x - 2.6, y1 - 2)], light(wood, .25), w=1)


def pump_island(c, rnd):
    """Pump island x 620-980, y 220-340: a raised concrete slab with two empty pump bases."""
    x0, x1, y0, y1 = 620, 980, 220, 340
    lip = 14
    soft_shadow(c, lambda m: m.rect((x0 + 8, y0 + 10, x1 + 12, y1 + 8), r=30), 80, 4)
    c.rect((x0, y0 + lip, x1, y1), (170, 156, 146), r=26)
    c.rect((x0, y0, x1, y1 - lip), (214, 202, 188), r=26)
    m = Mask(c).rect((x0 + 2, y0 + 2, x1 - 2, y1 - lip - 2), r=24)
    paint(c, m, (204, 192, 178), (224, 214, 200), 51, ((24, .6), (5, .4)))
    lay = c.layer()
    for x in range(x0, x1, 28):
        lay.poly([(x, y1 - lip), (x + 14, y1 - lip), (x + 10, y1), (x - 4, y1)], (232, 190, 64), outline=False)
    c.put(lay, alpha=190, mask=Mask(c).rect((x0, y1 - lip, x1, y1), r=10).im)
    c.rect((x0, y0, x1, y1), None, r=26, w=2.8)
    c.line([(x0 + 22, y1 - lip), (x1 - 22, y1 - lip)], INK, w=2)
    hl = Mask(c).rect((x0, y0, x1, y0 + 12), r=12).blur(5)
    tint(c, ImageChops.multiply(hl.im, m.im), (255, 255, 255), 60)
    for cx, num in ((720, "1"), (880, "2")):
        # where the pumps stood: a concrete pedestal, bolt stubs and capped pipes
        soft_shadow(c, lambda mm, cx=cx: mm.rect((cx - 30, 258, cx + 42, 310)), 70, 2)
        c.rect((cx - 34, 252, cx + 34, 304), (176, 166, 154), r=3, w=2.4)
        c.rect((cx - 34, 252, cx + 34, 292), (220, 210, 198), r=3, w=2.4)
        for bx, by in ((cx - 26, 260), (cx + 26, 260), (cx - 26, 284), (cx + 26, 284)):
            c.ell((bx - 2.6, by - 2.6, bx + 2.6, by + 2.6), (120, 116, 112), w=1.2)
        c.ell((cx - 9, 264, cx + 9, 278), (100, 104, 112), w=1.8)
        c.ell((cx - 5, 267, cx + 5, 275), (60, 62, 70), outline=False)
        text(c, (cx, 298), num, 9, (110, 100, 96))
        oil_stain(c, cx + rnd.uniform(-10, 10), 274, 10, rnd)


def store(c, rnd):
    """The old store, x 120-520, y 120-380: a room seen from above (no roof), like Reggie's
    garage. Back wall top at y 120, front wall face y 293-380 with the door opening at x 302-338."""
    x0, x1 = 120, 520
    soft_shadow(c, lambda m: m.rect((x1 - 4, 130, x1 + 16, 386)), 70, 6)
    checker_floor(c, (133, 192, 507, 386), 22, (234, 224, 204), (198, 86, 76))
    paint(c, Mask(c).rect((133, 192, 507, 386)), (150, 130, 120), (236, 226, 214), 61, ((30, .6), (6, .4)), alpha=60)
    # old shop counter on the right, and the clean square where the cooler stood
    tint(c, Mask(c).rect((150, 204, 220, 236)).blur(2), (80, 60, 60), 50)
    soft_shadow(c, lambda m: m.rect((424, 234, 510, 246)), 70, 2)
    c.rect((420, 208, 500, 238), (150, 92, 64), r=1, w=2.4)
    for k in range(3):
        c.line([(426 + k * 26, 212), (426 + k * 26, 236)], dark((150, 92, 64), .25), w=1)
    c.rect((416, 196, 504, 210), (210, 164, 110), r=1, w=2.4)
    c.rect((440, 192, 460, 204), (80, 84, 92), r=1, w=1.4)    # old register
    c.rect((443, 194, 457, 198), (150, 210, 160), r=0, outline=False)
    # back wall with faded posters
    wall_box(c, x0, x1, 120, 133, 196, band=SHOP_RED, band_h=12)
    for (px, py, pw, ph, col) in [(170, 142, 34, 40, (236, 200, 90)), (226, 146, 30, 36, (120, 170, 210)),
                                  (296, 140, 40, 30, (236, 230, 216))]:
        c.rect((px, py, px + pw, py + ph), mix(col, (240, 230, 220), .3), r=1, w=1.6)
        c.rect((px + 4, py + 4, px + pw - 4, py + ph * .55), mix(col, (60, 60, 70), .25), r=0, outline=False)
        c.line([(px + 5, py + ph * .72), (px + pw - 5, py + ph * .72)], (90, 80, 80), w=1)
    c.ell((364, 146, 384, 166), (240, 236, 226), w=1.8)
    c.line([(374, 156), (374, 150)], INK, w=1)
    c.line([(374, 156), (379, 157)], INK, w=1)
    wall_side(c, x0, x0 + 13, 120, 292)
    wall_side(c, x1 - 13, x1, 120, 292)
    store_front(c)


def checker_floor(c, box, sz, a, b):
    x0, y0, x1, y1 = box
    lay = c.layer()
    for j, y in enumerate(range(int(y0), int(y1), sz)):
        for i, x in enumerate(range(int(x0), int(x1), sz)):
            lay.rect((x, y, x + sz, y + sz), a if (i + j) % 2 else b, r=0, outline=False)
    c.put(lay, mask=Mask(c).rect(box).im)


def pillar(c, x0, x1, cap_y0, cap_y1, y1, cap, face, base):
    """A corner pillar like the shop's: a block cap, a face, a darker foot."""
    c.rect((x0, cap_y1, x1, y1), face, r=0, w=2.6)
    c.rect((x0, y1 - 12, x1, y1), base, r=0, w=2.6)
    c.line([(x0 + 3, cap_y1 + 3), (x0 + 3, y1 - 14)], light(face, .3), w=1.2)
    c.rect((x0 - 2, cap_y0, x1 + 2, cap_y1), cap, r=1, w=2.6)
    c.line([(x0 + 1, cap_y0 + 2.5), (x1 - 1, cap_y0 + 2.5)], light(cap, .4), w=1.2)


def store_front(c):
    """The store's south wall: cap at y 283-293, face 293-380, door opening x 302-338."""
    x0, x1 = 120, 520
    face_top, base = 293, 380
    wall_box(c, x0, x1, 283, face_top, base, band=SHOP_RED, band_h=14)
    for wx0, wx1 in ((146, 284), (356, 494)):
        c.rect((wx0, 316, wx1, 362), (236, 230, 216), r=1, w=2.4)
        c.rect((wx0 + 4, 320, wx1 - 4, 358), (100, 140, 184), r=0, w=1.6)
        g = c.layer()
        g.poly([(wx0 + 14, 320), (wx0 + 40, 320), (wx0 + 20, 358), (wx0 - 6, 358)], (255, 255, 255), outline=False)
        g.poly([(wx0 + 48, 320), (wx0 + 58, 320), (wx0 + 38, 358), (wx0 + 28, 358)], (255, 255, 255), outline=False)
        c.put(g, alpha=60, mask=Mask(c).rect((wx0 + 4, 320, wx1 - 4, 358)).im)
        c.line([((wx0 + wx1) / 2, 320), ((wx0 + wx1) / 2, 358)], (236, 230, 216), w=3)
        c.line([((wx0 + wx1) / 2, 320), ((wx0 + wx1) / 2, 358)], INK, w=1)
    c.rect((382, 326, 412, 348), (250, 240, 170), r=0, w=1.2)
    text(c, (397, 334), "OPEN", 7, (200, 50, 46))
    c.line([(386, 343), (408, 343)], (200, 50, 46), w=0.8)
    # door frame; the opening shows the checker floor (cut see-through in the front wall sprite)
    c.rect((296, 300, 344, base), SLATE, r=0, w=2.4)
    checker_floor(c, (302, 306, 338, base), 22, (234, 224, 204), (198, 86, 76))
    c.rect((302, 306, 338, base), None, r=0, w=1.6)
    # the LUCKY'S sign board along the top of the wall
    c.rect((170, 295, 470, 313), (34, 86, 66), r=2, w=2.4)
    text(c, (320, 304), "LUCKY'S", 13, (248, 216, 92), stroke=1.2, spacing=3)
    for sx in (196, 444):
        clover(c, sx, 304, 5)
    for px in (x0, x1 - 16):
        pillar(c, px, px + 16, 279, 291, base, (150, 168, 192), SHOP_RED, SLATE)


def clover(c, x, y, r):
    col = (110, 196, 92)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        c.ell((x + dx * r * .6 - r * .55, y + dy * r * .6 - r * .55, x + dx * r * .6 + r * .55, y + dy * r * .6 + r * .55), col, w=1)


# ================================================================== Vega's garage
PAVER_LO, PAVER_HI = (206, 184, 160), (226, 208, 186)
VEGA_CAP = (244, 232, 214)
MAROON = (134, 40, 52)
GOLD = (226, 184, 92)


def vega_garage():
    W, H = 1400, 1100
    rnd = random.Random(1100)
    c = Canvas(W, H, SS, fill=rgba(ASPHALT), ol=OL)

    # warm concrete paving round the building, newer asphalt in the back lot
    court = Mask(c).rect((0, 0, W, 650))
    paint(c, court, PAVER_LO, PAVER_HI, 70, ((90, .55), (20, .3), (4, .15)))
    joints(c, (0, 0, W, 650), 64, (186, 162, 140))
    lot = Mask(c).rect((0, 650, W, 1052))
    paint(c, lot, (112, 98, 108), (138, 124, 132), 71, ((100, .5), (20, .3), (4, .2)))
    speckle(c, (0, 650, W, 1052), 2200, [(92, 84, 94), (168, 158, 162)], rnd, size=(.6, 1.2))
    speckle(c, (0, 0, W, 650), 1400, [(176, 156, 136), (236, 222, 204)], rnd, size=(.6, 1.2))
    c.rect((-4, 646, W + 4, 654), (214, 204, 192), r=0, w=2.0)
    tint(c, Mask(c).rect((0, 654, W, 662)).blur(2), (40, 26, 40), 60)
    # outside the back fence: an alley with weeds
    alley = Mask(c).rect((0, 1052, W, H))
    paint(c, alley, (130, 106, 92), (160, 138, 116), 72, ((40, .6), (8, .4)))
    for _ in range(8):
        crack(c, rnd.uniform(0, W), rnd.uniform(1062, 1094), 60, rnd.uniform(-.3, .3), rnd, (84, 66, 60))
    # parking lines in the back lot and a drain
    lines = (232, 226, 208)
    for x in range(380, 1060, 120):
        tint(c, Mask(c).line([(x, 800), (x, 980)], 5).blur(.5), lines, 170)
    tint(c, Mask(c).line([(380, 980), (980, 980)], 5).blur(.5), lines, 170)
    c.rect((680, 1004, 720, 1020), (70, 70, 78), r=1, w=2)
    for k in range(5):
        c.line([(684 + k * 8, 1006), (684 + k * 8, 1018)], (40, 40, 46), w=1.4)
    for (x, y, r) in [(520, 900, 18), (860, 860, 14), (240, 760, 16), (1000, 700, 12)]:
        oil_stain(c, x, y, r, rnd)
    # worn path from the back gap to the side door (the way in for anyone sneaking)
    worn_path(c, [(220, 1040), (200, 900), (170, 700), (200, 560), (276, 500)], 34, (150, 136, 140), 40)
    # concrete pad for the guard booth (the booth is a prop)
    c.rect((1140, 690, 1300, 832), (196, 188, 178), r=3, w=2.2)
    paint(c, Mask(c).rect((1142, 692, 1298, 830), r=3), (192, 184, 174), (212, 204, 194), 74, ((20, .6), (5, .4)))
    c.line([(1144, 694), (1296, 694)], (226, 220, 212), w=1.2)

    # dog run inside the east fence
    run = Mask(c).rect((1320, 660, 1390, 1000))
    paint(c, run, (146, 116, 90), (174, 146, 114), 75, ((18, .6), (4, .4)))
    speckle(c, (1322, 662, 1388, 998), 260, [(110, 90, 70), (196, 176, 146)], rnd)
    tire_tracks(c, [(1355, 680), (1350, 800), (1358, 980)], rnd, gauge=14, alpha=26)
    c.ell((1336, 960, 1352, 970), (60, 110, 190), w=1.6)
    c.ell((1339, 961.5, 1349, 967.5), (150, 200, 236), outline=False)

    # planters along the building's west wall, palms outside the top wall
    for y in (200, 330):
        planter(c, 236, y, rnd)
    for x in (40, 1360):
        palm_top(c, x, 18, 74, rnd)
    stucco_wall(c, 0, W, 60, 44)
    FH = 50
    fence_v(c, 16, 60, 1050, FH, rnd)
    fence_v(c, 1390, 60, 1050, FH, rnd)
    fence_v(c, 1320, 660, 1000, FH, rnd, post_every=85)
    fence_h(c, 1320, 1390, 660, FH, rnd, post_every=70)
    fence_h(c, 1320, 1390, 1000, FH, rnd, post_every=70)

    loading_dock(c, rnd)
    garage(c, rnd)
    for x in range(30, 1380, 26):
        if rnd.random() < .5 and not 180 < x < 270 and not 1240 < x < 1360:
            weeds(c, x, 1058, rnd, rnd.uniform(.8, 1.1), dry=True)
    # back fence: gap at x 220 for sneaking in, rolling gate at x 1300
    fence_h(c, 16, 1390, 1050, FH, rnd, holes=[VEGA_HOLE], gate=(1250, 1350))
    im = finish(c, 7)
    save_map(im, "vega_garage_base.png")
    return c, im


VEGA_HOLE = (220, 48, 40)


def planter(c, x, y, rnd):
    soft_shadow(c, lambda m: m.rect((x - 24, y - 10, x + 34, y + 30)), 70, 3)
    c.rect((x - 28, y + 4, x + 28, y + 22), dark((196, 120, 88), .15), r=2)
    c.rect((x - 28, y - 14, x + 28, y + 6), (196, 120, 88), r=2)
    c.rect((x - 23, y - 10, x + 23, y + 2), (96, 70, 50), r=1, outline=False)
    bush(c, x - 10, y - 8, 13, rnd)
    bush(c, x + 10, y - 6, 12, rnd)


def stucco_wall(c, x0, x1, y, h):
    """A stucco wall with a terracotta tile cap; we see the cap and the south face."""
    soft_shadow(c, lambda m: m.rect((x0, y - 2, x1, y + 12)), 70, 4)
    c.rect((x0 - 4, y - h + 8, x1 + 4, y), (232, 214, 190), r=0)
    paint(c, Mask(c).rect((x0 - 4, y - h + 10, x1 + 4, y - 2)), (222, 202, 178), (242, 226, 206), 81, ((10, .5), (3, .5)))
    c.rect((x0 - 4, y - 9, x1 + 4, y), (190, 112, 84), r=0)
    c.rect((x0 - 4, y - h, x1 + 4, y - h + 10), (196, 98, 66), r=1)
    for x in range(int(x0), int(x1), 14):
        c.arc((x, y - h + 1, x + 14, y - h + 12), 180, 360, dark((196, 98, 66), .3), w=1.2)
    c.line([(x0, y - h + 2), (x1, y - h + 2)], light((196, 98, 66), .3), w=1.2)


def loading_dock(c, rnd):
    """Raised concrete dock x 1100-1300, y 520-640: top surface, then a 34 px face with bumpers."""
    x0, x1, y0, y1 = 1100, 1300, 520, 640
    face = 34
    soft_shadow(c, lambda m: m.rect((x0 + 10, y0 + 10, x1 + 16, y1 + 12)), 90, 5)
    c.rect((x0, y1 - face, x1, y1), (164, 156, 148), r=0, w=2.8)
    paint(c, Mask(c).rect((x0 + 2, y1 - face + 2, x1 - 2, y1 - 2)), (150, 142, 134), (172, 164, 156), 92, ((10, .6), (3, .4)))
    c.rect((x0, y0, x1, y1 - face), (206, 198, 188), r=0, w=2.8)
    paint(c, Mask(c).rect((x0 + 2, y0 + 2, x1 - 2, y1 - face - 2)), (196, 188, 178), (218, 210, 200), 91, ((20, .6), (5, .4)))
    joints(c, (x0, y0, x1, y1 - face), 50, (176, 168, 158))
    hazard_stripes(c, (x0 + 2, y1 - face - 8, x1 - 2, y1 - face - 1), step=8)
    c.line([(x0, y1 - face), (x1, y1 - face)], INK, w=2.4)
    for bx in (x0 + 30, x1 - 44):
        c.rect((bx, y1 - face + 6, bx + 14, y1 - 4), (40, 38, 42), r=2, w=1.8)
    for k in range(3):
        c.rect((x0 + 70, y1 - face + k * 11, x0 + 110, y1 - face + k * 11 + 11), mix((206, 198, 188), (150, 144, 136), k / 3), r=0, w=1.6)
    hl = Mask(c).rect((x0, y0, x1, y0 + 14)).blur(5)
    tint(c, hl, (255, 255, 255), 40)


CHECK_A, CHECK_B = (240, 232, 218), (58, 50, 64)


def garage(c, rnd):
    """Show garage: floor x 300-1100, y 160-533 seen from above, walls round it.
    Back wall face y 86-160, side wall tops x 286-300 and 1100-1114, south wall face
    y 545-640 with the roll-up door at x 600-800. Side door gap in the west wall, y 476-524."""
    x0, x1 = 300, 1100
    soft_shadow(c, lambda m: m.rect((x1, 90, x1 + 26, 650)), 80, 8)
    floor = Mask(c).rect((x0, 150, x1, 546))
    checker_floor(c, (x0, 150, x1, 546), 32, CHECK_A, CHECK_B)
    # a dark border band round the checker, like a showroom floor
    for box in ((x0, 160, x1, 172), (x0, 160, x0 + 12, 546), (x1 - 12, 160, x1, 546)):
        c.rect(box, CHECK_B, r=0, outline=False)
    # polish: soft pools of reflected light and the long glints of the ceiling tubes
    gloss = Mask(c)
    for gx in (440, 700, 960):
        gloss.ell((gx - 90, 190, gx + 90, 540))
    gloss.blur(40)
    tint(c, ImageChops.multiply(gloss.im, floor.im), (255, 250, 245), 70)
    for gx in (440, 700, 960):
        for gy, a in ((236, 90), (420, 70)):
            tint(c, ImageChops.multiply(Mask(c).rect((gx - 50, gy, gx + 50, gy + 5)).blur(2.5).im, floor.im), (255, 255, 255), a)
    shade = Mask(c).rect((x0, 150, x1, 220)).blur(20)
    tint(c, ImageChops.multiply(shade.im, floor.im), (30, 20, 40), 50)
    # a maroon carpet runner from the front door to the turntable
    c.rect((640, 482, 760, 546), MAROON, r=0, w=2)
    c.rect((646, 482, 754, 546), None, r=0, outline=GOLD, w=1.4)
    # back wall: deep maroon with gold pinstripes, a neon script sign and two framed car posters
    wall_box(c, x0 - 14, x1 + 14, 72, 86, 160, cap=VEGA_CAP, face=MAROON, band=(70, 24, 34), band_h=12)
    c.line([(x0 - 10, 96), (x1 + 10, 96)], GOLD, w=1.6)
    c.line([(x0 - 10, 145), (x1 + 10, 145)], GOLD, w=1.6)
    glow = Mask(c).rect((596, 100, 804, 144), r=14).blur(10)
    tint(c, glow, (255, 110, 160), 140)
    text(c, (700, 122), "VEGA", 34, (255, 232, 240), stroke=2.4, stroke_fill=(236, 56, 124), spacing=8)
    for px in (470, 930):
        c.rect((px - 44, 98, px + 44, 140), GOLD, r=2, w=2.2)
        c.rect((px - 39, 102, px + 39, 136), (250, 214, 150), r=0, w=1.2)
        car_silhouette(c, px, 126, 64)
    wall_side(c, x0 - 14, x0, 72, 476, cap=VEGA_CAP)
    wall_side(c, x0 - 14, x0, 524, 545, cap=VEGA_CAP)
    c.rect((x0 - 16, 472, x0 + 2, 478), SLATE, r=0, w=1.4)
    c.rect((x0 - 16, 522, x0 + 2, 528), SLATE, r=0, w=1.4)
    c.rect((x0 - 14, 478, x0, 522), (180, 172, 164), r=0, outline=False)   # threshold
    wall_side(c, x1, x1 + 14, 72, 545, cap=VEGA_CAP)
    vega_front(c)


def car_silhouette(c, cx, by, w):
    """A low classic car in profile, for the wall posters."""
    pts = [(cx - w / 2, by), (cx - w / 2, by - 6), (cx - w * .3, by - 8), (cx - w * .15, by - 15), (cx + w * .15, by - 15),
           (cx + w * .28, by - 8), (cx + w / 2, by - 7), (cx + w / 2, by)]
    c.poly(pts, (130, 36, 60), w=1.2)
    for fx in (-.3, .3):
        c.ell((cx + w * fx - 5, by - 5, cx + w * fx + 5, by + 5), (40, 36, 44), w=1)
        c.ell((cx + w * fx - 2.4, by - 2.4, cx + w * fx + 2.4, by + 2.4), GOLD, outline=False)


def vega_front(c):
    """South wall: cap y 533-545, face 545-640, roll-up door x 600-800 (closed)."""
    x0, x1 = 286, 1114
    wall_box(c, x0, x1, 533, 545, 640, cap=VEGA_CAP, face=(238, 222, 200), band=MAROON, band_h=18)
    c.line([(x0 + 4, 618), (x1 - 4, 618)], GOLD, w=1.6)
    for lx in (540, 860):
        c.rect((lx - 7, 562, lx + 7, 584), (60, 56, 60), r=3, w=1.8)
        c.ell((lx - 4, 568, lx + 4, 580), (255, 236, 170), w=1)
    c.rect((594, 552, 806, 640), (60, 56, 60), r=0, w=2.4)
    door = (214, 212, 208)
    c.rect((600, 558, 800, 640), door, r=0, w=2)
    for y in range(566, 638, 8):
        c.line([(602, y), (798, y)], dark(door, .25), w=1.2)
        c.line([(602, y + 1.6), (798, y + 1.6)], light(door, .4), w=0.7)
    c.rect((600, 632, 800, 640), dark(door, .3), r=0, w=1.6)
    c.rect((690, 626, 710, 632), (60, 60, 66), r=1, w=1)
    for wx in (400, 1000):
        c.rect((wx - 44, 564, wx + 44, 606), GOLD, r=1, w=2.4)
        c.rect((wx - 40, 568, wx + 40, 602), (70, 90, 126), r=0, w=1.4)
        for k in range(5):
            c.line([(wx - 39, 572 + k * 6), (wx + 39, 572 + k * 6)], (112, 132, 168), w=1.2)
    for px in (x0, x1 - 18):
        pillar(c, px, px + 18, 529, 543, 640, VEGA_CAP, MAROON, (70, 24, 34))


# ================================================================== main
def preview(maps):
    PREVIEW.mkdir(parents=True, exist_ok=True)
    shop = Image.open(MAPS / "reggies_shop_base.png").convert("RGB")
    ims = [shop] + maps
    scale = 0.5
    ws = [int(i.width * scale) for i in ims]
    hs = [int(i.height * scale) for i in ims]
    sheet = Image.new("RGB", (ws[0] + ws[1] + 30, hs[0] + max(hs[2], hs[3]) + 30), (40, 34, 38))
    pos = [(10, 10), (ws[0] + 20, 10), (10, hs[0] + 20), (ws[2] + 20, hs[0] + 20)]
    for im, (x, y), w, h in zip(ims, pos, ws, hs):
        sheet.paste(im.resize((w, h), Image.LANCZOS), (x, y))
    sheet.save(PREVIEW / "maps_preview.png")
    print("wrote tests/output/maps_preview.png")


def main():
    jy = junkyard()
    lc, lim = luckys()
    # Lucky's front wall: x 120-520, cap top 283 to the base 380; the door opening is see-through
    floor = luckys_floor(lim)
    save_front_wall(lim, floor, (120, 283, 520, 381), 380, "luckys_front_wall.png", "luckys_floor.png",
                    cuts=[(302, 306, 338, 381)])
    vc, vim = vega_garage()
    floor = vega_floor(vim)
    save_front_wall(vim, floor, (286, 533, 1114, 641), 640, "vega_garage_front_wall.png", "vega_garage_floor.png")
    if "preview" in sys.argv[1:]:
        preview([jy, lim, vim])


def _extend_floor(im, box, band):
    """Repeats a band of floor rows downward over box (the front wall's spot)."""
    x0, y0, x1, y1 = box
    b0, b1 = band
    out = im.copy()
    strip = im.crop((x0, b0, x1, b1))
    y = y0
    while y < y1:
        out.paste(strip, (x0, y))
        y += b1 - b0
    return out


def luckys_floor(im):
    # floor tiles repeat every 44 px (two checker rows), so copying a 44-row band keeps the pattern
    out = _extend_floor(im, (133, 283, 507, 381), (239, 283))
    # the ground in front of the store continues where the wall's bottom used to be
    return _restore_outside(im, out, (120, 283, 520, 381), 133, 507)


def vega_floor(im):
    out = _extend_floor(im, (300, 533, 1100, 641), (469, 533))   # 64 rows = two checker rows
    return _restore_outside(im, out, (286, 533, 1114, 641), 300, 1100)


def _restore_outside(src, out, box, in_x0, in_x1):
    """Wall columns outside the room's inside edges show the side walls continuing down."""
    x0, y0, x1, y1 = box
    for (a, b) in ((x0, in_x0), (in_x1, x1)):
        strip = src.crop((a, y0 - 100, b, y0 - 80))
        y = y0
        while y < y1:
            out.paste(strip, (a, y))
            y += 20
    return out


if __name__ == "__main__":
    main()

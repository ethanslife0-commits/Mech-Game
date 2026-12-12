"""Small drawing kit shared by the art tools: thick-outline cartoon shapes drawn at
high resolution and scaled down (supersampling), in the same style as the map.

    c = Canvas(400, 300)          # final size in pixels
    c.rect((10, 10, 100, 80), RED, r=8)
    c.save("out.png")
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parent.parent
INK = (30, 22, 26, 255)
CLEAR = (0, 0, 0, 0)


def chaikin(pts, n=2, closed=True):
    for _ in range(n):
        out = []
        m = len(pts) if closed else len(pts) - 1
        for i in range(m):
            p, q = pts[i], pts[(i + 1) % len(pts)]
            out += [(p[0] * .75 + q[0] * .25, p[1] * .75 + q[1] * .25),
                    (p[0] * .25 + q[0] * .75, p[1] * .25 + q[1] * .75)]
        if not closed:
            out = [pts[0]] + out + [pts[-1]]
        pts = out
    return pts


def rgba(c, a=255):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (a,)
    return tuple(c[:3]) + ((c[3],) if len(c) > 3 else (a,))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def dark(c, t=0.25):
    return mix(c, (0, 0, 0), t)


def light(c, t=0.25):
    return mix(c, (255, 255, 255), t)


class Canvas:
    """A transparent (or filled) image drawn at ss times its final size."""

    def __init__(self, w, h, ss=2, fill=CLEAR, ol=6):
        self.w, self.h, self.ss, self.ol = w, h, ss, ol
        self.img = Image.new("RGBA", (w * ss, h * ss), fill)
        self.d = ImageDraw.Draw(self.img)

    # coordinates
    def S(self, pts):
        return [(x * self.ss, y * self.ss) for x, y in pts]

    def B(self, box):
        x0, y0, x1, y1 = box
        return [min(x0, x1) * self.ss, min(y0, y1) * self.ss, max(x0, x1) * self.ss, max(y0, y1) * self.ss]

    def _w(self, w):
        return max(1, int(round((self.ol if w is None else w) * self.ss)))

    # shapes
    def poly(self, pts, fill, outline=True, w=None, smooth=0):
        if smooth:
            pts = chaikin(pts, smooth)
        p = self.S(pts)
        if fill is not None:
            self.d.polygon(p, fill=rgba(fill))
        if outline:
            self.d.line(p + [p[0], p[1]], fill=INK if outline is True else rgba(outline), width=self._w(w), joint="curve")

    def rect(self, box, fill, r=0, outline=True, w=None):
        col = INK if outline is True else (rgba(outline) if outline else None)
        self.d.rounded_rectangle(self.B(box), radius=r * self.ss, fill=rgba(fill) if fill is not None else None,
                                 outline=col, width=self._w(w) if outline else 0)

    def ell(self, box, fill, outline=True, w=None):
        col = INK if outline is True else (rgba(outline) if outline else None)
        self.d.ellipse(self.B(box), fill=rgba(fill) if fill is not None else None, outline=col,
                       width=self._w(w) if outline else 0)

    def line(self, pts, fill=INK, w=None, smooth=0):
        if smooth:
            pts = chaikin(pts, smooth, closed=False)
        self.d.line(self.S(pts), fill=rgba(fill), width=self._w(w), joint="curve")

    def arc(self, box, a0, a1, fill=INK, w=None):
        self.d.arc(self.B(box), a0, a1, fill=rgba(fill), width=self._w(w))

    def text_rect(self, box, fill):
        self.d.rectangle(self.B(box), fill=rgba(fill))

    # layers
    def layer(self):
        return Canvas(self.w, self.h, self.ss, CLEAR, self.ol)

    def mask(self):
        return self.img.getchannel("A")

    def put(self, layer, alpha=255, mask=None, blur=0):
        im = layer.img
        if blur:
            im = im.filter(ImageFilter.GaussianBlur(blur * self.ss))
        if alpha != 255 or mask is not None:
            im = im.copy()
            a = im.getchannel("A")
            if alpha != 255:
                a = a.point(lambda v: v * alpha // 255)
            if mask is not None:
                a = ImageChops.multiply(a, mask)
            im.putalpha(a)
        self.img.alpha_composite(im)

    def gradient(self, box, top, bottom, horizontal=False):
        x0, y0, x1, y1 = [int(v) for v in self.B(box)]
        g = Image.new("RGBA", (max(1, x1 - x0), max(1, y1 - y0)))
        gd = ImageDraw.Draw(g)
        n = g.width if horizontal else g.height
        for i in range(n):
            t = i / max(1, n - 1)
            c = tuple(int(top[k] + (bottom[k] - top[k]) * t) for k in range(3)) + (255,)
            if horizontal:
                gd.line([(i, 0), (i, g.height)], fill=c)
            else:
                gd.line([(0, i), (g.width, i)], fill=c)
        self.img.alpha_composite(g, (x0, y0))

    def shaded(self, draw_fn, shade=None, highlight=None):
        """Draw shapes into a mask, then paint shade/highlight shapes clipped to it."""
        m = self.layer()
        draw_fn(m)
        mk = m.mask()
        if shade:
            s = self.layer()
            shade(s)
            self.put(s, mask=mk)
        if highlight:
            h = self.layer()
            highlight(h)
            self.put(h, mask=mk)

    def final(self, crop=True, pad=2):
        im = self.img.resize((self.w, self.h), Image.LANCZOS)
        if crop:
            bb = im.getchannel("A").getbbox()
            if bb:
                bb = (max(0, bb[0] - pad), max(0, bb[1] - pad), min(im.width, bb[2] + pad), min(im.height, bb[3] + pad))
                im = im.crop(bb)
        return im

    def save(self, path, crop=False, rgb=False):
        im = self.final(crop=crop)
        if rgb:
            im = im.convert("RGB")
        path = Path(path)
        path.parent.mkdir(parents=True, exist_ok=True)
        im.save(path, optimize=True)
        print("wrote", path.relative_to(ROOT), im.size)
        return im

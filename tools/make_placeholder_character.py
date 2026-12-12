"""Generates the placeholder character layer sheets in assets/characters/placeholder/.

Each sheet: 5 columns (idle, walk1-4) x 3 rows (front, back, side facing right).
Frame 48x72, feet at the bottom center. Layers are white/grey with black outlines so the
game can tint them any color. Replace these with real art in the same layout.

Run: python tools/make_placeholder_character.py   (needs Pillow)
"""
from pathlib import Path
from PIL import Image, ImageDraw

FW, FH = 48, 72
COLS, ROWS = 5, 3
SS = 4  # supersampling for smooth edges
OUT = Path(__file__).resolve().parent.parent / "assets" / "characters" / "placeholder"

INK = (24, 20, 22, 255)
LIGHT = (255, 255, 255, 255)
SHADE = (205, 205, 205, 255)
W = 2  # outline width (in frame pixels)

FRONT, BACK, SIDE = 0, 1, 2

# Walk cycle per column: (leg swing -1..1, body bob in px). Column 0 = idle.
CYCLE = [(0, 0), (1, 0), (0, -1), (-1, 0), (0, -1)]

HEAD_C = (24, 22)
HEAD_R = 13


class Frame:
    def __init__(self, img, col, row):
        self.d = ImageDraw.Draw(img)
        self.ox = col * FW
        self.oy = row * FH

    def _p(self, pts, bob):
        return [((self.ox + x) * SS, (self.oy + y + bob) * SS) for x, y in pts]

    def ellipse(self, box, fill, bob=0, outline=True):
        x0, y0, x1, y1 = box
        self.d.ellipse([*self._p([(x0, y0)], bob)[0], *self._p([(x1, y1)], bob)[0]],
                       fill=fill, outline=INK if outline else None, width=W * SS if outline else 0)

    def rect(self, box, fill, bob=0, r=3, outline=True):
        x0, y0, x1, y1 = box
        self.d.rounded_rectangle([*self._p([(x0, y0)], bob)[0], *self._p([(x1, y1)], bob)[0]],
                                 radius=r * SS, fill=fill, outline=INK if outline else None,
                                 width=W * SS if outline else 0)

    def poly(self, pts, fill, bob=0):
        self.d.polygon(self._p(pts, bob), fill=fill, outline=INK, width=W * SS)


def new_sheet():
    return Image.new("RGBA", (FW * COLS * SS, FH * ROWS * SS), (0, 0, 0, 0))


def save(img, name):
    img = img.resize((FW * COLS, FH * ROWS), Image.LANCZOS)
    img.save(OUT / name)


def each_frame(fn):
    img = new_sheet()
    for row in range(ROWS):
        for col in range(COLS):
            swing, bob = CYCLE[col]
            fn(Frame(img, col, row), row, swing, bob)
    return img


# ---- layers -------------------------------------------------------------

def body(f, row, swing, bob):
    # arms (skin) behind/at the sides of the torso, swinging opposite to legs
    if row == SIDE:
        ax = 24 - swing * 5
        f.rect((ax - 3, 38, ax + 3, 52), LIGHT, bob, r=3)
        f.ellipse((ax - 3, 49, ax + 3, 55), LIGHT, bob)
    else:
        for side, s in ((-1, swing), (1, -swing)):
            x = 24 + side * 12
            f.rect((x - 3, 37 + s, x + 3, 51 + s), LIGHT, bob, r=3)
            f.ellipse((x - 3, 48 + s, x + 3, 54 + s), LIGHT, bob)
    # neck + head
    f.rect((21, 31, 27, 37), SHADE, bob, r=1)
    cx, cy = HEAD_C
    if row == SIDE:
        f.ellipse((cx - HEAD_R + 1, cy - HEAD_R, cx + HEAD_R + 1, cy + HEAD_R), LIGHT, bob)
        f.ellipse((cx + HEAD_R - 2, cy - 1, cx + HEAD_R + 2, cy + 4), LIGHT, bob)  # nose
    else:
        f.ellipse((cx - HEAD_R, cy - HEAD_R, cx + HEAD_R, cy + HEAD_R), LIGHT, bob)
        f.ellipse((cx - HEAD_R - 2, cy - 1, cx - HEAD_R + 3, cy + 5), LIGHT, bob)  # ears
        f.ellipse((cx + HEAD_R - 3, cy - 1, cx + HEAD_R + 2, cy + 5), LIGHT, bob)


def legs_positions(row, swing):
    if row == SIDE:
        return [(24 + swing * 5, 0), (24 - swing * 5, 0)]
    return [(19, swing * 2), (29, -swing * 2)]


def pants(f, row, swing, bob):
    f.rect((15, 47, 33, 55), LIGHT, bob, r=2)  # hips
    for x, lift in legs_positions(row, swing):
        f.rect((x - 4, 50, x + 4, 66 - max(lift, 0)), LIGHT, bob if lift == 0 else 0, r=2)


def shoes(f, row, swing, bob):
    for x, lift in legs_positions(row, swing):
        y = 70 - max(lift, 0)
        if row == SIDE:
            f.ellipse((x - 4, y - 6, x + 7, y), LIGHT, 0)
        else:
            f.ellipse((x - 5, y - 6, x + 5, y), LIGHT, 0)


def shirt(f, row, swing, bob):
    f.rect((14, 35, 34, 52), LIGHT, bob, r=5)
    f.rect((15, 47, 33, 52), SHADE, bob, r=2, outline=False)
    if row == SIDE:
        ax = 24 - swing * 5
        f.rect((ax - 4, 36, ax + 4, 44), LIGHT, bob, r=3)
    else:
        for side, s in ((-1, swing), (1, -swing)):
            x = 24 + side * 12
            f.rect((x - 4, 36 + s, x + 4, 44 + s), LIGHT, bob, r=3)
    if row == FRONT:
        f.rect((26, 39, 31, 43), SHADE, bob, r=1)  # name patch


def face(f, row, swing, bob):
    cx, cy = HEAD_C
    if row == FRONT:
        f.ellipse((cx - 6, cy, cx - 3, cy + 4), INK, bob, outline=False)
        f.ellipse((cx + 3, cy, cx + 6, cy + 4), INK, bob, outline=False)
        f.rect((cx - 3, cy + 7, cx + 3, cy + 8), INK, bob, r=1, outline=False)
    elif row == SIDE:
        f.ellipse((cx + 6, cy, cx + 9, cy + 4), INK, bob, outline=False)


def hair_short(f, row, swing, bob):
    cx, cy = HEAD_C
    if row == BACK:
        f.ellipse((cx - HEAD_R - 1, cy - HEAD_R - 1, cx + HEAD_R + 1, cy + HEAD_R - 2), LIGHT, bob)
    elif row == SIDE:
        f.poly([(cx - 12, cy + 6), (cx - 13, cy - 6), (cx - 4, cy - 14), (cx + 8, cy - 13),
                (cx + 14, cy - 5), (cx + 4, cy - 6), (cx - 2, cy + 2)], LIGHT, bob)
    else:
        f.poly([(cx - 14, cy + 2), (cx - 12, cy - 10), (cx, cy - 15), (cx + 12, cy - 10),
                (cx + 14, cy + 2), (cx + 9, cy - 4), (cx - 2, cy - 6), (cx - 9, cy - 3)], LIGHT, bob)


def hair_long(f, row, swing, bob):
    cx, cy = HEAD_C
    if row == BACK:
        f.rect((cx - HEAD_R - 2, cy - HEAD_R - 1, cx + HEAD_R + 2, cy + 16), LIGHT, bob, r=10)
    elif row == SIDE:
        f.poly([(cx - 14, cy + 15), (cx - 14, cy - 6), (cx - 4, cy - 15), (cx + 9, cy - 13),
                (cx + 14, cy - 4), (cx + 4, cy - 6), (cx - 3, cy + 1), (cx - 4, cy + 15)], LIGHT, bob)
    else:
        f.poly([(cx - 15, cy + 15), (cx - 14, cy - 8), (cx, cy - 15), (cx + 14, cy - 8),
                (cx + 15, cy + 15), (cx + 10, cy + 15), (cx + 10, cy - 4), (cx, cy - 8),
                (cx - 10, cy - 4), (cx - 10, cy + 15)], LIGHT, bob)


def hair_buzz(f, row, swing, bob):
    cx, cy = HEAD_C
    if row == BACK:
        f.ellipse((cx - HEAD_R, cy - HEAD_R, cx + HEAD_R, cy + HEAD_R - 4), SHADE, bob)
    elif row == SIDE:
        f.poly([(cx - 12, cy + 2), (cx - 11, cy - 8), (cx, cy - 13), (cx + 10, cy - 10),
                (cx + 6, cy - 7), (cx - 4, cy - 6)], SHADE, bob)
    else:
        f.poly([(cx - 13, cy - 2), (cx - 10, cy - 10), (cx, cy - 13), (cx + 10, cy - 10),
                (cx + 13, cy - 2), (cx + 8, cy - 7), (cx - 8, cy - 7)], SHADE, bob)


def hat_cap(f, row, swing, bob):
    cx, cy = HEAD_C
    top = cy - HEAD_R - 3
    if row == SIDE:
        f.poly([(cx - 13, cy - 3), (cx - 11, top + 5), (cx, top), (cx + 10, top + 4),
                (cx + 13, cy - 4)], LIGHT, bob)
        f.rect((cx + 8, cy - 6, cx + 20, cy - 3), SHADE, bob, r=2)
    elif row == BACK:
        f.poly([(cx - 14, cy - 2), (cx - 12, top + 5), (cx, top), (cx + 12, top + 5),
                (cx + 14, cy - 2)], LIGHT, bob)
        f.rect((cx - 4, cy - 5, cx + 4, cy - 2), SHADE, bob, r=1)
    else:
        f.poly([(cx - 14, cy - 3), (cx - 12, top + 5), (cx, top), (cx + 12, top + 5),
                (cx + 14, cy - 3)], LIGHT, bob)
        f.rect((cx - 13, cy - 5, cx + 13, cy - 1), SHADE, bob, r=2)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    save(each_frame(body), "body_0.png")
    save(each_frame(pants), "pants_0.png")
    save(each_frame(shoes), "shoes_0.png")
    save(each_frame(shirt), "shirt_0.png")
    save(each_frame(face), "face_0.png")
    save(each_frame(hair_short), "hair_0.png")
    save(each_frame(hair_long), "hair_1.png")
    save(each_frame(hair_buzz), "hair_2.png")
    save(each_frame(hat_cap), "hat_1.png")
    # A combined preview with a default look, for checking the art quickly.
    preview = Image.new("RGBA", (FW * COLS, FH * ROWS), (90, 90, 90, 255))
    tints = [("body_0.png", (198, 134, 66)), ("shoes_0.png", (90, 61, 43)),
             ("pants_0.png", (52, 56, 63)), ("shirt_0.png", (61, 111, 180)),
             ("face_0.png", (255, 255, 255)), ("hair_0.png", (59, 42, 30)),
             ("hat_1.png", (192, 57, 43))]
    for name, rgb in tints:
        layer = Image.open(OUT / name).convert("RGBA")
        px = layer.load()
        for y in range(layer.height):
            for x in range(layer.width):
                r, g, b, a = px[x, y]
                px[x, y] = (r * rgb[0] // 255, g * rgb[1] // 255, b * rgb[2] // 255, a)
        preview.alpha_composite(layer)
    preview = preview.resize((preview.width * 3, preview.height * 3), Image.NEAREST)
    preview.save(OUT.parent / "placeholder_preview.png")


if __name__ == "__main__":
    main()

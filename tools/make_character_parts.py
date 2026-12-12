"""Generates every character part sheet plus assets/characters/parts/catalog.json.

    python tools/make_character_parts.py            build everything
    python tools/make_character_parts.py preview    build, then write a preview of sample characters

Layout and colors are explained in tools/charart/core.py. The game reads catalog.json to
know which parts exist, so adding a part here is all it takes to show it in the creator.
"""
import json
import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from charart.core import FW, FH, COLS, ROWS, render_item          # noqa: E402
from charart import face, hair, clothes, hats                        # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "characters" / "parts"

NONE = lambda c, p: None   # noqa: E731

# category -> list of (id, display name, draw function). The first entry is the default.
CATALOG = {
    "body": [("base", "Body", face.body_base)],
    "head": [(k, k.title(), face.make_head(k)) for k in face.HEAD_SHAPES],
    "eyes": [(k, n, face.make_eyes(k)) for k, n in [
        ("round", "Round"), ("big", "Big"), ("almond", "Almond"), ("lashes", "Lashes"), ("sleepy", "Sleepy"),
        ("narrow", "Narrow"), ("determined", "Focused"), ("tired", "Tired"), ("wide", "Wide"),
        ("starry", "Sparkle"), ("dots", "Dots"), ("happy", "Happy")]],
    "brows": [(k, k.title(), face.make_brows(k)) for k in
              ["normal", "thick", "thin", "arched", "angry", "worried", "straight", "short", "bushy", "unibrow"]],
    "nose": [(k, k.title(), face.make_nose(k)) for k in
             ["button", "small", "round", "wide", "long", "pointy", "hooked", "line"]],
    "mouth": [(k, n, face.make_mouth(k)) for k, n in [
        ("smile", "Smile"), ("grin", "Grin"), ("open", "Laugh"), ("smirk", "Smirk"), ("neutral", "Neutral"),
        ("serious", "Serious"), ("lips", "Lips"), ("gap", "Gap Tooth"), ("o", "Oh"), ("frown", "Frown")]],
    "marks": [("none", "None", NONE)] + [(k, n, face.make_marks(k)) for k, n in [
        ("freckles", "Freckles"), ("blush", "Blush"), ("grease", "Grease"), ("cheek_scar", "Cheek Scar"),
        ("eye_scar", "Eye Scar"), ("forehead_scar", "Brow Scar"), ("bandage", "Bandage"), ("mole", "Mole"),
        ("beauty_mark", "Beauty Mark")]],
    "facial_hair": [("none", "None", NONE)] + [(k, n, face.make_facial_hair(k)) for k, n in [
        ("stubble", "Stubble"), ("mustache", "Mustache"), ("handlebar", "Handlebar"), ("goatee", "Goatee"),
        ("soul", "Soul Patch"), ("chinstrap", "Chinstrap"), ("full", "Full Beard"), ("long", "Long Beard"),
        ("sideburns", "Sideburns")]],
    "hair": hair.STYLES,
    "hat": [("none", "None", NONE)] + hats.STYLES,
    "glasses": [("none", "None", NONE)] + [(k, n, face.make_glasses(k)) for k, n in [
        ("round", "Round"), ("square", "Square"), ("thin", "Thin"), ("sunglasses", "Sunglasses"),
        ("aviators", "Aviators"), ("shades", "Shades"), ("safety", "Safety")]],
    "earrings": [("none", "None", NONE)] + [(k, k.title(), face.make_earrings(k)) for k in
                                           ["studs", "hoops", "dangles", "double"]],
    "top": clothes.TOPS,
    "bottom": clothes.BOTTOMS,
    "shoes": clothes.SHOES,
    "gloves": [("none", "None", NONE)] + clothes.GLOVES,
}


def build(only=None):
    catalog = {"frame": [FW, FH], "columns": COLS, "rows": ROWS, "categories": {}}
    for cat, items in CATALOG.items():
        entries = []
        folder = OUT / cat
        folder.mkdir(parents=True, exist_ok=True)
        for item_id, name, fn in items:
            files = []
            if only is None or cat in only:
                sheets = render_item(fn)
                for suffix, img in sheets.items():
                    img.save(folder / f"{item_id}{suffix}.png", optimize=True)
                    files.append(suffix)
            else:
                files = sorted({f.stem[len(item_id):] for f in folder.glob(f"{item_id}*.png")
                                if f.stem == item_id or f.stem[len(item_id)] == "_"})
            entries.append({"id": item_id, "name": name, "sheets": sorted(files)})
        catalog["categories"][cat] = entries
        print(f"{cat}: {len(entries)}")
    (OUT / "catalog.json").write_text(json.dumps(catalog, indent=1), encoding="utf-8")
    return catalog


# ---- preview (mirrors the game's layer order and tinting) -------------------
SLOTS = [  # slot, category, part, main color key, accent color key
    ("hair_back", "hair", "back", "hair", "hair2"),
    ("body", "body", "", "skin", ""),
    ("head", "head", "", "skin", ""),
    ("marks", "marks", "", "", ""),
    ("eyes", "eyes", "", "eye", ""),
    ("brows", "brows", "", "brows", ""),
    ("nose", "nose", "", "skin", ""),
    ("mouth", "mouth", "", "lip", ""),
    ("shoes", "shoes", "", "shoes", "shoes2"),
    ("bottom", "bottom", "", "bottom", "bottom2"),
    ("top", "top", "", "top", "top2"),
    ("arms", "body", "arms", "skin", ""),
    ("sleeves", "top", "sl", "top", "top2"),
    ("gloves", "gloves", "", "gloves", ""),
    ("facial_hair", "facial_hair", "", "facial_hair", ""),
    ("earrings", "earrings", "", "jewelry", ""),
    ("glasses", "glasses", "", "glasses", ""),
    ("hair_front", "hair", "", "hair", "hair2"),
    ("hat", "hat", "", "hat", "hat2"),
]


def tint(img, rgb):
    r, g, b, a = img.split()
    r = r.point(lambda v: v * rgb[0] // 255)
    g = g.point(lambda v: v * rgb[1] // 255)
    b = b.point(lambda v: v * rgb[2] // 255)
    return Image.merge("RGBA", (r, g, b, a))


def compose(look, colors):
    out = Image.new("RGBA", (FW * COLS, FH * ROWS), (0, 0, 0, 0))
    for slot, cat, part, ck, ak in SLOTS:
        item = look.get(cat, "base" if cat == "body" else None)
        if not item or item == "none":
            continue
        base = f"{item}" + (f"_{part}" if part else "")
        for suf, key in (("_b", None), ("", ck), ("_a", ak), ("_f", None)):
            f = OUT / cat / f"{base}{suf}.png"
            if f.exists():
                img = Image.open(f).convert("RGBA")
                if key:
                    img = tint(img, colors[key])
                out.alpha_composite(img)
    return out


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def preview(catalog, n=8, seed=4):
    random.seed(seed)
    cats = catalog["categories"]
    sheet = Image.new("RGBA", (FW * 3 * n // 2, FH * 2 * 2), (70, 74, 80, 255))
    skins = ["ffdbac", "f1c27d", "e0ac69", "c68642", "a0683a", "8d5524", "6b3e1f", "4a2912"]
    hairs = ["111111", "3b2a1e", "6b4423", "a0522d", "d4a752", "e8d5a3", "9e9e9e", "b03a2e", "3a6bd4", "d43a8c"]
    for i in range(n):
        look = {c: random.choice(cats[c])["id"] for c in cats}
        look["body"] = "base"
        for c in ("hat", "glasses", "gloves", "marks", "earrings"):
            if random.random() < 0.5:
                look[c] = "none"
        hc = hexc(random.choice(hairs))
        colors = {"skin": hexc(random.choice(skins)), "hair": hc, "hair2": hc, "brows": hc, "facial_hair": hc,
                  "eye": hexc(random.choice(["5a3d2b", "3a7bd5", "2e8b57", "8b5a2b", "6a6a6a"])),
                  "lip": hexc("c97a7a")}
        for k in ("top", "top2", "bottom", "bottom2", "shoes", "shoes2", "gloves", "hat", "hat2", "glasses", "jewelry"):
            colors[k] = tuple(random.randint(30, 240) for _ in range(3))
        full = compose(look, colors)
        x = (i % (n // 2)) * FW * 3
        y = (i // (n // 2)) * FH * 2
        for k, (col, row) in enumerate(((0, 0), (0, 2), (0, 1))):
            fr = full.crop((col * FW, row * FH, col * FW + FW, row * FH + FH))
            sheet.alpha_composite(fr, (x + k * FW, y))
        walk = full.crop((FW, 0, FW * 5, FH))
        sheet.alpha_composite(walk.resize((FW * 2, FH // 2)), (x, y + FH))
    sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
    path = ROOT / "assets" / "characters" / "parts_preview.png"
    sheet.save(path)
    print("preview:", path)


if __name__ == "__main__":
    args = sys.argv[1:]
    only = None
    if args and args[0] == "only":
        only = set(args[1:])
    cat = build(only)
    if "preview" in args or only is not None:
        preview(cat)

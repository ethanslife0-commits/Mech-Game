"""Cuts wall overlays out of a map image and rebuilds the floor hidden behind them.

Some walls hide what's behind them: the front wall (its face points at the camera) and the
short wall stub under the office side door. Characters behind those walls must draw UNDER
them, so each one gets its own sprite (a WallOccluder in the game) that draws over them and
fades when the player is behind it. Doorway openings are cut out so you can see through them.

Because the wall becomes its own sprite, the map underneath gets the floor rebuilt where the
wall was: a band of rows from just above the wall is repeated downward, and slanted side
walls are continued along their slant so they stay straight lines.

Each overlay lists:
  crop        the wall's box on the map (left, top, right, bottom)
  base_y      the wall's bottom edge; the WallOccluder node goes at (crop left, base_y)
              with offset (0, crop top - base_y)
  keep        if given, only these boxes are part of the overlay
  cut         boxes removed from the overlay (doorway openings, or parts another overlay owns)
  floor_band  rows (top, bottom) above the wall to repeat as floor
  slopes      (x from, x to, lean) for slanted side walls, so they continue along their slant
If you change numbers here, update the matching WallOccluder in the level scene.

Run: python tools/make_wall_overlays.py   (needs Pillow)
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MAPS = ROOT / "assets" / "maps"

# Bay door frames (blue) and the office door frame. Pixels inside these boxes that aren't
# doorway openings belong to the "frame" overlays; everything else is plain wall.
BAY1_FRAME = (255, 524, 420, 656)
BAY2_FRAME = (497, 524, 661, 656)
OFFICE_DOOR_FRAME = (757, 556, 820, 656)
BAY1_OPENING = (275, 556, 401, 656)
BAY2_OPENING = (515, 556, 641, 656)
OFFICE_DOOR_OPENING = (770, 568, 809, 656)
FRONT_BAND = (464, 524)
# How much each side wall leans (pixels sideways per pixel down), measured from the art:
# the building's left wall, the office's left wall, the office's right wall.
FRONT_SLOPES = [(130, 270, -0.157), (655, 730, 0.067), (820, 900, 0.16)]

MAPS_TO_BUILD = [
    {
        "map": "reggies_shop_base.png",          # the original art, never changed
        "floor_out": "reggies_shop_floor.png",   # what the game draws as the map
        "overlays": [
            {   # garage front wall, without the bay frames
                "out": "reggies_shop_garage_front_wall.png",
                "crop": (140, 524, 686, 656), "base_y": 652,
                "cut": [BAY1_FRAME, BAY2_FRAME],
                "floor_band": FRONT_BAND, "slopes": FRONT_SLOPES,
            },
            {   # the two blue bay door frames
                "out": "reggies_shop_bay_frames.png",
                "crop": (255, 524, 661, 656), "base_y": 652,
                "keep": [BAY1_FRAME, BAY2_FRAME],
                "cut": [BAY1_OPENING, BAY2_OPENING],
                "floor_band": FRONT_BAND, "slopes": FRONT_SLOPES,
            },
            {   # office front wall, without its door frame
                "out": "reggies_shop_office_front_wall.png",
                "crop": (686, 524, 895, 656), "base_y": 652,
                "cut": [OFFICE_DOOR_FRAME],
                "floor_band": FRONT_BAND, "slopes": FRONT_SLOPES,
            },
            {   # office front door frame
                "out": "reggies_shop_office_door_frame.png",
                "crop": OFFICE_DOOR_FRAME, "base_y": 652,
                "cut": [OFFICE_DOOR_OPENING],
                "floor_band": FRONT_BAND, "slopes": FRONT_SLOPES,
            },
            {   # short wall under the side door between the garage and the office
                "out": "reggies_shop_office_door_stub.png",
                "crop": (684, 459, 715, 536), "base_y": 536,
                "floor_band": (436, 459), "slopes": FRONT_SLOPES,   # the open doorway above it
            },
        ],
    },
]


def build_overlay(src, floor_map, o):
    left, top, right, bottom = o["crop"]
    img = src.crop(o["crop"])
    keep = o.get("keep")
    mask = Image.new("L", img.size, 0 if keep else 255)
    d = ImageDraw.Draw(mask)
    for x0, y0, x1, y1 in keep or []:
        d.rectangle([x0 - left, y0 - top, x1 - left - 1, y1 - top - 1], fill=255)
    for x0, y0, x1, y1 in o.get("cut", []):
        d.rectangle([x0 - left, y0 - top, x1 - left - 1, y1 - top - 1], fill=0)
    img.putalpha(mask)
    img.save(MAPS / o["out"])

    b0, b1 = o["floor_band"]
    blend = 10                       # rows cross-faded where the pattern repeats (no seam)
    cycle = (b1 - b0) - blend
    slopes = o.get("slopes", [])
    spx = src.load()
    fill = Image.new("RGBA", img.size)
    fpx = fill.load()

    def sample(x, y, src_y):
        # Walls are slanted lines: follow the slant instead of repeating straight down.
        slope = next((k for x0, x1, k in slopes if x0 <= x < x1), 0.0)
        sx = min(max(int(round(x - slope * (y - src_y))), 0), src.width - 1)
        return spx[sx, src_y]

    for yl in range(fill.height):
        y = top + yl
        t = (y - b1) % cycle
        for xl in range(fill.width):
            x = left + xl
            a = sample(x, y, b0 + t)
            if t < blend:
                b = sample(x, y, b0 + t + cycle)
                w = t / blend
                a = tuple(int(a[i] * w + b[i] * (1 - w)) for i in range(4))
            fpx[xl, yl] = a
    floor_map.paste(fill, (left, top), mask)   # only where the wall is, not in doorways
    print("wrote", o["out"], img.size, "-> WallOccluder position", (left, o["base_y"]),
          "offset", (0, top - o["base_y"]))


def main():
    for m in MAPS_TO_BUILD:
        src = Image.open(MAPS / m["map"]).convert("RGBA")
        floor_map = src.copy()
        for o in m["overlays"]:
            build_overlay(src, floor_map, o)
        floor_map.save(MAPS / m["floor_out"])
        print("wrote", m["floor_out"])


if __name__ == "__main__":
    main()

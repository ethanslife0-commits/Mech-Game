class_name CharacterCatalog
extends RefCounted
## Everything the character creator can offer: which parts exist (read from
## assets/characters/parts/catalog.json, made by tools/make_character_parts.py), the color
## choices, and the drawing order. Pure data: the rig, the creator and NPCs all read it.

const PARTS_DIR := "res://assets/characters/parts/"

## Drawing order, bottom to top: [slot, category, sheet part, main color key, second color key]
const SLOTS := [
	["hair_back", "hair", "back", "hair", "hair2"],
	["body", "body", "", "skin", ""],
	["head", "head", "", "skin", ""],
	["marks", "marks", "", "", ""],
	["eyes", "eyes", "", "eye", ""],
	["brows", "brows", "", "hair", ""],
	["nose", "nose", "", "skin", ""],
	["mouth", "mouth", "", "lip", ""],
	["shoes", "shoes", "", "shoes", "shoes2"],
	["bottom", "bottom", "", "bottom", "bottom2"],
	["top", "top", "", "top", "top2"],
	["arms", "body", "arms", "skin", ""],
	["sleeves", "top", "sl", "top", "top2"],
	["gloves", "gloves", "", "gloves", ""],
	["facial_hair", "facial_hair", "", "facial_hair", ""],
	["earrings", "earrings", "", "jewelry", ""],
	["glasses", "glasses", "", "glasses", ""],
	["hair_front", "hair", "", "hair", "hair2"],
	["hat", "hat", "", "hat", "hat2"],
]

## Each sheet of a part, drawn in this order: fixed colors under, main tint, second tint, fixed on top.
const SHEET_SUFFIXES := ["_b", "", "_a", "_f"]

const DEFAULT_PARTS := {
	"body": "base", "head": "round", "eyes": "round", "brows": "normal", "nose": "button",
	"mouth": "smile", "marks": "none", "facial_hair": "none", "hair": "short", "hat": "none",
	"glasses": "none", "earrings": "none", "top": "workshirt", "bottom": "jeans",
	"shoes": "sneakers", "gloves": "none",
}

# ---- colors ---------------------------------------------------------------
const SKIN := ["ffe0c4", "ffd5b0", "f6c99f", "eebd8a", "e0ac69", "d29a5c", "c68642", "b07338",
	"a0683a", "8d5524", "7a4a26", "6b3e1f", "593218", "4a2912"]
const HAIR := ["111111", "2b1d14", "3b2a1e", "5a3a22", "6b4423", "8a5a32", "a0522d", "b8733a",
	"d4a752", "e8d5a3", "f4ecd0", "9e9e9e", "d8d8d8", "b03a2e", "e0603a", "f0a030",
	"3a6bd4", "2f9e8f", "6bbf3a", "8a4fd4", "d43a8c", "f07ab0", "55e0f0", "ffffff"]
const EYES := ["5a3d2b", "3b2a1e", "8b5a2b", "a07a3a", "3a7bd5", "6aa8e8", "2e8b57", "6a9a4a",
	"6a6a6a", "8a9aa8", "7a3ac0", "c03a3a"]
const LIPS := ["c98a7a", "c97a7a", "b06060", "a05050", "8a4a40", "6e3a30", "e07a8a", "d04060",
	"a02040", "8a4a8a", "604040", "e0a090"]
const CLOTH := ["f4f1ea", "c8c8c8", "8a8a8a", "4a4a4e", "222226", "7a1f1f", "c0392b", "e8603a",
	"f39c12", "f1c40f", "e8d5a3", "a0783c", "6b4423", "3d5a2a", "27ae60", "2f9e8f",
	"1abc9c", "3d6fb4", "2c3e70", "1b2a4a", "6aa8e8", "8e44ad", "d43a8c", "f07ab0",
	"34383f", "55606e", "5a3d2b", "b8a080", "7d9a5a", "e0603a"]
const METALS := ["f1c40f", "d4a752", "e8e8e8", "a8a8b0", "c07a50", "222226", "d43a8c", "3a7bd5"]

## color key -> [label, palette, default]
const COLORS := {
	"skin": ["Skin", SKIN, "e0ac69"],
	"eye": ["Eyes", EYES, "5a3d2b"],
	"lip": ["Lips", LIPS, "c98a7a"],
	"hair": ["Hair", HAIR, "3b2a1e"],
	"hair2": ["Hair Tips", HAIR, "b03a2e"],
	"facial_hair": ["Beard", HAIR, "3b2a1e"],
	"top": ["Main", CLOTH, "3d6fb4"],
	"top2": ["Second", CLOTH, "f4f1ea"],
	"bottom": ["Main", CLOTH, "2c3e70"],
	"bottom2": ["Second", CLOTH, "a0783c"],
	"shoes": ["Main", CLOTH, "c0392b"],
	"shoes2": ["Second", CLOTH, "f4f1ea"],
	"gloves": ["Gloves", CLOTH, "f39c12"],
	"hat": ["Main", CLOTH, "c0392b"],
	"hat2": ["Second", CLOTH, "f4f1ea"],
	"glasses": ["Frames", CLOTH, "222226"],
	"jewelry": ["Metal", METALS, "f1c40f"],
}

## The creator's tabs: [section, [[category or "", title, [color keys]], ...]]
const CREATOR_TABS := [
	["Body", [["head", "Head Shape", ["skin"]], ["marks", "Marks", []]]],
	["Face", [["eyes", "Eyes", ["eye"]], ["brows", "Brows", ["hair"]], ["nose", "Nose", ["skin"]],
		["mouth", "Mouth", ["lip"]], ["facial_hair", "Facial Hair", ["facial_hair"]]]],
	["Hair", [["hair", "Hairstyle", ["hair"]]]],
	["Clothes", [["top", "Tops", ["top", "top2"]], ["bottom", "Bottoms", ["bottom", "bottom2"]],
		["shoes", "Shoes", ["shoes", "shoes2"]]]],
	["Extras", [["hat", "Hats", ["hat", "hat2"]], ["glasses", "Glasses", ["glasses"]],
		["earrings", "Earrings", ["jewelry"]], ["gloves", "Gloves", ["gloves"]]]],
]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PARTS_DIR + "catalog.json", FileAccess.READ)
		if f == null:
			push_error("Character catalog missing: run tools/make_character_parts.py")
			return {}
		_data = JSON.parse_string(f.get_as_text())
	return _data


static func frame_size() -> Vector2i:
	var fr: Array = data().get("frame", [96, 160])
	return Vector2i(int(fr[0]), int(fr[1]))


static func items(category: String) -> Array:
	return data().get("categories", {}).get(category, [])


static func find_item(category: String, id: String) -> Dictionary:
	for it in items(category):
		if it["id"] == id:
			return it
	return {}


static func default_item(category: String) -> String:
	return DEFAULT_PARTS.get(category, "none")


static func default_color(key: String) -> Color:
	return Color(COLORS[key][2]) if COLORS.has(key) else Color.WHITE


static func palette(key: String) -> Array:
	return COLORS[key][1] if COLORS.has(key) else []


## Path of one sheet, or "" if this part doesn't have it.
static func sheet_path(category: String, id: String, part: String, suffix: String) -> String:
	var it := find_item(category, id)
	if it.is_empty():
		return ""
	var name := ("_" + part if part != "" else "") + suffix
	if not (name in it["sheets"]):
		return ""
	return PARTS_DIR + category + "/" + id + name + ".png"

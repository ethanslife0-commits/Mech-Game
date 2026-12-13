class_name CrowdPeople
extends RefCounted
## Random people for the Lucky's crowd: night-shift mechanics, street racers and tow drivers.
## Each type wears its own kind of clothes so you can tell them apart at a glance.

const TYPES := {
	"mechanic": {
		"role": "Night-Shift Mechanic",
		"top": ["coveralls", "workshirt"], "bottom": ["work", "cargo"],
		"hat": ["none", "none", "cap", "backwards", "beanie"], "glasses": ["none"],
		"gloves": ["none", "mechanic", "work"], "marks": ["grease", "none", "none"],
		"cloth": ["3d6fb4", "55606e", "2f9e8f", "34383f", "c0392b", "2c3e70"],
	},
	"racer": {
		"role": "Street Racer",
		"top": ["leather", "jacket", "hoodie", "raglan"], "bottom": ["jeans", "joggers", "ripped"],
		"hat": ["none", "none", "backwards", "beanie"], "glasses": ["none", "shades", "sunglasses"],
		"gloves": ["none", "fingerless"], "marks": ["none"],
		"cloth": ["222226", "7a1f1f", "8e44ad", "d43a8c", "1abc9c", "f1c40f", "e8603a"],
	},
	"tow": {
		"role": "Tow Driver",
		"top": ["workshirt", "flannel", "puffer", "vest"], "bottom": ["jeans", "work", "cargo"],
		"hat": ["trucker", "cap", "beanie"], "glasses": ["none", "none", "aviators"],
		"gloves": ["none", "work"], "marks": ["none"],
		"cloth": ["f39c12", "f1c40f", "e8603a", "3d5a2a", "a0783c", "55606e"],
	},
}
const NAMES := ["Marisol", "Tank", "Deshawn", "Lu", "Benny", "Kat", "Ozzie", "Priya", "Hector",
	"June", "Rook", "Tasha", "Manny", "Vic", "Dee", "Sully", "Nico", "Bree", "Gus", "Ines"]
## Real hair colors for most people; a few racers dye theirs.
const NATURAL_HAIR := ["111111", "2b1d14", "3b2a1e", "5a3a22", "6b4423", "8a5a32", "d4a752",
	"9e9e9e", "d8d8d8"]


static func role_of(kind: String) -> String:
	return String(TYPES.get(kind, {}).get("role", "Regular"))


## A random look for this kind of person.
static func look(kind: String, rng: RandomNumberGenerator) -> CharacterAppearance:
	var t: Dictionary = TYPES[kind]
	var a := CharacterAppearance.random()
	for cat in ["top", "bottom", "hat", "glasses", "gloves", "marks"]:
		var list: Array = t[cat]
		a.parts[cat] = list[rng.randi_range(0, list.size() - 1)]
	a.parts["earrings"] = "none" if rng.randf() < 0.7 else a.parts.get("earrings", "none")
	var cloth: Array = t.cloth
	a.colors["top"] = Color(cloth[rng.randi_range(0, cloth.size() - 1)])
	a.colors["top2"] = Color(CharacterCatalog.CLOTH[rng.randi_range(0, CharacterCatalog.CLOTH.size() - 1)])
	a.colors["bottom"] = Color(["2c3e70", "222226", "34383f", "55606e", "4a4a4e"][rng.randi_range(0, 4)])
	a.colors["hat"] = Color(cloth[rng.randi_range(0, cloth.size() - 1)])
	if kind != "racer" or rng.randf() < 0.6:
		a.colors["hair"] = Color(NATURAL_HAIR[rng.randi_range(0, NATURAL_HAIR.size() - 1)])
		a.colors["hair2"] = a.colors["hair"]
	a.colors["facial_hair"] = a.colors["hair"]
	return a

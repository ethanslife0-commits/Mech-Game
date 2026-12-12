class_name Cast
extends RefCounted
## The story's characters: display names and looks. "player" is whoever the player made.
## Looks use the same parts as the character creator, so new art shows up here too.

const PEOPLE := {
	"reggie": {
		"name": "Reggie",
		"parts": {"head": "square", "eyes": "tired", "brows": "bushy", "nose": "wide", "mouth": "smile",
			"facial_hair": "mustache", "hair": "receding", "glasses": "round", "top": "sweater",
			"bottom": "slacks", "shoes": "dress"},
		"colors": {"skin": "8d5524", "hair": "d8d8d8", "facial_hair": "d8d8d8", "top": "a0783c",
			"top2": "f4f1ea", "bottom": "55606e", "shoes": "5a3d2b", "glasses": "8a8a8a"},
	},
	"reggie_young": {
		"name": "Reggie",
		"parts": {"head": "square", "eyes": "determined", "brows": "bushy", "nose": "wide", "mouth": "grin",
			"facial_hair": "mustache", "hair": "short", "top": "workshirt", "bottom": "work", "shoes": "boots"},
		"colors": {"skin": "8d5524", "hair": "6b6b6b", "facial_hair": "4a4a4e", "top": "3d6fb4",
			"top2": "f4f1ea", "bottom": "34383f", "bottom2": "a0783c", "shoes": "6b4423"},
	},
	"kid": {
		"name": "Young You",
		"parts": {"head": "round", "eyes": "big", "brows": "short", "nose": "button", "mouth": "grin",
			"hair": "messy", "hat": "backwards", "top": "tee", "bottom": "shorts", "shoes": "sneakers"},
		"colors": {"skin": "c68642", "hair": "2b1d14", "hat": "c0392b", "hat2": "f4f1ea", "top": "f1c40f",
			"bottom": "3d6fb4", "shoes": "f4f1ea", "shoes2": "c0392b"},
	},
	"rob": {
		"name": "Rob",
		"parts": {"head": "round", "eyes": "determined", "brows": "thick", "nose": "round", "mouth": "grin",
			"facial_hair": "goatee", "hair": "buzz", "glasses": "shades", "earrings": "studs",
			"top": "flannel", "bottom": "joggers", "shoes": "hightops"},
		"colors": {"skin": "a0683a", "hair": "111111", "facial_hair": "111111", "glasses": "f1c40f",
			"top": "e8603a", "top2": "1abc9c", "bottom": "222226", "bottom2": "f1c40f", "shoes": "f4f1ea",
			"shoes2": "d43a8c", "jewelry": "f1c40f"},
	},
	"customer_flashback": {
		"name": "Customer",
		"parts": {"head": "oval", "eyes": "round", "brows": "normal", "nose": "long", "mouth": "smile",
			"facial_hair": "full", "hair": "short", "hat": "flatcap", "top": "longsleeve", "bottom": "jeans",
			"shoes": "boots"},
		"colors": {"skin": "e0ac69", "hair": "6b4423", "facial_hair": "6b4423", "hat": "6b4423",
			"top": "3d5a2a", "bottom": "2c3e70", "shoes": "5a3d2b"},
	},
	"boss": {
		"name": "Boss",
		"parts": {"head": "long", "eyes": "narrow", "brows": "straight", "nose": "pointy", "mouth": "serious",
			"hair": "slick", "glasses": "thin", "top": "polo", "bottom": "slacks", "shoes": "dress"},
		"colors": {"skin": "ffd5b0", "hair": "5a3a22", "top": "1b2a4a", "top2": "6aa8e8", "bottom": "34383f",
			"shoes": "222226", "glasses": "4a4a4e"},
	},
	"owner1": {
		"name": "Shop Owner",
		"parts": {"head": "wide", "eyes": "sleepy", "brows": "thick", "nose": "round", "mouth": "neutral",
			"facial_hair": "full", "hair": "short", "hat": "trucker", "top": "coveralls", "bottom": "work",
			"shoes": "steel"},
		"colors": {"skin": "d29a5c", "hair": "3b2a1e", "facial_hair": "3b2a1e", "hat": "2f9e8f",
			"hat2": "f4f1ea", "top": "55606e", "bottom": "55606e", "shoes": "34383f"},
	},
	"owner2": {
		"name": "Shop Owner",
		"parts": {"head": "heart", "eyes": "lashes", "brows": "arched", "nose": "small", "mouth": "lips",
			"hair": "ponytail", "top": "polo", "bottom": "work", "shoes": "running", "earrings": "hoops"},
		"colors": {"skin": "6b3e1f", "hair": "111111", "top": "c0392b", "top2": "f4f1ea", "bottom": "222226",
			"shoes": "8a8a8a", "lip": "a05050"},
	},
	"owner3": {
		"name": "Shop Owner",
		"parts": {"head": "square", "eyes": "narrow", "brows": "angry", "nose": "hooked", "mouth": "frown",
			"facial_hair": "handlebar", "hair": "bald", "top": "apron", "bottom": "jeans", "shoes": "boots"},
		"colors": {"skin": "eebd8a", "facial_hair": "8a5a32", "top": "6b4423", "top2": "c8c8c8",
			"bottom": "2c3e70", "shoes": "5a3d2b"},
	},
}


## The look for a cast id ("player" = the player's own look).
static func look(id: String) -> CharacterAppearance:
	if id == "player":
		return GameState.player_appearance
	var p: Dictionary = PEOPLE.get(id, {})
	var a := CharacterAppearance.new()
	a.parts = p.get("parts", {}).duplicate()
	for k in p.get("colors", {}):
		a.colors[k] = Color(p["colors"][k])
	return a


## Footstep sound for a character: Reggie walks with a cane now.
static func step_sound(id: String) -> String:
	return "cane" if id == "reggie" else "step"


static func display_name(id: String) -> String:
	if id == "player":
		return GameState.player_name if GameState.player_name != "" else "You"
	return PEOPLE.get(id, {}).get("name", id.capitalize())


## Fills in [PLAYER] with the player's name.
static func fill(text: String) -> String:
	return text.replace("[PLAYER]", display_name("player"))

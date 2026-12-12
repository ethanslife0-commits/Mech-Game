class_name CharacterAppearance
extends Resource
## How a character looks: a part for each category and a color for each color key.
## Missing entries fall back to CharacterCatalog defaults, so old saves keep working when
## new categories are added. Used by the player (character creator) and NPCs.

@export var parts: Dictionary = {}    ## category -> item id
@export var colors: Dictionary = {}   ## color key -> Color


func get_part(category: String) -> String:
	return parts.get(category, CharacterCatalog.default_item(category))


func set_part(category: String, id: String) -> void:
	parts[category] = id
	emit_changed()


func get_color(key: String) -> Color:
	return colors.get(key, CharacterCatalog.default_color(key))


func set_color(key: String, c: Color) -> void:
	colors[key] = c
	emit_changed()


func copy() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.parts = parts.duplicate()
	a.colors = colors.duplicate()
	return a


func to_dict() -> Dictionary:
	var cols := {}
	for k in colors:
		cols[k] = (colors[k] as Color).to_html(false)
	return {"parts": parts.duplicate(), "colors": cols}


static func from_dict(d: Dictionary) -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.parts = d.get("parts", {}).duplicate()
	for k in d.get("colors", {}):
		a.colors[k] = Color(d["colors"][k])
	return a


## A random look, for NPCs and the creator's Randomize button.
static func random() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	for cat in CharacterCatalog.DEFAULT_PARTS:
		var list := CharacterCatalog.items(cat)
		if list.is_empty():
			continue
		var pick: Dictionary = list.pick_random()
		a.parts[cat] = pick["id"]
	# Extras and marks are rarer, so random people don't all look like costumes.
	for cat in ["hat", "glasses", "earrings", "gloves", "marks", "facial_hair"]:
		if randf() < 0.55:
			a.parts[cat] = "none"
	for key in CharacterCatalog.COLORS:
		a.colors[key] = Color(CharacterCatalog.palette(key).pick_random())
	a.colors["hair2"] = a.colors["hair"] if randf() < 0.8 else a.colors["hair2"]
	a.colors["facial_hair"] = a.colors["hair"]
	return a

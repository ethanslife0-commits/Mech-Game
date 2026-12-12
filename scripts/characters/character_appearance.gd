class_name CharacterAppearance
extends Resource
## How a character looks. Used by the player (set in the character creator) and by NPCs.
## Style numbers pick which sprite sheet a layer uses; colors tint that layer.

@export var skin_tone: Color = Color("c68642")
@export var hair_style: int = 0          ## 0 short, 1 long, 2 buzz
@export var hair_color: Color = Color("3b2a1e")
@export var shirt_color: Color = Color("3d6fb4")
@export var pants_color: Color = Color("34383f")
@export var shoe_color: Color = Color("5a3d2b")
@export var hat_style: int = 0           ## 0 none, 1 cap
@export var hat_color: Color = Color("c0392b")


## Options the character creator will offer. Add more here; the art sheets must exist too.
const SKIN_TONES: Array[Color] = [
	Color("ffdbac"), Color("f1c27d"), Color("e0ac69"), Color("c68642"),
	Color("a0683a"), Color("8d5524"), Color("6b3e1f"), Color("4a2912"),
]
const HAIR_COLORS: Array[Color] = [
	Color("111111"), Color("3b2a1e"), Color("6b4423"), Color("a0522d"),
	Color("d4a752"), Color("e8d5a3"), Color("9e9e9e"), Color("b03a2e"),
]
const HAIR_STYLE_COUNT := 3
const HAT_STYLE_COUNT := 2


## A random look, for NPCs and customers.
static func random() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.skin_tone = SKIN_TONES.pick_random()
	a.hair_style = randi() % HAIR_STYLE_COUNT
	a.hair_color = HAIR_COLORS.pick_random()
	a.shirt_color = Color.from_hsv(randf(), randf_range(0.3, 0.7), randf_range(0.5, 0.9))
	a.pants_color = Color.from_hsv(randf(), randf_range(0.1, 0.4), randf_range(0.2, 0.5))
	a.shoe_color = Color.from_hsv(randf(), 0.3, randf_range(0.2, 0.5))
	a.hat_style = randi() % HAT_STYLE_COUNT
	a.hat_color = Color.from_hsv(randf(), 0.6, 0.7)
	return a

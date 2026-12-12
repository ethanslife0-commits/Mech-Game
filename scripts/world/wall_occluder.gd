class_name WallOccluder
extends Sprite2D
## A wall piece cut out of the map (see tools/make_wall_overlays.py).
## It lives under the level's Y-sorted "Actors" node. Its position is the wall's bottom edge,
## so characters north of the wall draw behind it and characters south of it draw in front.
##
## Fading: pieces with the same fade_group (e.g. "garage": the garage wall and its bay frames)
## fade together when the player is behind and covered by ANY piece of that group. Other
## groups (another room's wall) stay solid.
##
## Setup: centered = false, position = (crop left, wall bottom y), offset = (0, crop top - wall bottom).

## Pieces with the same name fade together. Usually one group per room.
@export var fade_group: String = ""
## How see-through this piece gets while faded (0 = invisible, 1 = solid).
## Plain walls go almost all the way; door frames stay a bit more visible.
@export_range(0.0, 1.0) var faded_alpha: float = 0.12
## How fast it fades in and out (alpha per second).
@export var fade_speed: float = 6.0
## The player's body box, measured up from their feet (half width, height).
@export var body_half_width: float = 13.0
@export var body_height: float = 66.0

const GROUP_PREFIX := "wall_fade_"

var _image: Image


func _ready() -> void:
	centered = false
	if fade_group != "":
		add_to_group(GROUP_PREFIX + fade_group)
	if texture:
		_image = texture.get_image()
		if _image and _image.is_compressed():
			_image.decompress()


func _process(delta: float) -> void:
	var target := faded_alpha if _group_covers_player() else 1.0
	modulate.a = move_toward(modulate.a, target, fade_speed * delta)


func _group_covers_player() -> bool:
	if fade_group == "":
		return covers_player()
	for piece in get_tree().get_nodes_in_group(GROUP_PREFIX + fade_group):
		if (piece as WallOccluder).covers_player():
			return true
	return false


## True if the player is behind this piece and some of its solid pixels cover their body.
func covers_player() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or _image == null:
		return false
	var feet := player.global_position
	if feet.y >= global_position.y:
		return false   # in front of the wall
	var origin := global_position + offset
	for i in 5:
		for j in 7:
			var p := feet + Vector2(
				lerpf(-body_half_width, body_half_width, i / 4.0),
				-lerpf(0.0, body_height, j / 6.0))
			var local := Vector2i(p - origin)
			if local.x < 0 or local.y < 0 or local.x >= _image.get_width() or local.y >= _image.get_height():
				continue
			if _image.get_pixelv(local).a > 0.5:
				return true
	return false

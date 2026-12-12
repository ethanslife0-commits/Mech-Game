class_name GameCamera
extends Camera2D
## The one game camera. Follows a target (the player by default).
## Cutscenes use push_target()/pop_target() so control always comes back to the player.

@export var follow_path: NodePath
@export var bounds_sprite_path: NodePath   ## the map sprite; the camera stays inside it

var _targets: Array[Node2D] = []
## True while a cutscene drives the camera: it stops following.
var cinematic := false


func _ready() -> void:
	var t := get_node_or_null(follow_path) as Node2D
	if t:
		_targets.append(t)
		global_position = t.global_position
	var map := get_node_or_null(bounds_sprite_path) as Sprite2D
	if map and map.texture:
		var r := Rect2(map.global_position, map.texture.get_size())
		limit_left = int(r.position.x)
		limit_top = int(r.position.y)
		limit_right = int(r.end.x)
		limit_bottom = int(r.end.y)
	reset_smoothing()


func push_target(t: Node2D) -> void:
	_targets.append(t)


func pop_target() -> void:
	if _targets.size() > 1:
		_targets.pop_back()


func _process(_delta: float) -> void:
	if _targets.is_empty() or cinematic:
		return
	var t := _targets.back() as Node2D
	if is_instance_valid(t):
		# Aim at the character's chest instead of their feet.
		global_position = t.global_position + Vector2(0, -30)

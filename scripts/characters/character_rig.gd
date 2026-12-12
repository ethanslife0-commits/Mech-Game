class_name CharacterRig
extends Node2D
## Draws a character from stacked sprite layers (paper doll) and animates them together.
## Every layer sheet uses the same grid: 5 columns (idle, walk1-4) x 3 rows (front, back, side).
## The rig's origin is the character's feet.

enum Facing { DOWN, UP, LEFT, RIGHT }

const FRAME_SIZE := Vector2i(48, 72)
const COLUMNS := 5
const ROWS := 3
const ROW_FRONT := 0
const ROW_BACK := 1
const ROW_SIDE := 2
const ART_DIR := "res://assets/characters/placeholder/"

@export var walk_fps: float = 8.0

var facing: Facing = Facing.DOWN
var walking: bool = false

var _layers: Dictionary = {}   # layer name -> Sprite2D
var _frame_time: float = 0.0
var _walk_frame: int = 0

# Drawing order, bottom to top.
const LAYER_ORDER := ["body", "shoes", "pants", "shirt", "face", "hair", "hat"]


func _ready() -> void:
	for layer_name in LAYER_ORDER:
		var s := Sprite2D.new()
		s.name = layer_name.capitalize()
		s.hframes = COLUMNS
		s.vframes = ROWS
		s.centered = true
		s.offset = Vector2(0, -FRAME_SIZE.y / 2.0)
		add_child(s)
		_layers[layer_name] = s
	_update_frames()


## Apply a look to every layer: picks each layer's sheet and tint.
func apply_appearance(a: CharacterAppearance) -> void:
	if _layers.is_empty():
		await ready
	_set_layer("body", "body_0.png", a.skin_tone)
	_set_layer("shoes", "shoes_0.png", a.shoe_color)
	_set_layer("pants", "pants_0.png", a.pants_color)
	_set_layer("shirt", "shirt_0.png", a.shirt_color)
	_set_layer("face", "face_0.png", Color.WHITE)
	_set_layer("hair", "hair_%d.png" % a.hair_style, a.hair_color)
	if a.hat_style > 0:
		_set_layer("hat", "hat_%d.png" % a.hat_style, a.hat_color)
	else:
		_set_layer("hat", "", Color.WHITE)
	_update_frames()


func set_facing(new_facing: Facing) -> void:
	if new_facing != facing:
		facing = new_facing
		_update_frames()


## Face along a movement direction. Mostly-sideways movement shows the side view.
func face_direction(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	if absf(dir.x) > absf(dir.y):
		set_facing(Facing.RIGHT if dir.x > 0.0 else Facing.LEFT)
	else:
		set_facing(Facing.DOWN if dir.y > 0.0 else Facing.UP)


func set_walking(is_walking: bool) -> void:
	if is_walking == walking:
		return
	walking = is_walking
	_walk_frame = 0
	_frame_time = 0.0
	_update_frames()


func _process(delta: float) -> void:
	if not walking:
		return
	_frame_time += delta
	var step := 1.0 / walk_fps
	if _frame_time >= step:
		_frame_time -= step
		_walk_frame = (_walk_frame + 1) % 4
		_update_frames()


func _set_layer(layer_name: String, file: String, tint: Color) -> void:
	var s: Sprite2D = _layers[layer_name]
	if file == "":
		s.texture = null
		return
	var path := ART_DIR + file
	s.texture = load(path) if ResourceLoader.exists(path) else null
	s.modulate = tint


func _update_frames() -> void:
	var row := ROW_FRONT
	match facing:
		Facing.UP:
			row = ROW_BACK
		Facing.LEFT, Facing.RIGHT:
			row = ROW_SIDE
	var column := (1 + _walk_frame) if walking else 0
	var flip := facing == Facing.LEFT
	for s: Sprite2D in _layers.values():
		s.frame_coords = Vector2i(column, row)
		s.flip_h = flip

class_name CharacterRig
extends Node2D
## Draws a character from stacked part sheets (paper doll) and animates them together.
## Every sheet uses the same grid: 5 columns (idle, walk 1-4) x 3 rows (front, back, side).
## The parts and their drawing order come from CharacterCatalog. The rig's origin is the feet.

enum Facing { DOWN, UP, LEFT, RIGHT }

const COLUMNS := 5
const ROWS := 3
const ROW_FRONT := 0
const ROW_BACK := 1
const ROW_SIDE := 2
## Sheets are drawn at 2x detail and shown at half size.
const ART_SCALE := 0.5
## Where the feet are inside a frame, measured up from the frame's bottom edge.
const FEET_FROM_BOTTOM := 3.0

@export var walk_fps: float = 8.0
## Footstep sounds while walking. "" = silent, "step" = shoes, "cane" = shoes and a cane.
@export var step_sound: String = "step"
## How loud this character's steps are (the player is louder than people in the background).
@export var step_volume_db: float = -14.0

var facing: Facing = Facing.DOWN
var walking: bool = false

var _sprites: Array[Sprite2D] = []
var _frame_time: float = 0.0
var _walk_frame: int = 0
var _layer_root: Node2D
var _pending: CharacterAppearance


func _ready() -> void:
	_layer_root = Node2D.new()
	_layer_root.name = "Layers"
	_layer_root.scale = Vector2(ART_SCALE, ART_SCALE)
	add_child(_layer_root)
	var fs := CharacterCatalog.frame_size()
	for slot in CharacterCatalog.SLOTS:
		for suffix in CharacterCatalog.SHEET_SUFFIXES:
			var s := Sprite2D.new()
			s.name = "%s%s" % [slot[0], suffix]
			s.hframes = COLUMNS
			s.vframes = ROWS
			s.offset = Vector2(0, -fs.y / 2.0 + FEET_FROM_BOTTOM)
			s.visible = false
			_layer_root.add_child(s)
			_sprites.append(s)
	if _pending:
		apply_appearance(_pending)
	_update_frames()


## Show a look. Safe to call before the rig is in the tree.
func apply_appearance(a: CharacterAppearance) -> void:
	if _sprites.is_empty():
		_pending = a
		return
	var i := 0
	for slot in CharacterCatalog.SLOTS:
		var category: String = slot[1]
		var part: String = slot[2]
		var item := a.get_part(category)
		for suffix in CharacterCatalog.SHEET_SUFFIXES:
			var s := _sprites[i]
			i += 1
			var path := "" if item == "none" else CharacterCatalog.sheet_path(category, item, part, suffix)
			if path == "":
				s.visible = false
				s.texture = null
				continue
			s.texture = load(path)
			s.visible = true
			var key: String = slot[3] if suffix == "" else (slot[4] if suffix == "_a" else "")
			s.modulate = a.get_color(key) if key != "" else Color.WHITE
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
		# Frames 1 and 3 are where a foot lands.
		if step_sound != "" and _walk_frame % 2 == 1 and is_visible_in_tree():
			Audio.footstep(step_volume_db, step_sound)


func _update_frames() -> void:
	var row := ROW_FRONT
	match facing:
		Facing.UP:
			row = ROW_BACK
		Facing.LEFT, Facing.RIGHT:
			row = ROW_SIDE
	var column := (1 + _walk_frame) if walking else 0
	var flip := facing == Facing.LEFT
	for s in _sprites:
		s.frame_coords = Vector2i(column, row)
		s.flip_h = flip

class_name Portrait
extends Control
## A head-and-shoulders picture of a character, drawn live from their CharacterRig,
## so it always matches their current look. Used by the dialogue box and the phone.

## How far above the feet the picture is centered, and how much it's zoomed.
@export var focus_y: float = -44.0
@export var zoom: float = 3.4
@export var bg_color: Color = Color("f4e3c1")

var _rig: CharacterRig
var _bg: Panel


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = Panel.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_theme_stylebox_override("panel", UIStyle.box(bg_color, 16, 4, 0))
	add_child(_bg)
	_rig = CharacterRig.new()
	add_child(_rig)
	resized.connect(_place)
	_place()


func show_look(look: CharacterAppearance) -> void:
	if look == null:
		visible = false
		return
	visible = true
	_rig.apply_appearance(look)
	_rig.set_facing(CharacterRig.Facing.DOWN)


func _place() -> void:
	if _rig == null:
		return
	_rig.scale = Vector2(zoom, zoom)
	_rig.position = size / 2.0 - Vector2(0, focus_y * zoom)

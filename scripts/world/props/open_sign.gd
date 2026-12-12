class_name OpenSign
extends Node2D
## The hanging OPEN / CLOSED sign by the office door. Shows OPEN during shop hours once
## the shop has opened (Scene 11), CLOSED at night. Uses the art if it exists, otherwise
## a small painted board.

const OPEN_ART := "res://assets/props2/open_sign.png"
const CLOSED_ART := "res://assets/props2/closed_sign.png"

var _sprite: Sprite2D
var _board: Panel
var _label: Label
var is_open := false


func _ready() -> void:
	if ResourceLoader.exists(OPEN_ART):
		_sprite = Sprite2D.new()
		_sprite.offset = Vector2(0, -20)
		add_child(_sprite)
	else:
		_board = Panel.new()
		_board.size = Vector2(46, 20)
		_board.position = Vector2(-23, -30)
		add_child(_board)
		_label = Label.new()
		_label.add_theme_font_size_override("font_size", 11)
		_label.add_theme_color_override("font_color", UIStyle.CREAM)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.size = _board.size
		_board.add_child(_label)
	Clock.hour_changed.connect(func(_h): refresh())
	refresh()


func refresh() -> void:
	visible = GameState.has_flag("open_for_business")
	show_open(Clock.is_shop_hours())


func show_open(on: bool) -> void:
	is_open = on
	if _sprite:
		_sprite.texture = load(OPEN_ART if on else CLOSED_ART)
	else:
		_label.text = "OPEN" if on else "CLOSED"
		_board.add_theme_stylebox_override("panel", UIStyle.box(Color("27ae60") if on else UIStyle.RED, 5, 2, 0))


## The flip animation (Scene 11 uses it).
func flip_to(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale:x", 0.0, 0.12)
	tw.tween_callback(show_open.bind(on))
	tw.tween_property(self, "scale:x", 1.0, 0.12)
	await tw.finished

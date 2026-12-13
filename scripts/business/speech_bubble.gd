class_name SpeechBubble
extends Node2D
## A line said out loud in the world (a customer grumbling in the lot, the apprentice
## talking to himself) that floats over the speaker and fades on its own. It doesn't stop
## the game, so it's for chatter, not for anything the player must read.
## Text is laid out at 2x and scaled down so it's sharp under the game camera's zoom.

const MAX_WIDTH := 360.0

var _panel: PanelContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	z_index = 25
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme = UIStyle.theme()
	var box := UIStyle.box(UIStyle.CREAM, 16, 3, 0)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", box)
	_panel.scale = Vector2(0.5, 0.5)
	add_child(_panel)
	_label = UIStyle.label("", 24, UIStyle.INK)
	_label.add_theme_constant_override("outline_size", 0)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_label)
	_panel.modulate.a = 0.0


## Show a line for a few seconds (longer lines stay longer).
func say(text: String, seconds := -1.0) -> void:
	if seconds < 0.0:
		seconds = clampf(text.length() / 14.0, 2.5, 6.0)
	_label.text = text
	# Short lines get a snug bubble, long ones wrap at MAX_WIDTH.
	var font := _label.get_theme_font("font")
	var natural := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 4.0
	_label.custom_minimum_size.x = minf(natural, MAX_WIDTH)
	await get_tree().process_frame
	_panel.reset_size()
	_panel.position = Vector2(-_panel.size.x * 0.25, -_panel.size.y * 0.5)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.15)
	_tween.tween_interval(seconds)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.4)


func is_showing() -> bool:
	return _panel != null and _panel.modulate.a > 0.01

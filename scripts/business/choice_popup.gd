class_name ChoicePopup
extends Control
## A few big buttons to pick from, floating above the dialogue box so the line you're
## answering stays readable underneath.
##   var pick: int = await ChoicePopup.ask(parent, "Counter-offer: $40", ["Deal", "No"])

signal picked(index: int)

var title := ""
var options: Array = []
var _done := false


static func ask(parent: Node, heading: String, choices: Array) -> int:
	var p := ChoicePopup.new()
	p.title = heading
	p.options = choices
	parent.add_child(p)
	var i: int = await p.picked
	return i


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Eats stray taps so nothing behind gets pressed by accident.
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var area := MarginContainer.new()
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.add_theme_constant_override("margin_top", 128)
	# Stay above the dialogue box (230 px plus its margins).
	area.add_theme_constant_override("margin_bottom", DialogueBox.BOX_HEIGHT + 60)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(area)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(center)
	var panel := PanelContainer.new()
	var box := UIStyle.box(Color(0.08, 0.1, 0.17, 0.96), 22, 4, 0, UIStyle.ORANGE)
	box.content_margin_top = 14
	box.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	if title != "":
		var t := UIStyle.label(title, 30, UIStyle.ORANGE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	for i in options.size():
		var b := UIStyle.button(String(options[i]), UIStyle.ORANGE if i == 0 else UIStyle.CREAM, 30)
		b.name = "Choice%d" % i
		b.custom_minimum_size = Vector2(250, UIStyle.TAP)
		b.pressed.connect(_pick.bind(i))
		row.add_child(b)
	panel.pivot_offset = Vector2(250, 60)
	panel.scale = Vector2(0.9, 0.9)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pick(i: int) -> void:
	if _done:
		return
	_done = true
	picked.emit(i)
	queue_free()


## Tests: pick an option as if it was tapped.
func choose(i: int) -> void:
	_pick(i)

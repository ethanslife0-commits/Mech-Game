class_name NameShopDialog
extends ColorRect
## "Name Your Shop" (after Scene 6). Starts as Reggie's Retail and Repair; keep it or rename it.
## Emits done(name) when the player confirms.

signal done(shop_name: String)

const DEFAULT_NAME := "Reggie's Retail and Repair"
const MAX_LEN := 28

var _field: LineEdit
var _error: Label


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := UIStyle.box(UIStyle.PANEL, 26, 4, 0)
	box.content_margin_left = 40
	box.content_margin_right = 40
	box.content_margin_top = 30
	box.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	col.custom_minimum_size = Vector2(720, 0)
	panel.add_child(col)
	var title := UIStyle.label("Name Your Shop", 52, UIStyle.ORANGE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var info := UIStyle.label("It's yours now. Keep Grandpa's name, or make it your own.", 26)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	_field = LineEdit.new()
	_field.text = GameState.shop_name if GameState.shop_name != "" else DEFAULT_NAME
	_field.max_length = MAX_LEN
	_field.custom_minimum_size = Vector2(0, UIStyle.TAP)
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.add_theme_font_size_override("font_size", 34)
	_field.text_changed.connect(func(_t): _error.text = "")
	col.add_child(_field)
	_error = UIStyle.label("", 24, Color("ff8a7a"))
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_error)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var reset := UIStyle.button("Keep Reggie's", UIStyle.CREAM, 30)
	reset.custom_minimum_size = Vector2(300, UIStyle.TAP)
	reset.pressed.connect(_keep_default)
	row.add_child(reset)
	var ok := UIStyle.button("Done", UIStyle.ORANGE, 34)
	ok.custom_minimum_size = Vector2(260, UIStyle.TAP)
	ok.pressed.connect(_confirm)
	row.add_child(ok)


func _keep_default() -> void:
	_field.text = DEFAULT_NAME
	_confirm()


func _confirm() -> void:
	var n := _field.text.strip_edges()
	if n == "":
		_error.text = "Your shop needs a name"
		return
	GameState.shop_name = n
	done.emit(n)
	queue_free()

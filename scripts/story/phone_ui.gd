class_name PhoneUI
extends Control
## The phone call screen. ring() shows the incoming call with a big Answer button;
## start_call() shows the "on a call" bar at the top while the dialogue box does the talking.

signal answered

var _ring_layer: ColorRect
var _card: PanelContainer
var _ring_portrait: Portrait
var _ring_name: Label
var _ring_status: Label
var _answer: Button
var _bar: PanelContainer
var _bar_portrait: Portrait
var _bar_name: Label
var _bar_time: Label
var _call_time := 0.0
var _in_call := false
var _ring_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()

	# --- incoming call
	_ring_layer = ColorRect.new()
	_ring_layer.color = Color(0, 0, 0, 0.55)
	_ring_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_ring_layer.visible = false
	add_child(_ring_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_layer.add_child(center)
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(380, 560)
	var card_box := UIStyle.box(Color("12161f"), 44, 6, 0)
	card_box.content_margin_top = 34
	card_box.content_margin_bottom = 30
	_card.add_theme_stylebox_override("panel", card_box)
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	_card.add_child(col)
	_ring_status = UIStyle.label("Incoming call...", 26, Color("9fb3c8"))
	_ring_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_ring_status)
	var pc := CenterContainer.new()
	col.add_child(pc)
	_ring_portrait = Portrait.new()
	_ring_portrait.custom_minimum_size = Vector2(200, 200)
	_ring_portrait.bg_color = Color("3d6fb4")
	pc.add_child(_ring_portrait)
	_ring_name = UIStyle.label("", 40)
	_ring_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_ring_name)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	col.add_child(spacer)
	_answer = UIStyle.button("Answer", Color("2ecc71"), 38)
	_answer.set_meta("click_sound", "phone_answer")
	_answer.custom_minimum_size = Vector2(260, 100)
	_answer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_answer.pressed.connect(_on_answer)
	col.add_child(_answer)

	# --- on-call bar
	_bar = PanelContainer.new()
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.position.y = 24
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("panel", UIStyle.box(Color("12161f"), 30, 4, 0))
	_bar.visible = false
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_bar.add_child(row)
	_bar_portrait = Portrait.new()
	_bar_portrait.custom_minimum_size = Vector2(64, 64)
	_bar_portrait.zoom = 2.2
	_bar_portrait.bg_color = Color("3d6fb4")
	row.add_child(_bar_portrait)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(names)
	_bar_name = UIStyle.label("", 26)
	names.add_child(_bar_name)
	_bar_time = UIStyle.label("0:00", 20, Color("2ecc71"))
	names.add_child(_bar_time)


func ring(caller_name: String, look: CharacterAppearance) -> void:
	_ring_name.text = caller_name.to_upper()
	_ring_portrait.show_look(look)
	_ring_layer.visible = true
	_card.pivot_offset = _card.size / 2.0
	if _ring_tween:
		_ring_tween.kill()
	_ring_tween = create_tween().set_loops()
	_ring_tween.tween_property(_card, "rotation", 0.04, 0.06)
	_ring_tween.tween_property(_card, "rotation", -0.04, 0.12)
	_ring_tween.tween_property(_card, "rotation", 0.0, 0.06)
	_ring_tween.tween_interval(0.7)
	Audio.loop_start("phone_ring", "phone_ring", -3.0)


func start_call(caller_name: String, look: CharacterAppearance) -> void:
	_stop_ring()
	_bar_name.text = caller_name
	_bar_portrait.show_look(look)
	_call_time = 0.0
	_in_call = true
	_bar.visible = true
	await get_tree().process_frame
	_bar.position.x = (size.x - _bar.size.x) / 2.0


func end_call() -> void:
	_stop_ring()
	_in_call = false
	_bar.visible = false


func is_ringing() -> bool:
	return _ring_layer.visible


func _stop_ring() -> void:
	if _ring_tween:
		_ring_tween.kill()
		_ring_tween = null
	Audio.loop_stop("phone_ring")
	_card.rotation = 0.0
	_ring_layer.visible = false


func _on_answer() -> void:
	_stop_ring()
	answered.emit()


func _process(delta: float) -> void:
	if _in_call:
		_call_time += delta
		_bar_time.text = "%d:%02d" % [int(_call_time) / 60, int(_call_time) % 60]

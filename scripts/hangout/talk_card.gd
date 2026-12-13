class_name TalkCard
extends Control
## A short chat with someone at Lucky's: their face, name, what they say, and big choice
## buttons along the bottom. Tapping anywhere outside the card (or "Later") closes it.
## World taps are locked while it's open.

signal closed

var look: CharacterAppearance
var who := ""
var role := ""
var line := ""
## [[button text, Callable], ...] shown before "Later".
var choices: Array = []

var _card: PanelContainer


func _init(p_look: CharacterAppearance, p_who: String, p_role: String, p_line: String, p_choices: Array = []) -> void:
	look = p_look
	who = p_who
	role = p_role
	line = p_line
	choices = p_choices


func _ready() -> void:
	name = "TalkCard"
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	GameState.lock_input("talk")
	gui_input.connect(_on_outside)

	# The card sits at the bottom middle, inside the phone's safe area.
	var safe := UIStyle.safe_margins(self)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_END
	safe.add_child(stack)
	_card = PanelContainer.new()
	var box := UIStyle.box(Color(0.08, 0.1, 0.17, 0.96), 24, 4, 0)
	for side in ["left", "right", "top", "bottom"]:
		box.set("content_margin_" + side, 20)
	_card.add_theme_stylebox_override("panel", box)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_card.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	var face := Portrait.new()
	face.custom_minimum_size = Vector2(120, 120)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(face)
	face.show_look(look)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 4)
	text.custom_minimum_size = Vector2(minf(760.0, get_viewport_rect().size.x - 260.0), 0)
	row.add_child(text)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	text.add_child(head)
	head.add_child(UIStyle.label(who, 32, UIStyle.ORANGE))
	if role != "":
		var r := UIStyle.label(role, 24, OfficeTab.MUTED)
		r.add_theme_constant_override("outline_size", 6)
		r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(r)
	var said := UIStyle.label(line, 28)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(said)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	for c in choices:
		var b := UIStyle.button(String(c[0]), UIStyle.ORANGE, 30)
		b.name = "Choice_" + String(c[0]).replace(" ", "_").replace("?", "").replace("'", "")
		b.custom_minimum_size = Vector2(220, UIStyle.TAP)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_choose.bind(c[1]))
		buttons.add_child(b)
	var later := UIStyle.button("Later", UIStyle.CREAM, 30)
	later.name = "Choice_Later"
	later.custom_minimum_size = Vector2(180, UIStyle.TAP)
	later.focus_mode = Control.FOCUS_NONE
	later.pressed.connect(close)
	buttons.add_child(later)

	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.18)


func _exit_tree() -> void:
	GameState.unlock_input("talk")


func _on_outside(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		close()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _choose(what: Callable) -> void:
	close()
	what.call()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()

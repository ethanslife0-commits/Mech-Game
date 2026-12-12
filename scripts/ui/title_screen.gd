extends Control
## First screens of the game.
## 1. "Press To Start" over the garage art. Tap anywhere.
## 2. The camera pushes in on the car and the menu appears: New Game / Load Game.

const BG := "res://assets/ui/title_bg.png"

enum State { PRESS, MENU, CONFIRM }

var state := State.PRESS
var _bg: TextureRect
var _bg_pivot: Control
var _press: Label
var _menu: Control
var _confirm: Control
var _load_button: Button
var _flash: ColorRect
var _pulse: Tween


func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_press()
	_build_menu()
	_build_confirm()
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_show_press(false)


# ---------------------------------------------------------------- building
func _build_background() -> void:
	# The art sits in a pivot control so it can be zoomed and panned like a camera.
	_bg_pivot = Control.new()
	_bg_pivot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_pivot)
	_bg = TextureRect.new()
	_bg.texture = load(BG)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_pivot.add_child(_bg)

	# Floating dust in the shop lights.
	var dust := CPUParticles2D.new()
	dust.amount = 40
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(900, 420)
	dust.position = Vector2(640, 360)
	dust.direction = Vector2(0.3, -1)
	dust.spread = 40
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 4
	dust.initial_velocity_max = 14
	dust.scale_amount_min = 1.5
	dust.scale_amount_max = 3.5
	dust.color = Color(1, 0.95, 0.8, 0.35)
	_bg_pivot.add_child(dust)

	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.02, 0.02, 0.05, 0.75))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0.45)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)


func _build_press() -> void:
	_press = UIStyle.label("Press To Start", 54)
	_press.add_theme_constant_override("outline_size", 14)
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_press.anchor_left = 0.0
	_press.anchor_right = 1.0
	_press.offset_top = -150
	_press.offset_bottom = -70
	add_child(_press)


func _build_menu() -> void:
	var safe := UIStyle.safe_margins(self)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	_menu = VBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 26)
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu.size_flags_vertical = Control.SIZE_FILL
	_menu.custom_minimum_size = Vector2(440, 0)
	safe.add_child(_menu)
	var new_game := UIStyle.button("New Game", UIStyle.ORANGE, 42)
	new_game.custom_minimum_size = Vector2(440, 110)
	new_game.pressed.connect(_on_new_game)
	_menu.add_child(new_game)
	_load_button = UIStyle.button("Load Game", UIStyle.CREAM, 42)
	_load_button.custom_minimum_size = Vector2(440, 110)
	_load_button.pressed.connect(_on_load_game)
	_menu.add_child(_load_button)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 60)
	_menu.add_child(spacer)
	_menu.visible = false


func _build_confirm() -> void:
	_confirm = ColorRect.new()
	(_confirm as ColorRect).color = Color(0, 0, 0, 0.6)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.visible = false
	add_child(_confirm)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 30)
	var text := UIStyle.label("Start a new game?\nYour saved game will be replaced.", 32)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad.add_child(text)
	box.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var cancel := UIStyle.button("Cancel", UIStyle.CREAM)
	cancel.custom_minimum_size = Vector2(240, 96)
	cancel.pressed.connect(_hide_confirm)
	var ok := UIStyle.button("Start New", UIStyle.RED)
	ok.custom_minimum_size = Vector2(240, 96)
	ok.add_theme_color_override("font_color", UIStyle.CREAM)
	ok.add_theme_color_override("font_hover_color", UIStyle.CREAM)
	ok.add_theme_color_override("font_pressed_color", UIStyle.CREAM)
	ok.pressed.connect(_start_new_game)
	row.add_child(cancel)
	row.add_child(ok)
	box.add_child(row)


# ---------------------------------------------------------------- states
func _show_press(animated := true) -> void:
	state = State.PRESS
	_menu.visible = false
	_press.visible = true
	_press.modulate.a = 1.0
	if _pulse:
		_pulse.kill()
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_press, "modulate:a", 0.25, 0.9).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(_press, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	_move_camera(1.0, Vector2.ZERO, 1.0 if animated else 0.0)


func _show_menu() -> void:
	state = State.MENU
	if _pulse:
		_pulse.kill()
	_load_button.disabled = not GameState.has_save()
	var t := create_tween()
	t.tween_property(_flash, "modulate:a", 0.5, 0.08)
	t.tween_property(_flash, "modulate:a", 0.0, 0.35)
	var p := create_tween()
	p.tween_property(_press, "modulate:a", 0.0, 0.2)
	p.tween_callback(func(): _press.visible = false)
	# Push in toward the car, keeping the right side clear for the buttons.
	_move_camera(1.22, Vector2(-0.09, -0.02), 1.1)
	# The buttons appear a moment later, so the tap that opened the menu can't press one.
	_menu.modulate.a = 0.0
	var m := create_tween()
	m.tween_interval(0.4)
	m.tween_callback(func(): _menu.visible = true)
	m.tween_property(_menu, "modulate:a", 1.0, 0.45)


## zoom: 1 = whole picture. shift: fraction of the screen to slide the picture.
func _move_camera(zoom: float, shift: Vector2, time: float) -> void:
	var vp := get_viewport_rect().size
	_bg_pivot.pivot_offset = vp / 2.0
	var target_pos := shift * vp
	if time <= 0.0:
		_bg_pivot.scale = Vector2(zoom, zoom)
		_bg_pivot.position = target_pos
		return
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_bg_pivot, "scale", Vector2(zoom, zoom), time)
	t.tween_property(_bg_pivot, "position", target_pos, time)


func _gui_input(event: InputEvent) -> void:
	if state == State.PRESS and _is_tap(event):
		accept_event()
		_show_menu()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.PRESS and _is_tap(event):
		_show_menu()
	elif event.is_action_pressed("ui_cancel"):   # phone back button
		if state == State.CONFIRM:
			_hide_confirm()
		elif state == State.MENU:
			_show_press()


func _is_tap(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventScreenTouch:
		return event.pressed
	return event is InputEventKey and event.pressed and not event.echo


# ---------------------------------------------------------------- buttons
func _on_new_game() -> void:
	if GameState.has_save():
		state = State.CONFIRM
		_confirm.visible = true
	else:
		_start_new_game()


func _hide_confirm() -> void:
	_confirm.visible = false
	state = State.MENU


func _start_new_game() -> void:
	GameState.new_game()
	Screens.go_to(Screens.CREATOR)


func _on_load_game() -> void:
	if GameState.load_game():
		Screens.go_to(Screens.GAME, {"loaded": true})
	else:
		_load_button.disabled = true

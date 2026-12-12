extends Node
## The game screen: loads the level, puts the player where the save says, and owns the
## in-game HUD (just a pause button for now). A new game opens with the chapter card.

@onready var level: Node = $Level
@onready var ui: CanvasLayer = $UI

var _pause: Control


func _ready() -> void:
	GameState.in_game = true
	var player := level.get_node_or_null("Actors/Player") as Node2D
	if player and GameState.player_position != null:
		player.global_position = GameState.player_position
	_build_hud()
	if Screens.params.get("new_game", false):
		_chapter_card("Chapter 1", "Reggie's Retail and Repair")
		GameState.save_game()


func _exit_tree() -> void:
	GameState.in_game = false


func _build_hud() -> void:
	var root := Control.new()
	root.theme = UIStyle.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	var safe := UIStyle.safe_margins(root)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(safe)
	var corner := HBoxContainer.new()
	corner.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(corner)
	var menu := UIStyle.button("II", UIStyle.CREAM, 34)
	menu.custom_minimum_size = Vector2(UIStyle.TAP, UIStyle.TAP)
	menu.pressed.connect(_open_pause)
	corner.add_child(menu)

	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0, 0, 0, 0.6)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	root.add_child(_pause)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.custom_minimum_size = Vector2(440, 0)
	center.add_child(box)
	var title := UIStyle.label("Paused", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := UIStyle.button("Resume")
	resume.pressed.connect(_close_pause)
	box.add_child(resume)
	var quit := UIStyle.button("Save & Quit to Title", UIStyle.CREAM)
	quit.pressed.connect(_quit_to_title)
	box.add_child(quit)


func _open_pause() -> void:
	_pause.visible = true
	GameState.lock_input("pause")
	get_tree().paused = true
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS


func _close_pause() -> void:
	_pause.visible = false
	get_tree().paused = false
	GameState.unlock_input("pause")


func _quit_to_title() -> void:
	GameState.save_game()
	_close_pause()
	Screens.go_to(Screens.TITLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _pause.visible:
			_close_pause()
		else:
			_open_pause()


## Big title card over the game for a couple of seconds.
func _chapter_card(title: String, subtitle: String) -> void:
	GameState.lock_input("chapter_card")
	var card := ColorRect.new()
	card.color = Color(0.02, 0.02, 0.05, 0.85)
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.theme = UIStyle.theme()
	ui.add_child(card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(box)
	var t := UIStyle.label(title, 78, UIStyle.ORANGE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 16)
	box.add_child(t)
	var s := UIStyle.label(subtitle, 40)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(s)
	card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.2)
	tw.tween_property(card, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func():
		card.queue_free()
		GameState.unlock_input("chapter_card"))

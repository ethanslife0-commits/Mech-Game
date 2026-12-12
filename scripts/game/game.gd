extends Node
## The game screen: loads the level, puts the player where the save says, owns the
## in-game HUD (pause button), and plays the story steps that happen on the map
## (cutscenes and goals, see the Story autoload).

@onready var level: Node = $Level
@onready var ui: CanvasLayer = $UI

var director: Director
var _pause: Control
var _playing_step := ""


func _ready() -> void:
	GameState.in_game = true
	var player := level.get_node_or_null("Actors/Player") as Node2D
	if player and GameState.player_position != null:
		player.global_position = GameState.player_position
	director = Director.new()
	director.name = "Director"
	director.skip_inset = 110.0
	add_child(director)
	director.setup(level.get_node("GameCamera"), level.get_node("Actors"), ui)
	director.host = self
	director.add("player", player)
	_build_hud()
	play_story_step.call_deferred()


## Plays the current story step if it happens on the map. Story calls this again
## each time a step finishes.
func play_story_step() -> void:
	var id := Story.current()
	var k := Story.kind(id)
	if k != "world" and k != "goal":
		return
	if _playing_step == id:
		return
	var scene := Story.scene_script(id)
	if scene == null:
		push_error("No script for story step " + id)
		return
	_playing_step = id
	director.skippable = k == "world"
	await director.run(scene)
	_playing_step = ""
	Story.complete(id)


func level_node(path: String) -> Node:
	return level.get_node_or_null(path)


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

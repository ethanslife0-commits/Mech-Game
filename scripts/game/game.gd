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
	Audio.ambience("loop_street", -6.0)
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
	_add_sound_settings(box)
	var quit := UIStyle.button("Save & Quit to Title", UIStyle.CREAM)
	quit.pressed.connect(_quit_to_title)
	box.add_child(quit)


## Volume sliders and voice options (saved for every save game).
func _add_sound_settings(box: VBoxContainer) -> void:
	for row in [["Sounds", "SFX"], ["Background", "Ambience"], ["Voices", "Voice"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var l := UIStyle.label(row[0], 28)
		l.custom_minimum_size = Vector2(190, 0)
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Audio.volumes[row[1]]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.custom_minimum_size = Vector2(0, 48)
		s.value_changed.connect(_on_volume.bind(row[1]))
		h.add_child(s)
		box.add_child(h)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 16)
	var talk := UIStyle.button("Voices: On" if Audio.voices_on else "Voices: Off", UIStyle.CREAM, 28)
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.pressed.connect(_toggle_voices.bind(talk))
	h2.add_child(talk)
	var mine := UIStyle.button("You: " + Audio.PLAYER_VOICES[Audio.player_voice].label, UIStyle.CREAM, 28)
	mine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mine.pressed.connect(_next_player_voice.bind(mine))
	h2.add_child(mine)
	box.add_child(h2)


func _on_volume(value: float, bus: String) -> void:
	Audio.set_volume(bus, value)
	if bus == "SFX":
		Audio.play("ui_tap", -4.0, 0.0)


func _toggle_voices(b: Button) -> void:
	Audio.set_voices_on(not Audio.voices_on)
	b.text = "Voices: On" if Audio.voices_on else "Voices: Off"


## Cycle through the voices for your character, and play a sample.
func _next_player_voice(b: Button) -> void:
	Audio.set_player_voice(Audio.player_voice + 1)
	b.text = "You: " + Audio.PLAYER_VOICES[Audio.player_voice].label
	Audio.speak("player", "Hey. This is what I sound like.")


func _open_pause() -> void:
	_pause.visible = true
	Audio.stop_speaking()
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

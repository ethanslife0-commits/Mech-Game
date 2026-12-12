extends Node
## Drives the whole start of the game like a player would and saves screenshots:
## title -> tap -> menu -> New Game -> character creator -> Done -> game -> pause -> quit
## -> Load Game. Needs a window (not --headless) for screenshots:
##   godot --path . res://tests/ui_flow_test.tscn
## Screenshots go to tests/output/ui_*.png. A save that existed before is restored after.

var failures := 0
var _backup := ""


func _ready() -> void:
	if GameState.has_save():
		_backup = FileAccess.get_file_as_string(GameState.SAVE_PATH)
		GameState.delete_save()
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	# Keep this test node alive across scene changes: a stand-in becomes the "current scene".
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	get_tree().change_scene_to_file(Screens.TITLE)
	await _wait(1.5)
	await _shot("1_title")
	var title := get_tree().current_scene
	_check(title.state == title.State.PRESS, "title starts on Press To Start")
	_tap(Vector2(640, 360))
	await _wait(1.8)
	await _shot("2_menu")
	_check(title.state == title.State.MENU, "tap opens the menu")
	_check(title._load_button.disabled, "Load Game is off with no save")
	title._on_new_game()
	await _wait(1.4)
	var cc := get_tree().current_scene
	_check(cc.name == "CharacterCreator", "New Game opens the creator")
	await _shot("3_creator")
	cc._done()
	await _wait(0.3)
	_check(get_tree().current_scene == cc, "Done needs a name")
	cc._name.text = "Tester"
	cc._select_section(2)
	cc._pick("afro")
	cc._set_color("hair", Color("d43a8c"))
	await _wait(0.5)
	await _shot("4_creator_hair")
	cc._select_section(3)
	cc._select_category("top")
	cc._pick("hoodie")
	cc._walk_button.button_pressed = true
	await _wait(0.6)
	await _shot("5_creator_tops")
	cc._open_picker("top")
	await _wait(0.3)
	await _shot("6_picker")
	cc._close_picker()
	cc._done()
	await _wait(1.6)
	await _shot("7_chapter_card")
	var game := get_tree().current_scene
	_check(game.name == "Main", "Done starts the game")
	_check(GameState.has_save(), "a save exists after creating the character")
	_check(GameState.player_appearance.get_part("hair") == "afro", "look carried into the game")
	await _wait(3.5)
	await _shot("8_game")
	var player := get_tree().get_first_node_in_group("player") as Player
	player.global_position = Vector2(500, 400)
	game._quit_to_title()
	await _wait(1.6)
	var t2 := get_tree().current_scene
	t2._show_menu()
	await _wait(1.2)
	_check(not t2._load_button.disabled, "Load Game is on after saving")
	GameState.player_appearance = CharacterAppearance.new()
	t2._on_load_game()
	await _wait(1.6)
	var p2 := get_tree().get_first_node_in_group("player") as Node2D
	_check(p2 != null and p2.global_position.distance_to(Vector2(500, 400)) < 2.0, "load puts the player back")
	_check(GameState.player_appearance.get_part("top") == "hoodie", "load restores the look")
	_check(GameState.player_name == "Tester", "load restores the name")
	await _shot("9_loaded")
	GameState.in_game = false
	GameState.delete_save()
	if _backup != "":
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_backup)
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


func _tap(pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = pos
	Input.parse_input_event(e)
	var r := e.duplicate()
	r.pressed = false
	Input.parse_input_event(r)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/output/ui_%s.png" % name)


func _check(ok: bool, what: String) -> void:
	print("   ", "ok  " if ok else "FAIL", " ", what)
	if not ok:
		failures += 1

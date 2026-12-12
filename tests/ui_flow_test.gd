extends Node
## Plays the start of the game like a player would and saves screenshots:
## title -> menu -> New Game -> Scene 1 -> creator -> Scenes 2-6 (skipped) -> Name Your Shop
## -> hang the certificate -> the cleanup (really tapping every piece of junk) -> save -> load.
## Needs a window (not --headless) for screenshots:
##   godot --path . --resolution 1280x720 res://tests/ui_flow_test.tscn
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
	await _shot("01_title")
	var title := get_tree().current_scene
	_check(title.state == title.State.PRESS, "title starts on Press To Start")
	_tap(Vector2(640, 360))
	await _wait(1.8)
	_check(title.state == title.State.MENU, "tap opens the menu")
	_check(title._load_button.disabled, "Load Game is off with no save")
	await _shot("02_menu")

	# --- Scene 1: the flashback plays before the creator
	title._on_new_game()
	await _wait(1.2)
	_check(get_tree().current_scene is StoryStage, "New Game opens Scene 1")
	await _until_dialogue()
	await _shot("03_s1_first_line")
	await _advance_lines(6)
	await _shot("04_s1_rolled_out")
	await _skip()
	await _wait(1.6)

	# --- character creator
	var cc := get_tree().current_scene
	_check(cc.name == "CharacterCreator", "Scene 1 leads to the creator")
	cc._done()
	await _wait(0.3)
	_check(get_tree().current_scene == cc, "Done needs a name")
	cc._name.text = "Tester"
	cc._select_section(2)
	cc._pick("afro")
	cc._set_color("hair", Color("d43a8c"))
	cc._select_section(3)
	cc._select_category("top")
	cc._pick("hoodie")
	await _wait(0.4)
	await _shot("05_creator")
	cc._done()
	await _wait(1.4)
	_check(GameState.has_save(), "a save exists after creating the character")
	_check(Story.current() == "ch1_s2", "story moved on to Scene 2")

	# --- Scene 2 and 3 on the stage
	_check(get_tree().current_scene is StoryStage, "Scene 2 plays on the stage")
	await _until_dialogue(14.0)
	await _shot("06_s2_office")
	await _skip()
	await _wait(1.6)
	_check(Story.current() == "ch1_s3", "Scene 3 next")
	await _until(func(): return _director() != null and _director()._phone.is_ringing(), 10.0)
	await _shot("07_s3_phone_ring")
	_director()._phone._on_answer()
	await _until_dialogue()
	await _shot("08_s3_call")
	await _skip()
	await _wait(1.6)

	# --- Scenes 4-6 on the shop map
	var game := get_tree().current_scene
	_check(game.name == "Main", "Scene 4 plays in the game")
	_check(GameState.player_appearance.get_part("hair") == "afro", "look carried into the game")
	await _until_dialogue(30.0)
	await _shot("09_s4_reunion")
	await _skip()
	await _until_dialogue(12.0)
	await _shot("10_s5_rundown")
	await _skip()
	await _until_dialogue(12.0)
	await _shot("11_s6_office")
	await _skip()
	await _until(func(): return _find_dialog() != null, 6.0)
	await _shot("12_name_shop")
	var dlg := _find_dialog()
	_check(dlg != null, "Name Your Shop shows after Scene 6")
	if dlg:
		dlg._field.text = "Tester's Garage"
		dlg._confirm()
	_check(GameState.shop_name == "Tester's Garage", "shop renamed")
	_check(GameState.has_item("certificate"), "got the certificate")
	await _wait(2.0)
	var dress := game.level_node("Dressing") as ShopDressing
	await _until(func(): return dress.cert_spot.enabled, 6.0)
	await _shot("13_hang_certificate")
	var tap := game.level_node("TapController") as TapController
	tap.handle_tap(dress.cert_spot.global_position + Vector2(0, -12))
	await _until(func(): return dress.cert_spot.current_item() == "certificate", 10.0)
	_check(dress.cert_spot.current_item() == "certificate", "certificate hung on the office wall")
	await _until_dialogue()
	await _shot("14_hang_it_straight")
	await _advance_lines(1)
	await _wait(0.8)

	# --- Scene 7: the cleanup, by really tapping everything
	_check(Story.current() == "ch1_s7", "cleanup started")
	await _wait(1.0)
	await _shot("15_cleanup_start")
	Engine.time_scale = 4.0
	var player := get_tree().get_first_node_in_group("player") as Player
	var scene: Object = _director().current_scene
	var guard := 0
	while Story.current() == "ch1_s7" and guard < 120:
		guard += 1
		var carried: Array = scene.carried
		var left := dress.junk_left()
		if carried.size() >= 3 or (left.is_empty() and not carried.is_empty()):
			var target: Dropoff = dress.dumpster if "trash" in carried else dress.tire_stack
			await _tap_and_wait(tap, player, target.global_position + Vector2(0, -20))
			if guard == 6:
				await _shot("16_cleanup_carrying")
		elif not left.is_empty():
			var j: Junk = _nearest(left, player.global_position)
			var spot := j.global_position + (Vector2(20, 20) if j.kind == "cobweb" else Vector2(0, -12))
			if j.kind == "cobweb" and j.name.ends_with("right"):
				spot = j.global_position + Vector2(-20, 20)
			await _tap_and_wait(tap, player, spot)
		elif not dress.workbench.is_clear():
			await _tap_and_wait(tap, player, dress.workbench.global_position + Vector2(0, -20))
		else:
			await _wait(0.5)
	Engine.time_scale = 1.0
	_check(Story.current() == "ch1_s8", "cleanup finished, Scene 8 is next")
	_check(GameState.has_item("tool_set_basic"), "got Reggie's old tool set from the workbench")
	await _wait(1.5)
	await _shot("17_cleanup_done")
	await _wait(3.0)

	# --- save, quit, load
	player.global_position = Vector2(500, 400)
	game._quit_to_title()
	await _wait(1.6)
	var t2 := get_tree().current_scene
	t2._show_menu()
	await _wait(1.2)
	_check(not t2._load_button.disabled, "Load Game is on after saving")
	GameState.player_appearance = CharacterAppearance.new()
	t2._on_load_game()
	await _wait(1.8)
	var p2 := get_tree().get_first_node_in_group("player") as Node2D
	_check(p2 != null and p2.global_position.distance_to(Vector2(500, 400)) < 2.0, "load puts the player back")
	_check(GameState.player_appearance.get_part("top") == "hoodie", "load restores the look")
	_check(GameState.player_name == "Tester", "load restores the name")
	_check(Story.current() == "ch1_s8" and GameState.shop_name == "Tester's Garage", "load restores the story and shop name")
	var d2 := get_tree().current_scene.level_node("Dressing") as ShopDressing
	_check(d2.junk_left().is_empty() and d2.cert_spot.current_item() == "certificate", "the shop stays clean, the certificate stays up")
	await _shot("18_loaded")
	GameState.in_game = false
	GameState.delete_save()
	if _backup != "":
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_backup)
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


# ---------------------------------------------------------------- helpers
func _director() -> Director:
	var s := get_tree().current_scene
	if s == null:
		return null
	if s is StoryStage:
		return (s as StoryStage).director
	return s.get("director") as Director


func _find_dialog() -> NameShopDialog:
	var d := _director()
	if d == null:
		return null
	for c in d.ui_root().get_children():
		if c is NameShopDialog:
			return c
	return null


func _until_dialogue(timeout := 10.0) -> void:
	await _until(func(): return _director() != null and _director().dialogue_box().is_open(), timeout)
	await _wait(0.6)


func _advance_lines(n: int) -> void:
	for i in n:
		var d := _director()
		if d == null or not d.dialogue_box().is_open():
			await _until_dialogue(5.0)
			d = _director()
		if d == null:
			return
		d.dialogue_box().advance()
		d.dialogue_box().advance()
		await _wait(0.25)
		await _until(func(): return _director() != null and _director().dialogue_box().is_open(), 8.0)


func _skip() -> void:
	var d := _director()
	if d:
		d.skip()
	await _wait(0.2)


func _tap_and_wait(tap: TapController, player: Player, at: Vector2) -> void:
	tap.handle_tap(at)
	await _wait(0.1)
	await _until(func(): return not player.is_moving(), 6.0)
	await _wait(0.1)


func _nearest(list: Array, from: Vector2) -> Node2D:
	var best: Node2D = null
	for n in list:
		if best == null or (n as Node2D).global_position.distance_to(from) < best.global_position.distance_to(from):
			best = n
	return best


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while t < timeout and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(0.01, Engine.time_scale)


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
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/output/ui_%s.png" % name)


func _check(ok: bool, what: String) -> void:
	print("   ", "ok  " if ok else "FAIL", " ", what)
	if not ok:
		failures += 1

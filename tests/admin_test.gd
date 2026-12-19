extends Node
## Jumps to every story step with the admin panel and checks the right thing starts there, then
## tries the other admin buttons. Run:
##   godot --headless --path . res://tests/admin_test.tscn
## (with --resolution 1280x720 instead of --headless it also saves screenshots)

var failures := 0


func _ready() -> void:
	GameState.saving_enabled = false
	GameState.new_game()
	_run.call_deferred()


func _run() -> void:
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	Admin.next_speed()   # x3, so the fades go by faster
	for id in StoryJump.steps():
		await _jump(id)
	_check(Placeables.lift_bay() == 0, "the lift is standing in Bay 1")
	for uid in Placeables.all():
		var p: Dictionary = Placeables.all()[uid]
		if p.id == "tire_machine":
			var floor_poly: PackedVector2Array = (_game().level.get_node("WalkArea/Garage") as Polygon2D).polygon
			_check(Placeables.fits("tire_machine", Vector2i(p.x, p.y), 0, floor_poly,
				Placeables.taken_cells(uid)), "the tire machine fits where it was put")

	var money := GameState.money
	Admin.add_money(1000)
	_check(GameState.money == money + 1000, "+$1,000")
	Admin.set_hour(9)
	_check(Clock.hour() == 9, "time set to 9 AM")
	Admin.fill_stock()
	_check(GameState.stock_of("oil") >= 10, "shelves filled")
	await _wait(1.0)
	var people := get_tree().get_nodes_in_group("customers").size()
	Admin.send_customer("oil_change")
	await _wait(1.0)
	var biz := _game().get_node("Business") as ShopBusiness
	_check(biz.visits.size() > 0 or get_tree().get_nodes_in_group("customers").size() > people, "a customer came")
	push_warning("admin test warning")
	print("admin test line")
	var seen := false
	for l in Admin.log_.lines():
		seen = seen or String(l.text).contains("admin test line")
	_check(seen, "output window has what the game printed")
	Admin.toggle_panel()
	Admin.toggle_output()
	await _shot("admin_panel")
	Admin.toggle_output()
	await Admin.go_to("luckys")
	await _wait(1.5)
	_check(GameState.level_id == "luckys" and _game() != null, "went to Lucky's")
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(1 if failures else 0)


func _jump(id: String) -> void:
	await Admin.jump_to(id)
	while Screens.is_busy():
		await get_tree().process_frame
	await _wait(0.5)
	var ok := Story.current() == id
	var what := "jumped to " + id
	match Story.kind(id):
		"world", "goal", "mission":
			var g := _game()
			ok = ok and g != null and g._playing_step == id
			what += " and it's playing"
		"wait", "end":
			ok = ok and _game() != null and not GameState.is_input_locked() and Clock.running()
			what += " and you can walk around"
	_check(ok, what)


func _game() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("play_story_step") else null


func _shot(shot_name: String) -> void:
	await _wait(0.3)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/output/%s.png" % shot_name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("   ", "ok  " if ok else "FAIL", " ", what)

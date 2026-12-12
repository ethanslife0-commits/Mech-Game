extends Node
## Plays the Scene 7 cleanup by tapping everything, like a player would.
##   godot --headless --path . res://tests/cleanup_test.tscn

var failures := 0


func _ready() -> void:
	GameState.saving_enabled = false
	GameState.new_game()
	GameState.player_name = "Tester"
	GameState.story_step = "ch1_s7"
	GameState.set_flag("ch1_named_shop")
	var game: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(1.0).timeout
	var d: Director = game.director
	var scene: Object = d.current_scene
	var dress := game.level_node("Dressing") as ShopDressing
	var tap := game.level_node("TapController") as TapController
	var player := get_tree().get_first_node_in_group("player") as Player
	print("locked: ", GameState.is_input_locked(), " ", GameState._input_locks)
	Engine.time_scale = 6.0
	var guard := 0
	while Story.current() == "ch1_s7" and guard < 90:
		guard += 1
		var carried: Array = scene.carried
		var left := dress.junk_left()
		var target := Vector2.ZERO
		var what := ""
		if carried.size() >= 3 or (left.is_empty() and not carried.is_empty()):
			var drop: Dropoff = dress.dumpster if "trash" in carried else dress.tire_stack
			target = drop.global_position + Vector2(0, -20)
			what = drop.name
		elif not left.is_empty():
			var j: Junk = left[0]
			for k in left:
				if k.global_position.distance_to(player.global_position) < j.global_position.distance_to(player.global_position):
					j = k
			target = j.global_position + Vector2(0, -12)
			if j.kind == "cobweb":
				target = j.global_position + (Vector2(-20, 20) if j.name.ends_with("right") else Vector2(20, 20))
			what = j.name
		elif not dress.workbench.is_clear():
			target = dress.workbench.global_position + Vector2(0, -20)
			what = "Workbench"
		else:
			await get_tree().create_timer(0.3).timeout
			continue
		tap.handle_tap(target)
		await get_tree().physics_frame
		var t := 0
		while player.is_moving() and t < 600:
			await get_tree().physics_frame
			t += 1
		await get_tree().physics_frame
		print("  %2d %-22s carried=%s left=%d at %s" % [guard, what, str(scene.carried), dress.junk_left().size(), player.global_position.round()])
	Engine.time_scale = 1.0
	_check(Story.current() == "ch1_s8", "cleanup finished, Scene 8 is next (took %d taps)" % guard)
	_check(GameState.has_item("tool_set_basic"), "got the tool set")
	_check(GameState.has_flag("ch1_shop_clean"), "shop marked clean")
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	print("   ", "ok  " if ok else "FAIL", " ", what)
	if not ok:
		failures += 1

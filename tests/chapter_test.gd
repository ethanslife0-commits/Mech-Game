extends Node
## Plays Chapter 1 from Scene 8 to the end in the real game: the story system starts every
## scene by itself, travels between places, and waits for each scene's condition, while this
## test acts like a player (taps through lines, answers the phone, follows tutorials, earns the
## money / respect / jobs each scene waits for). Mini-games play themselves.
## The junkyard run, the first customer and the Vega job are passed once you arrive there:
## their gameplay is tested in night_test and business_test.
## Run:  godot --headless --path . res://tests/chapter_test.tscn
## With a window (--resolution 1280x720) it saves a picture as each scene starts:
## tests/output/chapter_<step>.png

const PASS_STEPS: Array[String] = ["ch1_s9", "ch1_s12", "ch1_s20"]
const TIMEOUT := 600.0

var failures := 0
var _seen: Array = []          # [step, place] in the order they started
var _next_tap := 0.0
var _windowed := false


func _ready() -> void:
	_windowed = DisplayServer.get_name() != "headless"
	GameState.saving_enabled = false
	MiniGames.auto = true
	Story.test_pass_steps = PASS_STEPS
	_start_state()
	Story.step_changed.connect(func(s: String) -> void: _seen.append([s, GameState.level_id]))
	_run.call_deferred()


## Where Scene 7 leaves you: the shop named, cleaned, the certificate on the wall, owing Rob.
func _start_state() -> void:
	GameState.new_game()
	GameState.player_name = "Tester"
	GameState.shop_name = "Reggie's Retail and Repair"
	GameState.level_id = "reggies_shop"
	GameState.story_step = "ch1_s8"
	for f in ["ch1_shop_clean", "loan_rob", "sign_named"]:
		GameState.set_flag(f)
	GameState.set_flag("decor:office_wall_1", "certificate")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	Engine.time_scale = 4.0
	# Keep this test alive across scene changes (travel reloads the game screen).
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	get_tree().change_scene_to_file(Screens.GAME)
	var t := 0.0
	var last_step := ""
	while Story.current() != "ch1_end" and t < TIMEOUT:
		await get_tree().process_frame
		t += get_process_delta_time() / Engine.time_scale
		var game := _game()
		if game == null:
			continue
		if Story.current() != last_step:
			last_step = Story.current()
			print("%5.0fs  %-9s at %s, day %d %s, $%d, respect %d, heat %d" % [t, last_step,
				GameState.level_id, Clock.day, Clock.time_text(), GameState.money, GameState.respect, GameState.heat])
			if _windowed:
				await _shot(last_step)
		_drive(game)
		_play_along(game)
	Engine.time_scale = 1.0
	_check(Story.current() == "ch1_end", "reached the end of Chapter 1 (%.0fs)" % t)
	_check(GameState.has_flag("ch1_complete"), "Chapter 1 complete card shown")
	_check(_order_ok(), "every step played, in order")
	_check(_place_of("ch1_s9") == "junkyard", "went to the junkyard for Scene 9")
	_check(_place_of("ch1_s19") == "luckys", "met Dante at Lucky's for Scene 19")
	_check(_place_of("ch1_s20") == "vega_garage", "went to Vega's garage for Scene 20")
	_check(_place_of("ch1_s21") == "reggies_shop", "back at the shop to lay low")
	# (junkyard_open is set by Scene 9's gameplay, checked in night_test.)
	for f in ["has_truck", "hud_on", "open_for_business", "heat_on", "paid_rob",
			"bay2_open", "after_hours", "big_job", "sign_fixed"]:
		_check(GameState.has_flag(f), "flag " + f)
	_check(not GameState.is_input_locked(), "player has control at the end")
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(1 if failures else 0)


# ================================================================ acting like a player
## Taps through whatever the screen is asking for right now.
func _drive(game: Node) -> void:
	var d: Director = game.director
	if d.dialogue_box().is_open():
		d.dialogue_box().advance()
	var phone: Node = d.get("_phone")
	if phone and (phone.get("_ring_layer") as CanvasItem).visible:
		phone.call("_on_answer")
	var button := game.find_child("DoorButton", true, false) as Interactable
	if button and not button.is_queued_for_deletion():
		button.used.emit(null)
	var dress := game.call("level_node", "Dressing") as ShopDressing
	if dress and dress.cert_spot2 and dress.cert_spot2.enabled and GameState.has_item("certificate2"):
		dress.cert_spot2.hang("certificate2")
	if Time.get_ticks_msec() >= _next_tap:
		_next_tap = Time.get_ticks_msec() + 300
		_follow_tutorial(game)


func _follow_tutorial(game: Node) -> void:
	var office := game.get_node_or_null("Office") as Office
	if office == null:
		return
	if not office.is_menu_open():
		if office.desk and office.desk.enabled and GameState.has_flag("clock_on") \
				and not GameState.has_flag("office_open") and Story.current() == "ch1_s10":
			(game.call("level_node", "TapController") as TapController).handle_tap(OfficeDesk.SPOT)
		return
	var target: String = office.menu._coach_target
	var b := office.menu.find_child(target, true, false) as BaseButton if target != "" else null
	if b and not b.disabled:
		b.pressed.emit()
	elif target == "" and not Story.current() == "ch1_s10":
		office.menu.queue_free()


## Between scenes: do what a player would do to get the next one going (earn, buy, wait, go).
func _play_along(game: Node) -> void:
	var d: Director = game.director
	if d.is_running() or GameState.is_input_locked() or Screens.is_busy():
		return
	var step := Story.current()
	match step:
		"ch1_g1":   # buy the lift, lights and door
			for u in ["lift", "lights", "door"]:
				_buy(u)
		"ch1_s11":
			if not Story._condition("morning"):
				Clock.sleep()
		"ch1_g2":
			_buy("tire_machine")
		"ch1_s13":
			if GameState.respect < Economy.RESPECT_FOR_DANTE:
				GameState.add_respect(Economy.RESPECT_FOR_DANTE - GameState.respect)
			_night()
		"ch1_s17":
			if GameState.money < Economy.ROB_LOAN:
				GameState.add_money(Economy.ROB_LOAN - GameState.money + 300, "test")
			if Clock.hour() < 17:
				Clock.set_time(17, 30)
		"ch1_s18":
			GameState.stats["engine_jobs"] = maxi(GameState.stat("engine_jobs"), Economy.ENGINE_JOBS_FOR_AFTER_HOURS)
			_night()
		"ch1_s19":
			GameState.stats["after_hours_jobs"] = maxi(GameState.stat("after_hours_jobs"), Economy.AFTER_HOURS_JOBS_FOR_BIG_JOB)
			_night()
			if GameState.level_id != "luckys" and Locations.is_unlocked("luckys") and Locations.why_closed("luckys") == "":
				Locations.travel("luckys")   # like taking the truck there


func _buy(id: String) -> void:
	if Economy.upgrade_owned(id):
		return
	var cost := int(Economy.UPGRADES[id].cost)
	if GameState.money < cost:
		GameState.add_money(cost - GameState.money, "test")
	GameState.spend(cost, "upgrade")
	GameState.set_flag("upgrade:" + id)
	EventBus.upgrade_bought.emit(id)


func _night() -> void:
	if not (Clock.hour() >= 22 or Clock.hour() < 2):
		Clock.set_time(22, 15)


# ================================================================ helpers
func _game() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("play_story_step") else null


func _place_of(step: String) -> String:
	# The place you were when the step AFTER it began is where it played.
	for i in _seen.size() - 1:
		if _seen[i][0] == step:
			return String(_seen[i + 1][1])
	return ""


func _order_ok() -> bool:
	var want: Array = []
	var on := false
	for s in Story.FLOW:
		if s[0] == "ch1_s8":
			on = true
		elif on:
			want.append(s[0])
	var got: Array = _seen.map(func(e): return e[0])
	if got != want:
		print("   steps seen: ", got)
	return got == want


func _shot(step: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/output/chapter_%s.png" % step)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("   ", "ok  " if ok else "FAIL", " ", what)

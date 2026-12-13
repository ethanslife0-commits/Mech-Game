extends Node
## Plays the night missions by themselves and checks them (mini-games play themselves):
##   - a free junkyard run: the level builds, every part / hiding spot / the exit can be
##     walked to, guards see you in their light but not hidden or behind a stack, noise
##     brings a guard over, loot is added, heat only rises after "heat_on", caught works
##   - Scene 9 and Scene 20 played to the end with real taps (TapController.handle_tap)
## Needs a window for the screenshots (tests/output/night_*.png):
##   godot --path . --resolution 1280x720 res://tests/night_test.tscn
## Never touches the real save (saving is off).

var failures := 0
var _shots := {}
var _chase_restarts := 0


func _ready() -> void:
	GameState.saving_enabled = false
	MiniGames.auto = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	_fresh_game()
	# "-- s20" (after the scene path) runs one part only, while working on it.
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or only.has("free"):
		await _free_run_early()
		await _free_run_heat()
	if only.is_empty() or only.has("s9"):
		await _scene9()
	if only.is_empty() or only.has("s20"):
		await _scene20()
	Engine.time_scale = 1.0
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


func _fresh_game() -> void:
	GameState.new_game()
	GameState.player_name = "Tester"
	GameState.set_flag("hud_on")
	GameState.set_flag("junkyard_open")
	GameState.set_flag("has_truck")
	GameState.money = 500
	Clock.set_time(23, 0)


# ================================================================ free run, early game
func _free_run_early() -> void:
	print("-- free junkyard run (before heat)")
	GameState.story_step = "ch1_g1"
	GameState.set_flag("request:radiator", {"from": "rob", "pay_min": 200, "pay_max": 280, "extra": ""})
	await _load("junkyard")
	var yard := _level() as JunkyardLevel
	_check(yard != null, "the junkyard level loads")
	if yard == null:
		return
	var m := yard.mission
	await _until(func(): return m.walk_area.is_walk_ready, 5.0)
	_check(m.active and yard.free_run, "a free run starts when no story mission is on")
	_check(m.loot_spots.size() == Economy.JUNKYARD_LOOT_CARS, "%d wrecks have parts" % Economy.JUNKYARD_LOOT_CARS)
	var ids: Array = m.loot_spots.map(func(s): return s.loot_id)
	_check(ids.has("radiator"), "the requested radiator is on a wreck (%s)" % str(ids))
	_check(not ids.has("catalytic_converter"), "no catalytic converter before after-hours")
	_check(m.guards.size() == 1, "one guard early on")
	_check(GameState.stat("night_runs") == 1, "night_runs counted")
	await _wait(0.6)
	await _shot("free_start")

	# Everything can be walked to from the start.
	var start := m.player_feet()
	for s in m.loot_spots:
		_check(m.path_length(start, s.get_interact_position()) < INF, "can walk to the %s" % s.part_name())
	for h in m.hiding_spots:
		_check(m.path_length(start, h.get_interact_position()) < INF, "can walk to hiding spot %s" % h.name)
	var inside := JunkyardLevel.GAP + Vector2(0, -60)
	_check(m.path_length(inside, JunkyardLevel.GAP + Vector2(0, 30)) < INF, "can walk out through the fence gap")
	for c in JunkyardLevel.LOOT_CARS:
		_check(m.path_length(start, c + Vector2(0, 18)) < INF, "can reach the wreck at %s" % str(c))

	# --- sight: in the beam = seen; hidden or behind a stack = not seen.
	var g := m.guards[0]
	g.scripted = true
	g.global_position = Vector2(700, 560)
	g.look_angle = 0.0
	m.player.global_position = Vector2(860, 566)
	_check(g.sees_player(), "a guard sees you standing in his light")
	m.player.global_position = Vector2(700, 760)
	_check(not g.sees_player(), "...but not off to the side of the beam")
	var pile := yard.piles[1]
	g.global_position = pile.get_interact_position() + Vector2(-150, 0)
	g.look_angle = 0.0
	m.player.global_position = pile.get_interact_position()
	_check(g.sees_player(), "standing next to the tire pile in his light, you're seen")
	m.toggle_hide(pile)
	_check(m.player_hidden() and not g.sees_player(), "hidden in the tire pile, you're not")
	await _wait(0.3)
	await _shot("hidden")
	m.unhide()
	g.global_position = Vector2(650, 600)
	g.look_angle = -PI / 2
	m.player.global_position = Vector2(650, 360)
	_check(not g.sees_player(), "behind a stack of cars, you're not seen")
	m.player.global_position = Vector2(470, 520)
	g.global_position = Vector2(470, 330)
	g.look_angle = PI / 2
	_check(g.sees_player(), "in the open walkway, you are")

	# --- the meter fills, he spots you: before heat_on, no heat.
	g.scripted = false
	g.route = _route(Vector2(700, 600))
	g.global_position = Vector2(700, 600)
	g.reset_calm()
	g.look_angle = 0.0
	m.player.global_position = Vector2(820, 604)
	m.player.stop()
	await _until(func(): return g.state == NightGuard.State.ALERT, 3.0)
	_check(g.state == NightGuard.State.ALERT, "standing in his light, he spots you")
	_check(GameState.heat == 0, "no heat before heat_on")
	await _wait(0.2)
	await _shot("spotted")

	# --- noise: a guard who can't see you comes to check.
	m.ghost = true
	g.route = _route(Vector2(1000, 330))
	g.global_position = Vector2(1000, 330)
	g.reset_calm()
	await _wait(0.2)
	var noise_at := Vector2(720, 330)
	m.make_noise(noise_at, 400.0)
	await _wait(0.1)
	_check(g.state == NightGuard.State.SUSPICIOUS, "a noise makes the guard suspicious")
	var d0 := g.global_position.distance_to(noise_at)
	await _wait(1.0)
	await _shot("noise")
	_check(g.global_position.distance_to(noise_at) < d0 - 30.0, "he walks over to check the noise")
	m.make_noise(Vector2(200, 300), 150.0)
	await _wait(0.1)

	# --- loot: tap a part, the mini-game plays, it's yours.
	var spot := m.loot_spots[0]
	m.player.global_position = spot.get_interact_position() + Vector2(0, 30)
	var tap := _tap_controller()
	tap.handle_tap(spot.global_position + Vector2(0, -20))
	await _until(func(): return spot.taken, 60.0)   # the real mini-game plays itself first
	var info := spot.info()
	_check(spot.taken and GameState.has_loot(spot.loot_id), "tapping a wreck takes its part (%s)" % spot.loot_id)
	var value := int(GameState.loot.back().value) if not GameState.loot.is_empty() else -1
	_check(value >= int(info.value_min) and value <= int(info.value_max), "loot value in range ($%d)" % value)
	_check(m.run_loot.size() == 1, "counted in tonight's loot")
	await _wait(0.4)
	await _shot("loot")

	# --- caught: tonight's loot is gone, you wake up at the shop.
	m.ghost = false
	var day := GameState.day
	var took := spot.loot_id
	g.global_position = m.player_feet() + Vector2(10, 0)
	g.radio_alert(m.player_feet())
	await _until(func(): return _level() is not JunkyardLevel and _level() != null, 12.0)
	_check(not GameState.has_loot(took), "caught: the part you took is gone")
	_check(GameState.heat == 0, "caught early: still no heat")
	_check(GameState.day == day + 1 and Clock.hour() == 7, "you wake up the next morning")
	_check(GameState.level_id == "reggies_shop", "back at the shop")


# ================================================================ free run with heat
func _free_run_heat() -> void:
	print("-- free junkyard run (heat on)")
	GameState.set_flag("heat_on")
	GameState.flags.erase("request:radiator")
	Clock.set_time(23, 0)
	await _load("junkyard")
	var yard := _level() as JunkyardLevel
	var m := yard.mission
	await _until(func(): return m.walk_area.is_walk_ready, 5.0)
	_check(m.guards.size() == 2, "two guards once heat is on")
	await _wait(1.0)
	var g := m.guards[0]
	g.route = _route(Vector2(700, 600))
	g.global_position = Vector2(700, 600)
	g.reset_calm()
	g.look_angle = 0.0
	m.guards[1].scripted = true
	m.guards[1].global_position = Vector2(1450, 1080)
	m.player.global_position = Vector2(830, 604)
	await _until(func(): return g.state == NightGuard.State.ALERT, 3.0)
	_check(GameState.heat == Economy.SPOTTED_HEAT, "spotted: heat +%d (now %d)" % [Economy.SPOTTED_HEAT, GameState.heat])
	_check(GameState.has_flag("spotted_once") and GameState.has_flag("seen:first_spotted"), "Scene 15 flags set")
	await _wait(0.5)
	await _shot("scene15")
	# Hide out of sight and he gives up eventually; then walk out through the fence.
	m.ghost = true
	await _wait(0.5)
	var tap := _tap_controller()
	m.player.global_position = Vector2(300, 1080)
	m.player.stop()
	await _wait(0.2)
	tap.handle_tap(JunkyardLevel.GAP + Vector2(0, 40))
	await _until(func(): return _level() is not JunkyardLevel and _level() != null, 15.0)
	_check(GameState.level_id == "reggies_shop", "leaving through the fence ends the run at the shop")
	_check(GameState.stat("night_runs") == 2, "second run counted")


# ================================================================ Scene 9
func _scene9() -> void:
	print("-- Scene 9")
	_fresh_game()
	GameState.flags.erase("junkyard_open")
	GameState.flags.erase("has_truck")
	GameState.story_step = "ch1_s9"
	Clock.set_time(22, 0)
	await _load("junkyard")
	var yard := _level() as JunkyardLevel
	_check(yard != null and not yard.free_run, "Scene 9 runs the junkyard as a story mission")
	Engine.time_scale = 2.0
	_shots.clear()
	var ok := await _drive_story("ch1_s9", 150.0, _tick_s9)
	Engine.time_scale = 1.0
	_check(ok, "Scene 9 plays to the end")
	_check(GameState.has_loot("exhaust"), "got the exhaust")
	var v := GameState.take_loot("exhaust")
	_check(v >= 250 and v <= 330, "exhaust worth $250-330 ($%d)" % v)
	GameState.add_loot("exhaust", v)
	_check(GameState.has_flag("junkyard_open") and GameState.has_flag("has_truck"), "junkyard and truck unlocked")
	_check(Story.current() == "ch1_s10", "the story moves on to Scene 10")
	_check(GameState.heat == 0, "no heat in the tutorial")


# ================================================================ Scene 20
func _scene20() -> void:
	print("-- Scene 20")
	await _wait(1.5)
	_fresh_game()
	GameState.set_flag("heat_on")
	GameState.story_step = "ch1_s20"
	Clock.set_time(23, 30)
	await _load("vega_garage")
	var lot := _level() as VegaGarageLevel
	_check(lot != null, "Vega's garage loads")
	if lot == null:
		return
	await _until(func(): return lot.mission.walk_area.is_walk_ready, 5.0)
	_check(lot.mission.walk_area.is_walk_ready, "the walk area is ready")
	var from := VegaGarageLevel.GAP + Vector2(0, -30)
	for id in lot.parts:
		_check(lot.mission.path_length(from, lot.parts[id].get_interact_position()) < INF, "can walk to the %s on the show car" % id)
	for h in lot.mission.hiding_spots:
		_check(lot.mission.path_length(from, h.get_interact_position()) < INF, "can walk to hiding spot %s" % h.name)
	var money := GameState.money
	_shots.clear()
	Engine.time_scale = 2.0
	var peak := [0]
	var track := func(h: int) -> void: peak[0] = maxi(peak[0], h)
	EventBus.heat_changed.connect(track)
	var ok := await _drive_story("ch1_s20", 400.0, _tick_s20)
	EventBus.heat_changed.disconnect(track)
	Engine.time_scale = 1.0
	_check(ok, "Scene 20 plays to the end (escaped in the chase, %d chase restart(s))" % _chase_restarts)
	_check(peak[0] >= 100, "heat maxed out")   # (Scene 21 then cools it while you lay low)
	_check(GameState.money == money + 3000, "Dante paid $3,000")
	_check(Story.current() == "ch1_s21", "the story moves on to Scene 21")


## Screenshots during Scene 9: sneaking, and the flashlight passing over your hiding spot.
func _tick_s9(step: String) -> void:
	var yard := _level() as JunkyardLevel
	if yard == null:
		return
	if step == "goal" and not _shots.has("sneak"):
		_shots["sneak"] = true
		await _shot("s9_sneak")
	if yard.mission.player_hidden() and not _shots.has("hide"):
		_shots["hide"] = true
		await _wait(2.2)
		await _shot("s9_light_pass")


## Scene 20: guards can't see you while sneaking (that's tested in the junkyard), only in
## the chase. Screenshots inside, at the alarm, in the chase and during Dante's call.
func _tick_s20(_step: String) -> void:
	var lot := _level() as VegaGarageLevel
	if lot == null:
		return
	var scene: Object = _director().current_scene if _director() else null
	if scene and "chase_restarts" in scene:
		_chase_restarts = int(scene.get("chase_restarts"))
	var m := lot.mission
	m.ghost = not m.chase_mode
	if m.active and not m.chase_mode and lot.parts.sensors.taken and not _shots.has("inside"):
		_shots["inside"] = true
		await _shot("s20_inside")
	if m.chase_mode and m.active and not _shots.has("chase") and m.player_feet().x < 290.0:
		_shots["chase"] = true
		await _shot("s20_chase")


## Plays a story step with taps: advances dialogue, answers the phone, and taps the current
## goal marker (a part, a hiding spot, the way out) whenever the player is standing still.
## on_tick gets "goal" while there's a goal to walk to, for screenshots.
func _drive_story(step: String, timeout: float, on_tick: Callable) -> bool:
	var t := 0.0
	var tap_cd := 0.0
	while Story.current() == step and t < timeout:
		await get_tree().process_frame
		var dt := get_process_delta_time() / maxf(0.01, Engine.time_scale)
		t += dt
		tap_cd -= dt
		var d := _director()
		if d == null:
			continue
		if d.dialogue_box().is_open():
			await _dialogue_shot(d)
			d.dialogue_box().advance()
			d.dialogue_box().advance()
			await _wait(0.15)
			continue
		if d._phone.is_ringing():
			d._phone._on_answer()
			continue
		var level := _level()
		var m: NightMission = level.get("mission") if level else null
		if m == null or GameState.is_input_locked() or tap_cd > 0.0:
			continue
		var goal := _goal_marker(m)
		if goal == null:
			continue
		await on_tick.call("goal")
		if m.player.is_moving() and not m.chase_mode:
			continue
		tap_cd = 0.8
		_tap_controller().handle_tap(goal.global_position + Vector2(0, -16))
	await on_tick.call("end")
	if Story.current() == step:
		print("   (still on %s after %ds; screenshot night_stuck_%s)" % [step, int(t), step])
		await _shot("stuck_" + step)
	await _until(func(): return _level() != null and Story.current() != step and not Screens.is_busy(), 10.0)
	return Story.current() != step


## Screenshot a few dialogue moments (the alarm, the guard by the tire pile, Dante's call).
func _dialogue_shot(d: Director) -> void:
	var level := _level()
	var m: NightMission = level.get("mission") if level else null
	var key := ""
	if m and m.lights_up:
		key = "s20_alarm"
	if level is VegaGarageLevel and (level as VegaGarageLevel).truck.position.x < 0.0:
		key = "s20_phone"
	if level is JunkyardLevel and m and m.player_hidden():
		key = "s9_guard_line"
	if key == "" or _shots.has(key):
		return
	_shots[key] = true
	await _wait(0.6)
	await _shot(key)


func _goal_marker(m: NightMission) -> MissionMarker:
	for c in m.overlay.get_children():
		if c is MissionMarker and (c as MissionMarker).kind == MissionMarker.Kind.GOAL and not c.is_queued_for_deletion():
			return c
	return null


# ================================================================ helpers
## A one-point route: the guard stands there and looks around.
func _route(p: Vector2) -> Array[Vector2]:
	var r: Array[Vector2] = [p]
	return r


func _load(level_id: String) -> void:
	GameState.level_id = level_id
	GameState.player_position = null
	get_tree().change_scene_to_file(Screens.GAME)
	await _wait(0.3)
	await _until(func(): return _level() != null and _level().get("mission") != null, 5.0)
	await _wait(0.5)


func _level() -> Node:
	var s := get_tree().current_scene
	if s == null or not s.has_method("level_node"):
		return null
	return s.get("level")


func _director() -> Director:
	var s := get_tree().current_scene
	return s.get("director") as Director if s else null


func _tap_controller() -> TapController:
	return _level().get_node("TapController") as TapController


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while t < timeout and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(0.01, Engine.time_scale)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return   # nothing is drawn without a window, so there's no frame to wait for
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/output/night_%s.png" % name)


func _check(ok: bool, what: String) -> void:
	print("   ", "ok  " if ok else "FAIL", " ", what)
	if not ok:
		failures += 1

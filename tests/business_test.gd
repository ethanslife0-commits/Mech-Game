extends Node
## Plays the shop loop like a player: Scene 12 (the first customer, start to finish), then a
## shop day with real taps through the TapController: fair, high, haggled and low quotes,
## a job with missing parts, an odd job (its story scene fires), the apprentice doing a job
## in Bay 2, a reload with a car still in the bay, and a police cruiser rolling by.
## Mini-games play themselves (MiniGames.auto).
##   godot --headless --path . res://tests/business_test.tscn
##   godot --path . --resolution 1280x720 res://tests/business_test.tscn   (also saves
##   screenshots to tests/output/biz_*.png)

var failures := 0
var game: Node
var biz: ShopBusiness
var tap: TapController
var player: Player
var shots := false
## How the "player" answers the screens that come up: price to offer, which choice to pick.
var plan := {}
var finished_jobs: Array = []
var _shot_done := {}


func _ready() -> void:
	GameState.saving_enabled = false
	MiniGames.auto = true
	shots = DisplayServer.get_name() != "headless"
	seed(12)
	EventBus.job_finished.connect(func(id: String, paid: int, q: float): finished_jobs.append([id, paid, q]))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	await _scene_12()
	await _shop_day()
	Engine.time_scale = 1.0
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(1 if failures else 0)


# ================================================================ Scene 12
func _scene_12() -> void:
	print("SCENE 12: first customer")
	await _start_game("ch1_s12", {"stock": {}, "money": 100})
	var money0 := GameState.money
	plan = {"prices": [95, 45]}   # too high first (the tutorial pushes back), then fair
	Engine.time_scale = 3.0
	var t := 0.0
	while Story.current() == "ch1_s12" and t < 240.0:
		_drive()
		_tap_whatever_wants_it()
		if not _shot_done.has("s12_arrive") and _first_visit() and _first_visit().state == CustomerVisit.State.WAIT_TALK:
			await _shot("s12_arrive")
		await get_tree().process_frame
		t += get_process_delta_time() / Engine.time_scale
	_check(Story.current() == "ch1_g2", "Scene 12 finished, the tire machine goal is next (%.0fs)" % t)
	_check(GameState.money == money0 + 45, "paid the agreed $45 (money %d -> %d)" % [money0, GameState.money])
	_check(GameState.stat("jobs_done") == 1, "one job done")
	_check(GameState.stock_of("oil") == 2 and GameState.stock_of("oil_filter") == 2,
		"starter kit given and one oil + filter used (oil %d, filter %d)" % [GameState.stock_of("oil"), GameState.stock_of("oil_filter")])
	_check(GameState.respect > 0, "an honest first job earned respect (%d)" % GameState.respect)
	_check(int(GameState.prices.get("oil_change", 0)) == 45, "the price is remembered for next time")
	await _until(func(): return biz.visits.is_empty(), 20.0)
	_check(biz.visits.is_empty(), "the first customer drove off")
	_check(not GameState.is_input_locked(), "player has control after")


# ================================================================ a shop day
func _shop_day() -> void:
	print("SHOP DAY")
	finished_jobs.clear()
	await _start_game("ch1_g2", {
		"stock": {"oil": 5, "oil_filter": 5, "plug_kit": 0, "wiper_blades": 2, "washer_fluid": 3, "tire_new": 8},
		"money": 300, "respect": 10, "flags": ["odd_jobs", "bay2_open"],
	})
	Engine.time_scale = 6.0

	# 1. Fair price: accepted, worked, paid.
	print(" fair quote")
	var r0 := GameState.respect
	var v := await _serve("oil_change", {}, {"prices": [45]}, true)
	_check(v != null and finished_jobs.size() == 1 and finished_jobs[0][0] == "oil_change", "oil change finished (job_finished fired)")
	var paid: int = finished_jobs[0][1] if not finished_jobs.is_empty() else 0
	_check(paid >= 45 and paid <= 50, "paid $45 (plus any tip): $%d" % paid)
	_check(GameState.money == 300 + paid, "money went up by what they paid")
	_check(GameState.stock_of("oil") == 4 and GameState.stock_of("oil_filter") == 4, "used one oil and one filter")
	_check(GameState.respect > r0, "fair price and good work built respect (%d -> %d)" % [r0, GameState.respect])
	_check(GameState.stat("jobs_done") == 1, "jobs_done counted")

	# 2. Way too high: they walk, and word gets around.
	print(" gouging quote")
	r0 = GameState.respect
	var m0 := GameState.money
	v = await _serve("wiper_replace", {}, {"prices": [200]}, false)
	_check(GameState.money == m0 and GameState.respect == r0 - 1, "turned down, no money, respect -1 (%d -> %d)" % [r0, GameState.respect])
	_check(GameState.stock_of("wiper_blades") == 2, "no wiper blades used")

	# 3. A bit high: they counter, you take the counter.
	print(" haggle")
	m0 = GameState.money
	var count0 := finished_jobs.size()
	v = await _serve("oil_change", {}, {"prices": [60], "choice": 0}, true)
	var got: int = finished_jobs.back()[1] if finished_jobs.size() > count0 else -1
	_check(v != null and v.price < 60 and v.price >= 45, "haggled down to their counter ($%d)" % (v.price if v else -1))
	_check(got >= v.price and GameState.money == m0 + got, "paid the counter-offer ($%d)" % got)

	# 4. Cheap: happily accepted.
	print(" low quote")
	m0 = GameState.money
	v = await _serve("tire_rotation", {}, {"prices": [15]}, true)
	_check(v != null and v.price == 15 and GameState.money >= m0 + 15, "cheap rotation done for $15")

	# 5. Missing parts: the car waits in the bay until you restock.
	print(" missing parts")
	v = await _serve("tire_plug", {}, {"prices": [25]}, false, true)
	_check(v != null and v.state == CustomerVisit.State.IN_BAY, "car waits in the bay")
	await _tap_car(v)
	await _wait(1.0)
	_check(v.state == CustomerVisit.State.IN_BAY and v.car.bubble.kind == "part", "no plugs: job didn't start, red bubble shows")
	await _shot("biz_07_missing_part")
	GameState.add_stock("plug_kit", 2)
	count0 = finished_jobs.size()
	await _finish(v)
	_check(finished_jobs.size() == count0 + 1 and GameState.stock_of("plug_kit") == 1, "restocked, plugged, paid")

	# 6. Reload with a car in the bay: it's still there afterwards.
	print(" reload mid-job")
	v = await _serve("fluid_refill", {}, {"prices": [20]}, false, true)
	_check(v != null and v.state == CustomerVisit.State.IN_BAY, "car in the bay before reload")
	ShopRecords.save_visits(biz.visits)
	await _restart_game()
	_check(biz.visits.size() == 1 and biz.visits[0].state == CustomerVisit.State.IN_BAY, "after reload the car is still in the bay")
	if biz.visits.size() == 1:
		count0 = finished_jobs.size()
		await _finish(biz.visits[0])
		_check(finished_jobs.size() == count0 + 1, "finished the job after the reload")

	# 7. An odd job: Story plays its intro scene, Dante's job pays the fixed price, heat goes up.
	print(" odd job")
	var heat0 := GameState.heat
	m0 = GameState.money
	v = await _serve("odd_crazy", {}, {}, true)
	_check(GameState.has_flag("seen:first_odd_job:crazy"), "the odd job's story scene fired")
	_check(GameState.money >= m0 + Economy.fair_price("odd_crazy"), "paid the agreed $%d (plus any tip)" % Economy.fair_price("odd_crazy"))
	_check(GameState.heat == heat0 + 1, "heat went up (%d -> %d)" % [heat0, GameState.heat])

	# 8. The apprentice does an oil change in Bay 2.
	print(" apprentice")
	GameState.employees = [{"id": "tony", "role": "apprentice", "name": "Tony", "wage": Economy.APPRENTICE_WAGE}]
	biz.refresh_staff()
	_check(biz.apprentice != null, "the apprentice showed up")
	count0 = finished_jobs.size()
	var jobs0 := GameState.stat("jobs_done")
	v = await _serve("oil_change", {"bay": 2}, {"prices": [45], "choice": 1}, false, true)
	_check(v != null and v.lane == 1, "the car went to Bay 2")
	await _tap_car(v)
	await _until(func(): return v.state == CustomerVisit.State.APPRENTICE, 10.0)
	_check(v.state == CustomerVisit.State.APPRENTICE, "handed to the apprentice")
	await _until(func(): return biz.apprentice.mode == Apprentice.Mode.WORKING, 15.0)
	await _shot("biz_08_apprentice")
	await _until(func(): return v.state == CustomerVisit.State.READY, 60.0)
	_check(v.state == CustomerVisit.State.READY, "the apprentice finished it (quality %.2f)" % v.quality)
	await _tap_person(v)
	await _until(func(): return not biz.visits.has(v), 30.0)
	_check(finished_jobs.size() == count0 + 1 and GameState.stat("jobs_done") == jobs0 + 1, "apprentice's job paid and counted")

	# 9. A walk-in from the day's schedule, quoted at the fair price.
	print(" walk-in")
	GameState.flags["biz_schedule"] = {"day": GameState.day, "times": [GameState.minute]}
	await _until(func(): return not biz.visits.is_empty(), 20.0)
	_check(not biz.visits.is_empty() and biz.visits[0].drop_line != "", "a walk-in pulled in: \"%s\"" % (biz.visits[0].drop_line if not biz.visits.is_empty() else ""))
	if not biz.visits.is_empty():
		v = biz.visits[0]
		v.mood = 0.0
		count0 = finished_jobs.size()
		plan = {"prices": [v.fair_price()]}
		await _until(func(): return v.state == CustomerVisit.State.WAIT_TALK, 30.0)
		await _tap_person(v)
		await _until(func(): return v.state == CustomerVisit.State.IN_BAY or not biz.visits.has(v), 40.0)
		for k in v.missing_parts():
			GameState.add_stock(k, v.missing_parts()[k])
		if biz.visits.has(v):
			await _finish(v)
		_check(finished_jobs.size() == count0 + 1, "walk-in's %s done" % v.job_name())

	# 10. Four new tires: sold at your shelf price plus putting them on.
	print(" tire sale")
	var tires := biz.make_visit("tire_install", {}, 0)
	tires.tire_sale = true
	tires.count = 4
	tires.drop_line = BizLines.DROP_OFF[8][0]
	tires.mood = 0.0
	plan = {"prices": [tires.fair_price()]}
	biz.arrive(tires)
	await _until(func(): return tires.state == CustomerVisit.State.WAIT_TALK, 40.0)
	m0 = GameState.money
	# (The random walk-in before may have sold tires too, so count from here.)
	GameState.add_stock("tire_new", 8 - GameState.stock_of("tire_new"))
	await _tap_person(tires)
	await _until(func(): return tires.state == CustomerVisit.State.IN_BAY, 40.0)
	await _finish(tires)
	_check(GameState.stock_of("tire_new") == 4, "four new tires came off the shelf")
	_check(GameState.money >= m0 + tires.fair_price(), "sold for $%d" % tires.fair_price())

	# 11. After hours (Scene 18 sends him "now", at midnight): no plates, heat, counted.
	print(" after hours")
	Clock.set_time(23, 30)
	GameState.set_flag("after_hours")
	GameState.add_stock("blank_plate", 1)
	heat0 = GameState.heat
	var ah0 := GameState.stat("after_hours_jobs")
	v = await _serve("vin_change", {"cast": "after_hours", "car": "no_plates", "now": true}, {}, true)
	_check(v != null and v.cast_id == "after_hours" and v.model == "no_plates", "the no-plates car came in at night")
	_check(GameState.stat("after_hours_jobs") == ah0 + 1 and GameState.heat == heat0 + 12, "after-hours job counted, heat +12")
	Clock.set_time(17, 0)

	# 12. Heat: a cruiser rolls by.
	print(" police")
	GameState.heat = 55
	_check(PolicePatrol.chance(55) > 0.0 and PolicePatrol.chance(30) == 0.0, "cops only show up with heat")
	player.global_position = Vector2(700, 960)
	biz.police.roll_by()
	await _wait(0.2)
	_check(biz.police.is_passing(), "a police cruiser is rolling by")
	await _until(func(): return absf(biz.police.get_node("PoliceCruiser").center.x - 700.0) < 120.0, 20.0)
	await _shot("biz_10_police")

	# 13. Quiet: no arrivals while a story scene runs.
	biz.set_quiet(true)
	GameState.flags["biz_schedule"] = {"day": GameState.day, "times": [GameState.minute]}
	await _wait(3.0)
	_check(biz.visits.is_empty(), "nobody arrives while it's quiet")
	biz.set_quiet(false)


# ================================================================ serving one customer
## Sends a customer in and does everything up to the point asked:
## to_bay_only = stop once the car's in the bay; otherwise work it and get paid
## (finish=false stops after the quote, for turned-down quotes).
func _serve(job: String, opts: Dictionary, answers: Dictionary, finish: bool, to_bay_only := false) -> CustomerVisit:
	plan = answers.duplicate(true)
	var before := biz.visits.size()
	biz.queue_customer(job, opts)
	await _until(func(): return biz.visits.size() > before, 20.0)
	if biz.visits.size() <= before:
		_check(false, "%s customer arrived (visits %d, queue %s, scene running %s, quiet %s, free play %s, %s, locks %s)" % [
			job, biz.visits.size(), str(ShopRecords.queue()), game.director.is_running(), biz._quiet,
			Story.free_play(), Clock.time_text(), str(GameState._input_locks)])
		return null
	var v: CustomerVisit = biz.visits.back()
	v.mood = 0.0
	await _until(func(): return v.state == CustomerVisit.State.WAIT_TALK, 40.0)
	_check(v.state == CustomerVisit.State.WAIT_TALK, "%s customer is waiting in the lot with a !" % job)
	await _shot("biz_01_waiting")
	await _tap_person(v)
	await _until(func(): return v.state in [CustomerVisit.State.IN_BAY, CustomerVisit.State.LEAVING], 60.0)
	if to_bay_only or v.state == CustomerVisit.State.LEAVING:
		if v.state == CustomerVisit.State.LEAVING:
			await _until(func(): return not biz.visits.has(v), 30.0)
		return v
	await _shot("biz_05_in_bay")
	if finish:
		await _finish(v)
	return v


## Work the car and collect the money.
func _finish(v: CustomerVisit) -> void:
	await _tap_car(v)
	await _until(func(): return v.state == CustomerVisit.State.FINISHING, 30.0)
	await _wait(0.6)
	await _shot("biz_06_finishing")
	await _until(func(): return v.state == CustomerVisit.State.READY, 90.0)
	_check(v.state == CustomerVisit.State.READY, "%s is ready" % v.job_name())
	await _shot("biz_07_ready_to_pay")
	await _tap_person(v)
	await _until(func(): return not biz.visits.has(v), 40.0)


func _tap_person(v: CustomerVisit) -> void:
	if v.person == null:
		return
	tap.handle_tap(v.person.global_position + Vector2(0, -30))
	await _until(func(): return biz._busy or GameState.is_input_locked(), 15.0)
	await _until(func(): return not biz._busy and not GameState.is_input_locked(), 60.0)


func _tap_car(v: CustomerVisit) -> void:
	tap.handle_tap(v.car.center)
	await _wait(0.3)
	await _until(func(): return not player.is_moving(), 15.0)
	await _until(func(): return not biz._busy and not GameState.is_input_locked(), 60.0)


# ================================================================ acting like a player
## Each frame: tap through dialogue, answer the quote screen and choices from the plan.
func _drive() -> void:
	if biz == null or not is_instance_valid(biz):
		return
	var d: Director = game.director
	var phone: Node = d.get("_phone")
	if phone and phone.get("_ring_layer") and (phone.get("_ring_layer") as CanvasItem).visible:
		phone.call("_on_answer")
	var ui := biz.ui_root()
	for c in ui.get_children():
		if c is QuoteUI and not c.has_meta("answered") and c.modulate.a > 0.99:
			c.set_meta("answered", true)
			_answer_quote(c)
			return
		if c is ChoicePopup and not c.has_meta("answered"):
			c.set_meta("answered", true)
			_answer_choice(c)
			return
	if d.dialogue_box().is_open():
		d.dialogue_box().advance()


func _answer_quote(ui: QuoteUI) -> void:
	await _shot("biz_03_quote")
	var prices: Array = plan.get("prices", [ui.price])
	var p: int = prices.pop_front() if prices.size() > 1 else prices[0]
	# The step buttons, like a thumb would: big steps, then small ones.
	var guard := 0
	while ui.price != p and guard < 200:
		guard += 1
		var diff := p - ui.price
		var step := ui._big if absi(diff) >= ui._big else ui._small
		if absi(diff) < ui._small:
			ui._set_price(p)
			break
		ui.press("Step%+d" % (step if diff > 0 else -step))
	ui.press("Offer")


func _answer_choice(c: ChoicePopup) -> void:
	await _shot("biz_04_choice")
	await _wait(0.3)
	c.choose(int(plan.get("choice", 0)))


## Scene 12 helper: tap whichever customer or car has a bubble asking for it.
func _tap_whatever_wants_it() -> void:
	if GameState.is_input_locked() or player.is_moving():
		return
	for v in biz.visits:
		if v.person and v.person.bubble.visible and v.person.bubble.kind in ["talk", "pay"]:
			tap.handle_tap(v.person.global_position + Vector2(0, -30))
			return
		if v.car and v.car.bubble.visible and v.car.bubble.kind == "work":
			if not _shot_done.has("s12_in_bay"):
				_shot("s12_in_bay")
			tap.handle_tap(v.car.center)
			return


func _first_visit() -> CustomerVisit:
	return biz.visits[0] if not biz.visits.is_empty() else null


# ================================================================ setup
func _start_game(step: String, setup: Dictionary) -> void:
	await _free_game()
	GameState.new_game()
	GameState.player_name = "Tester"
	GameState.story_step = step
	for f in ["hud_on", "clock_on", "has_truck", "upgrade:lift", "upgrade:lights", "upgrade:door",
			"open_for_business", "ch1_named_shop", "ch1_shop_clean"] + setup.get("flags", []):
		GameState.set_flag(f)
	for j in ShopDressing.JUNK:
		GameState.set_flag("clean:" + String(j[0]))
	for w in ShopDressing.WEBS:
		GameState.set_flag("clean:" + String(w[0]))
	GameState.set_flag("clean:workbench")
	GameState.money = int(setup.get("money", 0))
	GameState.respect = int(setup.get("respect", 0))
	for k in setup.get("stock", {}):
		GameState.stock[k] = int(setup.stock[k])
	GameState.minute = 8 * 60
	# No random walk-ins unless a check asks for one.
	GameState.flags["biz_schedule"] = {"day": GameState.day, "times": []}
	await _load_game()


## Like a reload: the same data, a fresh game screen.
func _restart_game() -> void:
	await _free_game()
	await _load_game()


func _load_game() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(game)
	# Story looks for the game as the current scene (to play side scenes).
	get_tree().current_scene = game
	await get_tree().process_frame
	biz = game.get_node("Business") as ShopBusiness
	tap = game.level_node("TapController") as TapController
	player = game.level_node("Actors/Player") as Player
	await _wait(1.0)


func _free_game() -> void:
	biz = null
	if game and is_instance_valid(game):
		get_tree().current_scene = self
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


# ================================================================ helpers
func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while t < timeout and not cond.call():
		_drive()
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(0.01, Engine.time_scale)


func _wait(s: float) -> void:
	var t := 0.0
	while t < s:
		_drive()
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(0.01, Engine.time_scale)


func _shot(name: String) -> void:
	if not shots or _shot_done.has(name):
		return
	_shot_done[name] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/output/%s.png" % name)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("   ", "ok  " if ok else "FAIL", " ", what)

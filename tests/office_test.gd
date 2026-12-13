extends Node
## Tests the office desk menus, the shop upgrades on the map, Scene 10's inventory tutorial
## and Lucky's Pit Stop, with real taps (mouse events pushed into the viewport).
## Screenshots need a window (not --headless):
##   godot --path . --resolution 1280x720 res://tests/office_test.tscn
##   godot --path . --resolution 1600x720 res://tests/office_test.tscn
## Screenshots go to tests/output/office_*_<width>.png and luckys_*_<width>.png.
## Never touches the real save (saving is turned off).

var failures := 0
var game: Node
var office: Office
var _tutorial_done := false


func _ready() -> void:
	GameState.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	_run.call_deferred()


func _run() -> void:
	_fresh_state()
	await _load_game()
	office = game.get_node("Office") as Office
	_check(office != null and office.is_in_group("office"), "game added the Office")
	_check(office.lights._dark.visible, "garage is dim before the lights upgrade")
	_check(not office.lift.visible and office.tire_machine == null, "lift and tire machine not there yet")
	_check(office.shelves.is_empty(), "no shelves until you buy them")
	await _overview("office_garage_before")

	await _menu_and_upgrades()
	await _parts_prices_jobs_sell_staff()
	await _inventory_tutorial()
	await _luckys()

	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


func _fresh_state() -> void:
	GameState.new_game()
	GameState.player_name = "Tester"
	# Free play after the chapter, so no story scene starts by itself in the middle.
	GameState.story_step = "ch1_end"
	GameState.money = 10000
	for f in ["hud_on", "ch1_shop_clean", "office_open", "loan_rob", "can_hire", "odd_jobs",
			"after_hours", "heat_on", "has_truck", "luckys_open"]:
		GameState.set_flag(f)
	for c in Story.CALLS:
		GameState.set_flag("called:" + c[0])


func _load_game() -> void:
	if game:
		game.queue_free()
		await get_tree().process_frame
	game = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(game)
	# Story only plays scenes and events on the game screen.
	get_tree().current_scene = game
	await _wait(1.2)


# ================================================================ office
func _menu_and_upgrades() -> void:
	# Walk to the desk and tap it, like a player.
	await _tap_world(OfficeDesk.SPOT)
	await _until(func() -> bool: return office.is_menu_open(), 12.0)
	_check(office.is_menu_open(), "tapping the desk opens the office menu")
	_check(GameState.is_input_locked(), "menu locks world taps")
	await _wait(0.4)
	await _shot("office_menu_upgrades")

	for id in ["lights", "lift", "door", "tire_machine"]:
		if not office.is_menu_open():
			office.open_menu("upgrades")
			await _wait(0.3)
		var before := GameState.money
		await _tap_named("Buy_" + id)        # first tap arms it
		await _tap_named("Buy_" + id)        # second tap confirms
		if id == "lift" or id == "tire_machine":
			await _place_it(id)
		await _until(func() -> bool: return not GameState.is_input_locked(), 10.0)
		_check(Economy.upgrade_owned(id), "bought " + id)
		_check(GameState.money == before - int(Economy.UPGRADES[id].cost), "%s cost %d" % [id, Economy.UPGRADES[id].cost])
		if id == "lights":
			await _wait(0.3)
			await _shot("office_shop_lit")
	_check(not office.lights._dark.visible, "lights: garage not dim any more")
	_check(office.lift.visible and Placeables.lift_bay() == 0, "lift is in Bay 1 (Bay 2 is still boarded up)")
	_check(office.lift.position == Placeables.BAY_SLOTS[0], "lift sits on the Bay 1 car spot")
	_check(office.tire_machine != null and office.tire_machine.visible, "tire machine is placed")
	_check(not _in_lanes(office.tire_machine), "tire machine is out of the car lanes")

	# Equipment: buy a tire rack, turn it, place it.
	office.open_menu("upgrades")
	await _wait(0.3)
	var cash := GameState.money
	await _tap_named("Buy_shelf_tires")
	await _until(func() -> bool: return get_tree().current_scene.find_child("BuildMode", true, false) != null, 5.0)
	var b := get_tree().current_scene.find_child("BuildMode", true, false) as BuildMode
	await _tap_named("Build_Rotate")
	_check(b != null and b.rot != 0, "Rotate turns it (to %d)" % (b.rot if b else -1))
	_check(b != null and b._fits(), "after turning, it slides to a spot where it fits")
	await _tap_named("Build_Place")
	await _until(func() -> bool: return not GameState.is_input_locked(), 10.0)
	_check(GameState.money == cash - 150 and office.shelves.size() == 1, "bought and placed a tire rack ($150)")
	_check(not _in_lanes(office.shelves[0]), "the rack is out of the car lanes")
	_check(_no_overlaps(), "nothing placed overlaps")
	GameState.add_stock("oil", 12)
	GameState.add_stock("tire_used", 5)
	GameState.add_stock("brake_pads", 6)
	office.set_lift_raised(true)
	_check(office.is_lift_raised() and (get_tree().get_first_node_in_group("lift") as Lift).raised, "lift raises")
	await _wait(1.8)
	await _overview("office_garage_after")
	office.set_lift_raised(false)
	GameState.stock = {}
	GameState.add_stock("oil", 0)


## In build mode: check a bad spot is refused, then place it where it starts (a good spot).
func _place_it(id: String) -> void:
	await _until(func() -> bool: return get_tree().current_scene.find_child("BuildMode", true, false) != null, 5.0)
	var b := get_tree().current_scene.find_child("BuildMode", true, false) as BuildMode
	_check(b != null and b.id == id, "%s: build mode opens" % id)
	if b == null:
		return
	await _wait(1.0)   # let the camera settle over the garage
	await _shot("build_" + id)
	if id == "tire_machine":
		var good := b.cell
		b.point_at(Placeables.BAY_SLOTS[0])
		_check(not b._fits() and (_find("Build_Place") as Button).disabled, "can't put it in a car lane")
		b.point_at(Placeables.feet(good, Placeables.size_of(id, 0)) - Vector2(0, 32))
	_check(b._fits(), "%s: start spot fits" % id)
	await _tap_named("Build_Place")


func _in_lanes(n: Node2D) -> bool:
	for lane in Placeables.BAY_LANES:
		if (lane as Rect2).has_point(n.position + Vector2(0, -4)):
			return true
	return false


func _no_overlaps() -> bool:
	var seen := {}
	for uid in Placeables.all():
		var p: Dictionary = Placeables.all()[uid]
		if Placeables.is_bay_item(String(p.id)):
			continue
		var s := Placeables.size_of(String(p.id), int(p.rot))
		for x in s.x:
			for y in s.y:
				var c := Vector2i(int(p.x) + x, int(p.y) + y)
				if seen.has(c):
					return false
				seen[c] = true
	return true


func _parts_prices_jobs_sell_staff() -> void:
	var menu := office.open_menu("parts")
	await _wait(0.3)
	var money := GameState.money
	await _tap_named("Buy_oil_5")
	_check(GameState.stock_of("oil") == 5 and GameState.money == money - 70, "ordered 5 oil for $70")
	await _tap_named("Buy_tire_new_1")
	_check(GameState.stock_of("tire_new") == 1, "ordered a new tire")
	_check(office.shelves[0].count() == 1, "the tire shelf shows it")
	await _shot("office_menu_parts")

	await _tap_named("Tab_prices")
	var price := GameState.price_of("tire_new")
	await _tap_named("Price_tire_new_up")
	_check(GameState.price_of("tire_new") == price + 5, "raised the new tire price by $5")
	await _tap_named("Price_tire_used_down")
	_check(GameState.price_of("tire_used") == Economy.fair_price("tire_used") - 5, "lowered the used tire price")
	await _shot("office_menu_prices")

	# A part request from Reggie's friend, with a starter from a night run.
	GameState.set_flag("request:starter", {"from": "reggie", "pay_min": 160, "pay_max": 220, "extra": "pie"})
	GameState.add_loot("starter", 155)   # halfway through its 120-190 range: pays 190
	GameState.add_loot("radiator", 200)
	await _tap_named("Tab_jobs")
	await _wait(0.3)
	await _shot("office_menu_jobs")
	money = GameState.money
	await _tap_named("Deliver_starter")
	_check(GameState.money == money + 190, "delivering the starter paid $190")
	_check(GameState.has_item("pie") and GameState.has_flag("delivered:starter") \
		and not GameState.has_flag("request:starter"), "got the pie, request cleared")
	await _tap_named("Take_odd_0")
	var pending: Array = GameState.flags.get(JobOffers.PENDING_FLAG, [])
	var business := get_tree().get_first_node_in_group("shop_business")
	_check(business != null or pending.size() == 1, "took an odd job (queued for the shop)")

	await _tap_named("Tab_sell")
	await _shot("office_menu_sell")
	money = GameState.money
	await _tap_named("Sell_radiator")
	_check(GameState.money == money + 170 and GameState.loot.is_empty(), "sold the radiator for 85% ($170)")

	await _tap_named("Tab_staff")
	await _tap_named("Hire_apprentice")
	_check(Payroll.has_employee("apprentice"), "hired the apprentice")
	await _shot("office_menu_staff")
	await _tap_named("Close")
	await _wait(0.3)
	_check(not office.is_menu_open() and not GameState.is_input_locked(), "X closes the menu and unlocks taps")
	money = GameState.money
	Clock.sleep()
	await _wait(0.2)
	_check(GameState.money == money - Economy.APPRENTICE_WAGE, "wage paid on the new morning")
	_check(menu == null or not is_instance_valid(menu), "menu freed")


func _inventory_tutorial() -> void:
	# Scene 10's situation: the office isn't open yet, little money, nothing in stock.
	GameState.flags.erase("office_open")
	GameState.flags.erase("open_for_business")
	GameState.stock = {}
	GameState.prices = {}
	GameState.money = 300
	office.refresh_desk()
	_check(not office.desk.enabled, "desk is off before the tutorial")
	var d: Director = game.director
	d.release_input()
	_start_tutorial(d)
	await _wait(0.5)
	_check(office.desk.enabled, "tutorial turns the desk on")
	await _tap_world(OfficeDesk.SPOT)
	await _until(func() -> bool: return office.is_menu_open(), 12.0)
	var shots := 0
	var guard := 0
	# Tap whatever the coach points at, like a player following the hints.
	while not _tutorial_done and guard < 40:
		guard += 1
		await _wait(0.25)
		if not office.is_menu_open():
			continue
		var target: String = office.menu._coach_target
		if target == "":
			continue
		if shots < 2 and target.begins_with("Buy_"):
			shots += 1
			await _shot("office_tutorial_%d" % shots)
		await _tap_named(target)
	_check(_tutorial_done, "tutorial finished (%d taps)" % guard)
	_check(GameState.stock_of("oil") >= 1 and GameState.stock_of("oil_filter") >= 1, "tutorial bought oil and filters")
	_check(GameState.stock_of("tire_new") + GameState.stock_of("tire_used") >= 2, "tutorial bought tires")
	_check(GameState.prices.has("tire_used"), "tutorial set a tire price")
	_check(GameState.has_flag("office_open") and office.desk.enabled, "office is open after the tutorial")
	_check(GameState.money >= 0, "money left: $%d" % GameState.money)


func _start_tutorial(d: Director) -> void:
	await office.run_inventory_tutorial(d)
	_tutorial_done = true


# ================================================================ Lucky's
func _luckys() -> void:
	Clock.set_time(22, 0)
	GameState.level_id = "luckys"
	GameState.player_position = null
	GameState.loot = [{"id": "badge", "value": 150}]
	GameState.money = 500
	await _load_game()
	await _wait(1.0)
	var level := game.level as Luckys
	_check(level != null, "Lucky's level loaded")
	if level == null:
		return
	var player := level.get_node("Actors/Player") as Node2D
	_check(player.global_position.distance_to((level.get_node("Start") as Node2D).global_position) < 2.0, "player starts at Start")
	_check(level.crowd.size() >= 8, "crowd is there (%d people)" % level.crowd.size())
	_check(GameState.has_flag("seen:first_visit:luckys"), "first visit reported to Story")
	await _shot("luckys_start")
	# The first visit plays Scene 16 (Rob shows you around); skip it like a player could.
	var d: Director = game.director
	await _until(func() -> bool: return d.is_running(), 5.0)
	d.skip()
	await _until(func() -> bool: return not d.is_running() and not GameState.is_input_locked(), 10.0)
	_check(not GameState.is_input_locked(), "Scene 16 played and handed back control")

	await _tap_world(Vector2(900, 700))
	await _until(func() -> bool: return not (player as Player).is_moving(), 10.0)
	_check(player.global_position.distance_to(Vector2(900, 700)) < 30.0, "walked across the lot")
	await _wait(3.0)
	await _shot("luckys_tables")

	# Talk to someone in the crowd.
	var npc: CrowdNPC = level.crowd[0]
	for c in level.crowd:
		if c.global_position.distance_to(player.global_position) < npc.global_position.distance_to(player.global_position):
			npc = c
	await _tap_world(npc.global_position + Vector2(0, -30))
	await _until(func() -> bool: return _find("TalkCard") != null, 10.0)
	_check(_find("TalkCard") != null, "tapping someone shows a rumor")
	await _wait(0.4)
	await _shot("luckys_talk")
	await _tap_named("Choice_Later")
	await _wait(0.3)

	# The parts guy: buy a used tire, sell a badge at full price.
	await _tap_world(level.dealer.global_position + Vector2(0, -30))
	await _until(func() -> bool: return _find("TalkCard") != null, 12.0)
	await _tap_named("Choice_See_his_stuff")
	await _wait(0.4)
	_check(_find("OfficeMenu") != null, "parts guy opens his menu")
	await _shot("luckys_dealer")
	var used := GameState.stock_of("tire_used")
	await _tap_named("Deal_tire_used_1")
	_check(GameState.stock_of("tire_used") == used + 1, "bought a used tire from the parts guy")
	await _tap_named("Tab_sell")
	var money := GameState.money
	await _tap_named("Sell_badge")
	_check(GameState.money == money + 150, "parts guy pays full price")
	await _tap_named("Close")
	await _wait(0.5)
	_check(not GameState.is_input_locked(), "nothing left locking taps")


# ================================================================ helpers
## A real tap: mouse down and up at a screen position, through the viewport like a finger.
func _tap_at(screen: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = screen
	down.global_position = screen
	get_viewport().push_input(down, true)
	await get_tree().process_frame
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	get_viewport().push_input(up, true)
	await _wait(0.12)


## A tap on the map. TapController reads the real pointer position, which a test can't move
## reliably, so this goes through its test entry point with the same world position.
func _tap_world(p: Vector2) -> void:
	(game.level_node("TapController") as TapController).handle_tap(p)
	await _wait(0.12)


func _tap_named(node_name: String) -> void:
	var c := _find(node_name) as Control
	if c == null:
		_check(false, "button %s is on screen" % node_name)
		return
	# Scroll it into view first, like a player would.
	var p := c.get_parent()
	while p and not p is ScrollContainer:
		p = p.get_parent()
	if p:
		(p as ScrollContainer).ensure_control_visible(c)
		await get_tree().process_frame
		await get_tree().process_frame
	await _tap_at(c.get_global_rect().get_center())


func _find(node_name: String) -> Node:
	return game.get_node("UI").find_child(node_name, true, false)


func _until(cond: Callable, seconds: float) -> void:
	var t := 0.0
	while not cond.call() and t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The whole garage from above (the camera pulls back for the picture, then follows again).
func _overview(shot_name: String) -> void:
	var d: Director = game.director
	await d.cam(Vector2(520, 430), 1.25)
	await _wait(0.2)
	await _shot(shot_name)
	d.cam_release(2.0)


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/output/%s_%d.png" % [shot_name, get_viewport().get_visible_rect().size.x])


func _check(ok: bool, what: String) -> void:
	print("   ", "ok  " if ok else "FAIL", " ", what)
	if not ok:
		failures += 1

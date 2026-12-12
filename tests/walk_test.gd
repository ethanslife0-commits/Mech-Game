extends Node
## Automated check for movement and tapping. Run:
##   godot --path . res://tests/walk_test.tscn
## Add --write-movie tests/output/frame.png --fixed-fps 15 to record frames.

var level: Node
var tap: TapController
var player: Player
var failures := 0
var interacted_with := ""


func _ready() -> void:
	GameState.saving_enabled = false
	GameState.story_step = "ch1_end"   # free play after the chapter: no story scene takes over
	level = load("res://scenes/main.tscn").instantiate()
	add_child(level)
	tap = level.get_node("Level/TapController")
	player = level.get_node("Level/Actors/Player")
	EventBus.interacted.connect(func(obj, _by): interacted_with = obj.name)
	_run.call_deferred()


func _run() -> void:
	# First tap comes right away, before navigation is ready (startup case).
	await _step("tap the lot -> walk there", Vector2(1040, 400), Vector2(1040, 400), 20.0)
	_check(interacted_with == "", "junk can't be used outside the cleanup")
	var map := player.agent.get_navigation_map()
	var wall := Vector2(460, 645)   # the bottom of the wall between the two bays
	_check(NavigationServer2D.map_get_closest_point(map, wall).distance_to(wall) > 20.0, "wall between bays is not walkable")
	var street := Vector2(470, 1040)
	_check(NavigationServer2D.map_get_closest_point(map, street).distance_to(street) > 20.0, "street is not walkable")
	await _step("tap office -> through the front door", Vector2(775, 470), Vector2(775, 470), 20.0)
	# Office -> garage through the side door: the path crosses low, and the stub fades.
	var stub: CanvasItem = level.get_node("Level/Actors/OfficeDoorStub")
	var stub_min := [1.0]   # array so the lambda below can change it
	var door_ys: Array[float] = []
	var track := func():
		stub_min[0] = minf(stub_min[0], stub.modulate.a)
		var f := player.global_position
		if f.x > 684 and f.x < 715:
			if door_ys.is_empty():
				print("   (side door at frame ", Engine.get_process_frames(), ")")
			door_ys.append(f.y)
	get_tree().physics_frame.connect(track)
	await _step("tap garage -> through the side office door", Vector2(400, 300), Vector2(400, 300), 20.0)
	get_tree().physics_frame.disconnect(track)
	_check(not door_ys.is_empty(), "went through the side door")
	if not door_ys.is_empty():
		_check(door_ys.min() > 514 and door_ys.max() < 532, "crossed low in the doorway (y %d to %d)" % [door_ys.min(), door_ys.max()])
	_check(stub_min[0] < 0.7, "doorway wall faded while crossing (lowest alpha %.2f)" % stub_min[0])
	await _step("tap the street -> stop on the sidewalk", Vector2(470, 1050), Vector2(470, 974), 20.0, 12.0)
	# Bay 2 is boarded up: going from just inside it to just outside means walking around.
	var route := NavigationServer2D.map_get_path(map, Vector2(578, 600), Vector2(578, 700), true)
	var route_len := 0.0
	for i in range(1, route.size()):
		route_len += route[i - 1].distance_to(route[i])
	_check(route_len > 250.0, "boarded-up Bay 2 is closed (path around is %d px)" % route_len)
	# Walk from the lot into the garage through a bay: the front wall should fade while
	# the player is in the doorway, the feet should stay inside the opening, and the wall
	# should go solid again after.
	var wall_node: CanvasItem = level.get_node("Level/Actors/GarageFrontWall")
	var frames_node: CanvasItem = level.get_node("Level/Actors/BayFrames")
	var office_wall: CanvasItem = level.get_node("Level/Actors/OfficeFrontWall")
	var min_alpha := 1.0
	var frames_min := 1.0
	var office_min := 1.0
	var feet_ok := true
	tap.handle_tap(Vector2(580, 400))
	await get_tree().physics_frame
	var t := 0.0
	while player.is_moving() and t < 20.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		min_alpha = minf(min_alpha, wall_node.modulate.a)
		frames_min = minf(frames_min, frames_node.modulate.a)
		office_min = minf(office_min, office_wall.modulate.a)
		var f := player.global_position
		if f.y > 560 and f.y < 600 and int(f.y) % 10 == 0:
			print("   (behind front wall at frame ", Engine.get_process_frames(), ")")
		if f.y > 634 and f.y < 652:
			var inside := (f.x > 275 and f.x < 401) or (f.x > 515 and f.x < 641) or (f.x > 770 and f.x < 809)
			if not inside:
				feet_ok = false
				print("   feet in wall at ", f.round())
	for i in 30:
		await get_tree().physics_frame
	print("STEP: walk in through a bay")
	_check(min_alpha < 0.2, "garage wall faded almost all the way (lowest alpha %.2f)" % min_alpha)
	_check(frames_min < 0.4 and frames_min > 0.2, "bay frames faded partway (lowest alpha %.2f)" % frames_min)
	_check(office_min > 0.99, "office wall stayed solid (lowest alpha %.2f)" % office_min)
	_check(feet_ok, "feet stayed inside the doorway")
	_check(wall_node.modulate.a > 0.95, "front wall solid again once inside (alpha %.2f)" % wall_node.modulate.a)
	# Stand behind the garage's front wall, right next to the office.
	await _step("stand behind the garage front wall", Vector2(640, 615), Vector2(640, 615), 20.0)
	for i in 20:
		await get_tree().physics_frame
	print("   (standing behind wall at frame ", Engine.get_process_frames(), ")")
	_check(wall_node.modulate.a < 0.2, "garage wall see-through while behind it")
	_check(office_wall.modulate.a > 0.99, "office wall still solid")
	# Input lock: taps ignored while locked.
	GameState.lock_input("test")
	var before := player.global_position
	tap.handle_tap(Vector2(1100, 300))
	for i in 20:
		await get_tree().physics_frame
	_check(player.global_position.distance_to(before) < 1.0, "locked input ignores taps")
	GameState.unlock_input("test")
	_check(not GameState.is_input_locked(), "unlock works")
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(1 if failures else 0)


func _step(label: String, tap_at: Vector2, expect: Vector2, timeout: float, tolerance := 10.0) -> void:
	print("STEP: ", label)
	var start_ms := Time.get_ticks_msec()
	tap.handle_tap(tap_at)
	await get_tree().physics_frame
	var waited := 0.0
	while player.is_moving() and waited < timeout:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	var pos := player.global_position
	print("   ended at ", pos.round(), " after %.1fs (sim)" % waited)
	_check(not player.is_moving(), "arrived before timeout")
	_check(pos.distance_to(expect) <= tolerance, "ended near %s (off by %.1f)" % [expect, pos.distance_to(expect)])


func _check(ok: bool, what: String) -> void:
	print("   ", "ok   " if ok else "FAIL ", what)
	if not ok:
		failures += 1

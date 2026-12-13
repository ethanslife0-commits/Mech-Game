class_name JunkyardLevel
extends Node2D
## The Carter Falls junkyard at night (docs/CHAPTER1_PLAN.md, Map layouts: Junkyard).
## Builds the props, lights and stealth on top of the map, then either waits for the
## story (Scene 9 drives it) or starts a free junkyard run:
##   - loot on Economy.JUNKYARD_LOOT_CARS of the wrecks (always including parts someone
##     asked for with a "request:<id>" flag); the catalytic converter only after "after_hours"
##   - one guard early; two guards on tighter routes once heat is on
##   - get out through the hole in the fence to go home with what you took
## Positions are the plan's coordinates; the art is drawn to match them.

const MAP_ART := "res://assets/maps/junkyard_base.png"
const SIZE := Vector2(1600, 1200)

const GAP := Vector2(160, 1140)
const TRUCK := Vector2(90, 1170)
const SHACK := Rect2(1300, 120, 220, 180)
const SHACK_DOOR := Vector2(1400, 300)
const RADIO := Vector2(1280, 320)
const FLOODLIGHT := Vector2(1180, 420)
const FLOODLIGHT_RADIUS := 230.0
const DOG_PEN := Rect2(1530, 320, 50, 100)
## Wrecks you can strip. The truck with Rob's exhaust (Scene 9) is the fourth one.
const LOOT_CARS: Array[Vector2] = [Vector2(330, 560), Vector2(650, 820), Vector2(990, 560),
	Vector2(1320, 800), Vector2(520, 300), Vector2(1050, 1050)]
const EXHAUST_TRUCK := Vector2(1320, 800)
const TIRE_PILES: Array[Vector2] = [Vector2(470, 560), Vector2(820, 820), Vector2(1160, 1020)]
const DUMPSTER := Vector2(760, 300)
const CAR_SHELL := Vector2(240, 800)
## Free-run loot: the basic parts. The catalytic converter joins after "after_hours".
const BASIC_LOOT := ["exhaust", "radiator", "starter", "alternator_used", "battery_used", "rims", "tire_used"]

## One guard early: a long loop through the middle of the yard.
const ROUTE_EARLY: Array[Vector2] = [Vector2(1400, 330), Vector2(1200, 580), Vector2(840, 600),
	Vector2(480, 612), Vector2(480, 800), Vector2(980, 800), Vector2(1180, 790), Vector2(1200, 580)]
## After heat is on: the first guard covers the north half, a second one the south half.
const ROUTE_NORTH: Array[Vector2] = [Vector2(1400, 330), Vector2(1200, 590), Vector2(820, 600),
	Vector2(480, 612), Vector2(480, 330), Vector2(1000, 330)]
const ROUTE_SOUTH: Array[Vector2] = [Vector2(600, 1050), Vector2(1000, 1110), Vector2(1450, 1060),
	Vector2(1460, 800), Vector2(1180, 790), Vector2(820, 780), Vector2(480, 800), Vector2(480, 1050)]
## Scene 9's guard: out of the shack and around the floodlight, near Rob's truck.
const ROUTE_TUTORIAL: Array[Vector2] = [Vector2(1400, 330), Vector2(1240, 600), Vector2(1000, 610),
	Vector2(1240, 600)]

var mission: NightMission
var real_art := false
var map_sprite: Sprite2D
var wreck_art: Dictionary = {}   ## Vector2 -> Node2D
var piles: Array[HidingSpot] = []
var free_run := false
var _was_inside := false
var _leaving := false


func _enter_tree() -> void:
	map_sprite = get_node("Map") as Sprite2D
	if ResourceLoader.exists(MAP_ART):
		map_sprite.texture = load(MAP_ART)
		real_art = true
	_add_prop_blockers()


func _ready() -> void:
	(get_node("Blockout") as Node2D).visible = not real_art
	if not real_art:
		_build_blockout()
	mission = NightMission.new()
	mission.name = "Stealth"
	add_child(mission)
	mission.setup(self, real_art)
	for b in _sight_blockers():
		mission.add_block_rect(b)
	_build_props()
	_build_lights()
	_build_radio()
	var truck := Truck.new()
	truck.name = "Truck"
	truck.position = TRUCK
	$Actors.add_child(truck)
	_begin.call_deferred()


## The story runs Scene 9 here; otherwise it's a free run.
func is_story_run() -> bool:
	return Story.kind() == "mission" and Story.option("at") == "junkyard"


func _begin() -> void:
	var game := get_parent()
	mission.attach_hud(game.get_node("UI") as CanvasLayer, not is_story_run())
	if not is_story_run():
		start_free_run()


# ================================================================ free runs
func start_free_run() -> void:
	free_run = true
	GameState.add_stat("night_runs")
	var heat_on := GameState.has_flag("heat_on")
	var loot := pick_loot()
	var cars := LOOT_CARS.duplicate()
	cars.shuffle()
	for i in loot.size():
		var spot := add_wreck_loot(cars[i], loot[i])
		spot.used.connect(_on_loot_used.bind(spot))
	if heat_on:
		mission.add_guard("guard", ROUTE_NORTH, {"walk_speed": 74.0, "wait": 0.9})
		mission.add_guard("guard", ROUTE_SOUTH, {"walk_speed": 70.0, "wait": 1.0})
	else:
		mission.add_guard("guard", ROUTE_EARLY)
	mission.on_caught = _caught_free
	var exit := mission.add_marker(MissionMarker.Kind.EXIT, GAP + Vector2(0, 10), "Way out", 60.0)
	exit.hide_within = 150.0
	mission.start()
	var d := mission.director()
	if d:
		d.cam_release(1.6)
		d.show_hint("Grab the parts (green wrenches) and get out. Double-tap to run: it's loud!")
		get_tree().create_timer(7.0).timeout.connect(_hide_hint_if_running)


func _hide_hint_if_running() -> void:
	if free_run and not _leaving and mission.director():
		mission.director().hide_hint()


## The parts on the wrecks tonight: anything someone asked for, then random basics.
func pick_loot() -> Array[String]:
	var out: Array[String] = []
	for f in GameState.flags:
		var id := String(f)
		if id.begins_with("request:") and Economy.NIGHT_LOOT.has(id.trim_prefix("request:")):
			out.append(id.trim_prefix("request:"))
	var pool: Array = BASIC_LOOT.duplicate()
	if GameState.has_flag("after_hours"):
		pool.append("catalytic_converter")
	pool.shuffle()
	var count := mini(maxi(Economy.JUNKYARD_LOOT_CARS, out.size()), LOOT_CARS.size())
	for id in pool:
		if out.size() >= count:
			break
		if not out.has(id):
			out.append(id)
	out.resize(mini(out.size(), count))
	return out


## Make the wreck at a spot strippable for a part.
func add_wreck_loot(at: Vector2, loot_id: String) -> LootSpot:
	var art: Node2D = wreck_art.get(at)
	if art:
		art.get_parent().remove_child(art)
		art.position = Vector2.ZERO
	var spot := mission.add_loot_spot("car_%d_%d" % [at.x, at.y], loot_id, at, at + Vector2(0, 18), art)
	mission.add_marker(MissionMarker.Kind.LOOT, at, spot.part_name(), 74.0)
	return spot


func _on_loot_used(_by: Node, spot: LootSpot) -> void:
	if spot.taken or not free_run:
		return
	var r: Dictionary = await mission.take_loot(spot, {"difficulty": 0.55 if GameState.has_flag("heat_on") else 0.35})
	var d := mission.director()
	if r.ok and d:
		d.toast("Got: %s ($%d)" % [spot.part_name(), int(r.value)])
	_clear_marker(spot.global_position)


func _clear_marker(at: Vector2) -> void:
	for m in mission.overlay.get_children():
		if m is MissionMarker and (m as MissionMarker).kind == MissionMarker.Kind.LOOT \
				and (m as Node2D).global_position.distance_to(at) < 1.0:
			m.queue_free()


func _physics_process(_delta: float) -> void:
	if not free_run or _leaving or not mission.active:
		return
	var y := mission.player.global_position.y
	if y < GAP.y - 30.0:
		_was_inside = true
	# Back out through the fence = done for the night.
	if _was_inside and y > GAP.y + 16.0:
		_finish_free_run()
	elif Clock.is_shop_hours():
		_finish_free_run()


func _finish_free_run() -> void:
	_leaving = true
	mission.stop()
	GameState.lock_input("night_exit")
	var d := mission.director()
	var total := 0
	for l in mission.run_loot:
		total += int(l.value)
	EventBus.mission_finished.emit("junkyard", "done")
	if d:
		d.hide_hint()
		if Clock.is_shop_hours():
			d.toast("The sun's coming up. Time to go.")
		elif mission.run_loot.is_empty():
			d.toast("Nothing tonight. Better luck next time.")
		else:
			d.toast("Got away with %d part%s ($%d)" % [mission.run_loot.size(),
				"" if mission.run_loot.size() == 1 else "s", total])
		d.walk("player", [TRUCK + Vector2(30, 10)], 120.0, false)
		await get_tree().create_timer(1.4).timeout
		d.sfx("car_door", -3.0)
		await d.fade_out(0.7)
	GameState.unlock_input("night_exit")
	Locations.travel("reggies_shop")


## Caught on a free run: the parts you took tonight are gone, heat (once it exists) goes
## up, and you wake up at the shop the next morning.
func _caught_free(_by: Node) -> void:
	_leaving = true
	GameState.lock_input("caught")
	var d := mission.director()
	var had := mission.run_loot.size()
	mission.lose_run_loot()
	if GameState.has_flag("heat_on"):
		GameState.add_heat(Economy.CAUGHT_HEAT)
		if mission.hud:
			mission.hud.flash_heat(Economy.CAUGHT_HEAT)
	EventBus.mission_finished.emit("junkyard", "caught")
	Audio.play("fail", -2.0, 0.0)
	if d:
		d.hide_hint()
		await d.caption("Caught!", 1.8, "They took back everything you grabbed." if had > 0 else "They threw you out.")
		await d.fade_out(0.8)
	GameState.unlock_input("caught")
	Locations.travel("home")


# ================================================================ Scene 9 helpers
## The truck Rob's buyer paid for, with the exhaust on it.
func exhaust_spot() -> LootSpot:
	for s in mission.loot_spots:
		if s.loot_id == "exhaust" and s.global_position.distance_to(EXHAUST_TRUCK) < 1.0:
			return s
	return add_wreck_loot(EXHAUST_TRUCK, "exhaust")


## The tire pile closest to a point.
func pile_near(p: Vector2) -> HidingSpot:
	var best: HidingSpot = piles[0]
	for h in piles:
		if h.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = h
	return best


# ================================================================ building
## Wrecks, tire piles, the dumpster and the car shell are solid. Their walk-area holes are
## added here (before the walk area builds) from the same positions the props use.
func _add_prop_blockers() -> void:
	var area := get_node("WalkArea")
	var rects: Array[Rect2] = []
	for c in LOOT_CARS:
		rects.append(_car_footprint(c))
	rects.append(_car_footprint(CAR_SHELL))
	for p in TIRE_PILES:
		rects.append(Rect2(p.x - 32, p.y - 18, 64, 18))
	rects.append(Rect2(DUMPSTER.x - 38, DUMPSTER.y - 20, 76, 20))
	for i in rects.size():
		var poly := Polygon2D.new()
		poly.name = "PropBlocker%d" % i
		poly.polygon = NightArt.rect_points(rects[i])
		poly.set_meta("blocker", true)
		area.add_child(poly)


func _car_footprint(c: Vector2) -> Rect2:
	return Rect2(c.x - 58, c.y - 28, 116, 28)


func _sight_blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for child in get_node("WalkArea").get_children():
		if child is Polygon2D and child.has_meta("blocks_sight"):
			var pts: PackedVector2Array = (child as Polygon2D).polygon
			var r := Rect2(pts[0], Vector2.ZERO)
			for p in pts:
				r = r.expand(p)
			out.append(r)
	return out


func _build_props() -> void:
	var actors := $Actors
	var colors := [Color("8a4a3a"), Color("4a6a8a"), Color("6a7a4a"), Color("9a8a5a"), Color("5a5a6a"), Color("7a4a6a")]
	for i in LOOT_CARS.size():
		var c := LOOT_CARS[i]
		var art := _prop_or("wreck_car_%d" % (i % 3 + 1), NightArt.car(colors[i]))
		if c == EXHAUST_TRUCK:
			art = _prop_or("junk_truck", NightArt.car(Color("3f6688"), Vector2(140, 60)))
		art.position = c
		actors.add_child(art)
		wreck_art[c] = art
	for i in TIRE_PILES.size():
		var p := TIRE_PILES[i]
		piles.append(mission.add_hiding_spot("tires%d" % i, p, _prop_or("tire_pile", NightArt.tire_pile()), p + Vector2(0, 14)))
	mission.add_hiding_spot("dumpster", DUMPSTER, _prop_or("dumpster", NightArt.dumpster()), DUMPSTER + Vector2(0, 14))
	var shell := _prop_or("wreck_car_2", NightArt.car(Color("6f6a64"), Vector2(124, 52)))
	if shell is Sprite2D:
		shell.modulate = Color(0.75, 0.72, 0.7)
	mission.add_hiding_spot("shell", CAR_SHELL, shell, CAR_SHELL + Vector2(0, 16), Vector2(130, 80))
	# The floodlight pole and the radio crate.
	var pole := _prop_or("floodlight_pole", _blockout_pole())
	pole.position = FLOODLIGHT
	actors.add_child(pole)
	var crate := _prop_or("radio_crate", _blockout_radio())
	crate.position = RADIO
	actors.add_child(crate)
	if not real_art:
		var shack := _blockout_shack()
		actors.add_child(shack)
	var dog := mission.add_dog(Vector2(1554, 345), Vector2(1554, 410))
	dog.bark_range = 160.0


## The art for a prop if it exists (a sprite standing on its bottom middle), else the blockout.
func _prop_or(name: String, blockout: Node2D) -> Node2D:
	var tex := NightArt.prop(name)
	if tex == null:
		return blockout
	blockout.free()
	var s := Sprite2D.new()
	s.texture = tex
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	return s


func _build_lights() -> void:
	# The floodlight: a big warm-white pool. Stacks throw shadows across it.
	mission.add_light_pool(FLOODLIGHT + Vector2(0, 30), FLOODLIGHT_RADIUS, Color(1.0, 0.96, 0.82), 1.15)
	# The shack's doorway glow.
	mission.add_light_pool(SHACK_DOOR + Vector2(0, 26), 85.0, Color(1.0, 0.82, 0.55), 0.9, false)


## The guard's radio, playing from the crate by the shack (louder as you get closer).
func _build_radio() -> void:
	var path := "res://assets/audio/sfx/loop_radio.wav"
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = (load(path) as AudioStream).duplicate()
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
	var p := AudioStreamPlayer2D.new()
	p.name = "Radio"
	p.stream = stream
	p.bus = "Ambience"
	p.position = RADIO
	p.max_distance = 1100.0
	p.attenuation = 1.6
	p.volume_db = 2.0
	add_child(p)
	p.play()


# ================================================================ blockout
## Until the night map is painted: dirt, fence, tire tracks, the stacks of crushed cars.
func _build_blockout() -> void:
	var b := $Blockout as Node2D
	NightArt.shape(b, NightArt.rect_points(Rect2(Vector2.ZERO, SIZE)), Color("8c7c66"), false)
	# The dirt road outside the fence.
	NightArt.shape(b, NightArt.rect_points(Rect2(0, 1160, SIZE.x, 40)), Color("6e6457"), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# Oil stains and tire tracks.
	for i in 26:
		var c := Vector2(rng.randf_range(80, 1520), rng.randf_range(80, 1120))
		NightArt.shape(b, NightArt.ellipse_points(c, Vector2(rng.randf_range(10, 26), rng.randf_range(5, 11)), 14),
			Color(0.25, 0.22, 0.2, 0.35), false)
	for track in [[Vector2(160, 1140), Vector2(480, 1040), Vector2(1000, 1000), Vector2(1460, 1040)],
			[Vector2(480, 1100), Vector2(480, 520), Vector2(820, 500), Vector2(1240, 540), Vector2(1400, 330)],
			[Vector2(820, 300), Vector2(820, 1080)]]:
		for off in [-9.0, 9.0]:
			var pts := PackedVector2Array()
			for p in track:
				pts.append(p + Vector2(off, off * 0.4))
			NightArt.line(b, pts, Color(0.36, 0.32, 0.28, 0.45), 5.0)
	_blockout_fence(b)
	for child in get_node("WalkArea").get_children():
		if child is Polygon2D and String(child.name).begins_with("Stack"):
			var pts: PackedVector2Array = (child as Polygon2D).polygon
			var r := Rect2(pts[0], pts[2] - pts[0])
			$Actors.add_child(NightArt.car_stack(r, hash(child.name)))
	# The dog pen behind the shack.
	NightArt.shape(b, NightArt.rect_points(DOG_PEN), Color("6e6457"), false)
	NightArt.line(b, NightArt.rect_points(DOG_PEN) + PackedVector2Array([DOG_PEN.position]), Color("a9adb3"), 3.0)


func _blockout_fence(b: Node2D) -> void:
	var wire := Color("a9adb3")
	var inset := 40.0
	var corners := [Vector2(inset, inset), Vector2(SIZE.x - inset, inset), Vector2(SIZE.x - inset, 1160),
		Vector2(GAP.x + 22, 1160)]
	NightArt.line(b, PackedVector2Array(corners), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(GAP.x - 22, 1160), Vector2(inset, 1160), Vector2(inset, inset)]), wire, 4.0)
	# Posts, and the chain-link pattern as a light hatch along the bottom fence.
	var x := inset
	while x <= SIZE.x - inset:
		NightArt.line(b, PackedVector2Array([Vector2(x, inset), Vector2(x, inset - 22)]), NightArt.INK, 4.0)
		if absf(x - GAP.x) > 30.0:
			NightArt.line(b, PackedVector2Array([Vector2(x, 1160), Vector2(x, 1132)]), NightArt.INK, 4.0)
		x += 80.0
	var hx := inset
	while hx < SIZE.x - inset:
		if absf(hx - GAP.x) > 24.0:
			NightArt.line(b, PackedVector2Array([Vector2(hx, 1158), Vector2(hx + 12, 1136)]), Color(wire, 0.6), 1.5)
			NightArt.line(b, PackedVector2Array([Vector2(hx + 12, 1158), Vector2(hx, 1136)]), Color(wire, 0.6), 1.5)
		hx += 12.0
	NightArt.line(b, PackedVector2Array([Vector2(inset, 1136), Vector2(GAP.x - 22, 1136)]), wire, 2.0)
	NightArt.line(b, PackedVector2Array([Vector2(GAP.x + 22, 1136), Vector2(SIZE.x - inset, 1136)]), wire, 2.0)
	# The cut flaps of the hole, bent outward.
	NightArt.line(b, PackedVector2Array([Vector2(GAP.x - 22, 1136), Vector2(GAP.x - 30, 1150)]), wire, 2.5)
	NightArt.line(b, PackedVector2Array([Vector2(GAP.x + 22, 1136), Vector2(GAP.x + 32, 1152)]), wire, 2.5)


func _blockout_shack() -> Node2D:
	var n := NightArt.block(SHACK, 78.0, Color("5b6470"), Color("8b6a4a"))
	var w := SHACK.size.x
	# Door (center of the south face) and a lit window.
	var door_x := SHACK_DOOR.x - SHACK.position.x
	NightArt.shape(n, NightArt.rect_points(Rect2(door_x - 18, -60, 36, 60)), Color("4a3524"))
	NightArt.shape(n, NightArt.rect_points(Rect2(30, -58, 50, 30)), Color("ffd98a"))
	NightArt.line(n, PackedVector2Array([Vector2(55, -58), Vector2(55, -28)]), NightArt.INK, 2.0)
	NightArt.line(n, PackedVector2Array([Vector2(0, -78), Vector2(w, -78)]), NightArt.INK, 3.0)
	return n


func _blockout_pole() -> Node2D:
	var n := Node2D.new()
	NightArt.shape(n, NightArt.rect_points(Rect2(-4, -150, 8, 150)), Color("6a6e74"))
	NightArt.shape(n, PackedVector2Array([Vector2(-22, -168), Vector2(22, -168), Vector2(16, -150), Vector2(-16, -150)]), Color("3a3e44"))
	NightArt.shape(n, NightArt.rect_points(Rect2(-14, -152, 28, 5)), Color("fff3c4"))
	return n


func _blockout_radio() -> Node2D:
	var n := Node2D.new()
	NightArt.shape(n, NightArt.rect_points(Rect2(-21, -22, 42, 22)), Color("8a6a42"))
	NightArt.shape(n, NightArt.rect_points(Rect2(-14, -36, 28, 14)), Color("3a3f48"))
	NightArt.shape(n, NightArt.ellipse_points(Vector2(-6, -29), Vector2(4, 4), 10), Color("1e1e22"))
	NightArt.line(n, PackedVector2Array([Vector2(8, -36), Vector2(16, -52)]), NightArt.INK, 2.0)
	return n

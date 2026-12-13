class_name VegaGarageLevel
extends Node2D
## Marco "Low Life" Vega's private show garage on the night of his car show
## (docs/CHAPTER1_PLAN.md, Map layouts: Marco Vega's garage). Only the story comes here
## (Scene 20). This builds the place: the garage with its show car on the turntable,
## two wall cameras, a guard inside and one in the back lot (with radios), the dog run,
## crates to hide behind, and the alarm. Scene 20's script runs the job and the chase.

const MAP_ART := "res://assets/maps/vega_garage_base.png"
const SIZE := Vector2(1400, 1100)

const BUILDING := Rect2(300, 160, 800, 480)
const ROLL_UP_DOOR := Rect2(600, 618, 200, 22)
const SIDE_DOOR := Vector2(300, 500)
const TURNTABLE := Vector2(700, 380)
const TOOL_CHESTS: Array[Vector2] = [Vector2(380, 260), Vector2(1020, 260)]
const CAMERAS: Array[Vector2] = [Vector2(360, 190), Vector2(1040, 190)]
const GUARD_BOOTH := Rect2(1150, 700, 140, 120)
const DOG_RUN := Rect2(1320, 660, 70, 340)
const LOADING_DOCK := Rect2(1100, 520, 200, 120)
const GATE := Vector2(1300, 1060)
const GAP := Vector2(220, 1040)
const TRUCK := Vector2(160, 1060)
## Crates to hide in: the side yard by the door, and two in the back lot.
const CRATES: Array[Vector2] = [Vector2(96, 560), Vector2(560, 860), Vector2(900, 760)]

## The three parts on the show car, in the order the story takes them: where each is
## on the car, and where you stand to work on it.
const PARTS := {
	"sensors": {"at": Vector2(700, 404), "stand": Vector2(700, 466), "minigame_difficulty": 0.8},
	"grille": {"at": Vector2(790, 380), "stand": Vector2(836, 384), "minigame_difficulty": 0.85},
	"badge": {"at": Vector2(610, 380), "stand": Vector2(564, 384), "minigame_difficulty": 0.9},
}

## Inside: slow laps around the show car. Outside: the back lot and the side yard.
const ROUTE_INSIDE: Array[Vector2] = [Vector2(1000, 585), Vector2(420, 585), Vector2(440, 300), Vector2(960, 300)]
const ROUTE_OUTSIDE: Array[Vector2] = [Vector2(1100, 860), Vector2(700, 700), Vector2(250, 700),
	Vector2(200, 480), Vector2(250, 700), Vector2(620, 960), Vector2(1100, 960)]

var mission: NightMission
var real_art := false
var show_car: Node2D
var parts: Dictionary = {}   ## part id -> LootSpot
var inside_guard: NightGuard
var outside_guard: NightGuard
var truck: Truck
var _south_wall: Node2D
var _alarm_lights: Array[PointLight2D] = []
var _alarm_t := 0.0
var _alarm_on := false
var _calm_tint := Color.WHITE


func _enter_tree() -> void:
	var map := get_node("Map") as Sprite2D
	if ResourceLoader.exists(MAP_ART):
		map.texture = load(MAP_ART)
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
	mission.radios = true
	_build_walls()
	_build_props()
	_build_lights()
	truck = Truck.new()
	truck.name = "Truck"
	truck.position = TRUCK
	$Actors.add_child(truck)
	_begin.call_deferred()


func _begin() -> void:
	mission.attach_hud(get_parent().get_node("UI") as CanvasLayer, false)
	if Story.kind() == "mission" and Story.option("at") == "vega_garage":
		return
	# Nobody comes here outside the story: back to the shop.
	Locations.travel("reggies_shop")


## Guards, cameras and the dog. Called by Scene 20 when the job starts.
func spawn_security() -> void:
	inside_guard = mission.add_guard("security", ROUTE_INSIDE, {"walk_speed": 58.0, "wait": 1.3, "range": 240.0,
		"chase_speed": 150.0})
	outside_guard = mission.add_guard("security", ROUTE_OUTSIDE, {"walk_speed": 66.0, "wait": 1.0, "range": 260.0,
		"chase_speed": 152.0})
	mission.add_camera(CAMERAS[0], deg_to_rad(62.0), 0.55, 330.0)
	var c2 := mission.add_camera(CAMERAS[1], deg_to_rad(118.0), 0.55, 330.0)
	c2.sweep_seconds = 7.0
	mission.add_dog(Vector2(DOG_RUN.get_center().x, DOG_RUN.position.y + 20), Vector2(DOG_RUN.get_center().x, DOG_RUN.end.y - 20))


## The alarm: every light slams on, red lights spin, you're lit wherever you are.
func set_alarm(on: bool) -> void:
	_alarm_on = on
	mission.lights_up = on
	if on:
		_calm_tint = mission.dark.color
	var tw := create_tween()
	tw.tween_property(mission.dark, "color", Color(0.8, 0.66, 0.7) if on else _calm_tint, 0.25)
	for l in _alarm_lights:
		l.visible = on


func _process(delta: float) -> void:
	if _alarm_on:
		_alarm_t += delta
		for i in _alarm_lights.size():
			_alarm_lights[i].energy = 0.25 + 0.65 * maxf(0.0, sin(_alarm_t * 7.0 + i * 1.7))
	# The blockout's south wall goes see-through while you're behind it.
	if _south_wall:
		var p := mission.player.global_position
		var behind := BUILDING.has_point(p) and p.y > 540.0
		_south_wall.modulate.a = move_toward(_south_wall.modulate.a, 0.3 if behind else 1.0, delta * 5.0)


# ================================================================ building
func _add_prop_blockers() -> void:
	var area := get_node("WalkArea")
	var i := 0
	for c in CRATES:
		var poly := Polygon2D.new()
		poly.name = "CrateBlocker%d" % i
		poly.polygon = NightArt.rect_points(_crate_footprint(c))
		poly.set_meta("blocker", true)
		area.add_child(poly)
		i += 1


func _crate_footprint(c: Vector2) -> Rect2:
	return Rect2(c.x - 36, c.y - 26, 72, 26)


## Walls block sight and throw light shadows. The roll-up door is shut (a wall too).
func _build_walls() -> void:
	var b := BUILDING
	var t := 22.0
	var walls: Array[Rect2] = [
		Rect2(b.position.x, b.position.y, b.size.x, 52),                       # back wall + shelves
		Rect2(b.position.x, b.position.y, t, SIDE_DOOR.y - 28 - b.position.y),  # west, above the door
		Rect2(b.position.x, SIDE_DOOR.y + 28, t, b.end.y - SIDE_DOOR.y - 28),   # west, below the door
		Rect2(b.end.x - t, b.position.y, t, b.size.y),                          # east
		Rect2(b.position.x, b.end.y - t, b.size.x, t),                          # south (door shut)
	]
	for w in walls:
		mission.add_blocker(NightArt.rect_points(w))
	mission.add_block_rect(GUARD_BOOTH)
	mission.add_block_rect(LOADING_DOCK)
	for c in CRATES:
		mission.add_blocker(NightArt.rect_points(_crate_footprint(c).grow_individual(0, 30, 0, 0)),
			NightArt.rect_points(_crate_footprint(c).grow(-8)))
	# The show car body blocks sight across the turntable.
	mission.add_blocker(NightArt.rect_points(Rect2(TURNTABLE.x - 84, TURNTABLE.y - 26, 168, 40)), PackedVector2Array())


func _build_props() -> void:
	var actors := $Actors
	# The turntable (on the floor) and the show car on it.
	if not real_art:
		var tt := Node2D.new()
		tt.position = TURNTABLE
		NightArt.shape(tt, NightArt.ellipse_points(Vector2.ZERO, Vector2(118, 70), 40), Color("b8bcc4"))
		NightArt.shape(tt, NightArt.ellipse_points(Vector2.ZERO, Vector2(100, 58), 40), Color("d8dce4"), false)
		$Blockout.add_child(tt)
	show_car = _prop_or("lowrider_show_car", NightArt.car(Color("b0204a"), Vector2(180, 62), false))
	show_car.position = TURNTABLE + Vector2(0, 24)
	actors.add_child(show_car)
	for id in PARTS:
		var p: Dictionary = PARTS[id]
		var spot := mission.add_loot_spot(id, id, p.at, p.stand, null, Vector2(70, 60))
		spot.enabled = false
		parts[id] = spot
	for c in TOOL_CHESTS:
		var chest := _prop_or("tool_chest", _blockout_chest())
		chest.position = c + Vector2(0, 8)
		actors.add_child(chest)
	var shelf := _prop_or("trophy_shelf", _blockout_trophies())
	shelf.position = Vector2(700, 212)
	actors.add_child(shelf)
	for i in CRATES.size():
		var c := CRATES[i]
		mission.add_hiding_spot("crates%d" % i, c, _prop_or("loading_dock_crates", NightArt.crates(72.0)), c + Vector2(0, 16))
	if not real_art:
		_south_wall = _blockout_south_wall()
		actors.add_child(_south_wall)
		var booth := NightArt.block(GUARD_BOOTH, 64.0, Color("4a5060"), Color("707a86"))
		NightArt.shape(booth, NightArt.rect_points(Rect2(20, -54, 60, 26)), Color("ffd98a"))
		actors.add_child(booth)
		var dock := NightArt.block(LOADING_DOCK, 40.0, Color("6a6e74"), Color("55595f"))
		actors.add_child(dock)
	var booth_sprite := NightArt.prop("guard_booth")
	if booth_sprite:
		var s := Sprite2D.new()
		s.texture = booth_sprite
		s.offset = Vector2(0, -booth_sprite.get_height() / 2.0)
		s.position = Vector2(GUARD_BOOTH.get_center().x, GUARD_BOOTH.end.y)
		actors.add_child(s)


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
	# Show lights on the car: warm and bright. (No shadows: the light hangs right over it.)
	mission.add_light_pool(TURNTABLE, 190.0, Color(1.0, 0.9, 0.75), 1.0, false)
	# A lamp over the side door, and the booth's yard light.
	mission.add_light_pool(SIDE_DOOR + Vector2(-30, 10), 80.0, Color(1.0, 0.85, 0.6), 1.0, false)
	mission.add_light_pool(Vector2(1180, 880), 150.0, Color(0.85, 0.92, 1.0), 1.0)
	# Alarm lights: red, spinning, off until the alarm.
	for p in [Vector2(700, 230), Vector2(420, 560), Vector2(980, 560), Vector2(300, 700), Vector2(800, 900)]:
		var l := PointLight2D.new()
		l.texture = NightArt.pool_texture()
		l.texture_scale = 2.4
		l.color = Color(1.0, 0.15, 0.1)
		l.position = p
		l.visible = false
		add_child(l)
		_alarm_lights.append(l)


# ================================================================ blockout
func _build_blockout() -> void:
	var b := $Blockout as Node2D
	# Asphalt outside, the road past the back fence.
	NightArt.shape(b, NightArt.rect_points(Rect2(Vector2.ZERO, SIZE)), Color("6d7177"), false)
	NightArt.shape(b, NightArt.rect_points(Rect2(0, 1046, SIZE.x, 54)), Color("4f5357"), false)
	for x in range(80, 1300, 160):
		NightArt.line(b, PackedVector2Array([Vector2(x, 760), Vector2(x, 840)]), Color(0.9, 0.9, 0.85, 0.35), 4.0)
	# The polished checker floor.
	var floor := Rect2(BUILDING.position + Vector2(22, 52), BUILDING.size - Vector2(44, 74))
	NightArt.shape(b, NightArt.rect_points(floor), Color("e8e4dc"), false)
	var tile := 40.0
	var y := floor.position.y
	var row := 0
	while y < floor.end.y:
		var x := floor.position.x + (tile if row % 2 == 1 else 0.0)
		while x < floor.end.x:
			var r := Rect2(x, y, minf(tile, floor.end.x - x), minf(tile, floor.end.y - y))
			NightArt.shape(b, NightArt.rect_points(r), Color("2a2a30"), false)
			x += tile * 2.0
		y += tile
		row += 1
	# Back wall (brick red) and the side walls' tops.
	NightArt.shape(b, NightArt.rect_points(Rect2(BUILDING.position, Vector2(BUILDING.size.x, 52))), Color("8a3a32"))
	NightArt.shape(b, NightArt.rect_points(Rect2(BUILDING.position, Vector2(22, BUILDING.size.y))), Color("5a5560"))
	NightArt.shape(b, NightArt.rect_points(Rect2(BUILDING.end.x - 22, BUILDING.position.y, 22, BUILDING.size.y)), Color("5a5560"))
	# The side door, open a crack.
	NightArt.shape(b, NightArt.rect_points(Rect2(SIDE_DOOR.x - 4, SIDE_DOOR.y - 28, 30, 56)), Color("3a2a20"))
	# Fences: the lot's back fence (with the gap and the gate) and the dog run.
	var wire := Color("a9adb3")
	NightArt.line(b, PackedVector2Array([Vector2(40, 1040), Vector2(GAP.x - 20, 1040)]), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(GAP.x + 20, 1040), Vector2(GATE.x - 50, 1040)]), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(GATE.x + 50, 1040), Vector2(1390, 1040), Vector2(1390, 640)]), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(GATE.x - 50, 1040), Vector2(GATE.x + 50, 1040)]), Color("d0a040"), 6.0)
	NightArt.line(b, PackedVector2Array([Vector2(40, 640), Vector2(40, 1040)]), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(40, 400), Vector2(40, 640)]), wire, 4.0)
	NightArt.line(b, PackedVector2Array([Vector2(DOG_RUN.position.x, DOG_RUN.position.y), Vector2(DOG_RUN.position.x, DOG_RUN.end.y)]), wire, 3.0)
	NightArt.shape(b, NightArt.rect_points(DOG_RUN.grow(-4)), Color("5c6066"), false)


func _blockout_south_wall() -> Node2D:
	var n := Node2D.new()
	n.position = Vector2(BUILDING.position.x, BUILDING.end.y)
	var w := BUILDING.size.x
	NightArt.shape(n, NightArt.rect_points(Rect2(0, -48, w, 48)), Color("9a4a40"))
	var door_x := ROLL_UP_DOOR.position.x - BUILDING.position.x
	NightArt.shape(n, NightArt.rect_points(Rect2(door_x, -46, ROLL_UP_DOOR.size.x, 46)), Color("8e949c"))
	for i in 5:
		NightArt.line(n, PackedVector2Array([Vector2(door_x + 4, -40 + i * 8), Vector2(door_x + ROLL_UP_DOOR.size.x - 4, -40 + i * 8)]),
			Color("5c6268"), 2.0)
	return n


func _blockout_chest() -> Node2D:
	var n := Node2D.new()
	NightArt.shape(n, NightArt.rect_points(Rect2(-35, -44, 70, 44)), Color("c0392b"))
	for i in 4:
		NightArt.line(n, PackedVector2Array([Vector2(-30, -36 + i * 9), Vector2(30, -36 + i * 9)]), NightArt.INK, 2.0)
	return n


func _blockout_trophies() -> Node2D:
	var n := Node2D.new()
	NightArt.shape(n, NightArt.rect_points(Rect2(-360, -10, 720, 10)), Color("6b4423"))
	for i in 14:
		var x := -330.0 + i * 50.0
		NightArt.shape(n, PackedVector2Array([Vector2(x - 8, -30), Vector2(x + 8, -30), Vector2(x + 4, -18), Vector2(x - 4, -18)]), Color("f1c40f"))
		NightArt.shape(n, NightArt.rect_points(Rect2(x - 5, -18, 10, 8)), Color("d4a752"))
	return n

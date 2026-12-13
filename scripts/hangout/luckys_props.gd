class_name LuckysProps
extends RefCounted
## Builds the things standing around Lucky's lot (positions from docs/CHAPTER1_PLAN.md):
## the food truck, picnic tables, street cars with their hoods up, the old canopy posts,
## the jukebox and the parts guy's tarp. Each uses its art from assets/props2 if it's been
## drawn, otherwise a blockout. Solid things cut holes in the walk area, and every place
## people gather adds hangout spots.

const FOOD_TRUCK := Vector2(1150, 300)
const TABLES := [Vector2(700, 560), Vector2(900, 600), Vector2(1100, 560)]
const CARS := [Vector2(300, 650), Vector2(520, 720), Vector2(1150, 760)]
const CAR_COLORS := [Color("8bc34a"), Color("8e44ad"), Color("c0392b")]
const POSTS := [Vector2(640, 240), Vector2(960, 240), Vector2(640, 330), Vector2(960, 330)]
const JUKEBOX := Vector2(420, 412)
const TARP := Vector2(150, 548)
## Where the parts guy stands, and where you stand to talk to him.
const DEALER_AT := Vector2(150, 484)
const DEALER_TALK := Vector2(150, 584)

var actors: Node2D
var walk: WalkArea
var spots := HangoutSpots.new()
var jukebox: Interactable


func _init(actors_node: Node2D, walk_area: WalkArea) -> void:
	actors = actors_node
	walk = walk_area


func build() -> void:
	_food_truck()
	for i in TABLES.size():
		_table(TABLES[i], i)
	for i in CARS.size():
		_car(CARS[i], i)
	for p in POSTS:
		_post(p)
	_jukebox()
	_tarp()
	# Hanging out on the old pump island.
	spots.add(Vector2(760, 296), Vector2(840, 296), "island")
	spots.add(Vector2(840, 296), Vector2(760, 296), "island")
	spots.add(Vector2(800, 270), Vector2(800, 320), "island")
	walk.rebuild()


func _prop(node_name: String, feet: Vector2) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.position = feet
	actors.add_child(n)
	return n


## Cut a solid footprint (world rect) out of the walk area.
func _block(r: Rect2) -> void:
	var p := Polygon2D.new()
	p.set_meta("blocker", true)
	p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	walk.add_child(p)


func _food_truck() -> void:
	var feet := FOOD_TRUCK + Vector2(0, 40)
	var n := _prop("FoodTruck", feet)
	var tex := Blockout.art("food_truck")
	if tex:
		Blockout.standing_sprite(n, tex)
	var b := Blockout.holder(n)
	b.visible = tex == null
	Blockout.box(b, Rect2(-110, -80, 220, 80), 110, Color("f4e3c1"), Color("2f9e8f"))
	Blockout.rect(b, Rect2(66, -100, 34, 30), Color("2a3550"))
	var window := Blockout.rect(b, Rect2(-74, -96, 118, 44), Color("ffcf6e"))
	window.modulate = Luckys.unlit()
	for i in 7:
		Blockout.rect(b, Rect2(-82 + i * 20, -112, 20, 14), UIStyle.RED if i % 2 == 0 else UIStyle.CREAM, false)
	Blockout.rect(b, Rect2(-82, -54, 134, 6), Color("8a8f99"))
	for x in [-80, 72]:
		Blockout.rect(b, Rect2(x, -8, 28, 10), Color("1e161a"), false)
	_block(Rect2(FOOD_TRUCK + Vector2(-110, -40), Vector2(220, 80)))
	for x in [-50, 0, 50]:
		spots.add(feet + Vector2(x, 40 + absf(x) * 0.2), feet + Vector2(x * 0.5, 0), "truck")


func _table(at: Vector2, i: int) -> void:
	var n := _prop("PicnicTable%d" % (i + 1), at + Vector2(0, 30))
	var tex := Blockout.art("picnic_table")
	if tex:
		Blockout.standing_sprite(n, tex)
	var b := Blockout.holder(n)
	b.visible = tex == null
	# Seen from above: a bench, the plank table top, another bench. Low, so only a thin
	# edge of each shows.
	var wood := Color("9a7444")
	Blockout.box(b, Rect2(-56, -58, 112, 10), 8, wood.darkened(0.08))
	Blockout.box(b, Rect2(-62, -44, 124, 30), 12, wood)
	for y in [-46, -36]:
		Blockout.rect(b, Rect2(-60, y, 120, 2), wood.darkened(0.3), false)
	Blockout.box(b, Rect2(-56, -10, 112, 10), 8, wood.darkened(0.08))
	# Food and drinks on the table.
	Blockout.rect(b, Rect2(-40, -52, 18, 10), Color("f4f1ea"))
	Blockout.rect(b, Rect2(10, -54, 8, 11), Color("c0392b"))
	Blockout.rect(b, Rect2(26, -52, 8, 11), Color("27ae60"))
	_block(Rect2(at + Vector2(-62, -30), Vector2(124, 60)))
	var g := "table%d" % i
	spots.add(at + Vector2(-86, 4), at, g)
	spots.add(at + Vector2(86, 4), at, g)
	spots.add(at + Vector2(-30, 48), at, g)
	spots.add(at + Vector2(30, 48), at, g)
	spots.add(at + Vector2(-30, -42), at, g)
	spots.add(at + Vector2(30, -42), at, g)


## A car facing down (toward you) with its hood up, so people can lean over the engine.
func _car(at: Vector2, i: int) -> void:
	var n := _prop("StreetCar%d" % (i + 1), at + Vector2(0, 80))
	var tex := Blockout.art("street_car_hood_up_%d" % (1 + i % 2))
	if tex:
		Blockout.standing_sprite(n, tex)
	var b := Blockout.holder(n)
	b.visible = tex == null
	var paint: Color = CAR_COLORS[i]
	for y in [-140, -40]:
		for x in [-48, 40]:
			Blockout.rect(b, Rect2(x, y, 8, 26), Color("1e161a"), false)
	Blockout.box(b, Rect2(-43, -160, 86, 160), 30, paint)
	Blockout.rect(b, Rect2(-36, -158, 72, 40), paint.darkened(0.15))
	Blockout.rect(b, Rect2(-34, -112, 68, 18), Color("2a3550"))
	# Engine bay at the front, the hood standing up over the windshield.
	Blockout.rect(b, Rect2(-36, -86, 72, 50), Color("2b2b30"))
	Blockout.rect(b, Rect2(-20, -78, 40, 26), Color("8a8f99"))
	Blockout.rect(b, Rect2(18, -82, 12, 10), Color("f1c40f"))
	Blockout.poly(b, PackedVector2Array([Vector2(-40, -86), Vector2(40, -86), Vector2(34, -132), Vector2(-34, -132)]),
		paint.lightened(0.12))
	for x in [-34, 24]:
		var lamp := Blockout.rect(b, Rect2(x, -24, 10, 7), Color("fff3c4"))
		lamp.modulate = Luckys.unlit()
	_block(Rect2(at + Vector2(-46, -80), Vector2(92, 160)))
	var g := "car%d" % i
	spots.add(at + Vector2(-24, 106), at + Vector2(-10, 40), g)
	spots.add(at + Vector2(24, 106), at + Vector2(10, 40), g)
	spots.add(at + Vector2(72, 30), at + Vector2(0, 30), g)


func _post(at: Vector2) -> void:
	var n := _prop("CanopyPost", at)
	var tex := Blockout.art("canopy_post")
	if tex:
		Blockout.standing_sprite(n, tex)
	var b := Blockout.holder(n)
	b.visible = tex == null
	Blockout.box(b, Rect2(-8, -10, 16, 10), 150, Color("d9d2c5"), Color("b5ada3"))
	Blockout.rect(b, Rect2(-8, -40, 16, 10), UIStyle.RED, false)
	_block(Rect2(at + Vector2(-9, -11), Vector2(18, 12)))


func _jukebox() -> void:
	jukebox = Interactable.new()
	jukebox.name = "Jukebox"
	jukebox.display_name = "Jukebox"
	jukebox.position = JUKEBOX
	actors.add_child(jukebox)
	var tex := Blockout.art("jukebox")
	if tex:
		Blockout.standing_sprite(jukebox, tex)
	var b := Blockout.holder(jukebox)
	b.visible = tex == null
	Blockout.box(b, Rect2(-20, -14, 40, 14), 58, Color("8e44ad"), Color("6c3483"))
	var glow := Blockout.circle(b, Vector2(0, -48), 14, Color("ffb347"), 0.8)
	glow.modulate = Luckys.unlit()
	for i in 3:
		var bar := Blockout.rect(b, Rect2(-14 + i * 10, -32, 7, 16), [Color("ff5fa2"), Color("55e0f0"), Color("f1c40f")][i])
		bar.modulate = Luckys.unlit()
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(48, 80)
	shape.shape = r
	shape.position = Vector2(0, -36)
	jukebox.add_child(shape)
	var p := Marker2D.new()
	p.name = "InteractPoint"
	p.position = Vector2(0, 30)
	jukebox.add_child(p)
	_block(Rect2(JUKEBOX + Vector2(-22, -16), Vector2(44, 18)))
	spots.add(JUKEBOX + Vector2(-46, 22), JUKEBOX, "jukebox")
	spots.add(JUKEBOX + Vector2(46, 22), JUKEBOX, "jukebox")


## The parts guy's tarp: used parts laid out on the ground, in the dark corner by the store.
func _tarp() -> void:
	var n := _prop("Tarp", TARP)
	var b := Blockout.holder(n)
	Blockout.rect(b, Rect2(-62, -58, 124, 58), Color("3d6fb4"))
	for p in [Vector2(-40, -36), Vector2(-14, -22)]:
		Blockout.circle(b, p, 13, Color("2b2b30"), 0.7)
		Blockout.circle(b, p, 5, Color("8a8f99"), 0.7, false)
	Blockout.box(b, Rect2(10, -44, 22, 14), 14, Color("34383f"))
	Blockout.box(b, Rect2(38, -30, 16, 12), 12, Color("8a8f99"))
	Blockout.rect(b, Rect2(14, -16, 30, 6), Color("5a3d2b"))
	_block(Rect2(TARP + Vector2(-62, -58), Vector2(124, 58)))

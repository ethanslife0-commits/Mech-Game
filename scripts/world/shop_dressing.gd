class_name ShopDressing
extends Node2D
## Puts the props on Reggie's map: junk from the cleanup, the workbench, dumpster, tire stack,
## office furniture, bay doors, the sign, Reggie's lawn chair, the driveway.
## The map art itself stays empty so all of this can change as the story goes.
## (Placed in code for now so it's quick to tune. It can move into the scene later.)
##
## Wall pictures and the driveway are children of this node (drawn under the characters).
## Everything that stands on the floor goes in the level's Y-sorted Actors node.

@export var actors_path: NodePath = ^"../Actors"

## Junk for the cleanup: id, kind, picture, position (feet).
const JUNK := [
	["g_bag1", "trash", "trash_bag_black", Vector2(262, 300)],
	["g_boxes1", "trash", "boxes", Vector2(722, 262)],
	["g_bag2", "trash", "trash_bag_green", Vector2(560, 500)],
	["g_tire1", "tire", "tire_old", Vector2(640, 382)],
	["g_tire2", "tire", "tire_lean", Vector2(250, 520)],
	["g_junk1", "trash", "junk_pile", Vector2(430, 420)],
	["g_bag3", "trash", "trash_bag_blue", Vector2(742, 560)],
	["g_tire3", "tire", "tire_old", Vector2(520, 300)],
	["g_boxes2", "trash", "boxes", Vector2(612, 612)],
	["o_bag1", "trash", "trash_bag_black", Vector2(818, 600)],
	["o_boxes1", "trash", "boxes", Vector2(730, 520)],
	["l_tire1", "tire", "tire_old", Vector2(950, 300)],
	["l_tire2", "tire", "tire_lean", Vector2(1010, 520)],
	["l_tire3", "tire", "tire_old", Vector2(1210, 640)],
	["l_bag1", "trash", "trash_bag_green", Vector2(905, 760)],
	["l_junk1", "trash", "junk_pile", Vector2(1150, 450)],
	["l_bag2", "trash", "trash_bag_black", Vector2(610, 770)],
	["l_boxes1", "trash", "boxes", Vector2(1250, 722)],
	["l_tire4", "tire", "tire_old", Vector2(250, 770)],
]
## Cobwebs: id, picture, top corner position, where you stand to sweep it.
const WEBS := [
	["c_garage_left", "cobweb_left", Vector2(212, 200), Vector2(242, 238), false],
	["c_garage_right", "cobweb_right", Vector2(790, 200), Vector2(760, 238), true],
	["c_office", "cobweb_left", Vector2(706, 400), Vector2(728, 428), false],
]

var actors: Node2D
var junk: Array[Junk] = []
var workbench: Workbench
var dumpster: Dropoff
var tire_stack: Dropoff
var cert_spot: WallSpot
## The second certificate (the lease, end of Chapter 1) hangs next to the first.
var cert_spot2: WallSpot
var sign_label: ShopSign
var chair: Sprite2D
var truck: Truck
## Bay 1's roll-up door: half open and dented, then closed once repaired, then gone (rolled up)
## once the shop opens (Scene 11).
var bay1_door: WallOccluder
## The little OPEN / CLOSED sign by the office door (once the shop has opened).
var open_sign: OpenSign
## The boards over Bay 2 (until Rob opens it in Scene 17).
var bay2_boards: WallOccluder


func _ready() -> void:
	actors = get_node(actors_path)
	_floor_sprite("res://assets/props/driveway.png", Vector2(196, 893), self, false)
	var paint := ShopPaint.new()
	paint.name = "Paint"
	paint.add_to_group("shop_paint")
	add_child(paint)
	_floor_sprite("res://assets/props/corkboard.png", Vector2(745, 398), self)

	for j in JUNK:
		var n := Junk.new()
		n.name = "Junk_" + j[0]
		n.save_id = j[0]
		n.kind = j[1]
		n.display_name = "Trash" if j[1] == "trash" else "Old tire"
		_interactable(n, "res://assets/props/%s.png" % j[2], j[3], Vector2(0, 14))
		junk.append(n)
	for w in WEBS:
		var n := Junk.new()
		n.name = "Junk_" + w[0]
		n.save_id = w[0]
		n.kind = "cobweb"
		n.display_name = "Cobweb"
		var tex: Texture2D = load("res://assets/props/%s.png" % w[1])
		n.position = w[2]
		n.z_index = 0
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.offset = Vector2(-tex.get_width(), 0) if w[4] else Vector2.ZERO
		n.add_child(s)
		n.sprite = s
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(52, 52)
		shape.shape = rect
		shape.position = Vector2(-20, 20) if w[4] else Vector2(20, 20)
		n.add_child(shape)
		var point := Marker2D.new()
		point.name = "InteractPoint"
		point.position = w[3] - w[2]
		n.add_child(point)
		actors.add_child(n)
		junk.append(n)

	workbench = Workbench.new()
	workbench.name = "Workbench"
	workbench.display_name = "Workbench"
	workbench.sprite = _interactable(workbench, "res://assets/props/workbench_buried.png", Vector2(330, 252), Vector2(0, 18))
	workbench._refresh()

	dumpster = Dropoff.new()
	dumpster.name = "Dumpster"
	dumpster.display_name = "Dumpster"
	dumpster.accepts = ["trash"]
	_interactable(dumpster, "res://assets/props/dumpster.png", Vector2(1150, 266), Vector2(0, 16))
	tire_stack = Dropoff.new()
	tire_stack.name = "TireStack"
	tire_stack.display_name = "Tire stack"
	tire_stack.accepts = ["tire"]
	_interactable(tire_stack, "res://assets/props/tire_stack.png", Vector2(1246, 262), Vector2(0, 16))

	_floor_sprite("res://assets/props/office_chair.png", Vector2(778, 440), actors)
	_floor_sprite("res://assets/props/desk.png", Vector2(775, 482), actors)

	cert_spot = _wall_spot("CertificateSpot", "office_wall_1", Vector2(806, 398), ["certificate"])
	cert_spot2 = _wall_spot("CertificateSpot2", "office_wall_2", Vector2(838, 398), ["certificate2"])

	bay1_door = _bay_door("Bay1Door", "res://assets/props/bay_door_half.png", 275, true)
	refresh_bay1()
	bay2_boards = _bay_door("Bay2Boards", "res://assets/props/bay_door_boarded.png", 515, not GameState.has_flag("bay2_open"))

	chair = _floor_sprite("res://assets/props/lawn_chair.png", Vector2(1040, 958), actors)

	sign_label = ShopSign.new()
	sign_label.position = Vector2(1138, 792)
	sign_label.size = Vector2(200, 56)
	add_child(sign_label)

	open_sign = OpenSign.new()
	open_sign.name = "OpenSign"
	open_sign.position = Vector2(742, 628)
	add_child(open_sign)

	truck = Truck.new()
	truck.name = "Truck"
	truck.position = Vector2(1190, 640)
	actors.add_child(truck)


## Bay 1's door picture for where the story is.
func refresh_bay1() -> void:
	if bay1_door == null:
		return
	if GameState.has_flag("open_for_business"):
		bay1_door.visible = false
	elif GameState.has_flag("upgrade:door"):
		bay1_door.visible = true
		var closed := "res://assets/props2/bay_door_closed.png"
		if ResourceLoader.exists(closed):
			bay1_door.texture = load(closed)
			bay1_door.modulate = Color.WHITE
		else:
			bay1_door.modulate = Color(1.15, 1.15, 1.2)
	else:
		bay1_door.visible = true


func _wall_spot(node_name: String, id: String, at: Vector2, items: Array[String]) -> WallSpot:
	var spot := WallSpot.new()
	spot.name = node_name
	spot.spot_id = id
	spot.accepts_items = items
	spot.display_name = "Office wall"
	spot.position = at
	var cs := CollisionShape2D.new()
	var cr := RectangleShape2D.new()
	cr.size = Vector2(30, 40)
	cs.shape = cr
	cs.position = Vector2(0, -14)
	spot.add_child(cs)
	var cp := Marker2D.new()
	cp.name = "InteractPoint"
	cp.position = Vector2(0, 30)
	spot.add_child(cp)
	add_child(spot)
	spot.set_waiting(false)
	return spot


## The junk still lying around (not cleared yet).
func junk_left() -> Array[Junk]:
	var out: Array[Junk] = []
	for j in junk:
		if is_instance_valid(j) and not GameState.has_flag("clean:" + j.save_id):
			out.append(j)
	return out


func _floor_sprite(path: String, at: Vector2, parent: Node, bottom_anchor := true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	if bottom_anchor:
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
	else:
		s.centered = false
	s.position = at
	parent.add_child(s)
	return s


## Adds a tappable prop standing on the floor; returns its picture.
func _interactable(node: Interactable, path: String, at: Vector2, interact_offset: Vector2) -> Sprite2D:
	node.position = at
	var tex: Texture2D = load(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	node.add_child(s)
	if "sprite" in node:
		node.set("sprite", s)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(maxf(44.0, tex.get_width() + 8.0), maxf(40.0, tex.get_height() + 8.0))
	shape.shape = rect
	shape.position = Vector2(0, -tex.get_height() / 2.0)
	node.add_child(shape)
	var point := Marker2D.new()
	point.name = "InteractPoint"
	point.position = interact_offset
	node.add_child(point)
	actors.add_child(node)
	return s


func _bay_door(node_name: String, path: String, x: float, show: bool) -> WallOccluder:
	if not show:
		return null
	var s := WallOccluder.new()
	s.name = node_name
	s.texture = load(path)
	s.centered = false
	s.position = Vector2(x, 652)
	s.offset = Vector2(0, -96)
	s.fade_group = "garage"
	s.faded_alpha = 0.3
	actors.add_child(s)
	return s

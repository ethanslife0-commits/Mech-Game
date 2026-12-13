class_name Placeables
extends RefCounted
## Equipment you buy and place yourself in the garage, on a grid, with rotation.
## Nothing here is in the shop until you buy it and put it somewhere (BuildMode).
##
## Saved in GameState.flags["placed"] = {uid: {"id", "x", "y", "rot"}} (x, y = the footprint's
## top-left grid cell; rot 0..3 = facing down, left, up, right), and the lift as
## {"id": "lift", "bay": 0 or 1}. Bay machines (the lift) don't use the grid: they snap into
## a bay and always face its garage door, so cars drive straight onto them.

const CELL := 32
## The grid's top-left corner on Reggie's map (the garage's back-left inside corner).
const ORIGIN := Vector2(208, 204)
const COLS := 19
const ROWS := 14

## Where cars sit in each bay (the lift centers on this). Their doors face down (south).
const BAY_SLOTS := [Vector2(345, 500), Vector2(590, 500)]
## Kept clear for cars driving in and parking, and for walking to the side office door.
const BAY_LANES := [Rect2(240, 320, 210, 312), Rect2(485, 320, 212, 312)]
## Kept clear: Grandpa's workbench and the spot you stand at to use it.
const KEEP_CLEAR := [Rect2(278, 205, 104, 96)]

## What can be placed. size = footprint in cells facing down (rot 0); rot 1/3 swap it.
## cost = price when bought from Equipment (the lift and tire machine are Upgrades).
const ITEMS := {
	"lift": {"name": "Car Lift", "bay": true},
	"tire_machine": {"name": "Tire Machine", "size": Vector2i(2, 2)},
	"shelf_tires": {"name": "Tire Rack", "cost": 150, "size": Vector2i(5, 1), "look": "tires",
		"parts": ["tire_new", "tire_used"], "full_at": 16,
		"about": "Shows off your new and used tires."},
	"shelf_oil": {"name": "Oil & Fluids Shelf", "cost": 150, "size": Vector2i(5, 1), "look": "oil",
		"parts": ["oil", "oil_filter", "washer_fluid", "coolant", "air_filter"], "full_at": 20,
		"about": "Oil, filters and fluids where you can grab them."},
	"shelf_parts": {"name": "Parts Shelf", "cost": 150, "size": Vector2i(5, 1), "look": "boxes",
		"parts": ["plug_kit", "patch_kit", "wiper_blades", "belt", "brake_pads", "battery", "alternator",
			"windshield_resin", "exhaust_pipe", "neon_kit", "tint_film", "loud_muffler", "blank_plate"],
		"full_at": 20, "about": "Boxes of parts: belts, pads, batteries and more."},
}
## The ones sold under Equipment, in order.
const EQUIPMENT := ["shelf_tires", "shelf_oil", "shelf_parts"]
const FACING := ["down", "left", "up", "right"]


static func all() -> Dictionary:
	if not GameState.flags.has("placed") or not GameState.flags["placed"] is Dictionary:
		GameState.flags["placed"] = {}
	return GameState.flags["placed"]


static func save(uid: String, data: Dictionary) -> void:
	all()[uid] = data


static func remove(uid: String) -> void:
	all().erase(uid)


static func new_uid(id: String) -> String:
	return "%s_%d" % [id, Time.get_ticks_usec()]


static func is_bay_item(id: String) -> bool:
	return bool(ITEMS.get(id, {}).get("bay", false))


## Which bay the lift stands in (0 = Bay 1, 1 = Bay 2), or -1 if it isn't placed.
static func lift_bay() -> int:
	for uid in all():
		var p: Dictionary = all()[uid]
		if p.id == "lift":
			return int(p.get("bay", 0))
	return -1


static func bay_open(bay: int) -> bool:
	return bay == 0 or GameState.has_flag("bay2_open")


## Footprint size in cells for a rotation.
static func size_of(id: String, rot: int) -> Vector2i:
	var s: Vector2i = ITEMS[id].get("size", Vector2i(1, 1))
	return Vector2i(s.y, s.x) if rot % 2 == 1 else s


static func cell_rect(cell: Vector2i, size: Vector2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(cell) * CELL, Vector2(size) * CELL)


## Where the item's node stands: the bottom middle of its footprint (its "feet").
static func feet(cell: Vector2i, size: Vector2i) -> Vector2:
	var r := cell_rect(cell, size)
	return Vector2(r.get_center().x, r.end.y)


static func cell_at(world: Vector2) -> Vector2i:
	return Vector2i(((world - ORIGIN) / CELL).floor())


## Cells taken by everything placed, except one (the thing being moved).
static func taken_cells(except_uid := "") -> Dictionary:
	var taken := {}
	for uid in all():
		if uid == except_uid:
			continue
		var p: Dictionary = all()[uid]
		if is_bay_item(String(p.id)):
			continue
		var c := Vector2i(int(p.x), int(p.y))
		var s := size_of(String(p.id), int(p.rot))
		for x in s.x:
			for y in s.y:
				taken[c + Vector2i(x, y)] = true
	return taken


## Can a single cell take equipment? Inside the garage floor and out of the car lanes.
static func cell_free(cell: Vector2i, floor_poly: PackedVector2Array) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
		return false
	var r := cell_rect(cell, Vector2i.ONE)
	# The whole cell must be on the floor (all four corners), not just its middle.
	for corner in [r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2), r.end - Vector2(2, 2),
			Vector2(r.position.x + 2, r.end.y - 2)]:
		if not Geometry2D.is_point_in_polygon(corner, floor_poly):
			return false
	for keep in BAY_LANES + KEEP_CLEAR:
		if (keep as Rect2).intersects(r.grow(-1)):
			return false
	return true


static func fits(id: String, cell: Vector2i, rot: int, floor_poly: PackedVector2Array, taken: Dictionary,
		blocked: Dictionary = {}) -> bool:
	var s := size_of(id, rot)
	for x in s.x:
		for y in s.y:
			var c := cell + Vector2i(x, y)
			if taken.has(c) or blocked.has(c) or not cell_free(c, floor_poly):
				return false
	return true


## The free spot nearest to a point, or (-1, -1) if there's no room anywhere.
static func nearest_fit(id: String, rot: int, near: Vector2, floor_poly: PackedVector2Array, taken: Dictionary,
		blocked: Dictionary = {}) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for x in COLS:
		for y in ROWS:
			var c := Vector2i(x, y)
			if not fits(id, c, rot, floor_poly, taken, blocked):
				continue
			var d := cell_rect(c, size_of(id, rot)).get_center().distance_squared_to(near)
			if d < best_d:
				best_d = d
				best = c
	return best

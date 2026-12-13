class_name ShopLot
extends RefCounted
## Where things go on Reggie's map, and the routes cars and customers take between them.
## Each bay is a "lane": the parking spot out front plus the bay behind it, straight in
## line. A lane takes one customer at a time, so cars never have to squeeze past each other.
## Traffic keeps to the right: cars coming in use the far lane of the street (heading
## right), cars leaving back out into the near lane and head left.

const LANES := [
	{"name": "Bay 1", "x": 345.0, "flag": "upgrade:lift"},
	{"name": "Bay 2", "x": 590.0, "flag": "bay2_open"},
]
## Car centers.
const PARK_Y := 780.0
const BAY_Y := 500.0
const STREET_IN_Y := 1098.0
const STREET_OUT_Y := 1040.0
const OFF_LEFT := -280.0
## Customers wait around here in the lot, a few steps apart.
const WAIT_SPOTS := [
	Vector2(962, 700), Vector2(1018, 728), Vector2(906, 738),
	Vector2(1064, 688), Vector2(962, 772), Vector2(1030, 790),
]
## The lift's picture in Bay 1 (if the art exists).
const LIFT_DOWN := "res://assets/props2/lift_down.png"
const LIFT_UP := "res://assets/props2/lift_up.png"


static func lane_open(i: int) -> bool:
	return GameState.has_flag(String(LANES[i].flag))


static func park_spot(lane: int) -> Vector2:
	return Vector2(LANES[lane].x, PARK_Y)


static func bay_spot(lane: int) -> Vector2:
	return Vector2(LANES[lane].x, BAY_Y)


static func lane_name(lane: int) -> String:
	return String(LANES[lane].name)


## From off the left edge, along the far lane, swinging up into the lane's parking spot.
static func arrive_from() -> Vector2:
	return Vector2(OFF_LEFT, STREET_IN_Y)


static func arrive_path(lane: int) -> Array:
	var x: float = LANES[lane].x
	return [Vector2(x - 230, STREET_IN_Y), Vector2(x - 40, STREET_IN_Y - 50),
		Vector2(x, 930), park_spot(lane)]


static func into_bay_path(lane: int) -> Array:
	var x: float = LANES[lane].x
	return [Vector2(x, 650), bay_spot(lane)]


## Backing out (from the bay or the parking spot) into the near lane, nose ending up left...
static func back_out_path(lane: int) -> Array:
	var x: float = LANES[lane].x
	return [Vector2(x, 900), Vector2(x + 50, 1000), Vector2(x + 190, STREET_OUT_Y)]


## ...then off to the left.
static func drive_away_path() -> Array:
	return [Vector2(OFF_LEFT, STREET_OUT_Y)]


## The customer's walk from their parked car to the lot: up past the car's front-right
## corner (the strip in front of the garage wall), then across the lot.
static func walk_to_lot(lane: int, spot: Vector2) -> Array:
	var x: float = LANES[lane].x
	return [Vector2(x + 72, 692), spot]


## Where a customer stands to get into their car (the right-hand door).
static func car_door(lane: int, car_center: Vector2) -> Vector2:
	return Vector2(float(LANES[lane].x) + 66.0, car_center.y + 18.0)


## From a lot spot back to the car's door.
static func walk_to_car(lane: int, car_center: Vector2) -> Array:
	var x: float = LANES[lane].x
	var path: Array = [Vector2(x + 74, 690)]
	if car_center.y < 650.0:
		# The car's in the bay: in through the bay opening.
		path.append(Vector2(x + 70, 612))
	path.append(car_door(lane, car_center))
	return path

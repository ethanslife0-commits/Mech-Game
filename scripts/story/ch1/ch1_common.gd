class_name Ch1
extends RefCounted
## Things several Chapter 1 shop scenes share: where Rob parks, Reggie's chair, the props.

const ROB_CAR_PARKED := Vector2(780, 1052)
const REGGIE_CHAIR := Vector2(1040, 948)


static func dressing(d: Director) -> ShopDressing:
	return d.host.call("level_node", "Dressing") as ShopDressing


## Rob's car, parked crooked on the street out front.
static func park_rob_car(d: Director) -> Sprite2D:
	var car := d.add_prop("rob_car", "res://assets/props/car_rob.png", ROB_CAR_PARKED)
	car.rotation = -0.09
	return car


## Reggie in his lawn chair on the sidewalk (the chair hides his legs, so he looks seated).
static func reggie_in_chair(d: Director) -> StoryActor:
	return d.spawn("reggie", "reggie", REGGIE_CHAIR, "down")


## The shop's time-of-day tint (null on other maps).
static func day_light(d: Director) -> DayLight:
	return d.host.get("day_light") as DayLight


## The Office and Business systems at the shop (null if not built or not at the shop).
static func office(d: Director) -> Node:
	return d.host.get_node_or_null("Office")


static func business(d: Director) -> Node:
	return d.host.get_node_or_null("Business")


## Spots used by several later scenes.
const DESK := Vector2(776, 455)
const OFFICE_LOT_DOOR := Vector2(868, 600)
const BAY1_BUTTON := Vector2(430, 630)
const STREETLIGHT := Vector2(1330, 1000)


## A car prop on the street, driving left. Uses car art (faces up, so it's turned) if it
## exists, otherwise Rob's car (already side-on) tinted.
static func street_car(d: Director, id: String, art: String, tint: Color, at: Vector2) -> Sprite2D:
	var has_art := ResourceLoader.exists(art)
	var car := d.add_prop(id, art if has_art else "res://assets/props/car_rob.png", at)
	car.rotation = -PI / 2.0 if has_art else 0.0
	if not has_art:
		car.modulate = tint
	return car

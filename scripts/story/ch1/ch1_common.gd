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

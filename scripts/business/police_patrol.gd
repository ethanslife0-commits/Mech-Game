class_name PolicePatrol
extends Node2D
## With heat at 40 or more, a police cruiser now and then rolls slowly past on the street,
## lights flashing. It never stops. It's there to make you nervous.

const MIN_HEAT := 40
const STREET_Y_LEFT := 1040.0
const STREET_Y_RIGHT := 1098.0
const SPEED := 75.0

var _car: CustomerCar
var _lights: Array[Polygon2D] = []
var _t := 0.0


## Odds of a pass in a given half hour: more heat, more cops.
static func chance(heat: int) -> float:
	if heat < MIN_HEAT:
		return 0.0
	return clampf(0.15 + (heat - MIN_HEAT) / 120.0, 0.0, 0.65)


func is_passing() -> bool:
	return _car != null


## Roll one cruiser past. Await it to wait until it's gone.
func roll_by() -> void:
	if _car:
		return
	var going_left := randf() < 0.5
	var y := STREET_Y_LEFT if going_left else STREET_Y_RIGHT
	var start := Vector2(1640.0 if going_left else -240.0, y)
	var end := Vector2(-240.0 if going_left else 1640.0, y)
	_car = CustomerCar.new(null, "police_cruiser", Color("e8ecf4"))
	_car.name = "PoliceCruiser"
	_car.center = start
	_car.heading = -PI / 2.0 if going_left else PI / 2.0
	_car.enabled = false
	add_child(_car)
	_add_lightbar()
	Audio.play("police_pass", -3.0, 0.02)
	await _car.drive([end], SPEED)
	_car.queue_free()
	_car = null
	_lights.clear()


## A red and a blue light on the roof, flashing in turn.
func _add_lightbar() -> void:
	var art := _car.get_node("Art") as Node2D
	for i in 2:
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([Vector2(-14, -4), Vector2(14, -4), Vector2(14, 4), Vector2(-14, 4)])
		p.position = Vector2(-15.0 if i == 0 else 15.0, -6.0)
		p.color = Color("ff3b3b") if i == 0 else Color("3b7bff")
		art.add_child(p)
		_lights.append(p)


func _process(delta: float) -> void:
	if _lights.is_empty():
		return
	_t += delta
	var on := int(_t * 6.0) % 2 == 0
	_lights[0].modulate.a = 1.0 if on else 0.25
	_lights[1].modulate.a = 0.25 if on else 1.0

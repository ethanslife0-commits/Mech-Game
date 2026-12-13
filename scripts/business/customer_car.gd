class_name CustomerCar
extends Interactable
## A customer's car. It drives itself along smooth paths (pulling in, into the bay, backing
## out), sits on the lift, and shows a status bubble. Tapping it walks you to its side.
##
## Positions: `center` is the middle of the car. The node itself sits at the car's lowest
## point on screen, so the y-sorted Actors draw people north of the car behind it and people
## south of it in front, whichever way the car is turned.

signal arrived

## Top speed on the street; maneuvering in the lot uses less.
const STREET_SPEED := 170.0

var visit: CustomerVisit
var model := "sedan"
var paint := Color.WHITE
var center := Vector2.ZERO
## 0 = nose up (north), turning clockwise.
var heading := 0.0
var size := Vector2(110, 200)
var bubble: StatusBubble
var engine_on := false

var _art: Node2D
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _curve: Curve2D
var _path_len := 0.0
var _path_pos := 0.0
var _speed := 0.0
var _reverse := false
var _t := 0.0


func _init(v: CustomerVisit = null, car_model := "", car_paint := Color.WHITE) -> void:
	visit = v
	model = v.model if v else car_model
	paint = v.paint if v else car_paint


func _ready() -> void:
	super._ready()
	display_name = "Car"
	_art = CarArt.build(model, paint)
	size = _art.get_meta("size")
	add_child(_art)
	_sprite = _art.get_child(1) as Sprite2D
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	add_child(_shape)
	bubble = StatusBubble.new()
	add_child(bubble)
	set_pose(center, heading)


## Put the car somewhere, facing a direction (radians, 0 = nose up).
func set_pose(at: Vector2, rot: float) -> void:
	center = at
	heading = wrapf(rot, -PI, PI)
	# How far the turned car reaches below its center on screen.
	var half_h := absf(sin(heading)) * size.x * 0.5 + absf(cos(heading)) * size.y * 0.5
	global_position = center + Vector2(0, half_h)
	if _art:
		_art.position = Vector2(0, -half_h)
		_art.rotation = heading
		if _art.has_meta("stand_in"):
			CarArt.turn_stand_in(_art, heading)
		_shape.position = _art.position
		_shape.rotation = heading
		bubble.set_base_y(-half_h - 6.0)


## Where you stand to work on it: beside the driver's... well, the right-hand side.
func get_interact_position() -> Vector2:
	return center + Vector2(size.x * 0.5 + 22.0, 12.0).rotated(heading)


## Drive through the points (smoothly curved). reverse = backing up (the nose points away
## from where it's going). Await it to wait for the car to stop.
func drive(points: Array, speed := 110.0, reverse := false) -> void:
	_curve = Curve2D.new()
	var all: Array[Vector2] = [center]
	for p in points:
		all.append(p)
	for i in all.size():
		var handle := Vector2.ZERO
		if i > 0 and i < all.size() - 1:
			handle = (all[i + 1] - all[i - 1]) * 0.22
		_curve.add_point(all[i], -handle, handle)
	_curve.bake_interval = 4.0
	_path_len = _curve.get_baked_length()
	_path_pos = 0.0
	_speed = speed
	_reverse = reverse
	engine_on = true
	if _path_len < 1.0:
		_curve = null
		return
	await arrived


func is_driving() -> bool:
	return _curve != null


func _process(delta: float) -> void:
	_t += delta
	if _curve:
		_follow(delta)
	elif engine_on and _sprite:
		# An idling engine shakes the car a little.
		_art.position.x = sin(_t * 47.0) * 0.35


func _follow(delta: float) -> void:
	# Ease in and out at the ends so it doesn't start or stop like a robot.
	var edge := minf(_path_pos, _path_len - _path_pos)
	var k := clampf(0.3 + edge / 60.0, 0.3, 1.0)
	_path_pos = minf(_path_len, _path_pos + _speed * k * delta)
	var here := _curve.sample_baked(_path_pos)
	var ahead := _curve.sample_baked(minf(_path_len, _path_pos + 6.0))
	var dir := ahead - here
	var rot := heading
	if dir.length() > 0.5:
		var target := dir.angle() + PI / 2.0 + (PI if _reverse else 0.0)
		rot = lerp_angle(heading, target, clampf(delta * 9.0, 0.0, 1.0))
	set_pose(here, rot)
	if _path_pos >= _path_len:
		_curve = null
		arrived.emit()


## On the lift: the car rises a little and its shadow spreads.
func set_lifted(on: bool) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_sprite, "position:y", -12.0 if on else 0.0, 1.4)
	var s := 1.04 if on else 1.0
	tw.tween_property(_sprite, "scale", Vector2(s, s), 1.4)


## Fade out and go (driven off the edge of the map).
func vanish() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)

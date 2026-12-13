class_name Apprentice
extends ShopPerson
## The hired apprentice. Hangs around Bay 2 and does the oil and tire jobs you hand him
## there, on his own: slower than you and a bit sloppier. Takes his lunch whether you
## like it or not. His lines are the Employees lines from the design doc.

signal job_done(visit: CustomerVisit)

enum Mode { IDLE, WALKING, WORKING, LUNCH }

## Where he waits (inside the garage, between the bays) and where he eats (the office).
const HOME := Vector2(470, 596)
const LUNCH_SPOT := Vector2(800, 560)
const LUNCH_HOUR := 12
const LUNCH_MINUTES := 40
## Slower than the player...
const TIME_FACTOR := 1.5
## ...and the work comes out between these.
const QUALITY_MIN := 0.5
const QUALITY_MAX := 0.88
## Kinds of jobs he's allowed to do.
const KINDS := ["basic", "tires"]

var employee: Dictionary = {}
var director: Director
var mode := Mode.IDLE
var current: CustomerVisit
var _lunch_left := 0
var _lunch_day := -1
var _sound_in := 0


func _ready() -> void:
	super._ready()
	enabled = false
	walk_speed = 95.0
	display_name = String(employee.get("name", "Apprentice"))
	set_look(Cast.look("apprentice"))
	rig.set_facing(CharacterRig.Facing.DOWN)


static func can_do(v: CustomerVisit) -> bool:
	return v.kind() in KINDS


func is_free() -> bool:
	return current == null


## Hand him a car in Bay 2 (the parts are already off the shelf). He gets to it right
## away, or after lunch.
func assign(v: CustomerVisit, car: CustomerCar) -> void:
	current = v
	v.state = CustomerVisit.State.APPRENTICE
	v.minutes_left = int(ceil(v.minutes() * TIME_FACTOR))
	if randf() < 0.35:
		speak(BizLines.EMPLOYEE_LEFTY)
	if mode != Mode.LUNCH:
		_go_to_car(car)


## Back from a reload: he's in the middle of this one already.
func resume(v: CustomerVisit, car: CustomerCar) -> void:
	current = v
	global_position = work_spot(car)
	_start_working(car)


## He works from the car's left side, so you can stand on the right and watch.
static func work_spot(car: CustomerCar) -> Vector2:
	return car.center + Vector2(-car.size.x * 0.5 - 18.0, 14.0)


func _go_to_car(car: CustomerCar) -> void:
	mode = Mode.WALKING
	var spot := work_spot(car)
	await walk_to([Vector2(global_position.x, 560), Vector2(spot.x, 560), spot])
	if current != null and mode == Mode.WALKING:
		_start_working(car)


func _start_working(car: CustomerCar) -> void:
	mode = Mode.WORKING
	face_point(car.center)
	_sound_in = 2


## One in-game minute (the shop calls this).
func on_minute(car: CustomerCar) -> void:
	match mode:
		Mode.WORKING:
			if current == null:
				return
			current.minutes_left -= 1
			_sound_in -= 1
			if _sound_in <= 0:
				_sound_in = randi_range(4, 8)
				if _on_screen():
					Audio.play(["ratchet", "socket_click", "wrench_clink", "air_hiss"].pick_random(), -10.0, 0.08)
				# a little bob, like he's leaning in on the wrench
				var tw := create_tween()
				tw.tween_property(rig, "position:y", 2.0, 0.12)
				tw.tween_property(rig, "position:y", 0.0, 0.12)
			if current.minutes_left <= 0:
				_finish()
		Mode.LUNCH:
			_lunch_left -= 1
			if _lunch_left <= 0:
				_back_from_lunch(car)
		Mode.IDLE:
			if Clock.hour() == LUNCH_HOUR and _lunch_day != Clock.day:
				_take_lunch()


func _finish() -> void:
	var v := current
	current = null
	v.quality = randf_range(QUALITY_MIN, QUALITY_MAX)
	speak(BizLines.EMPLOYEE_SLOPPY if v.quality < 0.6 else BizLines.EMPLOYEE_DONE)
	Audio.play("success", -8.0, 0.0)
	job_done.emit(v)
	mode = Mode.WALKING
	await walk_to([Vector2(global_position.x, 560), Vector2(HOME.x, 560), HOME])
	if mode == Mode.WALKING:
		mode = Mode.IDLE
		rig.set_facing(CharacterRig.Facing.DOWN)


func _take_lunch() -> void:
	_lunch_day = Clock.day
	speak(BizLines.EMPLOYEE_LUNCH)
	mode = Mode.LUNCH
	_lunch_left = LUNCH_MINUTES
	await walk_to([Vector2(global_position.x, 560), Vector2(690, 527), LUNCH_SPOT])
	rig.set_facing(CharacterRig.Facing.DOWN)


func _back_from_lunch(car: CustomerCar) -> void:
	mode = Mode.WALKING
	if current != null and car != null:
		await walk_to([Vector2(690, 527), Vector2(640, 560)])
		_go_to_car(car)
	else:
		mode = Mode.WALKING
		await walk_to([Vector2(690, 527), Vector2(HOME.x, 560), HOME])
		if mode == Mode.WALKING:
			mode = Mode.IDLE
			rig.set_facing(CharacterRig.Facing.DOWN)


## Says a line: over his head if you can see him, in the bark box at the bottom if not.
func speak(text: String) -> void:
	if _on_screen() or director == null:
		mutter(text, "apprentice")
	else:
		director.bark("apprentice", text)

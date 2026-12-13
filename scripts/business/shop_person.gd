class_name ShopPerson
extends Interactable
## Someone walking around the shop on their own (customers, the apprentice): a character
## rig with a shadow, a status bubble and a speech bubble over their head. They walk
## straight lines between points the shop picks for them (routes that stay clear of walls).

const HEAD_Y := -78.0

var rig: CharacterRig
var bubble: StatusBubble
var speech: SpeechBubble
var walk_speed := 85.0
var _walk_tween: Tween
## People who walk along with this one (the shady boss's big guy), as children.
var _followers: Array[ShopPerson] = []


func _ready() -> void:
	super._ready()
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 13.0, sin(a) * 4.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.22)
	add_child(shadow)
	rig = CharacterRig.new()
	rig.step_volume_db = -16.0
	add_child(rig)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(46, 74)
	shape.shape = rect
	shape.position = Vector2(0, -34)
	add_child(shape)
	var point := Marker2D.new()
	point.name = "InteractPoint"
	point.position = Vector2(-40, 6)
	add_child(point)
	bubble = StatusBubble.new()
	add_child(bubble)
	bubble.set_base_y(HEAD_Y - 22.0)
	speech = SpeechBubble.new()
	speech.position = Vector2(0, HEAD_Y - 8.0)
	add_child(speech)


func set_look(look: CharacterAppearance) -> void:
	rig.apply_appearance(look)


## Walk through the points in order. Await it to wait until they get there.
func walk_to(points: Array, speed := -1.0) -> void:
	if _walk_tween:
		_walk_tween.kill()
	if speed <= 0.0:
		speed = walk_speed
	_walk_tween = create_tween()
	var from := global_position
	for p in points:
		var to: Vector2 = p
		var dir := to - from
		_walk_tween.tween_callback(_step.bind(dir, true))
		_walk_tween.tween_property(self, "global_position", to, from.distance_to(to) / speed)
		from = to
	_walk_tween.tween_callback(_step.bind(Vector2.ZERO, false))
	await _walk_tween.finished


func is_walking() -> bool:
	return _walk_tween != null and _walk_tween.is_running()


func face(dir: Vector2) -> void:
	rig.face_direction(dir)


func face_point(p: Vector2) -> void:
	rig.face_direction(p - global_position)


func add_follower(p: ShopPerson) -> void:
	_followers.append(p)


func _step(dir: Vector2, on: bool) -> void:
	for r in [rig] + _followers.map(func(f: ShopPerson): return f.rig):
		if on:
			r.face_direction(dir)
		r.set_walking(on)


## A line said out loud in the world (doesn't stop the game).
func mutter(text: String, voice := "") -> void:
	speech.say(Cast.fill(text))
	if voice != "" and is_visible_in_tree() and _on_screen():
		Audio.speak(voice, Cast.fill(text), text)


## Only people you can see talk out loud, so the lot doesn't chatter over everything.
func _on_screen() -> bool:
	var rect := get_viewport().get_visible_rect()
	var screen_pos := get_global_transform_with_canvas().origin
	return rect.grow(40.0).has_point(screen_pos)

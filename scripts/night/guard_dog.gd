class_name GuardDog
extends Node2D
## A guard dog pacing its run behind a fence. It can't reach you, but if you come close
## (and aren't hiding) it barks, and every bark is a noise the guards come to check.

## The dog walks back and forth between these two points.
var run_from := Vector2.ZERO
var run_to := Vector2.ZERO
var speed := 55.0
## How close you can get before it notices you.
var bark_range := 230.0
var bark_noise := 430.0
var mission: NightMission
var icon: AlertIcon

var _toward_to := true
var _bark_cd := 0.0
var _art: Node2D
var _bob := 0.0
var _excited := 0.0


func _ready() -> void:
	var tex := NightArt.prop("dog")
	if tex:
		var s := Sprite2D.new()
		s.texture = tex
		s.offset = Vector2(0, -tex.get_height() / 2.0)
		_art = s
	else:
		_art = _blockout_dog()
	add_child(_art)


func _blockout_dog() -> Node2D:
	var n := Node2D.new()
	var fur := Color("5a4030")
	NightArt.shape(n, NightArt.ellipse_points(Vector2(0, -2), Vector2(18, 4), 14), Color(0, 0, 0, 0.25), false)
	for lx in [-11.0, -5.0, 6.0, 12.0]:
		NightArt.shape(n, NightArt.rect_points(Rect2(lx - 2, -12, 4, 11)), fur.darkened(0.2))
	NightArt.shape(n, NightArt.ellipse_points(Vector2(0, -16), Vector2(17, 8), 16), fur)
	NightArt.shape(n, NightArt.ellipse_points(Vector2(17, -25), Vector2(8, 7), 14), fur)
	NightArt.shape(n, PackedVector2Array([Vector2(13, -31), Vector2(16, -38), Vector2(19, -31)]), fur.darkened(0.3))
	NightArt.shape(n, NightArt.ellipse_points(Vector2(24, -23), Vector2(3, 2.5), 8), Color("111111"), false)
	NightArt.line(n, PackedVector2Array([Vector2(-16, -18), Vector2(-24, -26)]), fur.darkened(0.2), 4.0)
	return n


func _physics_process(delta: float) -> void:
	if mission == null or mission.is_paused():
		return
	_bark_cd = maxf(0.0, _bark_cd - delta)
	var p := mission.player_feet()
	var near := mission.player_visible() and global_position.distance_to(p) < bark_range
	if near:
		_excited = 1.0
		# Run along the fence toward you, then bark.
		var along := clampf(p.y, minf(run_from.y, run_to.y), maxf(run_from.y, run_to.y))
		var goal := Vector2(lerpf(run_from.x, run_to.x, 0.5), along)
		global_position = global_position.move_toward(goal, speed * 2.2 * delta)
		_face(p.x - global_position.x)
		if _bark_cd <= 0.0:
			_bark_cd = 1.3
			bark()
	else:
		_excited = move_toward(_excited, 0.0, delta * 0.5)
		var goal2 := run_to if _toward_to else run_from
		global_position = global_position.move_toward(goal2, speed * delta)
		_face(goal2.x - global_position.x if absf(goal2.x - global_position.x) > 1.0 else (1.0 if _toward_to else -1.0))
		if global_position.distance_to(goal2) < 2.0:
			_toward_to = not _toward_to
	_bob += delta * (14.0 if near else 8.0)
	_art.position.y = -absf(sin(_bob)) * 2.5
	if icon:
		icon.level = _excited
		icon.mode = AlertIcon.Mode.ALERT if near else AlertIcon.Mode.EYE


func bark() -> void:
	Audio.play("dog_bark", -2.0, 0.1)
	mission.make_noise(global_position, bark_noise)
	var tw := create_tween()
	tw.tween_property(_art, "scale:y", 0.86, 0.06)
	tw.tween_property(_art, "scale:y", 1.0, 0.12)


func _face(dx: float) -> void:
	if absf(dx) > 0.5:
		_art.scale.x = absf(_art.scale.x) * (1.0 if dx > 0.0 else -1.0)

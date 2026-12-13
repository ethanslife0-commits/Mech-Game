extends RepairGame
## Tire patch: the tire turns through the soapy spray; tap when the leak (bubbles and
## hiss) is under the arrow. Then tap to work the nail out, and tap when the closing
## ring meets the hole to push the plug in.
##
## Harder: a faster spin, a tighter window, the nail head is hidden (only the bubbles
## show where it is), a quicker plug ring.

const TOP := -PI / 2.0

var _phase := "find"
var _ang := 0.0
var _speed := 1.0
var _leak := 0.0
var _window := 0.35
var _show_nail := true
var _hissed := false
var _nail_out := 0.0
var _nail_taps := 0
var _nail_needed := 3
var _nail_wob := 0.0
var _ring := 1.0
var _ring_secs := 1.2
var _plug_in := 0.0
var _psi := 32.0
var _bounce := 0.0
var _find_misses := 0
var _plug_misses := 0
var _plug_grade := 1.0


func start(params: Dictionary) -> void:
	setup("tire_patch", params, "Fix the flat",
		"Tap when the bubbles are under the arrow. Then pull the nail and plug the hole.")
	_speed = lerpf(0.9, 1.9, difficulty)
	_window = lerpf(0.42, 0.2, difficulty)
	_show_nail = difficulty < 0.5
	_nail_needed = 3 + roundi(difficulty * 2.0)
	_ring_secs = lerpf(1.5, 0.85, difficulty)
	_leak = randf() * TAU
	# Start with the leak well past the arrow so the first pass isn't instant.
	_ang = TOP - _leak + PI * 0.7
	step("Tap when the bubbles hit the arrow")


# ================================================================ layout
func _tire_c() -> Vector2:
	return Vector2(stage.size.x * 0.38, stage.size.y * 0.57)


func _tire_r() -> float:
	return minf(stage.size.y * 0.4, stage.size.x * 0.2)


func _leak_pos() -> Vector2:
	var a := _ang + _leak
	return _tire_c() + Vector2(cos(a), sin(a)) * (_tire_r() - 10.0)


func _gauge_c() -> Vector2:
	return Vector2(stage.size.x * 0.79, stage.size.y * 0.46)


## The close-up of the hole (pulling and plugging happen here, big).
func _zoom_r() -> float:
	return minf(stage.size.y * 0.37, stage.size.x * 0.17)


func _hole_r() -> float:
	return _zoom_r() * 0.16


func _hole_c() -> Vector2:
	return _gauge_c() + Vector2(0, _zoom_r() * 0.25)


## How far the leak is from the arrow, in radians (-PI..PI).
func _off() -> float:
	return wrapf(_ang + _leak - TOP, -PI, PI)


# ================================================================ play
func _tick(delta: float) -> void:
	_nail_wob = move_toward(_nail_wob, 0.0, delta * 4.0)
	_bounce = move_toward(_bounce, 0.0, delta * 2.0)
	match _phase:
		"find":
			_ang += _speed * delta
			_psi = maxf(12.0, _psi - delta * 0.4)
			var off := _off()
			if absf(off) < 0.55:
				if randf() < delta * 26.0:
					_bubble()
				if not _hissed:
					_hissed = true
					Audio.play("air_hiss", -8.0, 0.1)
			elif off > 0.6:
				_hissed = false
		"pull":
			if randf() < delta * 14.0:
				_bubble()
		"plug":
			_ring -= delta / _ring_secs
			if _ring < -0.15:
				_plug_miss()


func _bubble() -> void:
	var p := _leak_pos() + Vector2(randf_range(-10, 10), -6)
	var life := randf_range(0.5, 0.9)
	_sparks.append({"p": to_fx(p), "v": Vector2(randf_range(-40, 40), randf_range(-120, -60)), "life": life,
		"max": life, "color": Color("d8f1ff"), "size": randf_range(6, 13), "g": -40.0})


func _press(_at: Vector2) -> void:
	match _phase:
		"find":
			_find_tap()
		"pull":
			_pull_tap()
		"plug":
			_plug_tap()


func _find_tap() -> void:
	var off := _off()
	if absf(off) > _window:
		_find_misses += 1
		mistake(_tire_c() + Vector2(0, -_tire_r() - 40.0), "Not there", 0.06)
		return
	progress()
	_phase = "stopping"
	Audio.play("air_hiss", -2.0)
	pop(_tire_c(), "Found it!", GREEN)
	var tw := create_tween()
	tw.tween_property(self, "_ang", _ang - off, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_phase = "pull"
		step("Tap fast to pull the nail out"))


func _pull_tap() -> void:
	_nail_taps += 1
	_nail_wob = 1.0
	_nail_out = float(_nail_taps) / _nail_needed
	if _nail_taps < _nail_needed:
		Audio.play("wrench_clink", -8.0, 0.15)
		shake(2.0)
		return
	_phase = "flying"
	Audio.play("air_hiss", 2.0)
	burst(_hole_c(), Color("d8f1ff"), 16, 420.0)
	pop(_hole_c() + Vector2(0, -_zoom_r() * 0.6), "Got it!", GREEN)
	var tw := create_tween()
	tw.tween_property(self, "_nail_out", 6.0, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_start_plug)


func _start_plug() -> void:
	_phase = "plug"
	_ring = 1.0
	step("Tap when the ring hits the hole")


func _ring_px() -> float:
	return _hole_r() + _ring * _zoom_r() * 0.7


## How far off the ring is, as a share of the hole's size (0 = spot on).
func _ring_err() -> float:
	return absf(_ring_px() - _hole_r()) / _hole_r()


func _plug_tap() -> void:
	var err := _ring_err()
	if err > 0.75:
		_plug_miss()
		return
	progress()
	_phase = "done"
	var perfect := err < 0.28
	_plug_grade = 1.0 if perfect else 0.8
	Audio.play("socket_click", 2.0)
	Audio.play("wrench_clink", -4.0)
	shake(6.0)
	var at := _hole_c()
	pop(at + Vector2(0, -_zoom_r() * 0.6), "Perfect!" if perfect else "Plugged!", GOLD if perfect else GREEN)
	burst(at, GOLD if perfect else GREEN, 18)
	var tw := create_tween()
	tw.tween_property(self, "_plug_in", 1.0, 0.18)
	tw.tween_interval(0.25)
	tw.tween_callback(func(): Audio.play("air_hiss", -6.0); _bounce = 1.0)
	tw.tween_property(self, "_psi", 35.0, 0.7)
	tw.tween_callback(func(): complete(_plug_grade - 0.1 * _find_misses - 0.12 * _plug_misses))


func _plug_miss() -> void:
	_plug_misses += 1
	mistake(_hole_c() + Vector2(0, -_zoom_r() * 0.6), "Missed it", 0.08)
	_ring = 1.0


# ================================================================ draw
func _draw_game() -> void:
	_draw_tire()
	_draw_marker()
	if _phase in ["find", "stopping"]:
		if _show_nail or _phase == "stopping":
			_draw_nail(_leak_pos(), (_leak_pos() - _tire_c()).normalized(), 1.0)
		_draw_gauge()
	else:
		_draw_zoom()


func _draw_tire() -> void:
	var c := _tire_c()
	var r := _tire_r() * (1.0 + sin(_bounce * PI * 3.0) * 0.03 * _bounce)
	MGDraw.circle(stage, c + Vector2(10, 14), r, Color(0, 0, 0, 0.25), 0.0)
	MGDraw.circle(stage, c, r, Color("2a2a2e"))
	# Tread blocks turn with the tire.
	for i in 28:
		var a := _ang + TAU * i / 28.0
		var v := Vector2(cos(a), sin(a))
		stage.draw_line(c + v * (r - 4.0), c + v * (r - 22.0), Color("1a1a1d"), 9.0, true)
	stage.draw_arc(c, r * 0.83, 0, TAU, 64, Color("3a3a40"), 6.0, true)
	MGDraw.circle(stage, c, r * 0.62, MGDraw.STEEL)
	MGDraw.circle(stage, c, r * 0.5, MGDraw.STEEL.darkened(0.12), 3.0)
	for i in 5:
		var a := _ang + TAU * i / 5.0
		var v := Vector2(cos(a), sin(a))
		MGDraw.poly(stage, PackedVector2Array([c + v * r * 0.18, c + v.rotated(0.28) * r * 0.46, c + v.rotated(-0.28) * r * 0.46]), Color("4a5260"), 3.0)
	MGDraw.circle(stage, c, r * 0.18, MGDraw.STEEL)
	for i in 5:
		var a := _ang + TAU * (i + 0.5) / 5.0
		MGDraw.bolt(stage, c + Vector2(cos(a), sin(a)) * r * 0.1, 7.0, a)
	stage.draw_arc(c, r * 0.58, PI * 1.05, PI * 1.45, 16, Color(1, 1, 1, 0.45), 6.0, true)


## The arrow and the soapy spray at the top of the tire.
func _draw_marker() -> void:
	var c := _tire_c()
	var r := _tire_r()
	var tip := c + Vector2(0, -r - 8.0)
	if _phase == "find":
		var w := _window * r
		stage.draw_arc(c, r - 10.0, TOP - _window, TOP + _window, 16, Color(GOLD, 0.35), 24.0, true)
		stage.draw_circle(tip + Vector2(0, 30), w * 0.6, Color(1, 1, 1, 0.06), true, -1.0, true)
	var bob := sin(elapsed * 6.0) * 5.0 if _phase == "find" else 0.0
	var t := tip + Vector2(0, -bob)
	MGDraw.poly(stage, PackedVector2Array([t, t + Vector2(-30, -40), t + Vector2(-11, -40), t + Vector2(-11, -70),
		t + Vector2(11, -70), t + Vector2(11, -40), t + Vector2(30, -40)]), GOLD)


func _draw_nail(p: Vector2, out: Vector2, scale: float) -> void:
	var lift := minf(_nail_out, 6.0) * 14.0 * scale
	var wob := sin(elapsed * 50.0) * 0.3 * _nail_wob
	var dir := out.rotated(wob)
	var head := p + dir * (8.0 * scale + lift)
	var alpha := 1.0 if _nail_out < 2.0 else clampf(1.0 - (_nail_out - 2.0) / 4.0, 0.0, 1.0)
	if alpha <= 0.0:
		return
	if _nail_out > 0.0:
		MGDraw.line(stage, p - dir * 4.0, head, Color(MGDraw.STEEL, alpha), 7.0 * scale, 3.0)
	MGDraw.circle(stage, head, 11.0 * scale, Color(MGDraw.STEEL.lightened(0.2), alpha), 3.0)
	if _phase == "find" and fmod(elapsed, 1.2) < 0.15:
		stage.draw_circle(head + Vector2(-3, -3) * scale, 4.0 * scale, Color.WHITE, true, -1.0, true)


## A magnified circle of tread around the hole, linked to the spot on the tire.
func _draw_zoom() -> void:
	var c := _gauge_c()
	var r := _zoom_r()
	var spot := _leak_pos()
	stage.draw_line(spot, c + (spot - c).normalized().rotated(0.5) * r, Color(1, 1, 1, 0.5), 4.0, true)
	stage.draw_line(spot, c + (spot - c).normalized().rotated(-0.5) * r, Color(1, 1, 1, 0.5), 4.0, true)
	MGDraw.circle(stage, spot, 20.0, Color(1, 1, 1, 0.15), 3.0)
	MGDraw.circle(stage, c, r + 10.0, MGDraw.STEEL_DARK)
	MGDraw.circle(stage, c, r, Color("2a2a2e"), 0.0)
	# Tread grooves.
	for i in range(-3, 4):
		var x := c.x + i * r * 0.32
		var h := sqrt(maxf(0.0, r * r - (x - c.x) * (x - c.x))) - 6.0
		stage.draw_line(Vector2(x, c.y - h), Vector2(x, c.y + h), Color("1a1a1d"), r * 0.1, true)
	var hole := _hole_c()
	if _phase in ["pull", "flying"]:
		MGDraw.circle(stage, hole, _hole_r() * 0.5, Color("0d0d0f"), 3.0)
		_draw_nail(hole, Vector2.UP, 2.6)
		if _phase == "pull":
			var k := float(_nail_taps) / _nail_needed
			MGDraw.box(stage, Rect2(c.x - r * 0.6, c.y + r * 0.72, r * 1.2, 22), Color(0, 0, 0, 0.6), 10.0, 3.0)
			MGDraw.box(stage, Rect2(c.x - r * 0.6 + 4, c.y + r * 0.72 + 4, (r * 1.2 - 8) * k, 14), GREEN, 7.0, 0.0)
	else:
		_draw_plug(hole)
	stage.draw_arc(c, r * 0.9, PI * 1.1, PI * 1.4, 16, Color(1, 1, 1, 0.3), 8.0, true)
	MGDraw.text(stage, c + Vector2(0, r + 40.0), "%d PSI" % roundi(_psi), 30, GREEN if _psi > 28.0 else UIStyle.CREAM)


func _draw_plug(p: Vector2) -> void:
	var hr := _hole_r()
	MGDraw.circle(stage, p, hr, Color("0d0d0f"), 3.0)
	if _plug_in > 0.5:
		MGDraw.circle(stage, p, hr * 0.85, Color("7a4a2a"), 3.0)
	if _phase == "plug":
		stage.draw_arc(p, hr, 0, TAU, 32, Color(1, 1, 1, 0.9), 4.0, true)
		var near := _ring_err() < 0.75
		MGDraw.arc(stage, p, maxf(4.0, _ring_px()), 0, TAU, GREEN if near else GOLD, 9.0, 3.0)
	# The plug tool: a T-handle that pushes down into the hole.
	var r := _zoom_r()
	var tip := p + Vector2(0, -hr * 1.2 + _plug_in * hr * 1.2)
	var top := tip + Vector2(0, -r * 0.55)
	MGDraw.line(stage, top, tip, MGDraw.STEEL, 12.0)
	MGDraw.line(stage, top + Vector2(-r * 0.3, 0), top + Vector2(r * 0.3, 0), Color("c0392b"), 22.0)


func _draw_gauge() -> void:
	var c := _gauge_c()
	var r := minf(stage.size.y * 0.28, stage.size.x * 0.11)
	MGDraw.circle(stage, c, r, UIStyle.CREAM)
	MGDraw.arc(stage, c, r * 0.78, deg_to_rad(150), deg_to_rad(390), Color("d8d2c3"), 10.0, 0.0)
	MGDraw.arc(stage, c, r * 0.78, deg_to_rad(150 + 240 * 28.0 / 40.0), deg_to_rad(150 + 240 * 36.0 / 40.0), GREEN, 10.0, 0.0)
	var a := deg_to_rad(150.0 + 240.0 * clampf(_psi / 40.0, 0.0, 1.0))
	MGDraw.line(stage, c, c + Vector2(cos(a), sin(a)) * r * 0.72, UIStyle.RED, 6.0, 2.0)
	MGDraw.circle(stage, c, 10.0, INK, 0.0)
	MGDraw.text(stage, c + Vector2(0, r * 0.45), "%d PSI" % roundi(_psi), 28, INK, 0)
	MGDraw.text(stage, c + Vector2(0, -r - 26.0), "Pressure", 28)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	if randf() > quality + 0.2:
		while absf(_off()) < 1.0:
			if not await next_frame():
				return
		auto_tap(stage.size / 2.0)
	var tight := _window * (0.35 if randf() < quality else 0.9)
	while _phase == "find":
		if absf(_off()) < tight:
			auto_tap(stage.size / 2.0)
		if not await next_frame():
			return
	while _phase != "pull":
		if not await next_frame():
			return
	while _phase == "pull":
		auto_tap(stage.size / 2.0)
		if not await wait(0.22):
			return
	while _phase != "plug":
		if not await next_frame():
			return
	if randf() > quality + 0.1:
		if not await wait(_ring_secs * 0.3):
			return
		auto_tap(stage.size / 2.0)
	var aim := 0.15 if randf() < quality else 0.6
	while _phase == "plug":
		if _ring_err() < aim or _ring_px() < _hole_r():
			auto_tap(stage.size / 2.0)
		if not await next_frame():
			return

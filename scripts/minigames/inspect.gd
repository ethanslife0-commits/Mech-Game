extends RepairGame
## Inspect: look the car over and tap the problem spots (a leak, a worn belt, a bulging
## tire, a warning light...) before time runs out. Tapping something that's fine costs
## a couple of seconds. Missed problems are shown at the end.
##
## params:
##   problems: Array of spot ids to find (default 2-3 random). Ids: leak, belt, tire,
##             flat, warning_light, windshield, taillight, exhaust, headlight, battery, rust.
## Harder: less time.

## Spot id -> where it is on the car (0..1 of the car box) and its name when found.
const SPOTS := {
	"tire": {"at": Vector2(0.8, 0.8), "name": "Bulging tire"},
	"flat": {"at": Vector2(0.2, 0.8), "name": "Low tire"},
	"leak": {"at": Vector2(0.64, 0.95), "name": "Oil leak"},
	"belt": {"at": Vector2(0.815, 0.33), "name": "Worn belt"},
	"battery": {"at": Vector2(0.945, 0.36), "name": "Corroded battery"},
	"warning_light": {"at": Vector2(0.6, 0.34), "name": "Warning light"},
	"windshield": {"at": Vector2(0.56, 0.25), "name": "Cracked glass"},
	"taillight": {"at": Vector2(0.03, 0.55), "name": "Broken taillight"},
	"exhaust": {"at": Vector2(0.03, 0.78), "name": "Smoky exhaust"},
	"headlight": {"at": Vector2(0.975, 0.56), "name": "Dead headlight"},
	"rust": {"at": Vector2(0.4, 0.62), "name": "Rust"},
}
const ALIASES := {
	"bulging_tire": "tire", "tires": "tire", "low_tire": "flat", "oil_leak": "leak", "worn_belt": "belt",
	"light": "warning_light", "check_engine": "warning_light", "glass": "windshield", "smoke": "exhaust",
}

var _problems: Array[String] = []
var _found: Array[String] = []
var _checked: Array[String] = []
var _time := 25.0
var _time_max := 25.0
var _wrong := 0
var _phase := "look"
var _body := Color("2f8f9d")


func start(params: Dictionary) -> void:
	setup("inspect", params, "Look it over",
		"Something's wrong with this car. Tap each problem you spot before time runs out.")
	for p in params.get("problems", []):
		var id := String(p).to_lower().replace(" ", "_")
		id = ALIASES.get(id, id)
		if SPOTS.has(id) and id not in _problems:
			_problems.append(id)
		elif not SPOTS.has(id):
			push_warning("inspect: no spot called '%s'" % p)
	if _problems.is_empty():
		var ids: Array = SPOTS.keys()
		ids.shuffle()
		for i in 2 + (1 if difficulty >= 0.5 else 0):
			_problems.append(ids[i])
	_time_max = lerpf(30.0, 16.0, difficulty)
	_time = _time_max
	_body = [Color("2f8f9d"), Color("b03a2e"), Color("3d6fb4"), Color("7d8b4a")][randi() % 4]
	_step_text()


func _step_text() -> void:
	step("Find the problems: %d / %d" % [_found.size(), _problems.size()])


# ================================================================ layout
func _car() -> Rect2:
	var s := stage.size
	var h := s.y * 0.74
	var w := minf(s.x * 0.9, h * 2.6)
	return Rect2((s.x - w) / 2.0, s.y * 0.17, w, h)


func _p(x: float, y: float) -> Vector2:
	var c := _car()
	return c.position + Vector2(x * c.size.x, y * c.size.y)


func _spot(id: String) -> Vector2:
	var a: Vector2 = SPOTS[id].at
	return _p(a.x, a.y)


func _wheel_r() -> float:
	return _car().size.x * 0.075


# ================================================================ play
func _press(at: Vector2) -> void:
	if _phase != "look":
		return
	var best := ""
	var best_d := 70.0
	for id in SPOTS:
		var d := at.distance_to(_spot(id))
		if d < best_d:
			best = id
			best_d = d
	if best == "" or best in _found or best in _checked:
		return
	if best in _problems:
		_find(best)
	else:
		_checked.append(best)
		_wrong += 1
		_time = maxf(0.0, _time - 2.0)
		mistake(_spot(best) + Vector2(0, -60), "Looks fine  -2s", 0.05, "ui_back")


func _find(id: String) -> void:
	progress()
	_found.append(id)
	Audio.play("check_slap", 0.0, 0.05)
	Audio.play("got_item", -8.0, 0.05)
	burst(_spot(id), GREEN, 14)
	pop(_spot(id) + Vector2(0, -70), SPOTS[id].name + "!", GREEN, 38)
	_step_text()
	if _found.size() == _problems.size():
		_phase = "done"
		var bonus := _time / _time_max * 0.1
		await get_tree().create_timer(0.6).timeout
		complete(0.9 + bonus - 0.08 * _wrong)


func _tick(delta: float) -> void:
	if _phase != "look":
		return
	_time -= delta
	if _time <= 0.0:
		_time_up()


func _time_up() -> void:
	_phase = "reveal"
	step("Time's up!")
	Audio.play("fail")
	await get_tree().create_timer(1.6).timeout
	complete(float(_found.size()) / _problems.size() * 0.8 - 0.08 * _wrong)


# ================================================================ draw
func _draw_game() -> void:
	_draw_timer()
	var ground := _p(0.0, 0.93).y
	stage.draw_rect(Rect2(10, ground, stage.size.x - 20, stage.size.y - ground - 10), Color(0, 0, 0, 0.12))
	_draw_car()
	for id in _found:
		_mark(id, GREEN)
	for id in _checked:
		var p := _spot(id)
		MGDraw.line(stage, p + Vector2(-16, -16), p + Vector2(16, 16), Color("8d96a6"), 7.0, 3.0)
		MGDraw.line(stage, p + Vector2(16, -16), p + Vector2(-16, 16), Color("8d96a6"), 7.0, 3.0)
	if _phase == "reveal":
		for id in _problems:
			if id not in _found:
				_mark(id, BAD)


func _mark(id: String, col: Color) -> void:
	var p := _spot(id)
	MGDraw.arc(stage, p, 46.0, 0, TAU, col, 7.0, 3.0)
	var below := p.y + 66.0 < stage.size.y - 24.0
	MGDraw.tag(stage, p + Vector2(0, 66.0 if below else -66.0), SPOTS[id].name, 24, col)


func _draw_timer() -> void:
	var r := Rect2(stage.size.x * 0.2, 18, stage.size.x * 0.6, 30)
	MGDraw.box(stage, r, Color(0, 0, 0, 0.5), 14.0, 4.0)
	var k := clampf(_time / _time_max, 0.0, 1.0)
	var col := GREEN if k > 0.5 else (GOLD if k > 0.25 else BAD)
	if k > 0.0:
		MGDraw.box(stage, Rect2(r.position + Vector2(5, 5), Vector2((r.size.x - 10) * k, r.size.y - 10)), col, 8.0, 0.0)
	MGDraw.text(stage, Vector2(r.end.x + 50, r.get_center().y), "%ds" % ceili(maxf(0.0, _time)), 30)


func _has(id: String) -> bool:
	return id in _problems


func _draw_car() -> void:
	var t := elapsed
	# Exhaust smoke behind the car.
	if _has("exhaust"):
		for k in 4:
			var f := fmod(t * 0.6 + k * 0.25, 1.0)
			var p := _p(0.02, 0.78) + Vector2(-20.0 - f * 90.0, -f * 40.0)
			stage.draw_circle(p, 10.0 + f * 26.0, Color(0.55, 0.55, 0.6, 0.6 * (1.0 - f)), true, -1.0, true)
	MGDraw.line(stage, _p(0.06, 0.78), _p(0.0, 0.78), MGDraw.STEEL_DARK, 12.0)
	# Body.
	var body := PackedVector2Array()
	for v in [Vector2(0.02, 0.48), Vector2(0.06, 0.42), Vector2(0.24, 0.4), Vector2(0.32, 0.17), Vector2(0.6, 0.15),
			Vector2(0.7, 0.4), Vector2(0.98, 0.46), Vector2(0.995, 0.7), Vector2(0.97, 0.8), Vector2(0.03, 0.8), Vector2(0.01, 0.7)]:
		body.append(_p(v.x, v.y))
	MGDraw.poly(stage, body, _body)
	stage.draw_line(_p(0.06, 0.5), _p(0.96, 0.52), _body.lightened(0.25), 5.0)
	stage.draw_line(_p(0.27, 0.45), _p(0.27, 0.78), _body.darkened(0.3), 3.0)
	stage.draw_line(_p(0.5, 0.42), _p(0.5, 0.78), _body.darkened(0.3), 3.0)
	if _has("rust"):
		for k in 5:
			stage.draw_circle(_spot("rust") + Vector2(cos(k * 2.1) * 22.0, sin(k * 1.7) * 12.0), 9.0 + k * 2.0, Color("8a4a1f", 0.85), true, -1.0, true)
	# Windows: the windshield (cracked?) and the dash light behind it.
	MGDraw.poly(stage, _pts([Vector2(0.34, 0.2), Vector2(0.48, 0.2), Vector2(0.48, 0.39), Vector2(0.28, 0.39)]), Color("9fd3e6"), 3.0)
	MGDraw.poly(stage, _pts([Vector2(0.5, 0.2), Vector2(0.59, 0.19), Vector2(0.67, 0.39), Vector2(0.5, 0.39)]), Color("9fd3e6"), 3.0)
	var dash := _spot("warning_light")
	MGDraw.box(stage, Rect2(dash - Vector2(30, 12), Vector2(60, 24)), Color("2a2e38"), 6.0, 3.0)
	if _has("warning_light") and fmod(t, 0.8) < 0.5:
		MGDraw.circle(stage, dash, 10.0, UIStyle.ORANGE, 2.0)
		stage.draw_circle(dash, 16.0, Color(UIStyle.ORANGE, 0.3), true, -1.0, true)
	if _has("windshield"):
		var c := _spot("windshield")
		for k in 5:
			var a := k * TAU / 5.0 + 0.3
			stage.draw_polyline(PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * 18.0, c + Vector2(cos(a + 0.4), sin(a + 0.4)) * 34.0]), Color.WHITE, 3.0, true)
	stage.draw_line(_p(0.36, 0.22), _p(0.31, 0.36), Color(1, 1, 1, 0.5), 4.0)
	# Lights.
	var tail := _spot("taillight")
	MGDraw.box(stage, Rect2(tail - Vector2(12, 18), Vector2(24, 36)), Color("e74c3c") if not _has("taillight") else Color("6b2a24"), 6.0, 3.0)
	if _has("taillight"):
		stage.draw_polyline(PackedVector2Array([tail + Vector2(-8, -14), tail + Vector2(4, -2), tail + Vector2(-4, 6), tail + Vector2(8, 14)]), Color.WHITE, 3.0)
	var head := _spot("headlight")
	var lit := not _has("headlight")
	if lit:
		stage.draw_circle(head + Vector2(18, 0), 30.0, Color(1, 0.95, 0.6, 0.25), true, -1.0, true)
	MGDraw.box(stage, Rect2(head - Vector2(14, 16), Vector2(28, 32)), Color("fff3b0") if lit else Color("6c7380"), 6.0, 3.0)
	_draw_bay()
	_draw_wheel(_spot("flat"), _has("flat"), false)
	_draw_wheel(_spot("tire"), false, _has("tire"))
	if _has("leak"):
		var lp := _spot("leak")
		MGDraw.box(stage, Rect2(lp + Vector2(-60, -6), Vector2(120, 18)), Color("2b1d14"), 9.0, 3.0)
		var f := fmod(t * 1.5, 1.0)
		stage.draw_circle(_p(0.64, 0.8) + Vector2(0, f * (lp.y - _p(0.64, 0.8).y)), 7.0, Color("2b1d14"), true, -1.0, true)


func _pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in list:
		out.append(_p(v.x, v.y))
	return out


## The engine bay with the hood propped open: belt, pulleys, battery.
func _draw_bay() -> void:
	var w := _car().size.x
	MGDraw.poly(stage, _pts([Vector2(0.7, 0.4), Vector2(0.73, 0.37), Vector2(0.93, 0.0), Vector2(0.97, 0.03), Vector2(0.75, 0.42)]), _body.darkened(0.15))
	MGDraw.line(stage, _p(0.965, 0.45), _p(0.94, 0.05), MGDraw.STEEL_DARK, 4.0, 2.0)
	MGDraw.poly(stage, _pts([Vector2(0.71, 0.42), Vector2(0.98, 0.45), Vector2(0.98, 0.5), Vector2(0.71, 0.48)]), Color("1c1f26"), 3.0)
	MGDraw.box(stage, Rect2(_p(0.73, 0.26), _p(0.9, 0.46) - _p(0.73, 0.26)), Color("5b616b"), 10.0, 3.0)
	stage.draw_rect(Rect2(_p(0.745, 0.28), Vector2(w * 0.14, 6)), Color(1, 1, 1, 0.2))
	var a := _p(0.775, 0.32)
	var b := _p(0.86, 0.35)
	var ra := w * 0.026
	var rb := w * 0.019
	var worn := _has("belt")
	var belt := Color("6b4a35") if worn else Color("2a2a2e")
	MGDraw.line(stage, a + Vector2(0, -ra), b + Vector2(0, -rb), belt, 9.0, 3.0)
	MGDraw.line(stage, a + Vector2(0, ra), b + Vector2(0, rb), belt, 9.0, 3.0)
	MGDraw.circle(stage, a, ra - 2.0, MGDraw.STEEL, 3.0)
	MGDraw.circle(stage, a, ra * 0.35, MGDraw.STEEL_DARK, 2.0)
	MGDraw.circle(stage, b, rb - 2.0, MGDraw.STEEL, 3.0)
	if worn:
		for k in 3:
			var p := a.lerp(b, 0.25 + k * 0.25) + Vector2(0, lerpf(ra, rb, 0.25 + k * 0.25))
			stage.draw_line(p + Vector2(-4, -5), p + Vector2(4, 6), Color.WHITE, 3.0)
	var bat := _spot("battery")
	var bs := Vector2(w * 0.055, w * 0.05)
	MGDraw.box(stage, Rect2(bat - bs / 2.0, bs), Color("2b2f38"), 6.0, 3.0)
	MGDraw.circle(stage, bat + Vector2(-bs.x * 0.25, -bs.y * 0.55), 6.0, UIStyle.RED, 2.0)
	MGDraw.circle(stage, bat + Vector2(bs.x * 0.25, -bs.y * 0.55), 6.0, Color("3a3f4a"), 2.0)
	if _has("battery"):
		for k in 5:
			stage.draw_circle(bat + Vector2(-bs.x * 0.35 + k * 5.0, -bs.y * 0.55 + (k % 2) * 5.0), 7.0, Color("c8f0d0"), true, -1.0, true)


func _draw_wheel(c: Vector2, flat: bool, bulge: bool) -> void:
	var r := _wheel_r()
	var squash := Vector2(1.0, 1.0)
	var pos := c
	if flat:
		squash = Vector2(1.12, 0.82)
		pos = c + Vector2(0, r * 0.18)
	stage.draw_set_transform(_shake_vec + pos, 0.0, squash)
	MGDraw.circle(stage, Vector2.ZERO, r, Color("2a2a2e"))
	if bulge:
		MGDraw.circle(stage, Vector2(r * 0.62, -r * 0.55), r * 0.36, Color("2a2a2e"))
		stage.draw_arc(Vector2(r * 0.62, -r * 0.55), r * 0.22, PI * 1.2, PI * 1.7, 8, Color(1, 1, 1, 0.3), 3.0, true)
	MGDraw.circle(stage, Vector2.ZERO, r * 0.55, MGDraw.STEEL)
	MGDraw.circle(stage, Vector2.ZERO, r * 0.2, MGDraw.STEEL_DARK, 3.0)
	stage.draw_set_transform(_shake_vec)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(1.0):
		return
	var todo := _problems.duplicate()
	todo.shuffle()
	for id in todo:
		if randf() > quality + 0.2:
			for other in SPOTS:
				if other not in _problems and other not in _checked:
					auto_tap(_spot(other))
					break
			if not await wait(0.8):
				return
		# A sloppy look sometimes misses one entirely and runs the clock out.
		if randf() > quality + 0.45:
			continue
		auto_tap(_spot(id) + Vector2(randf_range(-20, 20), randf_range(-20, 20)))
		if not await wait(lerpf(2.2, 0.9, quality)):
			return

extends RepairGame
## Socket: pick the socket that fits the bolts, then crack each bolt loose with the
## ratchet by tapping when the swinging needle is in the green.
##
## params:
##   right: String     the bolt size ("9/16"). Default: random.
##   bolts: int        how many bolts (default 3-4).
##   force_drop: bool  the last bolt always slips and drops (Scene 9).
## On night jobs (quiet) slips add noise, and rushing or slipping on the last bolt
## drops it: a loud clang (noise 1.0).

const SIZES := {
	"8mm": 8.0, "10mm": 10.0, "11mm": 11.0, "12mm": 12.0, "13mm": 13.0, "14mm": 14.0, "15mm": 15.0,
	"17mm": 17.0, "7/16": 11.1, "1/2": 12.7, "9/16": 14.3, "5/8": 15.9, "3/4": 19.1,
}
## Taps closer together than this on the last bolt count as rushing.
const RUSH_SECS := 0.45

var _right := ""
var _sockets: Array[String] = []
var _bolts := 3
var _turns := 3
var _force_drop := false

var _phase := "pick"
var _bolt := 0
var _crank := 0
var _bolt_rot: Array[float] = []
var _bolt_out: Array[float] = []
var _removed: Array[bool] = []
var _shook: Array[float] = []
var _tray_alpha := 1.0
var _fly := 0.0
var _fly_from := Vector2.ZERO
var _ratchet_at := Vector2.ZERO
var _swing := 0.0
var _needle := 0.0
var _needle_phase := 0.0
var _period := 1.4
var _zone_c := 0.0
var _zone_w := 30.0
var _zone_flash := 0.0
var _last_tap := -10.0
var _shaky := false
var _drop_t := -1.0
var _in_tray := 0

var _wrong_picks := 0
var _slips := 0
var _grades: Array[float] = []


func start(params: Dictionary) -> void:
	setup("socket", params, "Unbolt it",
		"Pick the socket that fits. Then tap when the needle is in the green to turn the bolt.")
	_bolts = clampi(int(params.get("bolts", 3 + randi() % 2)), 1, 6)
	_turns = 3 if difficulty < 0.7 else 4
	_force_drop = bool(params.get("force_drop", false))
	_period = lerpf(1.6, 0.95, difficulty)
	_zone_w = lerpf(40.0, 18.0, difficulty)
	_right = String(params.get("right", ""))
	if not SIZES.has(_right):
		_right = SIZES.keys()[randi() % SIZES.size()]
	_pick_sockets(5 + roundi(difficulty * 2.0))
	for i in _bolts:
		_bolt_rot.append(randf() * TAU)
		_bolt_out.append(0.0)
		_removed.append(false)
	for i in _sockets.size():
		_shook.append(0.0)
	step("Pick the %s socket" % _right)


## The right one plus the sizes easiest to mix it up with.
func _pick_sockets(count: int) -> void:
	var mm: float = SIZES[_right]
	var others: Array = SIZES.keys()
	others.erase(_right)
	others.sort_custom(func(a: String, b: String) -> bool: return absf(SIZES[a] - mm) < absf(SIZES[b] - mm))
	var pool := others.slice(0, count + 1)
	pool.shuffle()
	_sockets = [_right]
	# The kid's wrong tools from the flashback are always in the mix for 9/16.
	if _right == "9/16":
		_sockets.append_array(["14mm", "1/2"])
	for s in pool:
		if _sockets.size() < count and s not in _sockets:
			_sockets.append(s)
	_sockets.shuffle()


# ================================================================ layout
func _flange_c() -> Vector2:
	return Vector2(stage.size.x * 0.27, stage.size.y * 0.5)


func _flange_r() -> float:
	return minf(stage.size.y * 0.4, stage.size.x * 0.2)


func _bolt_pos(i: int) -> Vector2:
	var off := PI / 4.0 if _bolts == 4 else 0.0
	var a := -PI / 2.0 + TAU * i / _bolts + off
	if _bolts == 1:
		return _flange_c()
	return _flange_c() + Vector2(cos(a), sin(a)) * _flange_r() * 0.68


func _bolt_r() -> float:
	return _flange_r() * 0.15


func _tray_rect() -> Rect2:
	var x0 := stage.size.x * 0.52
	return Rect2(x0, stage.size.y * 0.05, stage.size.x * 0.95 - x0, stage.size.y * 0.9)


func _cols() -> int:
	return _sockets.size() if _sockets.size() <= 4 else ceili(_sockets.size() / 2.0)


func _cell(i: int) -> Rect2:
	var t := _tray_rect()
	var cols := _cols()
	var rows := ceili(_sockets.size() / float(cols))
	var w := t.size.x / cols
	var h := t.size.y / rows
	var row := i / cols
	var in_row := mini(cols, _sockets.size() - row * cols)
	var x := t.position.x + (t.size.x - in_row * w) / 2.0 + (i % cols) * w
	return Rect2(x, t.position.y + row * h, w, h).grow(-8)


func _socket_r(size_name: String) -> float:
	var cell := _cell(0)
	return minf(cell.size.x * 0.36, cell.size.y * 0.26) * (0.62 + float(SIZES[size_name]) / 19.0 * 0.38)


## The magnet dish the loose bolts go in.
func _dish() -> Vector2:
	return _flange_c() + Vector2(_flange_r() * 1.05, _flange_r() * 0.82)


func _gauge_c() -> Vector2:
	return Vector2(stage.size.x * 0.76, stage.size.y * 0.72)


func _gauge_r() -> float:
	return minf(stage.size.y * 0.5, stage.size.x * 0.17)


# ================================================================ play
func _tick(delta: float) -> void:
	_needle_phase += delta * TAU / _period
	_needle = 80.0 * sin(_needle_phase)
	_zone_flash = move_toward(_zone_flash, 0.0, delta * 3.0)
	for i in _shook.size():
		_shook[i] = move_toward(_shook[i], 0.0, delta * 3.0)


func _press(at: Vector2) -> void:
	match _phase:
		"pick":
			for i in _sockets.size():
				if _cell(i).has_point(at):
					_pick(i)
					return
		"turn":
			_crank_tap()


func _pick(i: int) -> void:
	var cell := _cell(i)
	if _sockets[i] != _right:
		_wrong_picks += 1
		_shook[i] = 1.0
		mistake(cell.get_center(), "Doesn't fit!", 0.15)
		return
	progress()
	_phase = "fit"
	_fly_from = cell.get_center()
	Audio.play("socket_click")
	if _right == "9/16":
		# The callback to the flashback: this time it's the right one.
		Audio.play("got_item", -4.0, 0.0)
		pop(cell.get_center() + Vector2(0, -40), "That's the one.", GOLD, 46)
		burst(cell.get_center(), GOLD, 22, 520.0, 7.0)
	else:
		pop(cell.get_center() + Vector2(0, -40), "Fits!", GREEN)
		burst(cell.get_center(), GREEN, 14)
	var tw := create_tween()
	tw.tween_property(self, "_tray_alpha", 0.0, 0.35)
	tw.parallel().tween_property(self, "_fly", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_on_fitted)


func _on_fitted() -> void:
	Audio.play("socket_click", 2.0)
	burst(_bolt_pos(0), MGDraw.STEEL, 10, 260.0)
	_ratchet_at = _bolt_pos(0)
	_start_bolt(0)


func _start_bolt(i: int) -> void:
	_bolt = i
	_crank = 0
	_phase = "turn"
	_new_zone()
	if i == _bolts - 1 and (quiet or _force_drop) and _bolts > 1:
		step("Last bolt. Easy... don't rush it")
	else:
		step("Tap when the needle's in the green")


func _new_zone() -> void:
	var c := randf_range(-48.0, 48.0)
	# Keep the new zone away from the needle so it isn't a free tap.
	if absf(c - _needle) < _zone_w:
		c = clampf(-c, -48.0, 48.0)
	_zone_c = c


func _crank_tap() -> void:
	var at := _bolt_pos(_bolt)
	var last_bolt := _bolt == _bolts - 1
	if last_bolt and elapsed - _last_tap < RUSH_SECS:
		_shaky = true
	_last_tap = elapsed
	var off := absf(_needle - _zone_c)
	if off > _zone_w / 2.0:
		_slips += 1
		if last_bolt:
			_shaky = true
		_swing_anim(0.35)
		mistake(at + Vector2(0, -70), "Slipped!", 0.1)
		return
	progress()
	var perfect := off <= _zone_w * 0.18
	_grades.append(1.0 if perfect else 0.82)
	Audio.play("ratchet", 0.0, 0.1)
	_zone_flash = 1.0
	shake(3.0)
	if perfect:
		pop(at + Vector2(0, -70), "Perfect!", GOLD)
		burst(at, GOLD, 10, 300.0)
	else:
		pop(at + Vector2(0, -70), "Good", GREEN, 36)
	_swing_anim(1.0)
	_crank += 1
	var tw := create_tween()
	tw.tween_method(_set_rot.bind(_bolt, _bolt_rot[_bolt]), 0.0, 1.0, 0.25).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_set_out.bind(_bolt), _bolt_out[_bolt], float(_crank) / _turns, 0.25)
	if _crank >= _turns:
		_phase = "loose"
		tw.tween_callback(_bolt_loose)
	else:
		_new_zone()


func _set_rot(k: float, i: int, from: float) -> void:
	_bolt_rot[i] = from - k * PI / 3.0


func _set_out(v: float, i: int) -> void:
	_bolt_out[i] = v


func _swing_anim(amount: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_swing", amount, 0.08)
	tw.tween_property(self, "_swing", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bolt_loose() -> void:
	var last := _bolt == _bolts - 1
	if last and (_force_drop or (quiet and _shaky)):
		_drop()
		return
	_removed[_bolt] = true
	_in_tray += 1
	Audio.play("wrench_clink", -8.0, 0.1)
	burst(_bolt_pos(_bolt), MGDraw.STEEL, 8, 220.0)
	if last:
		_phase = "done"
		step("All loose!")
		await get_tree().create_timer(0.4).timeout
		complete(_score())
		return
	_phase = "move"
	var tw := create_tween()
	tw.tween_property(self, "_ratchet_at", _bolt_pos(_bolt + 1), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): Audio.play("socket_click"); _start_bolt(_bolt + 1))


## The bolt slips out of the socket and hits the floor.
func _drop() -> void:
	_phase = "drop"
	_removed[_bolt] = true
	step("Oh no...")
	_drop_t = 0.0
	var tw := create_tween()
	tw.tween_property(self, "_drop_t", 1.0, 0.55).set_ease(Tween.EASE_IN)
	tw.tween_callback(_on_drop_landed)


func _on_drop_landed() -> void:
	Audio.play("bolt_drop", 4.0, 0.0)
	shake(26.0)
	noise = 1.0
	_noise_pulse = 1.0
	pop(Vector2(_bolt_pos(_bolt).x, stage.size.y - 90.0), "CLANG!", BAD, 72)
	await get_tree().create_timer(1.0).timeout
	complete(maxf(0.1, _score() - 0.15))


func _score() -> float:
	var g := 0.0
	for x in _grades:
		g += x
	g = g / maxf(1.0, _grades.size())
	return clampf(g - 0.12 * _wrong_picks - 0.06 * _slips, 0.05, 1.0)


# ================================================================ draw
func _draw_game() -> void:
	_draw_flange()
	if _tray_alpha > 0.0:
		_draw_tray()
	if _phase in ["turn", "move", "loose", "done", "drop"]:
		_draw_ratchet()
		_draw_gauge()
	if _phase == "fit":
		var to := _bolt_pos(0)
		var p := _fly_from.lerp(to, _fly) + Vector2(0, -sin(_fly * PI) * 120.0)
		_draw_socket(p, _right, lerpf(_socket_r(_right), _bolt_r() * 1.35, _fly), true)


func _draw_flange() -> void:
	var c := _flange_c()
	var r := _flange_r()
	# Exhaust pipe going back, the flange, the pipe opening.
	MGDraw.box(stage, Rect2(c.x - r * 0.42, 4.0, r * 0.84, c.y), Color("7d6a5c"), 6.0)
	stage.draw_rect(Rect2(c.x - r * 0.3, 8.0, r * 0.12, c.y - 8.0), Color(1, 1, 1, 0.15))
	MGDraw.circle(stage, c + Vector2(6, 8), r + 4.0, Color(0, 0, 0, 0.25), 0.0)
	MGDraw.circle(stage, c, r, MGDraw.RUST)
	MGDraw.circle(stage, c, r * 0.9, MGDraw.RUST.lightened(0.08), 0.0)
	stage.draw_arc(c, r * 0.82, PI * 1.05, PI * 1.5, 16, Color(1, 1, 1, 0.25), 6.0, true)
	MGDraw.circle(stage, c, r * 0.42, Color("2a2024"))
	MGDraw.circle(stage, c + Vector2(r * 0.06, r * 0.06), r * 0.3, Color("120d10"), 0.0)
	for i in _bolts:
		var p := _bolt_pos(i)
		if _removed[i] and not (_phase == "drop" and i == _bolt):
			# An empty hole where the bolt was.
			MGDraw.circle(stage, p, _bolt_r() * 0.55, Color("1a1214"))
			continue
		if _phase == "drop" and i == _bolt:
			MGDraw.circle(stage, p, _bolt_r() * 0.55, Color("1a1214"))
			p = p.lerp(Vector2(p.x + 40.0, stage.size.y + 80.0), _drop_t)
		var out := _bolt_out[i]
		# Thread showing as the bolt backs out.
		if out > 0.0:
			MGDraw.circle(stage, p + Vector2(6, 6) * out, _bolt_r() * 0.7, Color("8d969f"), 3.0)
		MGDraw.bolt(stage, p - Vector2(4, 4) * out, _bolt_r() * (1.0 + out * 0.12), _bolt_rot[i] + (_drop_t * 9.0 if _drop_t > 0.0 and i == _bolt else 0.0))
	if _phase == "pick":
		MGDraw.tag(stage, c + Vector2(0, r + 0.0), "Bolts: " + _right, 32, UIStyle.ORANGE)
	# The magnet dish the loose bolts go in.
	var dish := _dish()
	MGDraw.circle(stage, dish, r * 0.26, Color("4a5260"))
	MGDraw.circle(stage, dish, r * 0.19, Color("323844"), 3.0)
	for k in _in_tray:
		MGDraw.bolt(stage, dish + Vector2(-r * 0.08 + (k % 3) * r * 0.08, -r * 0.04 + (k / 3) * r * 0.08), r * 0.06, k * 0.7)


func _draw_tray() -> void:
	var a := _tray_alpha
	var t := _tray_rect()
	stage.draw_set_transform(_shake_vec + Vector2((1.0 - a) * 200.0, 0))
	MGDraw.box(stage, t, Color(0.12, 0.13, 0.17, 0.85 * a), 24.0)
	for i in _sockets.size():
		if _phase == "fit" and _sockets[i] == _right:
			continue
		var cell := _cell(i)
		var wob := sin(elapsed * 40.0) * 10.0 * _shook[i]
		var c := cell.get_center() + Vector2(wob, -cell.size.y * 0.1)
		_draw_socket(c, _sockets[i], _socket_r(_sockets[i]), false)
		MGDraw.tag(stage, Vector2(cell.get_center().x, cell.end.y - 26.0), _sockets[i], 32,
			Color("ffb3a8") if _shook[i] > 0.0 else UIStyle.CREAM)
	stage.draw_set_transform(_shake_vec)


## A socket seen from above at an angle: the body and the hex opening on top.
func _draw_socket(c: Vector2, size_name: String, r: float, glow: bool) -> void:
	var h := r * 1.0
	if glow:
		MGDraw.circle(stage, c, r * 1.5, Color(GOLD, 0.35) if _right == "9/16" else Color(GREEN, 0.3), 0.0)
	var body := Rect2(c.x - r, c.y - h * 0.15, r * 2.0, h)
	MGDraw.box(stage, body, MGDraw.STEEL_DARK.lightened(0.15), r * 0.4)
	stage.draw_rect(Rect2(body.position.x + r * 0.25, body.position.y + 6, r * 0.3, h - 14), Color(1, 1, 1, 0.25))
	var top := _ellipse(c - Vector2(0, h * 0.15), r, r * 0.55)
	MGDraw.poly(stage, top, MGDraw.STEEL)
	var mm: float = SIZES[size_name]
	var hole := _hex_squash(c - Vector2(0, h * 0.15), r * (0.42 + mm / 19.0 * 0.28), 0.55)
	MGDraw.poly(stage, hole, Color("23262c"), 3.0)


func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _hex_squash(c: Vector2, r: float, sy: float) -> PackedVector2Array:
	var pts := MGDraw.ngon(Vector2.ZERO, r, 6, PI / 6.0)
	for i in pts.size():
		pts[i] = c + Vector2(pts[i].x, pts[i].y * sy)
	return pts


func _draw_ratchet() -> void:
	var c := _ratchet_at
	var br := _bolt_r()
	# The handle lies off to the left, away from the gauge; a turn swings it down.
	var ang := deg_to_rad(160.0) - _swing * 0.6
	var dir := Vector2(cos(ang), sin(ang))
	var length := _flange_r() * 0.95
	var end := c + dir * length
	MGDraw.line(stage, c, end, MGDraw.STEEL, br * 0.75)
	stage.draw_line(c + dir * br + Vector2(0, -br * 0.18), end + Vector2(0, -br * 0.18), Color(1, 1, 1, 0.35), br * 0.18, true)
	MGDraw.line(stage, c + dir * length * 0.6, end, Color("b33a2e"), br * 0.95)
	MGDraw.circle(stage, c, br * 1.4, MGDraw.STEEL)
	MGDraw.circle(stage, c, br * 0.9, MGDraw.STEEL.darkened(0.15), 3.0)
	stage.draw_arc(c, br * 1.1, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.5), 4.0, true)


func _draw_gauge() -> void:
	var c := _gauge_c()
	var r := _gauge_r()
	var deg := func(d: float) -> float: return -PI / 2.0 + deg_to_rad(d)
	# Back plate.
	var plate := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		plate.append(c + Vector2(cos(a), sin(a)) * (r + 26.0))
	plate.append(c + Vector2(r + 26.0, 30.0))
	plate.append(c + Vector2(-r - 26.0, 30.0))
	MGDraw.poly(stage, plate, Color("1d2230"))
	var band := r * 0.2
	MGDraw.arc(stage, c, r - band, deg.call(-85.0), deg.call(85.0), Color("c0392b"), band)
	var z0 := _zone_c - _zone_w / 2.0
	var z1 := _zone_c + _zone_w / 2.0
	var green := GREEN.lerp(Color.WHITE, _zone_flash * 0.7)
	MGDraw.arc(stage, c, r - band, deg.call(z0), deg.call(z1), green, band + 6.0, 3.0)
	var pw := _zone_w * 0.18
	MGDraw.arc(stage, c, r - band, deg.call(_zone_c - pw), deg.call(_zone_c + pw), GOLD, band + 6.0, 0.0)
	for d in range(-80, 81, 20):
		var a: float = deg.call(float(d))
		var v := Vector2(cos(a), sin(a))
		stage.draw_line(c + v * (r - band * 2.0 - 6.0), c + v * (r - band * 2.0 - 22.0), Color(1, 1, 1, 0.45), 4.0, true)
	var na: float = deg.call(_needle)
	var tip := c + Vector2(cos(na), sin(na)) * (r - 6.0)
	MGDraw.line(stage, c, tip, UIStyle.CREAM, 9.0)
	MGDraw.circle(stage, c, 20.0, UIStyle.ORANGE)
	# Progress: one pip per turn this bolt needs.
	for i in _turns:
		var p := c + Vector2((i - (_turns - 1) / 2.0) * 44.0, -r * 0.42)
		MGDraw.circle(stage, p, 14.0, GREEN if i < _crank else Color("3a4152"))
	MGDraw.text(stage, c + Vector2(0, -r - 52.0), "Bolt %d / %d" % [mini(_bolt + 1, _bolts), _bolts], 32)
	if _phase == "turn" and _crank == 0 and _bolt == 0:
		MGDraw.text(stage, c + Vector2(0, 58), "TAP!", 36, GOLD.lerp(Color.WHITE, 0.5 + 0.5 * sin(elapsed * 8.0)))


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.9):
		return
	if randf() > quality + 0.2:
		var wrong := (_sockets.find(_right) + 1) % _sockets.size()
		auto_tap(_cell(wrong).get_center())
		if not await wait(0.8):
			return
	auto_tap(_cell(_sockets.find(_right)).get_center())
	while alive():
		if _phase != "turn":
			if not await next_frame():
				return
			continue
		var r := randf()
		# Aim at the middle (perfect), near an edge (good) or outside the green (a slip),
		# and tap on the frame closest to that point, so it works at any frame rate.
		var target := _zone_c
		var tolerance := _zone_w * 0.5
		if r >= quality:
			var side := 1.0 if randf() < 0.5 else -1.0
			if r < quality + (1.0 - quality) * 0.5:
				target = _zone_c + side * _zone_w * 0.32
			else:
				target = clampf(_zone_c + side * _zone_w * 1.4, -78.0, 78.0)
				tolerance = 40.0
		var waited := 0.0
		while alive() and _phase == "turn":
			var step_dt := maxf(get_process_delta_time(), 1.0 / 240.0)
			var next := 80.0 * sin(_needle_phase + step_dt * TAU / _period)
			var now_off := absf(_needle - target)
			if (now_off < tolerance and now_off <= absf(next - target)) or waited > 6.0:
				auto_tap(stage.size / 2.0)
				break
			if not await next_frame():
				return
			waited += get_process_delta_time()
		if not await wait(0.6):
			return

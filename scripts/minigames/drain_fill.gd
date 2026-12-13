extends RepairGame
## Drain and fill: crack the drain plug, let the old fluid run out, plug it when it's
## empty, then hold to pour the new fluid and let go at the FULL line. The pour keeps
## glugging for a moment after you let go, so you have to stop a little early.
##
## params:
##   fluid: "oil" | "coolant" | "washer" | "resin"   colors and labels (default "oil")
##   drain: bool   drain first (default true for oil and coolant; washer and resin just fill)
## Closing the plug early leaves old fluid in; overfilling spills (noise on night jobs).

const FLUIDS := {
	"oil": {"name": "Oil", "tank": "Oil Pan", "old": Color("2b1d14"), "new": Color("e8a820"), "drain": true},
	"coolant": {"name": "Coolant", "tank": "Radiator", "old": Color("8a5a2b"), "new": Color("3fd16b"), "drain": true},
	"washer": {"name": "Washer Fluid", "tank": "Washer Tank", "old": Color("9fb7c2"), "new": Color("3fa9f5"), "drain": false},
	"resin": {"name": "Resin", "tank": "Injector", "old": Color("cfc7a0"), "new": Color("f5e27a"), "drain": false},
}
const EMPTY := 0.06
const LAG_SECS := 0.28

var _fluid: Dictionary
var _drain := true
var _phase := "open"
var _level := 0.0
var _pan_fill := 0.0
var _plug_taps := 0
var _plug_needed := 2
var _plug_rot := 0.0
var _plug_out := 0.0
var _empty_wait := 0.0
var _drain_score := 1.0
var _target := 0.78
var _band := 0.09
var _flow := 0.0
var _pouring := false
var _pour_rate := 0.25
var _glug := 0.0
var _spill := 0.0
var _jug_in := 0.0
var _pour_t := 0.0
var _fill_sound := false


func start(params: Dictionary) -> void:
	var id := String(params.get("fluid", "oil"))
	_fluid = FLUIDS.get(id, FLUIDS.oil)
	_drain = bool(params.get("drain", _fluid.drain))
	setup("drain_fill", params, "Change the " + String(_fluid.name).to_lower(),
		"Tap the plug to open it and plug it when it's empty. Hold to pour new fluid, let go at the line.")
	_band = lerpf(0.13, 0.06, difficulty)
	_pour_rate = lerpf(0.24, 0.36, difficulty)
	_plug_needed = 2 + roundi(difficulty)
	_target = randf_range(0.7, 0.8)
	if _drain:
		_level = randf_range(0.72, 0.82)
		step("Tap the drain plug to open it")
	else:
		_level = randf_range(0.18, 0.3)
		_start_fill()


# ================================================================ layout
func _tank() -> Rect2:
	var s := stage.size
	var w := minf(s.x * 0.28, s.y * 0.72)
	return Rect2(s.x * 0.27 - w / 2.0, s.y * 0.27, w, s.y * 0.5)


func _inner() -> Rect2:
	return _tank().grow(-10)


func _level_y(level: float) -> float:
	var r := _inner()
	return r.end.y - r.size.y * level


func _plug_c() -> Vector2:
	var t := _tank()
	return Vector2(t.get_center().x, t.end.y + 18.0)


func _pan() -> Rect2:
	var t := _tank()
	return Rect2(t.position.x - 40.0, stage.size.y * 0.85, t.size.x + 80.0, stage.size.y * 0.11)


func _neck() -> Rect2:
	var t := _tank()
	var w := t.size.x * 0.24
	return Rect2(t.get_center().x - w / 2.0, t.position.y - stage.size.y * 0.09, w, stage.size.y * 0.09 + 8.0)


func _button_c() -> Vector2:
	return Vector2(stage.size.x * 0.8, stage.size.y * 0.55)


func _button_r() -> float:
	return minf(stage.size.y * 0.25, stage.size.x * 0.11)


# ================================================================ play
func _press(at: Vector2) -> void:
	match _phase:
		"open":
			if at.distance_to(_plug_c()) < 110.0 or _tank().grow(20).has_point(at) or _pan().has_point(at):
				_turn_plug()
		"draining":
			_close_plug()
		"fill":
			_pouring = true


func _release(_at: Vector2) -> void:
	_pouring = false


func _turn_plug() -> void:
	_plug_taps += 1
	progress()
	var tw := create_tween()
	tw.tween_property(self, "_plug_rot", _plug_rot - PI / 3.0, 0.15)
	if _plug_taps < _plug_needed:
		Audio.play("wrench_clink", -6.0, 0.1)
		pop(_plug_c() + Vector2(90, -10), "Turn...", UIStyle.CREAM, 34)
		return
	Audio.play("socket_click")
	_phase = "draining"
	step("Tap to plug it when it's empty")
	tw.tween_property(self, "_plug_out", 1.0, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Audio.play("wrench_clink", -4.0))
	Audio.loop_start("mg_pour", "pour", -4.0)


func _close_plug() -> void:
	Audio.loop_stop("mg_pour")
	_phase = "closing"
	var left := maxf(0.0, _level - EMPTY)
	_drain_score = clampf(1.0 - left * 2.6 - maxf(0.0, _empty_wait - 2.5) * 0.05, 0.2, 1.0)
	var at := _plug_c() + Vector2(0, -70)
	if left > 0.04:
		pop(at, "Still dirty!", UIStyle.ORANGE)
		Audio.play("wrench_clink")
	elif _empty_wait > 3.0:
		pop(at, "Slow...", UIStyle.ORANGE, 36)
	else:
		pop(at, "Clean!", GREEN)
		burst(_plug_c(), GREEN, 12)
	var tw := create_tween()
	tw.tween_property(self, "_plug_out", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Audio.play("socket_click", 2.0))
	tw.tween_interval(0.35)
	tw.tween_callback(_start_fill)


func _start_fill() -> void:
	_phase = "fill"
	step("Hold to pour. Let go at the line")
	var tw := create_tween()
	tw.tween_property(self, "_jug_in", 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tick(delta: float) -> void:
	match _phase:
		"draining":
			_level = maxf(0.0, _level - delta * 0.2 * (_level + 0.1))
			_pan_fill = minf(1.0, _pan_fill + delta * 0.2 * (_level + 0.1))
			if _level <= EMPTY:
				_empty_wait += delta
				if _empty_wait > 0.4:
					Audio.loop_stop("mg_pour")
				if randf() < delta * 5.0:
					drip(_plug_c() + Vector2(0, 14), _fluid.old, 8.0, _drip_life())
			elif randf() < delta * 12.0:
				drip(_plug_c() + Vector2(randf_range(-6, 6), 20), _fluid.old, 10.0, _drip_life())
		"fill", "settle":
			_fill_tick(delta)


## Long enough for a drop to reach the drain pan, not fall through it.
func _drip_life() -> float:
	return sqrt(2.0 * maxf(4.0, _pan().position.y + 16.0 - _plug_c().y) / 1400.0)


func _fill_tick(delta: float) -> void:
	if _pouring and _phase == "fill":
		_flow = minf(1.0, _flow + delta * 7.0)
		_pour_t += delta
		if not _fill_sound:
			_fill_sound = true
			Audio.loop_start("mg_fill", "pour", -2.0)
	else:
		# The jug keeps glugging for a moment after you let go.
		_flow = maxf(0.0, _flow - delta / LAG_SECS)
		if _flow == 0.0 and _fill_sound:
			_fill_sound = false
			Audio.loop_stop("mg_fill")
	_glug += delta * 9.0
	var wobble := 1.0 + sin(_glug) * (0.1 + 0.3 * difficulty)
	var add := _flow * _pour_rate * wobble * delta
	_level += add
	if _level > 1.0:
		_spill += _level - 1.0
		_level = 1.0
		if randf() < delta * 20.0:
			drip(Vector2(_tank().end.x, _neck().end.y), _fluid.new, 9.0, 0.3)
	if _flow > 0.0 and randf() < delta * 30.0:
		burst(Vector2(_neck().get_center().x, _level_y(_level)), Color(_fluid.new).lightened(0.3), 1, 160.0, 5.0)
	if _phase == "fill" and not _pouring and _flow == 0.0 and _pour_t > 0.0:
		_check_fill()


## Called once the pour has fully stopped.
func _check_fill() -> void:
	var top := _target + _band / 2.0
	var bottom := _target - _band / 2.0
	var at := Vector2(_tank().end.x + 70.0, _level_y(_level))
	if _level < bottom:
		if _prompt.text != "A bit more...":
			step("A bit more...")
		return
	_phase = "settle"
	var fill_score: float
	if _level <= top:
		progress()
		var off := absf(_level - _target) / (_band / 2.0)
		fill_score = 1.0 - off * 0.15
		pop(at, "Right on the line!" if off < 0.35 else "Full!", GOLD if off < 0.35 else GREEN)
		burst(Vector2(_neck().get_center().x, _level_y(_level)), GREEN, 16)
	else:
		fill_score = clampf(1.0 - (_level - top) * 3.0 - _spill * 4.0, 0.15, 0.8)
		mistake(at, "Overfilled!" if _spill <= 0.0 else "Spilled!", 0.15 if _spill > 0.0 else 0.0,
			"splash" if _spill > 0.0 else "wrench_clink")
	Audio.loop_stop("mg_fill")
	var score := fill_score
	if _drain:
		score = 0.4 * _drain_score + 0.6 * fill_score
	await get_tree().create_timer(0.5).timeout
	complete(score)


func _exit_tree() -> void:
	Audio.loop_stop("mg_pour")
	Audio.loop_stop("mg_fill")


# ================================================================ draw
func _draw_game() -> void:
	_draw_pan()
	_draw_tank()
	_draw_plug()
	_draw_jug()
	_draw_button()


func _draw_tank() -> void:
	var t := _tank()
	var neck := _neck()
	MGDraw.box(stage, Rect2(t.position + Vector2(10, 12), t.size), Color(0, 0, 0, 0.25), 26.0, 0.0)
	MGDraw.box(stage, neck, Color("d8d2c2"), 8.0)
	MGDraw.box(stage, t, Color("e9e4d6"), 26.0)
	# The fluid inside.
	var inner := _inner()
	var y := _level_y(_level)
	var fluid_color: Color = _fluid.old if _phase in ["open", "draining", "closing"] else _fluid.new
	if _level > 0.005:
		var fr := Rect2(inner.position.x, y, inner.size.x, inner.end.y - y)
		MGDraw.box(stage, fr, fluid_color, minf(18.0, fr.size.y / 2.0), 0.0)
		var wave := sin(elapsed * 5.0) * 3.0 * (1.0 if _flow > 0.0 or _phase == "draining" else 0.3)
		stage.draw_line(Vector2(inner.position.x + 8, y + wave), Vector2(inner.end.x - 8, y - wave), fluid_color.lightened(0.35), 5.0, true)
	if _level >= 0.999 and _spill > 0.0:
		stage.draw_rect(Rect2(neck.position.x + 6, neck.position.y + 4, neck.size.x - 12, neck.size.y), _fluid.new)
	# Glass shine and the marks on the side.
	stage.draw_rect(Rect2(t.position.x + 18, t.position.y + 16, 14, t.size.y - 32), Color(1, 1, 1, 0.3))
	_draw_marks()
	MGDraw.text(stage, Vector2(t.get_center().x, t.position.y + 34), _fluid.tank, 28, UIStyle.CREAM, 8)
	# Cap: on while draining, set aside when filling.
	if _phase in ["open", "draining", "closing"]:
		MGDraw.box(stage, Rect2(neck.position.x - 8, neck.position.y - 18, neck.size.x + 16, 26), Color("3d4452"), 8.0)


func _draw_marks() -> void:
	var t := _tank()
	var inner := _inner()
	var fill := _phase in ["fill", "settle"]
	if fill:
		var y0 := _level_y(_target + _band / 2.0)
		var y1 := _level_y(_target - _band / 2.0)
		stage.draw_rect(Rect2(inner.position.x, y0, inner.size.x, y1 - y0), Color(GREEN, 0.28 + 0.1 * sin(elapsed * 4.0)))
		var ly := _level_y(_target)
		var x := inner.position.x
		while x < inner.end.x - 10.0:
			stage.draw_line(Vector2(x, ly), Vector2(x + 18.0, ly), INK, 5.0)
			x += 30.0
		# A big notch and label beside the tank so the line reads at a glance.
		var notch := PackedVector2Array([Vector2(t.end.x + 6, ly), Vector2(t.end.x + 34, ly - 18), Vector2(t.end.x + 34, ly + 18)])
		MGDraw.poly(stage, notch, GREEN, 3.0)
		MGDraw.tag(stage, Vector2(t.end.x + 96, ly), "FULL", 30, GREEN)
	else:
		var y := _level_y(EMPTY)
		stage.draw_rect(Rect2(inner.position.x, y, inner.size.x, inner.end.y - y), Color(GREEN, 0.3))
		MGDraw.tag(stage, Vector2(t.end.x + 100, y - 4), "EMPTY", 28, GREEN)


func _draw_plug() -> void:
	var p := _plug_c()
	if _plug_out > 0.0:
		# Old fluid running out of the open hole.
		if _phase == "draining" and _level > EMPTY:
			var w := 10.0 + 18.0 * clampf(_level * 1.5, 0.0, 1.0)
			MGDraw.line(stage, p + Vector2(0, 4), Vector2(p.x, _pan().position.y + 20.0), _fluid.old, w, 3.0)
		MGDraw.circle(stage, p + Vector2(0, -4), 12.0, Color("120d10"), 3.0)
	var at := p.lerp(_pan().get_center() + Vector2(_pan().size.x * 0.3, -6.0), _plug_out)
	MGDraw.box(stage, Rect2(at.x - 26, at.y - 14, 52, 16), MGDraw.STEEL_DARK, 4.0)
	MGDraw.bolt(stage, at + Vector2(0, 14), 26.0, _plug_rot)
	if _phase == "open":
		var pulse := 0.5 + 0.5 * sin(elapsed * 6.0)
		stage.draw_arc(p + Vector2(0, 14), 50.0 + pulse * 8.0, 0, TAU, 40, Color(GOLD, 0.8 - pulse * 0.5), 5.0, true)
		MGDraw.tag(stage, p + Vector2(-130, 14), "Drain plug", 26, GOLD)


func _draw_pan() -> void:
	var r := _pan()
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - 30, r.end.y), Vector2(r.position.x + 30, r.end.y)])
	MGDraw.poly(stage, pts, Color("4a5260"))
	if _pan_fill > 0.0:
		var h := r.size.y * 0.75 * _pan_fill
		var fp := PackedVector2Array([Vector2(r.position.x + 10 + 30 * (1.0 - h / r.size.y), r.end.y - h - 4),
			Vector2(r.end.x - 10 - 30 * (1.0 - h / r.size.y), r.end.y - h - 4),
			Vector2(r.end.x - 34, r.end.y - 4), Vector2(r.position.x + 34, r.end.y - 4)])
		MGDraw.poly(stage, fp, _fluid.old, 0.0)
	stage.draw_line(r.position + Vector2(8, 8), Vector2(r.end.x - 8, r.position.y + 8), Color(1, 1, 1, 0.2), 4.0)
	if _spill > 0.0:
		var t := _tank()
		var w := clampf(_spill * 900.0, 30.0, 200.0)
		stage.draw_line(Vector2(t.end.x - 4, _neck().end.y), Vector2(t.end.x - 4, t.end.y), _fluid.new, 10.0)
		MGDraw.box(stage, Rect2(t.end.x - w * 0.4, r.position.y - 26, w, 22), _fluid.new, 11.0, 3.0)


## The bottle of new fluid: waits on the bench, then tips over the filler neck.
func _draw_jug() -> void:
	var neck := _neck()
	var rest := Vector2(stage.size.x * 0.565, stage.size.y * 0.62)
	var pour := Vector2(neck.end.x + 64.0, neck.position.y + 4.0)
	var tilt := clampf(_flow * 1.3, 0.0, 1.0) if _phase in ["fill", "settle"] else 0.0
	var pos := rest.lerp(pour, _jug_in)
	var rot := -_jug_in * 0.5 - tilt * 0.75
	var col: Color = _fluid.new
	stage.draw_set_transform(_shake_vec + pos, rot, Vector2(0.85, 0.85))
	var body := Rect2(-48, -70, 96, 130)
	MGDraw.box(stage, body, Color("f2efe6"), 18.0)
	MGDraw.box(stage, Rect2(-40, -10, 80, 64), col, 12.0, 0.0)
	MGDraw.box(stage, Rect2(-62, -96, 34, 44), Color("f2efe6"), 8.0)
	MGDraw.box(stage, Rect2(-58, -108, 26, 16), UIStyle.RED, 5.0, 3.0)
	MGDraw.box(stage, Rect2(14, -58, 22, 60), Color(0, 0, 0, 0), 10.0, 5.0)
	MGDraw.text(stage, Vector2(0, 22), "NEW", 24, UIStyle.CREAM, 6)
	stage.draw_set_transform(_shake_vec)
	if _flow > 0.02:
		var spout := pos + (Vector2(-45, -100) * 0.85).rotated(rot)
		var into := Vector2(neck.get_center().x, _level_y(_level))
		MGDraw.curve(stage, PackedVector2Array([spout, spout.lerp(into, 0.4) + Vector2(-10, 0), into]), col, 6.0 + 10.0 * _flow, 3.0)


## The big round button: PLUG IT while it drains, HOLD to pour when filling.
func _draw_button() -> void:
	if _phase == "open":
		return
	var c := _button_c()
	var r := _button_r()
	var draining := _phase == "draining"
	var live := draining or _phase == "fill"
	var down := (_pouring and _phase == "fill") or not live
	var col := (UIStyle.RED.lightened(0.15) if draining else UIStyle.ORANGE) if live else Color("7d8594")
	MGDraw.circle(stage, c + Vector2(0, 10), r, col.darkened(0.45))
	var cc := c + (Vector2(0, 8) if down else Vector2.ZERO)
	MGDraw.circle(stage, cc, r, col.darkened(0.15) if down else col)
	stage.draw_arc(cc, r * 0.78, PI * 1.1, PI * 1.55, 16, Color(1, 1, 1, 0.35), 8.0, true)
	if draining:
		MGDraw.text(stage, cc + Vector2(0, -14), "PLUG", 44, INK, 0)
		MGDraw.text(stage, cc + Vector2(0, 28), "when empty", 24, INK, 0)
	else:
		MGDraw.text(stage, cc + Vector2(0, -14), "HOLD", 44, INK, 0)
		MGDraw.text(stage, cc + Vector2(0, 28), "to pour", 26, INK, 0)
	var ready := (draining and _level <= EMPTY) or (_phase == "fill" and _pour_t == 0.0)
	if ready:
		stage.draw_arc(c, r + 12.0 + 8.0 * sin(elapsed * 6.0), 0, TAU, 48, Color(GOLD, 0.8), 6.0, true)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	if _drain:
		while _phase == "open":
			auto_tap(_plug_c())
			if not await wait(0.4):
				return
		var stop_at := EMPTY + (1.0 - quality) * randf_range(0.15, 0.35)
		while _phase == "draining" and _level > stop_at:
			if not await next_frame():
				return
		if not await wait(0.3 * quality):
			return
		auto_tap(stage.size / 2.0)
	while _phase != "fill":
		if not await next_frame():
			return
	if not await wait(0.5):
		return
	# Let go early by how much the pour keeps going afterwards, give or take a sloppy hand.
	var lag := _pour_rate * LAG_SECS * 0.5
	var aim := _target - lag + (1.0 - quality) * randf_range(-0.04, 0.22)
	_press(stage.size / 2.0)
	while _level < aim and alive():
		if not await next_frame():
			return
	_release(stage.size / 2.0)
	# Top up in short squirts until it reaches the band.
	while alive() and _phase == "fill":
		if not await wait(0.6):
			return
		if _phase == "fill" and _level < _target - _band / 2.0:
			_press(stage.size / 2.0)
			if not await wait(0.08):
				return
			_release(stage.size / 2.0)

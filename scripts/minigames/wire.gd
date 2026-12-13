extends RepairGame
## Wire it up: tap a wire, then tap the pin with the same color code (or drag the wire
## onto the pin). Striped wires need the pin with the same stripe. Harder jobs have more
## wires, more stripes, and decoy pins that look almost right. A wrong pin sparks
## (noise on night jobs).
##
## params: difficulty. Used for sensors, neon kits, VIN plates and battery charging.

const COLORS := {
	"red": Color("e74c3c"), "yellow": Color("f1c40f"), "green": Color("2ecc71"), "blue": Color("3498db"),
	"white": Color("f4f1ea"), "orange": Color("f39c12"), "purple": Color("9b59b6"), "black": Color("2c2f36"),
}

var _wires: Array[Dictionary] = []
var _pins: Array[Dictionary] = []
var _sel := -1
var _finger := Vector2.ZERO
var _phase := "wire"
var _wrong := 0
var _lit := 0.0
var _start_t := 0.0


func start(params: Dictionary) -> void:
	setup("wire", params, "Wire it up",
		"Tap a wire, then tap the pin with the same colors. Stripes count!")
	_make_wires(3 + roundi(difficulty * 3.0), roundi(difficulty * 3.0))
	_start_t = elapsed
	step("Tap a wire, then its matching pin")


func _make_wires(count: int, decoys: int) -> void:
	var names: Array = COLORS.keys()
	names.shuffle()
	var used := {}
	for i in count:
		var base: String = names[i]
		var stripe := ""
		if randf() < difficulty * 0.7:
			stripe = names[(i + 1 + randi() % (names.size() - 1)) % names.size()]
			if stripe == base:
				stripe = ""
		var key := base + "/" + stripe
		used[key] = true
		_wires.append({"base": base, "stripe": stripe, "pin": -1, "wob": 0.0})
	for w in _wires:
		_pins.append({"base": w.base, "stripe": w.stripe, "wire": -1, "wob": 0.0})
	# Decoys: the same colors with the stripe added, removed or swapped.
	var tries := 0
	while decoys > 0 and tries < 40:
		tries += 1
		var w: Dictionary = _wires[randi() % _wires.size()]
		var base: String = w.base
		var stripe: String = w.stripe
		if stripe == "":
			stripe = names[randi() % names.size()]
		elif randf() < 0.5:
			var t := base
			base = stripe
			stripe = t
		else:
			stripe = ""
		var key := base + "/" + stripe
		if used.has(key) or base == stripe:
			continue
		used[key] = true
		_pins.append({"base": base, "stripe": stripe, "wire": -1, "wob": 0.0})
		decoys -= 1
	_pins.shuffle()


# ================================================================ layout
func _end_pos(i: int) -> Vector2:
	var h := stage.size.y * 0.76
	var y0 := stage.size.y * 0.2 + h / _wires.size() * (i + 0.5)
	return Vector2(stage.size.x * 0.25, y0)


func _pin_cols() -> int:
	return 1 if _pins.size() <= 5 else 2


func _pin_pos(i: int) -> Vector2:
	var cols := _pin_cols()
	var rows := ceili(_pins.size() / float(cols))
	var col := i / rows
	var row := i % rows
	var h := stage.size.y * 0.84
	var x := stage.size.x * (0.72 if cols == 1 else 0.62 + col * 0.2)
	return Vector2(x, stage.size.y * 0.08 + h / rows * (row + 0.5))


func _row_h() -> float:
	return minf(stage.size.y * 0.76 / _wires.size(), stage.size.y * 0.84 / ceili(_pins.size() / float(_pin_cols())))


func _hit_wire(at: Vector2) -> int:
	for i in _wires.size():
		if _wires[i].pin < 0 and absf(at.y - _end_pos(i).y) < _row_h() / 2.0 and absf(at.x - _end_pos(i).x) < 150.0:
			return i
	return -1


func _hit_pin(at: Vector2) -> int:
	var h := maxf(_row_h(), stage.size.y * 0.84 / ceili(_pins.size() / float(_pin_cols())))
	for i in _pins.size():
		var p := _pin_pos(i)
		if absf(at.y - p.y) < h / 2.0 and at.x > p.x - 110.0 and at.x < p.x + 130.0:
			return i
	return -1


# ================================================================ play
func _press(at: Vector2) -> void:
	if _phase != "wire":
		return
	_finger = at
	var w := _hit_wire(at)
	if w >= 0:
		_sel = -1 if _sel == w else w
		if _sel >= 0:
			Audio.play("wrench_clink", -12.0, 0.2)
			_wires[w].wob = 1.0
		return
	var p := _hit_pin(at)
	if p >= 0 and _sel >= 0:
		_try(_sel, p)


func _drag(at: Vector2) -> void:
	_finger = at


func _release(at: Vector2) -> void:
	# Dragging a wire onto a pin works too.
	if _sel >= 0 and _phase == "wire":
		var p := _hit_pin(at)
		if p >= 0 and at.distance_to(_end_pos(_sel)) > 120.0:
			_try(_sel, p)


func _try(w: int, p: int) -> void:
	var wire := _wires[w]
	var pin := _pins[p]
	if pin.wire >= 0:
		return
	_sel = -1
	if pin.base != wire.base or pin.stripe != wire.stripe:
		_wrong += 1
		pin.wob = 1.0
		burst(_pin_pos(p), GOLD, 12, 380.0, 5.0)
		mistake(_pin_pos(p) + Vector2(0, -50), "Zzt! Wrong pin", 0.12, "zap")
		return
	progress()
	wire.pin = p
	pin.wire = w
	Audio.play("socket_click", 0.0, 0.1)
	burst(_pin_pos(p), COLORS[wire.base], 10, 260.0)
	pop(_pin_pos(p) + Vector2(0, -50), "Click", GREEN, 32)
	for k in _wires:
		if k.pin < 0:
			return
	_all_done()


func _all_done() -> void:
	_phase = "test"
	step("Testing...")
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(func(): Audio.play("lights_on", -4.0))
	tw.tween_property(self, "_lit", 1.0, 0.4)
	var par := 4.0 + _wires.size() * 2.5
	var slow := clampf((elapsed - _start_t - par) * 0.015, 0.0, 0.15)
	tw.tween_callback(func(): complete(1.0 - 0.12 * _wrong - slow))


func _tick(delta: float) -> void:
	for w in _wires:
		w.wob = move_toward(float(w.wob), 0.0, delta * 3.0)
	for p in _pins:
		p.wob = move_toward(float(p.wob), 0.0, delta * 3.0)


# ================================================================ draw
func _draw_game() -> void:
	_draw_connector()
	# Wires go under the pin blocks, so a cable to the far column never hides a pin.
	for i in _wires.size():
		_draw_wire(i)
	_draw_pin_block()
	_draw_lamp()


func _draw_connector() -> void:
	var top := _end_pos(0).y - _row_h() * 0.45
	var bot := _end_pos(_wires.size() - 1).y + _row_h() * 0.45
	var r := Rect2(stage.size.x * 0.03, top, stage.size.x * 0.08, bot - top)
	MGDraw.box(stage, r, Color("3a3f4a"), 14.0)
	stage.draw_rect(Rect2(r.position.x + 10, r.position.y + 10, 10, r.size.y - 20), Color(1, 1, 1, 0.15))


func _draw_pin_block() -> void:
	for i in _pins.size():
		var p := _pin_pos(i)
		var pin := _pins[i]
		var wob := Vector2(sin(elapsed * 50.0) * 8.0 * float(pin.wob), 0)
		MGDraw.box(stage, Rect2(p + wob - Vector2(40, 30), Vector2(150, 60)), Color("2a2e38"), 14.0)
		_swatch(p + wob + Vector2(60, 0), 22.0, pin.base, pin.stripe)
		MGDraw.box(stage, Rect2(p + wob - Vector2(26, 14), Vector2(36, 28)), MGDraw.STEEL, 6.0, 3.0)
		stage.draw_circle(p + wob + Vector2(-8, 0), 7.0, INK, true, -1.0, true)
		if pin.wire >= 0:
			MGDraw.circle(stage, p + Vector2(-8, 0), 11.0, COLORS[_wires[pin.wire].base], 3.0)
		if _sel >= 0 and pin.wire < 0:
			var k := 0.5 + 0.5 * sin(elapsed * 6.0 + i)
			stage.draw_arc(p + wob + Vector2(-8, 0), 26.0 + k * 4.0, 0, TAU, 24, Color(GOLD, 0.7), 4.0, true)


## A color dot: the base color with a band of the stripe color across it.
func _swatch(c: Vector2, r: float, base: String, stripe: String) -> void:
	MGDraw.circle(stage, c, r, COLORS[base])
	if stripe != "":
		var pts := PackedVector2Array([c + Vector2(-r * 0.75, r * 0.2), c + Vector2(r * 0.2, -r * 0.75),
			c + Vector2(r * 0.55, -r * 0.45), c + Vector2(-r * 0.45, r * 0.55)])
		MGDraw.poly(stage, pts, COLORS[stripe], 2.0)


func _draw_wire(i: int) -> void:
	var w := _wires[i]
	var start := Vector2(stage.size.x * 0.1, _end_pos(i).y)
	var end := _end_pos(i)
	var lifted := i == _sel
	if w.pin >= 0:
		end = _pin_pos(w.pin) + Vector2(-8, 0)
	elif lifted:
		end = _end_pos(i) + Vector2(30, -14) + Vector2(sin(elapsed * 30.0) * 4.0 * float(w.wob), 0)
	var pts := _curve(start, end)
	_cable(pts, w.base, w.stripe)
	MGDraw.circle(stage, end, 16.0 if w.pin < 0 else 11.0, MGDraw.STEEL)
	if lifted:
		stage.draw_arc(end, 30.0 + sin(elapsed * 8.0) * 4.0, 0, TAU, 24, GOLD, 5.0, true)
		# A dotted line toward the finger while choosing a pin.
		if _finger.x > end.x + 40.0:
			var n := int(end.distance_to(_finger) / 26.0)
			for k in n:
				if k % 2 == 0:
					stage.draw_line(end.lerp(_finger, float(k) / n), end.lerp(_finger, float(k + 1) / n), Color(GOLD, 0.7), 4.0)


func _curve(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var c1 := a + Vector2((b.x - a.x) * 0.5, 0)
	var c2 := b - Vector2((b.x - a.x) * 0.5, 0)
	for k in 25:
		var t := k / 24.0
		var u := 1.0 - t
		pts.append(a * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + b * t * t * t)
	return pts


func _cable(pts: PackedVector2Array, base: String, stripe: String) -> void:
	MGDraw.curve(stage, pts, COLORS[base], 14.0)
	if stripe != "":
		for k in range(0, pts.size() - 1, 2):
			stage.draw_line(pts[k], pts[k + 1], COLORS[stripe], 5.0, true)


func _draw_lamp() -> void:
	var c := Vector2(stage.size.x * 0.07, stage.size.y * 0.09)
	if _lit > 0.0:
		MGDraw.circle(stage, c, 46.0 + 20.0 * _lit, Color(GREEN, 0.25 * _lit), 0.0)
	MGDraw.circle(stage, c, 30.0, Color("3a3f4a").lerp(GREEN.lightened(0.3), _lit))
	stage.draw_arc(c, 20.0, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.5), 4.0, true)
	var done := 0
	for w in _wires:
		if w.pin >= 0:
			done += 1
	MGDraw.text(stage, c + Vector2(90, 0), "%d / %d" % [done, _wires.size()], 32)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	for i in _wires.size():
		var right := -1
		var wrong := -1
		for p in _pins.size():
			if _pins[p].base == _wires[i].base and _pins[p].stripe == _wires[i].stripe:
				right = p
			elif _pins[p].wire < 0:
				wrong = p
		if randf() > quality + 0.15 and wrong >= 0:
			auto_tap(_end_pos(i))
			if not await wait(0.3):
				return
			auto_tap(_pin_pos(wrong))
			if not await wait(0.5):
				return
		auto_tap(_end_pos(i))
		if not await wait(0.3):
			return
		auto_tap(_pin_pos(right))
		if not await wait(0.4):
			return

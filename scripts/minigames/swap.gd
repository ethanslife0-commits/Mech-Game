extends RepairGame
## Swap a part: tap the clips open, drag the old part up and out, drag the new one
## into the slot (it snaps when it's close), and tap the clips shut.
##
## params:
##   part: String   name shown, and it picks the drawing: "Oil Filter", "Battery",
##                  "Wiper Blades", "Belt", "Air Filter", "Brake Pads"... (default "Part")
## Harder: more clips, screws that take two turns, a tighter fit. Yanking a part that's
## still clipped in is a mistake (noise on night jobs).

var _part := "Part"
var _kind := "box"
var _phase := "unclip"
var _clips: Array[Dictionary] = []
var _taps_per_clip := 1
var _old_pos := Vector2.ZERO
var _old_gone := 0.0
var _new_pos := Vector2.ZERO
var _drag_off := Vector2.ZERO
var _dragging := ""
var _snap_r := 80.0
var _place_err := 0.0
var _budge := 0.0
var _start_t := 0.0
var _shine := 0.0


func start(params: Dictionary) -> void:
	_part = String(params.get("part", "Part"))
	_kind = _kind_of(_part.to_lower())
	setup("swap", params, "Replace the " + _part.to_lower(),
		"Tap the clips to open them, drag the old part up and out, then drag the new one in.")
	_taps_per_clip = 2 if difficulty >= 0.6 else 1
	var n := 2 + roundi(difficulty * 2.0)
	for i in n:
		_clips.append({"open": false, "turns": 0, "anim": 0.0, "wob": 0.0})
	_start_t = elapsed
	step("Tap the %s to open them" % ("screws" if _taps_per_clip > 1 else "clips"))


func _kind_of(name: String) -> String:
	if "air" in name and "filter" in name:
		return "air_filter"
	for k in ["filter", "battery", "wiper", "belt"]:
		if k in name:
			return k
	if "pad" in name or "brake" in name:
		return "pads"
	return "box"


# ================================================================ layout
func _base() -> float:
	return minf(stage.size.y * 0.46, stage.size.x * 0.24)


func _part_size() -> Vector2:
	var b := _base()
	match _kind:
		"filter":
			return Vector2(b * 0.62, b * 0.82)
		"battery":
			return Vector2(b * 1.0, b * 0.74)
		"wiper":
			return Vector2(b * 1.55, b * 0.2)
		"belt":
			return Vector2(b * 1.15, b * 0.66)
		"air_filter":
			return Vector2(b * 1.1, b * 0.5)
		"pads":
			return Vector2(b * 0.95, b * 0.5)
	return Vector2(b * 0.9, b * 0.64)


func _slot_c() -> Vector2:
	return Vector2(stage.size.x * 0.33, stage.size.y * 0.6)


func _tray_c() -> Vector2:
	return Vector2(stage.size.x * 0.76, stage.size.y * 0.6)


func _bin_c() -> Vector2:
	return Vector2(stage.size.x * 0.08, stage.size.y * 0.86)


func _part_rect(center: Vector2) -> Rect2:
	var s := _part_size()
	return Rect2(center - s / 2.0, s)


## Clips sit on the slot's edges, around the part.
func _clip_pos(i: int) -> Vector2:
	var r := _part_rect(_slot_c()).grow(6)
	var n := _clips.size()
	match n:
		2:
			return [Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y)][i]
		3:
			return [Vector2(r.position.x, r.get_center().y), Vector2(r.get_center().x, r.position.y), Vector2(r.end.x, r.get_center().y)][i]
	return [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end][i]


func _clip_hit(at: Vector2) -> int:
	for i in _clips.size():
		if at.distance_to(_clip_pos(i)) < 62.0:
			return i
	return -1


# ================================================================ play
func _press(at: Vector2) -> void:
	match _phase:
		"unclip", "clip":
			var i := _clip_hit(at)
			if i >= 0:
				_tap_clip(i)
			elif _phase == "unclip" and _part_rect(_old_pos).has_point(at):
				_stuck()
		"lift":
			if _part_rect(_old_pos).grow(30).has_point(at):
				_dragging = "old"
				_drag_off = _old_pos - at
		"insert":
			if _part_rect(_new_pos).grow(30).has_point(at):
				_dragging = "new"
				_drag_off = _new_pos - at
				Audio.play("tire_pickup", -6.0)


func _drag(at: Vector2) -> void:
	match _dragging:
		"old":
			# It only comes out straight up.
			var p := at + _drag_off
			_old_pos = Vector2(_slot_c().x + clampf(p.x - _slot_c().x, -20, 20), minf(p.y, _slot_c().y))
			if _slot_c().y - _old_pos.y > _part_size().y * 0.75 + 30.0:
				_lifted()
		"new":
			_new_pos = at + _drag_off


func _release(_at: Vector2) -> void:
	match _dragging:
		"old":
			var tw := create_tween()
			tw.tween_property(self, "_old_pos", _slot_c(), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			step("Drag it all the way up")
		"new":
			_drop_new()
	_dragging = ""


func _stuck() -> void:
	_budge = 1.0
	mistake(_old_pos + Vector2(0, -_part_size().y * 0.6), "Still clipped!", 0.1)


func _tap_clip(i: int) -> void:
	var c := _clips[i]
	var want_open := _phase == "unclip"
	if bool(c.open) == want_open:
		return
	c.turns = int(c.turns) + 1
	c.wob = 1.0
	if int(c.turns) < _taps_per_clip:
		Audio.play("ratchet", -4.0, 0.1)
		return
	c.turns = 0
	c.open = want_open
	progress()
	Audio.play("socket_click", 0.0, 0.1)
	burst(_clip_pos(i), UIStyle.ORANGE if want_open else GREEN, 8, 240.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): c.anim = v, float(c.anim), 1.0 if want_open else 0.0, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in _clips:
		if bool(k.open) != want_open:
			return
	if want_open:
		_phase = "lift"
		step("Drag the old %s up and out" % _part.to_lower())
	else:
		_finish_swap()


func _lifted() -> void:
	_dragging = ""
	_phase = "out"
	Audio.play("whoosh")
	pop(_old_pos + Vector2(0, -60), "Out!", GREEN)
	var tw := create_tween()
	tw.tween_property(self, "_old_pos", _bin_c(), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "_old_gone", 1.0, 0.4)
	tw.tween_callback(func():
		Audio.play("trash_drop", -6.0)
		_phase = "insert"
		step("Drag the new one into the slot"))


func _drop_new() -> void:
	var d := _new_pos.distance_to(_slot_c())
	if d > _snap_r:
		Audio.play("ui_back", -4.0)
		pop(_new_pos + Vector2(0, -60), "Line it up", UIStyle.CREAM, 34)
		var back := create_tween()
		back.tween_property(self, "_new_pos", _tray_c(), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	progress()
	_place_err = d / _snap_r
	_phase = "seating"
	var tw := create_tween()
	tw.tween_property(self, "_new_pos", _slot_c(), 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(_seated)


func _seated() -> void:
	Audio.play("wrench_clink", -2.0)
	Audio.play("socket_click", 2.0)
	shake(6.0)
	burst(_slot_c() + Vector2(0, _part_size().y * 0.5), MGDraw.STEEL, 14, 320.0)
	if _place_err < 0.3:
		pop(_slot_c() + Vector2(0, -_part_size().y * 0.7), "Perfect fit!", GOLD)
	else:
		pop(_slot_c() + Vector2(0, -_part_size().y * 0.7), "In!", GREEN)
	_phase = "clip"
	step("Tap the %s shut" % ("screws" if _taps_per_clip > 1 else "clips"))


func _finish_swap() -> void:
	_phase = "done"
	var tw := create_tween()
	tw.tween_property(self, "_shine", 1.0, 0.5)
	var par := 7.0 + _clips.size() * 2.0 * _taps_per_clip
	var slow := clampf((elapsed - _start_t - par) * 0.02, 0.0, 0.2)
	await get_tree().create_timer(0.4).timeout
	complete(1.0 - 0.1 * mistakes - 0.35 * _place_err - slow)


func _tick(delta: float) -> void:
	# The stage gets its size after start(), so the parts are placed on the first frame.
	if _old_pos == Vector2.ZERO and stage.size.x > 0.0:
		_old_pos = _slot_c()
		_new_pos = _tray_c()
	_budge = move_toward(_budge, 0.0, delta * 3.0)
	_snap_r = _base() * lerpf(0.5, 0.26, difficulty)
	for c in _clips:
		c.wob = move_toward(float(c.wob), 0.0, delta * 4.0)


# ================================================================ draw
func _draw_game() -> void:
	_draw_bin()
	_draw_slot()
	if _phase in ["unclip", "lift", "out"]:
		var wob := Vector2(sin(elapsed * 50.0) * 8.0 * _budge, 0)
		var scale := 1.0 - _old_gone * 0.45
		_draw_part(_old_pos + wob, true, scale)
	_draw_tray()
	if _new_pos != Vector2.ZERO:
		_draw_part(_new_pos, false, 1.08 if _dragging == "new" else 1.0)
	for i in _clips.size():
		_draw_clip(i)
	if _phase == "lift" and _dragging == "":
		_draw_arrow(_old_pos + Vector2(0, -_part_size().y * 0.5 - 30.0))
	if _phase == "insert" and _dragging == "":
		var from := _tray_c() + Vector2(-_part_size().x * 0.6, 0)
		var to := _slot_c() + Vector2(_part_size().x * 0.6, 0)
		var k := fmod(elapsed * 0.8, 1.0)
		MGDraw.hand(stage, from.lerp(to, k * 0.6) + Vector2(0, 30), 1.0)


func _draw_slot() -> void:
	var r := _part_rect(_slot_c()).grow(18)
	MGDraw.box(stage, r.grow(14), Color("5b616b"), 26.0)
	MGDraw.box(stage, r, Color("1c1f26"), 18.0)
	stage.draw_rect(Rect2(r.position + Vector2(10, 8), Vector2(r.size.x - 20, 10)), Color(0, 0, 0, 0.4))
	if _dragging == "new":
		var near := _new_pos.distance_to(_slot_c()) <= _snap_r
		var col := GREEN if near else Color(1, 1, 1, 0.5)
		stage.draw_rect(r.grow(-4), Color(col, 0.25 if near else 0.08))
		_dashed_rect(r.grow(6), col)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for k in 4:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := int(a.distance_to(b) / 24.0)
		for j in n:
			if j % 2 == 0:
				stage.draw_line(a.lerp(b, float(j) / n), a.lerp(b, float(j + 1) / n), col, 5.0)


func _draw_tray() -> void:
	var r := _part_rect(_tray_c()).grow(26)
	MGDraw.box(stage, r, Color("e9dcc0"), 18.0)
	stage.draw_rect(Rect2(r.position.x + 8, r.end.y - 30, r.size.x - 16, 20), Color(0, 0, 0, 0.12))
	MGDraw.tag(stage, Vector2(r.get_center().x, r.position.y - 6), "NEW " + _part.to_upper(), 26, GREEN)


func _draw_bin() -> void:
	var c := _bin_c()
	var w := 150.0
	var pts := PackedVector2Array([c + Vector2(-w / 2, -50), c + Vector2(w / 2, -50), c + Vector2(w / 2 - 16, 50), c + Vector2(-w / 2 + 16, 50)])
	MGDraw.poly(stage, pts, Color("5a6b4f"))
	stage.draw_line(c + Vector2(-w / 2 + 10, -30), c + Vector2(w / 2 - 10, -30), Color(0, 0, 0, 0.3), 4.0)
	MGDraw.text(stage, c + Vector2(0, 8), "OLD", 30)


func _draw_clip(i: int) -> void:
	var c := _clips[i]
	var p := _clip_pos(i)
	var a := float(c.anim)
	var wob := sin(elapsed * 60.0) * 0.25 * float(c.wob)
	if _taps_per_clip > 1:
		# A screw: turns, then pops up when it's out.
		var lift := a * 10.0
		MGDraw.circle(stage, p + Vector2(0, 4), 30.0, Color(0, 0, 0, 0.3), 0.0)
		MGDraw.bolt(stage, p - Vector2(lift, lift), 24.0, wob * 3.0 + a * PI + float(c.turns) * 0.6,
			MGDraw.STEEL if a < 0.5 else MGDraw.STEEL.lightened(0.2))
		_ring_hint(i, p)
		return
	# A latch: lies across the edge when shut, flips out when open.
	var out := (p - _slot_c()).normalized()
	var ang := out.angle() + PI / 2.0 + wob
	var tab := Vector2(52, 34)
	var center := p - out * 10.0 * (1.0 - a) + out * 26.0 * a
	stage.draw_set_transform(_shake_vec + center, ang + a * 0.9, Vector2.ONE)
	MGDraw.box(stage, Rect2(-tab / 2.0, tab), UIStyle.ORANGE if a < 0.5 else Color("8d96a6"), 10.0)
	stage.draw_line(Vector2(-14, -4), Vector2(14, -4), Color(0, 0, 0, 0.35), 4.0)
	stage.draw_set_transform(_shake_vec)
	MGDraw.circle(stage, p, 7.0, MGDraw.STEEL_DARK, 3.0)
	_ring_hint(i, p)


## A pulsing ring on clips that still need a tap this step.
func _ring_hint(i: int, p: Vector2) -> void:
	var c := _clips[i]
	var needs := (_phase == "unclip" and not bool(c.open)) or (_phase == "clip" and bool(c.open))
	if needs:
		var k := 0.5 + 0.5 * sin(elapsed * 6.0 + i)
		stage.draw_arc(p, 46.0 + k * 6.0, 0, TAU, 32, Color(GOLD, 0.9 - k * 0.5), 5.0, true)


func _draw_arrow(tip: Vector2) -> void:
	var bob := sin(elapsed * 6.0) * 8.0
	var t := tip + Vector2(0, -bob)
	MGDraw.poly(stage, PackedVector2Array([t + Vector2(0, -40), t + Vector2(34, 0), t + Vector2(12, 0),
		t + Vector2(12, 30), t + Vector2(-12, 30), t + Vector2(-12, 0), t + Vector2(-34, 0)]), GOLD)


func _draw_part(center: Vector2, old: bool, scale := 1.0) -> void:
	var s := _part_size() * scale
	var r := Rect2(center - s / 2.0, s)
	MGDraw.box(stage, Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.25), 16.0, 0.0)
	var grime := Color("4a3a2a")
	match _kind:
		"filter":
			var body := Color("2d6cdf")
			body = body.lerp(grime, 0.55) if old else body
			MGDraw.box(stage, r, body, 14.0)
			for k in range(1, 6):
				var y := r.position.y + r.size.y * k / 6.0
				stage.draw_line(Vector2(r.position.x + 6, y), Vector2(r.end.x - 6, y), body.darkened(0.3), 3.0)
			MGDraw.box(stage, Rect2(r.position.x + 4, r.position.y - 10, r.size.x - 8, 22), MGDraw.STEEL.darkened(0.3 if old else 0.0), 8.0)
			MGDraw.tag(stage, r.get_center(), "FILTER", int(clampf(s.x * 0.17, 20, 30)), UIStyle.CREAM)
		"battery":
			var body := Color("2b2f38")
			MGDraw.box(stage, Rect2(r.position.x + r.size.x * 0.14, r.position.y - 18, 30, 24), UIStyle.RED, 6.0, 3.0)
			MGDraw.box(stage, Rect2(r.end.x - r.size.x * 0.14 - 30, r.position.y - 18, 30, 24), Color("3a3f4a"), 6.0, 3.0)
			MGDraw.box(stage, r, body.lerp(grime, 0.3) if old else body, 12.0)
			MGDraw.box(stage, Rect2(r.position.x + 14, r.position.y + r.size.y * 0.35, r.size.x - 28, r.size.y * 0.4),
				Color("f1c40f").lerp(grime, 0.5) if old else Color("f1c40f"), 8.0, 3.0)
			MGDraw.text(stage, r.get_center() + Vector2(0, r.size.y * 0.05), "12V", 30, INK, 0)
		"wiper":
			MGDraw.line(stage, Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color("23262c"), s.y * 0.45)
			MGDraw.line(stage, Vector2(r.position.x + 20, r.position.y + 4), Vector2(r.end.x - 20, r.position.y + 4),
				MGDraw.STEEL.darkened(0.35 if old else 0.0), 8.0, 3.0)
			MGDraw.box(stage, Rect2(r.get_center().x - 24, r.position.y - 10, 48, s.y + 6), MGDraw.STEEL_DARK, 6.0, 3.0)
		"belt":
			var rubber := Color("2a2a2e")
			MGDraw.box(stage, r, rubber, s.y * 0.48)
			MGDraw.box(stage, r.grow(-s.y * 0.2), Color("b98d5f") if not quiet else Color("2a3550"), s.y * 0.3)
			var x := r.position.x + s.y * 0.5
			while x < r.end.x - s.y * 0.5:
				stage.draw_line(Vector2(x, r.position.y + 4), Vector2(x, r.position.y + s.y * 0.16), Color(1, 1, 1, 0.15), 3.0)
				if old and int(x) % 3 == 0:
					stage.draw_line(Vector2(x, r.end.y - 4), Vector2(x + 6, r.end.y - s.y * 0.16), Color("8a7a6a"), 3.0)
				x += 16.0
		"air_filter":
			var frame := UIStyle.ORANGE.lerp(grime, 0.5) if old else UIStyle.ORANGE
			MGDraw.box(stage, r, frame, 12.0)
			var pleat := Color("8a7d64") if old else Color("fff4d6")
			var inner := r.grow(-12)
			stage.draw_rect(inner, pleat)
			var x := inner.position.x + 10
			while x < inner.end.x:
				stage.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), pleat.darkened(0.25), 3.0)
				x += 16.0
		"pads":
			for k in 2:
				var pr := Rect2(r.position.x, r.position.y + k * s.y * 0.52, s.x, s.y * 0.46)
				MGDraw.box(stage, pr, MGDraw.STEEL.darkened(0.25 if old else 0.0), 10.0)
				MGDraw.box(stage, pr.grow(-8), Color("6b4a35") if not old else Color("4a3a30"), 8.0, 3.0)
		_:
			MGDraw.box(stage, r, MGDraw.STEEL.lerp(grime, 0.5) if old else MGDraw.STEEL, 14.0)
			MGDraw.text(stage, r.get_center(), _part, int(clampf(s.x * 0.12, 22, 32)), UIStyle.CREAM)
	if old and _kind != "box":
		for k in 4:
			var spot := r.position + Vector2(fmod(37.0 * (k + 1), r.size.x), fmod(23.0 * (k + 2), r.size.y))
			stage.draw_circle(spot, 6.0 + k, Color(grime, 0.55), true, -1.0, true)
	elif not old:
		MGDraw.shine(stage, r, 10.0, 0.18)
		if _shine > 0.0 and _shine < 1.0:
			var x := lerpf(r.position.x, r.end.x, _shine)
			stage.draw_line(Vector2(x, r.position.y), Vector2(x - 30, r.end.y), Color(1, 1, 1, 0.6), 10.0)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	if randf() > quality + 0.2:
		auto_tap(_old_pos)
		if not await wait(0.6):
			return
	for i in _clips.size():
		for t in _taps_per_clip:
			auto_tap(_clip_pos(i))
			if not await wait(0.3):
				return
	if not await wait(0.3):
		return
	var up := Vector2(0, -_part_size().y - 60.0)
	if not await auto_drag(_old_pos, _old_pos + up, 0.45):
		return
	while _phase != "insert":
		if not await next_frame():
			return
	if not await wait(0.4):
		return
	var miss := Vector2.from_angle(randf() * TAU) * _snap_r * (1.0 - quality) * randf_range(0.6, 1.0)
	if not await auto_drag(_tray_c(), _slot_c() + miss, 0.7):
		return
	while _phase != "clip":
		if not await next_frame():
			return
	for i in _clips.size():
		for t in _taps_per_clip:
			auto_tap(_clip_pos(i))
			if not await wait(0.3):
				return

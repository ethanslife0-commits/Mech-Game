extends RepairGame
## Pry: pop a grille (or badge, or panel) off its clips. Hold on a clip to lean on the
## pry bar; let go while its ring is in the green and it pops. Hold too long and the
## clip snaps. Every push also loads up the panel's STRESS; let it cool between clips
## or the whole panel cracks.
##
## Clips next to one that's already off come loose easier (green outline), so working
## along the edge from an end is the clean way. Cracks cost score and make noise.
##
## params: difficulty (more clips, narrower green, faster pressure, slower cooling).

var _phase := "pry"
var _clips: Array[Dictionary] = []
var _active := -1
var _pressure := 0.0
var _stress := 0.0
var _cool := 0.3
var _cracks: Array[PackedVector2Array] = []
var _clip_cracks := 0
var _panel_cracks := 0
var _early := 0
var _lift := 0.0
var _creak_t := 0.0


func start(params: Dictionary) -> void:
	setup("pry", params, "Pop it off",
		"Hold on a clip, let go in the green. Green-ringed clips come off easy. Don't let STRESS max out.")
	var n := 4 + roundi(difficulty * 2.0)
	for i in n:
		_clips.append({"off": false, "broken": false, "fly": 0.0})
	_cool = lerpf(0.4, 0.13, difficulty)
	step("Hold a clip, let go in the green")


# ================================================================ layout
func _panel() -> Rect2:
	var s := stage.size
	return Rect2(s.x * 0.07, s.y * 0.2, s.x * 0.6, s.y * 0.62)


## Clips run along the top edge left to right, then the bottom edge right to left,
## so neighbors in the list are neighbors on the panel.
func _clip_pos(i: int) -> Vector2:
	var r := _panel()
	var top := ceili(_clips.size() / 2.0)
	if i < top:
		return Vector2(r.position.x + r.size.x * (i + 0.5) / top, r.position.y + 4.0)
	var bot := _clips.size() - top
	var j := i - top
	return Vector2(r.end.x - r.size.x * (j + 0.5) / bot, r.end.y - 4.0)


func _meter() -> Rect2:
	var s := stage.size
	return Rect2(s.x * 0.8, s.y * 0.16, s.x * 0.07, s.y * 0.68)


## A clip is loose when a neighbor is already off (or it's at the end of the row).
func _loose(i: int) -> bool:
	if i == 0 or i == _clips.size() - 1:
		return true
	return bool(_clips[i - 1].off) or bool(_clips[i + 1].off)


## The green part of the pressure ring for this clip.
func _zone(i: int) -> Vector2:
	var w := lerpf(0.32, 0.18, difficulty) * (1.0 if _loose(i) else 0.6)
	var c := 0.7 if _loose(i) else 0.76
	return Vector2(c - w / 2.0, c + w / 2.0)


func _clip_hit(at: Vector2) -> int:
	for i in _clips.size():
		if not _clips[i].off and at.distance_to(_clip_pos(i)) < 64.0:
			return i
	return -1


# ================================================================ play
func _press(at: Vector2) -> void:
	if _phase != "pry":
		return
	_active = _clip_hit(at)
	_pressure = 0.0
	if _active >= 0:
		Audio.play("wrench_clink", -10.0, 0.1)


func _release(_at: Vector2) -> void:
	if _active < 0:
		return
	var i := _active
	_active = -1
	var z := _zone(i)
	if _pressure < z.x:
		_early += 1
		pop(_clip_pos(i) + Vector2(0, 70), "More...", UIStyle.CREAM, 34)
		return
	_pop_clip(i, false)


func _tick(delta: float) -> void:
	if _phase != "pry":
		return
	if _active >= 0:
		var rate := (0.62 if _loose(_active) else 0.85) * (1.0 + difficulty * 0.7)
		_pressure += delta * rate
		_stress += delta * (0.16 if _loose(_active) else 0.32) * (1.0 + difficulty)
		_creak_t -= delta
		if _creak_t <= 0.0:
			_creak_t = 0.22
			Audio.play("ratchet", -14.0 + _pressure * 6.0, 0.2)
		if _pressure >= 1.0:
			_pop_clip(_active, true)
			_active = -1
	else:
		_stress = maxf(0.0, _stress - delta * _cool)
	if _stress >= 1.0:
		_crack_panel()


func _pop_clip(i: int, broke: bool) -> void:
	var c := _clips[i]
	c.off = true
	c.broken = broke
	var p := _clip_pos(i)
	if broke:
		_clip_cracks += 1
		_add_crack(p)
		mistake(p + Vector2(0, 70), "Snapped!", 0.3, "crack")
		Audio.play("wrench_clink", 0.0)
	else:
		progress()
		Audio.play("check_slap", -2.0, 0.1)
		Audio.play("socket_click", 0.0, 0.1)
		burst(p, UIStyle.CREAM, 10, 300.0)
		pop(p + Vector2(0, 70), "Pop!", GREEN)
	var tw := create_tween()
	tw.tween_method(func(v: float): c.fly = v, 0.0, 1.0, 0.5)
	for k in _clips:
		if not k.off:
			return
	_phase = "lift"
	step("It's off!")
	var lift := create_tween()
	lift.tween_interval(0.25)
	lift.tween_callback(func(): Audio.play("whoosh"))
	lift.tween_property(self, "_lift", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	lift.tween_callback(func(): complete(maxf(0.1, 1.0 - 0.2 * _clip_cracks - 0.25 * _panel_cracks - 0.03 * _early)))


func _crack_panel() -> void:
	_panel_cracks += 1
	_stress = 0.45
	var p := _clip_pos(_active) if _active >= 0 else _panel().get_center()
	_active = -1
	_add_crack(p)
	_add_crack(p)
	mistake(_panel().get_center(), "CRACK!", 0.4, "crack")
	Audio.play("bolt_drop", -4.0)
	shake(20.0)


## A jagged crack line running into the panel from a point.
func _add_crack(from: Vector2) -> void:
	var pts := PackedVector2Array([from])
	var dir := (_panel().get_center() - from).normalized().rotated(randf_range(-0.6, 0.6))
	var p := from
	for k in 5:
		p += dir.rotated(randf_range(-0.7, 0.7)) * randf_range(20, 40)
		pts.append(p)
	_cracks.append(pts)


# ================================================================ draw
func _draw_game() -> void:
	_draw_panel()
	for i in _clips.size():
		_draw_clip(i)
	if _active >= 0:
		_draw_bar(_active)
	_draw_meter()


func _draw_panel() -> void:
	var r := _panel()
	r.position.y -= _lift * stage.size.y * 0.25
	var a := 1.0 - _lift
	# The car body behind it.
	MGDraw.box(stage, _panel().grow(24), Color("7b2d2d") if not quiet else Color("3a2d4a"), 30.0)
	MGDraw.box(stage, _panel().grow(4), Color("15161b"), 20.0)
	if a <= 0.0:
		return
	MGDraw.box(stage, r, Color(MGDraw.STEEL, a), 24.0, 5.0)
	var inner := r.grow(-22)
	MGDraw.box(stage, inner, Color(Color("23262c"), a), 14.0, 4.0)
	# Honeycomb mesh.
	var hs := 26.0
	var row := 0
	var y := inner.position.y + hs
	while y < inner.end.y - hs * 0.6:
		var x := inner.position.x + hs + (hs * 0.9 if row % 2 == 1 else 0.0)
		while x < inner.end.x - hs * 0.6:
			MGDraw.poly(stage, MGDraw.ngon(Vector2(x, y), hs * 0.72, 6, PI / 6.0), Color(Color("3a3f4a"), a), 2.0)
			x += hs * 1.8
		y += hs * 1.5
		row += 1
	# A badge in the middle.
	var bc := r.get_center()
	MGDraw.circle(stage, bc, r.size.y * 0.17, Color(MGDraw.STEEL.lightened(0.2), a))
	MGDraw.circle(stage, bc, r.size.y * 0.12, Color(UIStyle.RED, a), 3.0)
	MGDraw.text(stage, bc, "V", int(r.size.y * 0.14), Color(UIStyle.CREAM, a), 6)
	stage.draw_line(r.position + Vector2(30, 14), Vector2(r.end.x - 30, r.position.y + 14), Color(1, 1, 1, 0.45 * a), 5.0)
	for crack in _cracks:
		var moved := PackedVector2Array()
		for p in crack:
			moved.append(p - Vector2(0, _lift * stage.size.y * 0.25))
		stage.draw_polyline(moved, Color(INK, a), 5.0, true)
		stage.draw_polyline(moved, Color(1, 1, 1, 0.5 * a), 1.5, true)


func _draw_clip(i: int) -> void:
	var c := _clips[i]
	var p := _clip_pos(i)
	if c.off:
		# The clip flies off.
		var f := float(c.fly)
		if f < 1.0:
			var q := p + Vector2((i % 2 * 2 - 1) * 80.0 * f, -120.0 * f + 260.0 * f * f)
			MGDraw.box(stage, Rect2(q - Vector2(16, 12), Vector2(32, 24)), Color("e8e2cf") if not c.broken else Color("9a8f7a"), 6.0, 3.0)
		return
	var loose := _loose(i)
	MGDraw.box(stage, Rect2(p - Vector2(22, 16), Vector2(44, 32)), Color("e8e2cf"), 8.0)
	stage.draw_line(p + Vector2(-12, 0), p + Vector2(12, 0), Color(0, 0, 0, 0.35), 4.0)
	var ring := 50.0
	if i == _active:
		var z := _zone(i)
		MGDraw.arc(stage, p, ring, -PI / 2.0, -PI / 2.0 + TAU, Color("3a3f4a"), 12.0)
		MGDraw.arc(stage, p, ring, -PI / 2.0 + TAU * z.x, -PI / 2.0 + TAU * z.y, GREEN, 12.0, 0.0)
		var k := clampf(_pressure, 0.0, 1.0)
		var col := GOLD if _pressure < z.x else (GREEN.lightened(0.4) if _pressure <= z.y else BAD)
		stage.draw_arc(p, ring, -PI / 2.0, -PI / 2.0 + TAU * k, 48, col, 6.0, true)
	elif _phase == "pry":
		var pulse := 0.5 + 0.5 * sin(elapsed * 5.0 + i)
		var col := GREEN if loose else UIStyle.ORANGE
		stage.draw_arc(p, ring - 6.0 + pulse * 4.0, 0, TAU, 40, Color(col, 0.85), 6.0, true)


## The pry bar wedged under the clip, leaning harder as you push.
func _draw_bar(i: int) -> void:
	var p := _clip_pos(i)
	var down := p.y > _panel().get_center().y
	var lean := 0.12 + _pressure * 0.3 + sin(elapsed * 40.0) * 0.02 * _pressure
	var dir := Vector2(cos(lean), -sin(lean) if not down else sin(lean))
	var tip := p + Vector2(-6, 0)
	MGDraw.line(stage, tip, tip + dir * 150.0, Color("3d6fb4"), 16.0)
	MGDraw.line(stage, tip + dir * 95.0, tip + dir * 150.0, INK.lightened(0.2), 20.0)


func _draw_meter() -> void:
	var m := _meter()
	MGDraw.text(stage, Vector2(m.get_center().x, m.position.y - 26.0), "STRESS", 28)
	MGDraw.box(stage, m, Color(0, 0, 0, 0.55), 16.0, 4.0)
	var h := (m.size.y - 12.0) * clampf(_stress, 0.0, 1.0)
	if h > 2.0:
		var col := GREEN.lerp(GOLD, clampf(_stress * 2.0, 0, 1)).lerp(BAD, clampf(_stress * 2.0 - 1.0, 0, 1))
		if _stress > 0.75 and fmod(elapsed, 0.25) < 0.12:
			col = col.lightened(0.4)
		MGDraw.box(stage, Rect2(m.position.x + 6, m.end.y - 6 - h, m.size.x - 12, h), col, 10.0, 0.0)
	var danger := m.position.y + 6.0
	stage.draw_line(Vector2(m.position.x - 10, danger), Vector2(m.end.x + 10, danger), BAD, 5.0)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	while alive() and _phase == "pry":
		var i := _auto_pick(quality)
		if i < 0:
			return
		# A careful hand lets the panel cool first.
		if randf() < quality:
			while _stress > 0.25 and alive():
				if not await next_frame():
					return
		_press(_clip_pos(i))
		var z := _zone(i)
		var r := randf()
		var aim := (z.x + z.y) / 2.0 if r < quality else (z.x * 0.6 if r < quality + (1.0 - quality) * 0.5 else 1.1)
		while _active == i and _pressure < aim:
			if not await next_frame():
				return
		_release(_clip_pos(i))
		if not await wait(0.35):
			return


func _auto_pick(quality: float) -> int:
	var left: Array[int] = []
	for i in _clips.size():
		if not _clips[i].off:
			left.append(i)
	if left.is_empty():
		return -1
	if randf() < quality:
		for i in left:
			if _loose(i):
				return i
	return left[randi() % left.size()]

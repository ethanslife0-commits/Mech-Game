class_name RepairGame
extends MiniGame
## The shared frame every repair mini-game sits in: title bar, step prompt, a tip the
## first time a game is seen, Give up, a noise meter on night jobs, a drawing stage,
## pop-up words, sparks, shake and the finish card.
##
## Games draw into `stage` by overriding _draw_game(), and get taps through
## _press / _drag / _release in stage coordinates. auto_solve calls those same
## functions, so tests go through the real hit tests and steps.

const INK := MGDraw.INK
const GREEN := MGDraw.GREEN
const GOLD := MGDraw.GOLD
const BAD := MGDraw.BAD

var difficulty := 0.3
var quiet := false
var noise := 0.0
var mistakes := 0
var stage: Control
## Seconds since start (drives idle animations).
var elapsed := 0.0
## True once the finish card is up: no more input.
var finishing := false

var _prompt_box: PanelContainer
var _prompt: Label
var _tip: Label
var _noise_meter: Control
var _noise_pulse := 0.0
var _fx: Control
var _sparks: Array[Dictionary] = []
var _shake := 0.0
var _shake_vec := Vector2.ZERO
var _pressed := false
var _card: Control
var _card_score := 0.0
var _card_stars := 0


## Call first in start(): reads the common params and builds the frame.
func setup(game_id: String, params: Dictionary, default_title: String, tip: String) -> void:
	difficulty = clampf(float(params.get("difficulty", 0.3)), 0.0, 1.0)
	quiet = bool(params.get("quiet", false))
	if title == "":
		title = default_title
	_build_frame()
	var seen := "mg_seen:" + game_id
	if not GameState.has_flag(seen):
		GameState.set_flag(seen)
		_tip.text = tip
		_tip.visible = true


# ================================================================ for games
## What to do right now, in a few words.
func step(text: String) -> void:
	_prompt.text = text
	_prompt_box.pivot_offset = _prompt_box.size / 2.0
	var tw := create_tween()
	_prompt_box.scale = Vector2(1.12, 1.12)
	tw.tween_property(_prompt_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The player got something right: the first-time tip has done its job.
func progress() -> void:
	if _tip.visible and _tip.modulate.a >= 1.0:
		var tw := create_tween()
		tw.tween_property(_tip, "modulate:a", 0.0, 0.6)
		tw.tween_callback(_tip.hide)


## A mistake: red word, clank, shake, and noise on night jobs.
func mistake(at: Vector2, word: String, noise_add := 0.12, sound := "wrench_clink") -> void:
	mistakes += 1
	Audio.play(sound, -2.0, 0.08)
	pop(at, word, BAD)
	shake(10.0)
	add_noise(noise_add)


## Noise only counts on night jobs (params.quiet).
func add_noise(amount: float) -> void:
	if not quiet or amount <= 0.0:
		return
	var before := noise
	noise = minf(1.0, noise + amount)
	_noise_pulse = 1.0
	if before < 0.6 and noise >= 0.6:
		Audio.play("heartbeat", -2.0, 0.0)


## Floating word that rises and fades. at = stage coordinates.
func pop(at: Vector2, word: String, color := UIStyle.CREAM, size := 44) -> void:
	var l := UIStyle.label(word, size, color)
	l.add_theme_constant_override("outline_size", 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2.0
	l.position = to_fx(at) - l.size / 2.0
	l.scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - 80.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


## A burst of sparks at a stage point.
func burst(at: Vector2, color: Color, count := 14, speed := 380.0, size := 7.0) -> void:
	var p := to_fx(at)
	for i in count:
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * speed * randf_range(0.35, 1.0)
		var life := randf_range(0.35, 0.7)
		_sparks.append({"p": p, "v": v, "life": life, "max": life, "color": color, "size": size * randf_range(0.6, 1.2), "g": 600.0})


## Drops falling (oil drips, water) from a stage point. life = how long they fall.
func drip(at: Vector2, color: Color, size := 8.0, life := 0.6) -> void:
	_sparks.append({"p": to_fx(at), "v": Vector2(randf_range(-20, 20), 60), "life": life, "max": life, "color": color, "size": size, "g": 1400.0})


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func to_fx(stage_pos: Vector2) -> Vector2:
	return stage.global_position + stage_pos - _fx.global_position


## The job's done: success sound, the grade card, then finish().
func complete(score: float) -> void:
	if finishing or _done:
		return
	finishing = true
	_card_score = clampf(score, 0.0, 1.0)
	Audio.play("success")
	_show_card()
	await get_tree().create_timer(1.7).timeout
	finish(true, _card_score, noise)


# ================================================================ for auto_solve
func alive() -> bool:
	return is_inside_tree() and not finishing and not _done


## Wait some seconds; false if the game ended meanwhile.
func wait(secs: float) -> bool:
	await get_tree().create_timer(secs).timeout
	return alive()


func next_frame() -> bool:
	await get_tree().process_frame
	return alive()


func auto_tap(at: Vector2) -> void:
	_press(at)
	_release(at)


## A finger drag from a to b over some seconds.
func auto_drag(a: Vector2, b: Vector2, secs: float) -> bool:
	_press(a)
	var t := 0.0
	while t < secs:
		if not await next_frame():
			return false
		t += get_process_delta_time()
		_drag(a.lerp(b, clampf(t / secs, 0.0, 1.0)))
	_release(b)
	return alive()


# ================================================================ to override
func _draw_game() -> void:
	pass


func _press(_at: Vector2) -> void:
	pass


func _drag(_at: Vector2) -> void:
	pass


func _release(_at: Vector2) -> void:
	pass


func _tick(_delta: float) -> void:
	pass


# ================================================================ frame
func _build_frame() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var safe := UIStyle.safe_margins(self)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var head := UIStyle.label(title, 40, UIStyle.ORANGE)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(head)
	# The first-time tip sits in the title bar's empty middle, so it never covers the work.
	_tip = UIStyle.label("", 25, Color("ffe7a3"))
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip.custom_minimum_size = Vector2(200, 0)
	_tip.add_theme_constant_override("outline_size", 6)
	_tip.add_theme_constant_override("line_spacing", -4)
	_tip.visible = false
	top.add_child(_tip)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visibility_changed.connect(func(): spacer.visible = not _tip.visible)
	spacer.visible = true
	top.add_child(spacer)
	if quiet:
		_noise_meter = Control.new()
		_noise_meter.custom_minimum_size = Vector2(290, 84)
		_noise_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_noise_meter.draw.connect(_draw_noise)
		top.add_child(_noise_meter)
	var give := UIStyle.button("Give up", Color("8d96a6"), 28)
	give.custom_minimum_size = Vector2(170, UIStyle.TAP)
	give.set_meta("click_sound", "ui_back")
	give.pressed.connect(_give_up)
	top.add_child(give)

	_prompt_box = PanelContainer.new()
	_prompt_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb := UIStyle.box(UIStyle.ORANGE, 22, 4, 4)
	pb.content_margin_left = 34
	pb.content_margin_right = 34
	pb.content_margin_top = 4
	pb.content_margin_bottom = 8
	_prompt_box.add_theme_stylebox_override("panel", pb)
	_prompt = UIStyle.label("", 34, INK)
	_prompt.add_theme_constant_override("outline_size", 0)
	_prompt_box.add_child(_prompt)
	col.add_child(_prompt_box)

	stage = Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.draw.connect(_draw_stage)
	stage.gui_input.connect(_on_stage_input)
	col.add_child(stage)

	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)


func _process(delta: float) -> void:
	if stage == null:
		return
	elapsed += delta
	_tick(delta)
	_shake = move_toward(_shake, 0.0, delta * 60.0)
	_shake_vec = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_noise_pulse = move_toward(_noise_pulse, 0.0, delta * 2.5)
	for s in _sparks:
		s.life -= delta
		s.v.y += float(s.g) * delta
		s.p += s.v * delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.life > 0.0)
	stage.queue_redraw()
	_fx.queue_redraw()
	if _noise_meter:
		_noise_meter.queue_redraw()
	if _card:
		_card.queue_redraw()


func _on_stage_input(event: InputEvent) -> void:
	if finishing or _done:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		_pressed = mb.pressed
		if mb.pressed:
			_press(mb.position)
		else:
			_release(mb.position)
		stage.accept_event()
	elif event is InputEventMouseMotion and _pressed:
		_drag((event as InputEventMouseMotion).position)


func _give_up() -> void:
	if finishing:
		return
	finish(false, 0.0, noise)


func _draw_stage() -> void:
	var r := Rect2(Vector2.ZERO, stage.size)
	# Pegboard by day; a dark board at night.
	var board := Color("2a3550") if quiet else Color("b98d5f")
	var hole := Color("1a2236") if quiet else Color("8a6440")
	MGDraw.box(stage, r, board, 22.0, 4.0)
	var step_px := 44.0
	var y := step_px * 0.7
	while y < r.size.y - 12.0:
		var x := step_px * 0.7
		while x < r.size.x - 12.0:
			stage.draw_circle(Vector2(x, y), 5.0, hole, true, -1.0, true)
			x += step_px
		y += step_px
	if quiet:
		# A flashlight pool over the work.
		var c := r.size / 2.0
		for i in 6:
			stage.draw_circle(c, r.size.y * (0.75 - i * 0.08), Color(1, 0.95, 0.75, 0.035), true, -1.0, true)
	stage.draw_set_transform(_shake_vec)
	_draw_game()
	stage.draw_set_transform(Vector2.ZERO)


func _draw_fx() -> void:
	for s in _sparks:
		var k: float = s.life / s.max
		var c: Color = s.color
		_fx.draw_circle(s.p, float(s.size) * (0.4 + 0.6 * k) + 2.0, Color(INK, k), true, -1.0, true)
		_fx.draw_circle(s.p, float(s.size) * (0.4 + 0.6 * k), Color(c, k), true, -1.0, true)


func _draw_noise() -> void:
	var m := _noise_meter
	var h := 34.0
	var y := (m.size.y - h) / 2.0
	MGDraw.text(m, Vector2(48, m.size.y / 2.0), "NOISE", 24, Color("c9d3e6"), 6)
	var bar := Rect2(100, y, m.size.x - 104, h)
	var grow := _noise_pulse * 6.0
	bar = bar.grow(grow)
	MGDraw.box(m, bar, Color(0, 0, 0, 0.55), 12.0, 4.0)
	if noise > 0.0:
		var col := GREEN.lerp(GOLD, clampf(noise * 2.0, 0, 1)).lerp(BAD, clampf(noise * 2.0 - 1.0, 0, 1))
		var fill := Rect2(bar.position + Vector2(5, 5), Vector2((bar.size.x - 10) * noise, bar.size.y - 10))
		MGDraw.box(m, fill, col.lerp(Color.WHITE, _noise_pulse * 0.6), 8.0, 0.0)
	for i in range(1, 4):
		var x := bar.position.x + bar.size.x * i / 4.0
		m.draw_line(Vector2(x, bar.position.y + 6), Vector2(x, bar.end.y - 6), Color(1, 1, 1, 0.25), 2.0)


# ================================================================ finish card
func _show_card() -> void:
	_card_stars = 3 if _card_score >= 0.85 else (2 if _card_score >= 0.6 else 1)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.size = Vector2(520, 300)
	_card.position = (size - _card.size) / 2.0
	_card.pivot_offset = _card.size / 2.0
	_card.draw.connect(_draw_card)
	add_child(_card)
	_card.scale = Vector2(0.2, 0.2)
	_card.set_meta("shown_stars", 0)
	var tw := create_tween()
	tw.tween_property(_card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _card_stars:
		tw.tween_interval(0.16)
		tw.tween_callback(_add_star.bind(i + 1))


func _add_star(n: int) -> void:
	_card.set_meta("shown_stars", n)
	_card.set_meta("star_t", elapsed)
	Audio.play("check_slap", -6.0 + n * 2.0, 0.02)


func _draw_card() -> void:
	var r := Rect2(Vector2.ZERO, _card.size)
	MGDraw.box(_card, r.grow(6), Color(0, 0, 0, 0.3), 30.0, 0.0)
	MGDraw.box(_card, r, UIStyle.CREAM, 28.0, 5.0)
	var word := "PERFECT!" if _card_score >= 0.92 else ("NICE WORK" if _card_score >= 0.75 \
		else ("GOOD ENOUGH" if _card_score >= 0.5 else "ROUGH JOB"))
	MGDraw.text(_card, Vector2(r.size.x / 2.0, 62), word, 54, UIStyle.ORANGE, 12)
	var shown: int = _card.get_meta("shown_stars", 0)
	for i in 3:
		var c := Vector2(r.size.x / 2.0 + (i - 1) * 120.0, 170)
		var big := 52.0
		if i == shown - 1:
			big += maxf(0.0, 14.0 - (elapsed - float(_card.get_meta("star_t", 0.0))) * 80.0)
		MGDraw.poly(_card, MGDraw.star(c, big, big * 0.45), GOLD if i < shown else Color("d9d2c3"), 5.0)
	if quiet:
		var loud := "Quiet" if noise < 0.3 else ("A bit loud" if noise < 0.7 else "LOUD")
		MGDraw.text(_card, Vector2(r.size.x / 2.0, 262), "Noise: " + loud, 30,
			GREEN if noise < 0.3 else (GOLD if noise < 0.7 else BAD), 8)

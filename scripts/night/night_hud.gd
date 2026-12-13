class_name NightHUD
extends Control
## The night mission's screen overlay, built so a phone player always knows how safe they are:
##   - the screen edges glow red as any guard's meter fills (and pulse once you're spotted)
##   - a status chip, bottom left: Sneaking / Running (loud!) / Hidden / In the light!
##   - arrows at the screen edge point to guards off screen who are onto you
##   - what you've taken tonight (top right), and "+10 Heat" pops when heat goes up
## Sits under the dialogue and the game HUD (first child of the UI layer). Never takes taps.

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.9, 0.08, 0.05, 1.0);
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.78);
	float v = smoothstep(0.26, 0.72, length(d));
	COLOR = vec4(tint.rgb, v * amount);
}
"""

var mission: NightMission
## Show the loot panel (free runs; story missions have their own goals).
var show_loot := true

var _vignette: ColorRect
var _vmat: ShaderMaterial
var _chip: PanelContainer
var _chip_label: Label
var _loot: PanelContainer
var _loot_label: Label
var _pulse := 0.0
var _heartbeat := 0.0
var _danger := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	_vmat = ShaderMaterial.new()
	_vmat.shader = sh
	_vignette.material = _vmat
	add_child(_vignette)

	_chip = PanelContainer.new()
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.88), 16, 4, 0))
	add_child(_chip)
	_chip_label = UIStyle.label("", 26)
	_chip.add_child(_chip_label)

	_loot = PanelContainer.new()
	_loot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loot.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.88), 16, 4, 0))
	add_child(_loot)
	_loot_label = UIStyle.label("", 24, Color("7ee081"))
	_loot.add_child(_loot_label)
	refresh_loot()


func refresh_loot() -> void:
	if mission == null:
		return
	var total := 0
	for l in mission.run_loot:
		total += int(l.value)
	_loot_label.text = "Tonight: $%d  (%d part%s)" % [total, mission.run_loot.size(), "" if mission.run_loot.size() == 1 else "s"]
	_loot.visible = show_loot


func _process(delta: float) -> void:
	if mission == null:
		return
	_update_danger(delta)
	_update_chip()
	_place()
	queue_redraw()


func _update_danger(delta: float) -> void:
	var worst := 0.0
	var chased := false
	for g in mission.guards:
		worst = maxf(worst, g.awareness)
		if g.state == NightGuard.State.ALERT:
			chased = true
	for c in mission.cameras:
		worst = maxf(worst, c.awareness)
	if mission.is_paused():
		worst = 0.0
		chased = false
	_danger = move_toward(_danger, worst, delta * 3.0)
	_pulse += delta * (7.0 if chased else 4.0)
	var amount := _danger * 0.55
	if chased or mission.chase_mode:
		amount = 0.55 + 0.25 * sin(_pulse)
	elif _danger > 0.45:
		amount += 0.12 * sin(_pulse)
	_vmat.set_shader_parameter("amount", clampf(amount, 0.0, 0.85))
	# A heartbeat that speeds up as they get closer to seeing you.
	_heartbeat -= delta
	if (_danger > 0.3 or chased) and _heartbeat <= 0.0:
		_heartbeat = 0.45 if chased else lerpf(1.0, 0.55, _danger)
		Audio.play("heartbeat", -8.0 + _danger * 4.0, 0.0)


func _update_chip() -> void:
	var text := "Sneaking"
	var col := UIStyle.CREAM
	if mission.player_hidden():
		text = "Hidden  -  tap to come out"
		col = Color("7ee081")
	elif mission.chase_mode or mission.running:
		text = "Running  -  loud!"
		col = Color("ff9f43")
	elif mission.is_lit(mission.player_feet()):
		text = "In the light!"
		col = Color("f1c40f")
	_chip_label.text = text
	_chip_label.add_theme_color_override("font_color", col)
	_chip.visible = not mission.is_paused() or mission.player_hidden()


func _place() -> void:
	_chip.size = _chip.get_combined_minimum_size()
	_chip.position = Vector2(28, size.y - _chip.size.y - 28)
	_loot.size = _loot.get_combined_minimum_size()
	_loot.position = Vector2(size.x - _loot.size.x - 28, 118)


## Pop "+N Heat" near the top-left heat meter.
func flash_heat(amount: int) -> void:
	var l := UIStyle.label("+%d Heat" % amount, 40, Color("ff6b4a"))
	l.position = Vector2(300, 120)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", 70.0, 1.2).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.6)
	tw.tween_callback(l.queue_free)


# ================================================================ off-screen arrows
func _draw() -> void:
	if mission == null or mission.is_paused():
		return
	var xf := get_viewport().get_canvas_transform()
	var screen := Rect2(Vector2.ZERO, size)
	var inner := screen.grow(-46.0)
	# Where to go next (the story's goal marker), when it's off screen.
	for m in mission.overlay.get_children():
		if m is MissionMarker and (m as MissionMarker).kind == MissionMarker.Kind.GOAL:
			var gp: Vector2 = xf * (m as Node2D).global_position
			if not screen.has_point(gp):
				_draw_edge_arrow(screen, inner, gp, UIStyle.ORANGE, 1.5)
	for g in mission.guards:
		if g.awareness < 0.15 and g.state == NightGuard.State.PATROL:
			continue
		var p: Vector2 = xf * (g.global_position + Vector2(0, -40))
		if screen.has_point(p):
			continue
		_draw_edge_arrow(screen, inner, p, AlertIcon.RED if g.state == NightGuard.State.ALERT else AlertIcon.YELLOW, 1.0)


func _draw_edge_arrow(screen: Rect2, inner: Rect2, target: Vector2, col: Color, size_scale: float) -> void:
	var c := screen.get_center()
	var dir := (target - c).normalized()
	var edge := _edge_point(inner, c, dir)
	var tip := edge + dir * 22.0 * size_scale
	var side := dir.orthogonal() * 16.0 * size_scale
	draw_colored_polygon(PackedVector2Array([tip + dir * 4.0, edge - side * 1.25 - dir * 4.0, edge + side * 1.25 - dir * 4.0]), NightArt.INK)
	draw_colored_polygon(PackedVector2Array([tip, edge - side, edge + side]), col)


## Where a ray from the center leaves the rect.
func _edge_point(r: Rect2, from: Vector2, dir: Vector2) -> Vector2:
	var t := INF
	if dir.x > 0.001:
		t = minf(t, (r.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (r.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (r.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (r.position.y - from.y) / dir.y)
	return from + dir * t

class_name SecurityCamera
extends Node2D
## A wall camera that sweeps a red-tinted cone back and forth. If it watches you long
## enough (the meter fills), it trips: security gets your position over the radio and heat
## goes up. Then it needs a few seconds before it can trip again.
## The position is the camera on the wall; the cone is drawn on the floor in front of it.

## The sweep, in radians: from center - half_sweep to center + half_sweep.
var center_angle := PI / 2
var half_sweep := 0.7
## Seconds for one full sweep there and back.
var sweep_seconds := 6.0
var view_range := 330.0
var view_half_angle := NightArt.CONE_HALF_ANGLE * 0.8
## Seconds of steady watching to trip it (from empty).
var trip_seconds := 1.1
var mission: NightMission
var awareness := 0.0
var look_angle := PI / 2
var light: PointLight2D
var icon: AlertIcon
var sees_now := false

var _t := 0.0
var _cooldown := 0.0


func _ready() -> void:
	add_to_group("night_cameras")
	light = PointLight2D.new()
	light.texture = NightArt.cone_texture()
	light.color = Color(1.0, 0.45, 0.4)
	light.energy = 0.9
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	NightArt.fit_cone(light, view_range)
	add_child(light)
	if NightArt.prop("security_camera") == null:
		_draw_blockout()
	else:
		var s := Sprite2D.new()
		s.texture = NightArt.prop("security_camera")
		add_child(s)


func _draw_blockout() -> void:
	var body := Node2D.new()
	body.name = "Body"
	add_child(body)
	NightArt.shape(body, NightArt.rect_points(Rect2(-12, -10, 24, 16)), Color("3a3f48"))
	NightArt.shape(body, NightArt.ellipse_points(Vector2(0, 6), Vector2(6, 5), 12), Color("111418"))
	var led := Polygon2D.new()
	led.name = "Led"
	led.polygon = NightArt.ellipse_points(Vector2(8, -5), Vector2(2.5, 2.5), 8)
	led.color = Color("ff3b30")
	body.add_child(led)


func _physics_process(delta: float) -> void:
	if mission == null or mission.is_paused():
		return
	_t += delta
	look_angle = center_angle + sin(_t * TAU / sweep_seconds) * half_sweep
	light.rotation = look_angle
	_cooldown = maxf(0.0, _cooldown - delta)
	sees_now = _cooldown <= 0.0 and _sees_player()
	if sees_now:
		var dist := global_position.distance_to(mission.player_feet())
		awareness = minf(1.0, awareness + delta / trip_seconds * lerpf(1.4, 0.8, dist / view_range))
		if awareness >= 1.0:
			_cooldown = 5.0
			mission.report_camera(self)
	else:
		awareness = maxf(0.0, awareness - delta * 0.4)
	if icon:
		icon.level = awareness
		icon.mode = AlertIcon.Mode.ALERT if _cooldown > 0.0 else AlertIcon.Mode.EYE


func _sees_player() -> bool:
	if not mission.player_visible():
		return false
	var p := mission.player_feet()
	var to := p - global_position
	if to.length() > view_range:
		return false
	if absf(angle_difference(look_angle, to.angle())) > view_half_angle:
		return false
	return mission.line_clear(global_position, p + Vector2(0, -10))

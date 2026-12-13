class_name NightGuard
extends StoryActor
## A guard on a night mission. Walks a patrol route with a flashlight, sweeping it as he
## goes, and sees the player who is inside the beam, close enough, not behind something
## solid and not hiding. What he knows shows in the bubble over his head (AlertIcon).
##
##   PATROL      walks the route, pausing at each point to sweep the light around
##   SUSPICIOUS  heard a noise or glimpsed you: walks to the spot ("?") and looks around
##   ALERT       spotted you ("!"): chases at a run. Reaching you = caught
##   SEARCH      lost you: looks around where you were last seen, then gives up
##
## The story can drive a guard (scripted = true): then only his light and bubble update,
## and the Director moves him like any other actor.

enum State { PATROL, SUSPICIOUS, ALERT, SEARCH }

## How fast the flashlight turns (radians per second).
const LOOK_TURN_SPEED := 3.2
## The meter level where a glimpse turns into "what was that?".
const SUSPICIOUS_AT := 0.45
## How fast the meter drains when he can't see you (per second).
const DECAY := 0.28
## Seconds a chasing guard keeps going after losing sight before he starts searching.
const LOST_SIGHT_TIME := 1.8
const SEARCH_TIME := 3.5
const LOOK_AROUND_TIME := 2.6
## Where the light leaves his hand, above his feet.
const HAND := Vector2(0, -6)

var mission: NightMission
var route: Array[Vector2] = []
var walk_speed := 62.0
var chase_speed := 158.0
## Seconds he stops at each route point to sweep the light.
var wait_at_points := 1.6
## How far the beam reaches (world px). Sight matches the beam.
var view_range := 250.0
var view_half_angle := NightArt.CONE_HALF_ANGLE * 0.86
var state: State = State.PATROL
## The meter: 0 = hasn't noticed, 1 = spotted.
var awareness := 0.0
## Where the light points (radians, 0 = right, PI/2 = down).
var look_angle := PI / 2
var scripted := false
## Already called it in this run (heat is only added once per guard).
var called_in := false
## True this frame if he can see the player.
var sees_now := false
var flashlight: PointLight2D
var icon: AlertIcon

var _route_i := 0
var _path := PackedVector2Array()
var _path_i := 0
var _pause := 0.0
var _sweep_t := 0.0
var _spot := Vector2.ZERO
var _last_seen := Vector2.ZERO
var _lost := 0.0
var _search_left := 0.0
var _repath := 0.0
var _look_base := PI / 2
var _seen_ago := 99.0
var _moving := false
var _started := false
## Scripted moments: the light follows where he walks unless a script points it.
var look_override := false
var _prev_pos := Vector2.ZERO


func _ready() -> void:
	super._ready()
	add_to_group("night_guards")
	flashlight = PointLight2D.new()
	flashlight.name = "Flashlight"
	flashlight.texture = NightArt.cone_texture()
	flashlight.color = Color(1.0, 0.93, 0.72)
	flashlight.energy = 1.35
	flashlight.shadow_enabled = true
	flashlight.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	flashlight.shadow_filter_smooth = 2.0
	flashlight.position = HAND
	add_child(flashlight)
	_fit_light()
	# A faint glow around him (the beam's spill), so he's never lost in the dark.
	var glow := PointLight2D.new()
	glow.texture = NightArt.pool_texture()
	glow.texture_scale = 0.42
	glow.energy = 0.45
	glow.color = Color(1.0, 0.9, 0.7)
	glow.position = Vector2(0, -20)
	add_child(glow)


## Size the light to the view range. The cone's source is the texture's left middle,
## so the texture is shifted half its (scaled) width forward.
func _fit_light() -> void:
	NightArt.fit_cone(flashlight, view_range)


func set_view_range(r: float) -> void:
	view_range = r
	if flashlight:
		_fit_light()


func start(route_points: Array[Vector2]) -> void:
	route = route_points
	_route_i = 0
	if not route.is_empty():
		global_position = route[0]
	_started = true
	_go_next_point()


func _physics_process(delta: float) -> void:
	_sweep_t += delta
	if scripted:
		_follow_motion(delta)
	_prev_pos = global_position
	if mission == null or not _started or scripted or mission.is_paused():
		_update_light()
		if rig and (mission == null or mission.is_paused()) and not scripted:
			rig.set_walking(false)
		_update_icon()
		return
	sees_now = sees_player()
	_seen_ago = 0.0 if sees_now else _seen_ago + delta
	_update_awareness(delta)
	match state:
		State.PATROL:
			_patrol(delta)
		State.SUSPICIOUS:
			_suspicious(delta)
		State.ALERT:
			_chase(delta)
		State.SEARCH:
			_search(delta)
	_update_light()
	_update_icon()


# ================================================================ seeing
## Can he see the player right now? (In the beam, in range, nothing solid between, not hidden.)
func sees_player() -> bool:
	if not mission.player_visible():
		return false
	# In the finale's chase the whole place is lit and everyone's yelling where you are.
	if mission.chase_mode:
		return true
	var p := mission.player_feet()
	var to := p - global_position
	var dist := to.length()
	# Bumping into someone in the dark counts.
	if dist < 36.0:
		return true
	var lit := mission.is_lit(p)
	var rng := view_range * (1.3 if lit else 1.0)
	var half := view_half_angle * (1.8 if lit else 1.0)
	if state == State.ALERT:
		# A chasing guard is looking right at you and swinging his light around.
		rng *= 1.25
		half *= 1.6
	if dist > rng:
		return false
	if absf(angle_difference(look_angle, to.angle())) > half:
		return false
	return mission.line_clear(global_position + HAND, p + Vector2(0, -10))


func _update_awareness(delta: float) -> void:
	if sees_now:
		var p := mission.player_feet()
		_last_seen = p
		var dist := global_position.distance_to(p)
		# Closer = faster. Standing in a light or running makes it faster still.
		var rate := lerpf(2.6, 0.75, clampf(dist / view_range, 0.0, 1.0))
		if mission.is_lit(p):
			rate *= 1.5
		if mission.running:
			rate *= 1.3
		if state == State.ALERT:
			rate = 10.0
		awareness = minf(awareness + rate * delta, mission.max_awareness)
		if awareness >= 1.0 and state != State.ALERT:
			_become_alert()
		elif awareness >= SUSPICIOUS_AT and (state == State.PATROL or state == State.SEARCH):
			_become_suspicious(p, true)
		elif state == State.SUSPICIOUS:
			# Still looking at you: keep walking toward where you are.
			_spot = p
	elif _seen_ago > 0.5 and state != State.ALERT:
		awareness = maxf(0.0, awareness - DECAY * delta)


## Something made a noise (a dropped bolt, running, a barking dog).
func hear(at: Vector2) -> void:
	if state == State.ALERT:
		if not sees_now:
			_last_seen = at
		return
	awareness = maxf(awareness, minf(SUSPICIOUS_AT + 0.05, mission.max_awareness))
	_become_suspicious(at, false)


## Another guard (or a camera) radioed in where you are.
func radio_alert(at: Vector2) -> void:
	_last_seen = at
	_lost = 0.0
	if state != State.ALERT:
		awareness = 1.0
		state = State.ALERT
		_go(at)


func _become_suspicious(at: Vector2, glimpsed: bool) -> void:
	var was := state
	state = State.SUSPICIOUS
	_spot = at
	_pause = 0.0
	_go(at)
	if was == State.PATROL:
		Audio.play("blip", -6.0, 0.1)
		mission.guard_line(self, "glimpse" if glimpsed else "heard")


func _become_alert() -> void:
	state = State.ALERT
	awareness = 1.0
	_lost = 0.0
	_go(_last_seen)
	mission.report_spotted(self)


# ================================================================ states
func _patrol(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		_look_around(delta, 1.15)
		if _pause <= 0.0:
			_go_next_point()
		return
	if _step(delta, walk_speed):
		_pause = wait_at_points
		_look_base = look_angle


func _suspicious(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		_look_around(delta, 1.4)
		if _pause <= 0.0:
			_give_up()
		return
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.5
		_go(_spot)
	if _step(delta, walk_speed * 1.25) or global_position.distance_to(_spot) < 26.0:
		_pause = LOOK_AROUND_TIME
		_look_base = look_angle


func _chase(delta: float) -> void:
	_check_catch()
	if sees_now:
		_lost = 0.0
	else:
		_lost += delta
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.3
		_go(_last_seen)
	var arrived := _step(delta, chase_speed)
	if (arrived and _lost > LOST_SIGHT_TIME * 0.5) or _lost > LOST_SIGHT_TIME * 2.5:
		state = State.SEARCH
		_search_left = SEARCH_TIME
		_look_base = look_angle
		awareness = 0.8
		mission.guard_line(self, "searching")


func _search(delta: float) -> void:
	_check_catch()
	_search_left -= delta
	_look_around(delta, 1.6)
	if _search_left <= 0.0:
		_give_up()


func _give_up() -> void:
	if state == State.SEARCH or awareness > 0.3:
		mission.guard_line(self, "give_up")
	state = State.PATROL
	awareness = minf(awareness, 0.3)
	_pause = 0.0
	_route_i = _nearest_route_point()
	_go(route[_route_i] if not route.is_empty() else global_position)


## Caught: he's chasing and has reached you. Hiding only saves you if he didn't see you get in.
func _check_catch() -> void:
	if global_position.distance_to(mission.player_feet()) > NightMission.CATCH_DISTANCE:
		return
	if mission.player_hidden() and not mission.hid_while_seen:
		return
	mission.report_caught(self)


# ================================================================ moving and looking
func _go_next_point() -> void:
	if route.is_empty():
		return
	_route_i = (_route_i + 1) % route.size()
	_go(route[_route_i])


func _nearest_route_point() -> int:
	var best := 0
	for i in route.size():
		if route[i].distance_to(global_position) < route[best].distance_to(global_position):
			best = i
	return best


func _go(to: Vector2) -> void:
	_path = mission.path(global_position, to)
	_path_i = 0


## Walk along the path. Returns true once there.
func _step(delta: float, speed: float) -> bool:
	while _path_i < _path.size() and global_position.distance_to(_path[_path_i]) < 2.0:
		_path_i += 1
	if _path_i >= _path.size():
		_set_moving(false)
		return true
	var next := _path[_path_i]
	var dir := global_position.direction_to(next)
	global_position = global_position.move_toward(next, speed * delta)
	_set_moving(true)
	# Look where you're going, with a lazy sweep (none while chasing: eyes on the target).
	var sweep := 0.0 if state == State.ALERT else sin(_sweep_t * 1.7) * 0.32
	var target := dir.angle() + sweep
	if state == State.ALERT and sees_now:
		target = (mission.player_feet() - global_position).angle()
	look_angle = rotate_toward(look_angle, target, LOOK_TURN_SPEED * (1.6 if state == State.ALERT else 1.0) * delta)
	return false


## Stand still and sweep the light side to side around the way he was facing.
func _look_around(delta: float, width: float) -> void:
	_set_moving(false)
	var target := _look_base + sin(_sweep_t * 1.25) * width
	look_angle = rotate_toward(look_angle, target, LOOK_TURN_SPEED * delta)


## Point the light at something (story scripts). It stays there until reset_calm().
func look_at_point(p: Vector2) -> void:
	look_override = true
	look_angle = (p - global_position).angle()


## While a script walks him, the light swings to where he's going.
func _follow_motion(delta: float) -> void:
	var moved := global_position - _prev_pos
	if look_override or moved.length() < 0.05:
		return
	look_angle = rotate_toward(look_angle, moved.angle(), LOOK_TURN_SPEED * 1.5 * delta)


func _set_moving(on: bool) -> void:
	if on != _moving:
		_moving = on
		if rig:
			rig.set_walking(on)
			rig.walk_fps = 13.0 if state == State.ALERT else 8.0


func _update_light() -> void:
	if flashlight:
		flashlight.rotation = look_angle
	if rig and (_moving or scripted or state != State.PATROL or _pause > 0.0):
		rig.face_direction(Vector2.from_angle(look_angle))


func _update_icon() -> void:
	if icon == null:
		return
	icon.level = awareness
	match state:
		State.ALERT:
			icon.mode = AlertIcon.Mode.ALERT
		State.SUSPICIOUS, State.SEARCH:
			icon.mode = AlertIcon.Mode.QUESTION
		_:
			icon.mode = AlertIcon.Mode.EYE


## Back to his route from where he is, calm (after a scripted moment or a restart).
func reset_calm() -> void:
	look_override = false
	scripted = false
	state = State.PATROL
	awareness = 0.0
	_pause = 0.0
	_lost = 0.0
	_route_i = _nearest_route_point()
	_go(route[_route_i] if not route.is_empty() else global_position)

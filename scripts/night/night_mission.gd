class_name NightMission
extends Node2D
## Runs the stealth on a night level: the darkness and lights, guards, cameras, the dog,
## hiding spots, loot, noise, and what happens when you're spotted or caught.
## A level builds its world, then calls add_* to place things and start() to begin.
## Free junkyard runs and the story missions (Scenes 9 and 20) use the same pieces; story
## scripts change the rules (no spotting in the tutorial, a chase in the finale).
##
## Controls (tap only): tap the ground to sneak there; tap twice quickly to run (fast, but
## every few steps is a noise guards can hear). Tap a hiding spot to hide; tap anywhere to
## come out. Tap a part to take it (a mini-game; mistakes make noise).

signal player_hid(spot: HidingSpot)
signal player_unhid(spot: HidingSpot)
signal loot_taken(spot: LootSpot, value: int)
signal spotted(by: Node)
signal caught(by: Node)
signal noise_made(at: Vector2, radius: float)

# ---- tunables
const SNEAK_SPEED := 105.0
const RUN_SPEED := 200.0
## Two taps closer together than this (seconds, world px) = run.
const DOUBLE_TAP_SECONDS := 0.4
const DOUBLE_TAP_DISTANCE := 120.0
## Running is heard this far away, once every RUN_NOISE_EVERY seconds.
const RUN_NOISE_RADIUS := 190.0
const RUN_NOISE_EVERY := 0.55
## A chasing guard this close catches you.
const CATCH_DISTANCE := 26.0
## Mini-game noise (0..1) carries this far: quiet slip .. dropped bolt.
const MINIGAME_NOISE_MIN := 160.0
const MINIGAME_NOISE_MAX := 560.0
## Night darkness: blockout colors are bright, real night art is already dark.
const NIGHT_TINT_BLOCKOUT := Color(0.3, 0.33, 0.5)
const NIGHT_TINT_ART := Color(0.55, 0.58, 0.75)
## Seconds between generic guard lines (so they don't talk over each other).
const LINE_COOLDOWN := 7.0

## Generic guard lines from the design doc (Extra Voicelines, Security guards).
const GUARD_LINES := {
	"glimpse": ["Hey! Who's back there?"],
	"heard": ["I know I heard something...", "Hey! Who's back there?"],
	"searching": ["I know I heard something..."],
	"give_up": ["Probably just a raccoon. A big raccoon. With bolt cutters.", "Nobody's paying me enough for this."],
}

var level: Node2D
var player: Player
var actors: Node2D
var walk_area: WalkArea
## World-space layer for bubbles and markers: moves with the camera, not darkened.
var overlay: CanvasLayer
var hud: NightHUD
var dark: CanvasModulate

var guards: Array[NightGuard] = []
var cameras: Array[SecurityCamera] = []
var dogs: Array[GuardDog] = []
var hiding_spots: Array[HidingSpot] = []
var loot_spots: Array[LootSpot] = []
## Solid shapes that block sight (world polygons).
var blockers: Array[PackedVector2Array] = []
## Lit areas: [center, radius]. Standing in one makes you easy to see.
var lit_zones: Array = []

## The AI only runs while active (and nothing else has the screen).
var active := false
## Cap on guard meters. The tutorial sets it under 1 so nobody can spot you.
var max_awareness := 1.0
## Guards radio each other: when one spots you, the others come.
var radios := false
## The finale's chase: you always run, guards always know where you are.
var chase_mode := false
## All the lights are on (the alarm): you're lit everywhere.
var lights_up := false
## Generic guard lines on/off (story scenes turn them off while they talk).
var lines_on := true
var running := false
var hidden_in: HidingSpot
## You climbed into hiding while a guard was watching: he'll pull you out.
var hid_while_seen := false
## Parts taken on this run: [{id, value}]. Lost if you're caught.
var run_loot: Array = []
## Tests only: guards can't see you.
var ghost := false
## Who handles being caught (free run: lose the loot; story: restart a checkpoint).
var on_caught: Callable

var _last_tap_time := -10.0
var _last_tap_pos := Vector2.ZERO
var _run_noise_t := 0.0
var _left_spot: HidingSpot
var _left_spot_time := -10.0
var _line_cd := 0.0
var _caught_busy := false
var _peek: MissionMarker
var _player_glow: PointLight2D
var _cameras_called: Dictionary = {}
var _real_art := false


## Build the night on a level. real_art = the level has its painted night map.
func setup(level_root: Node2D, real_art: bool) -> void:
	level = level_root
	_real_art = real_art
	actors = level.get_node("Actors")
	player = actors.get_node("Player") as Player
	walk_area = level.get_node("WalkArea") as WalkArea
	dark = CanvasModulate.new()
	dark.name = "Night"
	dark.color = NIGHT_TINT_ART if real_art else NIGHT_TINT_BLOCKOUT
	level.add_child(dark)
	overlay = CanvasLayer.new()
	overlay.name = "NightOverlay"
	overlay.follow_viewport_enabled = true
	overlay.layer = 0
	level.add_child(overlay)
	# Your eyes adjust: a faint cool glow around you so you can always see yourself.
	# It isn't "light" for the guards.
	_player_glow = PointLight2D.new()
	_player_glow.texture = NightArt.pool_texture()
	_player_glow.texture_scale = 0.7
	_player_glow.energy = 0.4
	_player_glow.color = Color(0.7, 0.8, 1.0)
	_player_glow.position = Vector2(0, -24)
	player.add_child(_player_glow)
	player.walk_speed = SNEAK_SPEED
	EventBus.world_tapped.connect(_on_world_tapped)
	EventBus.player_arrived.connect(_on_player_arrived)


## Put the HUD on the game's UI layer (under dialogue and the status panel).
func attach_hud(ui: CanvasLayer, show_loot: bool) -> void:
	hud = NightHUD.new()
	hud.name = "NightHUD"
	hud.mission = self
	hud.show_loot = show_loot
	ui.add_child(hud)
	ui.move_child(hud, 0)


func director() -> Director:
	var game := level.get_parent()
	return game.get("director") as Director if game else null


func start() -> void:
	active = true


func stop() -> void:
	active = false
	running = false


## The AI waits while anything else has the screen (a mini-game, dialogue, the pause menu).
func is_paused() -> bool:
	return not active or GameState.is_input_locked()


# ================================================================ building
## Something solid that blocks sight. light_core = the part that casts light shadows
## (a smaller core, so the faces of the block itself still catch the light).
func add_blocker(points: PackedVector2Array, light_core: PackedVector2Array = PackedVector2Array()) -> void:
	blockers.append(points)
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	poly.polygon = light_core if not light_core.is_empty() else points
	poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
	occ.occluder = poly
	level.add_child(occ)


## A rectangle blocker whose light shadow comes from its middle third.
func add_block_rect(r: Rect2) -> void:
	var core := Rect2(r.position + Vector2(r.size.x * 0.08, r.size.y * 0.33), Vector2(r.size.x * 0.84, r.size.y * 0.34))
	add_blocker(NightArt.rect_points(r), NightArt.rect_points(core))


## A pool of light (a floodlight, show lights). Standing in it makes you easy to see.
func add_light_pool(center: Vector2, radius: float, color := Color(1.0, 0.95, 0.8), energy := 1.2, shadows := true) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = NightArt.pool_texture()
	l.texture_scale = radius * 2.0 / l.texture.get_width()
	l.color = color
	l.energy = energy
	l.shadow_enabled = shadows
	l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	l.position = center
	level.add_child(l)
	lit_zones.append([center, radius * 0.78])
	return l


func add_guard(cast_id: String, route: Array[Vector2], opts: Dictionary = {}) -> NightGuard:
	var g := NightGuard.new(cast_id)
	g.name = "Guard%d" % (guards.size() + 1)
	g.mission = self
	g.walk_speed = float(opts.get("walk_speed", g.walk_speed))
	g.chase_speed = float(opts.get("chase_speed", g.chase_speed))
	g.wait_at_points = float(opts.get("wait", g.wait_at_points))
	actors.add_child(g)
	g.set_view_range(float(opts.get("range", g.view_range)))
	g.rig.step_sound = ""
	g.icon = _icon_for(g, Vector2(0, -88))
	guards.append(g)
	if route.is_empty():
		return g
	g.global_position = route[0]
	if walk_area.is_walk_ready:
		g.start(route)
	else:
		walk_area.became_ready.connect(g.start.bind(route), CONNECT_ONE_SHOT)
	return g


func add_camera(at: Vector2, center_angle: float, half_sweep: float, view_range := 330.0) -> SecurityCamera:
	var c := SecurityCamera.new()
	c.mission = self
	c.position = at
	c.center_angle = center_angle
	c.half_sweep = half_sweep
	c.view_range = view_range
	level.add_child(c)
	c.icon = _icon_for(c, Vector2(0, -30))
	cameras.append(c)
	return c


func add_dog(from: Vector2, to: Vector2) -> GuardDog:
	var dog := GuardDog.new()
	dog.mission = self
	dog.run_from = from
	dog.run_to = to
	dog.position = from
	actors.add_child(dog)
	dog.icon = _icon_for(dog, Vector2(0, -52))
	dogs.append(dog)
	return dog


## A hiding spot. art = its picture (origin at the bottom middle), interact = where you stand.
func add_hiding_spot(id: String, at: Vector2, art: Node2D, interact: Vector2, tap_size := Vector2(90, 70)) -> HidingSpot:
	var h := HidingSpot.new()
	h.name = "Hide_" + id
	h.display_name = "Hiding spot"
	h.position = at
	h.mission = self
	h.tap_size = tap_size
	if art:
		h.art = art
		h.add_child(art)
	var p := Marker2D.new()
	p.name = "InteractPoint"
	p.position = interact - at
	h.add_child(p)
	actors.add_child(h)
	hiding_spots.append(h)
	return h


## A part you can take. The caller connects `used` (or calls take_loot) to run it.
func add_loot_spot(id: String, loot_id: String, at: Vector2, interact: Vector2, art: Node2D = null, tap_size := Vector2(130, 80)) -> LootSpot:
	var s := LootSpot.new()
	s.name = "Loot_" + id
	s.loot_id = loot_id
	s.position = at
	s.tap_size = tap_size
	s.display_name = s.part_name()
	if art:
		s.art = art
		s.add_child(art)
	var p := Marker2D.new()
	p.name = "InteractPoint"
	p.position = interact - at
	s.add_child(p)
	actors.add_child(s)
	loot_spots.append(s)
	return s


func add_marker(kind: MissionMarker.Kind, at: Vector2, text := "", lift := 70.0) -> MissionMarker:
	var m := MissionMarker.new()
	m.kind = kind
	m.text = text
	m.lift = lift
	m.position = at
	overlay.add_child(m)
	return m


func _icon_for(target: Node2D, head: Vector2) -> AlertIcon:
	var i := AlertIcon.new()
	i.target = target
	i.head_offset = head
	overlay.add_child(i)
	return i


# ================================================================ queries
func player_feet() -> Vector2:
	return player.global_position


func player_hidden() -> bool:
	return hidden_in != null


## Can anything see the player at all right now (not hidden, not a test ghost)?
func player_visible() -> bool:
	return not ghost and hidden_in == null and player.visible


func is_lit(p: Vector2) -> bool:
	if lights_up:
		return true
	for z in lit_zones:
		if p.distance_to(z[0]) <= float(z[1]):
			return true
	return false


## True if nothing solid is between a and b.
func line_clear(a: Vector2, b: Vector2) -> bool:
	var seg := Rect2(a, Vector2.ZERO).expand(b)
	for poly in blockers:
		if not seg.intersects(_bounds(poly)):
			continue
		var n := poly.size()
		for i in n:
			if Geometry2D.segment_intersects_segment(a, b, poly[i], poly[(i + 1) % n]) != null:
				return false
	return true


func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


## A walking path on this level's walk area (empty until navigation is ready).
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var map := walk_area.get_navigation_map()
	return NavigationServer2D.map_get_path(map, from, NavigationServer2D.map_get_closest_point(map, to), true)


## Length of the walking path between two points (INF if there's no way).
func path_length(from: Vector2, to: Vector2) -> float:
	var p := path(from, to)
	if p.is_empty():
		return INF
	var total := 0.0
	for i in range(1, p.size()):
		total += p[i - 1].distance_to(p[i])
	if p[p.size() - 1].distance_to(to) > 12.0:
		return INF
	return total


# ================================================================ noise
## Something loud happened: guards within radius come to look. The ring shows how far it carried.
func make_noise(at: Vector2, radius: float, color := Color("f39c12")) -> void:
	var ring := NoiseRing.new()
	ring.radius = radius
	ring.color = color
	ring.position = at
	overlay.add_child(ring)
	noise_made.emit(at, radius)
	if not active:
		return
	for g in guards:
		if not g.scripted and g.global_position.distance_to(at) <= radius:
			g.hear(at)


func _physics_process(delta: float) -> void:
	_line_cd = maxf(0.0, _line_cd - delta)
	if is_paused():
		return
	if (running or chase_mode) and player.is_moving():
		_run_noise_t -= delta
		if _run_noise_t <= 0.0:
			_run_noise_t = RUN_NOISE_EVERY
			if not chase_mode:
				make_noise(player.global_position, RUN_NOISE_RADIUS, Color(1, 1, 1, 0.7))
	else:
		_run_noise_t = 0.0


# ================================================================ taps: sneak, run, hide
func _on_world_tapped(at: Vector2) -> void:
	if not active:
		return
	if hidden_in:
		_leave_spot()
	var now := Time.get_ticks_msec() / 1000.0
	running = chase_mode or (now - _last_tap_time < DOUBLE_TAP_SECONDS and at.distance_to(_last_tap_pos) < DOUBLE_TAP_DISTANCE)
	_last_tap_time = now
	_last_tap_pos = at
	player.walk_speed = RUN_SPEED if running else SNEAK_SPEED
	player.rig.walk_fps = 13.0 if running else 7.0
	player.rig.step_volume_db = -6.0 if running else -16.0


func _on_player_arrived(_at: Vector2) -> void:
	if not chase_mode:
		running = false
		player.walk_speed = SNEAK_SPEED


## Tapping a hiding spot: climb in, or climb out if you're in it.
func toggle_hide(spot: HidingSpot) -> void:
	if hidden_in == spot:
		_leave_spot()
		return
	# The tap that just got you out of this spot also "used" it; don't hide again.
	if spot == _left_spot and Time.get_ticks_msec() / 1000.0 - _left_spot_time < 0.6:
		return
	if chase_mode:
		return
	_enter_spot(spot)


func _enter_spot(spot: HidingSpot) -> void:
	hidden_in = spot
	hid_while_seen = false
	for g in guards:
		if g.sees_now:
			hid_while_seen = true
	player.stop()
	player.global_position = spot.get_interact_position()
	running = false
	player.walk_speed = SNEAK_SPEED
	Audio.play("hide", -3.0, 0.1)
	spot.wobble()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player.rig, "modulate:a", 0.0, 0.18)
	tw.tween_property(player.rig, "scale", Vector2(0.7, 0.7), 0.18)
	_peek = add_marker(MissionMarker.Kind.PEEK, spot.global_position)
	player_hid.emit(spot)


func _leave_spot() -> void:
	var spot := hidden_in
	if spot == null:
		return
	hidden_in = null
	hid_while_seen = false
	_left_spot = spot
	_left_spot_time = Time.get_ticks_msec() / 1000.0
	Audio.play("hide", -6.0, 0.15)
	spot.wobble()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player.rig, "modulate:a", 1.0, 0.15)
	tw.tween_property(player.rig, "scale", Vector2.ONE, 0.15)
	if is_instance_valid(_peek):
		_peek.queue_free()
	player_unhid.emit(spot)


## Come out of hiding without a tap (restarts, cutscenes).
func unhide() -> void:
	_leave_spot()
	player.rig.modulate.a = 1.0
	player.rig.scale = Vector2.ONE


# ================================================================ loot
## Take a part: plays its mini-game (quiet: mistakes make noise), adds it to your loot.
## Returns the mini-game result plus "value". extra = more mini-game params.
func take_loot(spot: LootSpot, extra: Dictionary = {}, add_to_loot := true) -> Dictionary:
	var info := spot.info()
	var params := {"title": "Take the " + spot.part_name(), "quiet": true, "difficulty": 0.4}
	params.merge(extra, true)
	player.stop()
	var r: Dictionary = await MiniGames.play(self, String(info.get("minigame", "socket")), params)
	r["value"] = 0
	if r.ok:
		var value := spot.value_for(float(r.score))
		r["value"] = value
		spot.mark_taken()
		if add_to_loot:
			GameState.add_loot(spot.loot_id, value)
			run_loot.append({"id": spot.loot_id, "value": value})
		if hud:
			hud.refresh_loot()
		loot_taken.emit(spot, value)
	if float(r.get("noise", 0.0)) > 0.05:
		make_noise(spot.global_position, lerpf(MINIGAME_NOISE_MIN, MINIGAME_NOISE_MAX, float(r.noise)))
	return r


## Caught: everything taken this run is gone.
func lose_run_loot() -> void:
	for l in run_loot:
		GameState.take_loot(String(l.id))
	run_loot.clear()
	if hud:
		hud.refresh_loot()


# ================================================================ spotted and caught
## A guard's meter filled. Before heat exists (early game) he just yells and comes after you.
## After "heat_on": heat goes up and the first time ever is Scene 15 (CAUGHT).
func report_spotted(by: NightGuard) -> void:
	Audio.play("alert", -2.0, 0.0)
	spotted.emit(by)
	if radios:
		_radio_all(by)
	if not GameState.has_flag("heat_on"):
		_say_now(by.cast_id, "Hey! Who's back there?")
		return
	if by.called_in:
		return
	by.called_in = true
	_add_spotted_heat(by)
	if not GameState.has_flag("seen:first_spotted"):
		GameState.set_flag("seen:first_spotted")
		_scene15(by.cast_id)
	else:
		_say_now(by.cast_id, "I'm calling it in!")


## A camera tripped: heat, and every guard gets your position over the radio.
func report_camera(cam: SecurityCamera) -> void:
	Audio.play("alert", -2.0, 0.0)
	spotted.emit(cam)
	for g in guards:
		g.radio_alert(player_feet())
	if not guards.is_empty():
		_say_now(guards[0].cast_id, "Hey! Who's back there?")
	if GameState.has_flag("heat_on") and not _cameras_called.has(cam):
		_cameras_called[cam] = true
		_add_spotted_heat(cam)


func _add_spotted_heat(by: Node) -> void:
	GameState.add_heat(Economy.SPOTTED_HEAT)
	GameState.set_flag("spotted_once")
	EventBus.player_spotted.emit(by)
	if hud:
		hud.flash_heat(Economy.SPOTTED_HEAT)


## SCENE 15: CAUGHT (heat tutorial). The guard's lines are barks so the game keeps running:
## you have to break line of sight and get out.
func _scene15(who: String) -> void:
	_say_now(who, "HEY! You! Stop right there!")
	await get_tree().create_timer(2.6).timeout
	_say_now(who, "I'm calling this in!")


func _radio_all(from: NightGuard) -> void:
	for g in guards:
		if g != from:
			g.radio_alert(player_feet())


func report_caught(by: Node) -> void:
	if _caught_busy or not active:
		return
	_caught_busy = true
	active = false
	running = false
	player.stop()
	caught.emit(by)
	if on_caught.is_valid():
		await on_caught.call(by)
	_caught_busy = false


# ================================================================ guard talk
## A generic guard line (with a cooldown, so they don't talk over each other).
func guard_line(g: NightGuard, kind: String) -> void:
	if not lines_on or _line_cd > 0.0 or not GUARD_LINES.has(kind):
		return
	var options: Array = GUARD_LINES[kind]
	_say_now(g.cast_id, String(options[randi() % options.size()]))


func _say_now(who: String, text: String) -> void:
	_line_cd = LINE_COOLDOWN
	var d := director()
	if d:
		d.bark(who, text)


# ================================================================ restarts
## Put every guard back on his route, calm (story checkpoints). Heat already added stays.
func reset_guards() -> void:
	for g in guards:
		if not g.route.is_empty():
			g.global_position = g.route[0]
		g.reset_calm()
	for c in cameras:
		c.awareness = 0.0

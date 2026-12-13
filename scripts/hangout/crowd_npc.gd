class_name CrowdNPC
extends Interactable
## Someone hanging out at Lucky's. Wanders between hangout spots (tables, open hoods, the
## food truck), stands around, turns to talk to whoever's next to them, and now and then
## says something short in a speech bubble. Tap them to talk (Luckys handles the talking).
## kind: "mechanic", "racer", "tow" (random crowd), "dealer", or a cast id ("rob", "dante").

signal talk_requested(npc: CrowdNPC)

const SPEED := 46.0
const BUBBLE_SECONDS := 2.4

var kind := "mechanic"
var person_name := ""
var role := ""
var look: CharacterAppearance
## Stays at its spot (the parts guy). talk_spot = where you stand to talk to them.
var stays := false
var talk_spot := Vector2.INF

var rig: CharacterRig
var spots: HangoutSpots
var rng := RandomNumberGenerator.new()

var _spot := -1
var _path: PackedVector2Array = []
var _wait := 0.0
var _chat_wait := 0.0
var _hold := 0.0
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_tween: Tween


func _ready() -> void:
	super._ready()
	display_name = person_name
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 13.0, sin(a) * 4.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.3)
	add_child(shadow)
	rig = CharacterRig.new()
	rig.step_sound = ""
	add_child(rig)
	rig.apply_appearance(look)
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(36, 70)
	shape.shape = r
	shape.position = Vector2(0, -32)
	add_child(shape)
	_wait = rng.randf_range(0.5, 6.0)
	_chat_wait = rng.randf_range(3.0, 12.0)
	EventBus.player_move_started.connect(_on_player_move)


## Put them at a spot right away (when the place loads, people are already there).
func place_at_spot(i: int) -> void:
	_spot = i
	position = spots.position_of(i)
	_face_point(spots.look_at_of(i))


## Where the player stands to talk: their own talk spot, or the first open side of them.
func get_interact_position() -> Vector2:
	if talk_spot != Vector2.INF:
		return talk_spot
	var map := get_world_2d().navigation_map
	for off in [Vector2(0, 30), Vector2(34, 6), Vector2(-34, 6), Vector2(0, -26)]:
		var p: Vector2 = global_position + off
		if NavigationServer2D.map_get_closest_point(map, p).distance_to(p) < 3.0:
			return p
	return NavigationServer2D.map_get_closest_point(map, global_position + Vector2(0, 30))


func _on_interact(by: Node) -> void:
	_hold = 9999.0
	_stop()
	face_toward((by as Node2D).global_position)
	talk_requested.emit(self)


## Done talking: go back to hanging out after a moment.
func release_talk() -> void:
	_hold = rng.randf_range(2.0, 4.0)


func face_toward(p: Vector2) -> void:
	rig.face_direction(p - global_position)


# ================================================================ hanging out
func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		return
	if not _path.is_empty():
		_walk(delta)
		return
	_chat_wait -= delta
	if _chat_wait <= 0.0:
		_chat_wait = rng.randf_range(7.0, 18.0)
		_chat()
	if stays:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = rng.randf_range(8.0, 20.0)
		if rng.randf() < 0.55:
			_move_to_new_spot()


func _move_to_new_spot() -> void:
	var next := spots.claim(self, rng)
	if next == -1:
		return
	var map := get_world_2d().navigation_map
	var path := NavigationServer2D.map_get_path(map, global_position, spots.position_of(next), true)
	if path.size() < 2:
		spots.release(next)
		return
	if _spot != -1:
		spots.release(_spot)
	_spot = next
	_path = path
	rig.set_walking(true)


func _walk(delta: float) -> void:
	var target := _path[0]
	var to := target - global_position
	var step := SPEED * delta
	if to.length() <= step:
		global_position = target
		_path.remove_at(0)
		if _path.is_empty():
			rig.set_walking(false)
			_face_point(spots.look_at_of(_spot))
		return
	rig.face_direction(to)
	global_position += to.normalized() * step


func _stop() -> void:
	if not _path.is_empty():
		_path = PackedVector2Array()
		rig.set_walking(false)


func _face_point(p: Vector2) -> void:
	if p.distance_to(global_position) > 1.0:
		rig.face_direction(p - global_position)


## Turn to someone nearby and say something short.
func _chat() -> void:
	if _spot != -1 and not stays:
		var other := spots.neighbor(_spot, rng) as Node2D
		if other:
			face_toward(other.global_position)
	say(Rumors.chatter())


## A small speech bubble over their head.
func say(text: String, seconds := BUBBLE_SECONDS) -> void:
	if _bubble == null:
		_bubble = PanelContainer.new()
		_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := UIStyle.box(UIStyle.CREAM, 14, 3, 0)
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		_bubble.add_theme_stylebox_override("panel", box)
		_bubble.scale = Vector2(0.5, 0.5)
		_bubble.z_index = 40
		# Lit on its own: the night tint would make it hard to read.
		_bubble.modulate = Luckys.unlit()
		add_child(_bubble)
		_bubble_label = UIStyle.label("", 26, UIStyle.INK)
		_bubble_label.add_theme_constant_override("outline_size", 0)
		_bubble.add_child(_bubble_label)
	_bubble_label.text = text
	_bubble.size = _bubble.get_combined_minimum_size()
	_bubble.position = Vector2(-_bubble.size.x * 0.25, -96)
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble.modulate.a = 0.0
	_bubble_tween = create_tween()
	_bubble_tween.tween_property(_bubble, "modulate:a", 1.0, 0.15)
	_bubble_tween.tween_interval(seconds)
	_bubble_tween.tween_property(_bubble, "modulate:a", 0.0, 0.3)


## The player is walking over to talk: stay put so they can reach you.
func _on_player_move(target: Vector2) -> void:
	if target.distance_to(get_interact_position()) < 30.0:
		_stop()
		if _hold < 6.0:
			_hold = 6.0

class_name MissionMarker
extends Node2D
## A world marker on the night overlay (not darkened): a bobbing bubble over something
## you can use, with its name when you're close.
##   LOOT  green wrench bubble over a part you can take
##   EXIT  the way out
##   GOAL  a big bouncing arrow for the current objective (story missions)
##   PEEK  two eyes peeking out of the hiding spot you're in

enum Kind { LOOT, EXIT, GOAL, PEEK }

var kind: Kind = Kind.LOOT
var text := ""
## Height of the bubble above the spot.
var lift := 70.0
## Name shows when the player is closer than this (0 = always).
var label_range := 190.0
## The bubble hides when the player is closer than this (so it never covers them).
var hide_within := 0.0
var _t := 0.0
var _show_label := false
var _player: Node2D


func _ready() -> void:
	_t = randf() * TAU
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _process(delta: float) -> void:
	_t += delta
	var near := label_range <= 0.0 or (is_instance_valid(_player) and _player.global_position.distance_to(global_position) < label_range)
	_show_label = text != "" and near
	visible = hide_within <= 0.0 or not is_instance_valid(_player) \
		or _player.global_position.distance_to(global_position) > hide_within
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.PEEK:
			_draw_peek()
			return
		Kind.GOAL:
			_draw_goal_arrow()
		_:
			_draw_bubble()
	if _show_label:
		_draw_label()


func _draw_bubble() -> void:
	var y := -lift + sin(_t * 2.4) * 3.0
	var c := Vector2(0, y)
	var col := Color("2ecc71") if kind == Kind.LOOT else Color("6aa8e8")
	draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 11), c + Vector2(6, 11), c + Vector2(0, 19)]), NightArt.INK)
	draw_circle(c, 15.0, NightArt.INK)
	draw_circle(c, 12.5, col)
	if kind == Kind.LOOT:
		# A little wrench.
		draw_line(c + Vector2(-5, 5), c + Vector2(4, -4), NightArt.INK, 3.5)
		draw_arc(c + Vector2(5, -5), 4.0, PI * 0.9, PI * 2.6, 10, NightArt.INK, 3.0)
	else:
		# An arrow pointing out.
		draw_line(c + Vector2(-6, 0), c + Vector2(5, 0), NightArt.INK, 3.5)
		draw_colored_polygon(PackedVector2Array([c + Vector2(8, 0), c + Vector2(2, -6), c + Vector2(2, 6)]), NightArt.INK)


func _draw_goal_arrow() -> void:
	var y := -lift - absf(sin(_t * 3.2)) * 10.0
	var pts := PackedVector2Array([Vector2(-11, y - 22), Vector2(11, y - 22), Vector2(11, y - 8), Vector2(20, y - 8),
		Vector2(0, y + 10), Vector2(-20, y - 8), Vector2(-11, y - 8)])
	var outline := PackedVector2Array()
	for p in pts:
		outline.append(p)
	outline.append(pts[0])
	draw_colored_polygon(pts, UIStyle.ORANGE)
	draw_polyline(outline, NightArt.INK, 3.0)


func _draw_label() -> void:
	var font := ThemeDB.fallback_font
	var size := 15
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# Goal labels go under the arrow (the top of the screen is the hint's).
	var top := -lift + 30.0 if kind == Kind.GOAL else -lift - 40.0
	var r := Rect2(-w / 2.0 - 7.0, top - 15.0, w + 14.0, 21.0)
	draw_rect(r, Color(0.08, 0.1, 0.17, 0.9))
	draw_rect(r, NightArt.INK, false, 2.0)
	draw_string(font, Vector2(-w / 2.0, top + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UIStyle.CREAM)


func _draw_peek() -> void:
	# Blink now and then.
	var open := fmod(_t, 3.2) > 0.15
	for x in [-6.0, 6.0]:
		var c := Vector2(x, -30)
		if open:
			draw_circle(c, 4.2, Color("f4f1ea"))
			draw_circle(c + Vector2(sin(_t * 0.9) * 1.4, 0.5), 2.0, NightArt.INK)
		else:
			draw_line(c + Vector2(-4, 0), c + Vector2(4, 0), Color("f4f1ea"), 2.0)

class_name AlertIcon
extends Node2D
## The bubble over a guard's (or camera's, or dog's) head that tells a phone player what
## it knows about them at a glance:
##   an eye with a filling ring  = it's starting to see you (the ring is the meter)
##   a yellow "?"               = suspicious: it heard or glimpsed something and is checking
##   a red "!"                   = it spotted you
## Lives on the night overlay layer (not darkened by the night), following its owner.

enum Mode { EYE, QUESTION, ALERT }

const RADIUS := 15.0
const YELLOW := Color("f1c40f")
const RED := Color("e74c3c")

var target: Node2D
## Where the bubble sits above the owner's feet.
var head_offset := Vector2(0, -88)
## The meter, 0..1.
var level := 0.0
var mode: Mode = Mode.EYE
var _pop := 0.0
var _shown_mode: Mode = Mode.EYE


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		queue_free()
		return
	global_position = target.global_position + head_offset
	var show := target.is_visible_in_tree() and (level > 0.02 or mode != Mode.EYE)
	visible = show
	if mode != _shown_mode:
		_shown_mode = mode
		_pop = 1.0   # a little bounce whenever it changes, so the change gets noticed
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	scale = Vector2.ONE * (1.0 + 0.35 * sin(_pop * PI))
	queue_redraw()


func _draw() -> void:
	var fill := YELLOW.lerp(RED, clampf((level - 0.45) / 0.55, 0.0, 1.0))
	var bg := NightArt.INK
	match mode:
		Mode.ALERT:
			bg = RED
		Mode.QUESTION:
			bg = YELLOW.darkened(0.1)
	# Pointer under the bubble, toward the head.
	draw_colored_polygon(PackedVector2Array([Vector2(-6, RADIUS - 2), Vector2(6, RADIUS - 2), Vector2(0, RADIUS + 8)]), NightArt.INK)
	draw_circle(Vector2.ZERO, RADIUS + 3.0, NightArt.INK)
	draw_circle(Vector2.ZERO, RADIUS, bg)
	if mode == Mode.EYE:
		draw_arc(Vector2.ZERO, RADIUS - 2.5, 0, TAU, 32, Color(1, 1, 1, 0.18), 4.0)
		if level > 0.0:
			draw_arc(Vector2.ZERO, RADIUS - 2.5, -PI / 2, -PI / 2 + TAU * level, 32, fill, 4.0)
		_draw_eye(fill)
	else:
		var font := ThemeDB.fallback_font
		var glyph := "!" if mode == Mode.ALERT else "?"
		var col := Color.WHITE if mode == Mode.ALERT else NightArt.INK
		var size := 24
		var w := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string_outline(font, Vector2(-w / 2.0, 8.5), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3,
			NightArt.INK if mode == Mode.ALERT else Color(1, 1, 1, 0.4))
		draw_string(font, Vector2(-w / 2.0, 8.5), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_eye(pupil: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		pts.append(Vector2(lerpf(-8.5, 8.5, t), -sin(t * PI) * 5.0))
	for i in range(15, 0, -1):
		var t := float(i) / 16.0
		pts.append(Vector2(lerpf(-8.5, 8.5, t), sin(t * PI) * 5.0))
	draw_colored_polygon(pts, Color("f4f1ea"))
	draw_circle(Vector2.ZERO, 3.2, pupil if level > 0.05 else NightArt.INK)

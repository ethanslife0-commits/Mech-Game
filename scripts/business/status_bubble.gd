class_name StatusBubble
extends Node2D
## The little round sign floating over a customer or a car that says what it needs:
##   "talk"  !   wants to talk (a ring around it runs down as they lose patience)
##   "pay"   $   ready to pay and go
##   "work"      a wrench: the car is waiting for you to work on it
##   "part"  !   (red) waiting on parts
##   "clock"     work in progress (the ring fills up as it gets done)
## Drawn at 2x and scaled down, so it stays crisp with the game camera's 2x zoom.

const RADIUS := 26.0
const COLORS := {
	"talk": Color("f39c12"), "pay": Color("2ecc71"), "work": Color("6aa8e8"),
	"part": Color("e74c3c"), "clock": Color("f4f1ea"),
}

var kind := ""
## 0..1: patience left ("talk") or progress ("clock"). -1 = no ring.
var ring := -1.0
## Story scenes and quiet times hide every bubble without forgetting what it showed.
var suppressed := false
var _t := 0.0


func _ready() -> void:
	scale = Vector2(0.5, 0.5)
	z_index = 20
	visible = false


func set_suppressed(on: bool) -> void:
	suppressed = on
	visible = kind != "" and not suppressed


func show_kind(k: String, ring_value := -1.0) -> void:
	var was := kind
	kind = k
	ring = ring_value
	visible = k != "" and not suppressed
	if k != "" and k != was:
		# Pop in so a new request catches the eye.
		var tw := create_tween()
		scale = Vector2(0.2, 0.2)
		tw.tween_property(self, "scale", Vector2(0.5, 0.5), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func set_ring(value: float) -> void:
	if absf(value - ring) > 0.004:
		ring = value
		queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# A gentle bob; urgent ones (talk, pay) bounce a bit more.
	var amp := 5.0 if kind in ["talk", "pay"] else 2.5
	position.y = -absf(sin(_t * 3.2)) * amp + get_meta("base_y", 0.0)


func set_base_y(y: float) -> void:
	set_meta("base_y", y)
	position.y = y


func _draw() -> void:
	if kind == "":
		return
	var col: Color = COLORS.get(kind, UIStyle.CREAM)
	var ink := UIStyle.INK
	# tail
	draw_colored_polygon(PackedVector2Array([Vector2(-9, RADIUS - 6), Vector2(9, RADIUS - 6), Vector2(0, RADIUS + 14)]), ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, RADIUS - 6), Vector2(5, RADIUS - 6), Vector2(0, RADIUS + 7)]), col)
	draw_circle(Vector2.ZERO, RADIUS + 4.0, ink)
	draw_circle(Vector2.ZERO, RADIUS, col)
	if ring >= 0.0:
		var ring_col := Color("2ecc71") if kind == "clock" else Color("2ecc71").lerp(Color("e74c3c"), 1.0 - ring)
		draw_arc(Vector2.ZERO, RADIUS + 9.0, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(ink, 0.55), 7.0, true)
		if ring > 0.0:
			draw_arc(Vector2.ZERO, RADIUS + 9.0, -PI / 2.0, -PI / 2.0 + TAU * ring, 40, ring_col, 5.0, true)
	match kind:
		"talk", "part":
			_glyph("!", Color.WHITE if kind == "part" else ink)
		"pay":
			_glyph("$", ink)
		"work":
			_wrench(ink)
		"clock":
			_clock(ink)


func _glyph(text: String, col: Color) -> void:
	var font := UIStyle.theme().default_font
	var size := 40
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
	draw_string(font, Vector2(-w / 2.0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _wrench(col: Color) -> void:
	var a := Vector2(-11, 11)
	var b := Vector2(8, -8)
	draw_line(a, b, col, 7.0, true)
	draw_circle(b + Vector2(3, -3), 8.0, col)
	draw_circle(b + Vector2(6, -6), 4.0, COLORS["work"])
	draw_circle(a, 4.5, col)


func _clock(col: Color) -> void:
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 28, col, 3.5, true)
	draw_line(Vector2.ZERO, Vector2(0, -9), col, 3.5, true)
	draw_line(Vector2.ZERO, Vector2(7, 0), col, 3.5, true)

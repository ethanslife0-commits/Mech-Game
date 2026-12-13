class_name MGDraw
extends RefCounted
## Drawing helpers for the mini-games: cartoon shapes with thick dark outlines,
## like the map art, so every mini-game looks like part of the same set.

const INK := Color("1e161a")
const OUTLINE := 4.0

const STEEL := Color("b8c2cc")
const STEEL_DARK := Color("6f7a86")
const RUST := Color("9a6a4a")
const GREEN := Color("2ecc71")
const GOLD := Color("ffd23f")
const BAD := Color("e74c3c")


static func font() -> Font:
	return UIStyle.theme().default_font


static func circle(ci: CanvasItem, c: Vector2, r: float, fill: Color, ow := OUTLINE) -> void:
	if ow > 0.0:
		ci.draw_circle(c, r, INK, true, -1.0, true)
	ci.draw_circle(c, maxf(0.0, r - ow), fill, true, -1.0, true)


## An outlined arc band (gauges, rings). Angles in radians, 0 = right, clockwise.
static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, color: Color, width: float, ow := OUTLINE) -> void:
	var points := maxi(8, int(absf(a1 - a0) * 24.0))
	if ow > 0.0:
		ci.draw_arc(c, r, a0, a1, points, INK, width + ow * 2.0, true)
	ci.draw_arc(c, r, a0, a1, points, color, width, true)


static func box(ci: CanvasItem, rect: Rect2, fill: Color, radius := 14.0, ow := OUTLINE) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(radius))
	sb.set_border_width_all(int(ow))
	sb.border_color = INK
	sb.anti_aliasing = true
	sb.draw(ci.get_canvas_item(), rect)


## A soft highlight across the top of a shape (light comes from the top left).
static func shine(ci: CanvasItem, rect: Rect2, radius := 10.0, alpha := 0.22) -> void:
	var r := Rect2(rect.position + Vector2(rect.size.x * 0.08, rect.size.y * 0.1),
		Vector2(rect.size.x * 0.6, rect.size.y * 0.22))
	box(ci, r, Color(1, 1, 1, alpha), radius, 0.0)


static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, ow := OUTLINE) -> void:
	ci.draw_colored_polygon(pts, fill)
	if ow > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, INK, ow, true)


## A thick rounded line with an outline (handles, wires, belts).
static func line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float, ow := OUTLINE) -> void:
	if ow > 0.0:
		ci.draw_line(a, b, INK, w + ow * 2.0, true)
		ci.draw_circle(a, w * 0.5 + ow, INK, true, -1.0, true)
		ci.draw_circle(b, w * 0.5 + ow, INK, true, -1.0, true)
	ci.draw_line(a, b, color, w, true)
	ci.draw_circle(a, w * 0.5, color, true, -1.0, true)
	ci.draw_circle(b, w * 0.5, color, true, -1.0, true)


## A thick outlined curve through points.
static func curve(ci: CanvasItem, pts: PackedVector2Array, color: Color, w: float, ow := OUTLINE) -> void:
	if ow > 0.0:
		ci.draw_polyline(pts, INK, w + ow * 2.0, true)
		ci.draw_circle(pts[0], w * 0.5 + ow, INK, true, -1.0, true)
		ci.draw_circle(pts[pts.size() - 1], w * 0.5 + ow, INK, true, -1.0, true)
	ci.draw_polyline(pts, color, w, true)
	ci.draw_circle(pts[0], w * 0.5, color, true, -1.0, true)
	ci.draw_circle(pts[pts.size() - 1], w * 0.5, color, true, -1.0, true)


static func ngon(c: Vector2, r: float, n: int, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + TAU * i / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func star(c: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + PI * i / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return pts


## A hex bolt head seen from the front, with a washer and a light edge.
static func bolt(ci: CanvasItem, c: Vector2, r: float, rot: float, color := STEEL) -> void:
	circle(ci, c, r * 1.22, color.darkened(0.25))
	poly(ci, ngon(c, r, 6, rot), color)
	poly(ci, ngon(c, r * 0.62, 6, rot), color.lightened(0.18), 3.0)
	ci.draw_arc(c, r * 0.8, rot + PI * 1.05, rot + PI * 1.45, 6, Color(1, 1, 1, 0.55), 3.0, true)


## Text centered on a point, with the outline every label in the game has.
static func text(ci: CanvasItem, center: Vector2, s: String, size: int, color := UIStyle.CREAM, outline := 8) -> void:
	var f := font()
	var sz := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var pos := Vector2(center.x - sz.x / 2.0, center.y - sz.y / 2.0 + f.get_ascent(size))
	if outline > 0:
		ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func text_width(s: String, size: int) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## A label on a small outlined tag (sizes, part names).
static func tag(ci: CanvasItem, center: Vector2, s: String, size: int, fill := UIStyle.CREAM, ink := INK) -> void:
	var w := text_width(s, size) + 28.0
	var h := size * 1.35
	box(ci, Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h)), fill, h * 0.3, 3.0)
	text(ci, center, s, size, ink, 0)


## A pointing hand (first-time hints): finger tip at `tip`.
static func hand(ci: CanvasItem, tip: Vector2, scale := 1.0) -> void:
	var s := scale
	var skin := Color("f2c79b")
	line(ci, tip + Vector2(0, 8) * s, tip + Vector2(0, 52) * s, skin, 20.0 * s, 3.0)
	box(ci, Rect2(tip + Vector2(-22, 40) * s, Vector2(54, 50) * s), skin, 16.0 * s, 3.0)

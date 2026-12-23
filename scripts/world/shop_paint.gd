class_name ShopPaint
extends Node2D
## The paint jobs on Reggie's place: a fresh coat on the garage floor (any color you pick) and
## painted parking lines out in the lot. Each one shows up when its upgrade is bought.
## The color pick is saved in GameState.flags["floor_color"].

const FLOOR_POLY := [Vector2(262, 228), Vector2(772, 228), Vector2(772, 340), Vector2(676, 340),
	Vector2(676, 524), Vector2(234, 524)]
## id -> [button label, paint color]. Drawn a little see-through so the map's shading shows.
const COLORS := {
	"gray": ["Gray", Color(0.50, 0.53, 0.58, 0.88)],
	"blue": ["Blue", Color(0.25, 0.45, 0.78, 0.88)],
	"green": ["Green", Color(0.30, 0.62, 0.42, 0.88)],
	"black": ["Black", Color(0.18, 0.19, 0.22, 0.90)],
	"cream": ["Cream", Color(0.90, 0.85, 0.70, 0.88)],
}
const LINE := Color(0.96, 0.96, 0.92, 0.9)
const FIRE := Color(0.98, 0.78, 0.18, 0.9)


static func floor_color_id() -> String:
	var c: String = String(GameState.flags.get("floor_color", "gray"))
	return c if COLORS.has(c) else "gray"


func _ready() -> void:
	EventBus.upgrade_bought.connect(func(_id: String) -> void: queue_redraw())
	queue_redraw()


## Call after picking a new floor color.
func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if Economy.upgrade_owned("floor_paint"):
		draw_colored_polygon(PackedVector2Array(FLOOR_POLY), COLORS[floor_color_id()][1])
		# Yellow edge line so the new coat looks finished.
		var pts := PackedVector2Array(FLOOR_POLY)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.98, 0.78, 0.18, 0.55), 3.0)
	if Economy.upgrade_owned("lot_lines"):
		_draw_lot_lines()


func _draw_lot_lines() -> void:
	# One painted space per bay lane, in line with the bay door.
	for lane in ShopLot.LANES.size():
		var x: float = ShopLot.LANES[lane].x
		draw_rect(Rect2(x - 100, 690, 200, 200), LINE, false, 4.0)
		draw_line(Vector2(x - 100, 890), Vector2(x + 100, 890), LINE, 4.0)
		# Stop bar where the front wheels go.
		draw_line(Vector2(x - 60, 700), Vector2(x + 60, 700), FIRE, 6.0)
	# A row of visitor stalls at the back of the lot.
	for i in 5:
		var sx: float = 880.0 + i * 88.0
		draw_line(Vector2(sx, 215), Vector2(sx, 330), LINE, 4.0)
	draw_line(Vector2(880, 330), Vector2(1320, 330), LINE, 4.0)
	# Yellow dashes marking the walkway to the office door.
	for j in 6:
		var y: float = 560.0 + j * 28.0
		draw_line(Vector2(792, y), Vector2(792, y + 14), FIRE, 4.0)

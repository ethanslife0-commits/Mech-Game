class_name ShopPaint
extends Node2D
## The paint jobs on Reggie's place: a fresh coat on the garage floor (any color you pick) and
## painted parking lines out in the lot. Each one shows up when its upgrade is bought.
## The color pick is saved in GameState.flags["floor_color"].

## The whole garage room (x 212-790, y 200-650) without the office corner.
const FLOOR_POLY := [Vector2(218, 206), Vector2(784, 206), Vector2(784, 352), Vector2(694, 352),
	Vector2(694, 646), Vector2(218, 646)]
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
	# One painted space per bay lane, in front of the bay door (open at the top).
	for lane in ShopLot.LANES.size():
		var x: float = ShopLot.LANES[lane].x
		draw_polyline(PackedVector2Array([Vector2(x - 90, 690), Vector2(x - 90, 880),
			Vector2(x + 90, 880), Vector2(x + 90, 690)]), LINE, 4.0)
		# Stop bar where the front wheels go.
		draw_line(Vector2(x - 60, 700), Vector2(x + 60, 700), FIRE, 6.0)
	# A row of visitor stalls along the bottom of the lot, open to the street.
	for i in 6:
		var sx: float = 900.0 + i * 80.0
		draw_line(Vector2(sx, 770), Vector2(sx, 870), LINE, 4.0)
	# Yellow dashes from the office's lot door out to where customers wait.
	for j in 5:
		var dx: float = 884.0 + j * 18.0
		draw_line(Vector2(dx, 600), Vector2(dx + 9, 600), FIRE, 4.0)

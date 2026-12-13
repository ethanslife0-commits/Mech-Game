class_name LuckysLights
extends Node2D
## Lucky's at night: warm string lights zig-zagging over the tables, the food truck's
## window, the neon sign on the old store, the jukebox, street lamps, and one cold lantern
## over the parts guy's tarp. Sits above the characters (the strings hang overhead).
## The lit things are drawn with Luckys.unlit() so the night tint doesn't dull them.

## Wooden poles the strings hang from (feet), and how tall they are.
const POLES := [Vector2(548, 412), Vector2(1000, 420), Vector2(1310, 470), Vector2(820, 800), Vector2(1270, 860)]
const POLE_HEIGHT := 130.0
## String spans between pole tops (indexes into POLES, or a point: [feet, height]).
const SPANS := [[0, 3], [3, 1], [1, 4], [4, 2],
	[[Vector2(640, 240), 150.0], 0], [[Vector2(960, 240), 150.0], 1], [1, [Vector2(1040, 340), 110.0]]]
const BULB_COLORS := [Color("ffd27a"), Color("fff1c9"), Color("ffb347"), Color("ff7a59"), Color("9fe0ff")]
const WARM := Color(1.0, 0.78, 0.5)

var actors: Node2D
var _glow := Blockout.glow_texture()
var _bulbs: Array[Node2D] = []
var _neon: Node2D
var _rng := RandomNumberGenerator.new()


func _init(actors_node: Node2D) -> void:
	actors = actors_node


func _ready() -> void:
	name = "Lights"
	z_index = 30
	_rng.seed = 11
	for p in POLES:
		_pole(p)
	var string_art := Blockout.art("string_lights")
	for s in SPANS:
		_span(_top(s[0]), _top(s[1]), _feet(s[0]).lerp(_feet(s[1]), 0.5), string_art)
	_light(LuckysProps.FOOD_TRUCK + Vector2(0, 90), Color(1.0, 0.7, 0.38), 2.6, 0.9)
	_light(LuckysProps.JUKEBOX + Vector2(0, 20), Color(1.0, 0.4, 0.75), 1.2, 0.7)
	_light(LuckysProps.TARP + Vector2(0, -30), Color(0.55, 0.95, 0.8), 1.1, 0.6)
	for x in [480.0, 920.0]:
		_street_lamp(Vector2(x, 940))
	_neon_sign()
	_twinkle()


func _feet(p: Variant) -> Vector2:
	return POLES[p] if p is int else p[0]


func _top(p: Variant) -> Vector2:
	return POLES[p] - Vector2(0, POLE_HEIGHT) if p is int else p[0] - Vector2(0, p[1])


func _pole(at: Vector2) -> void:
	var n := Node2D.new()
	n.name = "LightPole"
	n.position = at
	actors.add_child(n)
	var b := Blockout.holder(n)
	Blockout.box(b, Rect2(-4, -6, 8, 6), POLE_HEIGHT, Color("6b4a2e"), Color("5a3d2b"))


## One sagging string of bulbs, and a warm light pool on the ground under its middle.
func _span(a: Vector2, b: Vector2, ground: Vector2, art: Texture2D) -> void:
	var pts := PackedVector2Array()
	var sag := 18.0 + a.distance_to(b) * 0.06
	for i in 17:
		var t := i / 16.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	var wire := Blockout.line(self, pts, Color("1e161a"), 2.0)
	if art:
		wire.texture = art
		wire.texture_mode = Line2D.LINE_TEXTURE_TILE
		wire.width = art.get_height()
		wire.default_color = Color.WHITE
		wire.modulate = Luckys.unlit()
	else:
		var length := 0.0
		for i in range(1, pts.size()):
			length += pts[i - 1].distance_to(pts[i])
		var count := int(length / 22.0)
		for k in range(1, count):
			var bulb := Node2D.new()
			bulb.position = _along(pts, k / float(count)) + Vector2(0, 3)
			add_child(bulb)
			Blockout.circle(bulb, Vector2.ZERO, 3.5, BULB_COLORS[_rng.randi_range(0, BULB_COLORS.size() - 1)], 1.0, false)
			bulb.modulate = Luckys.unlit()
			_bulbs.append(bulb)
	_light(ground, WARM, 1.8, 0.4)


func _along(pts: PackedVector2Array, t: float) -> Vector2:
	var f := t * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


func _light(at: Vector2, color: Color, size: float, energy: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _glow
	l.texture_scale = size
	l.color = color
	l.energy = energy
	l.position = at
	add_child(l)
	return l


func _street_lamp(at: Vector2) -> void:
	var n := Node2D.new()
	n.name = "StreetLamp"
	n.position = at
	actors.add_child(n)
	var b := Blockout.holder(n)
	Blockout.box(b, Rect2(-4, -6, 8, 6), 150, Color("55606e"))
	Blockout.rect(b, Rect2(-4, -158, 30, 8), Color("55606e"))
	var head := Blockout.rect(b, Rect2(14, -152, 16, 6), Color("e8f0ff"))
	head.modulate = Luckys.unlit()
	_light(at + Vector2(22, -20), Color(0.72, 0.8, 1.0), 1.8, 0.35)


## "LUCKY'S" in pink neon over the old store, buzzing now and then.
func _neon_sign() -> void:
	_neon = Node2D.new()
	_neon.name = "Neon"
	_neon.position = Vector2(320, 232)
	add_child(_neon)
	var big := UIStyle.label("LUCKY'S", 44, Color("ff5fa2"))
	big.add_theme_color_override("font_outline_color", Color("5a0f33"))
	big.add_theme_constant_override("outline_size", 10)
	var small := UIStyle.label("PIT STOP", 22, Color("55e0f0"))
	small.add_theme_color_override("font_outline_color", Color("0f3a40"))
	for l in [big, small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(300, 50)
		l.position = Vector2(-150, -44 if l == big else 8)
		_neon.add_child(l)
	_neon.modulate = Luckys.unlit()
	_light(Vector2(320, 330), Color(1.0, 0.4, 0.7), 1.6, 0.5)


## Bulbs twinkle and the neon sign stutters once in a while, so the place feels alive.
func _twinkle() -> void:
	var tw := create_tween().set_loops()
	tw.tween_interval(0.35)
	tw.tween_callback(_flicker_bulb)
	var neon := create_tween().set_loops()
	neon.tween_interval(6.0)
	neon.tween_property(_neon, "modulate:a", 0.35, 0.05)
	neon.tween_property(_neon, "modulate:a", 1.0, 0.05)
	neon.tween_property(_neon, "modulate:a", 0.5, 0.06)
	neon.tween_property(_neon, "modulate:a", 1.0, 0.08)


func _flicker_bulb() -> void:
	if _bulbs.is_empty():
		return
	var b := _bulbs[_rng.randi_range(0, _bulbs.size() - 1)]
	var tw := create_tween()
	tw.tween_property(b, "modulate:a", 0.25, 0.12)
	tw.tween_property(b, "modulate:a", 1.0, 0.25)

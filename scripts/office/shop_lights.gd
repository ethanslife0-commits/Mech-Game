class_name ShopLights
extends Node2D
## The garage lights (upgrade "lights"). Until they're bought the garage floor is dim:
## a dark layer over the floor, under the characters. Buying them flickers the tubes on
## and fades the dark away, and soft light pools appear on the floor.
## Sits in the level just below Actors so it never covers people or props.

## The garage floor (the office corner is cut out, it has its own lamp).
const FLOOR := [Vector2(212, 200), Vector2(790, 200), Vector2(790, 335), Vector2(686, 335),
	Vector2(686, 650), Vector2(212, 650)]
## Light fixtures on the back wall, and where their light lands on the floor.
const FIXTURES := [Vector2(360, 150), Vector2(640, 150)]
const POOLS := [Vector2(360, 380), Vector2(640, 380), Vector2(450, 560)]
const DIM := Color(0.04, 0.03, 0.09, 0.5)

var _dark: Polygon2D
var _pools: Node2D
var _tubes: Array[CanvasItem] = []


func _ready() -> void:
	name = "ShopLights"
	_dark = Polygon2D.new()
	_dark.name = "Dark"
	_dark.polygon = PackedVector2Array(FLOOR)
	_dark.color = DIM
	add_child(_dark)

	_pools = Node2D.new()
	_pools.name = "Pools"
	add_child(_pools)
	var glow_art := Blockout.art("lights_glow")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for p in POOLS:
		var s := Sprite2D.new()
		s.material = add
		if glow_art:
			s.texture = glow_art
		else:
			s.texture = Blockout.glow_texture()
			s.scale = Vector2(1.5, 0.95)
			s.modulate = Color(1.0, 0.95, 0.8, 0.16)
		s.position = p
		_pools.add_child(s)

	var fixture_art := Blockout.art("shop_lights")
	for f in FIXTURES:
		var holder := Node2D.new()
		holder.position = f
		add_child(holder)
		if fixture_art:
			var s := Sprite2D.new()
			s.name = "Art"
			s.texture = fixture_art
			holder.add_child(s)
			_tubes.append(s)
		else:
			var block := Blockout.holder(holder)
			Blockout.rect(block, Rect2(-46, -8, 92, 16), Color("4a4f5a"))
			var tube := Blockout.rect(block, Rect2(-40, -3, 80, 7), Color("fffbe8"), false)
			_tubes.append(tube)
	refresh()


func is_on() -> bool:
	return Economy.upgrade_owned("lights")


## Match the saved state with no animation (on load).
func refresh() -> void:
	var on := is_on()
	_dark.visible = not on
	_dark.modulate.a = 1.0
	_pools.visible = on
	_pools.modulate.a = 1.0
	for t in _tubes:
		t.modulate = Color.WHITE if on else Color(0.45, 0.45, 0.5)


## The moment they're bought: the tubes stutter on, then the dark lifts.
func switch_on() -> void:
	Audio.play("lights_on", -2.0, 0.0)
	_dark.visible = true
	_pools.visible = true
	_pools.modulate.a = 0.0
	var tw := create_tween()
	for step in [[0.15, 0.6], [0.08, 0.05], [0.12, 0.9], [0.1, 0.2], [0.25, 1.0]]:
		tw.tween_callback(_set_tubes.bind(step[1]))
		tw.parallel().tween_property(_pools, "modulate:a", step[1], step[0] * 0.5)
		tw.parallel().tween_property(_dark, "modulate:a", 1.0 - step[1], step[0] * 0.5)
		tw.tween_interval(step[0])
	tw.tween_callback(refresh)
	await tw.finished


func _set_tubes(level: float) -> void:
	for t in _tubes:
		t.modulate = Color(0.45, 0.45, 0.5).lerp(Color.WHITE, level)

class_name ShopBroom
extends Interactable
## A broom leaning on the garage wall. Tap it to sweep the shop and get the cleanliness back up.

const SWEEP_GAIN := 25


func _init() -> void:
	display_name = "Broom"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, 70)
	shape.shape = rect
	add_child(shape)
	var point := Marker2D.new()
	point.name = "InteractPoint"
	point.position = Vector2(0, 46)
	add_child(point)


func _draw() -> void:
	# Handle and bristles, leaning a little.
	draw_line(Vector2(6, -34), Vector2(-4, 22), Color("8a6a3c"), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, 22), Vector2(6, 22), Vector2(10, 36), Vector2(-18, 36)]),
		Color("d1b45a"))



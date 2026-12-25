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
	# Handle and bristles, leaning a little (dark outline so it shows on any floor).
	draw_line(Vector2(10, -44), Vector2(-4, 22), Color("2b1d0e"), 9.0)
	draw_line(Vector2(10, -44), Vector2(-4, 22), Color("b5834a"), 5.0)
	var bristles := PackedVector2Array([Vector2(-18, 22), Vector2(10, 22), Vector2(16, 44), Vector2(-24, 44)])
	draw_colored_polygon(bristles, Color("2b1d0e"))
	draw_colored_polygon(PackedVector2Array([Vector2(-15, 25), Vector2(8, 25), Vector2(12, 41), Vector2(-19, 41)]),
		Color("e6c75a"))



extends Node2D
## A small ring that shows where you tapped, then fades out.

const LIFETIME := 0.45
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFETIME
	var radius := lerpf(6.0, 18.0, k)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1, 1, 1, 1.0 - k), 3.0, true)

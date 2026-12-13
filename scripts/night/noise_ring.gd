class_name NoiseRing
extends Node2D
## A ring that grows out from a noise to the distance it carries, then fades.
## Shows the player exactly how far a dropped bolt or a barking dog reaches.

var radius := 200.0
var color := Color("f39c12")
var _t := 0.0

const SECONDS := 0.9


func _process(delta: float) -> void:
	_t += delta / SECONDS
	if _t >= 1.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var r := radius * ease(_t, 0.4)
	var a := 1.0 - _t
	draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(color, 0.85 * a), 5.0)
	draw_arc(Vector2.ZERO, r * 0.75, 0, TAU, 48, Color(color, 0.35 * a), 3.0)

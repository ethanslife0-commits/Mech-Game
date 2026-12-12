class_name Workbench
extends Interactable
## Reggie's old workbench. Buried under junk until it's dug out (a few taps) in the cleanup.

const TAPS_TO_CLEAR := 3

var sprite: Sprite2D
var _taps := 0


func _ready() -> void:
	super._ready()
	enabled = false
	_refresh()


func is_clear() -> bool:
	return GameState.has_flag("clean:workbench")


## One dig. Returns true when this tap cleared it.
func dig() -> bool:
	_taps += 1
	Audio.play("dig", -2.0, 0.08)
	var tw := create_tween()
	tw.tween_property(sprite, "position:x", sprite.position.x + 3, 0.05)
	tw.tween_property(sprite, "position:x", sprite.position.x - 3, 0.05)
	tw.tween_property(sprite, "position:x", sprite.position.x, 0.05)
	if _taps >= TAPS_TO_CLEAR:
		GameState.set_flag("clean:workbench")
		enabled = false
		_refresh()
		return true
	return false


func _refresh() -> void:
	if sprite:
		sprite.texture = load("res://assets/props/workbench.png" if is_clear() else "res://assets/props/workbench_buried.png")
		sprite.offset = Vector2(0, -sprite.texture.get_size().y / 2.0)

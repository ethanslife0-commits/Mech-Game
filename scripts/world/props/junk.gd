class_name Junk
extends Interactable
## A piece of junk from the cleanup: a trash bag, an old tire, boxes, a cobweb.
## It just sits there until the cleanup turns it on; then tapping it is handled by the
## cleanup (it decides if your hands are free). Cleared junk stays gone in the save.

## trash (goes in the dumpster), tire (goes on the tire stack), cobweb (swept on the spot)
@export var kind: String = "trash"
@export var save_id: String = ""

var sprite: Sprite2D


func _ready() -> void:
	super._ready()
	enabled = false
	if GameState.has_flag("clean:" + save_id):
		queue_free()


## Picked up or swept: remember it and shrink away.
func take() -> void:
	enabled = false
	GameState.set_flag("clean:" + save_id)
	match kind:
		"tire":
			Audio.play("tire_pickup", -2.0)
		"cobweb":
			Audio.play("sweep", -3.0, 0.1)
		_:
			Audio.play("trash_pickup", -2.0, 0.1)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.18)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)

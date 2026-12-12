extends Interactable
## A pile of trash from the cleanup tutorial. Tapping it picks it up, and it stays gone
## in the save. (Placeholder: later this adds to a cleanup progress bar and plays an animation.)

## Unique name inside the level, used to remember it was picked up.
@export var save_id: String = "lot_1"


func _ready() -> void:
	super._ready()
	if GameState.has_flag("trash:" + save_id):
		queue_free()


func _on_interact(_by: Node) -> void:
	enabled = false
	GameState.set_flag("trash:" + save_id)
	GameState.save_game()
	queue_free()

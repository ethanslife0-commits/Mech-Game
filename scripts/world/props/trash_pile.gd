extends Interactable
## A pile of trash from the cleanup tutorial. Tapping it picks it up.
## (Placeholder: later this adds to a cleanup progress bar and plays a pickup animation.)


func _on_interact(_by: Node) -> void:
	enabled = false
	queue_free()

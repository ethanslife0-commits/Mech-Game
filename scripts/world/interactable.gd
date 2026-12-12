class_name Interactable
extends Area2D
## Anything the player can tap to use: trash, doors, the phone, a car, a shelf.
## Give it a CollisionShape2D/Polygon2D for the tappable area.
## The player walks to the "InteractPoint" child (a Marker2D) if there is one,
## otherwise to the object's own position.

signal used(by: Node)

@export var display_name: String = ""
@export var enabled: bool = true


func _ready() -> void:
	collision_layer = 1 << 4   # layer 5: interactables
	collision_mask = 0
	monitoring = false
	input_pickable = false   # taps are found by TapController, not Godot's mouse picking


func get_interact_position() -> Vector2:
	var point := get_node_or_null("InteractPoint")
	if point is Node2D:
		return (point as Node2D).global_position
	return global_position


## Called by the player once they arrive. Override _on_interact in objects for behavior.
func interact(by: Node) -> void:
	if not enabled:
		return
	_on_interact(by)
	used.emit(by)
	EventBus.interacted.emit(self, by)


func _on_interact(_by: Node) -> void:
	pass

class_name Dropoff
extends Interactable
## Where carried junk goes: the dumpster takes trash, the tire stack takes tires.

@export var accepts: Array[String] = ["trash"]


func _ready() -> void:
	super._ready()
	enabled = false


func bump() -> void:
	Audio.play("trash_drop" if accepts.has("trash") else "tire_drop", -1.0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.06, 0.94), 0.07)
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)
